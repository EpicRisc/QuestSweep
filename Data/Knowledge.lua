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

-- Items that stay useful, with what they are for. Their use doesn't end with a
-- level or a quest (a boss summon works on every visit), so they go to the bank,
-- never away. A quest that still needs one comes first. makes: the item this one
-- turns into; once that is held, this one would only make a second.
K.uses = {
    [9240] = { note = L["Summons Gahz'rilla in Zul'Farrak. Not a quest item."] },
    [9241] = { note = L["Becomes the Mallet of Zul'Farrak at the altar in Jintha'Alor. Not a quest item."], makes = 9240 },
    [22115] = { note = L["Shows ghosts such as Anthion at Stratholme and Bodley at Blackrock Mountain."] }, -- Extra-Dimensional Ghost Revealer
    [10465] = { note = L["Summons the Avatar of Hakkar in the Temple of Atal'Hakkar."] }, -- Egg of Hakkar: can't be replaced
    [21986] = { note = L["Summons Theldren in the arena of Blackrock Depths, as often as needed."] }, -- Banner of Provocation
    [22057] = { note = L["Summons spirit bosses in the level 60 dungeons."] }, -- Brazier of Invocation
    [22049] = { note = L["Summons spirit bosses in the level 60 dungeons."] }, -- Brazier of Beckoning
    [22050] = { note = L["Summons spirit bosses in the level 60 dungeons."] }, -- Brazier of Beckoning
    [22051] = { note = L["Summons spirit bosses in the level 60 dungeons."] }, -- Brazier of Beckoning
    [22052] = { note = L["Summons spirit bosses in the level 60 dungeons."] }, -- Brazier of Beckoning
    [11078] = { note = L["Opens a relic coffer in Blackrock Depths."] }, -- Relic Coffer Key
    [18663] = { note = L["Part of the ritual for the warlocks' Dreadsteed in Dire Maul. Helps other warlocks too."] }, -- J'eevee's Jar
    [18629] = { note = L["Part of the ritual for the warlocks' Dreadsteed in Dire Maul. Helps other warlocks too."] }, -- Black Lodestone
    [18670] = { note = L["Part of the ritual for the warlocks' Dreadsteed in Dire Maul. Helps other warlocks too."] }, -- Xorothian Glyphs
    [5462] = { note = L["Turns its user into a furbolg for 3 minutes. The last quest of its chain gives a toy that does the same."] }, -- Dartol's Rod of Transformation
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

-- Spell reagents a class keeps at hand. Like trade goods they count only while a
-- quest in the log asks for them, and then stay out of the quest categories of the
-- bags: never banked, never "extra". A list, not the item class: the game files
-- some quest books under Miscellaneous > Reagent too.
K.reagents = {}
for _, id in ipairs({
    6265, 5565, 16583,                  -- warlock: Soul Shard, Infernal Stone, Demonic Figurine
    17020, 17031, 17032, 17056,         -- mage: Arcane Powder, Runes of Teleportation and Portals, Light Feather
    17028, 17029,                       -- priest: Holy Candle, Sacred Candle
    17033, 21177,                       -- paladin: Symbol of Divinity, Symbol of Kings
    17030, 17057, 17058,                -- shaman: Ankh, Shiny Fish Scales, Fish Oil
    17021, 17026, 17034, 17035, 17036, 17037, 17038, -- druid: Wild Berries, Wild Thornroot, seeds
    5140, 5530, 2928, 2930, 5173, 8923, 8924, -- rogue: Flash and Blinding Powder, poison reagents
}) do K.reagents[id] = true end

-- The Darkmoon Faire's people. QuestieDB places them in Elwynn Forest and in
-- Mulgore at once; they stand in one of them for one week a month, by turns
-- (Data\Provider.lua, DB.Faire).
K.faire = {}
for _, id in ipairs({
    14822, 14823, 14827, 14828, 14829, 14832, 14833, 14841, 14844, 14845, 14846,
    14847, 14849, 14860, 14864, 14865, 14866, 14867, 14868, 14869, 14871,
}) do K.faire[id] = true end
