-- The Plan tab: the plan as numbered steps, top to bottom. Each step says what
-- it is for, lists its items or stops, and carries the buttons that do it.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit
local R = Q.Rows

local V = {}
Q.PlanView = V

local sf, child, bar, caster, window
local positions = {}

local function confirm(entries, o)
    Q.Confirm.Open(window, entries, o)
end

local function deleteOne(item, opts)
    local entries = Q.Act.DeleteEntries({ item }, opts)
    confirm(entries, { title = string.format(L["Delete %s?"], item.name or "?"), sub = item.why })
end

local function choice(item, value)
    return function() Q.Act.SetChoice(item.id, value) end
end

-- The secure "use" button over a row's Use button.
local function useOver(item)
    return function(button)
        local target = Q.Act.UseTarget(item.id)
        if not target or Q.InCombat() then return end
        caster.Over(button, { type1 = "item", item = target })
    end
end

function V.Build(parent, win)
    window = win
    sf = CreateFrame("ScrollFrame", nil, parent)
    sf:SetPoint("TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", -10, 0)
    child = CreateFrame("Frame", nil, sf)
    child:SetSize(600, 10)
    sf:SetScrollChild(child)
    sf:SetScript("OnSizeChanged", function(_, w) child:SetWidth(w) end)
    bar = API.Scroll(sf, { step = 60 })
    caster = API.Caster({
        name = "QuestSweepUseButton",
        above = function() return window end,
        leave = function(button) if button.Hover then button.Hover(false) end end,
        enter = function(button) if button.Hover then button.Hover(true) end end,
        post = function() Q.Act.Soon(0.6) end,
    })
    sf:HookScript("OnVerticalScroll", function() caster.Hide() end)
    sf:HookScript("OnHide", function() caster.Hide() end)
    V.frame = sf
    return sf
end

----------------------------------------------------------------------------
-- Render
----------------------------------------------------------------------------

