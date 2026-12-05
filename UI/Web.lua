-- Web pages for an item: Wowhead's WoW Forever database, in the game's language.
-- The game can't open a browser, so a small box holds the address, picked for
-- Ctrl+C, and closes once it is copied.

local _, Q = ...
if Q.off then return end
local L = Q.L
local API = Q.API
local K = Q.Kit

local W = {}
Q.Web = W

-- The game's locale -> Wowhead's language path (English has none).
W.LANG = {
    deDE = "de", frFR = "fr", esES = "es", esMX = "mx", itIT = "it",
    ptBR = "pt", ruRU = "ru", koKR = "ko", zhCN = "cn", zhTW = "tw",
}

function W.URL(kind, id)
    local lang = W.LANG[GetLocale and GetLocale() or ""]
    return string.format("https://www.wowhead.com/forever/%s%s=%d", lang and (lang .. "/") or "", kind, id)
end

local box

local function build()
    box = CreateFrame("Frame", "QuestSweepWebBox", UIParent)
    box:SetSize(460, 110)
    box:SetFrameStrata("DIALOG")
    box:SetToplevel(true)
    box:SetClampedToScreen(true)
    box:EnableMouse(true)
    box:Hide()
    API.Skin(box, { window = true })
    tinsert(UISpecialFrames, "QuestSweepWebBox")

    box.close = API.Close(box, function() box:Hide() end)
    box.close:SetPoint("TOPRIGHT", -10, -10)
    box.title = K.Text(box, "head", "TITLE")
    box.title:SetPoint("TOPLEFT", 16, -14)
    box.title:SetPoint("RIGHT", box.close, "LEFT", -8, 0)
    box.title:SetJustifyH("LEFT")

    -- Read only: whatever is typed, the address comes back, picked again.
    box.input = API.Input(box, {
        onChange = function(text, user)
            if user and box.url and text ~= box.url then
                box.input:SetText(box.url)
                box.input:HighlightText()
            end
        end,
    })
    box.input:SetPoint("TOPLEFT", 16, -44)
    box.input:SetPoint("TOPRIGHT", -16, -44)
    box.input:HookScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box.input:HookScript("OnEscapePressed", function() box:Hide() end)
    box.input:HookScript("OnKeyDown", function(_, key)
        if key == "C" and IsControlKeyDown() then
            C_Timer.After(0.05, function()
                box:Hide()
                Q.Print(L["Link copied: paste it in your browser."])
            end)
        end
    end)

    box.hint = K.Text(box, "small", "LABEL")
    box.hint:SetPoint("TOPLEFT", box.input, "BOTTOMLEFT", 2, -8)
    box.hint:SetText(L["Ctrl+C copies the link."])
end

-- Opens the box for an item (kind "item") or a quest (kind "quest").
function W.Open(kind, id, name)
    if type(id) ~= "number" then return end
    if not box then build() end
    box.url = W.URL(kind, id)
    box.title:SetText(name and ("Wowhead: " .. name) or "Wowhead")
    box.input:SetText(box.url)
    box:ClearAllPoints()
    local win = _G.QuestSweepWindow
    if win and win:IsShown() then
        box:SetPoint("CENTER", win, "CENTER", 0, 80)
    else
        box:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    end
    box:Show()
    box.input:SetFocus()
    box.input:HighlightText()
end

function W.Close() if box then box:Hide() end end
