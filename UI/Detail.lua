-- The detail pane of the Items tab: one item, everything QuestSweep knows about
-- it. What to do and why, every quest it belongs to with who starts and ends
-- it and where, where it drops, and the player's own choice.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local D = {}
Q.Detail = D

local pane, sf, child, bar, caster, window
local current

local function width() return math.max(200, (sf:GetWidth() or 300) - 8) end

----------------------------------------------------------------------------
-- Pools of the pane's pieces
----------------------------------------------------------------------------

-- One pool per text size: a font string keeps the size it was made with.
local textPools = {}
local function textPool(size)
    local p = textPools[size]
    if not p then
        p = K.Pool(function(parent)
            local f = CreateFrame("Frame", nil, parent)
            f.text = API.Text(f, size)
            f.text:SetPoint("TOPLEFT")
            f.text:SetJustifyH("LEFT")
            f.text:SetWordWrap(true)
            return f
        end)
        textPools[size] = p
    end
    return p
end
local texts = { ReleaseAll = function() for _, p in pairs(textPools) do p.ReleaseAll() end end }

local links = K.Pool(function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(22)
    f.text = K.Text(f, "small", "TEXT")
    f.text:SetPoint("LEFT", 0, 0)
    f.text:SetJustifyH("LEFT")
    f.go = API.Button(f, L["Waypoint"], 20)
    K.ButtonIcon(f.go, "route", 44)
    f.go:SetPoint("RIGHT", 0, 0)
    f.text:SetPoint("RIGHT", f.go, "LEFT", -8, 0)
    return f
end)

local tags = K.Pool(function(parent) return K.ActionTag(parent) end)

