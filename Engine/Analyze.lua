-- The decision for every quest item the player carries or banks: hand in,
-- start, still needed, take the quest, bank, check, or delete, with the reason
-- in plain words. Reads QuestieDB (Q.DB), the quest log (Q.State) and the bags
-- (Q.Inv); touches no frame, so it can be tested on its own.

local _, Q = ...
if Q.off then return end
local L = Q.L

local A = {}
Q.Analyze = A

-- Lower wins when one item serves several quests.
A.ORDER = { turnin = 1, start = 2, active = 3, accept = 4, bank = 5, sell = 6, review = 7, suggest = 8, delete = 9, keep = 10 }

-- Item classes that count as quest items when a quest names them.
local CLASS_QUEST, CLASS_KEY, CLASS_MISC, CLASS_RECIPE = 12, 13, 15, 9
local CLASS_CONSUMABLE, CLASS_TRADE = 0, 7
local BIND_QUEST = Enum and Enum.ItemBind and Enum.ItemBind.Quest or 4
local BIND_PICKUP = Enum and Enum.ItemBind and Enum.ItemBind.OnAcquire or 1

A.result = nil

----------------------------------------------------------------------------
-- Quest status
----------------------------------------------------------------------------

local status = {}

local function title(id)
    local e = Q.State.log[id]
    if e and e.title then return e.title end
    local q = Q.DB.QuestInfo(id)
    if q and q.name then return q.name end
    local t = Q.Call("C_QuestLog", "GetTitleForQuestID", id)
    if type(t) == "string" and t ~= "" then return t end
    return string.format(L["Quest %d"], id)
end
A.Title = title

local function list(v)
    if type(v) == "number" then return { v } end
    if type(v) == "table" then return v end
    return {}
end

local questState

-- QuestieDB's reputation limits are { factionID, value }. Past the most a quest
-- allows: the giver no longer offers it. A limit at or below Neutral is left alone,
-- since a faction the game tells nothing about counts as Neutral.
local function pastMaxRep(q)
    local m = q and q.maxRep
    if type(m) ~= "table" or type(m[1]) ~= "number" or type(m[2]) ~= "number" or m[2] <= 0 then return false end
    return (Q.State.Reputation(m[1])) >= m[2]
end

-- Below the least a quest asks for: { need, faction } until then, else nil.
local function belowMinRep(q)
    local m = q and q.minRep
    if type(m) ~= "table" or type(m[1]) ~= "number" or type(m[2]) ~= "number" then return nil end
    local value, name = Q.State.Reputation(m[1])
    if value < m[2] then return { need = m[2], faction = name or ("#" .. m[1]) } end
    return nil
end

-- Below the profession rank a quest asks for ({ skillLine, rank }): { need, name } until
-- then, else nil. Also nil when the game doesn't tell the rank.
local function belowSkill(q)
    local m = q and q.reqSkill
    if type(m) ~= "table" or type(m[1]) ~= "number" or type(m[2]) ~= "number" then return nil end
    local rank, name = Q.State.Skill(m[1])
    if rank and rank < m[2] then return { need = m[2], name = name or ("#" .. m[1]) } end
    return nil
end

