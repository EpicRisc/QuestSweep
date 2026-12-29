-- The plan: the analysis turned into steps a player can follow top to bottom,
-- and a route through every quest NPC and the bank in a sensible order. It is
-- made again with every change to the bags, so it always shows them as they are.
--
--   1 Delete      done quests, closed quests, extra copies
--   2 Decide      grey quests and items QuestSweep can't place
--   3 Start       starter items, used on the spot
--   4 Route       hand in and take quests, NPC by NPC, nearest first
--   5 Bank        deposit what waits for later, fetch what the route needs
--   6 Sell        what is worth money: auction house or merchant, never the bin
--   7 In progress quests still running, with where their items drop

local _, Q = ...
if Q.off then return end
local L = Q.L

local P = {}
Q.Plan = P

P.current = nil

----------------------------------------------------------------------------
-- Geometry
----------------------------------------------------------------------------

local worldCache = {}

-- continent, x, y in yards for a map point, or nil.
function P.World(map, x, y)
    if type(map) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return nil end
    local key = map .. ":" .. math.floor(x * 1000) .. ":" .. math.floor(y * 1000)
    local w = worldCache[key]
    if w == nil then
        w = false
        local get = Q.Fn("C_Map", "GetWorldPosFromMapPos")
        if get and CreateVector2D then
            local ok, continent, pos = pcall(get, map, CreateVector2D(x, y))
            if ok and continent and pos then
                local wx, wy = pos:GetXY()
                if type(wx) == "number" then w = { continent, wx, wy } end
            end
        end
        worldCache[key] = w
    end
    if not w then return nil end
    return w[1], w[2], w[3]
end

function P.PlayerSpot()
    local map = Q.Num(Q.Call("C_Map", "GetBestMapForUnit", "player"))
    if not map then return nil end
    local pos = Q.Call("C_Map", "GetPlayerMapPosition", map, "player")
    if not pos then return { map = map } end
    local x, y = pos:GetXY()
    if not (Q.Num(x) and Q.Num(y)) then return { map = map } end
    return { map = map, x = x, y = y }
end

-- Distance between two spots in yards; huge across continents, nil when unknown.
local FAR = 1e7
function P.Distance(a, b)
    if not (a and b and a.x and b.x) then return FAR end
    local ca, ax, ay = P.World(a.map, a.x, a.y)
    local cb, bx, by = P.World(b.map, b.x, b.y)
    if ca and cb then
        if ca ~= cb then return FAR end
        return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
    end
    if a.map == b.map then return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) * 1000 end
    return FAR / 2
end

function P.Continent(spot)
    if not (spot and spot.x) then return nil end
    return (P.World(spot.map, spot.x, spot.y))
end

-- The spot of an NPC or object nearest to a point (or the first).
function P.NearestSpot(kind, id, from)
    local spots, inside = Q.DB.Spots(kind, id)
    local best, bestD
    for _, s in ipairs(spots) do
        local d = from and P.Distance(from, s) or 0
        if not best or d < bestD then best, bestD = s, d end
    end
    return best, inside
end

----------------------------------------------------------------------------
-- Who starts and ends a quest
----------------------------------------------------------------------------

