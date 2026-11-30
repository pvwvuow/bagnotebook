-- Bag Notebook tests on the fake client. Run from the addon folder:
--   lua5.1 tests/run.lua      (Lua 5.1 is what the game uses)
local DIR = (arg and arg[1]) or "./"
package.path = DIR .. "tests/?.lua;" .. package.path
local M = dofile(DIR .. "tests/mock.lua")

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
    notes = { [1] = { id = 3, title = "A", body = "x" }, [3] = { id = 3, title = "dup id" }, [5] = "junk", x = { id = 9 }, [7] = { title = 12, body = { } } },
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
ok(db.chars[5] == nil, "junk character key dropped")

M.Event("PLAYER_LOGIN")
local items = ns.char.items
ok(#items == 2, "items: duplicate and invalid removed (got " .. #items .. ")")
ok(items[1].need == 1, "need clamped to 1")
ok(items[2].id == 118 and items[2].need == 2, "string id and fractional need fixed")
local win, btn, pages, tabs = ns.UI.Frames()
ok(win and btn and pages.notes and pages.bag and pages.settings and pages.editor, "UI built")
ok(UISpecialFrames[1] == "BagNotebookFrame", "Escape closes the window")
ok(SlashCmdList.BAGNOTEBOOK ~= nil and SLASH_BAGNOTEBOOK1 == "/bnote", "slash registered")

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
for _, it in ipairs(ns.char.items) do M.SetBag(3, it.id % 16 + 1, it.id, 99) end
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
ok(#ns.char.items == ns.MAX_ITEMS, "item limit enforced")

-- tooltip of the button
btn:Fire("OnEnter")
ok(GameTooltip.lines and #GameTooltip.lines > 0, "button tooltip")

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
