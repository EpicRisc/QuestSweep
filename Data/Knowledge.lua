-- Facts QuestieDB doesn't hold: items that only matter for another item, a
-- boss summon or similar. Kept tiny and checked against the database.

local _, Q = ...
if Q.off then return end
local L = Q.L

local K = {}
Q.Knowledge = K

-- Pieces that combine into one item. The pieces are useless once you hold the
-- whole thing or have done the quest it starts.
K.pieces = {}

local function set(into, quest, ids)
    for _, id in ipairs(ids) do K.pieces[id] = { into = into, quest = quest } end
end

-- Tanaris pirates: three map fragments make Cuergo's Treasure Map (starts 2882).
set(9254, 2882, { 9251, 9252, 9253 })
-- Darkmoon Faire: eight cards make a deck, and the deck starts a quest at the Faire.
set(19228, 7907, { 19227, 19230, 19231, 19232, 19233, 19234, 19235, 19236 }) -- Beasts
set(19257, 7928, { 19258, 19259, 19260, 19261, 19262, 19263, 19264, 19265 }) -- Warlords
set(19267, 7929, { 19268, 19269, 19270, 19271, 19272, 19273, 19274, 19275 }) -- Elementals
set(19277, 7927, { 19276, 19278, 19279, 19280, 19281, 19282, 19283, 19284 }) -- Portals

-- Items no quest asks for, with what they are really for. Their use doesn't end
-- with a level or a quest (a boss summon works on every visit), so they go to the
-- bank, never away. makes: the item this one turns into; once that is held, this
-- one would only make a second.
K.uses = {
    [9240] = { note = L["Summons Gahz'rilla in Zul'Farrak. Not a quest item."] },
    [9241] = { note = L["Becomes the Mallet of Zul'Farrak at the altar in Jintha'Alor. Not a quest item."], makes = 9240 },
}

-- Item IDs that are quest-like but should never be touched by QuestSweep: tools
-- a class or profession keeps using after the quest that gave them.
K.never = {
    [6948] = true,    -- Hearthstone
    [5060] = true,    -- Thieves' Tools (rogue lockpicking)
    [2901] = true,    -- Mining Pick
    [5956] = true,    -- Blacksmith Hammer
    [7005] = true,    -- Skinning Knife
    [6219] = true,    -- Arclight Spanner
    [6256] = true,    -- Fishing Pole
    [10498] = true,   -- Gyromatic Micro-Adjustor
    [9149] = true,    -- Philosopher's Stone
    [11000] = true,   -- Shadowforge Key
    [7146] = true,    -- The Scarlet Key
    [6893] = true,    -- Workshop Key
    [12382] = true,   -- Key to the City (Stratholme)
    [18249] = true,   -- Crescent Key (Dire Maul)
    [5396] = true,    -- Key to Searing Gorge
    [12344] = true,   -- Seal of Ascension
    [17191] = true,   -- Scepter of Celebras
    [13704] = true,   -- Skeleton Key
}
