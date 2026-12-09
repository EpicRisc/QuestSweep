-- QuestSweep's own small pieces on top of Daylight UI's window kit: item icons,
-- action badges, rows that light on hover, pools, and colors.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API

local K = {}
Q.Kit = K

function K.Media(name) return Q.MEDIA .. name .. ".png" end

function K.Ink(key)
    local c = API.Colors()[key]
    return c or { 1, 1, 1 }
end

function K.Accent() return { API.Accent() } end

function K.ActionColor(action) return Q.Analyze.COLOR[action] or K.Ink("TEXT") end

function K.Text(parent, size, ink, justify)
    local fs = API.Text(parent, size or "body", justify)
    if ink then
        local c = type(ink) == "table" and ink or K.Ink(ink)
        fs:SetTextColor(c[1], c[2], c[3])
    end
    fs:SetWordWrap(false)
    return fs
end

function K.SetInk(fs, ink)
    local c = type(ink) == "table" and ink or K.Ink(ink)
    fs:SetTextColor(c[1], c[2], c[3])
end

-- A big number in the player's font.
function K.BigText(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(API.Font(), size or 34, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.6)
    return fs
end

function K.Tex(parent, file, size, color, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(file)
    if size then t:SetSize(size, size) end
    if color then t:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
    return t
end

-- A small glyph before a Daylight UI button's words (API.Button has none), in the
-- accent, grey while the button is off. file nil takes it away. Call it after the
-- text and SetOff: it also sizes the button (at least min wide).
local BTN_ICON, BTN_GAP = 14, 5
function K.ButtonIcon(b, file, min)
    local w = b.text:GetStringWidth()
    if type(w) ~= "number" then w = 40 end
    if not file then
        if b.qsIcon then
            b.qsIcon:Hide()
            b.text:ClearAllPoints()
            b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
        end
        b.FitWidth(min)
        return
    end
    if not b.qsIcon then
        b.qsIcon = b:CreateTexture(nil, "ARTWORK")
        b.qsIcon:SetSize(BTN_ICON, BTN_ICON)
    end
    local icon = b.qsIcon
    icon:SetTexture(K.Media(file))
    if b.off then
        icon:SetVertexColor(0.5, 0.5, 0.5, 0.6)
    else
        local c = K.Accent()
        icon:SetVertexColor(c[1], c[2], c[3], 1)
    end
    local group = BTN_ICON + BTN_GAP + w
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", b, "CENTER", -math.floor(group / 2 + 0.5), 0)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", icon, "RIGHT", BTN_GAP, 1)
    icon:Show()
    b:SetWidth(math.max(min or 56, math.ceil(w) + 28 + BTN_ICON + BTN_GAP))
end

-- A filled rectangle in one of the window's surface colors.
function K.Fill(parent, key, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    local c = API.CardColors()[key] or { 1, 1, 1, 0.04 }
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    return t
end

----------------------------------------------------------------------------
-- Action badge: a colored dot with a white glyph
----------------------------------------------------------------------------

K.GLYPH = {
    turnin = "question", start = "exclaim", active = "hourglass", accept = "exclaim",
    bank = "bank", sell = "coin", review = "magnifier", suggest = "trash", delete = "trash", keep = "check",
}

function K.Badge(parent, size)
    local b = CreateFrame("Frame", nil, parent)
    size = size or 16
    b:SetSize(size, size)
    b.dot = K.Tex(b, K.Media("dot"), size, nil, "ARTWORK")
    b.dot:SetPoint("CENTER")
    b.glyph = K.Tex(b, K.Media("check"), math.floor(size * 0.62 + 0.5), { 1, 1, 1 }, "OVERLAY")
    b.glyph:SetPoint("CENTER")
    function b.Set(action)
        local c = K.ActionColor(action)
        b.dot:SetVertexColor(c[1], c[2], c[3])
        b.glyph:SetTexture(K.Media(K.GLYPH[action] or "check"))
        -- dark glyph on the light dots
        local light = (c[1] + c[2] + c[3]) / 3 > 0.72
        local g = light and 0.12 or 1
        b.glyph:SetVertexColor(g, g, g)
    end
    function b.SetGlyph(file, c)
        c = c or K.Accent()
        b.dot:SetVertexColor(c[1], c[2], c[3])
        b.glyph:SetTexture(file)
        b.glyph:SetVertexColor(1, 1, 1)
    end
    return b
end

-- Badge plus the action's word in its color.
function K.ActionTag(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(100, 16)
    f.badge = K.Badge(f, 14)
    f.badge:SetPoint("LEFT")
    f.text = K.Text(f, "small")
    f.text:SetPoint("LEFT", f.badge, "RIGHT", 5, 0)
    function f.Set(action, word)
        f.badge.Set(action)
        f.text:SetText(word or Q.Analyze.LABEL[action] or action)
        K.SetInk(f.text, K.ActionColor(action))
        f:SetWidth(19 + (f.text:GetStringWidth() or 40))
    end
    return f
end

----------------------------------------------------------------------------
-- Item icon with quality edge and count
----------------------------------------------------------------------------

local function qualityColor(q)
    if type(q) ~= "number" then return nil end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return { c.r, c.g, c.b } end
    if C_Item and C_Item.GetItemQualityColor then
        local r, g, b = C_Item.GetItemQualityColor(q)
        if r then return { r, g, b } end
    end
end
K.QualityColor = qualityColor

function K.ItemIcon(parent, size)
    local f = CreateFrame("Button", nil, parent)
    size = size or 32
    f:SetSize(size, size)
    f.edge = f:CreateTexture(nil, "BACKGROUND")
    f.edge:SetAllPoints()
    f.edge:SetColorTexture(0, 0, 0, 0.8)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.count = f:CreateFontString(nil, "OVERLAY")
    f.count:SetFont(API.Font(), math.max(9, math.floor(size * 0.36)), "OUTLINE")
    f.count:SetPoint("BOTTOMRIGHT", -1, 2)
    f:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then GameTooltip:SetHyperlink(self.link) else GameTooltip:SetItemByID(self.itemID) end
        GameTooltip:Show()
        if self.onEnter then self.onEnter(self) end
    end)
    f:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if self.onLeave then self.onLeave(self) end
    end)
    f:SetScript("OnClick", function(self)
        if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            ChatEdit_InsertLink(self.link)
        elseif self.onClick then
            self.onClick(self)
        end
    end)
    function f.Set(item, count)
        f.itemID, f.link = item and item.id, item and item.link
        f.icon:SetTexture(item and item.icon or 134400)
        local c = qualityColor(item and item.quality)
        if c then f.edge:SetColorTexture(c[1] * 0.7, c[2] * 0.7, c[3] * 0.7, 1) else f.edge:SetColorTexture(0, 0, 0, 0.8) end
        if count and count > 1 then f.count:SetText(count) else f.count:SetText("") end
    end
    return f
end

----------------------------------------------------------------------------
-- Rows and pools
----------------------------------------------------------------------------

-- A plain row that lights under the mouse.
function K.Row(parent, height)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(height or 40)
    r.light = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.light:SetAllPoints()
    r.light:SetColorTexture(1, 1, 1, 0.06)
    r.light:SetAlpha(0)
    r:HookScript("OnEnter", function(self) API.Light(self.light, true) end)
    r:HookScript("OnLeave", function(self) if not self.picked then API.Light(self.light, false) end end)
    function r.Pick(on)
        r.picked = on and true or nil
        API.Light(r.light, on and true or r:IsMouseOver(), true)
    end
    return r
end

-- Frames made once and lent out per render.
function K.Pool(make)
    local p = { free = {}, used = {} }
    function p.Get(parent)
        local f = table.remove(p.free)
        if not f then f = make(parent) end
        if parent and f:GetParent() ~= parent then f:SetParent(parent) end
        p.used[#p.used + 1] = f
        f:Show()
        return f
    end
    function p.ReleaseAll()
        for _, f in ipairs(p.used) do
            f:Hide()
            f:ClearAllPoints()
            p.free[#p.free + 1] = f
        end
        wipe(p.used)
    end
    return p
end

-- A small text button sized to its word.
function K.Button(parent, text, height, onClick)
    local b = API.Button(parent, text, height or 22)
    b.FitWidth(64)
    if onClick then b:SetScript("OnClick", onClick) end
    function b.Label(t)
        b.text:SetText(t)
        b.FitWidth(64)
    end
    return b
end

-- A button whose first click arms it and the second confirms (within 4 s).
function K.ArmButton(parent, text, armedText, onConfirm, height)
    local b = K.Button(parent, text, height)
    local armedAt
    local function reset()
        armedAt = nil
        b.Label(text)
        b.SetActive(false)
    end
    b:SetScript("OnClick", function()
        if armedAt and GetTime() - armedAt < 4 then
            reset()
            onConfirm()
        else
            armedAt = GetTime()
            b.Label(armedText)
            b.SetActive(true)
            C_Timer.After(4.1, function() if armedAt and GetTime() - armedAt >= 4 then reset() end end)
        end
    end)
    b:HookScript("OnHide", reset)
    function b.SetTexts(t, a) text, armedText = t, a; reset() end
    return b
end

-- A tooltip on any frame of ours.
-- A title and lines in the game tooltip above a frame, now.
function K.ShowTip(frame, title, lines)
    if not title then return end
    GameTooltip:SetOwner(frame, "ANCHOR_TOP")
    GameTooltip:SetText(title, 1, 1, 1)
    local c = K.Ink("TEXT")
    for _, line in ipairs(lines or {}) do
        GameTooltip:AddLine(line, c[1], c[2], c[3], true)
    end
    GameTooltip:Show()
end

function K.Tip(frame, title, lines)
    frame:HookScript("OnEnter", function(self)
        local t = type(title) == "function" and title(self) or title
        K.ShowTip(self, t, type(lines) == "function" and lines(self) or lines)
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

----------------------------------------------------------------------------
-- Words shared by the views
----------------------------------------------------------------------------

K.STATE = {
    ready = L["ready to hand in"],
    active = L["in your log"],
    failed = L["failed"],
    done = L["done"],
    ["repeat"] = L["done, repeatable"],
    open = L["not taken yet"],
    level = L["level too low"],
    rep = L["reputation too low"],
    locked = L["earlier quest missing"],
    never = L["not for you"],
    unknown = L["unknown"],
}

K.STATE_INK = {
    ready = "GOOD", active = "VALUE", failed = "BAD", done = "OFF", ["repeat"] = "LABEL",
    open = "VALUE", level = "WARN", rep = "WARN", locked = "WARN", never = "OFF", unknown = "OFF",
}

K.REL = {
    o = L["asks for it"],
    s = L["gives it to you"],
    r = L["needs it"],
    b = L["is started by it"],
    u = L["has you use it"],
    x = L["uses it"],
    l = L["names it in your log"],
    w = L["owns it"],
}

function K.StateWord(st)
    local word = K.STATE[st.state] or st.state
    if st.state == "level" and st.reqLevel then word = string.format(L["from level %d"], st.reqLevel) end
    if st.state == "rep" and st.rep then word = string.format(L["from %s"], Q.State.StandingText(st.rep.need)) end
    if st.grey and (st.state == "open" or st.state == "locked" or st.state == "active" or st.state == "ready") then
        word = word .. " · " .. L["grey"]
    end
    return word
end

-- "Gadgetzan, Tanaris" style place line for a stop or spot.
function K.Place(spot, zone)
    if zone and spot and spot.x then
        return string.format("%s  %.0f, %.0f", zone, spot.x * 100, spot.y * 100)
    end
    return zone or (spot and Q.DB.MapName(spot.map)) or L["unknown place"]
end
