-- QuestSweep's window: a header, a hero band with the bags as they are now and
-- the one next step, two tabs (Plan and Items) and a footer. Opens with /qs,
-- the bag's button, the data text or the AddOns compartment.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local Wn = {}
Q.UI = Wn

Wn.SIZE = { 920, 640 }
Wn.MIN = { 860, 500 }

local f, header, hero, tabs, content, planHost, itemsHost, footer, loading
local tab = "plan"
local stats = {}

----------------------------------------------------------------------------
-- Position and size
----------------------------------------------------------------------------

local function savePoint()
    local left, top = f:GetLeft(), f:GetTop()
    if type(left) == "number" and type(top) == "number" then
        Q.db.window.left, Q.db.window.top = math.floor(left + 0.5), math.floor(top + 0.5)
    end
end

local function restore()
    local w = Q.db.window
    f:SetSize(math.max(Wn.MIN[1], w.w or Wn.SIZE[1]), math.max(Wn.MIN[2], w.h or Wn.SIZE[2]))
    f:ClearAllPoints()
    if w.left and w.top then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", w.left, w.top)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
end

----------------------------------------------------------------------------
-- Layout
----------------------------------------------------------------------------

local function layoutItems()
    if not itemsHost then return end
    local w = itemsHost:GetWidth() or 800
    local listW = math.floor(math.max(340, w * 0.5))
    Q.ListView.frame:ClearAllPoints()
    Q.ListView.frame:SetPoint("TOPLEFT", 0, 0)
    Q.ListView.frame:SetPoint("BOTTOMLEFT", 0, 0)
    Q.ListView.frame:SetWidth(listW)
    Q.Detail.pane:ClearAllPoints()
    Q.Detail.pane:SetPoint("TOPLEFT", Q.ListView.frame, "TOPRIGHT", 8, 0)
    Q.Detail.pane:SetPoint("BOTTOMRIGHT", -12, 10)
end

local function pickTab(key)
    tab = key
    tabs.plan.Pick(key == "plan")
    tabs.items.Pick(key == "items")
    planHost:SetShown(key == "plan")
    itemsHost:SetShown(key == "items")
    if key == "items" then
        layoutItems()
        Q.ListView.Render()
    end
end

----------------------------------------------------------------------------
-- Build
----------------------------------------------------------------------------

-- Makes a footer text clickable: it lights up under the mouse and says what a click does.
local function footLink(text, onClick, title, lines)
    local b = CreateFrame("Button", nil, footer)
    b:SetPoint("TOPLEFT", text, "TOPLEFT", -4, 4)
    b:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 4, -4)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function() K.SetInk(text, "VALUE") end)
    b:SetScript("OnLeave", function() K.SetInk(text, "LABEL") end)
    K.Tip(b, title, lines)
    return b
end

local function statPiece(parent, action, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    b.badge = K.Badge(b, 14)
    b.badge:SetPoint("LEFT")
    b.badge.Set(action)
    b.text = K.Text(b, "small", "TEXT")
    b.text:SetPoint("LEFT", b.badge, "RIGHT", 5, 0)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function() K.SetInk(b.text, "VALUE") end)
    b:SetScript("OnLeave", function() K.SetInk(b.text, "TEXT") end)
    function b.Set(n, word)
        b.text:SetText(string.format("%d %s", n, word))
        b:SetWidth(19 + (b.text:GetStringWidth() or 40))
        b:SetAlpha(n > 0 and 1 or 0.45)
    end
    return b
end

----------------------------------------------------------------------------
-- Slot bar: the bag slots quest items hold, cut by what to do with each, in
-- the plan's order. It shows the bags as they are now, so there is nothing to
-- start or reset. Daylight UI's own segment bar draws it (DUI.Widgets.SegmentBar,
-- not in the plugin API, so checked here); without one, its progress pill shows
-- the share of slots already in place.
----------------------------------------------------------------------------

Wn.BAR_ORDER = { "delete", "suggest", "review", "start", "turnin", "accept", "bank", "sell", "keep", "active" }
-- The plan step a part's items are in; a click on the part shows it.
Wn.STEP_OF = {
    delete = "delete", suggest = "decide", review = "decide", start = "start",
    turnin = "route", accept = "route", bank = "bank", sell = "sell", active = "active",
}

