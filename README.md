# Bag Notebook

A small World of Warcraft addon with two things in one window: **notes**, and a
**packing list** of the items you always want in your bags. When something on the
list is missing, the button turns red and the addon tells you, before you need it.

One download for every current game: Retail, Mists of Pandaria Classic,
Titan Reforged, Burning Crusade Anniversary, World of Warcraft: Forever and
Classic Era.

## What it does

**Notes**
- Write as many notes as you like (up to 500). They save as you type.
- Search all notes by any word.
- Shift-click an item link while writing to put it in the note.
- Timer or reminder on a note: in N minutes, or at a time of day (24 h). When it is
  due you get a popup (Open note / +5 min / Dismiss), a sound and a message. If it
  fell due while you were offline, it shows when you log in, marked "missed".
- Notes are shared by all characters on the account.

**Bag list**
- Add items by dragging them from your bags (onto the list or the button), with
  **From bags** (click what you carry), by shift-clicking a link, or by typing the
  name or item ID.
- Set how many you need with - and + (shift-click: 10 at a time).
- Each row shows `have / need`, red when you are short.
- **Early warning (orange):** click the count (or right-click the row) and set an
  amount, for example 100 arrows. At that many or fewer the row turns orange and an
  orange counter shows next to the red one on the buttons. Silent by default: no
  sound, no message, no effect (chat and a soft click can be turned on in Settings).
- Bag lists are per character.

**Lists (profiles)**
- Keep several lists, for example Raid, Fishing, PvP (up to 20 per character).
- Each list is **Active** (counted, warns you), **Quiet** (counted, never warns) or
  **Off** (ignored). Click the state button to change it.
- An item on two active lists counts once, with the bigger amount.

**Warnings**
- When something is missing: on login, entering a dungeon or raid, on a ready check,
  and when an item drops under the amount you need (for example your last potion).
- That warning waits until combat ends. No warnings on loading screens.
- Each warning can use the middle of the screen, chat (with item links) and a sound.
  Every one has its own switch in Settings.
- Only the bags count, unless you turn on **Count items in my bank too**.

**Buttons**
- A floating button you can put anywhere, and a minimap button. Either can be hidden.
- The ring turns red and pulses while something is missing, with a badge showing how
  many items.
- Hover a button (no click) to see what is missing and the next reminder.
- Click: open or close. Right-click: settings. Drag: move.

**Sharing**
- Send a list to party, raid, guild or one player (type the name or use your target).
- Everyone sees the items as links they can click.
- Players who also use Bag Notebook are asked whether to add it to their lists.
  Both parts can be turned off in the Share panel.

## Commands

| Command | What it does |
| --- | --- |
| `/bnote` | open or close the window |
| `/bnote notes`, `/bnote bag` | open a tab |
| `/bnote check` | list what is missing, in chat |
| `/bnote button` | show or hide the floating button |
| `/bnote minimap` | show or hide the minimap button |
| `/bnote lock`, `/bnote unlock` | lock or unlock both buttons |
| `/bnote reset` | put the buttons and the window back in place |
| `/bnote reminders` | list the reminders that are set |
| `/bnote errors` | show caught errors (for bug reports) |

`/bagnotebook` works too.

## Install

Copy the `BagNotebook` folder into `Interface/AddOns` of your game folder
(`_retail_`, `_classic_`, `_classic_era_`, `_anniversary_` or `_forever_`), then
restart the game or type `/reload`.

## Saved data

`WTF/Account/<account>/SavedVariables/BagNotebook.lua` (`BagNotebookDB`).
Broken or hand-edited data is repaired on load. Lists from versions before 1.2.0
become the list "Default".

## Project layout

| Path | Contents |
| --- | --- |
| `BagNotebook.toc` | addon manifest (one file for every game version) |
| `Core.lua` | saved data, item counting, warnings, reminders, sharing, commands |
| `UI.lua` | window, buttons, hover panel, popups |
| `tests/` | the test suite on a fake game client |
| `docs/CURSEFORGE.md` | the CurseForge page text |
| `.pkgmeta` | packaging: what goes in the release zip |

## Tests

```
lua5.1 tests/run.lua
```

Runs every feature on a fake client (`tests/mock.lua`). Run it a second time with
`LEGACY=true` set first to test the older game API (no `C_Timer`, `C_Container`,
`C_Item`).

## License

MIT, see `LICENSE`.
