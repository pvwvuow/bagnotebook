-- Bag Notebook - notes plus a packing list for your bags.
-- Core.lua: saved data, item lookup and counting, the bag check and its alerts.
-- Every frame of the addon is a plain (insecure) frame: all of it is safe in combat.

local ADDON, ns = ...
if type(ADDON) ~= "string" then
    ADDON = "BagNotebook"
end
if type(ns) ~= "table" then
    ns = {}
end
_G.BagNotebook = ns
ns.ADDON = ADDON

ns.MAX_NOTES = 500
ns.MAX_TITLE = 60 -- letters the title box accepts
ns.MAX_BODY = 10000 -- letters the note editor accepts
ns.MAX_BODY_BYTES = 60000 -- what is kept from old or hand-edited saved data
ns.MAX_ITEMS = 100
ns.MAX_NEED = 9999
ns.MAX_TIMER_MIN = 10080 -- a timer can run up to 7 days
local DB_VERSION = 1

local OPTS = {
    alerts = true, -- master switch for the automatic alerts
    onLogin = true,
    onInstance = true,
    onReadyCheck = true,
    onDrop = true, -- an item went below the amount you need
    combatWait = true, -- hold the "running low" alert until combat ends
    sound = true,
    center = true,
    chat = true,
    bank = false, -- count the bank as well as the bags
}
ns.OPT_DEFAULTS = OPTS

-- ------------------------------------------------------------------ helpers
local PREFIX = "|cffffc840Bag Notebook:|r "

function ns.Print(msg)
    local cf = DEFAULT_CHAT_FRAME
    if cf and cf.AddMessage then
        cf:AddMessage(PREFIX .. tostring(msg))
    end
end

