-- Everything QuestSweep knows about quests, NPCs and places comes from QuestieDB.
-- This file reads it, keeps an index from items to the quests that use them, and
-- turns spawns into map points.
--
-- The index is built once, a slice per frame, and saved; it is rebuilt only
-- when QuestieDB changes.

local ADDON, Q = ...
if Q.off then return end
local L = Q.L

local DB = {}
Q.DB = DB

DB.INDEX_VERSION = 4
DB.ready = false
DB.progress = 0

-- Relations between an item and a quest, as single letters in the index.
DB.REL = {
    o = "objective",   -- the quest asks you to bring it
    s = "source",      -- the quest giver hands it to you
    r = "required",    -- the quest needs it besides its objectives
    b = "starts",      -- using it starts the quest
    u = "use",         -- the quest has you use it (spell objective)
    x = "related",     -- QuestieDB lists it as related
    l = "learned",     -- seen in your quest log
    w = "owned",       -- the game says the quest owns it (abandoning would destroy it)
}

local lib

local function get(entity, id, field)
    if not entity or type(id) ~= "number" then return nil end
    local ok, v = pcall(entity.Get, id, field)
    if ok then return v end
    return nil
end

-- The QuestieDB contract QuestSweep is written against. Contract 6 (QuestieDB 1.1.12)
-- added GetLibQuestieDB; the LibQuestieDB global is only for addons from before it
-- and is going away.
DB.CONTRACT = 6

-- The global, for a QuestieDB older than GetLibQuestieDB.
local function legacy()
    local g = rawget(_G, "LibQuestieDB")
    if type(g) ~= "table" or type(g.Quest) ~= "table" or type(g.RequireContract) ~= "function" then
        return nil, L["QuestieDB is missing. Install the Forever Questie bundle."]
    end
    local ok, fits = pcall(g.RequireContract, 5)
    if not (ok and fits) then
        ok, fits = pcall(g.RequireContract, 1)
        if not (ok and fits) then return nil, L["This QuestieDB is too old or too new for QuestSweep."] end
    end
    return g
end

function DB.Init()
    local get = rawget(_G, "GetLibQuestieDB")
    if type(get) == "function" then
        -- QuestieDB prints its own reason too when it refuses the contract.
        local ok, l = pcall(get, DB.CONTRACT, ADDON or "QuestSweep")
        if not (ok and type(l) == "table" and type(l.Quest) == "table") then
            DB.error = L["This QuestieDB is too old or too new for QuestSweep."]
            return false
        end
        lib = l
    else
        local l, err = legacy()
        if not l then
            DB.error = err
            return false
        end
        lib = l
    end
    DB.lib = lib
    return true
end

function DB.Quest(id, field) return get(lib and lib.Quest, id, field) end
function DB.Npc(id, field) return get(lib and lib.Npc, id, field) end
function DB.Object(id, field) return get(lib and lib.Object, id, field) end
function DB.Item(id, field) return get(lib and lib.Item, id, field) end

local function bit(value, flag)
    return type(value) == "number" and value > 0 and math.floor(value / flag) % 2 == 1
end
DB.Bit = bit

----------------------------------------------------------------------------
-- Quests
----------------------------------------------------------------------------

local quests = {}

