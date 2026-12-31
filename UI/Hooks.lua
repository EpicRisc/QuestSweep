-- QuestSweep everywhere else: lines on item tooltips, a row in the quest menu, a
-- data text, slash commands, the AddOns compartment, a key binding and a
-- small helper on the bank while it is open.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit
local me = Q.me

----------------------------------------------------------------------------
-- Tooltips
----------------------------------------------------------------------------

Q.OnStart(function()
    if type(me.AddTooltipLines) ~= "function" then return end
    me.AddTooltipLines("item", function(lines, data)
        if Q.Setting("tooltip") == false then return end
        local id = data and Q.Num(data.itemID)
        local result = Q.Analyze.result
        local item = id and result and result.byId[id]
        if not item then return end
        lines.Tag(Q.Analyze.LABEL[item.action] or item.action, K.ActionColor(item.action))
        lines.Section("QuestSweep")
        lines.Text(item.why or "")
        local doubt = Q.Facts.DoubtLine(item)
        if doubt then lines.Text(doubt) end
        for i, l in ipairs(item.links) do
            if i > 3 then break end
            lines.Line(l.status.title or "?", K.StateWord(l.status), K.Ink(K.STATE_INK[l.status.state] or "LABEL"))
        end
        if (item.surplus or 0) > 0 then
            lines.Line(L["Extra copies"], tostring(item.surplus), K.Ink("WARN"))
        end
        lines.Hint(L["/qs opens QuestSweep"])
    end)
end)

----------------------------------------------------------------------------
-- Quest menu: "QuestSweep: 3 items"
----------------------------------------------------------------------------

local function itemsOf(questID)
    local result = Q.Analyze.result
    local qe = result and result.quests[questID]
    return qe and #qe.items or 0
end

Q.OnStart(function()
    if type(me.AddQuestMenu) ~= "function" then return end
    me.AddQuestMenu("items", {
        label = function(quest)
            local n = itemsOf(quest.questID)
            if n == 0 then return nil end
            return string.format(L["QuestSweep: its items (%d)"], n)
        end,
        show = function(quest) return itemsOf(quest.questID) > 0 end,
        onClick = function(quest) Q.UI.ShowQuest(quest.questID) end,
    })
end)

----------------------------------------------------------------------------
-- Data text
----------------------------------------------------------------------------

local function dataValue()
    local result = Q.Analyze.result
    if not result then return "..." end
    return result.slotsUsed
end

Q.OnStart(function()
    if type(me.AddDataText) ~= "function" then return end
    me.AddDataText("items", {
        label = L["Quest items"],
        icon = K.Media("logo"),
        text = function()
            local result = Q.Analyze.result
            local v = dataValue()
            if result and result.slotsUsed == 0 then
                local g = K.Ink("GOOD")
                return L["Quest items"], v, g[1], g[2], g[3]
            end
            return L["Quest items"], v
        end,
        tooltip = function(tip)
            local plan = Q.Plan.current
            if not plan then tip.Text(L["QuestSweep is reading the quest database..."]) return end
            tip.Line(L["Bag slots with quest items"], plan.result.slotsUsed)
            for _, step in ipairs(plan.steps) do
                if not step.done then tip.Line(step.title, step.count) end
            end
            tip.Hint(L["Click: open QuestSweep"])
        end,
        click = function() Q.UI.Toggle() end,
        sample = "12",
    })
end)

Q.Listen("Analyzed", function()
    if type(me.UpdateDataText) == "function" then pcall(me.UpdateDataText, "items") end
end)

----------------------------------------------------------------------------
-- Commands, compartment, key binding
----------------------------------------------------------------------------

