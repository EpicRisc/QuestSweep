-- What the game says about the player and their quests: level, race, class,
-- finished quests, and the live quest log with its objective counts. The log is
-- the only place exact item counts come from, so what it shows is remembered.

local _, Q = ...
if Q.off then return end

local S = {}
Q.State = S

S.player = {}
S.log = {}        -- [questID] = entry, see readEntry
S.order = {}      -- quest IDs in log order
S.byName = {}     -- [lower item name] = { { quest, have, need, finished } }
S.owns = {}       -- [itemID] = { [questID] = true }: abandoning the quest destroys it
S.stamp = 0

local completed = {}
local completedRead = false

local function QL(name) return Q.Fn("C_QuestLog", name) end

----------------------------------------------------------------------------
-- Player
----------------------------------------------------------------------------

function S.ReadPlayer()
    local p = S.player
    p.level = Q.Num(UnitLevel("player")) or p.level or 1
    local _, raceFile, raceID = UnitRace("player")
    p.race, p.raceFile = Q.Num(raceID), Q.Plain(raceFile)
    local _, classFile, classID = UnitClass("player")
    p.class, p.classFile = Q.Num(classID), Q.Plain(classFile)
    p.faction = Q.Plain((UnitFactionGroup("player"))) or "Alliance"
    p.name = Q.Plain((UnitName("player")))
    p.skills = S.ReadSkills()
    return p
end

-- The professions: { [skillLine] = { rank, name } }, or nil when the game has no such list.
-- (GetProfessions gives a slot per profession, nil where there is none.)
function S.ReadSkills()
    if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then return nil end
    local out, slots = {}, { pcall(GetProfessions) }
    if not slots[1] then return nil end
    for i = 2, 8 do
        if slots[i] then
            local ok, name, _, rank, _, _, _, line = pcall(GetProfessionInfo, slots[i])
            line = ok and Q.Num(line)
            if line then out[line] = { rank = Q.Num(rank) or 0, name = Q.Plain(name) } end
        end
    end
    return out
end

-- Fishing, Cooking, First Aid: a client may leave them out of the list above.
local SECONDARY = { [356] = true, [185] = true, [129] = true }

-- The player's rank in a profession (0 without it) and its name, by its skill line;
-- nil when the game doesn't tell.
function S.Skill(line)
    local list = S.player.skills
    if not list then return nil end
    local own = list[line]
    if own then return own.rank, own.name end
    local info = Q.Call("C_SkillInfo", "GetSkillLineInfoByID", line)
    if type(info) == "table" then return Q.Num(info.rank) or 0, Q.Plain(info.name) end
    if SECONDARY[line] and not Q.Fn("C_SkillInfo", "GetSkillLineInfoByID") then return nil end
    local name = Q.Plain(Q.Call("C_TradeSkillUI", "GetTradeSkillDisplayName", line))
    return 0, type(name) == "string" and name ~= "" and name or nil
end

-- How many levels below the player a quest still gives experience.
function S.GreenRange()
    local level = S.player.level or 1
    if UnitQuestTrivialLevelRange then
        local r = Q.Num(UnitQuestTrivialLevelRange("player"))
        if r then return r end
    end
    if GetQuestGreenRange then
        local r = Q.Num(GetQuestGreenRange("player"))
        if r then return r end
    end
    if level <= 5 then return 5 end
    if level <= 39 then return 5 + math.floor(level / 10) end
    return 1 + math.floor(level / 5)
end

-- True when a quest of this level is grey for the player.
function S.Trivial(questLevel)
    if type(questLevel) ~= "number" or questLevel <= 0 then return false end
    return (S.player.level or 1) - questLevel > S.GreenRange()
end

----------------------------------------------------------------------------
-- Reputation
----------------------------------------------------------------------------

-- Where each standing starts, in QuestieDB's numbers (0 = start of Neutral).
S.STANDINGS = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000, 43000 }

