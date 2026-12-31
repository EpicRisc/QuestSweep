-- QuestSweep's settings: its own page in Daylight UI's options window, under
-- Plugins. They ride in the player's Daylight UI profile.

local _, Q = ...
if Q.off then return end
local L = Q.L

-- Forgetting every choice can't be undone: the game's own question box asks first.
local function forgetChoices()
    local n = 0
    for _ in pairs(Q.char.overrides) do n = n + 1 end
    if n == 0 then
        Q.Print(L["No choices to forget."])
        return
    end
    local function forget()
        wipe(Q.char.overrides)
        Q.Print(L["Your choices are cleared; QuestSweep decides again."])
        Q.Act.Refresh()
    end
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then return forget() end
    StaticPopupDialogs.QUESTSWEEP_FORGET = {
        text = "QuestSweep: " .. L["Forget all choices (%d)?"],
        button1 = YES or "Yes", button2 = NO or "No",
        OnAccept = forget, timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    StaticPopup_Show("QUESTSWEEP_FORGET", n)
end

Q.module.options = { pages = {
    {
        id = "main",
        label = "QuestSweep",
        desc = L["Clears your bags of quest items: what to hand in, start, bank, sell or delete, with a route to every quest NPC."],
        groups = {
            {
                label = L["Bags"],
                items = {
                    { type = "dropdown", key = "badgeStyle", label = L["Marks on bag slots"],
                      desc = L["A mark in the action's color on each quest item. Automatic leaves it out where the bag categories already sort them."],
                      values = { auto = L["Automatic (only without categories)"], subtle = L["Subtle (small dot)"], full = L["Clear (dot with symbol)"], off = L["Off"] },
                      order = { "auto", "subtle", "full", "off" } },
                    { type = "dropdown", key = "badgeCorner", label = L["Mark corner"],
                      values = { TOPLEFT = L["Top left"], TOPRIGHT = L["Top right"], BOTTOMLEFT = L["Bottom left"], BOTTOMRIGHT = L["Bottom right"] },
                      disabled = function(get) return get("badgeStyle") == "off" end },
                    { type = "toggle", key = "bagGroups", label = L["Bag categories by action"],
                      desc = L["In the Categories view, quest items are grouped as Hand in, Start, In progress, Bank, Sell, Check and Can go."] },
                    { type = "dropdown", key = "bagGroupSet", label = L["Categories shown"],
                      desc = L["With only Can go, a single category gathers what can go; all other quest items stay in their usual category."],
                      values = { all = L["All seven"], cango = L["Only Can go"] },
                      order = { "all", "cango" },
                      disabled = function(get) return get("bagGroups") == false end },
                    { type = "toggle", key = "tooltip", label = L["Lines on item tooltips"],
                      desc = L["What to do with a quest item and why, right on its tooltip."] },
                },
            },
            {
                label = L["Advice"],
                items = {
                    { type = "toggle", key = "sell", label = L["Sell instead of deleting"],
                      desc = L["Items other players buy go to the auction house, items a merchant pays for go to a merchant. QuestSweep never suggests deleting them."] },
                    { type = "toggle", key = "greyDelete", label = L["Suggest dropping grey quests"],
                      desc = L["Items for quests far below your level are offered for deletion (you still choose)."] },
                    { type = "toggle", key = "tradeGoods", label = L["Count cloth, herbs and potions too"],
                      desc = L["Treats trade goods and consumables a quest names as quest items: always listed, and sorted into the quest categories of the bags."] },
                    { type = "toggle", key = "repeatables", label = L["Count repeatable quests too"],
                      desc = L["Also lists ordinary items that only a repeatable quest asks for, such as junkboxes, even when that quest isn't in the log."] },
                    { type = "toggle", key = "notify", label = L["Tell me when items can go"],
                      desc = L["One line in chat when quest items become deletable while QuestSweep is closed."] },
                },
            },
            {
                label = L["Bank and route"],
                items = {
                    { type = "toggle", key = "bankHelper", label = L["Helper bar at the bank"],
                      desc = L["While the bank is open, a small bar offers to deposit and fetch quest items in one click."] },
                    { type = "dropdown", key = "nav", label = L["Route with"],
                      values = { auto = L["Best available"], spf = "Shortest Path Forever", tomtom = "TomTom", blizzard = L["Map pin"] } },
                    { type = "button", label = L["Open QuestSweep"], func = function() Q.UI.Open() end },
                    { type = "button", label = L["Deletion log"], func = function() Q.UI.ShowLog() end },
                    { type = "button", label = L["Forget my choices"], func = forgetChoices },
                },
            },
        },
    },
} }
