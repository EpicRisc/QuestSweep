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

-- Relations between an item and a quest, as single letters in the index:
--   o  objective: the quest asks you to bring it
--   s  source: the quest giver hands it to you
--   r  required: the quest needs it besides its objectives
--   b  starts: using it starts the quest
--   u  use: the quest has you use it (spell objective)
--   x  related: QuestieDB lists it as related
--   l  learned: seen in your quest log
--   w  owned: the game says the quest owns it (abandoning would destroy it)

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
        reqSkill = DB.Quest(id, "requiredSkill"),  -- { skillLine, rank }
        minRep = DB.Quest(id, "requiredMinRep"),   -- { factionID, value }
        maxRep = DB.Quest(id, "requiredMaxRep"),
        sourceItem = DB.Quest(id, "sourceItemId"),
        repeatable = special % 2 == 1 or bit(flags, 4096) or bit(flags, 32768),
    }
    quests[id] = q
    return q
end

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

-- Every quest that uses an item: { [questID] = { [rel] = true } }. known: only what
-- QuestieDB says, without the links learned from the quest log.
function DB.ItemLinks(itemID, known)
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
    if not known then
        for q in pairs(Q.db.learned[itemID] or {}) do put(q, "l") end
    end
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

----------------------------------------------------------------------------
-- The Darkmoon Faire
----------------------------------------------------------------------------

-- In town for a week from the Monday after a month's first Friday, 04:00 realm
-- time: in odd months in Elwynn Forest, in even months in Mulgore (Classic's
-- schedule, which WoW Forever keeps).
DB.ELWYNN, DB.MULGORE = 12, 215

local function realmNow()
    local t = Q.Call("C_DateAndTime", "GetCurrentCalendarTime")
    if type(t) == "table" and Q.Num(t.year) and Q.Num(t.monthDay) then
        return { year = t.year, month = t.month, day = t.monthDay, hour = t.hour or 0, min = t.minute or 0 }
    end
    local d = date("*t")
    return { year = d.year, month = d.month, day = d.day, hour = d.hour, min = d.min }
end

-- The day of a month the faire opens, and where it stands that month.
local function faireMonth(year, month)
    local wday = date("*t", time({ year = year, month = month, day = 1, hour = 12 })).wday  -- 1 = Sunday
    local friday = 1 + (6 - wday) % 7
    return friday + 3, month % 2 == 1 and DB.ELWYNN or DB.MULGORE
end

-- This week's faire, or else the next: { on, area, year, month, day (opens),
-- last (its last full day; it closes at 04:00 the morning after) }.
-- now: { year, month, day, hour, min } in realm time, for tests; else the clock.
function DB.Faire(now)
    now = now or DB.now or realmNow()
    local y, m = now.year, now.month
    local first, area = faireMonth(y, m)
    local since = ((now.day - first) * 24 + (now.hour or 0) - 4) * 60 + (now.min or 0)
    local on = since >= 0 and since < 7 * 24 * 60
    if not on and since >= 0 then
        m = m + 1
        if m > 12 then m, y = 1, y + 1 end
        first, area = faireMonth(y, m)
    end
    return { on = on, area = area, year = y, month = m, day = first, last = first + 6 }
end

-- The faire, when every NPC in a quest's startedBy or finishedBy belongs to it; else nil.
function DB.FaireOnly(qid, field)
    local q = DB.QuestInfo(qid)
    local by = q and q[field]
    local npcs = type(by) == "table" and by[1]
    if type(npcs) ~= "table" or not npcs[1] then return nil end
    if type(by[2]) == "table" and by[2][1] then return nil end
    for _, id in ipairs(npcs) do
        if not Q.Knowledge.faire[id] then return nil end
    end
    return DB.Faire()
end

----------------------------------------------------------------------------
-- Holidays
----------------------------------------------------------------------------

-- Days since 1970 of a date, at noon so that no summer time shifts it.
local function dayNumber(year, month, day)
    return math.floor(time({ year = year, month = month, day = day, hour = 12 }) / 86400)
end

-- The dates of a holiday that begins in a year: from and to as { month, day }, and their day
-- numbers. nil when unknown (the Lunar Festival moves with the Chinese calendar).
local function holidayIn(h, year)
    local from, to = h.from, h.to
    if h.dates then
        from = h.dates[year]
        if not from then return nil end
        local d = date("*t", time({ year = year, month = from[1], day = from[2] + h.days, hour = 12 }))
        to = { d.month, d.day }
    end
    local a = dayNumber(year, from[1], from[2])
    local b = dayNumber(to[1] < from[1] and year + 1 or year, to[1], to[2])
    return { from = from, to = to, a = a, b = b }
end

-- What the game's calendar says is on today: { [eventID] = true }. Empty without calendar
-- data, or while the calendar shows another month.
local function calendarToday(now)
    local out = {}
    local month = Q.Call("C_Calendar", "GetMonthInfo", 0)
    if type(month) ~= "table" or Q.Num(month.month) ~= now.month or Q.Num(month.year) ~= now.year then return out end
    for i = 1, Q.Num(Q.Call("C_Calendar", "GetNumDayEvents", 0, now.day)) or 0 do
        local e = Q.Call("C_Calendar", "GetDayEvent", 0, now.day, i)
        local id = type(e) == "table" and Q.Num(e.eventID)
        if id then out[id] = true end
    end
    return out
end

-- The holiday a quest (Q.DB.QuestInfo) belongs to: { on, from, to }, this one or the next,
-- or nil for any other quest. The dates are the usual ones, so a few days (slack) around
-- them count as on, and so does whatever the game's calendar says.
function DB.Holiday(q)
    local key = q and (Q.Knowledge.holidayQuests[q.id] or Q.Knowledge.holidaySorts[q.zone])
    local h = key and Q.Knowledge.holidays[key]
    if not h then return nil end
    local now = DB.now or realmNow()
    local today = dayNumber(now.year, now.month, now.day)
    for year = now.year - 1, now.year + 1 do
        local d = holidayIn(h, year)
        if not d then
            if year >= now.year then return nil end
        elseif today <= d.b + h.slack then
            local on = today >= d.a - h.slack
            if not on then
                local events = calendarToday(now)
                for _, id in ipairs(h.events or {}) do on = on or events[id] == true end
            end
            return { on = on, from = d.from, to = d.to }
        end
    end
    return nil
end

----------------------------------------------------------------------------
-- Spots
----------------------------------------------------------------------------

-- Where an NPC or object stands: a list of { map, x, y (0-1), area }.
-- inside is the area of a dungeon it stands in, when it has no outdoor spot.
-- The faire's people stand only where the faire is, and nowhere between faires.
function DB.Spots(kind, id)
    local read = kind == "object" and DB.Object or DB.Npc
    local spots, inside = {}, nil
    local faire = kind ~= "object" and Q.Knowledge.faire[id] and DB.Faire()
    if faire and not faire.on then return spots, nil end
    local spawns = read(id, "spawns")
    if type(spawns) == "table" then
        for area, list in pairs(spawns) do
            local map = (not faire or area == faire.area) and DB.UiMap(area)
            for _, c in ipairs(list) do
                if type(c) == "table" and type(c[1]) == "number" and c[1] >= 0 and c[2] and c[2] >= 0 then
                    if map then spots[#spots + 1] = { map = map, x = c[1] / 100, y = c[2] / 100, area = area } end
                elseif type(c) == "table" then
                    inside = inside or area
                end
            end
        end
    end
    if #spots == 0 and not faire then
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
    if kind ~= "object" and Q.Knowledge.faire[id] then
        local f = DB.Faire()
        return DB.AreaName(f.area), f.area
    end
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
