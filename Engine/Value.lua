-- What an item is worth, and where it sells: at the auction house when other
-- players can buy it, at a merchant when one pays for it. QuestSweep never deletes
-- what could be sold.
--
-- Prices come from Daylight UI's Auction House module (DaylightUI.AuctionPrices),
-- when it is on: what the item went for at the last look, and the merchant's price.

local _, Q = ...
if Q.off then return end

local V = {}
Q.Value = V

local BIND_NONE, BIND_PICKUP, BIND_EQUIP, BIND_USE, BIND_QUEST = 0, 1, 2, 3, 4

-- Daylight UI's price table, or nil while its Auction House module is off.
function V.Prices()
    local p = Q.DUI and rawget(Q.DUI, "AuctionPrices")
    if type(p) == "table" then return p end
end

local function ask(fn, id)
    local p = V.Prices()
    local f = p and p[fn]
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, id)
    if ok then return a, b, c end
end

-- Lowest buyout last seen (or the usual market value), and when.
function V.AuctionPrice(id)
    local price, at = ask("Item", id)
    price = Q.Num(price)
    if price and price > 0 then return price, Q.Num(at) end
end

-- What a merchant pays for one.
function V.VendorPrice(id, facts)
    local p = facts and Q.Num(facts.sellPrice)
    if p and p > 0 then return p end
    p = Q.Num((ask("Vendor", id)))
    if p and p > 0 then return p end
end

-- Can another player buy it? r is the inventory record (slot facts), facts the item's static ones.
function V.Tradeable(r, facts)
    if ask("Soulbound", r.id) == true then return false end
    -- Slots seen in the bags or the open bank tell for sure.
    if r.boundSeen then return (r.unbound or 0) > 0 end
    local bind = facts and facts.bindType
    if bind == BIND_NONE or bind == BIND_EQUIP or bind == BIND_USE then return true end
    return false
end

-- Where it sells best: "auction", "vendor" or nil (worth nothing), with the
-- price for one there.
function V.Venue(r, facts)
    if not facts or facts.pending then return nil end
    local vendor = V.VendorPrice(r.id, facts)
    if V.Tradeable(r, facts) then
        local ah = V.AuctionPrice(r.id)
        -- The house keeps a cut: a merchant that pays more wins.
        if ah and vendor and ah * 0.95 <= vendor then return "vendor", vendor end
        return "auction", ah
    end
    if vendor then return "vendor", vendor end
    return nil
end

-- Copper as the game shows money: gold, silver and copper coins.
function V.Money(copper)
    copper = Q.Num(copper)
    if not copper then return "?" end
    copper = math.floor(copper + 0.5)
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or rawget(_G, "GetCoinTextureString")
    if type(fn) == "function" then
        local ok, s = pcall(fn, copper)
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local out = {}
    if g > 0 then out[#out + 1] = g .. "g" end
    if s > 0 then out[#out + 1] = s .. "s" end
    if c > 0 or #out == 0 then out[#out + 1] = c .. "c" end
    return table.concat(out, " ")
end

-- "2 h ago" for when a price was seen, in QuestSweep's words: Daylight UI's own
-- would follow its language setting, not the sentence around it. Price stamps
-- are the server's clock.
function V.Ago(at)
    at = Q.Num(at)
    if not at then return Q.Ago(nil) end
    local now = (type(GetServerTime) == "function" and GetServerTime()) or time()
    return Q.Ago(time() - (now - at))
end

-- Asks the open auction house for fresh prices. fn runs once when all answered.
function V.Request(ids, fn)
    local p = V.Prices()
    if not (p and type(p.Request) == "function") or #ids == 0 then return false end
    local left = #ids
    local ok, started = pcall(p.Request, ids, function()
        left = left - 1
        if left <= 0 and fn then Q.Try(fn) end
    end)
    return ok and started ~= false
end

-- Prices moved (a scan, a search): the advice may change.
Q.OnStart(function()
    local on = Q.DUI and Q.DUI.On
    if type(on) == "function" then
        pcall(on, "AuctionPricesChanged", function() Q.Debounce("prices", 1, function() Q.Fire("PricesChanged") end) end)
    end
end)