local function command(msg)
    local word = strtrim((msg or ""):lower())
    if word == "" then
        Q.UI.Toggle()
    elseif word == "route" then
        Q.Act.Refresh()   -- from where the player stands now
        local plan = Q.Plan.current
        if plan and #plan.route.stops > 0 then Q.Nav.Route(plan.route.stops) else Q.Print(L["No route right now."]) end
    elseif word == "items" then
        Q.UI.Open("items")
    elseif word == "log" then
        Q.UI.ShowLog()
    elseif word == "gaps" then
        Q.Gaps.Open()
    elseif word == "reset" then
        wipe(Q.char.overrides)
        Q.Print(L["Your choices are cleared; QuestSweep decides again."])
        Q.Act.Refresh()
    elseif word == "rebuild" then
        Q.db.index = {}
        Q.Print(L["The quest index is built again after /reload."])
    else
        Q.Print(L["/qs - open or close QuestSweep"])
        Q.Print(L["/qs items - the item list"])
        Q.Print(L["/qs route - start the route"])
        Q.Print(L["/qs log - what was deleted, when and why"])
        Q.Print(L["/qs gaps - what the quest data doesn't know, as a text to copy"])
        Q.Print(L["/qs reset - forget your keep/bank/delete choices"])
    end
end

SLASH_QUESTSWEEP1 = "/questsweep"
SLASH_QUESTSWEEP2 = "/qs"
SlashCmdList.QUESTSWEEP = command

Q.OnStart(function()
    if type(me.RegisterCommand) == "function" then
        me.RegisterCommand("questsweep", command, L["/dui questsweep - open QuestSweep"])
    end
end)

function QuestSweep_OnCompartmentClick() Q.UI.Toggle() end
function QuestSweep_Toggle() Q.UI.Toggle() end

BINDING_HEADER_QUESTSWEEP = "QuestSweep"
BINDING_NAME_QUESTSWEEP_TOGGLE = L["Open or close QuestSweep"]

----------------------------------------------------------------------------
-- Bank helper: a small bar on the bank while it is open
----------------------------------------------------------------------------

local helper
local placeHelper

local function buildHelper()
    helper = CreateFrame("Frame", "QuestSweepBankHelper", UIParent)
    helper:SetSize(420, 46)
    -- Daylight UI's windows live on MEDIUM; the bar sits beside them, not above.
    helper:SetFrameStrata("MEDIUM")
    helper:SetClampedToScreen(true)
    helper:Hide()
    API.Skin(helper, { window = true })
    helper.logo = K.Tex(helper, K.Media("logo"), 22, K.Accent())
    helper.logo:SetPoint("LEFT", 12, 0)
    helper.text = K.Text(helper, "small", "TEXT")
    helper.text:SetPoint("LEFT", helper.logo, "RIGHT", 10, 0)
    helper.open = API.Button(helper, L["Open"], 24)
    helper.open.FitWidth(64)
    helper.open:SetPoint("RIGHT", -10, 0)
    helper.open:SetScript("OnClick", function() Q.UI.ShowStep("bank") end)
    helper.go = API.Button(helper, L["Deposit & fetch"], 24)
    helper.go.FitWidth(110)
    helper.go:SetPoint("RIGHT", helper.open, "LEFT", -6, 0)
    API.MainButton(helper.go, true)
    helper.go:SetScript("OnClick", function()
        local step = Q.Plan.current and Q.Plan.current.byKey.bank
        if not step then return end
        Q.Act.Move(step.items, "bank", function() Q.Act.Move(step.fetch, "bags") end)
    end)
    -- The bank or the bags may open, close or move while it shows: keep clear of them.
    helper:SetScript("OnUpdate", function(self, elapsed)
        self.wait = (self.wait or 0) - elapsed
        if self.wait > 0 then return end
        self.wait = 0.25
        placeHelper()
    end)
end

-- Where a frame sits, in UIParent's units; nil while it isn't shown.
local function boxOf(f)
    if not (type(f) == "table" and f.IsVisible and f:IsVisible()) then return nil end
    local l, b, w, h = f:GetLeft(), f:GetBottom(), f:GetWidth(), f:GetHeight()
    if not (l and b and w and h) then return nil end
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return { l = l * s, b = b * s, r = (l + w) * s, t = (b + h) * s }
end

