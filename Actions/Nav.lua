-- Taking the player there: Shortest Path Forever when it is installed (a whole
-- route, every stop in order), else TomTom (a waypoint per stop, the arrow on
-- the first), else the game's own map pin on the next stop.

local _, Q = ...
if Q.off then return end
local L = Q.L

local N = {}
Q.Nav = N

N.OWNER = "QuestSweep"

local function spf()
    local s = rawget(_G, "ShortestPathForever")
    local api = type(s) == "table" and s.API
    if type(api) == "table" and type(api.NavigateRoute) == "function" then return api end
end

local function tomtom()
    local t = rawget(_G, "TomTom")
    if type(t) == "table" and type(t.AddWaypoint) == "function" then return t end
end

-- "spf" | "tomtom" | "blizzard" | nil
function N.Provider()
    local want = Q.Setting("nav")
    if want == "spf" and spf() then return "spf" end
    if want == "tomtom" and tomtom() then return "tomtom" end
    if want == "blizzard" then return "blizzard" end
    if spf() then return "spf" end
    if tomtom() then return "tomtom" end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint then return "blizzard" end
    return nil
end

N.PROVIDER_NAME = {
    spf = "Shortest Path",
    tomtom = "TomTom",
    blizzard = L["map pin"],
}

-- Lines for a stop's tooltip: what happens there.
local function stopLines(stop)
    local lines = {}
    if stop.bank then
        lines[#lines + 1] = stop.bank == "fetch" and L["Bank: fetch items for the route"] or L["Bank: deposit items"]
    end
    if stop.auction then
        lines[#lines + 1] = string.format(L["Auction house: sell %d items"], #(stop.items or {}))
    end
    local handsIn = {}
    for _, qid in ipairs(stop.handins or {}) do handsIn[qid] = true end
    for _, qid in ipairs(stop.takes or {}) do
        if handsIn[qid] then
            lines[#lines + 1] = L["Take & hand in: "] .. Q.Analyze.Title(qid)
            handsIn[qid] = "said"
        else
            lines[#lines + 1] = L["Take: "] .. Q.Analyze.Title(qid)
        end
    end
    for _, qid in ipairs(stop.handins or {}) do
        if handsIn[qid] == true then lines[#lines + 1] = L["Hand in: "] .. Q.Analyze.Title(qid) end
    end
    return lines
end
N.StopLines = stopLines

local function stopTitle(stop)
    if stop.bank then return string.format("%s (%s)", stop.name or L["Banker"], L["Bank"]) end
    if stop.auction then return string.format("%s (%s)", stop.name or L["Auctioneer"], L["Auction house"]) end
    return stop.name or "?"
end
N.StopTitle = stopTitle

local tomtomIds = {}

local function clearTomTom()
    local t = tomtom()
    if not t then return end
    for _, uid in ipairs(tomtomIds) do pcall(t.RemoveWaypoint, t, uid) end
    wipe(tomtomIds)
end

local function sendSPF(stops)
    local api = spf()
    local list = {}
    for _, s in ipairs(stops) do
        if s.spot then
            local quests = {}
            for _, q in ipairs(s.quests or {}) do quests[#quests + 1] = q end
            list[#list + 1] = {
                map = s.spot.map, x = s.spot.x, y = s.spot.y,
                title = stopTitle(s),
                tooltip = table.concat(stopLines(s), "\n"),
                npc = s.kind == "npc" and s.id or nil,
                questIDs = #quests > 0 and quests or nil,
                handins = s.handins and #s.handins > 0 and s.handins or nil,
            }
        end
    end
    if #list == 0 then return false end
    local ok, sent = pcall(api.NavigateRoute, N.OWNER, list)
    return ok and sent and true or false
end

local function sendTomTom(stops)
    local t = tomtom()
    clearTomTom()
    for i, s in ipairs(stops) do
        if s.spot then
            local ok, uid = pcall(t.AddWaypoint, t, s.spot.map, s.spot.x, s.spot.y, {
                title = string.format("%d. %s", i, stopTitle(s)),
                from = "QuestSweep",
                persistent = false,
                minimap = true,
                world = true,
                crazy = i == 1,
            })
            if ok and uid then tomtomIds[#tomtomIds + 1] = uid end
        end
    end
    return #tomtomIds > 0
end

local function sendBlizzard(stop)
    if not (stop and stop.spot and C_Map and C_Map.SetUserWaypoint and UiMapPoint) then return false end
    local ok = pcall(function()
        local point = UiMapPoint.CreateFromCoordinates(stop.spot.map, stop.spot.x, stop.spot.y)
        C_Map.SetUserWaypoint(point)
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
    return ok
end

-- Sends a route (plan stops with .spot). Returns the provider used, or nil.
function N.Route(stops)
    if Q.InCombat() then
        Q.Print(L["Routes start once the fight is over."])
        return nil
    end
    local provider = N.Provider()
    local ok = false
    if provider == "spf" then
        ok = sendSPF(stops)
        if not ok and tomtom() then provider, ok = "tomtom", sendTomTom(stops) end
    elseif provider == "tomtom" then
        ok = sendTomTom(stops)
    end
    if not ok and provider ~= nil then
        local first
        for _, s in ipairs(stops) do if s.spot then first = s break end end
        provider, ok = "blizzard", sendBlizzard(first)
    end
    if not ok then
        Q.Print(L["No way to show the route: install Shortest Path Forever or TomTom."])
        return nil
    end
    N.active = provider
    Q.Fire("RouteStarted", provider, stops)
    return provider
end

-- One place: an NPC, an object or a drop area.
function N.Go(spot, title, npc)
    if not spot then return nil end
    return N.Route({ { spot = spot, name = title, kind = npc and "npc" or "spot", id = npc, quests = {}, handins = {}, takes = {} } })
end

function N.Cancel()
    local api = spf()
    if api and api.Cancel then pcall(api.Cancel, N.OWNER) end
    clearTomTom()
    N.active = nil
end