-- Whether the quests before this one are done: "ok", "missing" (still doable) or "never".
-- (A quest whose own state is being worked out right now, in a circle in the data, has no
-- state yet: it counts as still doable.)
local function prerequisites(q)
    local missing, never = {}, false
    for _, p in ipairs(list(q.preGroup)) do
        if not Q.State.Done(p) then
            local st = questState(p)
            if st.state == "never" then never = true end
            if st.state ~= "done" then missing[#missing + 1] = p end
        end
    end
    local single = list(q.preSingle)
    if #single > 0 then
        local anyDone, anyDoable = false, false
        for _, p in ipairs(single) do
            if Q.State.Done(p) then anyDone = true break end
            local st = questState(p)
            if st.state == "done" then anyDone = true break end
            if st.state ~= "never" then anyDoable = true end
        end
        if not anyDone then
            if anyDoable then
                for _, p in ipairs(single) do
                    if questState(p).state ~= "never" then missing[#missing + 1] = p break end
                end
            else
                never = true
            end
        end
    end
    if never then return "never", missing end
    if #missing > 0 then return "missing", missing end
    return "ok", missing
end

-- { id, state, title, level, grey, reqLevel, missing, rep, skill, why }
-- state: ready, active, failed, done, repeat, open, level, skill, rep, locked, never, unknown
-- The whole chain before a quest counts, however long, so the answer never depends on
-- which quest was asked about first. (.grey comes with questStatus below.)
questState = function(id)
    local known = status[id]
    if known then return known end
    local q = Q.DB.QuestInfo(id)
    local st = { id = id, info = q, level = q and q.level, reqLevel = q and q.reqLevel }
    status[id] = st
    local e = Q.State.log[id]
    if e then
        st.state = e.failed and "failed" or (e.complete and "ready" or "active")
        st.level = st.level or e.level
    elseif Q.State.Done(id) then
        st.state = (q and q.repeatable) and "repeat" or "done"
        -- Repeatable only up to a reputation (Darkmoon Faire turn-ins and the like).
        if st.state == "repeat" and pastMaxRep(q) then st.state, st.why = "never", "maxrep" end
    elseif not q then
        st.state = "unknown"
    else
        local player = Q.State.player
        local allowed, why = Q.DB.Allowed(q, player)
        if not allowed then
            st.state, st.why = "never", why
        end
        if not st.state then
            for _, x in ipairs(list(q.exclusive)) do
                if Q.State.Done(x) or Q.State.OnQuest(x) then st.state, st.why = "never", "exclusive" break end
            end
        end
        if not st.state then
            for _, x in ipairs(list(q.untilCompleted)) do
                if Q.State.Done(x) then st.state, st.why = "never", "exclusive" break end
            end
        end
        if not st.state and q.breadcrumbFor and (Q.State.Done(q.breadcrumbFor) or Q.State.OnQuest(q.breadcrumbFor)) then
            st.state, st.why = "never", "breadcrumb"
        end
        if not st.state and q.nextInChain and q.nextInChain > 0 and Q.State.Done(q.nextInChain) then
            st.state, st.why = "done", "chain"
        end
        if not st.state and q.parent and q.parent > 0 and Q.State.Done(q.parent) then
            st.state, st.why = "done", "chain"
        end
        if not st.state and type(q.maxLevel) == "number" and q.maxLevel > 0 and (player.level or 1) > q.maxLevel then
            st.state, st.why = "never", "maxlevel"
        end
        if not st.state and pastMaxRep(q) then
            st.state, st.why = "never", "maxrep"
        end
        if not st.state then
            local pre, missing = prerequisites(q)
            if pre == "never" then
                st.state, st.why = "never", "prereq"
            elseif pre == "missing" then
                st.state, st.missing = "locked", missing
            end
        end
        if not st.state and type(q.reqLevel) == "number" and q.reqLevel > (player.level or 1) then
            st.state = "level"
        end
        if not st.state then
            local skill = belowSkill(q)
            if skill then st.state, st.skill = "skill", skill end
        end
        if not st.state then
            local rep = belowMinRep(q)
            if rep then st.state, st.rep = "rep", rep end
        end
        st.state = st.state or "open"
    end
    st.title = title(id)
    st.repeatable = q and q.repeatable or false
    return st
end

-- A grey quest is still worth doing when it leads on to one that isn't grey, at most
-- LEAD quests further on in its chain.
local LEAD = 5
local function leadsOn(q)
    local id = q and q.nextInChain
    for _ = 1, LEAD do
        if type(id) ~= "number" or id <= 0 then return false end
        local st = questState(id)
        if st.state == "never" or st.state == "done" then return false end
        if not Q.State.Trivial(st.level) then return true end
        id = st.info and st.info.nextInChain
    end
    return false
end

-- A quest's state, and whether it is grey for the player. A profession's quest pays in
-- skill and recipes, not in experience: never grey.
local function questStatus(id)
    local st = questState(id)
    if st.grey == nil then
        local q = st.info
        st.grey = Q.State.Trivial(st.level) and not (q and type(q.reqSkill) == "table") and not leadsOn(q)
    end
    return st
end
A.QuestStatus = questStatus

----------------------------------------------------------------------------
-- One relation -> one action
----------------------------------------------------------------------------

local NEVER_WHY = {
    race = L["your race can't take it"],
    class = L["your class can't take it"],
    exclusive = L["you took another quest instead"],
    breadcrumb = L["you are past this lead-in quest"],
    maxlevel = L["you are above its level"],
    prereq = L["its earlier quest is closed to you"],
    maxrep = L["your reputation is past it"],
}

local function quoted(st) return "\"" .. st.title .. "\"" end

-- rel: o s r b u x l w. Returns action, reason.
local function decide(rel, st, ctx)
    local s = st.state
    local greyDelete = ctx.greyDelete
    local carried = rel ~= "b"
    if s == "ready" then
        return "turnin", string.format(L["%s is complete - hand it in."], quoted(st))
    elseif s == "active" then
        if rel == "b" then
            -- Only needed again if the quest is dropped: it can wait in the bank.
            return "bank", string.format(L["Starts %s, which you are on. Bank it until that is done."], quoted(st))
        end
        if rel == "s" or rel == "r" or rel == "u" then
            return "active", string.format(L["Used in %s, which you are on."], quoted(st))
        end
        return "active", string.format(L["Needed for %s."], quoted(st))
    elseif s == "failed" then
        return "active", string.format(L["%s failed - abandon it and take it again."], quoted(st))
    elseif s == "open" or (s == "repeat" and (rel == "o" or rel == "x" or rel == "l" or rel == "b")) then
        if st.grey and greyDelete and not st.repeatable then
            return "suggest", string.format(L["%s is grey for you (level %d)."], quoted(st), st.level or 0)
        end
        if rel == "b" then
            if s == "repeat" then return "start", string.format(L["Starts %s again (repeatable)."], quoted(st)) end
            return "start", string.format(L["Starts %s."], quoted(st))
        end
        if s == "repeat" then
            return "accept", string.format(L["%s can be done again: take it and hand this in."], quoted(st))
        end
        if carried and (rel == "s" or rel == "r" or rel == "u" or rel == "w") then
            return "accept", string.format(L["Belongs to %s - take the quest."], quoted(st))
        end
        return "accept", string.format(L["Take %s - you already carry what it asks for."], quoted(st))
    elseif s == "repeat" then
        return "suggest", string.format(L["%s is done; keep it only to repeat that quest."], quoted(st))
    elseif s == "level" then
        return "bank", string.format(L["For %s from level %d."], quoted(st), st.reqLevel or 0)
    elseif s == "skill" then
        return "bank", string.format(L["For %s once %s is at %d."], quoted(st), st.skill.name, st.skill.need)
    elseif s == "rep" then
        return "bank", string.format(L["For %s once your reputation with %s is high enough (%s)."], quoted(st),
            st.rep.faction, Q.State.StandingText(st.rep.need))
    elseif s == "locked" then
        if st.grey and greyDelete then
            return "suggest", string.format(L["%s is grey for you (level %d)."], quoted(st), st.level or 0)
        end
        local first = st.missing and st.missing[1]
        if first then
            return "bank", string.format(L["For %s, once %s is done."], quoted(st), "\"" .. title(first) .. "\"")
        end
        return "bank", string.format(L["For %s later."], quoted(st))
    elseif s == "done" then
        if st.why == "chain" then
            return "delete", string.format(L["%s is behind you."], quoted(st))
        end
        return "delete", string.format(L["%s is done."], quoted(st))
    elseif s == "never" then
        -- Reputation can drop again: QuestSweep suggests, the player decides.
        if st.why == "maxrep" then
            return "suggest", string.format(L["%s is closed to you: %s."], quoted(st), NEVER_WHY.maxrep)
        end
        return "delete", string.format(L["%s is closed to you: %s."], quoted(st), NEVER_WHY[st.why] or L["not available"])
    end
    return "review", string.format(L["QuestSweep doesn't know quest %d."], st.id)
end

----------------------------------------------------------------------------
-- Which items count
----------------------------------------------------------------------------

-- A quest item in the game's own terms. Everything else is an ordinary item that
-- some quest happens to ask for.
local function isQuestItem(r, facts)
    return facts.classID == CLASS_QUEST or facts.bindType == BIND_QUEST or r.isQuestItem or r.starts ~= nil
end

-- Soul Shards, Holy Candles, Arcane Powder: what a class keeps at hand for its
-- spells, whatever a quest says about it (Knowledge.reagents).
local function isReagent(r, facts)
    return Q.Knowledge.reagents[r.id] == true and not isQuestItem(r, facts)
end

-- Cloth, ore, herbs, potions: they belong with the other trade goods in the bags,
-- even while a quest in the log needs some of them. Spell reagents too, and those
-- whatever the option says: they are for the spells.
local function isGoods(r, facts, ctx)
    if isReagent(r, facts) then return true end
    if ctx.tradeGoods or r.starts then return false end
    if facts.classID ~= CLASS_TRADE and facts.classID ~= CLASS_CONSUMABLE then return false end
    return facts.bindType ~= BIND_QUEST and facts.bindType ~= BIND_PICKUP
end

-- A repeatable quest is an offer, not a task: for an ordinary item it only counts
-- while it is in the log, or when the item itself starts it.
local function isOffer(qid, rels, st)
    return st.repeatable and not Q.State.log[qid] and not rels.b
end

-- chosen: the player's own choice for the item, which a reagent keeps.
local function inScope(r, facts, links, ctx, chosen)
    if Q.Knowledge.never[r.id] then return false end
    local class = facts.classID
    if isQuestItem(r, facts) then return true end
    if not next(links) then return false end
    local reagent = isReagent(r, facts)
    if not reagent and (class == CLASS_KEY or class == CLASS_MISC or class == CLASS_RECIPE) then return true end
    if reagent or class == CLASS_TRADE or class == CLASS_CONSUMABLE then
        if reagent and chosen then return true end
        if ctx.tradeGoods and not reagent then return true end
        -- A quest in the log asks for it: worth knowing, never otherwise.
        for qid in pairs(links) do
            if Q.State.log[qid] then return true end
        end
    end
    return false
end

-- Numbers the quest texts spell out: "Bring ten Basilisk Brains", "Bringt einen Kor-Edelstein".
-- Only in the client's own language: "a" is "the" in Portuguese, "ten" is "have" in Spanish.
local WORDS = {
    enUS = {
        a = 1, an = 1, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8,
        nine = 9, ten = 10, eleven = 11, twelve = 12, fifteen = 15, twenty = 20, thirty = 30,
    },
    deDE = {
        ein = 1, eine = 1, einen = 1, zwei = 2, drei = 3, vier = 4, ["f\195\188nf"] = 5, sechs = 6,
        sieben = 7, acht = 8, neun = 9, zehn = 10, zwanzig = 20,
    },
}
WORDS.enGB = WORDS.enUS

-- The client's words, or English ones for a text the database has only in English
-- (every quest on an Italian client, new quests elsewhere). The text is in lower case.
local function wordsFor(text)
    local own = WORDS[GetLocale and GetLocale() or "enUS"]
    if own == WORDS.enUS then return own end
    if text:find(" the ", 1, true) or text:find(" to ", 1, true) then return WORDS.enUS end
    return own or {}
end

-- Small words between a count and a name: "5 pieces of", "10 plantas de".
local LINKS = { of = true, de = true, di = true, ["do"] = true, da = true, des = true }

-- Plain ASCII on purpose: %s and %p depend on the system's language and may take
-- a byte inside a UTF-8 letter for a space ("株").
local function shortGap(gap)
    if #gap > 20 or gap:find("[,.;:!?]") then return false end
    local words = {}
    for w in gap:gmatch("[^ ]+") do words[#words + 1] = w end
    return #words <= 1 or (#words == 2 and LINKS[words[2]] == true)
end

-- The number just before a spot in a text: digits or a word, with at most a short
-- word between ("10 Einheiten Morgenkorn", "10株晨光麦", "ten Basilisk Brains").
local function numberBefore(text, at)
    local before = text:sub(math.max(1, at - 40), at - 1)
    local n, gap = before:match("(%d+)([^%d]*)$")
    if n and shortGap(gap) then return tonumber(n) end
    local word = before:match("([^ %d,.;:!?]+) +$")
    return word and wordsFor(text)[word] or nil
end

-- Korean puts the count behind the name: "바실리스크 뇌 10개".
local function numberAfter(text, at)
    local gap, n = text:sub(at, at + 12):match("^([^%d]*)(%d+)")
    if n and #gap <= 3 and not gap:find("[,.;:!?]") then return tonumber(n) end
    return nil
end

-- Lower case byte by byte, never with string.lower: that follows the system's language
-- and may change the lead byte of a UTF-8 letter. A-Z, À-Þ, and Cyrillic А-Я and Ё
-- ("Рассветница" in "10 рассветниц").
local function fold(s)
    s = s:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)
    s = s:gsub("\195([\128-\158])", function(c)
        if c ~= "\151" then return "\195" .. string.char(c:byte() + 32) end
    end)
    s = s:gsub("\208([\128-\175])", function(c)
        local b = c:byte()
        if b >= 144 and b <= 159 then return "\208" .. string.char(b + 32) end
        if b >= 160 then return "\209" .. string.char(b - 32) end
        if b == 129 then return "\209\145" end
    end)
    return s
end
A.Fold = fold

-- A count from quest text, where the log hasn't shown one: "Bringt ... 8 Trollaushärter".
-- Plurals change the end of a name, and several items may start alike ("Iron Bar",
-- "Smoky Iron Ingot"): only the spot that matches the name furthest counts. No
-- number there: unknown, rather than another item's number.
local function textCount(q, name)
    if not (q and type(name) == "string" and #name >= 4) then return nil end
    local text = type(q.text) == "table" and table.concat(q.text, " ") or q.text
    if type(text) ~= "string" then return nil end
    text, name = fold(text), fold(name)
    local enough = math.max(4, math.floor(#name * 0.6))
    -- Words split at spaces and hyphens: "Grão-matinal" is "Grãos-matinais" in the plural.
    local first, last = name:match("^([^ %-]+)[ %-].-([^ %-]+)$")
    -- ... and a plural may change the last word too: its start is enough.
    last = last and last:sub(1, math.max(3, math.floor(#last * 0.6)))
    local spots, bestScore, from = {}, -1, 1
    while true do
        local at = text:find(name:sub(1, 4), from, true)
        if not at then break end
        local len = 4
        while len < #name and text:byte(at + len) == name:byte(len + 1) do len = len + 1 end
        -- The last word close behind: "Barres de mithril" for "Barre de mithril".
        local tail = last and text:find(last, at + len, true)
        local follows = len >= #name or (tail and tail <= at + #name + 8) or false
        if len >= enough or (first and len >= #first and follows) then
            local score = len * 2 + (follows and 1 or 0)
            spots[#spots + 1] = { at = at, len = len, score = score, follows = follows }
            if score > bestScore then bestScore = score end
        end
        from = at + 1
    end
    local after = GetLocale and GetLocale() == "koKR"
    local function number(s)
        if after then return numberAfter(text, s.at + s.len) end
        return numberBefore(text, s.at)
    end
    -- The name may come up more than once ("... samples of Morrowgrain. Bring 10 Morrowgrain").
    for _, s in ipairs(spots) do
        if s.score == bestScore then
            local n = number(s)
            if n then return n end
        end
    end
    -- The whole name, only in its plural: "10 Poussières d'or ... La Poussière d'or".
    local best, score = nil, -1
    for _, s in ipairs(spots) do
        if s.follows and s.score > score then
            local n = number(s)
            if n then best, score = n, s.score end
        end
    end
    return best
end
A.TextCount = textCount

-- What a quest asks for: whether anything besides items (creatures, objects,
-- reputation, a spell), and the items. A fresh table each time.
function A.Demands(qid)
    local q = Q.DB.QuestInfo(qid)
    local o = q and q.objectives
    local other, items = false, {}
    if type(o) ~= "table" then return other, items end
    for i, list in pairs(o) do
        if i ~= 3 and type(list) == "table" and next(list) then other = true end
    end
    for _, it in ipairs(type(o[3]) == "table" and o[3] or {}) do
        if type(it) == "table" and type(it[1]) == "number" then items[it[1]] = true end
    end
    return other, items
end

-- Another item the quest asks for is neither in the bags nor in the bank.
local function missesOther(qid, itemID) return Q.Allocate.MissesOther(qid, itemID) end

-- What the quest database leaves out: counts from Data\Counts.lua.
local function listedCount(qid, itemID)
    local c = Q.Knowledge.counts and Q.Knowledge.counts[qid]
    return c and c[itemID] or nil
end

-- A day of the year as the player's language writes it ("4.1.").
local function dayText(month, day)
    return (L["{m}/{d}"]:gsub("{m}", tostring(month)):gsub("{d}", tostring(day)))
end
A.DayText = dayText

-- The Darkmoon Faire, for a quest only its people give (accept) or take back (turnin).
local function faireFor(qid, action)
    return Q.DB.FaireOnly(qid, action == "accept" and "startedBy" or "finishedBy")
end

----------------------------------------------------------------------------
-- The analysis
----------------------------------------------------------------------------

local function analyzeItem(r, ctx)
    local info = Q.Inv.Info(r.id)   -- the game's word on the item
    local name = info.name
    local links = Q.DB.ItemLinks(r.id)
    -- The game's own word on starters and on what quests own.
    if r.starts then
        links[r.starts] = links[r.starts] or {}
        links[r.starts].b = true
    end
    for qid in pairs(Q.State.owns[r.id] or {}) do
        links[qid] = links[qid] or {}
        links[qid].w = true
    end
    -- Objective lines in the log that name the item: exact counts, and a link to learn.
    for _, o in ipairs(Q.State.QuestsNaming(name) or {}) do
        links[o.quest] = links[o.quest] or {}
        links[o.quest].l = true
        if o.need and o.need > 0 then Q.State.Learn(r.id, o.quest, o.need) end
    end
    if not inScope(r, info, links, ctx, Q.Facts.Choice(r.id)) then return nil end

    -- What the game, Knowledge.lua, the player and QuestieDB say (Engine\Facts.lua).
    local f = Q.Facts.Of(r, info)
    local item = {
        id = r.id, name = name, link = info.link or r.link, icon = info.icon or r.icon,
        quality = info.quality, classID = info.classID, pending = info.pending,
        bags = r.bags, bank = r.bank, slots = r.slots, bankSlots = r.bankSlots,
        stack = info.stack or 1, links = {}, facts = f,
    }
    -- Pieces of a bigger item, and items for something other than a quest.
    local piece, use, chosen = f.piece, f.uses, f.chosen
    -- plain: an ordinary item. ordinary: one whose repeatable quests are only offers.
    local plain = not isQuestItem(r, info) and not piece and not use
    local ordinary = not ctx.repeatables and plain

    -- counted: quests that matter for it. offered: a repeatable quest could still use it.
    local counted, offered, live = false, false, false
    for qid, rels in pairs(links) do
        local st = questStatus(qid)
        local best, bestWhy, bestRel
        for rel in pairs(rels) do
            local action, why = decide(rel, st, ctx)
            if not best or A.ORDER[action] < A.ORDER[best] then best, bestWhy, bestRel = action, why, rel end
        end
        local obj = Q.State.Objective(qid, name)
        -- (A line in the log without a count, 0, is no count.)
        local need = obj and (obj.need or 0) > 0 and obj.need or Q.State.KnownCount(qid, r.id) or listedCount(qid, r.id)
        local estimate = nil
        if not need and (bestRel == "o" or bestRel == "x") then
            estimate = textCount(st.info, name)
            -- One to a slot (a book, a tiara, a sealed letter): a quest asks for that one.
            if not estimate and not info.pending and info.stack == 1 then estimate = 1 end
        end
        -- The Darkmoon Faire's quests wait for the faire: to the bank until it
        -- comes (in the bags, while the quest is in the log).
        if best == "accept" or best == "turnin" then
            local f = faireFor(qid, best)
            if f and not f.on then
                bestWhy = string.format(L["%s is only at the Darkmoon Faire - next: %s to %s, %s."], "\"" .. st.title .. "\"",
                    dayText(f.month, f.day), dayText(f.month, f.last), Q.DB.AreaName(f.area) or "?")
                -- (A quest in the log gets its count below, like any other.)
                if best == "accept" and need and need > 0 then
                    bestWhy = bestWhy .. " " .. string.format(L["%d of %d."], math.min(item.bags + item.bank, need), need)
                end
                best = best == "accept" and "bank" or "active"
            end
        end
        -- A holiday's quests wait for the holiday: nobody gives them out before.
        if best == "accept" or best == "bank" then
            local h = Q.DB.Holiday(st.info)
            if h and not h.on then
                best = "bank"
                bestWhy = string.format(L["%s waits for its holiday (around %s to %s)."], quoted(st),
                    dayText(h.from[1], h.from[2]), dayText(h.to[1], h.to[2]))
            end
        end
        local offer = ordinary and isOffer(qid, rels, st) or false
        if offer then
            if best ~= "delete" then offered = true end
        else
            counted = true
            if best ~= "delete" and best ~= "suggest" then live = true end
        end
        item.links[#item.links + 1] = {
            quest = qid, rel = bestRel, rels = rels, status = st, action = best, why = bestWhy,
            have = obj and obj.have, need = need, estimate = estimate, offer = offer,
        }
    end
    -- Only repeatable quests left for it: an ordinary item again, not QuestSweep's
    -- business. Never "can go" either, since such a quest could still use it.
    if ordinary and not chosen and next(links) and (not counted or (offered and not live)) then return nil end
    f.live = live
    table.sort(item.links, function(a, b)
        if a.offer ~= b.offer then return b.offer end
        if A.ORDER[a.action] ~= A.ORDER[b.action] then return A.ORDER[a.action] < A.ORDER[b.action] end
        -- Of several quests for later, one behind another quest comes last.
        local la, lb = a.status.state == "locked", b.status.state == "locked"
        if la ~= lb then return lb end
        return a.quest < b.quest
    end)

    local top = item.links[1]
    if top then
        item.action, item.why, item.quest = top.action, top.why, top.quest
        local have = Q.Allocate.Stock(item)
        if top.action == "active" and top.need and top.need > 0 then
            item.why = item.why .. " " .. string.format(L["%d of %d."], math.min(have, top.need), top.need)
        elseif top.action == "accept" then
            local need = Q.Allocate.Asks(top)
            local quest = "\"" .. top.status.title .. "\""
            local other = A.Demands(top.quest)
            if need and have < need then
                local of = top.need and tostring(need) or string.format(L["about %d"], need)
                if top.status.repeatable then
                    -- Nothing to hand in yet: no stop on the route until there are enough.
                    item.why = string.format(L["Not enough yet for %s: %d of %s."], quest, have, of)
                else
                    item.why = string.format(L["Take %s: you have %d of %s."], quest, have, of)
                end
            elseif missesOther(top.quest, r.id) then
                item.why = string.format(L["Not all of what %s asks for is there yet."], quest)
            elseif not need and (top.rel == "o" or top.rel == "x" or top.rel == "l") then
                -- How many it asks for is unknown here: the quest giver's window shows it.
                item.why = string.format(L["For %s - how many it takes shows at the quest giver."], quest)
            elseif other and (top.rel == "o" or top.rel == "x" or top.rel == "l") then
                -- Creatures to kill or the like: more to do than bring it.
                item.why = string.format(L["Belongs to %s - take the quest."], quest)
            end
        end
        -- At the Darkmoon Faire: how long it is still in town.
        if item.action == "accept" or item.action == "turnin" then
            local f = faireFor(top.quest, item.action)
            if f and f.on then
                item.why = item.why .. " " .. string.format(L["The Darkmoon Faire is there until %s (%s)."],
                    dayText(f.month, f.last), Q.DB.AreaName(f.area) or "?")
            end
        end
    elseif r.starts then
        item.action, item.why, item.quest = "review", L["The game says this starts a quest QuestSweep doesn't know."], r.starts
    else
        -- No quest QuestSweep knows asks for it. That is no proof it is junk: WoW Forever
        -- adds quests the database doesn't have. Never deleted or sold on a guess: it
        -- waits in the bank, where it is safe and out of the bags.
        item.unknown = true
        item.action = "bank"
        if Q.DB.KnowsItem(r.id) then
            item.why = L["No quest QuestSweep knows uses it - it may belong to one new in WoW Forever. Don't delete it: bank it."]
        else
            item.why = L["QuestSweep doesn't know this item - it may be new in WoW Forever. Don't delete it: bank it."]
        end
    end

    if piece then
        local whole = Q.Inv.items[piece.into]
        local haveWhole = whole and (whole.bags + whole.bank) > 0
        local wholeName = Q.Inv.Info(piece.into).name
        local st = questStatus(piece.quest)
        -- all: every piece in the bags (ready to use); held / total: pieces anywhere.
        local all, held, total = true, 0, 0
        for pid, p in pairs(Q.Knowledge.pieces) do
            if p.into == piece.into then
                total = total + 1
                local pr = Q.Inv.items[pid]
                if not (pr and pr.bags > 0) then all = false end
                if pr and (pr.bags + pr.bank) > 0 then held = held + 1 end
            end
        end
        item.combine, item.unknown = nil, nil
        if haveWhole then
            item.action = "suggest"
            item.why = string.format(L["You already hold %s; these pieces would only make another."], wholeName)
        elseif st.state == "done" or st.state == "never" then
            item.action, item.pieceStatus = "delete", st
            item.why = string.format(L["A piece of %s, for a quest you can't do again."], wholeName)
        elseif st.grey and ctx.greyDelete then
            item.action = "suggest"
            item.why = string.format(L["A piece of %s, for a quest that is grey for you."], wholeName)
        elseif all then
            item.action, item.combine = "start", true
            item.why = string.format(L["Use it: the pieces make %s."], wholeName)
        elseif held == total then
            item.action = "review"
            item.why = string.format(L["All pieces of %s are here, some in the bank: take them out, then use one."], wholeName)
        else
            item.action = "bank"
            item.why = string.format(L["A piece of %s: %d of %d so far."], wholeName, held, total)
        end
        item.quest = item.quest or piece.quest
    elseif use and (not top or top.action == "delete" or top.action == "suggest") then
        -- Its quests are behind the player, its use isn't.
        item.unknown, item.quest = nil, nil
        local made = use.makes and Q.Inv.items[use.makes]
        if made and (made.bags + made.bank) > 0 then
            item.action = "suggest"
            item.why = use.note .. " " .. string.format(L["You already hold %s; this one would only make another."],
                Q.Inv.Info(use.makes).name or "?")
        else
            item.action = "bank"
            item.why = use.note .. " " .. L["Stays useful at any level. Don't delete it: bank it."]
        end
    end

    -- Trade goods stay in their own bag category, and neither they nor other ordinary
    -- items are ever "extra" (Q.Allocate): the rest has a use of its own.
    if not chosen and isGoods(r, info, ctx) then item.goods = true end
    item.plain = plain or nil
    item.venue, item.price = Q.Value.Venue(r, info)

    -- Money, doubts and the player's choice: one gate, in Engine\Facts.lua.
    item = Q.Facts.Gate(item, ctx)
    if not item then return nil end
    item.order = A.ORDER[item.action]
    return item
end

-- Everything at once. Fires "Analyzed" with the result.
function A.Run()
    wipe(status)
    local ctx = {
        greyDelete = Q.Setting("greyDelete") ~= false,
        sell = Q.Setting("sell") ~= false,
        tradeGoods = Q.Setting("tradeGoods") == true,
        repeatables = Q.Setting("repeatables") == true,
    }
    local items, byId, quests = {}, {}, {}
    for _, r in pairs(Q.Inv.items) do
        local item = analyzeItem(r, ctx)
        if item then
            items[#items + 1] = item
            byId[item.id] = item
            for _, l in ipairs(item.links) do
                local qe = quests[l.quest]
                if not qe then
                    qe = { id = l.quest, status = l.status, title = l.status.title, items = {} }
                    quests[l.quest] = qe
                end
                qe.items[#qe.items + 1] = { item = item, link = l }
            end
        end
    end

    -- Who gets which copies, with the quest givers where the player stands now.
    local place
    if Q.Plan and Q.Plan.Place then
        local from = Q.Plan.PlayerSpot()
        place = function(qid) return Q.Plan.Place(qid, from) end
    end
    local alloc = Q.Allocate.Run(items, quests, ctx, place)
    -- Waiting for a repeatable quest because something else it asks for is short:
    -- say that, not this item's count.
    for _, item in ipairs(items) do
        local top = item.links[1]
        if item.waiting and not item.override and top then
            local need = Q.Allocate.Asks(top)
            if not (need and Q.Allocate.Stock(item) < need) then
                item.why = string.format(L["Not all of what %s asks for is there yet."], "\"" .. top.status.title .. "\"")
            end
        end
    end

    local counts, bagCounts, bagSlots = {}, {}, {}
    local slotsUsed, freeing, inBags, pending = 0, 0, 0, false
    for _, item in ipairs(items) do
        counts[item.action] = (counts[item.action] or 0) + 1
        if item.pending then pending = true end
        -- Trade goods stay out of the slot counts: they aren't quest items.
        if item.bags > 0 and not item.goods then
            inBags = inBags + 1
            bagCounts[item.action] = (bagCounts[item.action] or 0) + 1
            bagSlots[item.action] = (bagSlots[item.action] or 0) + #item.slots
            slotsUsed = slotsUsed + #item.slots
            if item.action ~= "active" and item.action ~= "keep" and item.action ~= "review"
                and not (item.action == "accept" and item.waiting) then
                freeing = freeing + #item.slots
            end
        end
    end
    table.sort(items, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        local qa = a.quest and title(a.quest) or "~"
        local qb = b.quest and title(b.quest) or "~"
        if qa ~= qb then return qa < qb end
        if a.name ~= b.name then return (a.name or "") < (b.name or "") end
        return a.id < b.id
    end)
    A.result = {
        at = time and time() or 0,
        items = items, byId = byId, quests = quests, alloc = alloc,
        counts = counts, bagCounts = bagCounts, bagSlots = bagSlots,
        inBags = inBags, slotsUsed = slotsUsed, freeing = freeing,
        pending = pending,
        bankAt = Q.Inv.bankAt, bankSource = Q.Inv.bankSource, bankLive = Q.Inv.bankLive,
    }
    return A.result
end

-- Short label and colour per action, shared by every view.
A.LABEL = {
    turnin = L["Hand in"],
    start = L["Start quest"],
    active = L["In progress"],
    accept = L["Take quest"],
    bank = L["To the bank"],
    sell = L["Sell"],
    review = L["Check"],
    suggest = L["Can go"],
    delete = L["Delete"],
    keep = L["Kept"],
}

A.COLOR = {
    turnin = { 1.00, 0.82, 0.25 },
    start = { 1.00, 0.70, 0.20 },
    active = { 0.40, 0.70, 1.00 },
    accept = { 0.95, 0.85, 0.45 },
    bank = { 0.30, 0.85, 0.75 },
    sell = { 0.55, 0.88, 0.35 },
    review = { 0.70, 0.70, 0.75 },
    suggest = { 1.00, 0.55, 0.30 },
    delete = { 1.00, 0.35, 0.35 },
    keep = { 0.80, 0.72, 0.55 },
}
