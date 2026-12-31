-- What the game has shown and the quest data doesn't know: how many of an item a
-- repeatable quest takes, an item no quest names, a quest nobody listed. Kept for the
-- account, and handed out as one short line to copy, when the player asks for it:
--   QS 1.2.0 deDE c5150:11315=15 u276561 q99999
-- Item and quest numbers only: no name, no realm. Nothing is ever sent by itself.

local _, Q = ...
if Q.off then return end

local G = {}
Q.Gaps = G

-- Characters in one text: a Discord message takes 2000.
G.LIMIT = 1500

local CLASS_QUEST = 12

-- [key] = value (a count, or true). Keys: "c<quest>:<item>", "u<item>", "q<quest>".
local function found() return Q.db.gaps.found end
-- What was copied already, with the value it had then.
local function sent() return Q.db.gaps.sent end

----------------------------------------------------------------------------
-- What is a gap
----------------------------------------------------------------------------

-- A count the game showed (quest log, quest window). Counts matter before a quest is
-- taken, so of one-time quests only what contradicts the lists or links an item
-- QuestieDB doesn't: nearly every "bring me his head" has no number in its text.
-- Second result: the client is still loading the item, ask again later.
local function countGap(quest, item, need)
    local listed = Q.Knowledge.counts and Q.Knowledge.counts[quest]
    listed = listed and listed[item]
    if listed then return listed ~= need end
    if not Q.DB.ItemLinks(item, true)[quest] then return true end
    if not Q.Analyze.QuestStatus(quest).repeatable then return false end
    local info = Q.Inv.Info(item)
    if info.pending then return false, true end
    local guess = Q.Analyze.TextCount(Q.DB.QuestInfo(quest), info.name) or (info.stack == 1 and 1) or nil
    return guess ~= need
end

-- A quest item (says the game) that no quest and no list of ours names.
local function unknownItem(id)
    local K = Q.Knowledge
    return next(Q.DB.ItemLinks(id, true)) == nil and not (K.uses[id] or K.pieces[id] or K.never[id])
end

local function unknownQuest(id) return Q.DB.QuestInfo(id) == nil end

-- Whether a gap from an earlier day is still one: a new version may know it by now.
local function still(key, value)
    local quest, item = key:match("^c(%d+):(%d+)$")
    if quest then
        local gap, later = countGap(tonumber(quest), tonumber(item), value)
        return gap or later or false
    end
    local kind, id = key:match("^([uq])(%d+)$")
    if kind == "u" then return unknownItem(tonumber(id)) end
    if kind == "q" then return unknownQuest(tonumber(id)) end
    return false
end

----------------------------------------------------------------------------
-- Collecting, after each analysis
----------------------------------------------------------------------------

local pruned = false
local checked = {}   -- ["quest:item"] = the count already looked at

local function prune()
    pruned = true
    for key, value in pairs(found()) do
        if not still(key, value) then found()[key] = nil end
    end
    for key in pairs(sent()) do
        if found()[key] == nil then sent()[key] = nil end
    end
end

function G.Collect(result)
    if not (Q.db and Q.DB.ready and result) then return end
    if not pruned then prune() end
    for key, need in pairs(Q.db.counts) do
        if checked[key] ~= need then
            local quest, item = tostring(key):match("^(%d+):(%d+)$")
            if quest and type(need) == "number" then
                local gap, later = countGap(tonumber(quest), tonumber(item), need)
                if not later then
                    checked[key] = need
                    found()["c" .. key] = gap and need or nil
                end
            end
        end
    end
    for _, it in ipairs(result.items) do
        if it.classID == CLASS_QUEST and not it.pending and unknownItem(it.id) then found()["u" .. it.id] = true end
        -- A starter whose quest is new.
        local starts = it.facts and it.facts.starts
        if type(starts) == "number" and starts > 0 and unknownQuest(starts) then found()["q" .. starts] = true end
    end
    for _, id in ipairs(Q.State.order) do
        if unknownQuest(id) then found()["q" .. id] = true end
    end
end

----------------------------------------------------------------------------
-- Handing out
----------------------------------------------------------------------------

-- How many gaps weren't copied yet, and how many there are.
function G.Count()
    local new, all = 0, 0
    if not Q.db then return 0, 0 end
    for key, value in pairs(found()) do
        all = all + 1
        if sent()[key] ~= value then new = new + 1 end
    end
    return new, all
end

-- The text to copy and the keys in it: what wasn't copied yet, or everything when
-- all of it was. Counts first, then items, then quests, each by number.
function G.Text()
    local new = G.Count()
    local keys = {}
    for key, value in pairs(found()) do
        if new == 0 or sent()[key] ~= value then keys[#keys + 1] = key end
    end
    if #keys == 0 then return nil, keys end
    local RANK = { c = 1, u = 2, q = 3 }
    local function parts(key)
        local a, b = key:match("^%a(%d+):?(%d*)$")
        return RANK[key:sub(1, 1)] or 9, tonumber(a) or 0, tonumber(b) or 0
    end
    table.sort(keys, function(x, y)
        local xr, xa, xb = parts(x)
        local yr, ya, yb = parts(y)
        if xr ~= yr then return xr < yr end
        if xa ~= ya then return xa < ya end
        return xb < yb
    end)
    local version = tostring(Q.version or ""):gsub("[^%w%.]", "")
    local out = { "QS", version ~= "" and version or "0", GetLocale and GetLocale() or "enUS" }
    local length, took = #table.concat(out, " "), {}
    for _, key in ipairs(keys) do
        local value = found()[key]
        local word = value == true and key or (key .. "=" .. value)
        if length + 1 + #word > G.LIMIT then break end
        length = length + 1 + #word
        out[#out + 1] = word
        took[#took + 1] = key
    end
    return table.concat(out, " "), took
end

function G.MarkCopied(keys)
    for _, key in ipairs(keys) do sent()[key] = found()[key] end
end

-- The box with the text; from the window's footer or /qs gaps.
function G.Open()
    local text, keys = G.Text()
    if not text then
        Q.Print(Q.L["No data gaps found."])
        return
    end
    Q.Web.Copy(text, {
        title = Q.L["Data gaps"],
        hint = Q.L["Ctrl+C copies the text. It can go to the QuestSweep thread on the Daylight UI Discord or to github.com/EpicRisc/QuestSweep/issues."]
            .. " " .. Q.L["Only item and quest numbers: no names, no realm."],
        done = Q.L["Text copied. Thanks for passing it on!"],
        onCopied = function()
            G.MarkCopied(keys)
            Q.Fire("Gaps")
        end,
    })
end

Q.Listen("Analyzed", G.Collect)
