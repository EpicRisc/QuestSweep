# Changelog

## 1.2.0 (2026-12-31)

### Deletion log
- New: a log of everything QuestSweep deleted on this character, with the time and the reason. Click "Deleted ..." at the bottom of the window, use the options, or type `/qs log`. It starts with this version and keeps the last 200 entries.

### Quests you can't do yet
- Quests that need a profession rank you don't have (Herbalism 200, for example) were planned as if you could take them, or their items were called grey. Their items now go to the bank, and QuestSweep says which profession and rank they wait for.
- Quests of Winter Veil, the Lunar Festival and the other holidays were on the route all year. Outside the holiday their items go to the bank now, with the dates.

### Safer advice
- When only the quest data says a quest is closed to you and the game can't confirm it, QuestSweep suggests "Check" instead of "Delete". Such items are rare.
- Where the advice isn't certain, a line says so and why: "Unsure: ...", in the window and on the tooltip.
- Copies count as extra only when it is certain that nothing else needs them.
- If the advice for an item changes while the delete dialog is open, for example because you take a quest that needs it, the item stays.
- More items that stay useful after their quest go to the bank: Aqual Quintessence, Eternal Quintessence, Mudskunk Lure, Gurubashi Mojo Madness, and the Staff of Prehistoria with its two parts.

### Data gaps
- QuestSweep can only act on what its quest data knows. When the game shows more, such as an unknown quest item, an unknown quest or the count of a repeatable quest, the bottom of the window says "Data gaps" with a number.
- A click there, or `/qs gaps`, gives you a short text to copy for Discord or GitHub. It holds item and quest numbers, the version and the language: no names, no realm. Nothing is ever sent by itself.
- First ones filled: the three "In Demand" quests in Booty Bay and Healthy Dragon Scale. QuestSweep now knows how many items they take.

### In the window
- The search finds upper and lower case in every language, Russian and accented letters included.
- Opened from a quest's menu, the item list shows which quest it is limited to. A click on that chip shows all items again.
- With several quest givers, the item's page names the nearest one first.
- "Forget my choices" in the options asks first.

### Fixed
- Long quest chains: whether a quest was open, closed or grey could depend on which quest was looked at first.
- Repeatable quests the quest data doesn't mark as repeatable counted as done after the first hand-in.
- Right after login, chat could say "Can go now" for items the game was still loading.
- The remembered bank could be lost when the bank opened slowly.
- Some lines of the quest log were misread in Chinese and French.

## 1.1.8 (2026-12-30)

### Class reagents stay in the bags
- Warlocks below level 50 found their Soul Shards in "Quest: for the bank", because the warlock quest "Components for the Enchanted Gold Bloodrobe" asks for one. Reported on Discord.
- Class reagents (Soul Shards, candles, Light Feathers, Arcane Powder, runes, symbols, seeds, powders and poison reagents) now work like cloth and herbs: QuestSweep lists them only while a quest in your log asks for them, leaves them in their usual bag category, and never suggests banking or selling them or counts them as extra. Your own choice for an item still counts.

## 1.1.7 (2026-12-29)

### Darkmoon Faire
- QuestSweep sent you to Yebb Neblegear in Elwynn Forest even when the Darkmoon Faire wasn't in town. It now knows the faire's schedule: one week a month, from the Monday after the first Friday, in Elwynn Forest in odd months and in Mulgore in even months.
- Between faires, items for its quests (Soft Bushy Tails, Vibrant Plumes and the like) go to the bank, with the dates and the place of the next faire. The route leaves the faire's people out.
- While the faire is in town, the route goes to where it actually stands, and the window says how long it stays.
- QuestSweep now knows how many items each Darkmoon Faire quest asks for, so the window shows "2 of 5".
- The schedule is worked out, not read from the game. If WoW Forever ever moves the faire, please report it.

### Bank: fetch only what is needed
- The bank stop took every copy of an item out of the bank, for example all 240 leather for a quest that asks for 7. It now fetches only as many as the quests in your log and on the route ask for, splitting a stack when needed. The rest stays in the bank. Items only a quest uses still come all at once.
- Quest starters already in your bags are no longer fetched again.

## 1.1.6 (2026-12-26)

### Bags: just one category if you like
- New choice in the options (QuestSweep › Bags): "Categories shown". With "Only Can go", the Categories view gets a single QuestSweep category, Quest: can go, with the items that can go. All other quest items stay in their usual category. "All seven" stays the default. Asked for on Discord.
- The marks on bag slots can be switched off in the same place: "Marks on bag slots" › Off. The tooltip lines stay.

## 1.1.5 (2026-12-24)

### Route: hand in only with enough items
- The route said "Take & hand in" for quests you didn't have enough items for, such as the Scourgestone turn-ins with 5 of 20 Minion's Scourgestones, or Dadanga with too few Bloodpetal Sprouts. A quest is now "Take & hand in" only when your bags and bank hold what it asks for.
- Repeatable quests you can't finish yet are left out of the route. The window shows how many are still missing, for example "5 of 20".
- A quest offered by several NPCs, like the Argent Dawn officers, is planned once, at the nearest one.
- When bags and bank together hold enough, the bank stop fetches the rest first.
- A quest that asks for several items waits until all of them are there.
- Items for quests that are still waiting no longer count toward the slots that can be freed.

