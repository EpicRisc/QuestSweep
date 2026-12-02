-- Facts QuestieDB doesn't hold: items that only matter for another item, a
-- boss summon or similar. Kept tiny and checked against the database.

local _, Q = ...
if Q.off then return end
local L = Q.L

local K = {}
Q.Knowledge = K

-- Pieces that combine into one item. The pieces are useless once you hold the
-- whole thing or have done the quest it starts.
K.pieces = {
    -- Tanaris pirates: three map fragments make Cuergo's Treasure Map (starts 2882).
    [9251] = { into = 9254, quest = 2882 },
    [9252] = { into = 9254, quest = 2882 },
    [9253] = { into = 9254, quest = 2882 },
}

-- Items no quest asks for, with what they are really for.
-- level: past this player level the use is gone.
K.uses = {
    [9240] = { note = L["Summons Gahz'rilla in Zul'Farrak. Not a quest item."], level = 54, quest = 2770 },
    [9241] = { note = L["Becomes the Mallet of Zul'Farrak at the altar in Jintha'Alor. Not a quest item."], level = 54, quest = 2770 },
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