ns.errors = {}
local errTold = false
-- runs fn protected: a bug in one handler never breaks the rest of the addon
function ns.Safe(tag, fn, ...)
    local ok, a, b, c = pcall(fn, ...)
    if ok then
        return a, b, c
    end
    if #ns.errors < 30 then
        ns.errors[#ns.errors + 1] = tostring(tag) .. ": " .. tostring(a)
    end
    if not errTold then
        errTold = true
        ns.Print("an internal error was caught. Type |cffffffff/bnote errors|r to see it.")
    end
    return nil
end

function ns.Trim(s)
    if type(s) ~= "string" then
        return ""
    end
    return (string.match(s, "^%s*(.-)%s*$")) or ""
end

-- whole number as text (no "3.0" anywhere)
function ns.N(v)
    v = tonumber(v) or 0
    return string.format("%d", math.floor(v + 0.0000001))
end

-- cut a UTF-8 string to at most maxBytes without splitting a letter or an
-- escape pair ("||" is one typed "|")
function ns.Cut(s, maxBytes)
    if type(s) ~= "string" then
        return ""
    end
    if #s <= maxBytes then
        return s
    end
    local i = maxBytes
    while i > 0 do
        local b = string.byte(s, i + 1)
        if not b or b < 0x80 or b >= 0xC0 then
            break
        end
        i = i - 1
    end
    local out = string.sub(s, 1, i)
    local pipes = string.match(out, "(|+)$")
    if pipes and #pipes % 2 == 1 then
        out = string.sub(out, 1, #out - 1)
    end
    return out
end

-- text without colour codes, links and textures (for previews and titles)
function ns.Plain(s)
    if type(s) ~= "string" then
        return ""
    end
    s = string.gsub(s, "||", "\1")
    s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "|H.-|h(.-)|h", "%1")
    s = string.gsub(s, "|T.-|t", "")
    s = string.gsub(s, "|", "")
    s = string.gsub(s, "\1", "||")
    return s
end

local function bool(v, d)
    if type(v) == "boolean" then
        return v
    end
    return d
end

local function num(v, d, lo, hi, int)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then
        return d
    end
    if int then
        v = math.floor(v)
    end
    if lo and v < lo then
        v = lo
    end
    if hi and v > hi then
        v = hi
    end
    return v
end
ns.Num = num

-- a whole number in 1..2^31-1, else nil (never clamped into a valid id)
local function valid_id(v)
    v = tonumber(v)
    if not v or v ~= v or v < 1 or v > 2147483647 or v ~= math.floor(v) then
        return nil
    end
    return v
end
ns.ValidID = valid_id

-- a unix time (seconds) or nil
local function valid_time(v)
    v = tonumber(v)
    if not v or v ~= v or v <= 0 or v > 4000000000 then
        return nil
    end
    return math.floor(v)
end

local function pos(p)
    if type(p) ~= "table" then
        return nil
    end
    local x, y = tonumber(p.x), tonumber(p.y)
    if not x or not y or x ~= x or y ~= y or x < 0 or x > 1 or y < 0 or y > 1 then
        return nil
    end
    return { x = x, y = y }
end

-- the table values in key order: holes, string keys and junk skipped
local function entries(t)
    local keys = {}
    for k, v in pairs(t) do
        if type(k) == "number" and type(v) == "table" then
            keys[#keys + 1] = k
        end
    end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
        out[#out + 1] = t[k]
    end
    return out
end

-- ------------------------------------------------------------ events/timers
local evFrame = CreateFrame("Frame")
local handlers = {}
function ns.OnEvent(event, fn)
    if not handlers[event] then
        -- a client without this event: skip it, never error
        if not pcall(evFrame.RegisterEvent, evFrame, event) then
            return false
        end
        handlers[event] = {}
    end
    local list = handlers[event]
    list[#list + 1] = fn
    return true
end
evFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if list then
        for i = 1, #list do
            ns.Safe(event, list[i], ...)
        end
    end
end)

local callbacks = {}
function ns.On(name, fn)
    callbacks[name] = callbacks[name] or {}
    table.insert(callbacks[name], fn)
end
function ns.Fire(name, ...)
    local list = callbacks[name]
    if list then
        for i = 1, #list do
            ns.Safe(name, list[i], ...)
        end
    end
end

local queue, timerFrame = {}, nil
function ns.After(sec, fn)
    sec = tonumber(sec) or 0
    if sec < 0 then
        sec = 0
    end
    local cb = function()
        ns.Safe("timer", fn)
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(sec, cb)
        return
    end
    if not timerFrame then
        timerFrame = CreateFrame("Frame")
        timerFrame:Hide()
        timerFrame:SetScript("OnUpdate", function(self)
            local now = GetTime()
            local due = {}
            for i = #queue, 1, -1 do
                if queue[i].at <= now then
                    due[#due + 1] = table.remove(queue, i)
                end
            end
            for i = #due, 1, -1 do
                due[i].fn()
            end
            if #queue == 0 then
                self:Hide()
            end
        end)
    end
    queue[#queue + 1] = { at = GetTime() + sec, fn = cb }
    timerFrame:Show()
end

local tokens = {}
-- run fn once, sec after the LAST call with this key
function ns.Debounce(key, sec, fn)
    local t = (tokens[key] or 0) + 1
    tokens[key] = t
    ns.After(sec, function()
        if tokens[key] == t then
            fn()
        end
    end)
end

-- ------------------------------------------------------------- saved data
function ns.InitDB()
    local db = BagNotebookDB
    if type(db) ~= "table" then
        db = {}
    end
    if type(db.opts) ~= "table" then
        db.opts = {}
    end
    local opts = {}
    for k, d in pairs(OPTS) do
        opts[k] = bool(db.opts[k], d)
    end
    db.opts = opts

    if type(db.ui) ~= "table" then
        db.ui = {}
    end
    local ui = db.ui
    db.ui = {
        locked = bool(ui.locked, false),
        hidden = bool(ui.hidden, false),
        scale = num(ui.scale, 1.2, 0.6, 2),
        tab = (ui.tab == "bag") and "bag" or "notes",
        button = pos(ui.button),
        window = pos(ui.window),
    }

    local notes, seen, maxId = {}, {}, 0
    if type(db.notes) == "table" then
        for _, n in ipairs(entries(db.notes)) do
            if #notes >= ns.MAX_NOTES then
                break
            end
            local id = valid_id(n.id)
            if id and seen[id] then
                id = nil
            end
            local note = {
                id = id,
                title = ns.Cut(type(n.title) == "string" and n.title or "", 240),
                body = ns.Cut(type(n.body) == "string" and n.body or "", ns.MAX_BODY_BYTES),
                created = num(n.created, 0, 0),
                updated = num(n.updated, 0, 0),
                remindAt = valid_time(n.remindAt),
            }
            if note.remindAt then
                note.remindKind = (n.remindKind == "clock") and "clock" or "timer"
            end
            if note.created == 0 then
                note.created = note.updated
            end
            notes[#notes + 1] = note
            if id then
                seen[id] = true
                if id > maxId then
                    maxId = id
                end
            end
        end
    end
    for _, n in ipairs(notes) do
        if not n.id then
            maxId = maxId + 1
            n.id = maxId
        end
    end
    db.notes = notes
    db.nextId = math.max(num(db.nextId, 1, 1, nil, true), maxId + 1)

    if type(db.chars) ~= "table" then
        db.chars = {}
    end
    local chars = {}
    for k, c in pairs(db.chars) do
        if type(k) == "string" and type(c) == "table" then
            chars[k] = c
        end
    end
    db.chars = chars
    db.version = DB_VERSION
    BagNotebookDB = db
    ns.db = db
    return db
end

function ns.CharKey()
    local name = UnitName and UnitName("player")
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then
        return nil
    end
    local realm = GetRealmName and GetRealmName()
    if type(realm) ~= "string" or realm == "" then
        realm = "?"
    end
    return name .. "-" .. realm
end

function ns.InitChar()
    if not ns.db then
        ns.InitDB()
    end
    local key = ns.CharKey() or "?"
    local c = ns.db.chars[key]
    if type(c) ~= "table" then
        c = {}
    end
    local items, seen = {}, {}
    if type(c.items) == "table" then
        for _, it in ipairs(entries(c.items)) do
            local id = valid_id(it.id)
            if id and not seen[id] and #items < ns.MAX_ITEMS then
                seen[id] = true
                items[#items + 1] = {
                    id = id,
                    need = num(it.need, 1, 1, ns.MAX_NEED, true),
                    name = (type(it.name) == "string" and it.name ~= "") and ns.Cut(it.name, 160) or nil,
                }
            end
        end
    end
    c.items = items
    ns.db.chars[key] = c
    ns.char = c
    ns.charKey = key
    return c
end

-- --------------------------------------------------------------------- notes
function ns.GetNote(id)
    if not ns.db then
        return nil
    end
    for i, n in ipairs(ns.db.notes) do
        if n.id == id then
            return n, i
        end
    end
    return nil
end

function ns.NewNote()
    local notes = ns.db.notes
    if #notes >= ns.MAX_NOTES then
        return nil, "You have " .. ns.MAX_NOTES .. " notes, the most it can keep. Delete one first."
    end
    local id = ns.db.nextId
    ns.db.nextId = id + 1
    local now = time()
    local n = { id = id, title = "", body = "", created = now, updated = now }
    table.insert(notes, 1, n)
    ns.Fire("notes")
    return n
end

function ns.DeleteNote(id)
    local _, i = ns.GetNote(id)
    if i then
        table.remove(ns.db.notes, i)
        ns.Fire("notes")
        return true
    end
    return false
end

-- a note with a reminder is kept even without text
function ns.NoteIsEmpty(n)
    return ns.Trim(n.title) == "" and ns.Trim(n.body) == "" and not n.remindAt
end

function ns.NoteTitle(n)
    local t = ns.Trim(ns.Plain(n.title))
    if t ~= "" then
        return t
    end
    for line in string.gmatch(ns.Plain(n.body) .. "\n", "(.-)\n") do
        line = ns.Trim(line)
        if line ~= "" then
            return ns.Cut(line, 80)
        end
    end
    return "Untitled note"
end

function ns.NotePreview(n)
    local s = ns.Plain(n.body)
    s = string.gsub(s, "%s+", " ")
    s = ns.Trim(s)
    if ns.Trim(ns.Plain(n.title)) == "" then
        -- the first line is the title already: show what follows it
        local first = ns.NoteTitle(n)
        if string.sub(s, 1, #first) == first then
            s = ns.Trim(string.sub(s, #first + 1))
        end
    end
    return ns.Cut(s, 120)
end

-- newest first; filter = plain text searched in title and body (any case)
function ns.NotesSorted(filter)
    local out = {}
    local f = string.lower(ns.Trim(filter or ""))
    for _, n in ipairs(ns.db.notes) do
        if f == "" or string.find(string.lower(n.title .. "\n" .. n.body), f, 1, true) then
            out[#out + 1] = n
        end
    end
    table.sort(out, function(a, b)
        if a.updated ~= b.updated then
            return a.updated > b.updated
        end
        return a.id > b.id
    end)
    return out
end

-- ----------------------------------------------------------------- reminders
-- one reminder per note: note.remindAt (unix time), note.remindKind
-- ("timer" = in N minutes, "clock" = at HH:MM). It fires once, also when the
-- time passed while you were offline (then it says "missed").
function ns.SetReminder(id, at, kind)
    local n = ns.GetNote(id)
    if not n then
        return false, "That note is gone."
    end
    at = valid_time(at)
    if not at then
        return false, "That is not a valid time."
    end
    if at <= time() then
        return false, "That time has already passed."
    end
    n.remindAt = at
    n.remindKind = (kind == "clock") and "clock" or "timer"
    ns.Fire("reminders")
    return true
end

function ns.StartTimer(id, minutes)
    local m = tonumber(minutes)
    if not m or m ~= m then
        return false, "Type the minutes, for example 15."
    end
    m = math.floor(m)
    if m < 1 or m > ns.MAX_TIMER_MIN then
        return false, "Minutes must be 1 to " .. ns.MAX_TIMER_MIN .. " (7 days)."
    end
    return ns.SetReminder(id, time() + m * 60, "timer")
end

-- "21:30", "21.30", "9:05", "2130", "930", "21" -> hour, minute (24 h)
function ns.ParseClock(text)
    local s = ns.Trim(text)
    local h, m = string.match(s, "^(%d%d?)[:%.](%d%d)$")
    if not h then
        local d = string.match(s, "^(%d+)$")
        if d and (#d == 1 or #d == 2) then
            h, m = d, "0"
        elseif d and #d == 3 then
            h, m = string.sub(d, 1, 1), string.sub(d, 2, 3)
        elseif d and #d == 4 then
            h, m = string.sub(d, 1, 2), string.sub(d, 3, 4)
        end
    end
    h, m = tonumber(h), tonumber(m)
    if not h or not m or h > 23 or m > 59 then
        return nil, "Use 24-hour time, for example 21:30."
    end
    return h, m
end

-- the next moment the local clock shows h:m (today, or tomorrow if it passed)
function ns.NextClock(h, m, now)
    now = now or time()
    local d = date("*t", now)
    local at = now - (d.hour * 3600 + d.min * 60 + d.sec) + h * 3600 + m * 60
    if at <= now then
        at = at + 86400
    end
    return at
end

function ns.SetClock(id, text)
    local h, m = ns.ParseClock(text)
    if not h then
        return false, m
    end
    return ns.SetReminder(id, ns.NextClock(h, m), "clock")
end

function ns.ClearReminder(id)
    local n = ns.GetNote(id)
    if n and n.remindAt then
        n.remindAt, n.remindKind = nil, nil
        ns.Fire("reminders")
        return true
    end
    return false
end

-- 45s / 12m / 12m 05s (long) / 3h 05m / 2d 4h
function ns.FormatLeft(sec, long)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    if sec < 60 then
        return ns.N(sec) .. "s"
    end
    local m = math.floor(sec / 60)
    if m < 60 then
        if long then
            return ns.N(m) .. "m " .. string.format("%02d", sec % 60) .. "s"
        end
        return ns.N(m) .. "m"
    end
    local h = math.floor(m / 60)
    if h < 24 then
        return ns.N(h) .. "h " .. string.format("%02d", m % 60) .. "m"
    end
    return ns.N(math.floor(h / 24)) .. "d " .. ns.N(h % 24) .. "h"
end

function ns.NextReminder()
    if not ns.db then
        return nil
    end
    local best
    for _, n in ipairs(ns.db.notes) do
        if n.remindAt and (not best or n.remindAt < best.remindAt) then
            best = n
        end
    end
    return best
end

local remindReady = false -- after the login wait, like the bag alerts
local function remind_alert(n, missed)
    local t = ns.NoteTitle(n)
    ns.CenterMessage("Reminder: " .. t)
    ns.Print("|cffffc840reminder" .. (missed and " (missed while you were away)" or "") .. ":|r " .. t)
    if type(PlaySound) == "function" then
        local id = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960
        if not pcall(PlaySound, id, "Master") then
            pcall(PlaySound, id)
        end
    end
end

function ns.CheckReminders()
    if not ns.db or not remindReady then
        return 0
    end
    local now = time()
    local due = {}
    for _, n in ipairs(ns.db.notes) do
        if n.remindAt and n.remindAt <= now then
            due[#due + 1] = n
        end
    end
    table.sort(due, function(a, b)
        return a.remindAt < b.remindAt
    end)
    for _, n in ipairs(due) do
        local missed = now - n.remindAt > 120
        n.remindAt, n.remindKind = nil, nil
        ns.Safe("remind", remind_alert, n, missed)
        ns.Fire("reminder", n, missed)
    end
    if #due > 0 then
        ns.Fire("reminders")
    end
    return #due
end

local function tick()
    ns.Safe("reminders", ns.CheckReminders)
    ns.Fire("tick")
    ns.After(1, tick)
end

-- --------------------------------------------------------------------- items
ns.counts = {}
ns.missing = {}
ns.invalid = {} -- itemID -> true when the server said there is no such item
local requested = {}

function ns.LinkID(s)
    if type(s) ~= "string" then
        return nil
    end
    local id = string.match(s, "|Hitem:(%d+)") or string.match(s, "^%s*item:(%d+)")
    return tonumber(id)
end

local function item_info(id)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(f) ~= "function" or id == nil then
        return nil
    end
    local ok, name, link, quality, _, _, _, _, _, _, icon = pcall(f, id)
    if ok then
        return name, link, quality, icon
    end
    return nil
end
ns.ItemInfoRaw = item_info

function ns.RequestItem(id)
    local now = GetTime()
    if requested[id] and now - requested[id] < 10 then
        return
    end
    requested[id] = now
    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        pcall(C_Item.RequestLoadItemDataByID, id)
    end
end

-- name, link, quality, known(bool) - an item the client has not loaded yet
-- shows its saved name (or "Item #id") and is asked from the server
function ns.ItemName(item)
    local name, link, quality = item_info(item.id)
    if type(name) == "string" and name ~= "" then
        item.name = name
        ns.invalid[item.id] = nil
        return name, link, quality, true
    end
    ns.RequestItem(item.id)
    if ns.invalid[item.id] then
        return "Unknown item #" .. ns.N(item.id), nil, nil, false
    end
    return item.name or ("Item #" .. ns.N(item.id)), nil, nil, false
end

function ns.ItemIcon(id)
    local icon
    local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    if type(f) == "function" then
        local ok, v = pcall(f, id)
        if ok then
            icon = v
        end
    end
    if not icon then
        local _, _, _, i = item_info(id)
        icon = i
    end
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function ns.QualityColor(q)
    q = tonumber(q)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if type(c) == "table" and c.r then
        return c.r, c.g, c.b
    end
    return 0.92, 0.92, 0.92
end

local function bag_list()
    local last = tonumber(NUM_BAG_SLOTS) or 4
    local ids = {}
    for b = 0, last do
        ids[#ids + 1] = b
    end
    local reagent = tonumber(NUM_REAGENTBAG_SLOTS) or 0
    for b = last + 1, last + reagent do
        ids[#ids + 1] = b
    end
    return ids
end

local function slot_count(bag)
    local f = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    if type(f) ~= "function" then
        return 0
    end
    local ok, n = pcall(f, bag)
    return (ok and tonumber(n)) or 0
end

-- itemID, stack count, link of one bag slot (nil when empty)
local function slot_item(bag, slot)
    if C_Container and type(C_Container.GetContainerItemInfo) == "function" then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and type(info) == "table" then
            local id = tonumber(info.itemID) or ns.LinkID(info.hyperlink)
            if id then
                return id, tonumber(info.stackCount) or 1, info.hyperlink
            end
        end
        return nil
    end
    if type(GetContainerItemInfo) == "function" then
        local ok, _, count, _, _, _, _, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
        if ok then
            id = tonumber(id) or ns.LinkID(link)
            if id then
                return id, tonumber(count) or 1, link
            end
        end
    end
    return nil
end

-- the different items in the bags, in bag order: { {id, count, link}, ... }
function ns.BagItems()
    local out, at = {}, {}
    for _, bag in ipairs(bag_list()) do
        for slot = 1, slot_count(bag) do
            local id, count, link = slot_item(bag, slot)
            if id then
                local e = at[id]
                if e then
                    e.count = e.count + count
                else
                    e = { id = id, count = count, link = link }
                    at[id] = e
                    out[#out + 1] = e
                end
            end
        end
    end
    return out
end

function ns.Count(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if type(f) == "function" then
        local ok, c = pcall(f, id, (ns.db and ns.db.opts.bank) and true or false, false)
        c = ok and tonumber(c)
        if c then
            return c
        end
    end
    local total = 0
    for _, e in ipairs(ns.BagItems()) do
        if e.id == id then
            total = total + e.count
        end
    end
    return total
end

-- text typed in the add box -> itemID, or nil + a message for the player
function ns.Resolve(text)
    local s = ns.Trim(text)
    if s == "" then
        return nil, "Type an item name or ID, or drag an item onto the list."
    end
    local id = ns.LinkID(s) or tonumber(string.match(s, "^#?(%d+)$"))
    if id then
        return id
    end
    local plain = ns.Trim(ns.Plain(s))
    local _, link = item_info(plain)
    id = ns.LinkID(link)
    if id then
        return id
    end
    local want = string.lower(plain)
    local hit, many = nil, false
    for _, e in ipairs(ns.BagItems()) do
        local name = item_info(e.id)
        if type(name) == "string" then
            local low = string.lower(name)
            if low == want then
                return e.id
            end
            if string.find(low, want, 1, true) then
                if hit and hit ~= e.id then
                    many = true
                end
                hit = hit or e.id
            end
        end
    end
    if many then
        return nil, "More than one item in your bags matches \"" .. plain .. "\". Type more of the name."
    end
    if hit then
        return hit
    end
    return nil, "No item called \"" .. plain .. "\" in your bags. Drag it here, use From bags, or type its item ID."
end

function ns.FindItem(id)
    if not ns.char then
        return nil
    end
    for i, it in ipairs(ns.char.items) do
        if it.id == id then
            return it, i
        end
    end
    return nil
end

function ns.AddItem(id, need)
    if not ns.char then
        return false, "Not ready yet."
    end
    id = valid_id(id)
    if not id then
        return false, "That is not a valid item."
    end
    local old = ns.FindItem(id)
    if old then
        return false, "Already on your list.", old
    end
    if #ns.char.items >= ns.MAX_ITEMS then
        return false, "Your list is full (" .. ns.MAX_ITEMS .. " items)."
    end
    local it = { id = id, need = num(need, 1, 1, ns.MAX_NEED, true) }
    table.insert(ns.char.items, it)
    ns.ItemName(it)
    ns.Recount("silent")
    ns.Fire("items")
    return true, nil, it
end

function ns.RemoveItem(id)
    local _, i = ns.FindItem(id)
    if not i then
        return false
    end
    table.remove(ns.char.items, i)
    ns.Recount("silent")
    ns.Fire("items")
    return true
end

function ns.SetNeed(id, need)
    local it = ns.FindItem(id)
    if not it then
        return false
    end
    local v = num(need, it.need, 1, ns.MAX_NEED, true)
    if v == it.need then
        return false
    end
    it.need = v
    ns.Recount("silent")
    ns.Fire("items")
    return true
end

-- -------------------------------------------------------------- bag check
local wasMissing = {}
local alertReady = false -- false while loading: counts are not trusted yet
local combatQueue = nil -- itemID set waiting for the end of combat
local lastAlert = {}
local lastInstance = nil

local function in_combat()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        return true
    end
    return false
end
ns.InCombat = in_combat

-- mode "bags": the bags changed, a newly missing item may alert.
-- anything else only refreshes (a list edit must never alert).
function ns.Recount(mode)
    if not ns.char then
        return {}
    end
    local list, newly, now = {}, {}, {}
    for _, it in ipairs(ns.char.items) do
        local have = ns.Count(it.id)
        ns.counts[it.id] = have
        if have < it.need then
            list[#list + 1] = it
            now[it.id] = true
            if not wasMissing[it.id] then
                newly[#newly + 1] = it
            end
        end
    end
    wasMissing = now
    ns.missing = list
    ns.Fire("counts")
    if mode == "bags" and alertReady and #newly > 0 and ns.db.opts.onDrop then
        ns.Alert("drop", newly)
    end
    return list
end

function ns.CenterMessage(text)
    if type(RaidNotice_AddMessage) == "function" and RaidWarningFrame then
        local info = (ChatTypeInfo and ChatTypeInfo["RAID_WARNING"]) or { r = 1, g = 0.3, b = 0.1 }
        if pcall(RaidNotice_AddMessage, RaidWarningFrame, text, info) then
            return
        end
    end
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 1, 0.35, 0.35, 1)
    end
end

local function play_sound()
    if type(PlaySound) ~= "function" then
        return
    end
    local id = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
    if not pcall(PlaySound, id, "Master") then
        pcall(PlaySound, id)
    end
end

local HEAD = {
    login = "Bag check",
    instance = "Before you pull",
    ready = "Ready check",
    drop = "Running low",
    manual = "Bag check",
}
ns.ALERT_HEAD = HEAD

local function amount(it)
    return ns.N(ns.counts[it.id] or 0) .. "/" .. ns.N(it.need)
end

-- reason: login / instance / ready / drop / manual. list: items (default: all missing)
function ns.Alert(reason, list)
    local o = ns.db.opts
    list = list or ns.missing
    if reason ~= "manual" then
        if not o.alerts or #list == 0 then
            return false
        end
        if reason == "drop" and o.combatWait and in_combat() then
            combatQueue = combatQueue or {}
            for _, it in ipairs(list) do
                combatQueue[it.id] = true
            end
            return false
        end
        local now = GetTime()
        if lastAlert[reason] and now - lastAlert[reason] < 8 then
            return false
        end
        lastAlert[reason] = now
    end
    if #list == 0 then
        if not ns.char or #ns.char.items == 0 then
            ns.Print("your bag list is empty. Open the Bag list tab to add items.")
        else
            ns.Print("|cff55ee77everything on your list is in your bags.|r")
        end
        return true
    end
    local head = HEAD[reason] or HEAD.manual
    if o.center then
        local parts = {}
        for i = 1, math.min(3, #list) do
            local it = list[i]
            local name = ns.ItemName(it)
            if it.need > 1 then
                name = name .. " (" .. amount(it) .. ")"
            end
            parts[#parts + 1] = name
        end
        local text = head .. ": missing " .. table.concat(parts, ", ")
        if #list > 3 then
            text = text .. " and " .. ns.N(#list - 3) .. " more"
        end
        ns.CenterMessage(text)
    end
    if o.chat or reason == "manual" or not o.center then
        ns.Print("|cffff6060" .. head .. ": " .. ns.N(#list) .. " missing|r")
        for i = 1, math.min(10, #list) do
            local it = list[i]
            local name, link = ns.ItemName(it)
            ns.Print("   " .. (link or name) .. "  |cffff6060" .. amount(it) .. "|r")
        end
        if #list > 10 then
            ns.Print("   ...and " .. ns.N(#list - 10) .. " more (open the Bag list tab)")
        end
    end
    if o.sound and reason ~= "manual" then
        play_sound()
    end
    ns.Fire("alert", reason)
    return true
end

local function instance_key()
    if type(IsInInstance) ~= "function" then
        return nil
    end
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid") then
        return nil
    end
    local name, id
    if type(GetInstanceInfo) == "function" then
        local n, _, _, _, _, _, _, i = GetInstanceInfo()
        name, id = n, i
    end
    return tostring(id or name or kind)
end

function ns.CheckInstance()
    local key = instance_key()
    if not key then
        lastInstance = nil
        return
    end
    if key == lastInstance then
        return
    end
    lastInstance = key
    local missing = ns.Recount("silent")
    if #missing > 0 and ns.db.opts.onInstance then
        ns.Alert("instance")
    end
end

-- -------------------------------------------------------------- the events
ns.OnEvent("ADDON_LOADED", function(name)
    if name == ADDON then
        ns.InitDB()
    end
end)

local loggedIn = false
ns.OnEvent("PLAYER_LOGIN", function()
    if not ns.db then
        ns.InitDB()
    end
    ns.InitChar()
    loggedIn = true
    for _, it in ipairs(ns.char.items) do
        ns.ItemName(it)
    end
    ns.Recount("silent")
    ns.Fire("login")
    ns.After(1, tick)
end)

local firstWorld = true
local worldToken = 0
ns.OnEvent("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not loggedIn then
        return
    end
    local fresh = firstWorld or isLogin == true or isReload == true
    firstWorld = false
    alertReady = false
    worldToken = worldToken + 1
    local token = worldToken
    ns.After(fresh and 6 or 3, function()
        if token ~= worldToken then
            return
        end
        alertReady = true
        if fresh then
            remindReady = true
            ns.CheckReminders()
        end
        local missing = ns.Recount("silent")
        if not fresh then
            ns.CheckInstance()
            return
        end
        local key = instance_key()
        lastInstance = key
        if #missing > 0 then
            if key and ns.db.opts.onInstance then
                ns.Alert("instance")
            elseif ns.db.opts.onLogin then
                ns.Alert("login")
            end
        end
    end)
end)

ns.OnEvent("PLAYER_LEAVING_WORLD", function()
    alertReady = false
    worldToken = worldToken + 1
end)

ns.OnEvent("ZONE_CHANGED_NEW_AREA", function()
    if alertReady then
        ns.Debounce("zone", 1, ns.CheckInstance)
    end
end)

ns.OnEvent("READY_CHECK", function()
    if not ns.char then
        return
    end
    local missing = ns.Recount("silent")
    if #missing > 0 and ns.db.opts.onReadyCheck then
        ns.Alert("ready")
    end
end)

local function bags_changed()
    if ns.char then
        ns.Debounce("bags", 0.25, function()
            ns.Recount("bags")
        end)
    end
end
-- BAG_UPDATE_DELAYED is the batched one; BAG_UPDATE is the fallback for a
-- client without it (both land in the same debounce)
if not ns.OnEvent("BAG_UPDATE_DELAYED", bags_changed) then
    ns.OnEvent("BAG_UPDATE", bags_changed)
end
ns.OnEvent("PLAYERBANKSLOTS_CHANGED", bags_changed)
ns.OnEvent("BANKFRAME_OPENED", bags_changed)

ns.OnEvent("PLAYER_REGEN_ENABLED", function()
    if not combatQueue then
        return
    end
    local q = combatQueue
    combatQueue = nil
    ns.After(1, function()
        if in_combat() then
            -- straight into the next fight: keep waiting
            combatQueue = combatQueue or {}
            for id in pairs(q) do
                combatQueue[id] = true
            end
            return
        end
        local still = {}
        for _, it in ipairs(ns.Recount("silent")) do
            if q[it.id] then
                still[#still + 1] = it
            end
        end
        if #still > 0 then
            ns.Alert("drop", still)
        end
    end)
end)

ns.OnEvent("GET_ITEM_INFO_RECEIVED", function(itemID, success)
    itemID = tonumber(itemID)
    if not itemID or not ns.char then
        return
    end
    local it = ns.FindItem(itemID)
    if it then
        if success == false then
            ns.invalid[itemID] = true
        else
            ns.invalid[itemID] = nil
            local name = item_info(itemID)
            if type(name) == "string" and name ~= "" then
                it.name = name
            end
        end
    elseif not ns.pickerOpen then
        return
    end
    ns.Debounce("iteminfo", 0.2, function()
        ns.Fire("iteminfo")
    end)
end)

ns.OnEvent("PLAYER_LOGOUT", function()
    ns.Fire("logout")
end)

-- ------------------------------------------------------------ slash command
local HELP = {
    "|cffffffff/bnote|r  open or close the notebook",
    "|cffffffff/bnote notes|r, |cffffffff/bnote bag|r  open a tab",
    "|cffffffff/bnote check|r  check your bags now",
    "|cffffffff/bnote button|r  show or hide the floating button",
    "|cffffffff/bnote lock|r, |cffffffff/bnote unlock|r  lock the floating button",
    "|cffffffff/bnote reset|r  put the button and the window back in the middle",
    "|cffffffff/bnote reminders|r  list the reminders that are set",
}

function ns.Slash(msg)
    if not ns.char then
        ns.Print("still loading, try again in a moment.")
        return
    end
    local cmd = string.lower(ns.Trim(msg))
    local UI = ns.UI
    if cmd == "" or cmd == "toggle" then
        UI.Toggle()
    elseif cmd == "show" or cmd == "open" then
        UI.Open()
    elseif cmd == "hide" or cmd == "close" then
        UI.Close()
    elseif cmd == "notes" or cmd == "note" then
        UI.Open("notes")
    elseif cmd == "bag" or cmd == "list" or cmd == "items" then
        UI.Open("bag")
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        UI.Open("settings")
    elseif cmd == "check" then
        ns.Recount("silent")
        ns.Alert("manual")
    elseif cmd == "button" then
        ns.db.ui.hidden = not ns.db.ui.hidden
        ns.Fire("options")
        ns.Print(ns.db.ui.hidden and "button hidden. |cffffffff/bnote button|r shows it again." or "button shown.")
    elseif cmd == "lock" or cmd == "unlock" then
        ns.db.ui.locked = (cmd == "lock")
        ns.Fire("options")
        ns.Print(ns.db.ui.locked and "button locked." or "button unlocked: drag it where you like.")
    elseif cmd == "reset" then
        ns.db.ui.button, ns.db.ui.window = nil, nil
        ns.db.ui.hidden = false
        ns.Fire("options")
        ns.Print("button and window are back in the middle of the screen.")
    elseif cmd == "reminders" or cmd == "timers" then
        local list = {}
        for _, n in ipairs(ns.db.notes) do
            if n.remindAt then
                list[#list + 1] = n
            end
        end
        table.sort(list, function(a, b)
            return a.remindAt < b.remindAt
        end)
        if #list == 0 then
            ns.Print("no reminders set. Open a note and click Remind.")
        end
        for _, n in ipairs(list) do
            ns.Print(ns.NoteTitle(n) .. "  |cffffc840in " .. ns.FormatLeft(n.remindAt - time()) .. " (" .. date("%H:%M", n.remindAt) .. ")|r")
        end
    elseif cmd == "errors" then
        if #ns.errors == 0 then
            ns.Print("no errors.")
        end
        for _, e in ipairs(ns.errors) do
            ns.Print("|cffff6060" .. e .. "|r")
        end
    else
        for _, line in ipairs(HELP) do
            ns.Print(line)
        end
    end
end

SLASH_BAGNOTEBOOK1 = "/bnote"
SLASH_BAGNOTEBOOK2 = "/bagnotebook"
SlashCmdList = SlashCmdList or {}
SlashCmdList["BAGNOTEBOOK"] = function(msg)
    ns.Safe("slash", ns.Slash, msg)
end
