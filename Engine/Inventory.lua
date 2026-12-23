-- What the player carries: every item in the bags, slot by slot, and what is
-- in the character bank (read live while it is open, remembered after, or
-- taken from Syndicator before the bank was ever opened with QuestSweep).

local _, Q = ...
if Q.off then return end

local I = {}
Q.Inv = I

I.items = {}       -- [itemID] = record, see record()
I.bankOpen = false
I.merchantOpen = false
I.auctionOpen = false
I.stamp = 0

local info = {}    -- [itemID] = static facts, false while the client loads them
local waiting = {}

----------------------------------------------------------------------------
-- Containers
----------------------------------------------------------------------------

local function constants()
    return Constants and Constants.InventoryConstants or {}
end

function I.BagIDs()
    local out = {}
    local last = (constants().NumBagSlots or NUM_BAG_SLOTS or 4) + (constants().NumReagentBagSlots or 0)
    for bag = 0, last do out[#out + 1] = bag end
    return out
end

local function characterBank()
    return Enum and Enum.BankType and Enum.BankType.Character
end

function I.CanSeeBank()
    if not I.bankOpen then return false end
    local t = characterBank()
    if t ~= nil and Q.Fn("C_Bank", "CanViewBank") then
        return Q.Call("C_Bank", "CanViewBank", t) == true
    end
    return true
end

-- The containers of the character bank while it is open.
function I.BankIDs()
    local out = {}
    local t = characterBank()
    if t ~= nil and Q.Fn("C_Bank", "FetchPurchasedBankTabData") then
        local tabs = Q.Call("C_Bank", "FetchPurchasedBankTabData", t)
        for _, tab in ipairs(type(tabs) == "table" and tabs or {}) do
            local id = Q.Num(tab.ID)
            if id then out[#out + 1] = id end
        end
        if #out > 0 then return out end
    end
    -- Older bank: its own slots plus the bank bags.
    local bank = (Enum and Enum.BagIndex and Enum.BagIndex.Bank) or BANK_CONTAINER or -1
    out[1] = bank
    local first = (constants().NumBagSlots or NUM_BAG_SLOTS or 4) + (constants().NumReagentBagSlots or 0) + 1
    for i = 0, (NUM_BANKBAGSLOTS or 0) - 1 do out[#out + 1] = first + i end
    return out
end

local function numSlots(bag)
    return Q.Num(Q.Call("C_Container", "GetContainerNumSlots", bag)) or 0
end

----------------------------------------------------------------------------
-- Item facts
----------------------------------------------------------------------------

local function getItemInfo(id)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
    if GetItemInfo then return GetItemInfo(id) end
end

local function instant(id)
    if C_Item and C_Item.GetItemInfoInstant then return C_Item.GetItemInfoInstant(id) end
    if GetItemInfoInstant then return GetItemInfoInstant(id) end
end

-- Static facts about an item: name, link, icon, quality, class, bind type.
-- Falls back to QuestieDB's name and class while the client still loads it.
function I.Info(id)
    local known = info[id]
    if known then return known end
    local name, link, quality, _, _, _, _, stack, _, icon, sellPrice, classID, subclassID, bindType = getItemInfo(id)
    if type(name) == "string" then
        known = {
            id = id, name = name, link = link, quality = quality, stack = stack or 1,
            icon = icon, classID = classID, subclassID = subclassID, bindType = bindType,
            sellPrice = sellPrice,
        }
        info[id] = known
        return known
    end
    -- Not loaded yet: ask, and answer with what is known now.
    if not waiting[id] then
        waiting[id] = true
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    local _, _, _, _, iconI, classI, subI = instant(id)
    return {
        id = id, pending = true,
        name = Q.DB.Item(id, "name") or ("item:" .. id),
        icon = iconI or 134400, classID = classI or Q.DB.Item(id, "class"), subclassID = subI,
        quality = 1, stack = 1,
    }
end

function I.Forget(id) info[id] = nil end

-- Does using it do something (the green "Use:" line)? Asked fresh each time: the
-- client may still be loading the item.
function I.HasUse(id)
    return type((Q.Call("C_Item", "GetItemSpell", id))) == "string"
end

Q.RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, id, ok)
    if not waiting[id] then return end
    waiting[id] = nil
    info[id] = nil
    if ok ~= false then Q.Debounce("itemInfo", 0.3, function() Q.Fire("ItemInfo") end) end
end)

----------------------------------------------------------------------------
-- Scanning
----------------------------------------------------------------------------

local function record(id)
    local r = I.items[id]
    if not r then
        r = { id = id, bags = 0, bank = 0, slots = {}, bankSlots = {} }
        I.items[id] = r
    end
    return r
end

local function readSlot(bag, slot, into)
    local c = Q.Call("C_Container", "GetContainerItemInfo", bag, slot)
    if type(c) ~= "table" then return end
    local id = Q.Num(c.itemID)
    if not id then return end
    local r = record(id)
    local count = Q.Num(c.stackCount) or 1
    r.link = r.link or Q.Plain(c.hyperlink)
    r.icon = r.icon or Q.Num(c.iconFileID)
    local quest = Q.Call("C_Container", "GetContainerItemQuestInfo", bag, slot)
    if type(quest) == "table" then
        if quest.isQuestItem == true then r.isQuestItem = true end
        local starts = Q.Num(quest.questID)
        if starts and starts > 0 then
            r.starts = starts
            r.startActive = quest.isActive == true
        end
    end
    -- Bound or not, slot by slot: what decides whether it can be sold to players.
    if c.isBound == true or c.isBound == false then
        r.boundSeen = true
        if c.isBound == false then r.unbound = (r.unbound or 0) + count end
    end
    local list = into == "bank" and r.bankSlots or r.slots
    list[#list + 1] = { bag = bag, slot = slot, count = count, locked = c.isLocked == true, bound = c.isBound == true }
    if into == "bank" then r.bank = r.bank + count else r.bags = r.bags + count end
end

-- Bank contents seen before, from QuestSweep's own snapshot or Syndicator.
local function rememberedBank()
    local snap = Q.char.bank
    if type(snap) == "table" and type(snap.items) == "table" and snap.at then
        return snap.items, snap.at, "questsweep"
    end
    local syn = rawget(_G, "Syndicator")
    local api = type(syn) == "table" and syn.API
    if not (api and api.GetCurrentCharacter and api.GetByCharacterFullName) then return nil end
    local ok, data = pcall(function() return api.GetByCharacterFullName(api.GetCurrentCharacter()) end)
    if not ok or type(data) ~= "table" then return nil end
    local items = {}
    local function add(list)
        for _, it in ipairs(type(list) == "table" and list or {}) do
            local id = type(it) == "table" and Q.Num(it.itemID)
            if id then items[id] = (items[id] or 0) + (Q.Num(it.itemCount) or 1) end
        end
    end
    for _, tab in ipairs(type(data.bankTabs) == "table" and data.bankTabs or {}) do add(tab.slots) end
    for _, bag in ipairs(type(data.bank) == "table" and data.bank or {}) do add(bag) end
    if next(items) then return items, nil, "syndicator" end
    return nil
end

function I.Scan()
    wipe(I.items)
    for _, bag in ipairs(I.BagIDs()) do
        for slot = 1, numSlots(bag) do readSlot(bag, slot, "bags") end
    end
    I.bankLive = I.CanSeeBank()
    if I.bankLive then
        local snap = {}
        for _, bag in ipairs(I.BankIDs()) do
            for slot = 1, numSlots(bag) do readSlot(bag, slot, "bank") end
        end
        for id, r in pairs(I.items) do
            if r.bank > 0 then snap[id] = r.bank end
        end
        Q.char.bank = { at = time(), items = snap }
        I.bankAt, I.bankSource = Q.char.bank.at, "live"
    else
        local items, at, source = rememberedBank()
        I.bankAt, I.bankSource = at, source
        for id, count in pairs(items or {}) do
            local r = record(id)
            r.bank = count
        end
    end
    I.stamp = I.stamp + 1
    return I.items
end

-- Free slots in the bags (plain bags only) and in the bank, while open.
function I.FreeSlots(where)
    local ids = where == "bank" and I.BankIDs() or I.BagIDs()
    local out = {}
    for _, bag in ipairs(ids) do
        local family = where ~= "bank" and bag > 0 and select(2, Q.Call("C_Container", "GetContainerNumFreeSlots", bag)) or 0
        if family == 0 or family == nil then
            for slot = 1, numSlots(bag) do
                if not Q.Call("C_Container", "GetContainerItemInfo", bag, slot) then
                    out[#out + 1] = { bag = bag, slot = slot }
                end
            end
        end
    end
    return out
end

function I.CountFree(where)
    return #I.FreeSlots(where)
end

-- Total bag slots and used ones, for the header.
function I.Capacity()
    local total, used = 0, 0
    for _, bag in ipairs(I.BagIDs()) do
        local n = numSlots(bag)
        total = total + n
        for slot = 1, n do
            if Q.Call("C_Container", "GetContainerItemInfo", bag, slot) then used = used + 1 end
        end
    end
    return total, used
end

-- The first slot still holding an item, after earlier moves changed things.
function I.FindSlot(id, where)
    local ids = where == "bank" and I.BankIDs() or I.BagIDs()
    for _, bag in ipairs(ids) do
        for slot = 1, numSlots(bag) do
            local c = Q.Call("C_Container", "GetContainerItemInfo", bag, slot)
            if type(c) == "table" and Q.Num(c.itemID) == id then
                return bag, slot, Q.Num(c.stackCount) or 1, c.isLocked == true
            end
        end
    end
    return nil
end

Q.RegisterEvent("BANKFRAME_OPENED", function()
    I.bankOpen = true
    Q.Debounce("bankOpen", 0.4, function() Q.Fire("BankOpened") end)
end)
Q.RegisterEvent("BANKFRAME_CLOSED", function()
    if not I.bankOpen then return end
    I.bankOpen = false
    Q.Fire("BankClosed")
end)

-- A merchant or the auction house open: where QuestSweep's sell step can act.
Q.RegisterEvent("MERCHANT_SHOW", function()
    I.merchantOpen = true
    Q.Fire("MerchantOpened")
end)
Q.RegisterEvent("MERCHANT_CLOSED", function()
    if not I.merchantOpen then return end
    I.merchantOpen = false
    Q.Fire("MerchantClosed")
end)
Q.RegisterEvent("AUCTION_HOUSE_SHOW", function()
    I.auctionOpen = true
    Q.Fire("AuctionOpened")
end)
Q.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
    if not I.auctionOpen then return end
    I.auctionOpen = false
    Q.Fire("AuctionClosed")
end)
