-- QuestSweep: the plugin's core. Registers with Daylight UI, holds the saved
-- variables, a small event hub and the helpers every other file uses.

local ADDON, Q = ...
local L = Q.L

QuestSweep = Q   -- for /dump and other addons; nothing else is promised on it

Q.name = ADDON
Q.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
Q.COLOR = "ff9f52"

function Q.Print(text)
    print("|cff" .. Q.COLOR .. "QuestSweep|r " .. tostring(text))
end

local DUI = rawget(_G, "DaylightUI")
local API = type(DUI) == "table" and DUI.API or nil
if type(API) ~= "table" or API.major ~= 1 or type(DUI.RegisterPlugin) ~= "function" then
    Q.off = true
    Q.Print(L["needs Daylight UI to run."])
    return
end

local plugin = DUI:RegisterPlugin(ADDON, {
    needs = { 1, 18 },
    icon = Q.MEDIA .. "logo.png",
    color = Q.COLOR,
    short = "QuestSweep",
    blurb = L["Clears your bags of quest items."],
})
if not plugin or plugin.off then
    Q.off = true
    return
end

Q.DUI, Q.API = DUI, API
Q.me = API.For(ADDON)
Q.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?"

----------------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------------

-- A value that can be read and compared: never a client secret.
function Q.Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

function Q.InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

-- Runs fn; an error goes to the error handler (BugSack) and returns nil.
function Q.Try(fn, ...)
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
    local handler = geterrorhandler and geterrorhandler()
    if handler then handler(a) end
    return nil
end

-- Plain number or nil.
function Q.Num(v)
    v = Q.Plain(v)
    return type(v) == "number" and v or nil
end

-- C_* function lookup that never errors on a missing namespace.
function Q.Fn(space, name)
    local t = rawget(_G, space)
    local f = type(t) == "table" and t[name]
    return type(f) == "function" and f or nil
end

function Q.Call(space, name, ...)
    local f = Q.Fn(space, name)
    if not f then return nil end
    local ok, a, b, c, d, e = pcall(f, ...)
    if ok then return a, b, c, d, e end
    return nil
end

-- Runs fn once, delay seconds after the last call with the same key.
local debounced = {}
function Q.Debounce(key, delay, fn)
    local token = (debounced[key] or 0) + 1
    debounced[key] = token
    C_Timer.After(delay, function()
        if debounced[key] == token then Q.Try(fn) end
    end)
end

-- "12 min", "3 h", "2 Tage": how long ago a time() stamp was.
function Q.Ago(stamp)
    if type(stamp) ~= "number" then return L["never"] end
    local s = math.max(0, time() - stamp)
    if s < 90 then return L["just now"] end
    if s < 3600 then return string.format(L["%d min ago"], math.floor(s / 60 + 0.5)) end
    if s < 2 * 86400 then return string.format(L["%d h ago"], math.floor(s / 3600 + 0.5)) end
    return string.format(L["%d days ago"], math.floor(s / 86400 + 0.5))
end

function Q.Hex(c)
    return string.format("%02x%02x%02x", math.floor((c[1] or 1) * 255 + 0.5),
        math.floor((c[2] or 1) * 255 + 0.5), math.floor((c[3] or 1) * 255 + 0.5))
end

function Q.Paint(text, c)
    return "|cff" .. Q.Hex(c) .. tostring(text) .. "|r"
end

----------------------------------------------------------------------------
-- Internal messages: Q.Listen("Analyzed", fn), Q.Fire("Analyzed", result)
----------------------------------------------------------------------------

local listeners = {}
function Q.Listen(msg, fn)
    listeners[msg] = listeners[msg] or {}
    table.insert(listeners[msg], fn)
end

function Q.Fire(msg, ...)
    for _, fn in ipairs(listeners[msg] or {}) do Q.Try(fn, ...) end
end

----------------------------------------------------------------------------
-- Game events: several handlers per event, each run safely
----------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local handlers = {}
eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(handlers[event] or {}) do Q.Try(fn, event, ...) end
end)

function Q.RegisterEvent(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    table.insert(handlers[event], fn)
end

----------------------------------------------------------------------------
-- Saved variables
----------------------------------------------------------------------------

local function defaults(t, d)
    for k, v in pairs(d) do
        if t[k] == nil then
            if type(v) == "table" then t[k] = defaults({}, v) else t[k] = v end
        elseif type(v) == "table" and type(t[k]) == "table" then
            defaults(t[k], v)
        end
    end
    return t
end

Q.ACCOUNT_DEFAULTS = {
    index = {},        -- QuestieDB item -> quest index, rebuilt when QuestieDB changes
    learned = {},      -- [itemID] = { [questID] = true }: links seen in the live quest log
    counts = {},       -- ["quest:item"] = required count seen in the live quest log
    window = {},       -- point, size
    gaps = { found = {}, sent = {} },   -- what the quest data doesn't know, see Engine\Gaps.lua
}

Q.CHAR_DEFAULTS = {
    overrides = {},    -- [itemID] = "keep" | "bank" | "sell" | "delete"
    bank = {},         -- { at = time(), items = { [itemID] = { count, link } } }
    stats = { deleted = 0, banked = 0, sold = 0 },
    log = {},          -- what was deleted, oldest first: { at, id, count, name, why }
}

Q.RegisterEvent("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    QuestSweepDB = defaults(type(QuestSweepDB) == "table" and QuestSweepDB or {}, Q.ACCOUNT_DEFAULTS)
    QuestSweepCharDB = defaults(type(QuestSweepCharDB) == "table" and QuestSweepCharDB or {}, Q.CHAR_DEFAULTS)
    QuestSweepCharDB.session = nil   -- 1.0's run counter: the plan shows the bags as they are now
    Q.db, Q.char = QuestSweepDB, QuestSweepCharDB
end)

----------------------------------------------------------------------------
-- Settings: Daylight UI module, so they ride in the player's profile
----------------------------------------------------------------------------

Q.SETTINGS = {
    badgeStyle = "auto",    -- marks on bag slots: auto (only where no category says it) | subtle | full | off
    badgeCorner = "TOPLEFT",
    bagGroups = true,       -- bag categories by action
    bagGroupSet = "all",    -- which of them: all | cango (only Can go)
    tooltip = true,         -- lines on item tooltips
    greyDelete = true,      -- suggest deleting items for grey quests
    sell = true,            -- sell what is worth money instead of deleting it
    tradeGoods = false,     -- treat trade goods and consumables a quest names as quest items
    repeatables = false,    -- ordinary items count for repeatable quests that aren't in the log
    bankHelper = true,      -- open the bank page when the bank opens
    notify = true,          -- one chat line when items become deletable
    nav = "auto",           -- auto | spf | tomtom | blizzard
}

function Q.Setting(key)
    local v = API.GetSetting(ADDON, key)
    if v == nil then return Q.SETTINGS[key] end
    return v
end

-- Modules start their work once Daylight UI has enabled the module (login).
local starters = {}
function Q.OnStart(fn)
    if Q.started then Q.Try(fn) else starters[#starters + 1] = fn end
end

Q.module = DUI:RegisterModule(ADDON, {
    plugin = ADDON,
    label = "QuestSweep",
    defaults = Q.SETTINGS,
    OnEnable = function()
        if Q.started then return end
        Q.started = true
        for _, fn in ipairs(starters) do Q.Try(fn) end
    end,
    OnSettingChanged = function() Q.Fire("SettingChanged") end,
})

-- Options pages are added by UI/Options.lua through Q.module.options before
-- login (Daylight UI reads them when it enables the module).
