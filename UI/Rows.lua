-- The rows both views are made of: a step's header, an item, a route stop,
-- a quest in progress, a small section label. Each is pooled; a view takes
-- what it needs per render and lays them out top to bottom.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local R = {}
Q.Rows = R

R.PAD = 16

----------------------------------------------------------------------------
-- Buttons on a row (pooled per row, up to three)
----------------------------------------------------------------------------

local function rowButtons(row, n)
    row.buttons = {}
    for i = 1, n do
        local b = API.Button(row, "", 22)
        b:Hide()
        row.buttons[i] = b
    end
    -- Sets the buttons from right to left: { { text, onClick, icon, min, off, active, tip, arm } }
    function row.SetButtons(list)
        local prev
        for i, b in ipairs(row.buttons) do
            local spec = list and list[i]
            b:SetScript("OnClick", nil)
            b:SetScript("OnEnter", nil)
            b.armed = nil
            if spec then
                local function fit(self) K.ButtonIcon(self, spec.icon, spec.min or 56) end
                b.text:SetText(spec.text)
                b.SetOff(spec.off == true)
                b.SetActive(spec.active == true)
                fit(b)
                b:ClearAllPoints()
                if prev then b:SetPoint("RIGHT", prev, "LEFT", -6, 0) else b:SetPoint("RIGHT", row, "RIGHT", -10, 0) end
                if spec.arm then
                    -- First click arms, second within 4 s confirms.
                    local base = spec.text
                    b:SetScript("OnClick", function(self)
                        if self.armed and GetTime() - self.armed < 4 then
                            self.armed = nil
                            self.text:SetText(base)
                            fit(self)
                            self.SetActive(false)
                            spec.onClick(self)
                        else
                            self.armed = GetTime()
                            self.text:SetText(spec.arm)
                            fit(self)
                            self.SetActive(true)
                            C_Timer.After(4.1, function()
                                if self.armed and GetTime() - self.armed >= 4 then
                                    self.armed = nil
                                    self.text:SetText(base)
                                    fit(self)
                                    self.SetActive(false)
                                end
                            end)
                        end
                    end)
                else
                    b:SetScript("OnClick", function(self) spec.onClick(self) end)
                end
                b:SetScript("OnEnter", function(self)
                    if b.Hover then b.Hover(true) end
                    if spec.tip then
                        GameTooltip:SetOwner(self, "ANCHOR_TOP")
                        GameTooltip:SetText(spec.tip, 1, 1, 1, 1, true)
                        GameTooltip:Show()
                    end
                    if spec.secure then spec.secure(self) end
                end)
                b:SetScript("OnLeave", function()
                    if b.Hover then b.Hover(false) end
                    if spec.tip then GameTooltip:Hide() end
                end)
                b:Show()
                prev = b
            else
                b:Hide()
            end
        end
        return prev
    end
end

----------------------------------------------------------------------------
-- Step header
----------------------------------------------------------------------------

R.HEADER_H = 52

R.headers = K.Pool(function(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(R.HEADER_H)
    r.line = API.Rule(r)
    r.line:SetPoint("TOPLEFT", 0, 0)
    r.line:SetPoint("TOPRIGHT", 0, 0)
    r.dot = K.Tex(r, K.Media("dot"), 28, nil, "ARTWORK")
    r.dot:SetPoint("LEFT", R.PAD, -2)
    r.num = K.Text(r, "body", { 1, 1, 1 }, "CENTER")
    r.num:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
    r.check = K.Tex(r, K.Media("check"), 14, { 1, 1, 1 }, "OVERLAY")
    r.check:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
    r.title = K.Text(r, "head", "TITLE")
    r.title:SetPoint("TOPLEFT", r.dot, "TOPRIGHT", 12, 2)
    r.count = K.Text(r, "body", "LABEL")
    r.count:SetPoint("LEFT", r.title, "RIGHT", 8, 0)
    r.sub = K.Text(r, "small", "TEXT")
    r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3)
    r.sub:SetPoint("RIGHT", r, "RIGHT", -260, 0)
    r.sub:SetJustifyH("LEFT")
    rowButtons(r, 2)
    function r.Set(i, step, accent)
        r.title:SetText(step.title)
        if step.done then
            local g = K.Ink("GOOD")
            r.dot:SetVertexColor(g[1], g[2], g[3])
            r.num:SetText("")
            r.check:Show()
            r.count:SetText("")
            r.sub:SetText(step.doneText or L["Nothing to do here."])
            r.title:SetAlpha(0.6)
        else
            local c = accent or K.Accent()
            r.dot:SetVertexColor(c[1], c[2], c[3])
            r.num:SetText(i)
            r.check:Hide()
            r.count:SetText(step.count and step.count > 0 and tostring(step.count) or "")
            r.sub:SetText(step.sub or "")
            r.title:SetAlpha(1)
        end
    end
    return r
end)

