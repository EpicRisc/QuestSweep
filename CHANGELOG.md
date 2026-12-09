# Changelog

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
