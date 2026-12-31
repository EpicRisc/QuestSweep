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
    [7740] = { note = L["Half of the staff that opens the way to Ironaya in Uldaman."], makes = 7733 }, -- Gni'kiv Medallion
    [7741] = { note = L["Half of the staff that opens the way to Ironaya in Uldaman."], makes = 7733 }, -- The Shaft of Tsol
    [7733] = { note = L["Opens the way to Ironaya in Uldaman."] }, -- Staff of Prehistoria
    [17333] = { note = L["Douses the runes in Molten Core."] }, -- Aqual Quintessence
    [22754] = { note = L["Douses the runes in Molten Core."] }, -- Eternal Quintessence
    [19974] = { note = L["Summons Gahz'ranka in Zul'Gurub."] }, -- Mudskunk Lure
    [19931] = { note = L["Summons a boss at the Edge of Madness in Zul'Gurub."] }, -- Gurubashi Mojo Madness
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

-- Holidays whose quests can be taken only while they last. from and to are the usual days
-- { month, day }; slack: how many days around them still count, as Blizzard moves them a
-- little from year to year; events: their IDs in the game's calendar. Checked where a quest
-- would be sent to its quest giver (Data\Provider.lua, DB.Holiday).
K.holidays = {
    winter = { from = { 12, 15 }, to = { 1, 2 }, slack = 2, events = { 141 } },   -- Feast of Winter Veil
    newyear = { from = { 12, 31 }, to = { 1, 1 }, slack = 1 },
    lunar = { days = 14, slack = 7, events = { 327 },                               -- Lunar Festival: the Chinese New Year
        dates = { [2025] = { 1, 29 }, [2026] = { 2, 17 }, [2027] = { 2, 6 }, [2028] = { 1, 26 }, [2029] = { 2, 13 },
            [2030] = { 2, 3 }, [2031] = { 1, 23 }, [2032] = { 2, 11 }, [2033] = { 1, 31 }, [2034] = { 2, 19 } } },
    love = { from = { 2, 7 }, to = { 2, 20 }, slack = 5, events = { 335, 423 } },   -- Love is in the Air
    children = { from = { 5, 1 }, to = { 5, 7 }, slack = 4, events = { 201 } },     -- Children's Week
    midsummer = { from = { 6, 21 }, to = { 7, 5 }, slack = 3, events = { 341 } },   -- Midsummer Fire Festival
    harvest = { from = { 9, 27 }, to = { 10, 4 }, slack = 25, events = { 321 } },   -- Harvest Festival: moves a lot
    hallows = { from = { 10, 18 }, to = { 11, 1 }, slack = 3, events = { 324 } },   -- Hallow's End
}

-- Which quests belong to them: by QuestieDB's zoneOrSort where a holiday has one of its own,
-- else quest by quest.
K.holidaySorts = { [-366] = "lunar", [-369] = "midsummer" }
K.holidayQuests = {}
local function holiday(key, ids)
    for _, id in ipairs(ids) do K.holidayQuests[id] = key end
end
holiday("winter", { 6961, 6962, 6963, 6964, 6983, 6984, 7021, 7022, 7023, 7024, 7025, 7042, 7043, 7045, 7061, 7062, 7063,
    8746, 8762, 8763, 8799, 8827, 8828, 79482, 79483, 79492, 79495 })
holiday("newyear", { 8860, 8861 })
holiday("love", { 8897, 8898, 8899, 8900, 8901, 8902, 8903, 8904, 8979, 8980, 8981, 8982, 8983, 8984, 8993,
    9024, 9025, 9026, 9027, 9028, 9029 })
holiday("children", { 171, 172, 558, 910, 911, 915, 925, 1468, 1479, 1558, 1687, 1800, 4822, 5502 })
holiday("harvest", { 8149, 8150 })
holiday("hallows", { 1657, 1658, 8311, 8312, 8322, 8353, 8354, 8355, 8356, 8357, 8358, 8359, 8360, 8373, 8409 })
