-- How the copies in the bags and the bank go round the quests that want them.
-- Every count the advice and the plan rest on is made here, once: which quests to
-- take can be handed in, which items wait for more, what the route takes along,
-- and which copies are extra. Reads the analysed items; touches no frame.
--
-- Two questions, two rules, on purpose:
--   Can a quest be handed in?  Counts from the log, the quest window, the counts
--     list, and estimates from the quest text. Quests share the copies: one-time
--     quests first, then the nearest. The same quest from several quest givers is
--     one quest, at the nearest of them.
--   Is a copy extra?  Firm counts only, and only when no repeatable or later
--     quest could still want one. Bank copies count only when the bags alone are
--     enough. Trade goods, ordinary items, the player's own choice and anything
--     the facts leave in doubt (a key, a Use effect, a class the sources disagree on): never.

local _, Q = ...
if Q.off then return end

local Al = {}
Q.Allocate = Al

local TASK = { turnin = true, active = true, accept = true }
local LATER = { start = true, bank = true, review = true }
local FETCH = { turnin = true, accept = true, start = true, active = true }

-- Copies held, bags and bank.
local function stock(item) return item.bags + item.bank end
Al.Stock = stock

-- How many a quest asks for, as far as QuestSweep knows (an estimate will do); nil if it doesn't.
local function asks(link)
    local n = link and (link.need or link.estimate)
    return type(n) == "number" and n > 0 and n or nil
end
Al.Asks = asks

----------------------------------------------------------------------------
-- Extra copies
----------------------------------------------------------------------------

-- Firm need, extra copies in the bags, extra copies in the bank; nil when
-- anything leaves room for doubt.
local function extra(item)
    if item.action == "start" then
        if item.combine then return nil end
        local st = item.quest and Q.Analyze.QuestStatus(item.quest)
        if not st or st.repeatable or item.bags < 1 then return nil end
        return 1, item.bags - 1, item.bank
    end
    if not TASK[item.action] then return nil end
    local total = 0
    for _, l in ipairs(item.links) do
        if TASK[l.action] then
            -- A repeatable quest may want any number of them; so may an unknown count.
            if l.status.repeatable or not (l.need and l.need > 0) then return nil end
            total = total + l.need
        elseif LATER[l.action] then
            -- A quest for later may want copies too.
            return nil
        end
    end
    if total == 0 then return nil end
    return total, math.max(0, item.bags - total), item.bags >= total and item.bank or 0
end

----------------------------------------------------------------------------
-- Quests to take
----------------------------------------------------------------------------

-- Another item the quest asks for is neither in the bags nor in the bank.
local function missesOther(qid, itemID)
    local _, wanted = Q.Analyze.Demands(qid)
    for id in pairs(wanted) do
        local r = Q.Inv.items[id]
        if id ~= itemID and not (r and stock(r) > 0) then return true end
    end
    return false
end
Al.MissesOther = missesOther

