# Bag Notebook

A small, light WoW addon: a floating button opens a window with two tabs.

- **Notes**: as many notes as you like (up to 500). Saved on every key, searchable,
  shift-click an item link to put it in a note. An empty new note is not kept.
  **Remind** on a note: a timer (in N minutes) or a time of day (24 h); when it is due a
  popup offers Open note / +5 min / Dismiss, with a sound and a message.
- **Bag list**: the items you always want with you, each with how many you need
  (`have / need`, red when short). Add items by dragging them from your bags (onto the
  list or onto the floating button), with **From bags** (click what you carry), by
  shift-clicking a link while the tab is open, or by typing a name or item ID.
- **Lists (profiles)**: keep several bag lists (Raid, Fishing, PvP...). Each is **Active**
  (counted, warns you), **Quiet** (counted, never warns) or **Off** (ignored).
- **Share**: send a list to party, raid, guild or a player as clickable item links; players
  with Bag Notebook get an offer to import it as a new list.

## Alerts

When something on the list is missing (you have fewer than you need), it warns you:
on login, entering a dungeon or raid, on a ready check, and when an item runs out or
gets low (for example your last potion). During combat that last one waits until the
fight ends. Each alert can use the middle of the screen, chat (with item links) and a
sound. The button's ring turns red and glows, with a badge showing how many items are missing;
hover it (no click) for a panel that lists them. Every alert has
its own switch under the gear (Settings).

Only the bags count, unless you turn on **Count items in my bank too**. The list is
per character, notes are shared by all characters on the account.

## Buttons and commands

There are two buttons, each can be hidden in Settings: the **floating button** (put it
anywhere) and the **minimap button** (on the minimap's edge). Both turn red when something
is missing and show the hover panel.
Click: open / close. Right-click: settings. Drag: move (lock them in Settings).
The game's addon menu works too, if your client has it.

`/bnote` open or close, `/bnote notes`, `/bnote bag`, `/bnote check`,
`/bnote button` (show/hide the floating button), `/bnote minimap`, `/bnote lock`, `/bnote unlock`,
`/bnote reset` (button and window back in the middle), `/bnote reminders`, `/bnote errors`.

## Files

`BagNotebook.toc`, `Core.lua` (data, counting, alerts, commands), `UI.lua` (button,
window). Saved data: `WTF/Account/<account>/SavedVariables/BagNotebook.lua`
(`BagNotebookDB`). Broken or hand-edited saved data is repaired on load.

## Tests

`lua5.1 tests/run.lua` runs every feature on a fake client (`tests/mock.lua`), once
with the current API and, with `LEGACY=true` set first, with the older one.