-- A dark and a light end for a part, as Daylight UI pairs one color.
local function pair(rgb)
    local G = Q.DUI.Gradients
    if type(G) == "table" and type(G.PairFrom) == "function" then
        local ok, lo, hi = pcall(G.PairFrom, rgb)
        if ok and type(lo) == "table" and type(hi) == "table" then return lo, hi end
    end
    return { rgb[1] * 0.6, rgb[2] * 0.6, rgb[3] * 0.6 }, { rgb[1], rgb[2], rgb[3] }
end

local function slotParts(result)
    local slots = result.bagSlots or {}
    local list, seen = {}, {}
    local function add(action)
        local n = slots[action] or 0
        seen[action] = true
        if n <= 0 then return end
        local rgb = K.ActionColor(action)
        local lo, hi = pair(rgb)
        list[#list + 1] = { key = action, n = n, lo = lo, hi = hi, rgb = rgb, label = Q.Analyze.LABEL[action] or action }
    end
    for _, action in ipairs(Wn.BAR_ORDER) do add(action) end
    for action in pairs(slots) do if not seen[action] then add(action) end end
    if #list == 0 then
        local rgb = K.Ink("GOOD")
        local lo, hi = pair(rgb)
        list[1] = { key = "clear", n = 1, lo = lo, hi = hi, rgb = rgb }
    end
    return list
end

-- The tooltip over a part: every part with its slots, the one under the mouse lit.
local function slotTip(_, part)
    if part and part.key == "clear" then
        GameTooltip:SetText(L["Your bags are free of quest items."], 1, 1, 1)
        GameTooltip:Show()
        return
    end
    GameTooltip:SetText(L["Bag slots with quest items"], 1, 1, 1)
    local dim = K.Ink("LABEL")
    for _, d in ipairs(hero.bar.Parts and hero.bar.Parts() or {}) do
        local c = d.rgb
        local v = d == part and { 1, 1, 1 } or dim
        GameTooltip:AddDoubleLine(d.label, tostring(d.n), c[1], c[2], c[3], v[1], v[2], v[3])
    end
    if part and Wn.STEP_OF[part.key] then
        local h = K.Ink("LABEL")
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Click: show this step"], h[1], h[2], h[3])
    end
    GameTooltip:Show()
end

-- A click on a part shows its step, as the counts under the bar do. The parts
-- are the segment bar's own frames (made as needed), each hooked once.
local function hookParts(bar)
    if type(bar.parts) ~= "table" then return end
    for _, p in ipairs(bar.parts) do
        if type(p) == "table" and p.HookScript and not p.qsClick then
            p.qsClick = true
            p:HookScript("OnMouseUp", function(self, button)
                local step = button == "LeftButton" and self.data and Wn.STEP_OF[self.data.key]
                if not step then return end
                pickTab("plan")
                Q.PlanView.ScrollTo(step)
            end)
        end
    end
end

local function slotBar(parent)
    local W = Q.DUI.Widgets
    if type(W) == "table" and type(W.SegmentBar) == "function" then
        local ok, s = pcall(W.SegmentBar, parent, 8, { tip = slotTip })
        if ok and type(s) == "table" and type(s.Set) == "function" then
            s.segmented = true
            return s
        end
    end
    local b = API.ProgressBar(parent, 8)
    API.BarAccent(b)
    return b
end

local function fillSlotBar(result)
    local bar = hero.bar
    if not bar.segmented then
        bar:SetValue(result.slotsUsed > 0 and 1 - result.freeing / result.slotsUsed or 1)
        return
    end
    local parts = slotParts(result)
    local sig = {}
    for _, d in ipairs(parts) do sig[#sig + 1] = d.key .. d.n end
    sig = table.concat(sig, ",")
    -- Only on a change: each Set eases the parts to their new widths.
    if bar.sig ~= sig then
        bar.sig = sig
        bar.Set(parts)
        hookParts(bar)
    end
end

local function openOptions()
    local panel = Q.DUI.OptionsPanel
    if type(panel) == "table" and type(panel.Show) == "function" then
        if pcall(panel.Show, "QuestSweep.main") then return end
    end
    if Q.DUI.RunCommand then Q.DUI.RunCommand("") end
end

local function build()
    f = CreateFrame("Frame", "QuestSweepWindow", UIParent)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:Hide()
    restore()
    API.Skin(f, { window = true })
    tinsert(UISpecialFrames, "QuestSweepWindow")

    -- Header
    header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", 0, 0)
    header:SetHeight(60)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function() f:StopMovingOrSizing() savePoint() end)
    header.logo = K.Tex(header, K.Media("logo"), 30)
    header.logo:SetPoint("LEFT", 18, -2)
    header.title = K.Text(header, "title", "TITLE")
    header.title:SetPoint("TOPLEFT", header.logo, "TOPRIGHT", 12, 4)
    header.title:SetText("QuestSweep")
    header.sub = K.Text(header, "small", "LABEL")
    header.sub:SetPoint("TOPLEFT", header.title, "BOTTOMLEFT", 0, -3)
    -- The buttons belong to the header, above it: the header takes the mouse (to drag
    -- the window), so a button under it on the window itself would never get a click.
    local close = API.Close(header, function() f:Hide() end)
    close:SetFrameLevel(header:GetFrameLevel() + 5)
    close:SetPoint("TOPRIGHT", -12, -14)
    local gear = API.IconButton(header, "gear-small.png", L["Settings"], openOptions)
    gear:SetFrameLevel(header:GetFrameLevel() + 5)
    gear:SetPoint("RIGHT", close, "LEFT", -8, 0)

    -- Hero
    hero = CreateFrame("Frame", nil, f)
    hero:SetPoint("TOPLEFT", 14, -64)
    hero:SetPoint("TOPRIGHT", -14, -64)
    hero:SetHeight(104)
    hero.bg = K.Fill(hero, "card")
    hero.bg:SetAllPoints()
    hero.edge = API.Rule(hero)
    hero.edge:SetPoint("BOTTOMLEFT")
    hero.edge:SetPoint("BOTTOMRIGHT")

    hero.big = K.BigText(hero, 40)
    hero.big:SetPoint("TOPLEFT", 20, -14)
    hero.bigLabel = K.Text(hero, "small", "LABEL")
    hero.bigLabel:SetPoint("TOPLEFT", hero.big, "BOTTOMLEFT", 1, -2)
    hero.bigLabel:SetText(L["bag slots hold quest items"])
    hero.bigLabel:SetWidth(176)
    hero.bigLabel:SetJustifyH("LEFT")
    hero.goal = K.Text(hero, "tiny", "TEXT")
    hero.goal:SetPoint("TOPLEFT", hero.bigLabel, "BOTTOMLEFT", 0, -3)
    hero.goal:SetWidth(176)
    hero.goal:SetJustifyH("LEFT")
    hero.goal:SetWordWrap(true)
    hero.goal:SetMaxLines(2)

    hero.mid = CreateFrame("Frame", nil, hero)
    hero.mid:SetPoint("TOPLEFT", 200, -16)
    hero.mid:SetPoint("BOTTOMRIGHT", -250, 12)
    hero.state = K.Text(hero.mid, "small", "TEXT")
    hero.state:SetPoint("TOPLEFT", 0, 0)
    hero.bar = slotBar(hero.mid)
    hero.bar:SetPoint("TOPLEFT", hero.state, "BOTTOMLEFT", 0, -8)
    hero.bar:SetPoint("RIGHT", hero.mid, "RIGHT", 0, 0)

    local order = {
        { key = "delete", action = "delete", word = L["to delete"] },
        { key = "decide", action = "suggest", word = L["to decide"] },
        { key = "start", action = "start", word = L["to start"] },
        { key = "route", action = "turnin", word = L["stops"] },
        { key = "bank", action = "bank", word = L["bank moves"] },
        { key = "sell", action = "sell", word = L["to sell"] },
        { key = "active", action = "active", word = L["in progress"] },
    }
    for i, s in ipairs(order) do
        local piece = statPiece(hero.mid, s.action, function()
            pickTab("plan")
            Q.PlanView.ScrollTo(s.key)
        end)
        piece.key, piece.word = s.key, s.word
        stats[i] = piece
    end

    hero.nextLabel = K.Text(hero, "tiny", "LABEL", "RIGHT")
    hero.nextLabel:SetPoint("TOPRIGHT", -20, -20)
    hero.nextLabel:SetText(L["Next step"])
    hero.next = API.Button(hero, "", 32)
    hero.next:SetPoint("TOPRIGHT", hero.nextLabel, "BOTTOMRIGHT", 0, -8)
    hero.next:SetWidth(220)
    API.MainButton(hero.next, true)
    hero.nextSub = K.Text(hero, "tiny", "LABEL", "RIGHT")
    hero.nextSub:SetPoint("TOPRIGHT", hero.next, "BOTTOMRIGHT", 0, -6)

    -- Tabs
    tabs = {}
    tabs.plan = API.Tab(f, L["Plan"])
    tabs.plan:SetPoint("TOPLEFT", hero, "BOTTOMLEFT", 6, -6)
    tabs.plan.FitWidth(18, 70)
    tabs.plan:SetScript("OnClick", function() pickTab("plan") end)
    tabs.items = API.Tab(f, L["All items"])
    tabs.items:SetPoint("LEFT", tabs.plan, "RIGHT", 10, 0)
    tabs.items.FitWidth(18, 90)
    tabs.items:SetScript("OnClick", function() pickTab("items") end)
    local rule = API.Rule(f)
    rule:SetPoint("TOPLEFT", tabs.plan, "BOTTOMLEFT", -6, 0)
    rule:SetPoint("RIGHT", f, "RIGHT", -14, 0)

    -- Footer
    footer = CreateFrame("Frame", nil, f)
    footer:SetPoint("BOTTOMLEFT", 14, 8)
    footer:SetPoint("BOTTOMRIGHT", -30, 8)
    footer:SetHeight(18)
    footer.left = K.Text(footer, "tiny", "LABEL")
    footer.left:SetPoint("LEFT")
    footer.right = K.Text(footer, "tiny", "LABEL", "RIGHT")
    footer.right:SetPoint("RIGHT")
    footer.log = footLink(footer.right, function() Q.LogView.Open(f) end, L["Deletion log"],
        { L["Click: show what was deleted, when and why."] })
    footer.gaps = K.Text(footer, "tiny", "LABEL")
    footer.gaps:SetPoint("LEFT", footer.left, "RIGHT", 18, 0)
    footer.gapsLink = footLink(footer.gaps, function() Q.Gaps.Open() end, L["Data gaps"], function()
        return {
            string.format(L["Seen in the game, missing in the quest data: %d"], (Q.Gaps.Count())),
            L["Click: a short text to copy, for Discord or GitHub."],
            L["Only item and quest numbers: no names, no realm."],
        }
    end)

    -- Content
    content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -4)
    content:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 16, 4)
    planHost = CreateFrame("Frame", nil, content)
    planHost:SetAllPoints()
    Q.PlanView.Build(planHost, f)
    itemsHost = CreateFrame("Frame", nil, content)
    itemsHost:SetAllPoints()
    Q.ListView.Build(itemsHost)
    Q.Detail.Build(itemsHost, f)
    itemsHost:SetScript("OnSizeChanged", layoutItems)
    layoutItems()

    -- While QuestieDB is read the first time, or when it is missing.
    loading = CreateFrame("Frame", nil, f)
    loading:SetPoint("TOPLEFT", hero, "TOPLEFT")
    loading:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT")
    loading:SetFrameLevel(f:GetFrameLevel() + 40)
    loading:EnableMouse(true)
    loading.bg = loading:CreateTexture(nil, "BACKGROUND")
    loading.bg:SetAllPoints()
    local c = API.CardColors().window or { 0.08, 0.08, 0.1, 1 }
    loading.bg:SetColorTexture(c[1], c[2], c[3], 1)
    loading.text = K.Text(loading, "head", "TEXT", "CENTER")
    loading.text:SetPoint("CENTER", 0, 20)
    loading.bar = API.ProgressBar(loading, 8)
    loading.bar:SetSize(320, 8)
    loading.bar:SetPoint("TOP", loading.text, "BOTTOM", 0, -14)
    API.BarAccent(loading.bar)

    API.Grip(f, {
        min = Wn.MIN,
        set = function(w, h) Q.db.window.w, Q.db.window.h = math.floor(w + 0.5), math.floor(h + 0.5) end,
        save = function() savePoint() end,
        place = function() savePoint() end,
        resized = function() layoutItems() end,
        reset = function()
            Q.db.window.w, Q.db.window.h = nil, nil
            restore()
            layoutItems()
        end,
    })

    f:SetScript("OnShow", function()
        local logo = K.Accent()
        header.logo:SetVertexColor(logo[1], logo[2], logo[3])
        Wn.Render()
    end)
    f:SetScript("OnHide", function()
        Q.Confirm.Close()
        Q.LogView.Close()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE) end
    end)
    pickTab("plan")