-- Factions a character stands below Neutral with until it meets them, as Questie
-- counts them: Bloodsail Buccaneers, Timbermaw Hold, Brood of Nozdormu.
local BELOW_NEUTRAL = { [87] = true, [576] = true, [910] = true }

-- The player's reputation with a faction, in QuestieDB's numbers, and its name.
-- A faction the game tells nothing about counts as not met yet.
function S.Reputation(factionID)
    if type(factionID) ~= "number" then return 0, nil end
    local value, name
    local C = rawget(_G, "C_Reputation")
    if C and type(C.GetFactionDataByID) == "function" then
        local ok, d = pcall(C.GetFactionDataByID, factionID)
        if ok and type(d) == "table" then value, name = Q.Num(d.currentStanding), Q.Plain(d.name) end
    elseif type(rawget(_G, "GetFactionInfoByID")) == "function" then
        local ok, n, _, _, _, _, v = pcall(GetFactionInfoByID, factionID)
        if ok and n then value, name = Q.Num(v), Q.Plain(n) end
    end
    if type(name) ~= "string" or name == "" then name = nil end
    if value == nil then value = BELOW_NEUTRAL[factionID] and -36000 or 0 end
    return value, name
end

-- A reputation value in the game's words: "Friendly", or "Friendly 2500/6000" partway in.
function S.StandingText(value)
    local i = 1
    for n = 1, 8 do
        if value >= S.STANDINGS[n] then i = n end
    end
    local label = rawget(_G, "FACTION_STANDING_LABEL" .. i) or tostring(i)
    local from, to = S.STANDINGS[i], S.STANDINGS[i + 1]
    if value > from and to then
        return string.format("%s %d/%d", label, value - from, to - from)
    end
    return label
end

----------------------------------------------------------------------------
-- Finished quests
----------------------------------------------------------------------------

-- An empty list says nothing (the game may not have it yet right after login): until
-- there is one, S.Done asks quest by quest and the next refresh reads it again.
function S.ReadCompleted()
    local ids = {}
    local all = QL("GetAllCompletedQuestIDs")
    local list = all and Q.Try(all)
    if type(list) == "table" then
        for _, id in ipairs(list) do
            if type(id) == "number" then ids[id] = true end
        end
    elseif GetQuestsCompleted then
        local t = Q.Try(GetQuestsCompleted)
        if type(t) == "table" then
            for id in pairs(t) do ids[id] = true end
        end
    end
    if next(ids) == nil then return end
    wipe(completed)
    for id in pairs(ids) do completed[id] = true end
    completedRead = true
end

function S.CompletedKnown() return completedRead end

function S.Done(questID)
    if type(questID) ~= "number" then return false end
    if completed[questID] then return true end
    if not completedRead then
        local flagged = QL("IsQuestFlaggedCompleted")
        if flagged and flagged(questID) == true then
            completed[questID] = true
            return true
        end
    end
    return false
end

local handedIn = {}   -- quests handed in just now, until S.CheckHandedIn

function S.MarkDone(questID)
    if type(questID) == "number" then completed[questID], handedIn[questID] = true, true end
end

-- A moment after a hand-in: a quest the game doesn't count as completed can be done again,
-- even where QuestieDB doesn't say so (new in WoW Forever). Its items are not done with.
-- True when that changes something.
function S.CheckHandedIn()
    local flagged, changed = QL("IsQuestFlaggedCompleted"), false
    for id in pairs(handedIn) do
        local q = Q.DB.QuestInfo(id)
        if flagged and completed[id] and not (q and q.repeatable) and flagged(id) == false then
            completed[id], changed = nil, true
        end
    end
    wipe(handedIn)
    return changed
end

----------------------------------------------------------------------------
-- Quest log
----------------------------------------------------------------------------