-- One quest's facts, read once. nil for a quest QuestieDB doesn't know.
function DB.QuestInfo(id)
    local q = quests[id]
    if q ~= nil then return q or nil end
    local name = DB.Quest(id, "name")
    if type(name) ~= "string" then
        quests[id] = false
        return nil
    end
    local flags = DB.Quest(id, "questFlags") or 0
    local special = DB.Quest(id, "specialFlags") or 0
    q = {
        id = id,
        name = name,
        level = DB.Quest(id, "questLevel"),
        reqLevel = DB.Quest(id, "requiredLevel"),
        maxLevel = DB.Quest(id, "requiredMaxLevel"),
        races = DB.Quest(id, "requiredRaces"),
        classes = DB.Quest(id, "requiredClasses"),
        zone = DB.Quest(id, "zoneOrSort"),
        startedBy = DB.Quest(id, "startedBy") or {},
        finishedBy = DB.Quest(id, "finishedBy") or {},
        objectives = DB.Quest(id, "objectives") or {},
        text = DB.Quest(id, "objectivesText"),
        preGroup = DB.Quest(id, "preQuestGroup"),
        preSingle = DB.Quest(id, "preQuestSingle"),
        exclusive = DB.Quest(id, "exclusiveTo"),
        nextInChain = DB.Quest(id, "nextQuestInChain"),
        breadcrumbFor = DB.Quest(id, "breadcrumbForQuestId"),
        parent = DB.Quest(id, "parentQuest"),
        untilCompleted = DB.Quest(id, "availableUntilCompleted"),
        reqSkill = DB.Quest(id, "requiredSkill"),
        minRep = DB.Quest(id, "requiredMinRep"),   -- { factionID, value }
        maxRep = DB.Quest(id, "requiredMaxRep"),
        sourceItem = DB.Quest(id, "sourceItemId"),
        repeatable = special % 2 == 1 or bit(flags, 4096) or bit(flags, 32768),
    }
    quests[id] = q
    return q
end

function DB.ForgetQuests() wipe(quests) end

----------------------------------------------------------------------------
-- The item -> quest index
----------------------------------------------------------------------------

local function stamp()
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata
    local v = meta and meta("QuestieDB", "Version") or "?"
    local c = meta and meta("QuestieDB", "X-BUILD-COMMIT") or "?"
    return table.concat({ tostring(v), tostring(c), tostring(DB.INDEX_VERSION) }, "/")
end

local links = {}     -- [itemID] = "3042o;349o;"
local bankers = {}   -- npc ids with the banker flag: { id, faction }
local auctioneers = {} -- npc ids with the auctioneer flag: { id, faction }

local function add(item, quest, rel)
    if type(item) ~= "number" or item <= 0 then return end
    links[item] = (links[item] or "") .. quest .. rel .. ";"
end

local function indexQuest(id)
    local o = DB.Quest(id, "objectives")
    if type(o) == "table" then
        for _, it in ipairs(o[3] or {}) do add(it[1], id, "o") end
        for _, sp in ipairs(o[6] or {}) do add(sp[3], id, "u") end
    end
    local src = DB.Quest(id, "sourceItemId")
    if type(src) == "number" and src > 0 then add(src, id, "s") end
    for _, it in ipairs(DB.Quest(id, "requiredSourceItems") or {}) do add(it, id, "r") end
    local sb = DB.Quest(id, "startedBy")
    if type(sb) == "table" then
        for _, it in ipairs(sb[3] or {}) do add(it, id, "b") end
    end
end

