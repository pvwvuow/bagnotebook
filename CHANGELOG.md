# Changelog

## 1.4.1
- Fix: Blizzard could block action-bar / protected actions and blame Bag
  Notebook (ADDON_ACTION_BLOCKED) after clicking around. The addon no longer
  writes into Blizzard's StaticPopupDialogs or UISpecialFrames tables, no
  longer rebinds SlashCmdList, and no longer touches StackSplitFrame,
  RaidWarningFrame or UIErrorsFrame: confirmations and centre messages now
  use the addon's own frames. On the Forever client those Blizzard tables are
  read in the secure Escape/popup dispatch, so addon-written entries tainted
  that path. Reload the UI after updating.

## 1.4.0
- Early warning (orange) per item: click the count in the Bag list (or right-click
  the row) and set an amount. At that many or fewer the row is orange and an orange
  counter shows next to the red one on both buttons. The hover panel lists these
  items in orange after the missing ones.
- Quiet by default: no sound, no chat line, no ring effect. Settings > Getting low:
  orange counter (on), chat line (off), soft click (off). Said once per item, not on
  every bag change. Quiet lists never add to the orange counter.
- Shared lists carry the early warning (older versions still read them).
- Settings scroll with the mouse wheel.

## 1.3.1
- Loads in every current game: Retail 12.1.5, Mists of Pandaria Classic 5.5.4,
  Titan Reforged 3.80.2, Burning Crusade Anniversary 2.5.6, Forever 1.60.1 and
  Classic Era 1.15.9 (one TOC with all interface numbers).
- Fix: a red square showed behind the button while something was missing. Now only
  the round ring turns red (and pulses). The badge is a round dot.
- Sharing says so when the game blocks addon chat (boss fights, timed runs on Retail)
  instead of failing silently.
- Repo: README, CurseForge page text (docs/CURSEFORGE.md), .pkgmeta, MIT license.

## 1.3.0
- Minimap button (as well as the floating one): same red ring, badge and hover panel; drag it
  around the minimap's edge (round or square minimap). Settings: Show the minimap button,
  `/bnote minimap`. Lock now locks both buttons.
- Fix: deleting a list from the confirm popup always deletes the list it asked about.
- Fix: the two share options redraw at once when clicked.
- Fix: Party / Raid / Guild share buttons follow the group and guild while the panel is open.
- The version moved to the gear's tooltip (room for the new setting).

## 1.2.0
- Lists (profiles): as many bag lists as you need (up to 20 per character), each Active
  (counted, warns you), Quiet (counted, never warns: no alerts, no red ring) or Off (ignored).
  The same item on two active lists counts once, with the bigger amount.
- Share a list to party, raid, guild or a player (whisper, or your target): item links anyone
  can click, plus data another Bag Notebook can import as a new list (it asks first).
- Lists saved by 1.0/1.1 become the list "Default".

## 1.1.0
- Floating button: the ring turns red with a soft glow while something is missing.
- Hover the button (no click): a panel lists what is missing, have / need, and the next reminder.
- Notes: timer (in N minutes, presets 5m/15m/30m/1h) or reminder at a time (24 h, your clock).
  Countdown in the note list and the editor; when due: popup (Open note / +5 min / Dismiss),
  middle-of-screen message, chat and a sound. Fires after login if it fell due while you were
  offline (marked "missed"). `/bnote reminders` lists them.

## 1.0.0
- First version: floating button, Notes tab, Bag list tab, From bags picker, alerts
  (login, dungeon/raid, ready check, running low, wait for combat), settings, `/bnote`.
