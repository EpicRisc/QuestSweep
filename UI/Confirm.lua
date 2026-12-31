-- The delete dialog. The game deletes one item per click, so the dialog shows
-- the whole list once and its big button takes the next stack with each click:
-- "Delete: Troll Temper (3 of 7)". Nothing goes without a click on it.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local C = {}
Q.Confirm = C

local ROWS = 7
local frame, card, queue, opts

local function build(window)
    frame = CreateFrame("Frame", nil, window)
    frame:SetAllPoints(window)
    frame:SetFrameLevel(window:GetFrameLevel() + 60)
    frame:EnableMouse(true)
    frame:Hide()
    local dim = frame:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.6)

    card = CreateFrame("Frame", nil, frame)
    card:SetSize(460, 120 + ROWS * 30 + 70)
    card:SetPoint("CENTER", 0, 10)
    API.Skin(card, { window = true })

    card.badge = K.Badge(card, 26)
    card.badge:SetPoint("TOPLEFT", 18, -18)
    card.title = K.Text(card, "head", "TITLE")
    card.title:SetPoint("LEFT", card.badge, "RIGHT", 10, 6)
    card.sub = K.Text(card, "small", "LABEL")
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)

    card.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, card)
        r:SetHeight(28)
        r:SetPoint("TOPLEFT", 18, -66 - (i - 1) * 30)
        r:SetPoint("RIGHT", card, "RIGHT", -18, 0)
        r.icon = K.ItemIcon(r, 24)
        r.icon:SetPoint("LEFT", 0, 0)
        r.name = K.Text(r, "body", "VALUE")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 10, 0)
        r.name:SetPoint("RIGHT", r, "RIGHT", -90, 0)
        r.name:SetJustifyH("LEFT")
        r.note = K.Text(r, "small", "LABEL", "RIGHT")
        r.note:SetPoint("RIGHT", r, "RIGHT", -24, 0)
        r.mark = K.Badge(r, 16)
        r.mark:SetPoint("RIGHT", 0, 0)
        r.strike = r:CreateTexture(nil, "OVERLAY")
        r.strike:SetHeight(1)
        r.strike:SetPoint("LEFT", r.name, "LEFT", 0, 0)
        r.strike:SetPoint("RIGHT", r.note, "RIGHT", 0, 0)
        r.strike:SetColorTexture(1, 1, 1, 0.35)
        card.rows[i] = r
    end
    card.more = K.Text(card, "small", "LABEL")
    card.more:SetPoint("TOPLEFT", 18, -66 - ROWS * 30 - 2)

    card.bar = API.ProgressBar(card, 6)
    card.bar:SetPoint("BOTTOMLEFT", 18, 64)
    card.bar:SetPoint("BOTTOMRIGHT", -18, 64)
    API.BarAccent(card.bar)

    card.go = API.Button(card, "", 32)
    card.go:SetPoint("BOTTOMLEFT", 18, 18)
    card.go:SetPoint("BOTTOMRIGHT", card, "BOTTOM", 60, 18)
    card.go:SetScript("OnClick", function() C.Next() end)

    card.cancel = API.Button(card, L["Done"], 32)
    card.cancel:SetPoint("BOTTOMLEFT", card.go, "BOTTOMRIGHT", 8, 0)
    card.cancel:SetPoint("BOTTOMRIGHT", -18, 18)
    card.cancel:SetScript("OnClick", function() C.Close() end)

    card.hint = K.Text(card, "tiny", "LABEL")
    card.hint:SetPoint("BOTTOMLEFT", card.bar, "TOPLEFT", 0, 6)
    card.hint:SetText(L["The game allows one delete per click."])

    card.msg = K.Text(card, "small", "WARN", "RIGHT")
    card.msg:SetPoint("BOTTOMRIGHT", card.bar, "TOPRIGHT", 0, 6)

    -- The window behind it stands still while the dialog is open: bring it up to date.
    frame:SetScript("OnHide", function()
        if queue then Q.Act.Soon(0.1) end
        queue = nil
    end)
end

local function render()
    local list = queue.list
    local total, finished = #list, 0
    for _, e in ipairs(list) do if e.done then finished = finished + 1 end end
    card.title:SetText(opts.title or L["Delete"])
    card.sub:SetText(opts.sub or string.format(L["%d items"], total))
    card.badge.Set(opts.action or "delete")

    -- Show the current entry and the ones around it.
    local cur = queue.Current()
    local first = 1
    if cur then
        for i, e in ipairs(list) do if e == cur then first = math.max(1, i - 2) break end end
    end
    first = math.min(first, math.max(1, total - ROWS + 1))
    for i = 1, ROWS do
        local r = card.rows[i]
        local e = list[first + i - 1]
        if e then
            r:Show()
            r.icon.Set({ id = e.id, link = e.link, icon = e.icon, quality = e.quality })
            r.name:SetText(e.name or ("item:" .. e.id))
            if e.kept then
                r.note:SetText(L["Kept"])
            elseif e.left then
                r.note:SetText(string.format(L["%d extra"], e.left))
            else
                r.note:SetText(e.where == "bank" and L["bank"] or "")
            end
            if e.kept then
                r.mark:Hide()
                r.strike:Hide()
                r:SetAlpha(0.55)
            elseif e.done then
                r.mark:Show()
                r.mark.SetGlyph(K.Media("check"), K.Ink("GOOD"))
                r.strike:Show()
                r:SetAlpha(0.55)
            elseif e == cur then
                r.mark:Show()
                r.mark.Set(opts.action or "delete")
                r.strike:Hide()
                r:SetAlpha(1)
            else
                r.mark:Hide()
                r.strike:Hide()
                r:SetAlpha(0.85)
            end
        else
            r:Hide()
        end
    end
    local hidden = total - ROWS
    card.more:SetText(hidden > 0 and string.format(L["%d in all"], total) or "")
    card.bar:SetValue(total > 0 and finished / total or 1)

    if cur then
        local label = string.format(L["Delete: %s"], cur.name or "?")
        card.go.text:SetText(label)
        K.SetInk(card.go.text, "BAD")
        card.go.SetOff(false)
        card.cancel.text:SetText(L["Stop"])
    else
        card.go.text:SetText(L["All gone"])
        K.SetInk(card.go.text, "GOOD")
        card.go.SetOff(true)
        card.cancel.text:SetText(L["Close"])
    end
end

function C.Open(window, entries, o)
    if not frame then build(window) end
    if #entries == 0 then return end
    opts = o or {}
    queue = Q.Act.NewQueue(entries)
    card.msg:SetText("")
    frame:Show()
    render()
end

function C.Next()
    if not queue then return end
    local ok, info, e = queue.Next()
    if ok then
        card.msg:SetText("")
    elseif info then
        card.msg:SetText(info)
    end
    render()
    if not queue.Current() then
        if opts.onDone then Q.Try(opts.onDone, queue.deleted) end
        C_Timer.After(1.2, function()
            if frame:IsShown() and queue and not queue.Current() then C.Close() end
        end)
    end
end

function C.Close()
    if frame then frame:Hide() end
end

function C.IsOpen() return frame ~= nil and frame:IsShown() end