local function indexNpc(id, bankerFlag, auctionFlag)
    local flags = DB.Npc(id, "npcFlags")
    if bit(flags, bankerFlag) then
        bankers[#bankers + 1] = { id = id, faction = DB.Npc(id, "friendlyToFaction") }
    end
    if bit(flags, auctionFlag) then
        auctioneers[#auctioneers + 1] = { id = id, faction = DB.Npc(id, "friendlyToFaction") }
    end
end

-- Builds (or loads) the index, a few milliseconds per frame. onDone() runs once ready.
function DB.BuildIndex(onDone)
    local saved = Q.db.index
    local want = stamp()
    if type(saved) == "table" and saved.stamp == want and type(saved.links) == "table" then
        links, bankers, auctioneers = saved.links, saved.bankers or {}, saved.auctioneers or {}
        DB.ready, DB.progress = true, 1
        Q.Try(onDone)
        return
    end
    links, bankers, auctioneers = {}, {}, {}
    local questIds = lib.Quest.GetAllIds() or {}
    local npcIds = lib.Npc and lib.Npc.GetAllIds and lib.Npc.GetAllIds() or {}
    local npcFlags = lib.Enum and lib.Enum.npcFlags or {}
    local bankerFlag = npcFlags.BANKER or 256
    local auctionFlag = npcFlags.AUCTIONEER or 4096
    local total = #questIds + #npcIds
    local co = coroutine.create(function()
        for i, id in ipairs(questIds) do
            indexQuest(id)
            if i % 20 == 0 then coroutine.yield(i / total) end
        end
        for i, id in ipairs(npcIds) do
            indexNpc(id, bankerFlag, auctionFlag)
            if i % 60 == 0 then coroutine.yield((#questIds + i) / total) end
        end
    end)
    local runner = CreateFrame("Frame")
    runner:SetScript("OnUpdate", function(self)
        local start = debugprofilestop()
        while debugprofilestop() - start < 8 do
            local ok, p = coroutine.resume(co)
            if not ok then
                self:SetScript("OnUpdate", nil)
                DB.error = L["Reading QuestieDB failed: "] .. tostring(p)
                Q.Print(DB.error)
                return
            end
            if coroutine.status(co) == "dead" then
                self:SetScript("OnUpdate", nil)
                Q.db.index = { stamp = want, links = links, bankers = bankers, auctioneers = auctioneers }
                DB.ready, DB.progress = true, 1
                Q.Fire("IndexProgress", 1)
                Q.Try(onDone)
                return
            end
            if type(p) == "number" then DB.progress = p end
        end
        Q.Fire("IndexProgress", DB.progress)
    end)
end

-- Every quest that uses an item: { [questID] = { [rel] = true } }.
function DB.ItemLinks(itemID)
    local out = {}
    local function put(q, rel)
        if type(q) ~= "number" or q <= 0 then return end
        out[q] = out[q] or {}
        out[q][rel] = true
    end
    local s = links[itemID]
    if s then
        for q, rel in string.gmatch(s, "(%d+)(%a);") do put(tonumber(q), rel) end
    end
    put(DB.Item(itemID, "startQuest"), "b")
    for _, q in ipairs(DB.Item(itemID, "relatedQuests") or {}) do put(q, "x") end
    for q in pairs(Q.db.learned[itemID] or {}) do put(q, "l") end
    return out
end

-- Whether QuestieDB knows the item at all.
function DB.KnowsItem(itemID)
    return lib ~= nil and lib.Item and pcall(lib.Item.Exists, itemID) and lib.Item.Exists(itemID) == true
end

----------------------------------------------------------------------------
-- Places
----------------------------------------------------------------------------

local areaToMap, subToParent

local function loadZoneTables()
    areaToMap, subToParent = {}, {}
    local support = lib and lib.Support and lib.Support.Get and lib.Support.Get("ZoneDB")
    local private = type(support) == "table" and support.private or nil
    if type(private) ~= "table" then return end
    local function read(src, into)
        if type(src) == "table" then
            for k, v in pairs(src) do into[k] = v end
        elseif type(src) == "string" and loadstring then
            local fn = loadstring(src)
            local ok, t = pcall(fn or error)
            if ok and type(t) == "table" then for k, v in pairs(t) do into[k] = v end end
        end
    end
    read(private.areaIdToUiMapId, areaToMap)
    read(private.areaIdToUiMapIdOverride, areaToMap)
    read(private.subZoneToParentZone, subToParent)
    read(private.subZoneToParentZoneOverride, subToParent)
end

-- The UiMapID for an area, or nil.
function DB.UiMap(areaId)
    if not areaToMap then loadZoneTables() end
    local map = areaToMap[areaId]
    if (not map or map == 0) and subToParent[areaId] then map = areaToMap[subToParent[areaId]] end
    if type(map) == "number" and map > 0 then return map end
    return nil
end

local areaNames = {}
function DB.AreaName(areaId)
    if type(areaId) ~= "number" or areaId <= 0 then return nil end
    local name = areaNames[areaId]
    if name == nil then
        name = Q.Call("C_Map", "GetAreaInfo", areaId) or false
        areaNames[areaId] = name
    end
    return name or nil
end

function DB.MapName(map)
    local info = Q.Call("C_Map", "GetMapInfo", map)
    return type(info) == "table" and info.name or nil
end

-- Where an NPC or object stands: a list of { map, x, y (0-1), area }.
-- inside is the area of a dungeon it stands in, when it has no outdoor spot.
function DB.Spots(kind, id)
    local read = kind == "object" and DB.Object or DB.Npc
    local spots, inside = {}, nil
    local spawns = read(id, "spawns")
    if type(spawns) == "table" then
        for area, list in pairs(spawns) do
            local map = DB.UiMap(area)
            for _, c in ipairs(list) do
                if type(c) == "table" and type(c[1]) == "number" and c[1] >= 0 and c[2] and c[2] >= 0 then
                    if map then spots[#spots + 1] = { map = map, x = c[1] / 100, y = c[2] / 100, area = area } end
                elseif type(c) == "table" then
                    inside = inside or area
                end
            end
        end
    end
    if #spots == 0 then
        local paths = read(id, "waypoints")
        if type(paths) == "table" then
            for area, list in pairs(paths) do
                local map = DB.UiMap(area)
                local first = type(list) == "table" and list[1] and list[1][1]
                if map and type(first) == "table" and first[1] and first[1] >= 0 then
                    spots[#spots + 1] = { map = map, x = first[1] / 100, y = first[2] / 100, area = area }
                end
            end
        end
    end
    return spots, inside
end

-- The zone an NPC or object mostly stands in, as a name.
function DB.ZoneOf(kind, id)
    local read = kind == "object" and DB.Object or DB.Npc
    local area = read(id, "zoneID")
    if type(area) == "number" and area > 0 then return DB.AreaName(area), area end
    local spots, inside = DB.Spots(kind, id)
    if spots[1] then return DB.AreaName(spots[1].area) or DB.MapName(spots[1].map), spots[1].area end
    if inside then return DB.AreaName(inside), inside end
    return nil
end

function DB.NpcName(id) return DB.Npc(id, "name") end
function DB.ObjectName(id) return DB.Object(id, "name") end

local function friendly(list, faction)
    local letter = faction == "Horde" and "H" or "A"
    local out = {}
    for _, b in ipairs(list) do
        if type(b.faction) == "string" and b.faction:find(letter, 1, true) then out[#out + 1] = b.id end
    end
    return out
end

-- Bankers and auctioneers friendly to a faction ("Alliance" / "Horde").
function DB.Bankers(faction) return friendly(bankers, faction) end
function DB.Auctioneers(faction) return friendly(auctioneers, faction) end

-- Drop sources of an item: NPC ids and object ids.
function DB.DropSources(itemID)
    return DB.Item(itemID, "npcDrops") or {}, DB.Item(itemID, "objectDrops") or {}
end

----------------------------------------------------------------------------
-- Player eligibility, by QuestieDB's own masks
----------------------------------------------------------------------------

local function intersects(a, b)
    if type(a) ~= "number" or type(b) ~= "number" then return true end
    local v = 1
    while v <= b and v <= a do
        if bit(a, v) and bit(b, v) then return true end
        v = v * 2
    end
    return false
end

-- false, why when the player can never take this quest.
function DB.Allowed(q, player)
    local races = q.races
    if type(races) == "number" and races > 0 then
        local masks = lib.Enum and lib.Enum.raceMaskById or {}
        local mine = masks[player.race]
        if mine then
            if not bit(races, mine) then return false, "race" end
        else
            local fm = lib.Enum and lib.Enum.factionRaceMasks and lib.Enum.factionRaceMasks[player.faction]
            if fm and not intersects(races, fm) then return false, "race" end
        end
    end
    local classes = q.classes
    if type(classes) == "number" and classes > 0 and type(player.class) == "number" then
        if not bit(classes, 2 ^ (player.class - 1)) then return false, "class" end
    end
    return true
end