### How many a quest asks for
- QuestSweep now knows the counts for about 280 repeatable quests: Scourgestones, Morrowgrain, Bloodpetal Sprouts, Marks of Honor and more.
- Where its quest data has no count, QuestSweep learns it when you open the quest at the quest giver. Until then such a quest is only "Take", and the window says that the quest giver shows how many it takes.
- Counts written in the quest text are now also found in the other game languages.
- QuestSweep can only go by its quest data. Where that data is wrong or missing, a count can still be off: please report such quests.

## 1.1.4 (2026-12-24)

### Fixed
- Soul Shards were listed as "can go" once the warlock quest "Components for the Enchanted Gold Bloodrobe" was grey or done. Items the game doesn't call quest items now count only while a quest still needs them. Once all their quests are behind you, they are back in their own bag category, never "can go" or "delete". If other players buy one, it still goes to the sell step. Keys stay a question, as before.
- Such ordinary items no longer count as extra copies: with a quest that needs 1 Soul Shard, the other 9 are left alone.

## 1.1.3 (2026-12-23)

### Fixed
- Items that stay useful after their quest were planned for deletion or marked "can go". They now go to the bank, with what they are for:
  - Extra-Dimensional Ghost Revealer (shows ghosts such as Anthion and Bodley)
  - Egg of Hakkar, Banner of Provocation, Brazier of Beckoning and Brazier of Invocation (summon bosses)
  - Relic Coffer Key (Blackrock Depths)
  - J'eevee's Jar, Black Lodestone and Xorothian Glyphs (the warlocks' Dreadsteed ritual)
  - Dartol's Rod of Transformation (furbolg form)
- While a quest still needs one of them, the advice follows that quest, as before.

### Bank helper bar
- The bar at the bank no longer covers the bank, its row of bag slots or the bags. It finds a free spot next to them and moves along when a window opens or moves. Its text is no longer cut off.

### Safety net
- Any other item with a Use effect is no longer planned for deletion once its quest is done or closed. It is listed under "Check", and you decide.

## 1.1.2 (2026-12-12)

### Ordinary items stay ordinary
- Junkboxes, old mounts, insignias and other ordinary items no longer turn into quest items just because a repeatable quest asks for them. They count while that quest is in your log. Real quest items and items that start a quest work as before.
- New option "Count repeatable quests too" (Daylight UI options, QuestSweep, Advice) brings them back, Darkmoon Faire turn-ins like Vibrant Plumes included. It is off by default.
- Cloth, herbs, potions and other trade goods stay in their own bag category, even while a quest in your log needs them. The window and the tooltip still show what they are needed for. With "Count cloth, herbs and potions too" on, they move to the quest categories.
- Trade goods no longer count as bag slots with quest items.

### Fixed
- With a quest for 5 Silverleaf in the log and 20 in the bags, the other 15 were suggested for selling. Trade goods beyond what a quest needs are now left alone.

## 1.1.1 (2026-12-09)

### Reputation counts
- Quests that need more reputation than you have: their items wait in the bank, with the faction and the standing it takes ("once your reputation with ... is high enough").
- Quests you have outgrown in reputation, like the Darkmoon Faire turn-ins: their items are suggested for selling or deleting, never deleted on their own (reputation can drop again).

### Darkmoon Faire cards
- QuestSweep knows the four decks (Beasts, Elementals, Portals, Warlords). Each card shows how many of the eight you have. With all eight in your bags, it tells you to use one to make the deck; with some in the bank, to take them out first.
- Pieces of other items show their count too ("2 of 3 so far").

### Under the hood
- QuestSweep connects to QuestieDB the new way (QuestieDB 1.1.12). Older QuestieDB versions keep working.

### Fixed
- The Mallet of Zul'Farrak and the Sacred Mallet were suggested as "can go" once you were past level 54. Gahz'rilla can still be summoned at any level, so both now go to the bank and are never suggested for deletion. Only a second Sacred Mallet, while you already hold the Mallet, is still suggested.

## 1.1.0 (2026-12-05)

### The plan always shows your bags as they are now
- No more "run" to start or reset. The top of the window shows the current state at any time.
- New slot bar: your quest-item bag slots, split by what to do with them (delete, decide, start, hand in, take, bank, sell, in progress). Hover it for the numbers, click a part to jump to its step.
- "X of Y slots can be freed" replaces "This run: X of Y slots freed".

### Wowhead links
- Every item in the item list has a Wowhead link to the WoW Forever database, in your game's language. The game can't open a browser, so a small box shows the link ready to copy (Ctrl+C).
- Items no known quest uses (they may be new in WoW Forever) point to it: Wowhead may know what they are for.

### Languages
- New: French, Spanish (Spain and Mexico), Italian, Portuguese (Brazil), Russian, Korean, Chinese (simplified and traditional).
- Honest note: these translations were made with AI and have not been checked by native speakers yet. If something reads oddly or makes no sense, please let me know (CurseForge comments or Discord). Every correction helps.
- German: neutral wording throughout, no more personal address.

## 1.0.0 (2026-12-02)
- First release.
