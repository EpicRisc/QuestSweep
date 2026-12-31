<img src="media/icon.png" width="96" align="right" alt="QuestSweep">

# QuestSweep (DaylightUI Plugin)

Clears your bags of quest items, with a plan that is always up to date. For **WoW: Forever**, as a plugin for **Daylight UI**.

![The plan: what to delete, decide, start, hand in, bank and sell](docs/screenshots/plan.jpg)

QuestSweep looks at every quest item in your bags and your bank and tells you what to do with it:

| Advice | When |
| --- | --- |
| **Hand in** | The quest is complete. |
| **Start quest / Take quest** | The item starts a quest, or a quest you can take asks for it. |
| **In progress** | A quest in your log still needs it. |
| **Bank** | You need it later (a higher level, a profession rank, more reputation, a later quest in the chain, the rest of a Darkmoon deck, the next Darkmoon Faire or holiday), or QuestSweep doesn't know it. |
| **Sell** | Other players buy it (auction house) or a merchant pays for it. |
| **Check / Can go** | Grey quests, things you are past, items you can still use after their quest, and quests only the quest data calls closed: QuestSweep suggests, you decide. |
| **Delete** | The quest is done or closed to you. |

Ordinary items stay ordinary: junkboxes and the like count only while a quest still needs them (for a repeatable quest: while it is in your log), never as "can go" or as extra copies. Cloth, herbs and potions keep their own bag category; two options change that. Class reagents such as Soul Shards, candles and powders always stay where they are and show up only while a quest in your log asks for them.

Then it turns that into a plan, in order: delete, decide, start quests, route, bank, sell. The route runs past every quest giver, the bank and the auction house, with Shortest Path Forever or TomTom. A quest is handed in on the way only when your bags and bank hold enough items for it; a quest that several NPCs offer is planned once, at the nearest one. Darkmoon Faire quests are planned only while the faire is in town, in Elwynn Forest or Mulgore, and holiday quests only around their holiday. The bank stop fetches only as many items as the quests ask for.

The plan always shows your bags as they are now. It changes with every item you loot, use or move, so there is nothing to start or reset. A bar at the top splits your quest-item slots by what to do with them; hover it for the numbers.

![The route: bank, auction house, then every quest giver, nearest first](docs/screenshots/route.jpg)

Every item, with the reason behind the advice. Items other players buy are sold, never deleted:

![All items: a page of the Green Hills of Stranglethorn, to sell at the auction house](docs/screenshots/items.jpg)

Every item has a Wowhead link (WoW Forever database, in your game's language). For an item no known quest uses, QuestSweep points to it: Wowhead may know what it is for.

In Daylight UI's bags, the Categories view sorts quest items by what to do with them:

![Bag categories: hand in, start or take, in progress, for the bank, sell, check, can go](docs/screenshots/bags.jpg)

## Safe by design

- **Nothing is deleted on its own.** Every deletion is a click of yours, with a confirmation. The game allows one item per click. If the advice changes while the dialog is open, the item stays.
- **Unknown items are never deleted.** WoW: Forever adds quests the quest database may not have yet. An item no known quest uses goes to the bank.
- **Nothing that is worth money is deleted.** It goes to the auction house or a merchant.
- **Keys stay your call.** They may still open doors after their quest.
- **So do items you can still use.** An item with a Use effect is never planned for deletion just because its quest is done.
- **Every deletion is on record.** The deletion log shows what went, when and why.

## In Daylight UI

- Bag categories for the Categories view: Quest: hand in, start, in progress, for the bank, sell, check, can go. Or just one: Quest: can go.
- Marks on bag slots: automatic by default (a small dot in the Grid view only), or subtle, full or off.
- Item tooltip lines, a quest menu entry, a data text and a bank helper.

## Data gaps

QuestSweep can only act on what its quest data knows. When the game shows more, such as an unknown quest item or the count of a repeatable quest, the bottom of the window says "Data gaps" with a number. A click there, or `/qs gaps`, gives you a short text to copy. Post it in the QuestSweep thread on the Daylight UI Discord or [as an issue](https://github.com/EpicRisc/QuestSweep/issues/new?template=data-gaps.yml). It holds item and quest numbers, the version and the language: no names, no realm. Nothing is ever sent by itself.

## Requirements

- [Daylight UI](https://www.curseforge.com/wow/addons/daylightui) (plugin API 1.18 or newer; Daylight UI Bags comes with it)
- [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) (the Forever build)

The CurseForge app installs both with QuestSweep. If you install by hand, get them first: without them the game doesn't load QuestSweep.

Optional: Shortest Path Forever or TomTom (for routes), Questie, Syndicator.

## Use

- `/qs` or `/questsweep`: open or close the window
- `/qs items`: the item list
- `/qs route`: start the route
- `/qs log`: what was deleted, when and why
- `/qs gaps`: what the quest data doesn't know, as a text to copy
- `/qs reset`: forget your choices (keep / bank / sell / delete)

A key binding is in the game's key bindings. Settings: Daylight UI options, QuestSweep.

Languages: English, German, French, Spanish, Italian, Portuguese (Brazil), Russian, Korean, Chinese (simplified and traditional). All but English and German were translated with AI and not yet checked by native speakers: if something reads oddly, please open an issue or leave a comment.

What changed in each version: [CHANGELOG.md](CHANGELOG.md).

## Deutsch

QuestSweep räumt die Taschen von Questgegenständen frei: was abgegeben, gestartet, eingelagert, verkauft oder gelöscht werden kann, mit Route zu jedem Quest-NPC. Der Plan zeigt immer den aktuellen Stand. Gelöscht wird nur per Klick. Unbekannte Gegenstände und alles, was Geld bringt, schlägt QuestSweep nie zum Löschen vor. Was sich nach der Quest noch benutzen lässt, kommt in die Bank oder zur Prüfung. Gewöhnliche Gegenstände zählen nur, solange eine Quest sie braucht. Klassen-Reagenzien wie Seelensplitter bleiben, wo sie sind, und zählen nur, solange eine Quest im Log sie braucht. Abgeben plant die Route nur, wenn genug Gegenstände da sind. Quests vom Dunkelmond-Jahrmarkt plant sie nur, solange er da ist, Feiertags-Quests nur rund um ihren Feiertag. Fehlt für eine Quest der Berufsrang, kommt der Gegenstand in die Bank. Ein Löschprotokoll zeigt, was wann und warum gelöscht wurde (`/qs log`). Aus der Bank holt QuestSweep nur so viel, wie die Quests brauchen. In den Taschen gibt es auf Wunsch nur eine Kategorie: „Quest: kann weg“. Befehl: `/qs`.
