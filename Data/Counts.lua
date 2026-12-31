-- How many of each item a repeatable quest asks for, where the quest database
-- doesn't say. From Wowhead (WoW Classic) and from the game's own quest log, built by
-- tools\counts_build.py.
-- [questID] = { [itemID] = count }. The live quest log and the quest window come first.

local _, Q = ...
if Q.off then return end

local C = {}
Q.Knowledge.counts = C

local function set(ids, need)
    for _, id in ipairs(ids) do C[id] = need end
end

set({ 117 }, { [1274] = 5 }) -- Thunderbrew
set({ 349 }, { [2799] = 10 }) -- Stranglethorn Fever
set({ 410 }, { [3080] = 1 }) -- The Dormant Shade
set({ 593 }, { [3912] = 1 }) -- Filling the Soul Gem
set({ 779, 795 }, { [4845] = 1, [4844] = 1, [4843] = 1 }) -- Seal of the Earth
set({ 996, 998, 1514, 4115, 4221, 4222, 4343, 4403, 4466, 4467 }, { [11516] = 2 }) -- Corrupted Windblossom
set({ 1103 }, { [6637] = 1 }) -- Call of Water
set({ 1127 }, { [4016] = 12 }) -- Fool's Stout
set({ 1192 }, { [5833] = 4 }) -- Indurium Ore
set({ 1442 }, { [6995] = 1 }) -- Seeking the Kor Gem
set({ 1655 }, { [6992] = 1 }) -- Bailor's Ore Shipment
set({ 2522 }, { [8244] = 1 }) -- Kum'isha's Endeavors
set({ 2523, 2878, 3363, 4113, 4114, 4116, 4118, 4401, 4464, 4465 }, { [11516] = 2 }) -- Corrupted Songflower
set({ 2582 }, { [8391] = 3, [8392] = 2, [8393] = 1 }) -- Rage of Ages
set({ 2584 }, { [8392] = 3, [8393] = 2, [8394] = 1 }) -- Spirit of the Boar
set({ 2586 }, { [8393] = 3, [8396] = 2, [8392] = 1 }) -- Salt of the Scorpok
set({ 2602 }, { [8394] = 10, [8396] = 2 }) -- Infallible Mind
set({ 2604 }, { [8396] = 10, [8391] = 2 }) -- Spiritual Domination
set({ 2747 }, { [8643] = 1 }) -- An Extraordinary Egg
set({ 2748 }, { [8644] = 1 }) -- A Fine Egg
set({ 2749 }, { [8645] = 1 }) -- An Ordinary Egg
set({ 2750 }, { [8646] = 1 }) -- A Bad Egg
set({ 2882 }, { [9275] = 1 }) -- Cuergo's Gold
set({ 2953, 4603, 4604 }, { [9308] = 1 }) -- More Sparklematic Action
set({ 3502 }, { [10593] = 1 }) -- One Draenei's Junk...
set({ 3792 }, { [11040] = 5 }) -- Morrowgrain to Feathermoon Stronghold
set({ 3803 }, { [11040] = 10 }) -- Morrowgrain to Darnassus
set({ 3804 }, { [11040] = 10 }) -- Morrowgrain to Thunder Bluff
set({ 4041 }, { [11242] = 1 }) -- The Videre Elixir
set({ 4103, 4108 }, { [11515] = 6 }) -- Salve via Hunting
set({ 4104, 4109 }, { [11513] = 4 }) -- Salve via Mining
set({ 4105, 4110 }, { [11514] = 4 }) -- Salve via Gathering
set({ 4106, 4111 }, { [11512] = 5 }) -- Salve via Skinning
set({ 4117, 4443, 4444, 4445, 4446, 4461 }, { [11516] = 3 }) -- Corrupted Whipper Root
set({ 4119, 4447, 4448, 4462 }, { [11516] = 4 }) -- Corrupted Night Dragon
set({ 4463 }, { [11754] = 1, [11752] = 1, [8424] = 1, [11732] = 1 }) -- Libram of Rumination
set({ 4482 }, { [11754] = 1, [11734] = 1, [11564] = 4, [11753] = 1 }) -- Libram of Tenacity
set({ 4483 }, { [11754] = 1, [11567] = 4, [11751] = 1, [11736] = 1 }) -- Libram of Resilience
set({ 4484 }, { [11754] = 1, [11737] = 1, [11951] = 4, [11563] = 4 }) -- Libram of Voracity
set({ 4561 }, { [12235] = 1 }) -- Testing for Impurities - Un'Goro Crater
set({ 4661 }, { [12230] = 1 }) -- Testing for Corruption - Felwood
set({ 4801 }, { [12430] = 3 }) -- Frostsaber E'ko
set({ 4802 }, { [12431] = 3 }) -- Winterfall E'ko
set({ 4803 }, { [12432] = 3 }) -- Shardtooth E'ko
set({ 4804 }, { [12434] = 3 }) -- Chillwind E'ko
set({ 4805 }, { [12435] = 3 }) -- Ice Thistle E'ko
set({ 4806 }, { [12436] = 3 }) -- Frostmaul E'ko
set({ 4807 }, { [12433] = 3 }) -- Wildkin E'ko
set({ 5059 }, { [12738] = 1 }) -- Locked Away
set({ 5122 }, { [12845] = 1 }) -- The Medallion of Faith
set({ 5150 }, { [11315] = 15 }) -- Dadanga is Hungry!
set({ 5218 }, { [13320] = 1, [13357] = 6, [14047] = 4 }) -- Felstone Field Cauldron
set({ 5221 }, { [13320] = 1, [13356] = 5, [14047] = 4 }) -- Dalson's Tears Cauldron
set({ 5224 }, { [13320] = 1, [13356] = 5, [14047] = 4 }) -- Writhing Haunt Cauldron
set({ 5227 }, { [13320] = 1, [13354] = 4, [14047] = 4 }) -- Gahrron's Withering Cauldron
set({ 5402, 5408, 5510 }, { [12840] = 20 }) -- Minion's Scourgestones
set({ 5403, 5407, 5509 }, { [12841] = 10 }) -- Invader's Scourgestones
set({ 5404, 5406, 5508 }, { [12843] = 1 }) -- Corruptor's Scourgestones
set({ 6545 }, { [16746] = 1 }) -- Warsong Runner Update
set({ 6546 }, { [16746] = 1 }) -- Warsong Outrider Update
set({ 6547 }, { [16746] = 1 }) -- Warsong Scout Update
set({ 6701 }, { [17124] = 1 }) -- Syndicate Emblems
set({ 6741 }, { [17422] = 20 }) -- More Booty!
set({ 6781 }, { [17422] = 20 }) -- More Armor Scraps
set({ 6801 }, { [17306] = 1 }) -- Lokholar the Ice Lord
set({ 6825 }, { [17326] = 1 }) -- Call of Air - Guse's Fleet
set({ 6826 }, { [17327] = 1 }) -- Call of Air - Jeztor's Fleet
set({ 6827 }, { [17328] = 1 }) -- Call of Air - Mulverick's Fleet
set({ 6846 }, { [17353] = 1 }) -- Begin the Attack!
set({ 6861, 6862 }, { [12359] = 30, [3860] = 50, [3575] = 75, [17411] = 1 }) -- Zinfizzlex's Portable Shredder Unit
set({ 6881 }, { [17423] = 1 }) -- Ivus the Forest Lord
set({ 6901 }, { [17442] = 1 }) -- Launch the Attack!
set({ 6941 }, { [17503] = 1 }) -- Call of Air - Vipore's Fleet
set({ 6942 }, { [17502] = 1 }) -- Call of Air - Slidore's Fleet
set({ 6943 }, { [17504] = 1 }) -- Call of Air - Ichman's Fleet
set({ 7002 }, { [17642] = 1 }) -- Ram Hide Harnesses
set({ 7026 }, { [17643] = 1 }) -- Ram Riding Harnesses
set({ 7361 }, { [18142] = 1 }) -- Favor Amongst the Darkspear
set({ 7362 }, { [18143] = 1 }) -- Ally of the Tauren
set({ 7363 }, { [18144] = 1 }) -- The Human Condition
set({ 7364 }, { [18145] = 1 }) -- Gnomeregan Bounty
set({ 7365 }, { [18146] = 1 }) -- Staghelm's Requiem
set({ 7366 }, { [18147] = 1 }) -- The Archbishop's Mercy
set({ 7381 }, { [18148] = 1 }) -- The Return of Korrak
set({ 7382 }, { [18148] = 1 }) -- Korrak the Everliving
set({ 7385 }, { [17306] = 5 }) -- A Gallon of Blood
set({ 7386 }, { [17423] = 5 }) -- Crystal Cluster
set({ 7421 }, { [18142] = 1 }) -- Darkspear Defense
set({ 7422 }, { [18143] = 1 }) -- Tuft it Out
set({ 7423 }, { [18144] = 1 }) -- I've Got A Fever For More Bone Chips
set({ 7424 }, { [18145] = 1 }) -- What the Hoof?
set({ 7425 }, { [18146] = 1 }) -- Staghelm's Mojo Jamboree
set({ 7426 }, { [18147] = 1 }) -- One Man's Love
set({ 7427 }, { [18206] = 1 }) -- Wanted: MORE DWARVES!
set({ 7428 }, { [18207] = 1 }) -- Wanted: MORE ORCS!
set({ 7483 }, { [18332] = 1, [18335] = 1, [14344] = 2, [12938] = 2 }) -- Libram of Rapidity
set({ 7484 }, { [18333] = 1, [18335] = 1, [14344] = 4, [12753] = 2 }) -- Libram of Focus
set({ 7485 }, { [18334] = 1, [18335] = 1, [14344] = 2, [12735] = 1 }) -- Libram of Protection
set({ 7736 }, { [18944] = 2, [3356] = 4, [3857] = 1 }) -- Restoring Fiery Flux Supplies via Kingsblood
set({ 7788, 7871, 7872, 7873, 8291 }, { [20558] = 1 }) -- Vanquish the Invaders!
set({ 7789, 7874, 7875, 7876, 8294, 8295 }, { [20558] = 1 }) -- Quell the Silverwing Usurpers
set({ 7838 }, { [18706] = 12 }) -- Arena Grandmaster
set({ 7881 }, { [2309] = 3 }) -- Carnival Boots
set({ 7882 }, { [2314] = 3 }) -- Carnival Jerkins
set({ 7883 }, { [5739] = 3 }) -- The World's Largest Gnome!
set({ 7884 }, { [8185] = 1 }) -- Crocolisk Boy and the Bearded Murloc
set({ 7885 }, { [15564] = 8 }) -- Armor Kits
set({ 7886, 7887, 7888, 7921, 8289, 8292 }, { [19213] = 1 }) -- Talismans of Merit
set({ 7889 }, { [3240] = 10 }) -- Coarse Weightstone
set({ 7890 }, { [3486] = 7 }) -- Heavy Grinding Stone
set({ 7891 }, { [3835] = 3 }) -- Green Iron Bracers
set({ 7892 }, { [7945] = 1 }) -- Big Black Mace
set({ 7893 }, { [12644] = 8 }) -- Rituals of Strength
set({ 7894 }, { [4363] = 5 }) -- Copper Modulator
set({ 7895 }, { [4375] = 7 }) -- Whirring Bronze Gizmo
set({ 7896 }, { [9313] = 36 }) -- Green Fireworks
set({ 7897 }, { [11590] = 6 }) -- Mechanical Repair Kits
set({ 7898 }, { [15994] = 6 }) -- Thorium Widget
set({ 7899 }, { [5134] = 5 }) -- Small Furry Paws
set({ 7900 }, { [11407] = 5 }) -- Torn Bear Pelts
set({ 7901 }, { [4582] = 5 }) -- Soft Bushy Tails
set({ 7902 }, { [5117] = 5 }) -- Vibrant Plumes
set({ 7903 }, { [11404] = 10 }) -- Evil Bat Eyes
set({ 7922, 7923, 7924, 7925, 8293 }, { [19322] = 1 }) -- Mark of Honor
set({ 7930 }, { [19182] = 5 }) -- 5 Tickets - Darkmoon Flower
set({ 7931 }, { [19182] = 5 }) -- 5 Tickets - Minor Darkmoon Prize
set({ 7932 }, { [19182] = 12 }) -- 12 Tickets - Lesser Darkmoon Prize
set({ 7933 }, { [19182] = 40 }) -- 40 Tickets - Greater Darkmoon Prize
set({ 7934 }, { [19182] = 50 }) -- 50 Tickets - Darkmoon Storage Box
set({ 7935 }, { [19182] = 10 }) -- 10 Tickets - Last Month's Mutton
set({ 7936 }, { [19182] = 50 }) -- 50 Tickets - Last Year's Mutton
set({ 7939 }, { [12644] = 8 }) -- More Dense Grinding Stones
set({ 7940 }, { [19182] = 1200 }) -- 1200 Tickets - Orb of the Darkmoon
set({ 7941 }, { [15564] = 8 }) -- More Armor Kits
set({ 7942 }, { [15994] = 6 }) -- More Thorium Widgets
set({ 7943 }, { [11404] = 10 }) -- More Bat Eyes
set({ 7946 }, { [11325] = 1 }) -- Spawn of Jubjub
set({ 7981 }, { [19182] = 1200 }) -- 1200 Tickets - Amulet of the Darkmoon
set({ 8081, 8124, 8157, 8158, 8159, 8163, 8164, 8165, 8298, 8300 }, { [19725] = 1 }) -- More Resource Crates
set({ 8195 }, { [19698] = 1, [19699] = 1, [19700] = 1 }) -- Zulian, Razzashi, and Hakkari Coins
set({ 8196 }, { [19858] = 1 }) -- Essence Mangoes
set({ 8222 }, { [19933] = 10 }) -- Glowing Scorpid Blood
set({ 8223 }, { [19933] = 10 }) -- More Glowing Scorpid Blood
set({ 8238 }, { [19701] = 1, [19702] = 1, [19703] = 1 }) -- Gurubashi, Vilebranch, and Witherbark Coins
set({ 8239 }, { [19704] = 1, [19705] = 1, [19706] = 1 }) -- Sandfury, Skullsplitter, and Bloodscalp Coins
set({ 8241 }, { [18944] = 2, [3575] = 4, [3857] = 1 }) -- Restoring Fiery Flux Supplies via Iron
set({ 8242 }, { [18944] = 2, [4234] = 10, [3857] = 1 }) -- Restoring Fiery Flux Supplies via Heavy Leather
set({ 8243 }, { [19858] = 1 }) -- Zanza's Potent Potables
set({ 8246 }, { [19858] = 15 }) -- Signets of the Zandalar
set({ 8290 }, { [20558] = 1 }) -- Vanquish the Invaders
set({ 8319 }, { [20404] = 10 }) -- Encrypted Twilight Texts
set({ 8324 }, { [20404] = 10 }) -- Still Believing
set({ 8383 }, { [20560] = 3 }) -- Remember Alterac Valley!
set({ 8385 }, { [20560] = 3, [20559] = 3, [20558] = 3 }) -- Concerted Efforts
set({ 8386, 8404, 8405, 8406, 8407, 8408 }, { [20558] = 3 }) -- Fight for Warsong Gulch
set({ 8387 }, { [20560] = 3 }) -- Invaders of Alterac Valley
set({ 8388 }, { [20560] = 3, [20559] = 3, [20558] = 3 }) -- For Great Honor
set({ 8389, 8431, 8432, 8433, 8434, 8435 }, { [20558] = 3 }) -- Battle of Warsong Gulch
set({ 8390, 8440, 8441, 8442, 8443 }, { [20559] = 3 }) -- Conquering Arathi Basin
set({ 8391, 8392, 8397, 8398 }, { [20559] = 3 }) -- Claiming Arathi Basin
set({ 8466 }, { [21377] = 5 }) -- Feathers for Grazle
set({ 8467 }, { [21377] = 5 }) -- Feathers for Nafien
set({ 8469 }, { [21383] = 5 }) -- Beads for Salfa
set({ 8498 }, { [20803] = 1 }) -- Twilight Battle Orders
set({ 8507, 8731 }, { [20810] = 1 }) -- Field Duty
set({ 8508, 8732 }, { [23024] = 1 }) -- Field Duty Papers
set({ 8534 }, { [21158] = 1 }) -- Hive'Zora Scout Report
set({ 8544 }, { [20928] = 1, [20875] = 2, [20863] = 5, [20858] = 5 }) -- Conqueror's Spaulders
set({ 8559 }, { [20928] = 1, [20882] = 2, [20865] = 5, [20859] = 5 }) -- Conqueror's Greaves
set({ 8560 }, { [20927] = 1, [20876] = 2, [20861] = 5, [20865] = 5 }) -- Conqueror's Legguards
set({ 8561 }, { [20926] = 1, [20874] = 2, [20862] = 5, [20858] = 5 }) -- Conqueror's Crown
set({ 8562 }, { [20929] = 1, [20882] = 2, [20860] = 5, [20864] = 5 }) -- Conqueror's Breastplate
set({ 8592 }, { [20926] = 1, [20877] = 2, [20860] = 5, [20864] = 5 }) -- Tiara of the Oracle
set({ 8593 }, { [20927] = 1, [20879] = 2, [20859] = 5, [20863] = 5 }) -- Trousers of the Oracle
set({ 8594 }, { [20928] = 1, [20878] = 2, [20860] = 5, [20865] = 5 }) -- Mantle of the Oracle
set({ 8596 }, { [20928] = 1, [20876] = 2, [20861] = 5, [20859] = 5 }) -- Footwraps of the Oracle
set({ 8602 }, { [20932] = 1, [20879] = 2, [20859] = 5, [20862] = 5 }) -- Stormcaller's Pauldrons
set({ 8603 }, { [20933] = 1, [20876] = 2, [20858] = 5, [20862] = 5 }) -- Vestments of the Oracle
set({ 8621 }, { [20932] = 1, [20877] = 2, [20861] = 5, [20863] = 5 }) -- Stormcaller's Footguards
set({ 8622 }, { [20929] = 1, [20877] = 2, [20860] = 5, [20864] = 5 }) -- Stormcaller's Hauberk
set({ 8623 }, { [20930] = 1, [20878] = 2, [20858] = 5, [20862] = 5 }) -- Stormcaller's Diadem
set({ 8624 }, { [20931] = 1, [20881] = 2, [20865] = 5, [20861] = 5 }) -- Stormcaller's Leggings
set({ 8625 }, { [20932] = 1, [20876] = 2, [20858] = 5, [20861] = 5 }) -- Enigma Shoulderpads
set({ 8626 }, { [20928] = 1, [20879] = 2, [20858] = 5, [20864] = 5 }) -- Striker's Footguards
set({ 8627 }, { [20929] = 1, [20877] = 2, [20860] = 5, [20864] = 5 }) -- Avenger's Breastplate
set({ 8628 }, { [20930] = 1, [20878] = 2, [20858] = 5, [20862] = 5 }) -- Avenger's Crown
set({ 8629 }, { [20931] = 1, [20881] = 2, [20865] = 5, [20861] = 5 }) -- Avenger's Legguards
set({ 8630 }, { [20932] = 1, [20879] = 2, [20859] = 5, [20862] = 5 }) -- Avenger's Pauldrons
set({ 8631 }, { [20927] = 1, [20877] = 2, [20860] = 5, [20864] = 5 }) -- Enigma Leggings
set({ 8632 }, { [20926] = 1, [20875] = 2, [20861] = 5, [20865] = 5 }) -- Enigma Circlet
set({ 8633 }, { [20933] = 1, [20874] = 2, [20859] = 5, [20863] = 5 }) -- Enigma Robes
set({ 8634 }, { [20932] = 1, [20874] = 2, [20860] = 5, [20862] = 5 }) -- Enigma Boots
set({ 8637 }, { [20928] = 1, [20881] = 2, [20862] = 5, [20864] = 5 }) -- Deathdealer's Boots
set({ 8638 }, { [20929] = 1, [20881] = 2, [20861] = 5, [20865] = 5 }) -- Deathdealer's Vest
set({ 8639 }, { [20930] = 1, [20882] = 2, [20863] = 5, [20859] = 5 }) -- Deathdealer's Helm
set({ 8640 }, { [20927] = 1, [20875] = 2, [20858] = 5, [20862] = 5 }) -- Deathdealer's Leggings
set({ 8641 }, { [20928] = 1, [20874] = 2, [20860] = 5, [20863] = 5 }) -- Deathdealer's Spaulders
set({ 8655 }, { [20932] = 1, [20877] = 2, [20861] = 5, [20863] = 5 }) -- Avenger's Greaves
set({ 8656 }, { [20929] = 1, [20879] = 2, [20859] = 5, [20863] = 5 }) -- Striker's Hauberk
set({ 8657 }, { [20930] = 1, [20881] = 2, [20861] = 5, [20865] = 5 }) -- Striker's Diadem
set({ 8658 }, { [20931] = 1, [20874] = 2, [20860] = 5, [20864] = 5 }) -- Striker's Leggings
set({ 8659 }, { [20928] = 1, [20882] = 2, [20862] = 5, [20865] = 5 }) -- Striker's Pauldrons
set({ 8660 }, { [20932] = 1, [20875] = 2, [20863] = 5, [20865] = 5 }) -- Doomcaller's Footwraps
set({ 8661 }, { [20933] = 1, [20875] = 2, [20862] = 5, [20858] = 5 }) -- Doomcaller's Robes
set({ 8662 }, { [20926] = 1, [20876] = 2, [20860] = 5, [20864] = 5 }) -- Doomcaller's Circlet
set({ 8663 }, { [20931] = 1, [20878] = 2, [20859] = 5, [20863] = 5 }) -- Doomcaller's Trousers
set({ 8664 }, { [20932] = 1, [20877] = 2, [20861] = 5, [20864] = 5 }) -- Doomcaller's Mantle
set({ 8665 }, { [20932] = 1, [20878] = 2, [20858] = 5, [20860] = 5 }) -- Genesis Boots
set({ 8666 }, { [20933] = 1, [20878] = 2, [20861] = 5, [20865] = 5 }) -- Genesis Vest
set({ 8667 }, { [20930] = 1, [20879] = 2, [20859] = 5, [20863] = 5 }) -- Genesis Helm
set({ 8668 }, { [20931] = 1, [20882] = 2, [20858] = 5, [20862] = 5 }) -- Genesis Trousers
set({ 8669 }, { [20932] = 1, [20881] = 2, [20859] = 5, [20864] = 5 }) -- Genesis Shoulderpads
set({ 8738 }, { [21160] = 1 }) -- Hive'Regal Scout Report
set({ 8739 }, { [21161] = 1 }) -- Hive'Ashi Scout Report
set({ 8764 }, { [21200] = 1, [20858] = 15, [20859] = 15, [20860] = 15 }) -- The Changing of Paths - Protector No More
set({ 8765 }, { [21210] = 1, [20861] = 15, [20862] = 15, [20863] = 15 }) -- The Changing of Paths - Invoker No More
set({ 8766 }, { [21205] = 1, [20864] = 15, [20865] = 15, [20858] = 15 }) -- The Changing of Paths - Conqueror No More
set({ 8829 }, { [12753] = 1, [12735] = 3, [20407] = 1 }) -- The Ultimate Deception
set({ 8863 }, { [21100] = 1 }) -- Festival Dumplings
set({ 8864 }, { [21100] = 5 }) -- Festive Lunar Dresses
set({ 8865 }, { [21100] = 5 }) -- Festive Lunar Pant Suits
set({ 8876 }, { [21100] = 5 }) -- Small Rockets
set({ 8877 }, { [21100] = 5 }) -- Firework Launcher
set({ 8878 }, { [21100] = 5 }) -- Festive Recipes
set({ 8879 }, { [21100] = 5 }) -- Large Rockets
set({ 8880 }, { [21100] = 5 }) -- Cluster Rockets
set({ 8881 }, { [21100] = 5 }) -- Large Cluster Rockets
set({ 8882 }, { [21100] = 5 }) -- Cluster Launcher
set({ 8893 }, { [8564] = 1 }) -- The Super Egg-O-Matic
set({ 9142 }, { [12844] = 1 }) -- Craftsman's Writ
set({ 9208 }, { [18331] = 1 }) -- The Savage Guard - Arcanum of Protection
set({ 9209 }, { [18329] = 1 }) -- The Savage Guard - Arcanum of Rapidity
set({ 9210 }, { [18330] = 1 }) -- The Savage Guard - Arcanum of Focus
set({ 9338 }, { [20802] = 1, [20800] = 1, [20801] = 1 }) -- Allegiance to Cenarion Circle
set({ 5582 }, { [13920] = 1 }) -- Healthy Dragon Scale (seen in the game)
set({ 96075 }, { [272017] = 1, [272018] = 1, [272019] = 1 }) -- In Demand - Blackrock Legal Records (seen in the game)
set({ 96087 }, { [272023] = 1, [272024] = 1, [272025] = 1 }) -- In Demand - Plague Records (seen in the game)
set({ 96088 }, { [272026] = 1, [272027] = 1, [272028] = 1 }) -- In Demand - Titan Relics (seen in the game)