-- { kind, id, name } for the NPC or object that starts (ends) a quest.
local function people(field, qid, player)
    local q = Q.DB.QuestInfo(qid)
    local by = q and q[field]
    if type(by) ~= "table" then return {} end
    local out = {}
    for _, id in ipairs(by[1] or {}) do
        local faction = Q.DB.Npc(id, "friendlyToFaction")
        local letter = player.faction == "Horde" and "H" or "A"
        if faction == nil or faction == "" or (type(faction) == "string" and faction:find(letter, 1, true)) then
            out[#out + 1] = { kind = "npc", id = id, name = Q.DB.NpcName(id) }
        end
    end
    for _, id in ipairs(by[2] or {}) do
        out[#out + 1] = { kind = "object", id = id, name = Q.DB.ObjectName(id) }
    end
    return out
end

function P.Giver(qid) return people("startedBy", qid, Q.State.player) end
function P.Ender(qid) return people("finishedBy", qid, Q.State.player) end

-- The place to meet one of several NPCs: the nearest spot of any of them.
local function meet(list, from)
    local best, bestD, bestWho, inside, insideWho
    for _, who in ipairs(list) do
        local spot, inner = P.NearestSpot(who.kind, who.id, from)
        if spot then
            local d = P.Distance(from, spot)
            if not best or d < bestD then best, bestD, bestWho = spot, d, who end
        elseif inner and not inside then
            inside, insideWho = inner, who
        end
    end
    if best then return bestWho, best end
    return insideWho or list[1], nil, inside
end

----------------------------------------------------------------------------
-- Ordering stops: nearest neighbour, then 2-opt, keeping take-before-hand-in
----------------------------------------------------------------------------

-- stops: list with .spot (and .after: a stop that must come first). start: a spot or nil.
local function orderStops(stops, start)
    local n = #stops
    if n <= 1 then return { stops[1] } end
    -- Distances once: d[i][j] between stops, d0[i] from the start.
    local d, d0, idx = {}, {}, {}
    for i, a in ipairs(stops) do
        idx[a] = i
        d[i] = {}
        d0[i] = start and P.Distance(start, a.spot) or 0
    end
    for i = 1, n do
        for j = i + 1, n do
            local v = P.Distance(stops[i].spot, stops[j].spot)
            d[i][j], d[j][i] = v, v
        end
        d[i][i] = 0
    end
    local before = {}   -- before[i] = index that must come earlier
    for i, s in ipairs(stops) do before[i] = s.after and idx[s.after] or nil end

    -- Nearest neighbour, never taking a stop before the one it waits for.
    local order, used, cur = {}, {}, nil
    for _ = 1, n do
        local best, bestD
        for i = 1, n do
            if not used[i] and (not before[i] or used[before[i]]) then
                local dist = cur and d[cur][i] or d0[i]
                if not best or dist < bestD then best, bestD = i, dist end
            end
        end
        if not best then for i = 1, n do if not used[i] then best = i break end end end
        used[best] = true
        order[#order + 1] = best
        cur = best
    end

    -- 2-opt: reverse order[i..k] when it shortens the tour and keeps every
    -- waiting stop behind the one it waits for.
    local function cost(a, b)
        if not a then return d0[b] end
        if not b then return 0 end
        return d[a][b]
    end
    local improved, rounds = true, 0
    while improved and rounds < 30 do
        improved, rounds = false, rounds + 1
        for i = 1, n - 1 do
            for k = i + 1, n do
                local a, b, c, e = order[i - 1], order[i], order[k], order[k + 1]
                local delta = cost(a, c) + cost(b, e) - cost(a, b) - cost(c, e)
                if delta < -1 then
                    local inside, ok = {}, true
                    for m = i, k do inside[order[m]] = true end
                    for m = i, k do
                        local w = before[order[m]]
                        if w and inside[w] then ok = false break end
                    end
                    if ok then
                        local lo, hi = i, k
                        while lo < hi do
                            order[lo], order[hi] = order[hi], order[lo]
                            lo, hi = lo + 1, hi - 1
                        end
                        improved = true
                    end
                end
            end
        end
    end
    local out = {}
    for i, j in ipairs(order) do out[i] = stops[j] end
    return out
end

----------------------------------------------------------------------------
-- Building the plan
----------------------------------------------------------------------------

local function bagItems(items, pred)
    local out = {}
    for _, it in ipairs(items) do
        if it.bags > 0 and pred(it) then out[#out + 1] = it end
    end
    return out
end

local function bankItems(items, pred)
    local out = {}
    for _, it in ipairs(items) do
        if it.bank > 0 and pred(it) then out[#out + 1] = it end
    end
    return out
end

local function is(...)
    local set = {}
    for _, a in ipairs({ ... }) do set[a] = true end
    return function(it) return set[it.action] end
end

-- How many of an item a quest asks for, as far as QuestSweep knows; nil if it doesn't.
local function asks(link)
    local n = link and (link.need or link.estimate)
    return type(n) == "number" and n > 0 and n or nil
end

-- How many copies to fetch from the bank for the quests; nil for every one.
-- A quest item has no other use: all of it comes (a repeatable quest takes it
-- again and again). Trade goods and other ordinary items come only as many as
-- the quests in the log and on the route ask for, once each: a quest for 7
-- leather leaves the other 233 in the bank.
local function fetchCount(it, onRoute)
    if it.action == "start" then
        if it.combine then return nil end
        return math.max(0, math.min(it.bank, 1 - it.bags))
    end
    local total, unknown, again = 0, false, false
    for _, l in ipairs(it.links or {}) do
        local counts = l.action == "turnin" or l.action == "active" or (l.action == "accept" and onRoute[it])
        if counts and not l.offer then
            local n = asks(l)
            if n then total = total + n else unknown = true end
            if l.status and l.status.repeatable then again = true end
        end
    end
    if not (it.goods or it.plain) and (unknown or again) then return nil end
    return math.max(0, math.min(it.bank, total - it.bags))
end

-- Stops for hand-ins and quests to take. Also returns the items the route uses.
local function routeStops(result, from)
    local byPlace, stops, nowhere = {}, {}, {}
    local function stopAt(who, spot, inside)
        local key = who.kind .. ":" .. who.id
        local s = byPlace[key]
        if not s then
            s = {
                key = key, kind = who.kind, id = who.id, name = who.name or "?",
                spot = spot, inside = inside, handins = {}, takes = {}, items = {}, quests = {},
            }
            if spot then
                s.zone = Q.DB.AreaName(spot.area) or Q.DB.MapName(spot.map)
            elseif inside then
                s.zone = Q.DB.AreaName(inside)
            end
            byPlace[key] = s
            if spot then stops[#stops + 1] = s else nowhere[#nowhere + 1] = s end
        end
        return s
    end
    local used = {}
    local function addItem(s, item)
        used[item] = true
        for _, it in ipairs(s.items) do if it == item then return end end
        s.items[#s.items + 1] = item
    end
    local offers = {}
    for qid, qe in pairs(result.quests) do
        local hands, takes = {}, {}
        for _, e in ipairs(qe.items) do
            local item = e.item
            if e.link.action == "turnin" and item.action == "turnin" then hands[#hands + 1] = item end
            if e.link.action == "accept" and item.action == "accept" and not e.link.offer then takes[#takes + 1] = e end
        end
        if #hands > 0 then
            local who, spot, inside = meet(P.Ender(qid), from)
            if who then
                local s = stopAt(who, spot, inside)
                s.handins[#s.handins + 1] = qid
                s.quests[#s.quests + 1] = qid
                for _, it in ipairs(hands) do addItem(s, it) end
            end
        end
        if #takes > 0 then
            local who, spot, inside = meet(P.Giver(qid), from)
            if who then
                offers[#offers + 1] = {
                    quest = qid, takes = takes, who = who, spot = spot, inside = inside,
                    repeatable = qe.status and qe.status.repeatable or false,
                    d = spot and P.Distance(from, spot) or math.huge,
                }
            end
        end
    end

    -- The same quest from several quest givers (Scourgestones at three Argent
    -- officers): the items can go to one of them only, the nearest.
    local nearest = {}
    for _, o in ipairs(offers) do
        local ids = {}
        for _, e in ipairs(o.takes) do ids[#ids + 1] = e.item.id end
        table.sort(ids)
        o.key = Q.Analyze.Title(o.quest) .. ":" .. table.concat(ids, ",")
        local n = nearest[o.key]
        if not n or o.d < n.d or (o.d == n.d and o.quest < n.quest) then nearest[o.key] = o end
    end
    -- One-time quests first, then the nearest: each takes its share of the items.
    table.sort(offers, function(a, b)
        if a.repeatable ~= b.repeatable then return b.repeatable end
        if a.d ~= b.d then return a.d < b.d end
        return a.quest < b.quest
    end)
    local left = {}
    local function have(item) return left[item] or (item.bags + item.bank) end
    for _, o in ipairs(offers) do
        if nearest[o.key] == o then
            -- short: fewer than a known count, or an item it asks for not there at all.
            -- unsure: a count QuestSweep doesn't know, or more to do than bring items.
            local other, wanted = Q.Analyze.Demands(o.quest)
            local short, unsure = false, other
            for _, e in ipairs(o.takes) do
                local n = asks(e.link)
                if not n then unsure = true elseif have(e.item) < n then short = true end
                wanted[e.item.id] = nil
            end
            -- The quest's other items: missing, or there but busy elsewhere.
            for id in pairs(wanted) do
                local r = Q.Inv.items[id]
                if r and r.bags + r.bank > 0 then unsure = true else short = true end
            end
            -- Too few for a repeatable quest: nothing to do there yet.
            if not (short and o.repeatable) then
                local qid, who, spot = o.quest, o.who, o.spot
                local s = stopAt(who, spot, o.inside)
                s.takes[#s.takes + 1] = qid
                s.quests[#s.quests + 1] = qid
                for _, e in ipairs(o.takes) do addItem(s, e.item) end
                -- Enough for certain: hand it in right away. Otherwise the quest is
                -- only taken, and its log entry (or the quest window) shows the count.
                if not short and not unsure then
                    for _, e in ipairs(o.takes) do left[e.item] = have(e.item) - asks(e.link) end
                    -- Handed in elsewhere: a second stop, after this one.
                    local enders = P.Ender(qid)
                    local same = false
                    for _, e in ipairs(enders) do if e.kind == who.kind and e.id == who.id then same = true end end
                    if not same and enders[1] then
                        local ew, espot, einside = meet(enders, spot or from)
                        if ew then
                            local es = stopAt(ew, espot, einside)
                            es.handins[#es.handins + 1] = qid
                            es.quests[#es.quests + 1] = qid
                            es.after = es.after or s
                            for _, e in ipairs(o.takes) do addItem(es, e.item) end
                        end
                    else
                        s.handins[#s.handins + 1] = qid
                    end
                end
            end
        end
    end
    return stops, nowhere, used
end

local function bankerStop(near, reason)
    local best, bestD
    for _, id in ipairs(Q.DB.Bankers(Q.State.player.faction)) do
        local spot = P.NearestSpot("npc", id, near)
        if spot then
            local d = P.Distance(near, spot)
            if not best or d < bestD then
                best, bestD = { key = "bank:" .. id, kind = "npc", id = id, name = Q.DB.NpcName(id) or L["Banker"], spot = spot, bank = reason,
                    handins = {}, takes = {}, items = {}, quests = {} }, d
            end
        end
    end
    if best then best.zone = Q.DB.AreaName(best.spot.area) or Q.DB.MapName(best.spot.map) end
    return best
end

-- The nearest auctioneer of the player's side (or a neutral one).
local function auctionStop(near)
    local best, bestD
    for _, id in ipairs(Q.DB.Auctioneers(Q.State.player.faction)) do
        local spot = P.NearestSpot("npc", id, near)
        if spot then
            local d = P.Distance(near, spot)
            if not best or d < bestD then
                best, bestD = { key = "ah:" .. id, kind = "npc", id = id, name = Q.DB.NpcName(id) or L["Auctioneer"], spot = spot, auction = true,
                    handins = {}, takes = {}, items = {}, quests = {} }, d
            end
        end
    end
    if best then best.zone = Q.DB.AreaName(best.spot.area) or Q.DB.MapName(best.spot.map) end
    return best
end

-- Orders stops continent by continent, starting where the player stands.
local function orderRoute(stops, from)
    local groups, groupOrder = {}, {}
    for _, s in ipairs(stops) do
        local c = P.Continent(s.spot) or ("map" .. s.spot.map)
        if not groups[c] then groups[c] = {} groupOrder[#groupOrder + 1] = c end
        table.insert(groups[c], s)
    end
    local here = P.Continent(from)
    table.sort(groupOrder, function(a, b)
        if a == here then return true end
        if b == here then return false end
        return #groups[a] > #groups[b]
    end)
    local out, cur = {}, from
    for _, c in ipairs(groupOrder) do
        local part = orderStops(groups[c], cur)
        for _, s in ipairs(part) do out[#out + 1] = s end
        cur = out[#out] or cur
    end
    return out
end

function P.Build(result)
    result = result or Q.Analyze.result
    if not result then return nil end
    local items = result.items
    local from = P.PlayerSpot()

    local plan = { result = result, steps = {}, at = result.at }

    -- 1 Delete
    local deletes = bagItems(items, is("delete"))
    local surplus = {}
    for _, it in ipairs(items) do
        if it.bags > 0 and (it.surplus or 0) > 0 and it.action ~= "delete" and not it.surplusVenue then surplus[#surplus + 1] = it end
    end
    plan.steps[#plan.steps + 1] = {
        key = "delete", items = deletes, surplus = surplus,
        title = L["Delete"],
        sub = L["Done or closed quests. Gone for good, nothing lost."],
    }

    -- 2 Decide
    plan.steps[#plan.steps + 1] = {
        key = "decide", items = bagItems(items, is("suggest", "review")),
        title = L["Decide"],
        sub = L["Grey quests and open questions. QuestSweep suggests, you choose."],
    }

    -- 3 Start
    plan.steps[#plan.steps + 1] = {
        key = "start", items = bagItems(items, is("start")),
        title = L["Start quests"],
        sub = L["These items start a quest. Use them right here."],
    }

    -- The route's quest stops first: the bank step fetches what they use.
    local stops, nowhere, onRoute = routeStops(result, from)

    -- 5 Bank (built before the route: the route may begin at the bank)
    local deposit = bagItems(items, is("bank"))
    -- Fetch only what the bags don't already hold enough of.
    local needed = is("turnin", "accept", "start", "active")
    -- and what is to be sold: it has to come out of the bank first.
    local fetch = bankItems(items, function(it)
        it.fetch = nil
        if it.action == "sell" then return true end
        if (it.bankSurplus or 0) > 0 and it.surplusVenue then return true end
        -- A quest to take that isn't on the route (too few yet) leaves it in the bank.
        if it.action == "accept" and not onRoute[it] then return false end
        if not needed(it) or (it.need and it.bags >= it.need) then return false end
        it.fetch = fetchCount(it, onRoute)
        return it.fetch == nil or it.fetch > 0
    end)
    local purge = bankItems(items, is("delete", "suggest"))
    for _, it in ipairs(items) do
        if it.bank > 0 and (it.bankSurplus or 0) > 0 and not it.surplusVenue and it.action ~= "delete" and it.action ~= "suggest" then
            purge[#purge + 1] = it
        end
    end
    local bankStep = {
        key = "bank", items = deposit, fetch = fetch, purge = purge,
        title = L["Bank"],
        sub = L["Deposit what waits for later, fetch what the route needs."],
    }

    -- 4 Route
    local ordered = orderRoute(stops, from)
    if #fetch > 0 or #deposit > 0 or #purge > 0 then
        local near = (#fetch > 0 and from) or ordered[#ordered] and ordered[#ordered].spot or from
        local bank = bankerStop(near, #fetch > 0 and "fetch" or "deposit")
        if bank then
            bank.items = {}
            for _, it in ipairs(fetch) do bank.items[#bank.items + 1] = it end
            for _, it in ipairs(deposit) do bank.items[#bank.items + 1] = it end
            if #fetch > 0 then table.insert(ordered, 1, bank) else ordered[#ordered + 1] = bank end
            bankStep.stop = bank
        end
    end

    -- 6 Sell: auction house for what players buy, a merchant for the rest.
    local sells = bagItems(items, is("sell"))
    local sellSurplus = {}
    for _, it in ipairs(items) do
        if it.bags > 0 and (it.surplus or 0) > 0 and it.surplusVenue and it.action ~= "sell" then sellSurplus[#sellSurplus + 1] = it end
    end
    local auction, vendor = {}, {}
    local function sort(it, venue)
        if venue == "vendor" then vendor[#vendor + 1] = it else auction[#auction + 1] = it end
    end
    for _, it in ipairs(sells) do sort(it, it.venue) end
    for _, it in ipairs(sellSurplus) do sort(it, it.surplusVenue) end
    local sellBank = bankItems(items, is("sell"))
    -- What it all brings, bank copies included, where a price is known.
    local value = 0
    for _, it in ipairs(items) do
        if it.price then
            if it.action == "sell" then value = value + it.price * (it.bags + it.bank)
            elseif it.surplusVenue then value = value + it.price * ((it.surplus or 0) + (it.bankSurplus or 0)) end
        end
    end
    local sellStep = {
        key = "sell", items = sells, surplus = sellSurplus, auction = auction, vendor = vendor,
        inBank = sellBank, value = value,
        title = L["Sell"],
        sub = L["Worth money: to the auction house or a merchant, not the bin."],
    }
    -- An auctioneer on the route: right after the banker, else first.
    local needAH = #auction > 0
    for _, it in ipairs(sellBank) do if it.venue ~= "vendor" then needAH = true end end
    if needAH then
        local bank = bankStep.stop
        local ah = auctionStop(bank and bank.spot or from)
        if ah then
            for _, it in ipairs(auction) do ah.items[#ah.items + 1] = it end
            for _, it in ipairs(sellBank) do
                if it.venue ~= "vendor" and it.bags == 0 then ah.items[#ah.items + 1] = it end
            end
            local at = 1
            for i, s in ipairs(ordered) do if s == bank then at = i + 1 end end
            table.insert(ordered, at, ah)
            sellStep.stop = ah
        end
    end

    for i, s in ipairs(ordered) do s.index = i end
    plan.route = { stops = ordered, nowhere = nowhere, from = from }
    plan.steps[#plan.steps + 1] = {
        key = "route", stops = ordered, nowhere = nowhere,
        title = L["Route"],
        sub = L["Hand in and take quests, nearest first."],
    }
    plan.steps[#plan.steps + 1] = bankStep
    plan.steps[#plan.steps + 1] = sellStep

    -- 7 In progress
    local active, seen = {}, {}
    for _, it in ipairs(items) do
        if it.action == "active" and it.quest and not seen[it.quest] then
            seen[it.quest] = true
            local qe = result.quests[it.quest]
            local st = qe and qe.status
            local entry = { quest = it.quest, title = st and st.title, status = st, items = {} }
            for _, e in ipairs(qe and qe.items or {}) do
                if e.item.action == "active" then entry.items[#entry.items + 1] = e end
            end
            entry.abandon = st and (st.grey or st.state == "failed")
            active[#active + 1] = entry
        end
    end
    table.sort(active, function(a, b) return (a.title or "") < (b.title or "") end)
    plan.steps[#plan.steps + 1] = {
        key = "active", quests = active, items = bagItems(items, is("active")),
        title = L["In progress"],
        sub = L["Still needed. Finish these quests and their items go with them."],
    }

    -- Counts for each step and for the header.
    for _, step in ipairs(plan.steps) do
        local n = 0
        if step.key == "route" then
            n = #step.stops
        elseif step.key == "bank" then
            n = #step.items + #step.fetch + #step.purge
        elseif step.key == "active" then
            n = #step.quests
        else
            n = #step.items + #(step.surplus or {})
        end
        step.count = n
        step.done = n == 0
    end
    plan.byKey = {}
    for _, step in ipairs(plan.steps) do plan.byKey[step.key] = step end
    P.current = plan
    return plan
end

-- Where an active item drops: NPC names with their zone, nearest first.
function P.DropPlaces(itemID, from, max)
    local npcs, objects = Q.DB.DropSources(itemID)
    local out = {}
    for _, id in ipairs(npcs) do
        local spot = P.NearestSpot("npc", id, from)
        out[#out + 1] = { kind = "npc", id = id, name = Q.DB.NpcName(id), spot = spot, d = P.Distance(from, spot) }
    end
    for _, id in ipairs(objects) do
        local spot = P.NearestSpot("object", id, from)
        out[#out + 1] = { kind = "object", id = id, name = Q.DB.ObjectName(id), spot = spot, d = P.Distance(from, spot) }
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    for i = (max or 3) + 1, #out do out[i] = nil end
    for _, o in ipairs(out) do
        o.zone = o.spot and (Q.DB.AreaName(o.spot.area) or Q.DB.MapName(o.spot.map)) or select(1, Q.DB.ZoneOf(o.kind, o.id))
    end
    return out
end
