-- The deletion log over the window: every item QuestSweep deleted on this character,
-- with the time and the reason. Opens from the footer, the options or /qs log.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local V = {}
Q.LogView = V

local ROW_H = 38
local frame, card, sf, child, bar

local rows = K.Pool(function(parent)
    local r = K.Row(parent, ROW_H)
    r.icon = K.ItemIcon(r, 26)
    r.icon:SetPoint("LEFT", 10, 0)
    r.when = K.Text(r, "tiny", "LABEL", "RIGHT")
    r.when:SetPoint("RIGHT", -12, 0)
    r.name = K.Text(r, "body", "VALUE")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 1)
    r.name:SetPoint("RIGHT", r, "RIGHT", -110, 0)
    r.name:SetJustifyH("LEFT")
    r.why = K.Text(r, "tiny", "LABEL")
    r.why:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 0)
    r.why:SetPoint("RIGHT", r, "RIGHT", -110, 0)
    r.why:SetJustifyH("LEFT")
    -- The whole reason: the row cuts a long one off.
    K.Tip(r, function(self) return self.entry and self.name:GetText() end,
        function(self) return { self.entry.why or "", Q.Log.When(self.entry.at) } end)
    function r.Set(e)
        r.entry = e
        local info = Q.Inv.Info(e.id)
        r.icon.Set({ id = e.id, link = info.link, icon = info.icon, quality = info.quality })
        local name = e.name or info.name or ("item:" .. e.id)
        r.name:SetText((e.count or 1) > 1 and string.format("%s ×%d", name, e.count) or name)
        r.why:SetText(e.why or "")
        r.when:SetText(Q.Log.When(e.at))
    end
    return r
end)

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
    card:SetSize(560, 440)
    card:SetPoint("CENTER", 0, 0)
    API.Skin(card, { window = true })
    card.close = API.Close(card, function() V.Close() end)
    card.close:SetPoint("TOPRIGHT", -10, -10)
    card.title = K.Text(card, "head", "TITLE")
    card.title:SetPoint("TOPLEFT", 18, -16)
    card.title:SetText(L["Deletion log"])
    card.sub = K.Text(card, "small", "LABEL")
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -3)
    card.sub:SetPoint("RIGHT", card, "RIGHT", -18, 0)
    card.sub:SetJustifyH("LEFT")
    card.sub:SetText(L["What was deleted on this character, newest first."])

    sf = CreateFrame("ScrollFrame", nil, card)
    sf:SetPoint("TOPLEFT", 8, -62)
    sf:SetPoint("BOTTOMRIGHT", -18, 14)
    child = CreateFrame("Frame", nil, sf)
    child:SetSize(530, 10)
    sf:SetScrollChild(child)
    sf:SetScript("OnSizeChanged", function(_, w) child:SetWidth(w) end)
    bar = API.Scroll(sf, { step = ROW_H * 2 })

    card.empty = K.Text(card, "body", "LABEL", "CENTER")
    card.empty:SetPoint("TOPLEFT", 40, -150)
    card.empty:SetPoint("RIGHT", card, "RIGHT", -40, 0)
    card.empty:SetWordWrap(true)
    card.empty:SetText(L["Nothing recorded yet. The log starts with version 1.2.0."])
end

function V.Render()
    if not V.IsOpen() then return end
    rows.ReleaseAll()
    local list = Q.Log.Entries()
    for i, e in ipairs(list) do
        local r = rows.Get(child)
        r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(i - 1) * ROW_H)
        r:SetPoint("RIGHT", child, "RIGHT", 0, 0)
        r.Set(e)
    end
    child:SetHeight(#list * ROW_H + 8)
    bar.Update()
    card.empty:SetShown(#list == 0)
end

function V.Open(window)
    if not frame then build(window) end
    frame:Show()
    V.Render()
end

function V.Close() if frame then frame:Hide() end end

function V.IsOpen() return frame ~= nil and frame:IsShown() end