----------------------------------------------------------------------------
-- Item row
----------------------------------------------------------------------------

R.ITEM_H = 44

R.items = K.Pool(function(parent)
    local r = K.Row(parent, R.ITEM_H)
    r.icon = K.ItemIcon(r, 30)
    r.icon:SetPoint("LEFT", R.PAD + 40, 0)
    r.name = K.Text(r, "body", "VALUE")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 0)
    r.name:SetJustifyH("LEFT")
    r.why = K.Text(r, "small", "TEXT")
    r.why:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 0)
    r.why:SetJustifyH("LEFT")
    -- The right column: the action tag, with where the item is right under it.
    r.col = CreateFrame("Frame", nil, r)
    r.col:SetSize(1, 32)
    r.tag = K.ActionTag(r)
    r.where = K.Text(r, "tiny", "LABEL", "RIGHT")
    rowButtons(r, 3)
    r:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
    r.icon.onClick = function() if r.onClick then r.onClick(r) end end
    -- item, { count, where, why, tag, buttons, indent }
    function r.Set(item, o)
        o = o or {}
        r.item = item
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", R.PAD + (o.indent or 40), 0)
        r.icon.Set(item, o.count or (item.bags + item.bank))
        r.name:SetText(item.name or ("item:" .. item.id))
        local qc = K.QualityColor(item.quality)
        if qc and item.quality and item.quality >= 2 then r.name:SetTextColor(qc[1], qc[2], qc[3]) else K.SetInk(r.name, "VALUE") end
        local where = o.where
        if where == nil then
            if item.bags > 0 and item.bank > 0 then where = string.format(L["%d bags · %d bank"], item.bags, item.bank)
            elseif item.bank > 0 then where = L["in the bank"] end
        end
        r.why:SetText(o.why or item.why or "")
        local left = r.SetButtons(o.buttons)
        -- Right column, as wide as its wider line, just left of the buttons.
        r.col:ClearAllPoints()
        if left then r.col:SetPoint("RIGHT", left, "LEFT", -12, 0) else r.col:SetPoint("RIGHT", r, "RIGHT", -12, 0) end
        local showTag = o.tag ~= false
        local width = 1
        if showTag then
            r.tag:Show()
            r.tag.Set(o.tagAction or item.action, o.tagText)
            width = r.tag:GetWidth() or 1
        else
            r.tag:Hide()
        end
        r.where:SetText(where or "")
        local whereW = (where and where ~= "") and (r.where:GetStringWidth() or 0) or 0
        r.col:SetWidth(math.max(width, whereW, 1))
        r.tag:ClearAllPoints()
        r.where:ClearAllPoints()
        if showTag and whereW > 0 then
            r.tag:SetPoint("TOPRIGHT", r.col, "TOPRIGHT", 0, 0)
            r.where:SetPoint("TOPRIGHT", r.tag, "BOTTOMRIGHT", 0, -3)
        elseif showTag then
            r.tag:SetPoint("RIGHT", r.col, "RIGHT", 0, 0)
        else
            r.where:SetPoint("RIGHT", r.col, "RIGHT", 0, 0)
        end
        r.name:SetPoint("RIGHT", r.col, "LEFT", -12, 0)
        r.why:SetPoint("RIGHT", r.col, "LEFT", -12, 0)
        r.onClick = o.onClick
        r.Pick(o.picked)
    end
    return r
end)

----------------------------------------------------------------------------
-- Route stop
----------------------------------------------------------------------------

R.STOP_H = 50

