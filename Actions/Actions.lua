-- Doing things: deleting (one stack per click, the client's rule), moving
-- items in and out of the bank (a step at a time while it is open), choices
-- the player makes per item, abandoning a quest. Also keeps the analysis
-- fresh as bags, quest log and bank change.

local _, Q = ...
if Q.off then return end
local L = Q.L

local X = {}
Q.Act = X

X.STEP = 0.25
X.busy = nil      -- "bank" while a bank move runs

----------------------------------------------------------------------------
-- Refresh
----------------------------------------------------------------------------

local logDirty = true
local lastDeletable = nil

-- An item the game is still loading (right after login) counts as known: what comes of it
-- is no news.
local function deletableSet(result)
    local set = {}
    for _, it in ipairs(result.items) do
        if it.bags > 0 and (it.action == "delete" or it.doubt == "loading") then set[it.id] = it end
    end
    return set
end

-- New items that just became deletable: one line in chat.
local function notify(result)
    local now = deletableSet(result)
    if lastDeletable and Q.Setting("notify") ~= false then
        local new = {}
        for id, it in pairs(now) do
            if not lastDeletable[id] and it.action == "delete" then new[#new + 1] = it.link or it.name end
        end
        if #new > 0 and not (Q.UI and Q.UI.IsOpen and Q.UI.IsOpen()) then
            local shown = {}
            for i = 1, math.min(3, #new) do shown[i] = new[i] end
            local more = #new > 3 and string.format(L[" and %d more"], #new - 3) or ""
            Q.Print(string.format(L["Can go now: %s%s. Open with /qs."], table.concat(shown, ", "), more))
        end
    end
    lastDeletable = now
end

function X.Refresh()
    if not (Q.DB.ready and Q.db) then return end
    Q.State.ReadPlayer()
    if not Q.State.CompletedKnown() then Q.State.ReadCompleted() end
    if logDirty then
        logDirty = false
        Q.State.ReadLog()
    end
    Q.Inv.Scan()
    local result = Q.Analyze.Run()
    Q.Plan.Build(result)
    notify(result)
    Q.Fire("Analyzed", result)
end

function X.Soon(delay)
    Q.Debounce("refresh", delay or 0.3, X.Refresh)
end

function X.LogChanged()
    logDirty = true
    X.Soon(0.5)
end

local function start()
    if not Q.DB.Init() then
        Q.Fire("Failed", Q.DB.error)
        return
    end
    Q.State.ReadPlayer()
    Q.State.ReadCompleted()
    Q.DB.BuildIndex(function()
        logDirty = true
        X.Refresh()
    end)
end

Q.OnStart(function()
    -- The quest log fills a moment after login.
    C_Timer.After(1, start)
end)

Q.RegisterEvent("BAG_UPDATE_DELAYED", function() X.Soon(0.3) end)
Q.RegisterEvent("QUEST_LOG_UPDATE", function() X.LogChanged() end)
Q.RegisterEvent("QUEST_ACCEPTED", function() X.LogChanged() end)
Q.RegisterEvent("QUEST_REMOVED", function() X.LogChanged() end)
Q.RegisterEvent("QUEST_TURNED_IN", function(_, questID)
    Q.State.MarkDone(Q.Num(questID))
    X.LogChanged()
    Q.Debounce("handedIn", 8, function()
        if Q.State.CheckHandedIn() then X.Soon(0.1) end
    end)
end)
-- At a quest giver: the quest window shows how many items a hand-in takes.
Q.RegisterEvent("QUEST_PROGRESS", function()
    if Q.State.ReadQuestWindow() then X.Soon(0.3) end
end)
Q.RegisterEvent("PLAYER_LEVEL_UP", function() X.Soon(1) end)
-- Quests open and close with reputation.
Q.RegisterEvent("UPDATE_FACTION", function() X.Soon(2) end)
-- And with a profession's rank.
Q.RegisterEvent("SKILL_LINES_CHANGED", function() X.Soon(2) end)
-- Another zone: other quest givers are the nearest now. (Opening the window asks again anyway.)
Q.RegisterEvent("ZONE_CHANGED_NEW_AREA", function()
    if Q.UI and Q.UI.IsOpen() then X.Soon(1) end
end)
Q.Listen("BankOpened", function() X.Soon(0.1) end)
Q.Listen("BankClosed", function() X.Soon(0.1) end)
Q.Listen("ItemInfo", function() X.Soon(0.2) end)
Q.Listen("SettingChanged", function() X.Soon(0.1) end)
Q.Listen("MerchantOpened", function() X.Soon(0.1) end)
Q.Listen("MerchantClosed", function() X.Soon(0.1) end)
Q.Listen("AuctionClosed", function() X.Soon(0.1) end)
Q.Listen("PricesChanged", function() X.Soon(0.2) end)
-- At the auction house: fresh prices for what is to be sold there.
Q.Listen("AuctionOpened", function()
    X.Soon(0.1)
    local plan = Q.Plan.current
    local step = plan and plan.byKey.sell
    local ids = {}
    for _, it in ipairs(step and step.auction or {}) do ids[#ids + 1] = it.id end
    if #ids > 0 then
        C_Timer.After(1, function() Q.Value.Request(ids, function() X.Soon(0.1) end) end)
    end
end)

----------------------------------------------------------------------------
-- Deleting: one stack per click
----------------------------------------------------------------------------

local function cursor()
    local kind, id = GetCursorInfo()
    return kind, Q.Num(id)
end

-- The smallest stack of an item somewhere, so extra copies go a stack at a time.
local function findStack(id, where, wantSmall)
    local ids = where == "bank" and Q.Inv.BankIDs() or Q.Inv.BagIDs()
    local best
    for _, bag in ipairs(ids) do
        local n = Q.Num(Q.Call("C_Container", "GetContainerNumSlots", bag)) or 0
        for slot = 1, n do
            local c = Q.Call("C_Container", "GetContainerItemInfo", bag, slot)
            if type(c) == "table" and Q.Num(c.itemID) == id then
                local count = Q.Num(c.stackCount) or 1
                local s = { bag = bag, slot = slot, count = count, locked = c.isLocked == true }
                if not wantSmall then return s end
                if not best or count < best.count then best = s end
            end
        end
    end
    return best
end

local function stacksOf(id, where)
    local ids = where == "bank" and Q.Inv.BankIDs() or Q.Inv.BagIDs()
    local out = {}
    for _, bag in ipairs(ids) do
        local n = Q.Num(Q.Call("C_Container", "GetContainerNumSlots", bag)) or 0
        for slot = 1, n do
            local c = Q.Call("C_Container", "GetContainerItemInfo", bag, slot)
            if type(c) == "table" and Q.Num(c.itemID) == id then
                out[#out + 1] = { bag = bag, slot = slot, count = Q.Num(c.stackCount) or 1, locked = c.isLocked == true }
            end
        end
    end
    return out
end

-- Whether an entry may still go. The dialog may have been open for a while: a quest taken
-- meanwhile can need the item again. entry.action is the advice the entry was made with
-- (without one, nothing is checked). Extra copies: no more than are extra now.
local function stillGoes(entry)
    if not entry.action then return true end
    local result = Q.Analyze.result
    local now = result and result.byId[entry.id]
    if not now then return false end
    if now.action == "delete" or now.action == "suggest" then return true end
    if entry.left then
        local extra = (entry.where == "bank" and now.bankSurplus or entry.where ~= "bank" and now.surplus) or 0
        entry.left = math.min(entry.left, extra)
        return extra > 0
    end
    return now.action == entry.action
end

-- Deletes one stack of entry.id from entry.where ("bags" or "bank"). With
-- entry.left set, only that many copies in all (extra copies), splitting a
-- stack when needed. Must run inside a click. Returns true when something
-- went; entry.left and entry.done tell what remains, entry.kept that the advice
-- has changed and it stays.
function X.DeleteOne(entry)
    if Q.InCombat() then return false, L["Not in a fight."] end
    if entry.where == "bank" and not Q.Inv.CanSeeBank() then return false, L["Open the bank first."] end
    if GetCursorInfo() then ClearCursor() end
    -- A stack deleted a moment ago still sits in its slot, locked, until the
    -- server answers: count and choose among the others.
    local stacks, free = stacksOf(entry.id, entry.where), {}
    for _, st in ipairs(stacks) do if not st.locked then free[#free + 1] = st end end
    if #stacks == 0 then
        entry.done = true
        return false, L["Already gone."]
    end
    if #free == 0 then return false, L["The item is busy - click again."] end
    if not stillGoes(entry) then
        entry.done, entry.kept = true, true
        return false, L["The advice for it has changed: it stays."]
    end
    local s = free[1]
    if entry.left then
        for _, f in ipairs(free) do if f.count < s.count then s = f end end
    end
    local split = entry.left and entry.left < s.count
    if split then
        C_Container.SplitContainerItem(s.bag, s.slot, entry.left)
    else
        C_Container.PickupContainerItem(s.bag, s.slot)
    end
    local kind, id = cursor()
    if kind ~= "item" or id ~= entry.id then
        ClearCursor()
        return false, L["Couldn't pick the item up - click again."]
    end
    DeleteCursorItem()
    local gone = split and entry.left or s.count
    Q.Log.Add(entry, gone, entry.left ~= nil)
    if entry.left then
        entry.left = entry.left - gone
        if entry.left <= 0 then entry.done = true end
    elseif #free == 1 then
        entry.done = true
    end
    local stats = Q.char.stats
    stats.deleted = (stats.deleted or 0) + 1
    return true, gone
end

-- A queue of deletions, worked through one click at a time.
-- entries: { id, where, left?, action?, name, link, icon }
function X.NewQueue(entries)
    local q = { list = {}, pos = 1, deleted = 0 }
    for _, e in ipairs(entries) do q.list[#q.list + 1] = e end
    function q.Current()
        while q.list[q.pos] and q.list[q.pos].done do q.pos = q.pos + 1 end
        return q.list[q.pos]
    end
    function q.Left()
        local n = 0
        for i = q.pos, #q.list do if not q.list[i].done then n = n + 1 end end
        return n
    end
    function q.Next()
        local e = q.Current()
        if not e then return false end
        local ok, info = X.DeleteOne(e)
        if ok then q.deleted = q.deleted + 1 end
        -- One stack per click: an item with more stacks stays current.
        return ok, info, e
    end
    return q
end

-- The deletion entries for a set of plan items.
function X.DeleteEntries(items, opts)
    opts = opts or {}
    local out = {}
    for _, it in ipairs(items) do
        if opts.surplus then
            if (it.surplus or 0) > 0 then
                out[#out + 1] = { id = it.id, where = "bags", left = it.surplus, action = it.action, name = it.name, link = it.link, icon = it.icon }
            end
        elseif opts.where == "bank" then
            if it.bank > 0 then
                local left = (it.action ~= "delete" and it.action ~= "suggest") and it.bankSurplus or nil
                out[#out + 1] = { id = it.id, where = "bank", left = left, action = it.action, name = it.name, link = it.link, icon = it.icon }
            end
        elseif it.bags > 0 then
            out[#out + 1] = { id = it.id, where = "bags", action = it.action, name = it.name, link = it.link, icon = it.icon }
        end
    end
    return out
end

----------------------------------------------------------------------------
-- The bank: moves run on their own, a step at a time
----------------------------------------------------------------------------

local function bankType()
    return Enum and Enum.BankType and Enum.BankType.Character
end

-- The stack to take of an item: with left, the biggest that fits into it, else
-- the smallest bigger one (to split); a stack still on its way counts last.
local function pickStack(id, where, left)
    local fits, bigger, busy
    for _, s in ipairs(stacksOf(id, where)) do
        if s.locked then
            busy = busy or s
        elseif s.count <= left then
            if not fits or s.count > fits.count then fits = s end
        elseif not bigger or s.count < bigger.count then
            bigger = s
        end
    end
    return fits or bigger or busy
end

-- Part of a stack into an empty slot. true once it sits there.
local function splitInto(s, id, n, to)
    local free = Q.Inv.FreeSlots(to)[1]
    if not free then return false end
    if GetCursorInfo() then ClearCursor() end
    Q.Call("C_Container", "SplitContainerItem", s.bag, s.slot, n)
    local kind, held = cursor()
    if kind ~= "item" or held ~= id then
        if kind then ClearCursor() end
        return false
    end
    Q.Call("C_Container", "PickupContainerItem", free.bag, free.slot)
    if GetCursorInfo() then
        -- It didn't land: back where it came from.
        ClearCursor()
        return false
    end
    return true
end

-- Moves the items to the bank (to = "bank") or the bags: every copy, or to the
-- bags only it.fetch copies when the plan says how many (Engine\Plan.lua).
-- onDone(moved, why) once finished or stopped.
function X.Move(items, to, onDone)
    if X.busy then return false end
    if not Q.Inv.CanSeeBank() then
        Q.Print(L["Open the bank first."])
        return false
    end
    local from = to == "bank" and "bags" or "bank"
    local queue = {}
    for _, it in ipairs(items) do
        local left = to == "bags" and Q.Num(it.fetch) or nil
        if not left or left > 0 then queue[#queue + 1] = { id = it.id, left = left, tries = 0 } end
    end
    local moved = 0
    X.busy = "bank"
    Q.Fire("BankMove", true)
    local function finish(why)
        X.busy = nil
        Q.Fire("BankMove", false, moved, why)
        X.Soon(0.2)
        if onDone then Q.Try(onDone, moved, why) end
    end
    local function step()
        if not Q.Inv.CanSeeBank() then return finish(L["The bank closed."]) end
        if Q.InCombat() then return finish(L["Not in a fight."]) end
        local e = queue[1]
        if not e then return finish(nil) end
        local s
        if e.left then
            s = e.left > 0 and pickStack(e.id, from, e.left) or nil
        else
            s = findStack(e.id, from)
        end
        if not s or e.tries > 30 then
            table.remove(queue, 1)
            return C_Timer.After(0, step)
        end
        if s.locked then
            e.tries = e.tries + 1
            return C_Timer.After(X.STEP, step)
        end
        if #Q.Inv.FreeSlots(to) == 0 then
            return finish(to == "bank" and L["The bank is full."] or L["Your bags are full."])
        end
        e.tries = e.tries + 1
        if e.left and s.count > e.left then
            -- Only part of this stack: split it off; the rest stays.
            if not splitInto(s, e.id, e.left, to) then return C_Timer.After(X.STEP, step) end
            e.left = 0
        elseif to == "bank" then
            Q.Call("C_Container", "UseContainerItem", s.bag, s.slot, nil, bankType())
        else
            Q.Call("C_Container", "UseContainerItem", s.bag, s.slot)
            if e.left then e.left = e.left - s.count end
        end
        moved = moved + 1
        if to == "bank" then Q.char.stats.banked = (Q.char.stats.banked or 0) + 1 end
        C_Timer.After(X.STEP, step)
    end
    step()
    return true
end

----------------------------------------------------------------------------
-- Selling to a merchant, a stack at a time while the merchant is open
----------------------------------------------------------------------------

-- list: { { id = itemID, left = n or nil } }. Without left every stack goes;
-- with left (extra copies) only whole stacks that fit into what is extra,
-- since a merchant takes a stack whole. onDone(sold, why).
function X.SellToVendor(list, onDone)
    if X.busy then return false end
    if not Q.Inv.merchantOpen then
        Q.Print(L["Talk to a merchant first."])
        return false
    end
    local queue = {}
    for _, e in ipairs(list) do queue[#queue + 1] = { id = e.id, left = e.left, tries = 0 } end
    local sold = 0
    X.busy = "merchant"
    Q.Fire("Selling", true)
    local function finish(why)
        X.busy = nil
        Q.Fire("Selling", false, sold, why)
        X.Soon(0.2)
        if onDone then Q.Try(onDone, sold, why) end
    end
    local function step()
        if not Q.Inv.merchantOpen then return finish(L["The merchant closed."]) end
        if Q.InCombat() then return finish(L["Not in a fight."]) end
        local e = queue[1]
        if not e then return finish(nil) end
        -- A stack not already on its way: any, or for extras the biggest that fits.
        local pick
        if not e.left or e.left > 0 then
            for _, s in ipairs(stacksOf(e.id, "bags")) do
                if not s.locked and (not e.left or s.count <= e.left) then
                    if not pick or (e.left and s.count > pick.count) then pick = s end
                end
            end
        end
        if not pick or e.tries > 40 then
            table.remove(queue, 1)
            return C_Timer.After(0, step)
        end
        e.tries = e.tries + 1
        Q.Call("C_Container", "UseContainerItem", pick.bag, pick.slot)
        if e.left then e.left = e.left - pick.count end
        sold = sold + pick.count
        Q.char.stats.sold = (Q.char.stats.sold or 0) + pick.count
        C_Timer.After(X.STEP, step)
    end
    step()
    return true
end

-- The sell step's merchant list, ready for SellToVendor.
function X.VendorList(step)
    local out = {}
    for _, it in ipairs(step and step.vendor or {}) do
        local extra = it.action ~= "sell"
        out[#out + 1] = { id = it.id, left = extra and it.surplus or nil }
    end
    return out
end

----------------------------------------------------------------------------
-- Choices per item
----------------------------------------------------------------------------

-- value: "keep" | "bank" | "sell" | "delete" | nil (back to QuestSweep's advice)
function X.SetChoice(itemID, value)
    Q.char.overrides[itemID] = value
    X.Refresh()
end

function X.Choice(itemID)
    return Q.char.overrides[itemID]
end

function X.Abandon(questID)
    if Q.InCombat() then return false end
    local ok = Q.State.Abandon(questID)
    if ok then
        Q.Print(string.format(L["Abandoned %s."], "\"" .. Q.Analyze.Title(questID) .. "\""))
        X.LogChanged()
    end
    return ok
end

-- The bag slot of an item, as "bag slot" for a secure use button.
function X.UseTarget(itemID)
    local s = findStack(itemID, "bags")
    if not s then return nil end
    return s.bag .. " " .. s.slot
end
