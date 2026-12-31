-- What QuestSweep deleted on this character: when, how many and why. The newest
-- MAX entries stay. UI\LogView.lua shows them.

local _, Q = ...
if Q.off then return end
local L = Q.L

local Log = {}
Q.Log = Log

Log.MAX = 200
-- Stacks of one item deleted one after the other are one entry.
local TOGETHER = 600

-- entry: the deletion queue's; count: how many went; extra: only extra copies went.
function Log.Add(entry, count, extra)
    local list = Q.char.log
    local result = Q.Analyze.result
    local item = result and result.byId[entry.id]
    local why = item and item.why or ""
    if extra then why = L["Extra copies"] .. (why ~= "" and " · " .. why or "") end
    local now, last = time(), list[#list]
    if last and last.id == entry.id and last.why == why and now - (last.at or 0) < TOGETHER then
        last.count, last.at = (last.count or 0) + count, now
        return
    end
    list[#list + 1] = { at = now, id = entry.id, count = count, name = entry.name, why = why }
    while #list > Log.MAX do table.remove(list, 1) end
end

-- Newest first.
function Log.Entries()
    local out, list = {}, Q.char and Q.char.log or {}
    for i = #list, 1, -1 do out[#out + 1] = list[i] end
    return out
end

-- "31.12. 01:20", in the player's own order of day and month.
function Log.When(at)
    if type(at) ~= "number" then return "?" end
    return Q.Analyze.DayText(tonumber(date("%m", at)), tonumber(date("%d", at))) .. " " .. date("%H:%M", at)
end