-- The quests to take that the route could serve: the items they would bring
-- (only items whose own advice is "take the quest"), and where to take them.
local function offers(quests, place)
    local list = {}
    for qid, qe in pairs(quests) do
        local takes = {}
        for _, e in ipairs(qe.items) do
            if e.link.action == "accept" and e.item.action == "accept" and not e.link.offer then takes[#takes + 1] = e end
        end
        if #takes > 0 then
            local at = place and place(qid)
            -- No quest giver to go to: nothing the route can do with it.
            if at or not place then
                list[#list + 1] = {
                    quest = qid, takes = takes, place = at,
                    repeatable = qe.status and qe.status.repeatable or false,
                    d = at and at.d or math.huge,
                }
            end
        end
    end
    return list
end

-- short: fewer than a count it asks for, or an item it wants not there at all.
-- unsure: a count nobody knows, more to do than bring items, or an item it wants
-- there but kept for something else. full: everything there, for certain.
local function judge(o, have)
    local other, wanted = Q.Analyze.Demands(o.quest)
    local short, unsure = false, other
    for _, e in ipairs(o.takes) do
        local n = asks(e.link)
        if not n then unsure = true elseif have(e.item) < n then short = true end
        wanted[e.item.id] = nil
    end
    for id in pairs(wanted) do
        local r = Q.Inv.items[id]
        if r and stock(r) > 0 then unsure = true else short = true end
    end
    if short then return "short" end
    if unsure then return "unsure" end
    return "full"
end

----------------------------------------------------------------------------
-- From the bank
----------------------------------------------------------------------------

-- How many copies the bank gives back for the quests; nil for every one.
-- A quest item has no other use: all of it comes (a repeatable quest takes it
-- again and again). Trade goods and other ordinary items come only as many as
-- the quests in the log and the quests the route takes ask for, once each: a
-- quest for 7 leather leaves the other 233 in the bank. take: what the route's
-- quests to take use of it ({ n, unknown, again }), or nil.
local function fetchCount(item, take)
    if item.action == "start" then
        if item.combine then return nil end
        return math.max(0, math.min(item.bank, 1 - item.bags))
    end
    local total, unknown, again = 0, false, false
    if take then total, unknown, again = take.n, take.unknown or false, take.again or false end
    for _, l in ipairs(item.links) do
        if (l.action == "turnin" or l.action == "active") and not l.offer then
            local n = asks(l)
            if n then total = total + n else unknown = true end
            if l.status and l.status.repeatable then again = true end
        end
    end
    if not (item.goods or item.plain) and (unknown or again) then return nil end
    return math.max(0, math.min(item.bank, total - item.bags))
end

----------------------------------------------------------------------------
-- All of it
----------------------------------------------------------------------------

-- items: the analysed items; quests: [questID] = { status, items = { {item, link} } };
-- ctx: Analyze's settings; place(questID) -> { who, spot, inside, d } or nil, where
-- the quest is taken (without it, every quest counts as reachable and as far as any).
-- Sets item.need, item.surplus, item.bankSurplus, item.surplusVenue, item.waiting, item.fetch.
-- Returns { order = offers the route serves, in turn, with .status; routed = [item] = true;
-- status = [questID] = "full" | "short" | "unsure"; fetch = [item] = true: copies the
-- bank has to give back for the quests }.
function Al.Run(items, quests, ctx, place)
    local alloc = { order = {}, routed = {}, status = {}, fetch = {} }

    -- Quests to take: one per title and items, at the nearest quest giver.
    local list = offers(quests, place)
    local nearest = {}
    for _, o in ipairs(list) do
        local ids = {}
        for _, e in ipairs(o.takes) do ids[#ids + 1] = e.item.id end
        table.sort(ids)
        o.key = Q.Analyze.Title(o.quest) .. ":" .. table.concat(ids, ",")
        local n = nearest[o.key]
        if not n or o.d < n.d or (o.d == n.d and o.quest < n.quest) then nearest[o.key] = o end
    end
    -- One-time quests first, then the nearest: each takes its share in turn.
    table.sort(list, function(a, b)
        if a.repeatable ~= b.repeatable then return b.repeatable end
        if a.d ~= b.d then return a.d < b.d end
        return a.quest < b.quest
    end)
    local left = {}
    local function have(item) return left[item] or stock(item) end
    local byKey = {}
    for _, o in ipairs(list) do
        if nearest[o.key] == o then
            o.status = judge(o, have)
            byKey[o.key] = o.status
            if o.status == "full" then
                for _, e in ipairs(o.takes) do left[e.item] = have(e.item) - asks(e.link) end
            end
            -- Too few for a repeatable quest: nothing to do there yet.
            if not (o.status == "short" and o.repeatable) then
                alloc.order[#alloc.order + 1] = o
                for _, e in ipairs(o.takes) do alloc.routed[e.item] = true end
            end
        end
    end
    for _, o in ipairs(list) do alloc.status[o.quest] = byKey[o.key] end
    -- What the quests the route takes use of each item, for the bank.
    local takes = {}
    for _, o in ipairs(alloc.order) do
        for _, e in ipairs(o.takes) do
            local t = takes[e.item] or { n = 0 }
            local n = asks(e.link)
            if n then t.n = t.n + n else t.unknown = true end
            if o.repeatable then t.again = true end
            takes[e.item] = t
        end
    end

    for _, item in ipairs(items) do
        -- Extra copies, firm counts only.
        local need, surplus, bankSurplus = extra(item)
        item.need = need
        if item.goods or item.plain or item.override then surplus, bankSurplus = nil, nil end
        -- Extras are deleted: only when nothing speaks against it (Engine\Facts.lua).
        if ((surplus or 0) > 0 or (bankSurplus or 0) > 0) and Q.Facts and Q.Facts.Unsure(item) then
            surplus, bankSurplus = nil, nil
        end
        item.surplus, item.bankSurplus = surplus, bankSurplus
        -- Extras that are worth money go to the sell step, not the delete step.
        if ctx.sell and item.venue and not item.override and ((surplus or 0) > 0 or (bankSurplus or 0) > 0) then
            item.surplusVenue = item.venue
        end

        -- Too few for every quest that could take it, all of them repeatable: it stays.
        item.waiting = nil
        if item.action == "accept" then
            local waiting = false
            for _, l in ipairs(item.links) do
                if l.action == "accept" and not l.offer then
                    local st = alloc.status[l.quest]
                    local short
                    if st then
                        short = st == "short"
                    else
                        local n = asks(l)
                        short = (n and stock(item) < n) or missesOther(l.quest, item.id)
                    end
                    if not (l.status.repeatable and short) then waiting = false break end
                    waiting = true
                end
            end
            item.waiting = waiting or nil
        end

        -- From the bank for the quests: what the bags lack. A quest to take that the
        -- route doesn't serve (too few yet) leaves its items where they are.
        item.fetch = nil
        if item.bank > 0 and FETCH[item.action] and not (item.action == "accept" and not alloc.routed[item])
            and not (need and item.bags >= need) then
            item.fetch = fetchCount(item, takes[item])
            if item.fetch == nil or item.fetch > 0 then alloc.fetch[item] = true end
        end
    end
    return alloc
end