-- A line with a button that opens the item on Wowhead (Q.Web).
local webs = K.Pool(function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.text = K.Text(f, "small", "LABEL")
    f.text:SetPoint("LEFT", 0, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(true)
    f.go = API.Button(f, L["Look it up"], 20)
    f.go.FitWidth(70)
    f.go:SetPoint("RIGHT", 0, 0)
    f.text:SetPoint("RIGHT", f.go, "LEFT", -8, 0)
    return f
end)

local y
local function put(f, h, indent)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", child, "TOPLEFT", indent or 0, -y)
    f:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    f:SetHeight(h)
    y = y + h
end

local function para(text, size, ink, gap, indent)
    local f = textPool(size or "small").Get(child)
    K.SetInk(f.text, ink or "TEXT")
    f.text:SetWidth(width() - (indent or 0))
    f.text:SetText(text)
    local h = math.max(14, (f.text:GetStringHeight() or 14) + 2)
    put(f, h, indent)
    y = y + (gap or 4)
    return f
end

local function webLine(text, item)
    local f = webs.Get(child)
    f.text:SetWidth(math.max(80, width() - (f.go:GetWidth() or 70) - 8))
    f.text:SetText(text)
    f.go:SetScript("OnClick", function() Q.Web.Open("item", item.id, item.name) end)
    put(f, math.max(24, (f.text:GetStringHeight() or 14) + 6))
    y = y + 4
end

local function linkLine(text, spot, title, npc, indent)
    local f = links.Get(child)
    f.text:SetText(text)
    if spot then
        f.go:Show()
        f.go.SetOff(Q.Nav.Provider() == nil)
        K.ButtonIcon(f.go, "route", 44)
        f.go:SetScript("OnClick", function() Q.Nav.Go(spot, title, npc) end)
    else
        f.go:Hide()
    end
    put(f, 22, indent)
end

----------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------

function D.Build(parent, win)
    window = win
    pane = CreateFrame("Frame", nil, parent)
    pane.bg = K.Fill(pane, "stage")
    pane.bg:SetAllPoints()

    pane.icon = K.ItemIcon(pane, 40)
    pane.icon:SetPoint("TOPLEFT", 14, -14)
    pane.name = K.Text(pane, "head", "VALUE")
    pane.name:SetPoint("TOPLEFT", pane.icon, "TOPRIGHT", 12, -2)
    pane.name:SetPoint("RIGHT", pane, "RIGHT", -14, 0)
    pane.name:SetJustifyH("LEFT")
    pane.counts = K.Text(pane, "small", "LABEL")
    pane.counts:SetPoint("TOPLEFT", pane.name, "BOTTOMLEFT", 0, -4)
    -- Every item on Wowhead, on the line of its counts.
    pane.web = API.Link(pane)
    pane.web.SetLabel("Wowhead")
    pane.web:SetPoint("TOPRIGHT", pane.name, "BOTTOMRIGHT", 0, 0)
    pane.web:SetScript("OnClick", function() if current then Q.Web.Open("item", current.id, current.name) end end)
    K.Tip(pane.web, "Wowhead", { L["This item in Wowhead's WoW Forever database."] })

    -- Choices along the bottom.
    pane.buttons = {}
    local function button(i, text)
        local b = API.Button(pane, text, 24)
        b.FitWidth(70)
        pane.buttons[i] = b
        return b
    end
    -- Two rows: the main action (and Undo) above, the choices below.
    pane.primary = button(1, "")
    pane.primary:SetPoint("BOTTOMLEFT", 14, 46)
    pane.keep = button(2, L["Keep"])
    pane.bank = button(3, L["Bank"])
    pane.sell = button(4, L["Sell"])
    pane.gone = button(5, L["Can go"])
    pane.reset = button(6, L["Undo"])
    pane.reset:SetPoint("BOTTOMRIGHT", -14, 46)
    pane.gone:SetPoint("BOTTOMRIGHT", -14, 14)
    pane.sell:SetPoint("RIGHT", pane.gone, "LEFT", -6, 0)
    K.Tip(pane.keep, L["Keep"], { L["Keep it in your bags. QuestSweep leaves it alone."] })
    K.Tip(pane.bank, L["Bank"], { L["Keep it in the bank. QuestSweep puts it there next time."] })
    K.Tip(pane.sell, L["Sell"], { L["Put it on the sell list."] })
    K.Tip(pane.gone, L["Can go"], { L["Put it on the delete list."] })
    K.Tip(pane.reset, L["Undo"], { L["Let QuestSweep decide again."] })
    pane.rule = API.Rule(pane)
    pane.rule:SetPoint("BOTTOMLEFT", 14, 80)
    pane.rule:SetPoint("BOTTOMRIGHT", -14, 80)

    sf = CreateFrame("ScrollFrame", nil, pane)
    sf:SetPoint("TOPLEFT", 14, -66)
    sf:SetPoint("BOTTOMRIGHT", -18, 86)
    child = CreateFrame("Frame", nil, sf)
    child:SetSize(260, 10)
    sf:SetScrollChild(child)
    sf:SetScript("OnSizeChanged", function(_, w) child:SetWidth(w) if current then D.Show(current) end end)
    bar = API.Scroll(sf, { step = 40 })

    caster = API.Caster({
        name = "QuestSweepDetailUseButton",
        above = function() return window end,
        enter = function(b) if b.Hover then b.Hover(true) end end,
        leave = function(b) if b.Hover then b.Hover(false) end end,
        post = function() Q.Act.Soon(0.6) end,
    })
    pane:HookScript("OnHide", function() caster.Hide() end)

    pane.empty = K.Text(pane, "body", "LABEL", "CENTER")
    pane.empty:SetPoint("CENTER")
    pane.empty:SetText(L["Pick an item on the left."])
    D.pane = pane
    return pane
end

----------------------------------------------------------------------------
-- Show an item
----------------------------------------------------------------------------

local RELATION = {
    o = L["The quest asks for it."],
    s = L["The quest gives it to you."],
    r = L["The quest needs it with you."],
    b = L["It starts the quest."],
    u = L["The quest has you use it."],
    x = L["The quest uses it."],
    l = L["Your quest log names it."],
    w = L["The quest owns it."],
}

-- Everyone's name, the one to go to first.
local function people(list, first)
    local names = { first.name or "?" }
    for _, p in ipairs(list) do if p ~= first then names[#names + 1] = p.name or "?" end end
    return table.concat(names, ", ")
end

local function questBlock(l, from, single)
    local st = l.status
    local t = tags.Get(child)
    t.Set(l.action)
    put(t, 18)
    y = y + 2
    para("\"" .. (st.title or "?") .. "\"  " .. Q.Paint(K.StateWord(st), K.Ink(K.STATE_INK[st.state] or "LABEL")), "body", "VALUE", 2)
    local rel = RELATION[l.rel] or ""
    if l.need and l.need > 0 then
        rel = rel .. "  " .. string.format(L["%d needed."], l.need)
    elseif l.estimate then
        rel = rel .. "  " .. string.format(L["About %d needed."], l.estimate)
    end
    para(rel, "small", "TEXT", 2)
    -- With one quest the item's own reason above already says it.
    if not single then para(l.why, "small", "LABEL", 4) end
    -- Who to see, and where.
    local function meet(list, word)
        local who, spot, inside = Q.Plan.Meet(list, from)
        if not who then return end
        local where = spot and (Q.DB.AreaName(spot.area) or Q.DB.MapName(spot.map)) or (inside and Q.DB.AreaName(inside)) or L["unknown place"]
        linkLine(string.format("%s %s  ·  %s", word, people(list, who), where), spot, who.name, who.kind == "npc" and who.id or nil)
    end
    if st.state == "open" or st.state == "repeat" or st.state == "locked" or st.state == "level"
        or st.state == "skill" or st.state == "rep" then
        meet(Q.Plan.Giver(l.quest), L["Take at"])
    end
    if st.state ~= "done" and st.state ~= "never" and st.state ~= "unknown" then
        meet(Q.Plan.Ender(l.quest), L["Hand in at"])
    end
    if st.state == "locked" and st.missing and st.missing[1] then
        para(string.format(L["First: %s"], "\"" .. Q.Analyze.Title(st.missing[1]) .. "\""), "small", "WARN", 2)
    end
    y = y + 8
end

local function setChoiceButtons(item)
    local o = item.override and item.action or nil
    pane.keep.SetActive(o == "keep")
    pane.bank.SetActive(o == "bank")
    pane.sell.SetActive(o == "sell")
    pane.gone.SetActive(o == "delete")
    pane.reset:SetShown(o ~= nil)
    -- Selling only where it brings money; the row closes up without it.
    local canSell = item.venue ~= nil or o == "sell"
    pane.sell:SetShown(canSell)
    pane.bank:ClearAllPoints()
    pane.bank:SetPoint("RIGHT", canSell and pane.sell or pane.gone, "LEFT", -6, 0)
    pane.keep:ClearAllPoints()
    pane.keep:SetPoint("RIGHT", pane.bank, "LEFT", -6, 0)
    pane.keep:SetScript("OnClick", function() Q.Act.SetChoice(item.id, o == "keep" and nil or "keep") end)
    pane.bank:SetScript("OnClick", function() Q.Act.SetChoice(item.id, o == "bank" and nil or "bank") end)
    pane.sell:SetScript("OnClick", function() Q.Act.SetChoice(item.id, o == "sell" and nil or "sell") end)
    pane.gone:SetScript("OnClick", function() Q.Act.SetChoice(item.id, o == "delete" and nil or "delete") end)
    pane.reset:SetScript("OnClick", function() Q.Act.SetChoice(item.id, nil) end)
end

local function setPrimary(item)
    local b = pane.primary
    b:SetScript("OnClick", nil)
    b:SetScript("OnEnter", function() if b.Hover then b.Hover(true) end end)
    b:SetScript("OnLeave", function() if b.Hover then b.Hover(false) end end)
    b.SetOff(false)
    local a = item.action
    if a == "bank" and item.bags > 0 then
        -- Its way is the bank: put it there now, or go to the banker.
        if Q.Inv.CanSeeBank() then
            b.text:SetText(L["Put it in the bank"])
            b:SetScript("OnClick", function() Q.Act.Move({ item }, "bank") end)
        else
            local step = Q.Plan.current and Q.Plan.current.byKey.bank
            local stop = step and step.stop
            b.text:SetText(L["To the banker"])
            b.SetOff(stop == nil or Q.Nav.Provider() == nil)
            b:SetScript("OnClick", function() if stop then Q.Nav.Route({ stop }) end end)
        end
        b:Show()
    elseif a == "sell" and item.bags > 0 then
        -- Worth money: sold at a merchant on the spot, or posted at the auction house.
        if item.venue == "vendor" then
            b.text:SetText(L["Sell now"])
            b.SetOff(not Q.Inv.merchantOpen or Q.Act.busy ~= nil)
            b:SetScript("OnClick", function() Q.Act.SellToVendor({ { id = item.id } }) end)
            b:SetScript("OnEnter", function(self)
                if self.Hover then self.Hover(true) end
                if not Q.Inv.merchantOpen then K.ShowTip(self, L["Sell now"], { L["Talk to any merchant first."] }) end
            end)
            b:SetScript("OnLeave", function(self) if self.Hover then self.Hover(false) end GameTooltip:Hide() end)
            b:Show()
        elseif not Q.Inv.auctionOpen then
            local step = Q.Plan.current and Q.Plan.current.byKey.sell
            local stop = step and step.stop
            b.text:SetText(L["To the auction house"])
            b.SetOff(stop == nil or Q.Nav.Provider() == nil)
            b:SetScript("OnClick", function() if stop then Q.Nav.Route({ stop }) end end)
            b:Show()
        else
            b:Hide()
        end
    elseif (a == "delete" or a == "suggest" or a == "review") and (item.bags > 0 or (item.bank > 0 and Q.Inv.CanSeeBank())) then
        b.text:SetText(L["Delete now"])
        b:SetScript("OnClick", function()
            local where = item.bags > 0 and "bags" or "bank"
            Q.Confirm.Open(window, Q.Act.DeleteEntries({ item }, { where = where == "bank" and "bank" or nil }),
                { title = string.format(L["Delete %s?"], item.name or "?"), sub = item.why, action = a })
        end)
        b:Show()
    elseif a == "start" and item.bags > 0 then
        b.text:SetText(item.combine and L["Combine"] or L["Use"])
        b:SetScript("OnEnter", function(self)
            if self.Hover then self.Hover(true) end
            local target = Q.Act.UseTarget(item.id)
            if target and not Q.InCombat() then caster.Over(self, { type1 = "item", item = target }) end
        end)
        b:Show()
    elseif (a == "turnin" or a == "accept") and item.quest then
        local who, spot = Q.Plan.Meet(a == "turnin" and Q.Plan.Ender(item.quest) or Q.Plan.Giver(item.quest), Q.Plan.PlayerSpot())
        b.text:SetText(L["Take me there"])
        b.SetOff(spot == nil or Q.Nav.Provider() == nil)
        b:SetScript("OnClick", function() Q.Nav.Go(spot, who.name, who.kind == "npc" and who.id or nil) end)
        b:Show()
    else
        b:Hide()
    end
    b.FitWidth(90)
end

function D.Show(item)
    current = item
    if not pane then return end
    caster.Hide()
    texts.ReleaseAll()
    links.ReleaseAll()
    tags.ReleaseAll()
    webs.ReleaseAll()
    pane.web:SetShown(item ~= nil)
    if not item then
        pane.empty:Show()
        pane.icon:Hide()
        pane.name:SetText("")
        pane.counts:SetText("")
        for _, b in ipairs(pane.buttons) do b:Hide() end
        child:SetHeight(10)
        bar.Update()
        return
    end
    pane.empty:Hide()
    pane.icon:Show()
    for _, b in ipairs(pane.buttons) do b:Show() end
    pane.icon.Set(item, item.bags + item.bank)
    pane.name:SetText(item.name or "?")
    local qc = K.QualityColor(item.quality)
    if qc and item.quality and item.quality >= 2 then pane.name:SetTextColor(qc[1], qc[2], qc[3]) else K.SetInk(pane.name, "VALUE") end
    pane.counts:SetText(string.format(L["%d in your bags · %d in the bank"], item.bags, item.bank))

    y = 0
    local t = tags.Get(child)
    t.Set(item.action)
    put(t, 20)
    y = y + 2
    para(item.why or "", "body", "TEXT", 6)
    -- Only when the advice isn't sure: where the doubt comes from.
    local doubt = Q.Facts.DoubtLine(item)
    if doubt then para(doubt, "small", "WARN", 6) end
    -- An item no known quest uses may be new in WoW Forever: Wowhead may know it.
    if item.unknown then
        webLine(L["Wowhead may know what it is for."], item)
    end
    if item.override and item.suggested then
        para(string.format(L["Your choice. QuestSweep would say: %s - %s"], Q.Analyze.LABEL[item.suggested] or item.suggested, item.suggestedWhy or ""), "small", "LABEL", 6)
    end
    if (item.surplus or 0) > 0 then
        para(string.format(L["%d of these are extra: the quests need %d."], item.surplus, item.need or 0), "small", "WARN", 6)
    end
    -- What it is worth, where QuestSweep knows.
    if item.venue then
        local ah, at = Q.Value.AuctionPrice(item.id)
        local vendor = Q.Value.VendorPrice(item.id, Q.Inv.Info(item.id))
        if ah then
            para(string.format(L["Auction house: about %s each (seen %s)."], Q.Value.Money(ah), Q.Value.Ago(at)), "small", "LABEL", 2)
        elseif item.venue == "auction" then
            para(L["No auction price seen yet: open the auction house once and QuestSweep asks."], "small", "LABEL", 2)
        end
        if vendor then
            para(string.format(L["A merchant pays %s each."], Q.Value.Money(vendor)), "small", "LABEL", 2)
        end
        y = y + 4
    end

    local from = Q.Plan.PlayerSpot()
    if #item.links > 0 then
        y = y + 6
        para(L["Quests"], "small", K.Accent(), 4)
        for i, l in ipairs(item.links) do
            if i > 5 then
                para(string.format(L["and %d more quests"], #item.links - 5), "small", "LABEL", 4)
                break
            end
            questBlock(l, from, #item.links == 1)
        end
    end

    -- Where to find more, for items still being collected.
    if item.action == "active" or item.action == "accept" then
        local places = Q.Plan.DropPlaces(item.id, from, 3)
        if #places > 0 then
            y = y + 4
            para(L["Where it drops"], "small", K.Accent(), 4)
            for _, p in ipairs(places) do
                linkLine(string.format("%s  ·  %s", p.name or "?", p.zone or "?"), p.spot, p.name, p.kind == "npc" and p.id or nil)
            end
        end
    end
    child:SetHeight(y + 8)
    bar.Update()
    setChoiceButtons(item)
    setPrimary(item)
end