-- A window with all it shows around itself, such as the strip of bag slots over
-- the bank: one box around the lot. Only read, never touched.
local function extentOf(f)
    local box = boxOf(f)
    if not box then return nil end
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    pcall(function()
        for _, c in ipairs({ f:GetChildren() }) do
            local cb = boxOf(c)
            -- Something as big as the screen isn't part of the window's look.
            if cb and not (cb.r - cb.l >= sw * 0.9 and cb.t - cb.b >= sh * 0.9) then
                box.l, box.b = math.min(box.l, cb.l), math.min(box.b, cb.b)
                box.r, box.t = math.max(box.r, cb.r), math.max(box.t, cb.t)
            end
        end
    end)
    return box
end

local function overlaps(a, b)
    return a.l < b.r and b.l < a.r and a.b < b.t and b.b < a.t
end

local GAP = 6

-- Next to the bank or the bags, never on them: above the bank, below it, then
-- above or below the bags, each lined up left or right. The first free spot on
-- the screen wins; with none, the top of the screen.
function placeHelper()
    local bank = extentOf((API.GetFrame and API.GetFrame("bank")) or BankFrame)
    local bags = extentOf(API.GetFrame and API.GetFrame("bags"))
    local w, h = helper:GetWidth(), helper:GetHeight()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local x, y
    for _, f in ipairs({ bank or false, bags or false }) do
        if f then
            for _, t in ipairs({ { f.l, f.t + GAP }, { f.r - w, f.t + GAP }, { f.l, f.b - GAP - h }, { f.r - w, f.b - GAP - h } }) do
                local box = { l = t[1], b = t[2], r = t[1] + w, t = t[2] + h }
                local free = box.l >= 0 and box.b >= 0 and box.r <= sw and box.t <= sh
                    and not (bank and overlaps(box, bank)) and not (bags and overlaps(box, bags))
                if free then x, y = t[1], t[2] break end
            end
        end
        if x then break end
    end
    local at = x and (math.floor(x) .. ":" .. math.floor(y)) or "top"
    if at == helper.at then return end
    helper.at = at
    helper:ClearAllPoints()
    if x then
        helper:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        helper:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end

local function updateHelper()
    if not helper then return end
    local step = Q.Plan.current and Q.Plan.current.byKey.bank
    if not (Q.Inv.bankOpen and step and not step.done) or Q.Setting("bankHelper") == false then
        helper:Hide()
        return
    end
    local parts = {}
    if #step.items > 0 then parts[#parts + 1] = string.format(L["%d to deposit"], #step.items) end
    if #step.fetch > 0 then parts[#parts + 1] = string.format(L["%d to fetch"], #step.fetch) end
    if #step.purge > 0 then parts[#parts + 1] = string.format(L["%d to delete"], #step.purge) end
    helper.text:SetText("QuestSweep: " .. table.concat(parts, " · "))
    helper.go:SetShown(#step.items + #step.fetch > 0)
    helper.go.SetOff(Q.Act.busy ~= nil)
    helper.go.text:SetText(Q.Act.busy and L["Moving..."] or L["Deposit & fetch"])
    -- As wide as its words: nothing cut off.
    local tw = helper.text.GetUnboundedStringWidth and helper.text:GetUnboundedStringWidth() or helper.text:GetStringWidth()
    local buttons = helper.open:GetWidth() + (#step.items + #step.fetch > 0 and helper.go:GetWidth() + 6 or 0)
    helper:SetWidth(math.max(260, math.ceil(12 + 22 + 10 + (tw or 0) + 10 + buttons + 10)))
    helper.at = nil
    placeHelper()
    helper:Show()
end

Q.Listen("BankOpened", function()
    if Q.Setting("bankHelper") == false then return end
    if not helper then buildHelper() end
    C_Timer.After(0.5, updateHelper)
end)
Q.Listen("BankClosed", function() if helper then helper:Hide() end end)
Q.Listen("Analyzed", function() if helper and Q.Inv.bankOpen then updateHelper() end end)
Q.Listen("BankMove", function() if helper then updateHelper() end end)
