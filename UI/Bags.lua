-- QuestSweep in Daylight UI's bags: bag categories by action, so the
-- Categories view sorts quest items into Hand in, Start, In progress, Bank,
-- Sell, Check and Can go (or only Can go), and a mark on the slots where nothing
-- else says it (the Grid view), or everywhere if the player wants.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit
local me = Q.me

local B = {}
Q.Bags = B

----------------------------------------------------------------------------
-- Badges
----------------------------------------------------------------------------

local previews = setmetatable({}, { __mode = "k" })
local marks = setmetatable({}, { __mode = "k" })
local shown = setmetatable({}, { __mode = "k" })   -- slot -> { id, bag } last painted
local groupsOn = false

local CORNERS = { TOPLEFT = { 1, -1 }, TOPRIGHT = { -1, -1 }, BOTTOMLEFT = { 1, 1 }, BOTTOMRIGHT = { -1, 1 } }

-- Two looks per slot, made once: the full badge (dot and glyph) and a small dot.
local function markOf(slot)
    local m = marks[slot]
    if m then return m end
    local holder = API.Attach(slot)
    if not holder then return nil end
    m = { full = K.Badge(holder, 15) }
    m.full:SetFrameLevel(holder:GetFrameLevel() + 5)
    m.dot = K.Tex(holder, K.Media("dot"), 9, nil, "OVERLAY")
    marks[slot] = m
    return m
end

local function hide(m)
    if not m then return end
    m.full:Hide()
    m.dot:Hide()
end

-- How Daylight UI shows this container: "categories", "grid" or "list".
-- The bank follows the bags unless it has its own look.
local function viewOf(bag)
    local inBags = bag == nil
    for _, b in ipairs(Q.Inv.BagIDs()) do
        if b == bag then inBags = true break end
    end
    if not inBags and API.GetSetting("Bags", "bank.ownLook") == true then
        return API.GetSetting("Bags", "bank.view") or "categories"
    end
    return API.GetSetting("Bags", "view") or "categories"
end

-- "off", "subtle" or "full" for a slot in this container.
local function styleFor(bag)
    local s = Q.Setting("badgeStyle") or "auto"
    if s ~= "auto" then return s end
    -- Categories and List already sort quest items into QuestSweep's groups: no mark needed.
    local view = viewOf(bag)
    if groupsOn and view ~= "grid" then return "off" end
    return "subtle"
end

local function paint(slot, itemID, bag)
    shown[slot] = { itemID, bag }
    local m = marks[slot]
    local result = Q.Analyze.result
    local item = itemID and result and result.byId[itemID]
    local style = styleFor(bag)
    if not item or item.goods or item.action == "keep" or previews[slot] or style == "off" then
        hide(m)
        return
    end
    m = m or markOf(slot)
    if not m then return end
    local corner = Q.Setting("badgeCorner") or "TOPLEFT"
    local o = CORNERS[corner] or CORNERS.TOPLEFT
    local show, other = m.full, m.dot
    if style == "subtle" then show, other = m.dot, m.full end
    other:Hide()
    show:ClearAllPoints()
    if style == "subtle" then
        show:SetPoint(corner, slot, corner, o[1] * 2, o[2] * 2)
        local c = K.ActionColor(item.action)
        show:SetVertexColor(c[1], c[2], c[3])
    else
        show:SetPoint(corner, slot, corner, o[1], o[2])
        show.Set(item.action)
    end
    show:Show()
end

Q.OnStart(function()
    me.On("FrameMade", function(kind, frame, _, isPreview)
        if kind == "bagslot" and isPreview then previews[frame] = true end
    end)
    me.Paint("bagslot", function(slot, _, info)
        paint(slot, info and Q.Num(info.itemID) or nil, info and Q.Num(info.bag) or nil)
    end)
end)

-- The analysis or a setting changed: repaint the marks already on show.
local function repaint()
    for slot, last in pairs(shown) do
        if slot:IsVisible() then paint(slot, last[1], last[2]) end
    end
end

----------------------------------------------------------------------------
-- Bag categories
----------------------------------------------------------------------------

B.GROUPS = {
    { key = "questsweep_turnin", label = L["Quest: hand in"], actions = { turnin = true } },
    { key = "questsweep_start", label = L["Quest: start or take"], actions = { start = true, accept = true } },
    { key = "questsweep_active", label = L["Quest: in progress"], actions = { active = true } },
    { key = "questsweep_bank", label = L["Quest: for the bank"], actions = { bank = true } },
    { key = "questsweep_sell", label = L["Quest: sell"], actions = { sell = true } },
    { key = "questsweep_check", label = L["Quest: check"], actions = { review = true, suggest = true } },
    { key = "questsweep_delete", label = L["Quest: can go"], actions = { delete = true } },
}

-- The groups the settings ask for, in B.GROUPS order: all seven, only Can go, or none.
local function wantedGroups()
    if Q.Setting("bagGroups") == false then return {} end
    local only = Q.Setting("bagGroupSet") == "cango" and "questsweep_delete" or nil
    local list = {}
    for _, g in ipairs(B.GROUPS) do
        if not only or g.key == only then list[#list + 1] = g end
    end
    return list
end

local added = {}   -- the groups now in Daylight UI's bags, in order

local function addGroup(g)
    me.AddBagGroup(g.key, { label = g.label, match = function(item)
        local result = Q.Analyze.result
        local id = type(item) == "table" and Q.Num(item.itemID)
        local it = id and result and result.byId[id]
        -- Trade goods stay in their own category.
        return it ~= nil and not it.goods and g.actions[it.action] == true
    end })
end

-- Daylight UI shows the groups in the order they came: when the choice changes,
-- take them all away and add the wanted ones again, so Can go stays last.
local function applyGroups()
    if type(me.AddBagGroup) ~= "function" then return end
    local want = wantedGroups()
    local same = #want == #added
    for i = 1, #want do
        if want[i] ~= added[i] then same = false break end
    end
    if same then return end
    if #added > 0 and type(me.RemoveBagGroup) ~= "function" then return end
    for _, g in ipairs(added) do me.RemoveBagGroup(g.key) end
    for _, g in ipairs(want) do addGroup(g) end
    added = want
    groupsOn = #added > 0
end

local lastSignature

local function signature(result)
    local parts = {}
    for _, it in ipairs(result.items) do parts[#parts + 1] = it.id .. it.action .. (it.goods and "g" or "") end
    table.sort(parts)
    return table.concat(parts, ",")
end

local function applySettings()
    applyGroups()
    if API.RefreshBags then Q.Debounce("refreshBags", 0.2, API.RefreshBags) end
    repaint()
end

Q.OnStart(applySettings)
Q.Listen("SettingChanged", applySettings)

Q.Listen("Analyzed", function(result)
    repaint()
    local sig = signature(result)
    if sig ~= lastSignature then
        lastSignature = sig
        if groupsOn and API.RefreshBags then Q.Debounce("refreshBags", 0.3, API.RefreshBags) end
    end
end)