local y
local function place(f, h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    f:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    f:SetHeight(h)
    y = y + h
end

local function label(text, ink)
    local l = R.labels.Get(child)
    l.Set(text, ink)
    place(l, R.LABEL_H)
end

local function itemRow(item, o)
    local r = R.items.Get(child)
    r.Set(item, o)
    place(r, R.ITEM_H)
    return r
end

local function questTitle(item)
    return item.quest and Q.Analyze.Title(item.quest) or ""
end

local renderStep = {}

renderStep.delete = function(step, header)
    local items, surplus = step.items, step.surplus or {}
    local entries = Q.Act.DeleteEntries(items)
    for _, e in ipairs(Q.Act.DeleteEntries(surplus, { surplus = true })) do entries[#entries + 1] = e end
    header.SetButtons({
        { text = string.format(L["Delete all (%d)"], #entries), min = 110, onClick = function()
            confirm(entries, { title = L["Delete quest items"], sub = L["Done or closed quests, extra copies."] })
        end },
    })
    for _, it in ipairs(items) do
        itemRow(it, { count = it.bags, tag = false, buttons = {
            { text = L["Delete"], onClick = function() deleteOne(it) end },
            { text = L["Keep"], onClick = choice(it, "keep"), tip = L["Keep it: QuestSweep stops suggesting to delete it."] },
        } })
    end
    for _, it in ipairs(surplus) do
        itemRow(it, {
            count = it.surplus, tagAction = "delete", tagText = L["Extra copies"],
            why = string.format(L["%d more than %s needs."], it.surplus, "\"" .. questTitle(it) .. "\""),
            buttons = { { text = L["Delete"], onClick = function() deleteOne(it, { surplus = true }) end } },
        })
    end
end

renderStep.decide = function(step, header)
    local advised = {}
    for _, it in ipairs(step.items) do
        if it.action == "suggest" then advised[#advised + 1] = it end
    end
    if #advised > 0 then
        header.SetButtons({
            { text = string.format(L["Follow advice (%d)"], #advised), min = 120, onClick = function()
                confirm(Q.Act.DeleteEntries(advised), { title = L["Delete what can go"], sub = L["Grey quests and what you are past."], action = "suggest" })
            end },
        })
    else
        header.SetButtons(nil)
    end
    for _, it in ipairs(step.items) do
        -- Worth money: selling comes first, deleting stays in the detail pane.
        local first = it.venue
            and { text = L["Sell"], onClick = choice(it, "sell"), tip = L["Put it on the sell list."] }
            or { text = L["Delete"], onClick = function() deleteOne(it) end }
        itemRow(it, { count = it.bags, buttons = {
            first,
            { text = L["Bank"], onClick = choice(it, "bank"), tip = L["Keep it in the bank."] },
            { text = L["Keep"], onClick = choice(it, "keep"), tip = L["Keep it in your bags."] },
        } })
    end
    -- What the player chose to keep, so a choice can be taken back.
    local kept = {}
    for _, it in ipairs(Q.Analyze.result.items) do
        if it.override then kept[#kept + 1] = it end
    end
    if #kept > 0 then
        label(string.format(L["Your choices (%d)"], #kept))
        for _, it in ipairs(kept) do
            itemRow(it, { buttons = {
                { text = L["Undo"], onClick = choice(it, nil), tip = L["Let QuestSweep decide again."] },
            } })
        end
    end
end

renderStep.start = function(step, header)
    header.SetButtons(nil)
    for _, it in ipairs(step.items) do
        local buttons
        if it.bags > 0 then
            buttons = { { text = it.combine and L["Combine"] or L["Use"], onClick = function() end, secure = useOver(it),
                tip = it.combine and L["Use it: the pieces join."] or L["Use it: the quest opens."] } }
        else
            buttons = { { text = L["In the bank"], off = true, onClick = function() end } }
        end
        itemRow(it, { count = it.bags, tag = false, buttons = buttons })
    end
end

renderStep.route = function(step, header)
    local provider = Q.Nav.Provider()
    local stops = step.stops
    if #stops > 0 then
        header.SetButtons({
            { text = L["Start route"], icon = "route", min = 110, off = provider == nil, onClick = function() Q.Nav.Route(stops) end,
                tip = provider and string.format(L["With %s, every stop in order."], Q.Nav.PROVIDER_NAME[provider])
                    or L["Install Shortest Path Forever or TomTom for routes."] },
        })
    else
        header.SetButtons(nil)
    end
    for i, s in ipairs(stops) do
        local r = R.stops.Get(child)
        r.Set(s, { buttons = {
            { text = L["From here"], icon = "route", tip = L["Start the route at this stop."], off = provider == nil, onClick = function()
                local rest = {}
                for k = i, #stops do rest[#rest + 1] = stops[k] end
                Q.Nav.Route(rest)
            end },
        } })
        place(r, R.STOP_H)
    end
    if #(step.nowhere or {}) > 0 then
        label(L["Without a map spot (in a dungeon or unknown):"], "WARN")
        for _, s in ipairs(step.nowhere) do
            local r = R.stops.Get(child)
            r.Set(s, { dim = true })
            place(r, R.STOP_H)
        end
    end
end

renderStep.bank = function(step, header)
    local open = Q.Inv.CanSeeBank()
    local result = Q.Analyze.result
    local buttons = {}
    if open then
        if #step.items + #step.fetch > 0 then
            buttons[#buttons + 1] = { text = Q.Act.busy and L["Moving..."] or L["Deposit & fetch"], min = 120, off = Q.Act.busy ~= nil, onClick = function()
                Q.Act.Move(step.items, "bank", function()
                    Q.Act.Move(step.fetch, "bags")
                end)
            end }
        end
        if #step.purge > 0 then
            buttons[#buttons + 1] = { text = string.format(L["Delete (%d)"], #step.purge), onClick = function()
                confirm(Q.Act.DeleteEntries(step.purge, { where = "bank" }), { title = L["Delete from the bank"], sub = L["Quest items the bank keeps for nothing."] })
            end }
        end
    elseif step.stop then
        buttons[1] = { text = L["To the bank"], min = 100, off = Q.Nav.Provider() == nil, onClick = function() Q.Nav.Route({ step.stop }) end }
    end
    header.SetButtons(buttons)
    -- Where the bank's contents come from.
    local seen
    if open then seen = L["The bank is open."]
    elseif result.bankSource == "syndicator" then seen = L["Bank contents from Syndicator. Open the bank once to be sure."]
    elseif result.bankAt then seen = string.format(L["Bank last seen %s."], Q.Ago(result.bankAt))
    else seen = L["Open your bank once so QuestSweep knows what is in it."] end
    label(seen, open and "GOOD" or "LABEL")
    if #step.items > 0 then
        label(string.format(L["Deposit (%d)"], #step.items))
        for _, it in ipairs(step.items) do itemRow(it, { count = it.bags }) end
    end
    if #step.fetch > 0 then
        label(string.format(L["Fetch for the route (%d)"], #step.fetch))
        -- The tag says what it is fetched for; the heading already says "fetch".
        for _, it in ipairs(step.fetch) do itemRow(it, { count = it.fetch or it.bank }) end
    end
    if #step.purge > 0 then
        label(string.format(L["Delete from the bank (%d)"], #step.purge))
        for _, it in ipairs(step.purge) do
            local extra = it.action ~= "delete" and it.action ~= "suggest"
            itemRow(it, {
                count = extra and it.bankSurplus or it.bank,
                tagAction = extra and "delete" or nil, tagText = extra and L["Extra"] or nil,
                buttons = open and { { text = L["Delete"], onClick = function() deleteOne(it, { where = "bank" }) end } } or nil,
            })
        end
    end
end

-- What a sell row says it brings: the price of what goes, or that it is still unknown.
local function worth(it, n)
    if it.price then return Q.Value.Money(it.price * n) end
    return L["price unknown"]
end

local function sellRows(list)
    for _, it in ipairs(list) do
        local extra = it.action ~= "sell"
        local n = extra and it.surplus or it.bags
        itemRow(it, {
            count = n, tagAction = "sell", tagText = worth(it, n),
            why = extra and string.format(L["%d more than %s needs."], it.surplus, "\"" .. questTitle(it) .. "\"") or nil,
            buttons = {
                { text = L["Keep"], onClick = choice(it, "keep"), tip = L["Keep it in your bags."] },
                { text = L["Delete"], onClick = function() deleteOne(it, extra and { surplus = true } or nil) end,
                    tip = L["Not worth the trip? Delete it instead."] },
            },
        })
    end
end

renderStep.sell = function(step, header)
    local buttons = {}
    if #step.vendor > 0 and Q.Inv.merchantOpen then
        local busy = Q.Act.busy == "merchant"
        buttons[#buttons + 1] = { text = busy and L["Selling..."] or string.format(L["Sell to the merchant (%d)"], #step.vendor),
            min = 150, off = Q.Act.busy ~= nil, onClick = function() Q.Act.SellToVendor(Q.Act.VendorList(step)) end }
    end
    if #step.auction > 0 and not Q.Inv.auctionOpen and step.stop then
        buttons[#buttons + 1] = { text = L["To the auction house"], min = 140, off = Q.Nav.Provider() == nil,
            onClick = function() Q.Nav.Route({ step.stop }) end }
    end
    header.SetButtons(buttons)
    if (step.value or 0) > 0 then
        label(string.format(L["Worth about %s in all."], Q.Value.Money(step.value)), "GOOD")
    end
    if #step.auction > 0 then
        label(string.format(L["Auction house (%d)"], #step.auction))
        if Q.Inv.auctionOpen then
            label(L["The auction house is open: post these from your bags."], "GOOD")
        elseif not Q.Value.Prices() then
            label(L["Prices show once Daylight UI's Auction House module is on."], "LABEL")
        end
        sellRows(step.auction)
    end
    if #step.vendor > 0 then
        label(string.format(L["Merchant (%d)"], #step.vendor))
        if not Q.Inv.merchantOpen then label(L["Any merchant buys these: talk to one, then press Sell here."], "LABEL") end
        sellRows(step.vendor)
    end
    if #(step.inBank or {}) > 0 then
        label(string.format(L["Still in the bank (%d): fetched on your bank visit."], #step.inBank))
        for _, it in ipairs(step.inBank) do itemRow(it, { count = it.bank, tagAction = "sell", tagText = worth(it, it.bank) }) end
    end
end

renderStep.active = function(step, header)
    header.SetButtons(nil)
    local from = Q.Plan.PlayerSpot()
    for _, entry in ipairs(step.quests) do
        local r = R.quests.Get(child)
        local o = {}
        if entry.abandon then
            o.hint = entry.status and entry.status.state == "failed" and L["Failed: abandon it, its items can go."]
                or L["Grey for you: abandoning frees its items."]
            o.buttons = { { text = L["Abandon"], arm = L["Sure?"], onClick = function() Q.Act.Abandon(entry.quest) end } }
        else
            local first = entry.items[1] and entry.items[1].item
            local places = first and Q.Plan.DropPlaces(first.id, from, 2) or {}
            if places[1] then
                local names = {}
                for _, p in ipairs(places) do names[#names + 1] = string.format("%s (%s)", p.name or "?", p.zone or "?") end
                o.hint = L["Drops from: "] .. table.concat(names, ", ")
                if places[1].spot then
                    o.buttons = { { text = L["Waypoint"], icon = "route", off = Q.Nav.Provider() == nil, onClick = function()
                        Q.Nav.Go(places[1].spot, places[1].name, places[1].kind == "npc" and places[1].id or nil)
                    end } }
                end
            else
                o.hint = L["Finish the quest and its items go with it."]
            end
        end
        r.Set(entry, o)
        place(r, R.QUEST_H)
    end
end

local DONE_TEXT = {
    delete = L["No quest item left that can simply go."],
    decide = L["Nothing left to decide."],
    start = L["No starter items in your bags."],
    route = L["No quest to hand in or take."],
    bank = L["Nothing to deposit or fetch."],
    sell = L["Nothing to sell."],
    active = L["No quest item waits on a quest in progress."],
}

function V.Render(plan)
    if not child then return end
    caster.Hide()
    R.ReleaseAll()
    y = 8
    wipe(positions)
    for i, step in ipairs(plan.steps) do
        positions[step.key] = y
        step.doneText = DONE_TEXT[step.key]
        local header = R.headers.Get(child)
        header.Set(i, step)
        place(header, R.HEADER_H)
        if step.done then
            header.SetButtons(nil)
        else
            Q.Try(renderStep[step.key], step, header)
        end
        y = y + 12
    end
    -- The goal, once reached.
    local left = 0
    for _, it in ipairs(plan.result.items) do
        if it.bags > 0 and it.action ~= "keep" and not it.goods then left = left + 1 end
    end
    if left == 0 then
        label(L["Your bags hold no quest item QuestSweep would move. Well done!"], "GOOD")
    end
    child:SetHeight(y + 24)
    bar.Update()
end

function V.ScrollTo(key)
    local at = positions[key]
    if at and bar then bar.To(math.max(0, at - 4), true) end
end
