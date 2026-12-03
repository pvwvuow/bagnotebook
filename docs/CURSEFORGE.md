<!-- Images live on CurseForge (uploaded through the description editor, which only takes images narrower than 850 px). -->
<!-- Everything below this line is the description exactly as it is saved on CurseForge (Markdown mode). -->

![Bag Notebook](https://media.forgecdn.net/attachments/description/1841884/description_c31124be-faef-4f2d-99ea-2c972f067d63.png)

**Bag Notebook** is notes and a packing list in one small window. Put the items you always want with you on the list (hearthstone, potions, reagents, a fishing pole) and it tells you when one is missing, before you need it.

## How it works

![List the items you always carry, set how many you need, and get told when one is missing](https://media.forgecdn.net/attachments/description/1841884/description_1e951925-4d3b-48bf-8547-c5fdbc1bbffd.png)

## Features

*   **A packing list for your bags.** Drag items in, pick them with **From bags**, shift-click a link, or type the name or item ID.
*   **Have / need on every row.** Set how many you need with - and + (shift-click for 10 at a time).
*   **Early warning.** Pick an amount per item, for example 100 arrows, and the row turns orange before you run out.
*   **Several lists.** Raid, Dungeon, Fishing, PvP: up to 20 per character, each Active, Quiet or Off.
*   **Warnings when they matter.** On login, entering a dungeon or raid, on a ready check, and when an item drops under what you need.
*   **Two buttons.** A floating button and a minimap button. Hover either one to see what is missing.
*   **Notes with reminders.** Up to 500 notes, saved as you type, searchable, with timers.
*   **Sharing.** Send a list to party, raid, guild or one player.
*   **One download for every client.** Retail, Mists Classic, Titan Reforged, TBC Anniversary, Classic Era and WoW Forever.

## Green, orange, red

Each row shows what you have and what you need. Green is packed, red is short. For an early warning, click the count (or right-click the row) and set an amount: at that many or fewer the row turns orange.

![Green: packed. Orange: getting low. Red: missing](https://media.forgecdn.net/attachments/description/1841884/description_12a7023a-c9ca-4734-a248-2aa7eea421c3.png)

The orange warning is silent by default: no sound and no message. You can turn on a chat line or a soft click in the settings.

## Warnings

![When Bag Notebook warns you, and the hover panel on the button](https://media.forgecdn.net/attachments/description/1841884/description_73cfdee1-a4be-4fdb-a1bb-cd77cf339a3e.png)

*   When an item runs short in a fight, the warning waits until combat ends. Nothing shows on loading screens.
*   Each warning can use the middle of the screen, chat (with item links) and a sound, and each has its own switch.
*   Only your bags count, unless you turn on **Count items in my bank too**.
*   The ring on the button turns red and pulses while something is missing, with a badge showing how many items. An orange badge counts items getting low.

## Lists

![Active: counted, warns you. Quiet: counted, never warns. Off: ignored](https://media.forgecdn.net/attachments/description/1841884/description_9c9c6144-af64-4915-9970-a8e84f31b210.png)

*   Keep up to 20 lists per character, for example Raid, Fishing and PvP.
*   Click the state button on a list to switch between Active, Quiet and Off.
*   An item on two active lists counts once, with the bigger amount.
*   Bag lists are per character.

## Notes

*   Up to 500 notes, saved as you type and shared by all characters on the account.
*   Search all notes by any word.
*   Shift-click an item link while writing to put it in the note.
*   Set a timer (in N minutes) or a reminder at a time of day. When it is due you get a popup with **Open note**, **+5 min** and **Dismiss**.
*   A reminder that fell due while you were offline shows when you log in, marked "missed".

## Sharing

*   Send a list to party, raid, guild or one player (type the name or use your target).
*   Everyone sees the items as links they can click.
*   Players who also use Bag Notebook are asked whether to add it to their lists.

## Getting started

1.  Install and log in. Click the floating button or the minimap button, or type `/bnote`.
2.  Open the **Bag list** tab and add the items you always carry.
3.  Set how many of each you need. That is all: the button turns red when something is missing.

## Supported clients

| Client | Version |
| --- | --- |
| Retail (Midnight) | 12.1.5 |
| Mists of Pandaria Classic | 5.5.4 |
| Titan Reforged | 3.80.2 |
| Burning Crusade Anniversary | 2.5.6 |
| Classic Era | 1.15.9 |
| WoW Forever | 1.60.1 |

## Commands

| Command | What it does |
| --- | --- |
| `/bnote` | open or close the window |
| `/bnote notes` | open the Notes tab |
| `/bnote bag` | open the Bag list tab |
| `/bnote check` | list what is missing, in chat |
| `/bnote button` | show or hide the floating button |
| `/bnote minimap` | show or hide the minimap button |
| `/bnote lock` | lock both buttons in place (`/bnote unlock` frees them) |
| `/bnote reset` | put the buttons and the window back in place |
| `/bnote reminders` | list the reminders that are set |
| `/bnote errors` | show caught errors, for bug reports |

`/bagnotebook` works too.

## Good to know

*   Everything is saved in `BagNotebookDB`. Notes are account-wide, bag lists are per character.
*   Broken or hand-edited saved data is repaired on load.
*   The game blocks addon chat in some places (boss fights and timed runs on Retail). Sharing says so instead of failing silently.

## Feedback

Found a bug? Type `/bnote errors` and include what it shows. Open an issue on [GitHub](https://github.com/pvwvuow/bagnotebook/issues) or leave a comment, and say which game version you play. The addon is open source (MIT).
