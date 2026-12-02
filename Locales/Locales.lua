-- Text QuestSweep shows. Keys are the English text; a locale file fills in its own
-- words for the keys it knows, anything missing falls back to the English key.

local _, Q = ...

Q.L = setmetatable({}, {
    __index = function(_, key) return key end,
})

-- A locale file calls this with its table of translations.
function Q.AddLocale(locale, words)
    if GetLocale() ~= locale or type(words) ~= "table" then return end
    for key, text in pairs(words) do
        if type(text) == "string" and text ~= "" then rawset(Q.L, key, text) end
    end
end
