-- The Items tab: every quest item in bags and bank, sorted by what to do
-- with it, with a search box and filter chips. A click shows it in the
-- detail pane on the right. Opened from a quest's menu it lists that quest's items
-- only, with a chip that says so and takes the limit away.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local V = {}
Q.ListView = V

local frame, sf, child, bar, search, chipRow, questChip
local chips = {}
local filter, text, picked = "all", "", nil
local questFilter = nil

V.FILTERS = {
    { key = "all", label = L["All"] },
    { key = "turnin", label = L["Hand in"] },
    { key = "start", label = L["Start"] },
    { key = "accept", label = L["Take"] },
    { key = "active", label = L["In progress"] },
    { key = "bank", label = L["Bank"] },
    { key = "sell", label = L["Sell"] },
    { key = "decide", label = L["Check"] },
    { key = "delete", label = L["Delete"] },
    { key = "keep", label = L["Kept"] },
    { key = "inbank", label = L["In the bank"] },
}

local function matches(item)
    if questFilter then
        local hit = false
        for _, l in ipairs(item.links) do if l.quest == questFilter then hit = true break end end
        if not hit then return false end
    end
    local a = item.action
    if filter == "decide" then
        if a ~= "suggest" and a ~= "review" then return false end
    elseif filter == "inbank" then
        if item.bank <= 0 then return false end
    elseif filter ~= "all" and a ~= filter then
        return false
    end
    if text ~= "" then
        local hay = { item.name or "", item.why or "" }
        for _, l in ipairs(item.links) do hay[#hay + 1] = l.status.title or "" end
        if not Q.Analyze.Fold(table.concat(hay, " ")):find(text, 1, true) then return false end
    end
    return true
end

local function count(key, items)
    local n = 0
    local save = filter
    filter = key
    for _, it in ipairs(items) do if matches(it) then n = n + 1 end end
    filter = save
    return n
end

local ROW_H = 38

local rows = K.Pool(function(parent)
    local r = K.Row(parent, ROW_H)
    r.icon = K.ItemIcon(r, 26)
    r.icon:SetPoint("LEFT", 10, 0)
    r.name = K.Text(r, "body", "VALUE")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 1)
    r.name:SetJustifyH("LEFT")
    r.sub = K.Text(r, "tiny", "LABEL")
    r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 0)
    r.sub:SetJustifyH("LEFT")
    r.badge = K.Badge(r, 18)
    r.badge:SetPoint("RIGHT", -10, 0)
    r.name:SetPoint("RIGHT", r.badge, "LEFT", -10, 0)
    r.sub:SetPoint("RIGHT", r.badge, "LEFT", -10, 0)
    r:SetScript("OnClick", function(self) V.Pick(self.item) end)
    r.icon.onClick = function() V.Pick(r.item) end
    function r.Set(item)
        r.item = item
        r.icon.Set(item, item.bags + item.bank)
        r.name:SetText(item.name or "?")
        local qc = K.QualityColor(item.quality)
        if qc and item.quality and item.quality >= 2 then r.name:SetTextColor(qc[1], qc[2], qc[3]) else K.SetInk(r.name, "VALUE") end
        local parts = { Q.Analyze.LABEL[item.action] or item.action }
        if item.quest then parts[#parts + 1] = "\"" .. Q.Analyze.Title(item.quest) .. "\"" end
        if item.bank > 0 then parts[#parts + 1] = item.bags > 0 and L["bags + bank"] or L["bank"] end
        r.sub:SetText(table.concat(parts, "  ·  "))
        r.badge.Set(item.action)
        r.Pick(picked == item.id)
    end
    return r
end)

function V.Build(parent)
    frame = CreateFrame("Frame", nil, parent)

    search = API.Input(frame, { search = true, hint = L["Search items and quests"], onChange = function(t)
        text = Q.Analyze.Fold(strtrim(t or ""))
        V.Render()
    end })
    search:SetPoint("TOPLEFT", 12, -8)
    search:SetPoint("RIGHT", frame, "RIGHT", -12, 0)

    chipRow = CreateFrame("Frame", nil, frame)
    chipRow:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -8)
    chipRow:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
    chipRow:SetHeight(48)
    questChip = API.Chip(chipRow, "")
    questChip:SetScript("OnClick", function()
        questFilter = nil
        V.Render()
    end)
    K.Tip(questChip, L["Only this quest"], { L["Click: show every item again."] })
    for _, f in ipairs(V.FILTERS) do
        local c = API.Chip(chipRow, f.label)
        c.key = f.key
        c:SetScript("OnClick", function()
            filter = f.key
            questFilter = nil
            V.Render()
        end)
        chips[#chips + 1] = c
    end

    sf = CreateFrame("ScrollFrame", nil, frame)
    sf:SetPoint("TOPLEFT", chipRow, "BOTTOMLEFT", -12, -6)
    sf:SetPoint("BOTTOMRIGHT", -10, 0)
    child = CreateFrame("Frame", nil, sf)
    child:SetSize(300, 10)
    sf:SetScrollChild(child)
    sf:SetScript("OnSizeChanged", function(_, w) child:SetWidth(w) end)
    bar = API.Scroll(sf, { step = ROW_H * 2 })

    frame.empty = K.Text(frame, "body", "LABEL", "CENTER")
    frame.empty:SetPoint("TOP", sf, "TOP", 0, -40)
    V.frame = frame
    return frame
end

-- Chips flow in rows across the width.
local function layoutChips(items)
    local x, row = 0, 0
    local width = chipRow:GetWidth() or 300
    questChip:SetShown(questFilter ~= nil)
    if questFilter then
        questChip.text:SetText("\"" .. Q.Analyze.Title(questFilter) .. "\"")
        questChip.FitWidth()
        questChip.SetOn(true)
        questChip:ClearAllPoints()
        questChip:SetPoint("TOPLEFT", chipRow, "TOPLEFT", 0, 0)
        x = (questChip:GetWidth() or 60) + 6
    end
    for _, c in ipairs(chips) do
        local n = count(c.key, items)
        local f
        for _, ff in ipairs(V.FILTERS) do if ff.key == c.key then f = ff end end
        c.text:SetText(c.key == "all" and f.label or string.format("%s %d", f.label, n))
        c.FitWidth()
        c:SetShown(c.key == "all" or n > 0 or filter == c.key)
        if c:IsShown() then
            local w = c:GetWidth() or 60
            if x > 0 and x + w > width then x, row = 0, row + 1 end
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", chipRow, "TOPLEFT", x, -row * 26)
            x = x + w + 6
        end
        c.SetOn(filter == c.key and not (questFilter and c.key == "all"))
    end
    chipRow:SetHeight((row + 1) * 26)
end

function V.Render()
    if not frame then return end
    local result = Q.Analyze.result
    rows.ReleaseAll()
    if not result then return end
    layoutChips(result.items)
    local y, shown, pickedItem = 0, 0, nil
    for _, it in ipairs(result.items) do
        if matches(it) then
            local r = rows.Get(child)
            r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", child, "RIGHT", 0, 0)
            r.Set(it)
            y = y + ROW_H
            shown = shown + 1
            if it.id == picked then pickedItem = it end
        end
    end
    child:SetHeight(y + 8)
    bar.Update()
    if shown == 0 then
        frame.empty:SetText(#result.items == 0 and L["No quest items. Nothing to do!"] or L["Nothing matches."])
        frame.empty:Show()
    else
        frame.empty:Hide()
    end
    -- Keep the detail on the same item across refreshes.
    if picked and not pickedItem then pickedItem = result.byId[picked] end
    Q.Detail.Show(pickedItem)
end

function V.Pick(item)
    picked = item and item.id or nil
    V.Render()
end

function V.ShowItem(id)
    filter, text, questFilter = "all", "", nil
    if search then search:SetText("") end
    picked = id
    V.Render()
end

function V.ShowQuest(questID)
    filter, text = "all", ""
    if search then search:SetText("") end
    questFilter = questID
    picked = nil
    local result = Q.Analyze.result
    for _, it in ipairs(result and result.items or {}) do
        for _, l in ipairs(it.links) do
            if l.quest == questID then picked = it.id break end
        end
        if picked then break end
    end
    V.Render()
end