end

----------------------------------------------------------------------------
-- Next step
----------------------------------------------------------------------------

local function nextStep(plan)
    for _, step in ipairs(plan.steps) do
        if not step.done then return step end
    end
end

local function setNext(plan)
    local step = nextStep(plan)
    local b = hero.next
    b:SetScript("OnClick", nil)
    b.SetOff(false)
    API.MainButton(b, step ~= nil)
    if not step then
        b.text:SetText(L["All done"])
        hero.nextSub:SetText(L["No quest item left to move."])
        b.SetOff(true)
        return
    end
    local key = step.key
    local text, sub, action
    if key == "delete" then
        text = string.format(L["Delete %d items"], step.count)
        sub = L["One click per stack."]
        action = function()
            local entries = Q.Act.DeleteEntries(step.items)
            for _, e in ipairs(Q.Act.DeleteEntries(step.surplus or {}, { surplus = true })) do entries[#entries + 1] = e end
            Q.Confirm.Open(f, entries, { title = L["Delete quest items"], sub = L["Done or closed quests, extra copies."] })
        end
    elseif key == "decide" then
        text = string.format(L["Decide on %d items"], step.count)
        sub = L["QuestSweep suggests, you choose."]
    elseif key == "start" then
        text = string.format(L["Start %d quests"], step.count)
        sub = L["Use the starter items."]
    elseif key == "route" then
        text = string.format(L["Start route (%d stops)"], step.count)
        local p = Q.Nav.Provider()
        sub = p and string.format(L["With %s."], Q.Nav.PROVIDER_NAME[p]) or L["No route addon found."]
        if p then action = function() Q.Nav.Route(step.stops) end end
    elseif key == "bank" then
        if Q.Inv.CanSeeBank() then
            text = L["Deposit & fetch"]
            sub = L["Runs on its own while the bank is open."]
            action = function()
                Q.Act.Move(step.items, "bank", function() Q.Act.Move(step.fetch, "bags") end)
            end
        else
            text = L["Go to the bank"]
            sub = string.format(L["%d items to move."], step.count)
            if step.stop then action = function() Q.Nav.Route({ step.stop }) end end
        end
    elseif key == "sell" then
        if Q.Inv.merchantOpen and #step.vendor > 0 then
            text = string.format(L["Sell to the merchant (%d)"], #step.vendor)
            sub = L["A stack at a time while the merchant is open."]
            action = function() Q.Act.SellToVendor(Q.Act.VendorList(step)) end
        else
            text = string.format(L["Sell %d items"], step.count)
            sub = (step.value or 0) > 0 and string.format(L["Worth about %s."], Q.Value.Money(step.value))
                or L["At the auction house or a merchant."]
            if #step.auction > 0 and step.stop and not Q.Inv.auctionOpen then
                action = function() Q.Nav.Route({ step.stop }) end
            end
        end
    elseif key == "active" then
        text = string.format(L["%d quests in progress"], step.count)
        sub = L["Finish them to free their items."]
    end
    b.text:SetText(text)
    hero.nextSub:SetText(sub or "")
    b:SetScript("OnClick", function()
        pickTab("plan")
        Q.PlanView.ScrollTo(key)
        if action then action() end
    end)
end

----------------------------------------------------------------------------
-- Render
----------------------------------------------------------------------------

function Wn.Render()
    if not (f and f:IsShown()) then return end
    if Q.DB.error then
        loading:Show()
        loading.text:SetText(Q.DB.error)
        loading.bar:Hide()
        return
    end
    local plan = Q.Plan.current
    if not (Q.DB.ready and plan) then
        loading:Show()
        loading.bar:Show()
        loading.text:SetText(L["QuestSweep is reading the quest database..."])
        loading.bar:SetValue(Q.DB.progress or 0)
        return
    end
    loading:Hide()
    local result = plan.result

    local bankKinds = 0
    for _, it in ipairs(result.items) do if it.bank > 0 then bankKinds = bankKinds + 1 end end
    header.sub:SetText(string.format(L["%d quest items in your bags · %d in the bank"], result.inBags, bankKinds))

    hero.big:SetText(result.slotsUsed)
    local c = result.slotsUsed == 0 and K.Ink("GOOD") or K.Accent()
    hero.big:SetTextColor(c[1], c[2], c[3])
    local after = result.slotsUsed - result.freeing
    hero.goal:SetText(result.slotsUsed == 0 and L["Your bags are free of quest items."]
        or string.format(L["Then %d left (quests in progress)"], math.max(0, after)))

    hero.state:SetText(result.freeing > 0 and string.format(L["%d of %d slots can be freed"], result.freeing, result.slotsUsed)
        or L["Nothing left to free"])
    fillSlotBar(result)

    -- Stat pieces flow in two rows under the bar.
    local x, row = 0, 0
    local width = hero.mid:GetWidth() or 400
    for _, piece in ipairs(stats) do
        local step = plan.byKey[piece.key]
        piece.Set(step and step.count or 0, piece.word)
        local w = piece:GetWidth()
        if x > 0 and x + w > width then x, row = 0, row + 1 end
        piece:ClearAllPoints()
        piece:SetPoint("TOPLEFT", hero.bar, "BOTTOMLEFT", x, -10 - row * 20)
        x = x + w + 16
    end
    setNext(plan)

    local provider = Q.Nav.Provider()
    local parts = { string.format(L["Route: %s"], provider and Q.Nav.PROVIDER_NAME[provider] or L["none"]) }
    if result.bankLive then parts[#parts + 1] = L["Bank: open"]
    elseif result.bankAt then parts[#parts + 1] = string.format(L["Bank: seen %s"], Q.Ago(result.bankAt))
    elseif result.bankSource == "syndicator" then parts[#parts + 1] = L["Bank: from Syndicator"]
    else parts[#parts + 1] = L["Bank: not seen yet"] end
    footer.left:SetText(table.concat(parts, "   ·   "))
    local st = Q.char.stats
    footer.right:SetText(string.format(L["Deleted %d · banked %d · sold %d · QuestSweep %s"], st.deleted or 0, st.banked or 0, st.sold or 0, Q.version or ""))
    -- Only what wasn't copied yet: nothing to nag about afterwards.
    local gaps = Q.Gaps.Count()
    footer.gaps:SetText(gaps > 0 and string.format(L["Data gaps: %d"], gaps) or "")
    footer.gapsLink:SetShown(gaps > 0)
    -- A narrow window: the route's addon goes first, the next step names it too.
    local room = f:GetWidth() - 44 - 30 - (footer.right:GetStringWidth() or 0) - (gaps > 0 and footer.gaps:GetStringWidth() or 0)
    if (footer.left:GetStringWidth() or 0) > room then footer.left:SetText(parts[2]) end

    tabs.items.text:SetText(string.format("%s  %d", L["All items"], #result.items))
    tabs.items.FitWidth(18, 90)

    if tab == "plan" then
        Q.PlanView.Render(plan)
    else
        Q.ListView.Render()
    end
end

----------------------------------------------------------------------------
-- Opening
----------------------------------------------------------------------------

function Wn.Open(key)
    -- A plain frame, fine in a fight; the use buttons wait for it to end.
    if not f then build() end
    if not f:IsShown() then
        -- The route starts where the player stands now, not where the bags last changed.
        Q.Act.Refresh()
        f:SetAlpha(0)
        f:Show()
        API.Fade(f, 1, "FAST")
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPEN) end
    end
    if key then pickTab(key) end
end

function Wn.Close() if f then f:Hide() end end

function Wn.Toggle()
    if f and f:IsShown() then Wn.Close() else Wn.Open() end
end

function Wn.IsOpen() return f ~= nil and f:IsShown() end

function Wn.ShowStep(key)
    Wn.Open("plan")
    Q.PlanView.ScrollTo(key)
end

function Wn.ShowLog()
    Wn.Open()
    Q.LogView.Open(f)
end

function Wn.ShowItem(id)
    Wn.Open("items")
    Q.ListView.ShowItem(id)
end

function Wn.ShowQuest(questID)
    Wn.Open("items")
    Q.ListView.ShowQuest(questID)
end

Q.Listen("Analyzed", function() if Wn.IsOpen() and not Q.Confirm.IsOpen() then Wn.Render() end end)
Q.Listen("IndexProgress", function() if Wn.IsOpen() then Wn.Render() end end)
Q.Listen("Failed", function() if Wn.IsOpen() then Wn.Render() end end)
Q.Listen("BankMove", function() if Wn.IsOpen() then Wn.Render() end end)
Q.Listen("Selling", function() if Wn.IsOpen() then Wn.Render() end end)
Q.Listen("Gaps", function() if Wn.IsOpen() then Wn.Render() end end)
