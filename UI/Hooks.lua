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
        local plan = Q.Plan.current
        if plan and #plan.route.stops > 0 then Q.Nav.Route(plan.route.stops) else Q.Print(L["No route right now."]) end
    elseif word == "items" then
        Q.UI.Open("items")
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

local function buildHelper()
    helper = CreateFrame("Frame", "QuestSweepBankHelper", UIParent)
    helper:SetSize(420, 46)
    helper:SetFrameStrata("HIGH")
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
    helper.text:SetPoint("RIGHT", helper.go, "LEFT", -10, 0)
end

local function placeHelper()
    local bank = (API.GetFrame and API.GetFrame("bank")) or BankFrame
    helper:ClearAllPoints()
    if bank and bank.IsShown and bank:IsShown() then
        helper:SetPoint("BOTTOMLEFT", bank, "TOPLEFT", 0, 6)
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