R.stops = K.Pool(function(parent)
    local r = K.Row(parent, R.STOP_H)
    r.dot = K.Tex(r, K.Media("dot"), 22, nil, "ARTWORK")
    r.dot:SetPoint("LEFT", R.PAD + 44, 0)
    r.num = K.Text(r, "small", { 1, 1, 1 }, "CENTER")
    r.num:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
    r.glyph = K.Tex(r, K.Media("bank"), 12, { 1, 1, 1 }, "OVERLAY")
    r.glyph:SetPoint("CENTER", r.dot, "CENTER", 0, 0)
    r.name = K.Text(r, "body", "VALUE")
    r.name:SetPoint("TOPLEFT", r.dot, "TOPRIGHT", 10, 8)
    r.zone = K.Text(r, "tiny", "LABEL")
    r.zone:SetPoint("LEFT", r.name, "RIGHT", 8, -1)
    r.what = K.Text(r, "small", "TEXT")
    r.what:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
    r.what:SetJustifyH("LEFT")
    r.icons = {}
    for i = 1, 5 do
        local ic = K.ItemIcon(r, 20)
        r.icons[i] = ic
    end
    rowButtons(r, 1)
    function r.Set(stop, o)
        o = o or {}
        r.stop = stop
        local c = stop.bank and Q.Analyze.COLOR.bank or (#(stop.handins or {}) > 0 and Q.Analyze.COLOR.turnin or Q.Analyze.COLOR.accept)
        if o.dim then c = K.Ink("OFF") end
        r.dot:SetVertexColor(c[1], c[2], c[3])
        if stop.bank then
            r.num:SetText("")
            r.glyph:Show()
            r.glyph:SetVertexColor(0.1, 0.1, 0.1)
        else
            r.num:SetText(stop.index or "")
            K.SetInk(r.num, { 0.1, 0.1, 0.1 })
            r.glyph:Hide()
        end
        r.name:SetText(Q.Nav.StopTitle(stop))
        r.zone:SetText(K.Place(stop.spot, stop.zone))
        r.what:SetText(table.concat(Q.Nav.StopLines(stop), "  ·  "))
        local left = r.SetButtons(o.buttons)
        local anchor = left or r
        for i, ic in ipairs(r.icons) do
            local item = stop.items and stop.items[#stop.items - i + 1]
            ic:ClearAllPoints()
            if item and i <= 5 then
                ic:Show()
                ic.Set(item, item.bags + item.bank)
                if i == 1 then
                    if left then ic:SetPoint("RIGHT", left, "LEFT", -12, 0) else ic:SetPoint("RIGHT", r, "RIGHT", -12, 0) end
                else
                    ic:SetPoint("RIGHT", r.icons[i - 1], "LEFT", -4, 0)
                end
                anchor = ic
            else
                ic:Hide()
            end
        end
        r.what:SetPoint("RIGHT", anchor, anchor == r and "RIGHT" or "LEFT", -12, 0)
    end
    return r
end)

----------------------------------------------------------------------------
-- Quest in progress
----------------------------------------------------------------------------

R.QUEST_H = 58

R.quests = K.Pool(function(parent)
    local r = K.Row(parent, R.QUEST_H)
    r.badge = K.Badge(r, 22)
    r.badge:SetPoint("TOPLEFT", R.PAD + 44, -8)
    r.title = K.Text(r, "body", "VALUE")
    r.title:SetPoint("TOPLEFT", r.badge, "TOPRIGHT", 10, 0)
    r.state = K.Text(r, "tiny", "LABEL")
    r.state:SetPoint("LEFT", r.title, "RIGHT", 8, -1)
    r.progress = K.Text(r, "small", "TEXT")
    r.progress:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
    r.progress:SetJustifyH("LEFT")
    r.hint = K.Text(r, "small", "LABEL")
    r.hint:SetPoint("TOPLEFT", r.progress, "BOTTOMLEFT", 0, -3)
    r.hint:SetJustifyH("LEFT")
    rowButtons(r, 2)
    function r.Set(entry, o)
        o = o or {}
        local st = entry.status
        r.badge.Set(st and st.state == "ready" and "turnin" or "active")
        r.title:SetText(entry.title or "?")
        r.state:SetText(st and K.StateWord(st) or "")
        local parts = {}
        for _, e in ipairs(entry.items) do
            local l = e.link
            if l.need and l.need > 0 then
                parts[#parts + 1] = string.format("%s %d/%d", e.item.name or "?", math.min(e.item.bags, l.need), l.need)
            else
                parts[#parts + 1] = string.format("%s ×%d", e.item.name or "?", e.item.bags)
            end
        end
        r.progress:SetText(table.concat(parts, "  ·  "))
        r.hint:SetText(o.hint or "")
        local left = r.SetButtons(o.buttons)
        local right = left and { left, "LEFT" } or { r, "RIGHT" }
        r.progress:SetPoint("RIGHT", right[1], right[2], -12, 0)
        r.hint:SetPoint("RIGHT", right[1], right[2], -12, 0)
    end
    return r
end)

----------------------------------------------------------------------------
-- A label between groups inside a step
----------------------------------------------------------------------------

R.LABEL_H = 24

R.labels = K.Pool(function(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(R.LABEL_H)
    r.text = K.Text(r, "small", "LABEL")
    r.text:SetPoint("BOTTOMLEFT", R.PAD + 44, 4)
    r.text:SetPoint("RIGHT", r, "RIGHT", -R.PAD, 0)
    r.text:SetJustifyH("LEFT")
    function r.Set(text, ink)
        r.text:SetText(text)
        K.SetInk(r.text, ink or "LABEL")
    end
    return r
end)

function R.ReleaseAll()
    R.headers.ReleaseAll()
    R.items.ReleaseAll()
    R.stops.ReleaseAll()
    R.quests.ReleaseAll()
    R.labels.ReleaseAll()
end