-- "Trollaushärter: 3/10" -> "Trollaushärter", 3, 10
-- Chinese puts a full-width colon there, French a hard space before it. Only right before
-- the count: a name may hold either.
local function splitObjective(text)
    if type(text) ~= "string" then return nil end
    -- Plain spaces, never %s: that follows the system's language and may take a byte inside
    -- a UTF-8 letter ("à") for a space.
    text = text:gsub("\239\188\154( *%d+ */ *%d+ *)$", ":%1")
    text = text:gsub("\194\160:([^:]*)$", " :%1"):gsub(":\194\160(%d+ */ *%d+ *)$", ": %1")
    local name, have, need = text:match("^(.-) *: *(%d+) */ *(%d+) *$")
    if not name then
        have, need, name = text:match("^(%d+) */ *(%d+) +(.+)$")
    end
    if not name then name = text:match("^(.-) *%( *%d+ */ *%d+ *%) *$") end
    return name and strtrim(name) or strtrim(text), tonumber(have), tonumber(need)
end
S.SplitObjective = splitObjective

local function readObjectives(questID, logIndex)
    local out = {}
    local get = QL("GetQuestObjectives")
    local list = get and Q.Try(get, questID)
    if type(list) == "table" then
        for _, o in ipairs(list) do
            if type(o) == "table" and type(o.text) == "string" then
                local name, have, need = splitObjective(o.text)
                out[#out + 1] = {
                    text = o.text, kind = o.type, name = name,
                    have = Q.Num(o.numFulfilled) or have or 0,
                    need = Q.Num(o.numRequired) or need or 0,
                    finished = o.finished == true,
                }
            end
        end
    elseif GetNumQuestLeaderBoards and GetQuestLogLeaderBoard and logIndex then
        for j = 1, GetNumQuestLeaderBoards(logIndex) or 0 do
            local text, kind, finished = GetQuestLogLeaderBoard(j, logIndex)
            if type(text) == "string" then
                local name, have, need = splitObjective(text)
                out[#out + 1] = { text = text, kind = kind, name = name, have = have or 0, need = need or 0, finished = finished == true }
            end
        end
    end
    return out
end

local function readEntry(questID, logIndex, title, level)
    local complete = QL("IsComplete")
    local failed = QL("IsFailed")
    local ready = QL("ReadyForTurnIn")
    local e = {
        id = questID,
        index = logIndex,
        title = title,
        level = level,
        objectives = readObjectives(questID, logIndex),
        failed = failed and failed(questID) == true or false,
    }
    e.complete = (complete and complete(questID) == true) or (ready and ready(questID) == true) or false
    if not e.complete and #e.objectives > 0 then
        local all = true
        for _, o in ipairs(e.objectives) do if not o.finished then all = false break end end
        e.complete = all
    end
    return e
end

-- The game's list of items each quest owns: what abandoning it would destroy.
-- Asking means picking the quest to abandon, so the earlier pick is put back.
local function readOwned()
    wipe(S.owns)
    local select, setAbandon, items, getSelected = QL("SetSelectedQuest"), QL("SetAbandonQuest"), QL("GetAbandonQuestItems"), QL("GetSelectedQuest")
    if not (select and setAbandon and items and getSelected) then return end
    -- Never while the game's own "abandon?" box is up.
    if StaticPopup_Visible and StaticPopup_Visible("ABANDON_QUEST") then return end
    local getAbandon = QL("GetAbandonQuest")
    local before, abandoning = getSelected(), getAbandon and getAbandon() or nil
    for _, id in ipairs(S.order) do
        pcall(select, id)
        pcall(setAbandon)
        local ok, list = pcall(items)
        if ok and type(list) == "table" then
            for _, item in ipairs(list) do
                if type(item) == "number" then
                    S.owns[item] = S.owns[item] or {}
                    S.owns[item][id] = true
                end
            end
        end
    end
    if type(abandoning) == "number" and abandoning > 0 then
        pcall(select, abandoning)
        pcall(setAbandon)
    end
    if type(before) == "number" then pcall(select, before) end
end

function S.ReadLog()
    wipe(S.log)
    wipe(S.order)
    wipe(S.byName)
    local num = QL("GetNumQuestLogEntries")
    local info = QL("GetInfo")
    if num and info then
        local entries = Q.Num((num())) or 0
        for i = 1, entries do
            local e = info(i)
            local id = type(e) == "table" and not e.isHeader and Q.Num(e.questID) or nil
            if id and id > 0 and not e.isHidden then
                S.log[id] = readEntry(id, i, Q.Plain(e.title), Q.Num(e.level))
                S.order[#S.order + 1] = id
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, GetNumQuestLogEntries() or 0 do
            local title, level, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
            if not isHeader and type(id) == "number" and id > 0 then
                S.log[id] = readEntry(id, i, title, level)
                S.order[#S.order + 1] = id
            end
        end
    end
    for _, id in ipairs(S.order) do
        for _, o in ipairs(S.log[id].objectives) do
            if o.name and o.name ~= "" and (o.kind == "item" or o.kind == nil or o.need > 0) then
                local key = o.name:lower()
                S.byName[key] = S.byName[key] or {}
                table.insert(S.byName[key], { quest = id, have = o.have, need = o.need, finished = o.finished, kind = o.kind })
            end
        end
    end
    readOwned()
    S.stamp = (S.stamp or 0) + 1
end

function S.OnQuest(questID)
    return type(questID) == "number" and S.log[questID] ~= nil
end

-- What the live log says a quest needs of an item, by the item's name.
function S.Objective(questID, itemName)
    if type(itemName) ~= "string" then return nil end
    local key = itemName:lower()
    for _, o in ipairs(S.byName[key] or {}) do
        if o.quest == questID then return o end
    end
    return nil
end

-- Every log quest that names an item in its objectives.
function S.QuestsNaming(itemName)
    if type(itemName) ~= "string" then return nil end
    return S.byName[itemName:lower()]
end

-- Remembers a link and count seen in the log, for later and for other characters.
function S.Learn(itemID, questID, need)
    if type(itemID) ~= "number" or type(questID) ~= "number" then return end
    local learned = Q.db.learned
    learned[itemID] = learned[itemID] or {}
    learned[itemID][questID] = true
    if type(need) == "number" and need > 0 then
        Q.db.counts[questID .. ":" .. itemID] = need
    end
end

function S.KnownCount(questID, itemID)
    return Q.db.counts[questID .. ":" .. itemID]
end

-- The quest window at a quest giver lists what a hand-in takes, with counts: the
-- game's own word on a quest that isn't in the log. True when it taught something new.
function S.ReadQuestWindow()
    if not (GetQuestID and GetNumQuestItems and GetQuestItemInfo) then return false end
    local questID = Q.Num((GetQuestID()))
    if not questID or questID <= 0 then return false end
    local learned = false
    for i = 1, Q.Num((GetNumQuestItems())) or 0 do
        local _, _, count, _, _, itemID = GetQuestItemInfo("required", i)
        itemID, count = Q.Num(itemID), Q.Num(count)
        if not itemID and GetQuestItemLink then
            local link = Q.Plain(GetQuestItemLink("required", i))
            itemID = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        end
        if itemID and count and count > 0 and S.KnownCount(questID, itemID) ~= count then
            S.Learn(itemID, questID, count)
            learned = true
        end
    end
    return learned
end

----------------------------------------------------------------------------
-- Abandoning a quest (from a click)
----------------------------------------------------------------------------

function S.Abandon(questID)
    local select, setAbandon, abandon = QL("SetSelectedQuest"), QL("SetAbandonQuest"), QL("AbandonQuest")
    if not (select and setAbandon and abandon) then
        if SelectQuestLogEntry and SetAbandonQuest and AbandonQuest and S.log[questID] then
            SelectQuestLogEntry(S.log[questID].index)
            SetAbandonQuest()
            AbandonQuest()
            return true
        end
        return false
    end
    select(questID)
    setAbandon()
    abandon()
    return true
end
