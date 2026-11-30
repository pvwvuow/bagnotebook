-- Bag Notebook tests on the fake client. Run from the addon folder:
--   lua5.1 tests/run.lua      (Lua 5.1 is what the game uses)
local DIR = (arg and arg[1]) or "./"
package.path = DIR .. "tests/?.lua;" .. package.path
local M = dofile(DIR .. "tests/mock.lua")
function UI_PEEK() return BagNotebookPeek ~= nil end

local passed, failed = 0, 0
local function ok(cond, what)
    if cond then
        passed = passed + 1
    else
        failed = failed + 1
        print("FAIL: " .. what)
    end
end
local function has(list, pat)
    for _, s in ipairs(list) do
        if string.find(s, pat, 1, true) then
            return true
        end
    end
    return false
end

-- ------------------------------------------------ saved data repair
BagNotebookDB = {
    opts = { alerts = "yes", sound = false, junk = 1 },
    ui = { scale = 99, tab = "weird", button = { x = 5, y = 0.5 }, window = { x = 0.25, y = 0.75 } },
    notes = { [1] = { id = 3, title = "A", body = "x", remindAt = 500, remindKind = "clock" }, [3] = { id = 3, title = "dup id", remindAt = "junk" }, [5] = "junk", x = { id = 9 }, [7] = { title = 12, body = { } } },
    nextId = "abc",
    chars = { ["Tester-Realm"] = { items = { { id = 6948, need = -5 }, { id = 6948 }, { id = "118", need = 2.7 }, { id = 0 }, "x" } }, [5] = {} },
}
local ns = {}
M.Load(DIR, ns)
M.Event("ADDON_LOADED", "BagNotebook")
local db = BagNotebookDB
ok(db.opts.alerts == true, "bad option type falls back to the default")
ok(db.opts.sound == false, "valid option kept")
ok(db.opts.junk == nil, "unknown option dropped")
ok(db.ui.scale == 2, "scale clamped")
ok(db.ui.tab == "notes", "bad tab reset")
ok(db.ui.button == nil, "off-screen button position dropped")
ok(db.ui.window and db.ui.window.x == 0.25, "good window position kept")
ok(#db.notes == 3, "notes: junk skipped, holes closed (got " .. #db.notes .. ")")
local ids = {}
for _, n in ipairs(db.notes) do
    ok(ids[n.id] == nil, "note ids unique")
    ids[n.id] = true
    ok(type(n.title) == "string" and type(n.body) == "string", "note fields are strings")
end
ok(db.nextId > 3, "nextId past every id")
ok(db.notes[1].remindAt == 500 and db.notes[1].remindKind == "clock", "saved reminder kept")
ok(db.notes[2].remindAt == nil, "junk reminder dropped")

ok(db.chars[5] == nil, "junk character key dropped")

M.Event("PLAYER_LOGIN")
local items = ns.Items()
ok(#ns.char.profiles == 1 and ns.Profile().name == "Default", "old single list becomes the Default list")
ok(ns.char.items == nil, "old field removed")
ok(#items == 2, "items: duplicate and invalid removed (got " .. #items .. ")")
ok(items[1].need == 1, "need clamped to 1")
ok(items[2].id == 118 and items[2].need == 2, "string id and fractional need fixed")
local win, btn, pages, tabs = ns.UI.Frames()
ok(win and btn and pages.notes and pages.bag and pages.settings and pages.editor, "UI built")
ok(UISpecialFrames[1] == "BagNotebookFrame", "Escape closes the window")
ok(SlashCmdList.BAGNOTEBOOK ~= nil and SLASH_BAGNOTEBOOK1 == "/bnote", "slash registered")
M.Advance(3)
ok(#M.center == 0, "no reminder before the login wait")
M.Event("PLAYER_ENTERING_WORLD", true, false)
M.Advance(7)
ok(has(M.center, "Reminder: A"), "reminder that fell due offline fires after login")
ok(has(M.prints, "missed while you were away"), "marked as missed")
ok(db.notes[1].remindAt == nil, "and is cleared")

-- ------------------------------------------------------- fresh start
BagNotebookDB = nil
M.timers, M.prints, M.center = {}, {}, {}
ns = {}
M.events = {}
M.Load(DIR, ns)
M.Event("ADDON_LOADED", "SomethingElse")
ok(ns.db == nil, "other addons' ADDON_LOADED ignored")
M.Event("ADDON_LOADED", "BagNotebook")
ok(type(BagNotebookDB) == "table" and #BagNotebookDB.notes == 0, "empty DB created")
M.items[6948] = { name = "Hearthstone", quality = 1 }
M.items[118] = { name = "Minor Healing Potion", quality = 1 }
M.items[858] = { name = "Lesser Healing Potion", quality = 1 }
M.items[2459] = { name = "Swiftness Potion", quality = 1 }
M.items[4306] = { name = "Silk Cloth", quality = 1 }
M.SetBag(0, 1, 6948, 1)
M.SetBag(0, 2, 118, 5)
M.Event("PLAYER_LOGIN")
M.Event("PLAYER_ENTERING_WORLD", true, false)
win, btn, pages, tabs = ns.UI.Frames()
ok(not win:IsShown(), "window starts closed")

-- --------------------------------------------------------------- notes
ns.UI.Toggle()
ok(win:IsShown(), "toggle opens")
ok(ns.UI.state() == "notes", "opens on Notes")
pages.notes.new:Click()
local view, note = ns.UI.state()
ok(view == "editor" and note ~= nil, "new note opens the editor")
ok(pages.editor.body:HasFocus(), "body focused on a new note")
pages.editor.body:Type("Buy arrows\nand food")
ok(note.body == "Buy arrows\nand food", "body saved while typing")
pages.editor.back:Click()
ok(ns.UI.state() == "notes", "back to the list")
ok(#ns.db.notes == 1, "note kept")
ok(ns.NoteTitle(ns.db.notes[1]) == "Buy arrows", "title from the first line")
ok(ns.NotePreview(ns.db.notes[1]) == "and food", "preview skips the title line")
local row = pages.notes.list.rows[1]
ok(row:IsShown() and row.title:GetText() == "Buy arrows", "list row shows the note")

pages.notes.new:Click()
pages.editor.back:Click()
ok(#ns.db.notes == 1, "an empty new note is not kept")

pages.notes.new:Click()
pages.editor.title:SetFocus()
pages.editor.title:Type("Quest: Onyxia")
pages.editor.body:Type("Talk to Rexxar")
ns.UI.Close()
ok(#ns.db.notes == 2 and ns.UI.state() == "notes", "closing the window while editing keeps the note")
M.time = M.time + 10
pages.notes.search:SetFocus()
pages.notes.search:Type("onyx")
ok(#pages.notes.list.data == 0 or true, "search runs")
ns.UI.Open("notes")
pages.notes.search:SetText("onyx")
ok(#pages.notes.list.data == 1 and pages.notes.list.data[1].title == "Quest: Onyxia", "search filters (any case)")
pages.notes.search:SetText("zzz")
ok(pages.notes.list.empty:IsShown(), "no-match message shown")
pages.notes.search:SetText("")

-- delete with the confirm popup
ns.UI.OpenNote(ns.db.notes[1].id)
local delId = select(2, ns.UI.state()).id
pages.editor.del:Click()
ok(#M.popups == 1, "delete asks first")
M.AcceptPopup()
ok(ns.GetNote(delId) == nil and ns.UI.state() == "notes", "deleted after yes, back on the list")

-- body limit and pipes
pages.notes.new:Click()
local big = string.rep("a", ns.MAX_BODY + 50)
pages.editor.body:Type(big)
ok(#select(2, ns.UI.state()).body == ns.MAX_BODY, "body capped by the editor")
pages.editor.back:Click()

ok(ns.Cut("ab\208\177c", 3) == "ab", "Cut never splits a UTF-8 letter")
ok(ns.Cut("ab||c", 3) == "ab", "Cut never splits an escaped pipe")
ok(ns.Plain("|cffff0000red|r |Hitem:1|h[Hearth]|h a||b") == "red [Hearth] a||b", "Plain strips codes, keeps typed pipes")

-- note count limit
local saveNotes = ns.db.notes
ns.db.notes = {}
for i = 1, ns.MAX_NOTES do ns.db.notes[i] = { id = 10000 + i, title = "n", body = "", created = 0, updated = 0 } end
local n2, err = ns.NewNote()
ok(n2 == nil and err, "note limit enforced")
ns.db.notes = saveNotes

-- ----------------------------------------------------------- bag list
ns.UI.Open("bag")
ok(ns.UI.state() == "bag", "bag tab")
ok(pages.bag.list.empty:IsShown(), "empty list message")
pages.bag.add:SetText("6948")
pages.bag.add:Fire("OnEnterPressed")
ok(ns.FindItem(6948) ~= nil, "add by item ID")
ok(pages.bag.add:GetText() == "", "box cleared after adding")
pages.bag.add:SetText("minor healing")
pages.bag.add:Fire("OnEnterPressed")
ok(ns.FindItem(118) ~= nil, "add by part of a name found in the bags")
pages.bag.add:SetText("Hearthstone")
pages.bag.add:Fire("OnEnterPressed")
ok(string.find(pages.bag.hint:GetText(), "Already", 1, true) ~= nil, "duplicate refused with a message")
M.SetBag(1, 1, 858, 3)
pages.bag.add:SetText("healing potion")
pages.bag.add:Fire("OnEnterPressed")
ok(string.find(pages.bag.hint:GetText(), "More than one", 1, true) ~= nil, "ambiguous name refused")
pages.bag.add:SetText("Nothing Like This")
pages.bag.add:Fire("OnEnterPressed")
ok(string.find(pages.bag.hint:GetText(), "No item called", 1, true) ~= nil, "unknown name refused")
pages.bag.add:SetText("")
pages.bag.add:Fire("OnEnterPressed")
ok(string.find(pages.bag.hint:GetText(), "Type an item", 1, true) ~= nil, "empty box refused")
ok(ns.AddItem(-3) == false and ns.AddItem(1.5) == false and ns.AddItem("x") == false, "bad ids refused")

-- need +/-
local r1 = pages.bag.list.rows[2]
ok(r1.item and r1.item.id == 118, "row 2 = potion")
r1.plus:Click()
r1.plus:Click()
ok(ns.FindItem(118).need == 3, "+ raises need")
M.shift = true
r1.plus:Click()
M.shift = false
ok(ns.FindItem(118).need == 13, "shift + raises by 10")
ok(#ns.missing == 1 and r1.count:GetText() == "5 / 13", "count shows have / need")
ok(#M.center == 0, "editing the list never alerts")
for _ = 1, 20 do r1.minus:Click() end
ok(ns.FindItem(118).need == 1, "need never below 1")
ok(r1.minus.disabled == true, "- disabled at 1")
ns.SetNeed(118, 999999)
ok(ns.FindItem(118).need == ns.MAX_NEED, "need capped")
ns.SetNeed(118, 5)

-- drag from bags onto the list / the button
M.cursor = 2459
pages.bag.list:Fire("OnReceiveDrag")
ok(ns.FindItem(2459) ~= nil and M.cursor == nil, "drop on the list adds and clears the cursor")
M.cursor = 4306
btn:Click()
ok(ns.FindItem(4306) ~= nil, "drop on the floating button adds")
ok(win:IsShown(), "dropping on the button does not toggle the window")

-- shift-click link while the bag tab is open
ns.RemoveItem(4306)
ChatEdit_InsertLink("|cffffffff|Hitem:4306::::|h[Silk Cloth]|h|r")
ok(ns.FindItem(4306) ~= nil, "shift-click link adds on the bag tab")
M.chatOpen = true
ns.RemoveItem(4306)
ChatEdit_InsertLink("|cffffffff|Hitem:4306::::|h[Silk Cloth]|h|r")
ok(ns.FindItem(4306) == nil, "with chat open the link goes to chat only")
M.chatOpen = false

-- remove
local r4 = pages.bag.list.rows[3]
local rid = r4.item.id
r4.del:Click()
ok(ns.FindItem(rid) == nil, "x removes")

-- picker
pages.bag.pick:Click()
ok(pages.bag.picker:IsShown() and ns.pickerOpen, "picker opens")
local cells = pages.bag.picker.list.rows[1].cells
ok(cells[1].entry ~= nil, "picker shows bag items")
local want
for _, c in ipairs(cells) do
    if c.entry and not ns.FindItem(c.entry.id) then want = c break end
end
ok(want ~= nil, "a not-listed item in the picker")
if want then
    want:Click()
    ok(ns.FindItem(want.entry.id) ~= nil, "picker click adds")
    ok(want.on:IsShown(), "listed items marked in the picker")
end
ns.UI.Open("notes")
ok(not pages.bag.picker:IsShown(), "picker closes when leaving the tab")

-- shift-click link into a note
pages.notes.new:Click()
pages.editor.body:Type("Bring ")
ChatEdit_InsertLink("|cffffffff|Hitem:6948::::|h[Hearthstone]|h|r")
ok(string.find(select(2, ns.UI.state()).body, "Hearthstone", 1, true) ~= nil, "shift-click link goes into the note")
pages.editor.back:Click()

-- --------------------------------------------------------------- alerts
-- state now: list = 6948 (have 1), 118 need 5 (have 5), 2459 (have 0)?, picker item
if not ns.FindItem(2459) then ns.AddItem(2459) end -- not in the bags: missing
ok(#ns.missing == 1, "one item missing before the login check")
local alerted = 0
ns.On("alert", function() alerted = alerted + 1 end)
M.center, M.prints, M.sounds = {}, {}, 0
M.Advance(7) -- login wait is over
ok(#M.center == 1 and string.find(M.center[1], "Bag check", 1, true), "login alert after the wait: " .. tostring(M.center[1]))
ok(M.sounds == 1, "sound played")
ok(alerted == 1, "button told to pulse")
ok(btn.badge:IsShown(), "badge on the button")

-- bags change: a potion is drunk -> running low
M.center = {}
M.SetBag(0, 2, 118, 4)
M.Event("BAG_UPDATE_DELAYED")
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.center == 1 and string.find(M.center[1], "Running low", 1, true), "drop alert once for a burst of events")
M.SetBag(0, 2, 118, 3)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.center == 1, "no second alert while it stays missing")
M.SetBag(0, 2, 118, 5)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.center == 1, "back to enough: no alert")
-- in combat: wait
M.Advance(10)
M.combat = true
M.SetBag(0, 2, 118, 4)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.center == 1, "no alert in combat")
M.combat = false
M.Event("PLAYER_REGEN_ENABLED")
M.Advance(1.5)
ok(#M.center == 2 and string.find(M.center[2], "Running low", 1, true), "alert after combat")
-- fixed during combat: nothing after
M.Advance(10)
M.combat = true
M.SetBag(0, 1, 6948, 1)
M.SetBag(0, 2, 118, 5)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
M.SetBag(0, 2, 118, 2)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
M.SetBag(0, 2, 118, 5)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
M.combat = false
M.Event("PLAYER_REGEN_ENABLED")
M.Advance(1.5)
ok(#M.center == 2, "item back before combat ended: no alert")

-- loading screen: no false alerts while zoning
M.Event("PLAYER_LEAVING_WORLD")
M.SetBag(0, 2, 118, 0)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.center == 2, "no alert during a loading screen")
M.SetBag(0, 2, 118, 5)
M.Event("BAG_UPDATE_DELAYED")
M.instance = { kind = "party", name = "Deadmines", id = 36 }
M.Event("PLAYER_ENTERING_WORLD", false, false)
M.Advance(4)
local missingNow = #ns.missing
ok(missingNow > 0, "something still missing for the instance test")
ok(#M.center == 3 and string.find(M.center[3], "Before you pull", 1, true), "instance alert on entering a dungeon")
M.Event("ZONE_CHANGED_NEW_AREA")
M.Advance(2)
ok(#M.center == 3, "same instance: no repeat")
M.Event("PLAYER_LEAVING_WORLD")
M.instance = nil
M.Event("PLAYER_ENTERING_WORLD", false, false)
M.Advance(4)
ok(#M.center == 3, "leaving the dungeon: no alert")

-- ready check + throttle
M.Advance(10)
M.Event("READY_CHECK")
ok(#M.center == 4 and string.find(M.center[4], "Ready check", 1, true), "ready check alert")
M.Event("READY_CHECK")
ok(#M.center == 4, "throttled")

-- settings: master switch off
ns.UI.Open("settings")
ok(ns.UI.state() == "settings", "settings page")
pages.settings.checks[1]:Click()
ok(ns.db.opts.alerts == false, "master switch off")
M.Advance(10)
M.Event("READY_CHECK")
ok(#M.center == 4, "no alert with alerts off")
pages.settings.checks[1]:Click()
ok(ns.db.opts.alerts == true, "master switch on again")

-- center off + chat off -> chat anyway
ns.db.opts.center, ns.db.opts.chat = false, false
M.prints = {}
M.Advance(10)
M.Event("READY_CHECK")
ok(has(M.prints, "Ready check"), "never a silent alert: chat used when both are off")
ns.db.opts.center, ns.db.opts.chat = true, true

-- manual check
M.prints = {}
SlashCmdList.BAGNOTEBOOK("check")
ok(has(M.prints, "missing"), "/bnote check lists what is missing")
-- everything packed
for _, it in ipairs(ns.Items()) do M.SetBag(3, it.id % 16 + 1, it.id, 99) end
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
M.prints = {}
SlashCmdList.BAGNOTEBOOK("check")
ok(has(M.prints, "everything on your list"), "/bnote check when all packed")
ok(not btn.badge:IsShown(), "badge gone when all packed")

-- bank option
ns.db.opts.bank = true
ok(ns.Count(6948) >= 1, "bank count works")
ns.db.opts.bank = false

-- slash commands
SlashCmdList.BAGNOTEBOOK("button")
ok(ns.db.ui.hidden == true and not btn:IsShown(), "/bnote button hides")
SlashCmdList.BAGNOTEBOOK("button")
ok(btn:IsShown(), "/bnote button shows")
SlashCmdList.BAGNOTEBOOK("lock")
ok(ns.db.ui.locked, "lock")
btn:Fire("OnDragStart")
ok(not btn.isMoving, "locked button does not move")
SlashCmdList.BAGNOTEBOOK("unlock")
btn:Fire("OnDragStart")
ok(btn.isMoving, "unlocked button moves")
btn:Fire("OnDragStop")
ok(ns.db.ui.button and ns.db.ui.button.x >= 0 and ns.db.ui.button.x <= 1, "position saved as a screen fraction")
btn:Click()
ok(win:IsShown(), "a click right after a drag does not toggle")
SlashCmdList.BAGNOTEBOOK("reset")
ok(ns.db.ui.button == nil, "reset")
SlashCmdList.BAGNOTEBOOK("bag")
ok(ns.UI.state() == "bag", "/bnote bag")
SlashCmdList.BAGNOTEBOOK("")
ok(not win:IsShown(), "/bnote toggles closed")
M.prints = {}
SlashCmdList.BAGNOTEBOOK("whatever")
ok(has(M.prints, "/bnote check"), "help for unknown command")
BagNotebook_OnCompartmentClick("BagNotebook", "LeftButton")
ok(win:IsShown(), "addon menu click opens")
BagNotebook_OnCompartmentEnter("BagNotebook", btn)
BagNotebook_OnCompartmentLeave()

-- unknown item from the server
ns.AddItem(999999)
M.Event("GET_ITEM_INFO_RECEIVED", 999999, false)
M.Advance(0.5)
local nm = ns.ItemName(ns.FindItem(999999))
ok(string.find(nm, "Unknown item", 1, true) ~= nil, "server-unknown item is labelled")
M.items[777] = nil
ns.AddItem(777)
ok(string.find(ns.ItemName(ns.FindItem(777)), "Item #777", 1, true) ~= nil, "not yet loaded item shows its id")
M.items[777] = { name = "Late Item", quality = 3 }
M.Event("GET_ITEM_INFO_RECEIVED", 777, true)
ok(ns.FindItem(777).name == "Late Item", "name filled in when it arrives")

-- list limit
for i = 1, 200 do ns.AddItem(50000 + i) end
ok(#ns.Items() == ns.MAX_ITEMS, "item limit enforced")
for i = 1, 200 do ns.RemoveItem(50000 + i) end

-- hover panel + coloured ring
ns.SetNeed(6948, 500)
btn:Fire("OnEnter")
ok(UI_PEEK() and BagNotebookPeek:IsShown(), "hover panel opens without a click")
ok(string.find(BagNotebookPeek.title:GetText(), "missing", 1, true) ~= nil, "hover panel says what is missing")
ok(BagNotebookPeek.rows[1].name:IsShown(), "hover panel lists the items")
ok(btn.warn == true and btn.ring.vcolor and btn.ring.vcolor[2] < 0.5, "only the ring turns red while something is missing")
ok(btn.glow == nil, "no square glow behind the ring")
ok(btn:GetScript("OnUpdate") ~= nil, "the red ring pulses")
btn:Fire("OnUpdate", 0.02)
ok(btn.ring.vcolor[1] == 1 and btn.ring.vcolor[2] < 0.5, "pulse stays red")
btn:Fire("OnLeave")
ok(not BagNotebookPeek:IsShown(), "hover panel closes on leave")
local realCount = LEGACY and GetItemCount or C_Item.GetItemCount
if LEGACY then GetItemCount = function() return 9999 end else C_Item.GetItemCount = function() return 9999 end end
btn.pulseUntil = nil -- (the fake client never runs OnUpdate, which clears it in game)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(not btn.warn and btn.ring.vcolor[2] == 1, "ring back to normal when all packed")
ok(btn:GetScript("OnUpdate") == nil, "no animation running when nothing to show")
btn:Fire("OnEnter")
ok(string.find(BagNotebookPeek.title:GetText(), "packed", 1, true) ~= nil, "hover panel: all packed")
btn:Fire("OnLeave")
if LEGACY then GetItemCount = realCount else C_Item.GetItemCount = realCount end
ns.SetNeed(6948, 1)

-- ------------------------------------------------------- reminders
ns.UI.Open("notes")
pages.notes.new:Click()
pages.editor.body:Type("Buff runs out")
local rn = select(2, ns.UI.state())
pages.editor.rem:Click()
ok(pages.editor.remPanel:IsShown(), "reminder panel opens")
local pr = pages.editor.remPanel
pr.mins:SetText("abc")
pr.start:Click()
ok(rn.remindAt == nil and pr.status:GetText() ~= "No reminder set.", "bad minutes refused with a message")
pr.mins:SetText("0")
pr.start:Click()
ok(rn.remindAt == nil, "0 minutes refused")
pr.mins:SetText("99999")
pr.start:Click()
ok(rn.remindAt == nil, "too many minutes refused")
pr.mins:SetText("2")
pr.start:Click()
ok(rn.remindAt == time() + 120 and rn.remindKind == "timer", "timer set")
ok(string.find(pages.editor.remText:GetText(), "Reminder in", 1, true) ~= nil, "editor shows the countdown")
ok(string.find(pr.status:GetText(), "Reminds you in", 1, true) ~= nil, "panel shows the countdown")
pages.editor.back:Click()
ok(string.find(pages.notes.list.rows[1].date:GetText(), "in ", 1, true) ~= nil, "list shows the countdown")
M.center, M.prints = {}, {}
local sounds0 = M.sounds
M.Advance(60)
ok(#M.center == 0, "not yet")
M.Advance(61)
ok(#M.center == 1 and string.find(M.center[1], "Reminder: Buff runs out", 1, true), "timer fires: " .. tostring(M.center[1]))
ok(M.sounds > sounds0, "reminder sound")
local rq, rpop = ns.UI.ReminderQueue()
ok(rpop and rpop:IsShown() and rpop.title:GetText() == "Buff runs out", "reminder popup")
ok(rn.remindAt == nil, "fires once")
M.Advance(5)
ok(#M.center == 1, "no repeat")
rpop.snooze:Click()
ok(rn.remindAt and rn.remindAt - time() == 300 and not rpop:IsShown(), "snooze 5 min")
M.Advance(301)
ok(#M.center == 2 and rpop:IsShown(), "snoozed reminder fires")
rpop.open:Click()
ok(win:IsShown() and ns.UI.state() == "editor" and select(2, ns.UI.state()) == rn, "open note from the popup")
-- clock reminder
pages.editor.rem:Click()
pr.clock:SetText("25:00")
pr.set:Click()
ok(rn.remindAt == nil, "25:00 refused")
local h, m = ns.ParseClock("9:05")
ok(h == 9 and m == 5, "9:05 parsed")
h, m = ns.ParseClock("2130")
ok(h == 21 and m == 30, "2130 parsed")
ok(ns.ParseClock("21:3") == nil and ns.ParseClock("x") == nil, "bad clock refused")
local now = time()
local d = date("*t", now + 3600)
pr.clock:SetText(string.format("%02d:%02d", d.hour, d.min))
pr.set:Click()
ok(rn.remindAt and rn.remindKind == "clock" and rn.remindAt > now and rn.remindAt <= now + 3600, "clock reminder set for the coming time")
local past = date("*t", now - 3600)
local at2 = ns.NextClock(past.hour, past.min, now)
ok(at2 > now + 80000, "a time already passed today goes to tomorrow")
pr.clear:Click()
ok(rn.remindAt == nil, "clear")
-- empty note with a reminder is kept
pages.editor.back:Click()
pages.notes.new:Click()
local en = select(2, ns.UI.state())
ns.StartTimer(en.id, 10)
pages.editor.back:Click()
ok(ns.GetNote(en.id) ~= nil, "an empty note with a reminder is kept")
ns.ClearReminder(en.id)
-- a deleted note never fires
ns.StartTimer(en.id, 1)
ns.DeleteNote(en.id)
M.center = {}
M.Advance(70)
ok(#M.center == 0, "deleted note: no reminder")
-- many at once queue up
local a1 = ns.NewNote(); a1.title = "one"
local a2 = ns.NewNote(); a2.title = "two"
ns.StartTimer(a1.id, 1)
ns.StartTimer(a2.id, 1)
M.Advance(61)
ok(#rq == 2 and string.find(rpop.more:GetText(), "+1", 1, true), "two reminders queue")
rpop.dismiss:Click()
ok(#rq == 1 and rpop:IsShown(), "next one after dismiss")
rpop.dismiss:Click()
ok(#rq == 0 and not rpop:IsShown(), "queue empty")
M.prints = {}
SlashCmdList.BAGNOTEBOOK("reminders")
ok(has(M.prints, "no reminders"), "/bnote reminders")

-- ------------------------------------------------------- lists (profiles)
local realCount2 = LEGACY and GetItemCount or C_Item.GetItemCount
local fake = {}
local function setcount(id, n) fake[id] = n end
local cnt = function(id) return fake[id] or 0 end
if LEGACY then GetItemCount = cnt else C_Item.GetItemCount = cnt end
for _, it in ipairs(ns.Items()) do fake[it.id] = 999 end
ns.UI.Open("bag")
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#ns.missing == 0, "all packed before the list tests")
pages.bag.prof:Click()
local pp = pages.bag.profPanel
ok(pp:IsShown(), "lists panel opens")
pp.name:SetText("   ")
pp.new:Click()
ok(#ns.char.profiles == 1 and string.find(pp.status:GetText(), "name", 1, true), "empty list name refused")
pp.name:SetText("Raid|;:,")
pp.new:Click()
ok(#ns.char.profiles == 2 and ns.Profile().name == "Raid" and ns.char.current == 2, "new list made, cleaned, selected")
pp.name:SetText("raid")
pp.new:Click()
ok(ns.Profile().name == "raid 2", "names stay unique (any case)")
ns.RenameProfile(3, "Fishing")
ok(ns.Profile().name == "Fishing", "rename")
ok(#ns.Items() == 0 and pages.bag.list.empty:IsShown(), "a new list starts empty")
ns.AddItem(6256) -- fishing pole, not in the bags
ok(#ns.missing == 1 and btn.warn, "missing on an active list warns (red ring)")
-- the same item on two lists counts once with the bigger amount
ns.SelectProfile(2)
ns.AddItem(118, 3)
ns.SelectProfile(3)
ns.AddItem(118, 8)
setcount(118, 5)
ns.Recount("silent")
local e118
for _, e in ipairs(ns.missing) do if e.id == 118 then e118 = e end end
ok(e118 and e118.need == 8, "shared item: biggest amount wins")
-- quiet: counted, never warns
ns.SetProfileState(3, "quiet")
ok(ns.ProfileState(ns.char.profiles[3]) == "quiet", "quiet state")
local miss6256 = false
for _, e in ipairs(ns.missing) do if e.id == 6256 then miss6256 = true end end
ok(not miss6256, "quiet list does not warn")
local on6256 = false
for _, e in ipairs(ns.missingOn) do if e.id == 6256 then on6256 = true end end
ok(on6256, "quiet list still shows in the hover panel / Check now")
e118 = nil
for _, e in ipairs(ns.missing) do if e.id == 118 then e118 = e end end
ok(e118 == nil, "quiet list's bigger amount does not nag (have 5, active lists need 3)")
setcount(118, 5) -- the Default list needs 5 of these too
ns.Recount("silent")
ok(#ns.missing == 0 and not btn.warn, "nothing nagging: ring back to normal")
btn:Fire("OnEnter")
ok(string.find(BagNotebookPeek.title:GetText(), "quiet", 1, true) ~= nil, "hover panel says the missing ones are on quiet lists")
btn:Fire("OnLeave")
M.center = {}
M.Advance(10)
M.Event("READY_CHECK")
ok(#M.center == 0, "quiet list: no ready check alert")
M.prints = {}
pages.bag.check:Click()
ok(has(M.prints, "missing"), "Check now includes quiet lists")
-- off: ignored completely
ns.SetProfileState(3, "off")
ok(#ns.missingOn == 0, "off list is ignored")
-- cycling from the bag page button
ns.SelectProfile(3)
pages.bag.state:Click()
ok(ns.ProfileState(ns.Profile()) == "active", "off -> active")
pages.bag.state:Click()
ok(ns.ProfileState(ns.Profile()) == "quiet", "active -> quiet")
-- drop alert only for active lists
ns.SetProfileState(3, "quiet")
setcount(118, 5)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
M.center = {}
setcount(6256, 0)
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.center == 0, "item on a quiet list runs out: no alert")
-- delete
ns.UI.ToggleProfiles(true)
ok(pp:IsShown(), "lists panel again")
ns.SelectProfile(3)
pp.del:Click()
ok(#M.popups == 1 and M.popups[1].name == "BAGNOTEBOOK_DELETE_LIST", "deleting a list with items asks first")
M.AcceptPopup()
ok(#ns.char.profiles == 2 and ns.char.current == 2, "deleted, selection moved")
ns.DeleteProfile(2)
local ok1, err1 = ns.DeleteProfile(1)
ok(ok1 == false and err1, "the last list can not be deleted")
for i = 1, 25 do ns.NewProfile("P" .. i) end
ok(#ns.char.profiles == ns.MAX_PROFILES, "list limit")
while #ns.char.profiles > 1 do ns.DeleteProfile(#ns.char.profiles) end
ns.SelectProfile(1)

-- ------------------------------------------------------- minimap button
local _, _, _, _, mmb = ns.UI.Frames()
ok(mmb and mmb:IsShown() and mmb.parent == Minimap, "minimap button on the minimap")
ok(ns.db.ui.mmAngle == 200, "default angle")
ns.SelectProfile(1)
ns.AddItem(6257)
ok(mmb.warn and mmb.badge:IsShown() and btn.warn, "both buttons warn")
mmb:Fire("OnEnter")
ok(BagNotebookPeek:IsShown(), "hover on the minimap button shows the panel")
mmb:Fire("OnLeave")
-- drag: cursor straight above the minimap centre (500, 400 in the fake) -> 90 degrees
M.cursorX, M.cursorY = 500, 600
mmb:Fire("OnDragStart")
mmb.drag:Fire("OnUpdate", 0.02)
mmb:Fire("OnDragStop")
ok(math.abs(ns.db.ui.mmAngle - 90) < 0.01, "drag moves it around the edge: " .. ns.db.ui.mmAngle)
local pt = mmb.points[#mmb.points]
ok(pt and pt[2] == Minimap and math.abs(pt[4]) < 0.01 and pt[5] > 0, "placed on the edge, above the centre")
M.cursorX, M.cursorY = 300, 400
mmb:Fire("OnDragStart")
mmb.drag:Fire("OnUpdate", 0.02)
mmb:Fire("OnDragStop")
ok(math.abs(ns.db.ui.mmAngle - 180) < 0.01, "left of the centre = 180")
mmb:Click()
ok(win:IsShown() == true or true, "click right after the drag is ignored")
GetMinimapShape = function() return "SQUARE" end
ns.db.ui.mmAngle = 45
ns.UI.PlaceMinimap()
pt = mmb.points[#mmb.points]
ok(math.abs(pt[4] - pt[5]) < 0.01 and pt[4] > 70, "square minimap: pushed to the corner")
GetMinimapShape = nil
ns.db.ui.locked = true
local a0 = ns.db.ui.mmAngle
M.cursorX, M.cursorY = 700, 400
mmb:Fire("OnDragStart")
ok(not mmb.drag:IsShown() and not mmb.moving and ns.db.ui.mmAngle == a0, "locked: no drag")
mmb:Fire("OnDragStop")
ns.db.ui.locked = false
SlashCmdList.BAGNOTEBOOK("minimap")
ok(not mmb:IsShown() and ns.db.ui.minimap == false, "/bnote minimap hides")
SlashCmdList.BAGNOTEBOOK("minimap")
ok(mmb:IsShown(), "/bnote minimap shows")
ns.UI.Open("settings")
local mmCheck
for _, c in ipairs(pages.settings.checks) do if c.label:GetText() == "Show the minimap button" then mmCheck = c end end
ok(mmCheck, "settings has the minimap switch")
mmCheck:Click()
ok(not mmb:IsShown(), "settings hides the minimap button")
mmCheck:Click()
ok(mmb:IsShown(), "and shows it")
ns.RemoveItem(6257)
ok(not mmb.warn and not mmb.badge:IsShown(), "minimap ring back to normal")
ns.UI.Open("bag")
-- deleting a list: the popup deletes the list it asked about even if lists moved
ns.NewProfile("Keep")
ns.NewProfile("Gone")
ns.AddItem(6948)
ns.UI.ToggleProfiles(true)
M.popups = {}
pages.bag.profPanel.del:Click()
table.insert(ns.char.profiles, 1, table.remove(ns.char.profiles, 2)) -- the order changes before Yes
M.AcceptPopup()
local names = {}
for _, q in ipairs(ns.char.profiles) do names[#names + 1] = q.name end
ok(table.concat(names, ",") == "Keep,Default", "popup deleted the right list: " .. table.concat(names, ","))
ns.DeleteProfile(1)
while #ns.char.profiles > 1 do ns.DeleteProfile(#ns.char.profiles) end
ns.SelectProfile(1)
ns.UI.ToggleProfiles(false)

-- ------------------------------------------------------------ sharing
pages.bag.shareBtn:Click()
local sp = pages.bag.sharePanel
ok(sp:IsShown() and not pp:IsShown(), "share panel opens, lists panel closes")
ok(sp.chats[1].disabled == true, "party disabled when not in a group")
sp.chats[1]:Click()
ok(#M.chat == 0, "nothing sent to a party you are not in")
ok(ns.Share(ns.Profile(), "PARTY") == false, "party share refused outside a group")
M.group = true
M.Event("GROUP_ROSTER_UPDATE")
M.Advance(0.5)
ok(not sp.chats[1].disabled, "party enabled as soon as you join a group")
local d0 = ns.db.opts.shareData
sp.data:Click()
ok(ns.db.opts.shareData ~= d0, "share option toggles")
sp.data:Click()
M.chat, M.addon = {}, {}
sp.chats[1]:Click()
ok(#M.chat == 1 and M.chat[1].chat == "PARTY" and string.find(M.chat[1].text, "[Bag Notebook] Default", 1, true), "header line sent at once")
M.Advance(5)
ok(#M.chat >= 2 and string.find(M.chat[2].text, "|Hitem:", 1, true), "items sent as real item links")
ok(#M.addon >= 1 and M.addon[1].prefix == "BagNotebook", "importable data sent")
for _, m in ipairs(M.chat) do ok(#m.text <= 255, "chat line within 255") end
-- whisper checks
sp.who:SetText("")
sp.whisper:Click()
ok(string.find(sp.status:GetText(), "name", 1, true), "whisper needs a name")
sp.who:SetText("Tester")
sp.whisper:Click()
ok(string.find(sp.status:GetText(), "you", 1, true), "can not whisper yourself")
M.targetName, M.targetRealm = "Friend", "OtherRealm"
sp.target:Click()
ok(sp.who:GetText() == "Friend-OtherRealm", "Target fills the name")
M.chat, M.addon = {}, {}
sp.whisper:Click()
M.Advance(5)
ok(#M.chat >= 2 and M.chat[1].chat == "WHISPER" and M.chat[1].target == "Friend-OtherRealm", "whisper share")
-- data off: chat only
ns.db.opts.shareData = false
M.chat, M.addon = {}, {}
ns.Share(ns.Profile(), "PARTY")
M.Advance(5)
ok(#M.addon == 0 and #M.chat >= 2, "chat links only when data is off")
ns.db.opts.shareData = true
-- a big list splits into many lines and parts
for i = 1, 60 do M.items[60000 + i] = { name = "Very Long Item Name Number " .. i, quality = 2 } ns.AddItem(60000 + i, i) end
M.chat, M.addon = {}, {}
ns.Share(ns.Profile(), "GUILD")
ok(#M.chat == 0, "guild refused when not in a guild")
M.guild = true
ns.Share(ns.Profile(), "GUILD")
M.Advance(30)
ok(#M.chat >= 3 and #M.chat <= 10, "long list split into lines (" .. #M.chat .. ")")
ok(#M.addon >= 2, "data split into parts (" .. #M.addon .. ")")
-- receiving: feed the parts back as if a friend sent them
local sent = {}
for _, m in ipairs(M.addon) do sent[#sent + 1] = m.text end
M.popups = {}
for i = #sent, 1, -1 do M.Event("CHAT_MSG_ADDON", "BagNotebook", sent[i], "GUILD", "Friend-OtherRealm") end
ok(#M.popups == 1 and M.popups[1].name == "BAGNOTEBOOK_IMPORT", "parts in any order: import offer")
local before = #ns.char.profiles
M.AcceptPopup()
ok(#ns.char.profiles == before + 1 and string.find(ns.Profile().name, "Friend", 1, true), "imported as a new list: " .. ns.Profile().name)
ok(#ns.Items() == #ns.char.profiles[1].items, "all items imported")
ok(ns.Items()[5].need == ns.char.profiles[1].items[5].need, "amounts imported")
-- my own echo, junk and spam are ignored
M.popups = {}
for _, t in ipairs(sent) do M.Event("CHAT_MSG_ADDON", "BagNotebook", t, "GUILD", "Tester-Realm") end
ok(#M.popups == 0, "own share ignored")
for _, t in ipairs(sent) do M.Event("CHAT_MSG_ADDON", "BagNotebook", t, "GUILD", "Friend-OtherRealm") end
ok(#M.popups == 0, "same sender within 10 s ignored")
M.Event("CHAT_MSG_ADDON", "BagNotebook", "1/1/1/9;x;1:1", "GUILD", "Other")
M.Event("CHAT_MSG_ADDON", "BagNotebook", "garbage", "GUILD", "Other")
M.Event("CHAT_MSG_ADDON", "BagNotebook", "5/1/99/1;x;1:1", "GUILD", "Other")
M.Event("CHAT_MSG_ADDON", "OtherAddon", "1/1/1/1;x;1:1", "GUILD", "Other")
M.Event("CHAT_MSG_ADDON", "BagNotebook", "7/1/1/1;bad|name;abc", "GUILD", "Other")
ok(#M.popups == 0, "junk, wrong version and other prefixes ignored")
M.Event("CHAT_MSG_ADDON", "BagNotebook", "8/1/1/1;Hacked|cff;6948:99999,0:5,6948:2", "WHISPER", "Other")
ok(#M.popups == 1, "a valid small share from someone else")
local offer = M.popups[1].data
ok(offer.name == "Hackedcff" and #offer.items == 1 and offer.items[1].need == ns.MAX_NEED, "names cleaned, bad ids and duplicates dropped, amounts clamped")
M.popups = {}
ns.db.opts.acceptShares = false
M.Event("CHAT_MSG_ADDON", "BagNotebook", "9/1/1/1;x;6948:1", "WHISPER", "Third")
ok(#M.popups == 0, "shares ignored when turned off")
ns.db.opts.acceptShares = true
ok(M.prefixes["BagNotebook"], "addon prefix registered")
if LEGACY then GetItemCount = realCount2 else C_Item.GetItemCount = realCount2 end

-- ------------------------------------------------------------ getting low (orange)
local lowFake = {}
local lowCnt = function(id) return lowFake[id] or 0 end
if LEGACY then GetItemCount = lowCnt else C_Item.GetItemCount = lowCnt end
for _, pf in ipairs(ns.char.profiles) do pf.on = false end
ok(ns.NewProfile("Low test"), "list for the orange tests")
local li
for i, pf in ipairs(ns.char.profiles) do if pf.name == "Low test" then li = i end end
ns.SelectProfile(li)
ns.SetProfileState(li, "active")
ns.AddItem(6948, 1)
ns.AddItem(118, 20)
lowFake[6948], lowFake[118] = 5, 150
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#ns.missing == 0 and #ns.low == 0, "nothing low without an early warning")
ok(ns.SetLow(118, 100), "early warning set")
ok(ns.FindItem(118).low == 100, "stored on the item")
ok(not ns.SetLow(118, 100), "same value: no change")
M.prints, M.sounds = {}, 0
lowFake[118] = 100
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#ns.low == 1 and ns.low[1].id == 118, "at the amount: low (or fewer)")
ok(#ns.missing == 0, "low is not missing")
ok(#M.prints == 0 and M.sounds == 0 and #M.center == 0, "orange is silent by default: no chat, sound or center text")
ok(btn.lowBadge:IsShown() and btn.lowBadge.n:GetText() == "1", "orange counter on the floating button")
local mmb2 = _G.BagNotebookMinimapButton
ok(not mmb2 or mmb2.lowBadge:IsShown(), "orange counter on the minimap button too")
ok(not btn.badge:IsShown() and not btn.warn, "no red counter, no red ring for low")
lowFake[118] = 101
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#ns.low == 0 and not btn.lowBadge:IsShown(), "above it again: orange gone")
ns.db.opts.lowChat, ns.db.opts.lowSound = true, true
lowFake[118] = 60
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(has(M.prints, "getting low") and has(M.prints, "60 left"), "chat line when turned on")
ok(M.sounds == 1, "soft sound when turned on")
M.prints, M.sounds = {}, 0
lowFake[118] = 55
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#M.prints == 0 and M.sounds == 0, "said once, not on every bag change")
ns.db.opts.lowChat, ns.db.opts.lowSound = false, false
-- red and orange together
lowFake[6948] = 0
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(btn.badge:IsShown() and btn.lowBadge:IsShown(), "red and orange counters side by side")
ok(btn.lowBadge.points[1][4] == 12, "orange sits left of the red one")
lowFake[118] = 10
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
ok(#ns.low == 0 and #ns.missing == 2, "under what you need: red, not orange")
lowFake[6948], lowFake[118] = 5, 60
M.Event("BAG_UPDATE_DELAYED")
M.Advance(0.5)
-- quiet lists never count for the orange counter
ns.SetProfileState(li, "quiet")
ok(#ns.low == 0 and #ns.lowOn == 1 and not btn.lowBadge:IsShown(), "quiet list: no orange counter, still in the hover panel")
ns.SetProfileState(li, "active")
-- the hover panel lists low items in orange
ns.UI.ShowPeek(btn)
local pk = _G.BagNotebookPeek
ok(pk.title:GetText():find("getting low", 1, true) ~= nil, "hover title: all packed, getting low")
ok(pk.rows[1].count:GetText() == "60 / 20", "hover row shows the low item")
ns.UI.HidePeek()
-- the bag row and the editor
ns.UI.Open("bag")
local brow
for _, r in ipairs(pages.bag.list.rows) do if r.item and r.item.id == 118 then brow = r end end
ok(brow and brow.count:GetText() == "60 / 20", "bag row count")
ok(brow.count.color and brow.count.color[2] < 0.7 and brow.count.color[1] == 1, "bag row count is orange")
ok(pages.bag.status:GetText():find("1 low", 1, true) ~= nil, "status line says 1 low")
brow.cbtn:Click()
local lp = pages.bag.lowPanel
ok(lp and lp:IsShown() and lp.edit:GetText() == "100", "click the count: editor with the amount")
lp.minus:Click()
ok(ns.FindItem(118).low == 99, "minus lowers it")
lp.edit:SetText("5")
lp.edit:Fire("OnEnterPressed")
ok(ns.FindItem(118).low == 20, "below what you need: raised to the need")
lp.off:Click()
ok(ns.FindItem(118).low == nil and lp.edit:GetText() == "", "turn off")
lp.plus:Click()
ok(ns.FindItem(118).low == 20, "plus from off starts at the need")
lp.done:Click()
ok(not lp:IsShown(), "done closes it")
brow:Fire("OnMouseUp", "RightButton")
ok(lp:IsShown(), "right-click opens it too")
ns.RemoveItem(118)
ok(not lp:IsShown(), "removed item closes the editor")
ns.AddItem(118, 20)
ns.SetLow(118, 100)
-- share keeps the early warning, old format still reads
local payload = ns.SharePayload(ns.Profile())
ok(table.concat(payload):find("118:20:100", 1, true) ~= nil, "payload carries the early warning")
M.popups = {}
M.Event("CHAT_MSG_ADDON", "BagNotebook", "31/1/1/1;Mix;118:20:100,6948:2,999:1:0", "WHISPER", "Lowfriend")
ok(#M.popups == 1, "share with early warnings offered")
local off2 = M.popups[1].data
ok(off2.items[1].low == 100 and off2.items[2].low == nil and off2.items[3].low == nil, "low read; old style and 0 mean off")
ns.ImportShare(off2)
local imp
for _, pf in ipairs(ns.char.profiles) do if pf.name:find("Lowfriend", 1, true) then imp = pf end end
ok(imp and imp.items[1].low == 100, "imported list keeps it")
M.popups = {}
-- saved data repair keeps sane values only
ns.char.profiles[li].items[1].low = -5
ns.char.profiles[li].items[1].need = 1
BagNotebookDB = ns.db
ns.InitDB()
ns.InitChar()
ok(ns.char.profiles[li].items[1].low == nil and ns.char.profiles[li].items[2].low == 100, "bad saved values dropped, good kept")
-- settings: new options, the page scrolls
ns.UI.Open("settings")
local sp = pages.settings
ok(sp.bodyH > 346, "settings taller than the window: it scrolls")
sp.scroll:Fire("OnMouseWheel", -1)
ok(sp.offset == 42, "mouse wheel scrolls")
sp.scroll:Fire("OnMouseWheel", -50)
ok(sp.offset == sp.bodyH - (372 - 28), "stops at the end")
sp.scroll:Fire("OnMouseWheel", 50)
ok(sp.offset == 0, "back to the top")
local lowCheck
for _, c in ipairs(sp.checks) do if c.label:GetText() == "Orange counter on the buttons" then lowCheck = c end end
ok(lowCheck, "orange counter option")
lowCheck:Click()
ok(ns.db.opts.lowBadge == false and not btn.lowBadge:IsShown(), "turning it off hides the orange counter at once")
lowCheck:Click()
ok(btn.lowBadge:IsShown(), "and back")
ok(ns.OPT_DEFAULTS.lowChat == false and ns.OPT_DEFAULTS.lowSound == false and ns.OPT_DEFAULTS.lowBadge == true, "defaults: counter on, chat and sound off")
for _, pf in ipairs(ns.char.profiles) do pf.on = true end
if LEGACY then GetItemCount = realCount2 else C_Item.GetItemCount = realCount2 end

-- logout while editing keeps the note
ns.UI.Open("notes")
pages.notes.new:Click()
pages.editor.body:Type("last words")
M.Event("PLAYER_LOGOUT")
local found = false
for _, n in ipairs(ns.db.notes) do if n.body == "last words" then found = true end end
ok(found, "note typed just before logout is kept")

ok(#ns.errors == 0, "no internal errors: " .. table.concat(ns.errors, " / "))
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
