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
ns.MAX_PROFILES = 20
ns.MAX_PROFILE_NAME = 24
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
    shareData = true, -- a share also sends data another Bag Notebook can import
    acceptShares = true, -- ask me when someone shares a list with me
    lowBadge = true, -- orange counter on the buttons for items that are getting low
    lowChat = false, -- a chat line when an item gets low (off: no noise at all)
    lowSound = false, -- a soft click when an item gets low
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
        minimap = bool(ui.minimap, true),
        mmAngle = num(ui.mmAngle, 200, -100000, 100000) % 360,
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

-- a profile (list) name: no control characters and none of ; : , | (they are
-- the share format's separators), at most 24 bytes
function ns.CleanName(v)
    local s = ns.Trim(type(v) == "string" and v or "")
    s = string.gsub(s, "[%c;:,|]", "")
    return ns.Trim(ns.Cut(ns.Trim(s), ns.MAX_PROFILE_NAME))
end

local function clean_items(list)
    local items, seen = {}, {}
    if type(list) ~= "table" then
        return items
    end
    for _, it in ipairs(entries(list)) do
        local id = valid_id(it.id)
        if id and not seen[id] and #items < ns.MAX_ITEMS then
            seen[id] = true
            items[#items + 1] = {
                id = id,
                need = num(it.need, 1, 1, ns.MAX_NEED, true),
                name = (type(it.name) == "string" and it.name ~= "") and ns.Cut(it.name, 160) or nil,
            }
            local low = num(it.low, 0, 0, ns.MAX_NEED, true)
            if low > 0 then
                items[#items].low = low
            end
        end
    end
    return items
end

-- a name no other profile has (any case); "Raid" -> "Raid 2" -> "Raid 3"
function ns.UniqueName(name, except)
    name = ns.CleanName(name)
    if name == "" then
        name = "List"
    end
    local function taken(n)
        for _, pf in ipairs((ns.char and ns.char.profiles) or {}) do
            if pf ~= except and string.lower(pf.name) == string.lower(n) then
                return true
            end
        end
        return false
    end
    local out, i = name, 2
    while taken(out) do
        local suffix = " " .. i
        out = ns.Trim(ns.Cut(name, ns.MAX_PROFILE_NAME - #suffix)) .. suffix
        i = i + 1
    end
    return out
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
    local old = c.profiles
    c.profiles = {}
    ns.char = c
    ns.charKey = key
    local function add(name, on, alerts, items)
        local pf = { name = "", on = bool(on, true), alerts = bool(alerts, true), items = clean_items(items) }
        pf.name = ns.UniqueName(name, pf)
        table.insert(c.profiles, pf)
    end
    if type(old) == "table" then
        for _, pf in ipairs(entries(old)) do
            if #c.profiles < ns.MAX_PROFILES then
                add(pf.name, pf.on, pf.alerts, pf.items)
            end
        end
    end
    if #c.profiles == 0 then
        -- first run, or saved data from 1.0/1.1 (one list in c.items)
        add("Default", true, true, c.items)
    end
    c.items = nil
    c.current = num(c.current, 1, 1, #c.profiles, true)
    ns.db.chars[key] = c
    return c
end

-- ------------------------------------------------------------------ profiles
-- state: "active" (counted, warns you), "quiet" (counted, never warns),
-- "off" (ignored completely)
function ns.Profile()
    return ns.char and ns.char.profiles[ns.char.current]
end

function ns.Items()
    local pf = ns.Profile()
    return pf and pf.items or {}
end

function ns.ProfileState(pf)
    if not pf.on then
        return "off"
    end
    return pf.alerts and "active" or "quiet"
end

function ns.SetProfileState(i, state)
    local pf = ns.char.profiles[i]
    if not pf then
        return false
    end
    pf.on = state ~= "off"
    pf.alerts = state == "active"
    ns.Recount("silent")
    ns.Fire("profiles")
    return true
end

function ns.CycleProfileState(i)
    local pf = ns.char.profiles[i]
    if not pf then
        return false
    end
    local nxt = { active = "quiet", quiet = "off", off = "active" }
    return ns.SetProfileState(i, nxt[ns.ProfileState(pf)])
end

function ns.SelectProfile(i)
    i = tonumber(i)
    if not i or not ns.char.profiles[i] then
        return false
    end
    ns.char.current = i
    ns.Recount("silent")
    ns.Fire("profiles")
    ns.Fire("items")
    return true
end

local function name_error(name)
    if ns.CleanName(name) == "" then
        return "Type a name for the list first."
    end
    return nil
end

function ns.NewProfile(name)
    local err = name_error(name)
    if err then
        return false, err
    end
    if #ns.char.profiles >= ns.MAX_PROFILES then
        return false, "You have " .. ns.MAX_PROFILES .. " lists, the most it can keep."
    end
    local pf = { name = "", on = true, alerts = true, items = {} }
    pf.name = ns.UniqueName(name, pf)
    table.insert(ns.char.profiles, pf)
    ns.SelectProfile(#ns.char.profiles)
    return true, nil, pf
end

function ns.RenameProfile(i, name)
    local pf = ns.char.profiles[i]
    if not pf then
        return false, "That list is gone."
    end
    local err = name_error(name)
    if err then
        return false, err
    end
    pf.name = ns.UniqueName(name, pf)
    ns.Fire("profiles")
    return true
end

function ns.DeleteProfile(i)
    local list = ns.char.profiles
    if not list[i] then
        return false, "That list is gone."
    end
    if #list <= 1 then
        return false, "This is your only list. Make another one first."
    end
    table.remove(list, i)
    if ns.char.current > #list then
        ns.char.current = #list
    elseif ns.char.current > i then
        ns.char.current = ns.char.current - 1
    end
    ns.Recount("silent")
    ns.Fire("profiles")
    ns.Fire("items")
    return true
end

-- any profile holding this item (for item names arriving from the server)
function ns.FindAny(id)
    for _, pf in ipairs(ns.char.profiles) do
        for _, it in ipairs(pf.items) do
            if it.id == id then
                return it
            end
        end
    end
    return nil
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
    for i, it in ipairs(ns.Items()) do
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
    local items = ns.Items()
    if #items >= ns.MAX_ITEMS then
        return false, "This list is full (" .. ns.MAX_ITEMS .. " items)."
    end
    local it = { id = id, need = num(need, 1, 1, ns.MAX_NEED, true) }
    table.insert(items, it)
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
    table.remove(ns.Items(), i)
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

-- early (orange) warning: turns orange when you have this many or fewer
-- (but still at least what you need). 0 = off.
function ns.SetLow(id, low)
    local it = ns.FindItem(id)
    if not it then
        return false
    end
    local v = num(low, it.low or 0, 0, ns.MAX_NEED, true)
    if v == (it.low or 0) then
        return false
    end
    it.low = v > 0 and v or nil
    ns.Recount("silent")
    ns.Fire("items")
    return true
end

-- "low" means: not missing, but at or under the early-warning amount
function ns.IsLow(it, have)
    have = have or ns.counts[it.id] or 0
    return (it.low or 0) > 0 and have >= it.need and have <= it.low
end

-- -------------------------------------------------------------- bag check
local wasMissing = {}
local wasLow = {}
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

-- ns.missing   = missing from ACTIVE lists (these warn: alerts, red ring, badge)
-- ns.missingOn = missing from active + quiet lists (hover panel, Check now)
-- the same item on two lists counts once, with the bigger amount.
-- mode "bags": the bags changed, a newly missing item may alert.
-- anything else only refreshes (a list edit must never alert).
ns.missingOn = {}
ns.low = {}
ns.lowOn = {}
function ns.Recount(mode)
    if not ns.char then
        return {}
    end
    local cur = ns.Profile()
    local ids, order, needNag, needOn, first = {}, {}, {}, {}, {}
    local lowNag, lowOn = {}, {}
    for _, pf in ipairs(ns.char.profiles) do
        if pf.on or pf == cur then
            for _, it in ipairs(pf.items) do
                if not ids[it.id] then
                    ids[it.id] = true
                    order[#order + 1] = it.id
                end
                first[it.id] = first[it.id] or it
                if pf.on then
                    needOn[it.id] = math.max(needOn[it.id] or 0, it.need)
                    local low = it.low or 0
                    if low > 0 then
                        lowOn[it.id] = math.max(lowOn[it.id] or 0, low)
                    end
                    if pf.alerts then
                        needNag[it.id] = math.max(needNag[it.id] or 0, it.need)
                        if low > 0 then
                            lowNag[it.id] = math.max(lowNag[it.id] or 0, low)
                        end
                    end
                end
            end
        end
    end
    for _, id in ipairs(order) do
        ns.counts[id] = ns.Count(id)
    end
    local list, listOn, newly, now = {}, {}, {}, {}
    local low, lowList, lowNew, lowNow = {}, {}, {}, {}
    for _, id in ipairs(order) do
        local have = ns.counts[id]
        local src = first[id]
        if lowOn[id] and have >= needOn[id] and have <= lowOn[id] then
            lowList[#lowList + 1] = { id = id, need = needOn[id], low = lowOn[id], name = src.name, src = src }
        end
        if lowNag[id] and have >= needNag[id] and have <= lowNag[id] then
            local e = { id = id, need = needNag[id], low = lowNag[id], name = src.name, src = src }
            low[#low + 1] = e
            lowNow[id] = true
            if not wasLow[id] then
                lowNew[#lowNew + 1] = e
            end
        end
        if needOn[id] and have < needOn[id] then
            listOn[#listOn + 1] = { id = id, need = needOn[id], name = src.name, src = src }
        end
        if needNag[id] and have < needNag[id] then
            local e = { id = id, need = needNag[id], name = src.name, src = src }
            list[#list + 1] = e
            now[id] = true
            if not wasMissing[id] then
                newly[#newly + 1] = e
            end
        end
    end
    wasMissing = now
    wasLow = lowNow
    ns.missing = list
    ns.missingOn = listOn
    ns.low = low
    ns.lowOn = lowList
    ns.Fire("counts")
    if mode == "bags" and alertReady and #newly > 0 and ns.db.opts.onDrop then
        ns.Alert("drop", newly)
    end
    if mode == "bags" and alertReady and #lowNew > 0 then
        ns.LowAlert(lowNew)
    end
    return list
end

-- items on active + quiet lists (for "is there anything to check")
function ns.OnItemCount()
    local seen, n = {}, 0
    for _, pf in ipairs(ns.char.profiles) do
        if pf.on then
            for _, it in ipairs(pf.items) do
                if not seen[it.id] then
                    seen[it.id] = true
                    n = n + 1
                end
            end
        end
    end
    return n
end

-- quiet by design: nothing at all unless the player turned chat or sound on
function ns.LowAlert(list)
    local o = ns.db.opts
    if o.lowChat then
        local parts = {}
        for i, it in ipairs(list) do
            if i > 6 then
                parts[#parts + 1] = "+" .. ns.N(#list - 6) .. " more"
                break
            end
            local name, link = ns.ItemName(it)
            parts[#parts + 1] = (link or name) .. " " .. ns.N(ns.counts[it.id] or 0) .. " left"
        end
        ns.Print("|cffff9a1egetting low:|r " .. table.concat(parts, ", "))
    end
    if o.lowSound and type(PlaySound) == "function" then
        local id = (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) or 856
        pcall(PlaySound, id)
    end
end

-- Own centre message: writing into RaidWarningFrame / UIErrorsFrame from
-- insecure code can taint Blizzard's secure paths on the Forever client.
local centerFrame
function ns.CenterMessage(text)
    if not centerFrame then
        centerFrame = CreateFrame("Frame", "BagNotebookCenter", UIParent)
        centerFrame:SetSize(600, 40)
        centerFrame:SetPoint("TOP", UIParent, "TOP", 0, -160)
        centerFrame:SetFrameStrata("HIGH")
        centerFrame.msg = centerFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        centerFrame.msg:SetAllPoints()
        centerFrame.msg:SetJustifyH("CENTER")
        centerFrame.msg:SetTextColor(1, 0.35, 0.35)
        centerFrame:Hide()
    end
    centerFrame.msg:SetText(text)
    centerFrame:Show()
    ns.After(4, function()
        if centerFrame then
            centerFrame:Hide()
        end
    end)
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
        if not ns.char or ns.OnItemCount() == 0 then
            ns.Print("nothing to check: your lists are empty or turned off.")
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

-- "Check now": every active and quiet list, in chat
function ns.CheckNow()
    ns.Recount("silent")
    return ns.Alert("manual", ns.missingOn)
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
    for _, pf in ipairs(ns.char.profiles) do
        for _, it in ipairs(pf.items) do
            ns.ItemName(it)
        end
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
    local it = ns.FindAny(itemID)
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

-- group / guild changes (old and new event names; unknown ones are skipped)
for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED", "RAID_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE" }) do
    ns.OnEvent(e, function()
        ns.Debounce("roster", 0.3, function()
            ns.Fire("roster")
        end)
    end)
end

ns.OnEvent("PLAYER_LOGOUT", function()
    ns.Fire("logout")
end)

-- ------------------------------------------------------------------- sharing
-- A share sends the list to a chat (item links everyone can click) and,
-- if wanted, the same list as addon data: another Bag Notebook asks its
-- player whether to import it as a new list.
local ADDON_PREFIX = "BagNotebook"
local SHARE_CHATS = { PARTY = "party", RAID = "raid", GUILD = "guild", WHISPER = "whisper" }

local function chat_send(...)
    local f = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(f) == "function" then
        return pcall(f, ...)
    end
    return false
end

local function addon_send(...)
    local f = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
    if type(f) == "function" then
        return pcall(f, ...)
    end
    return false
end

do
    local f = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if type(f) == "function" then
        pcall(f, ADDON_PREFIX)
    end
end

-- the first message goes out at once (inside the click), the rest spaced out
-- so the server never drops or throttles them
local outq, sending = {}, false
local function pump()
    local m = table.remove(outq, 1)
    if not m then
        sending = false
        return
    end
    if m.addon then
        addon_send(ADDON_PREFIX, m.text, m.chat, m.target)
    else
        chat_send(m.text, m.chat, nil, m.target)
    end
    ns.After(m.addon and 0.2 or 0.5, pump)
end
local function enqueue(m)
    outq[#outq + 1] = m
    if not sending then
        sending = true
        pump()
    end
end
ns.SendQueue = function()
    return outq
end

function ns.CanShareTo(chat)
    if chat == "PARTY" then
        if type(IsInGroup) == "function" then
            return IsInGroup() and true or false
        end
        return ((GetNumPartyMembers and GetNumPartyMembers()) or 0) > 0
    elseif chat == "RAID" then
        if type(IsInRaid) == "function" then
            return IsInRaid() and true or false
        end
        return ((GetNumRaidMembers and GetNumRaidMembers()) or 0) > 0
    elseif chat == "GUILD" then
        return (IsInGuild and IsInGuild()) and true or false
    elseif chat == "WHISPER" then
        return true
    end
    return false
end

local function short_name(n)
    if type(n) ~= "string" then
        return "?"
    end
    if type(Ambiguate) == "function" then
        local ok, v = pcall(Ambiguate, n, "none")
        if ok and type(v) == "string" then
            return v
        end
    end
    return (string.match(n, "^([^%-]+)")) or n
end
ns.ShortName = short_name

local function is_me(sender)
    local me = UnitName and UnitName("player")
    return me ~= nil and (short_name(sender) == me or sender == me)
end

-- chat lines for a list: a header and the items as links (" x5" when > 1)
function ns.ShareLines(pf)
    local lines = { "[Bag Notebook] " .. pf.name .. " (" .. ns.N(#pf.items) .. (#pf.items == 1 and " item):" or " items):") }
    local cur, shown = "", 0
    for _, it in ipairs(pf.items) do
        local name, link = ns.ItemName(it)
        local piece = (link or name) .. (it.need > 1 and (" x" .. ns.N(it.need)) or "")
        if cur ~= "" and #cur + 1 + #piece > 250 then
            if #lines >= 8 then
                break
            end
            lines[#lines + 1] = cur
            cur = ""
        end
        cur = (cur == "") and piece or (cur .. " " .. piece)
        shown = shown + 1
    end
    if cur ~= "" then
        lines[#lines + 1] = cur
    end
    if shown < #pf.items then
        lines[#lines + 1] = "...and " .. ns.N(#pf.items - shown) .. " more"
    end
    return lines
end

-- addon data: "1;<name>;<id>:<need>,<id>:<need>,..." split in 200-byte parts
-- sent as "<transfer>/<part>/<parts>/<data>"
local transfer = 0
function ns.SharePayload(pf)
    local parts = {}
    for _, it in ipairs(pf.items) do
        parts[#parts + 1] = ns.N(it.id) .. ":" .. ns.N(it.need) .. ((it.low or 0) > 0 and (":" .. ns.N(it.low)) or "")
    end
    local data = "1;" .. pf.name .. ";" .. table.concat(parts, ",")
    local chunks = {}
    for i = 1, #data, 200 do
        chunks[#chunks + 1] = string.sub(data, i, i + 199)
    end
    transfer = transfer + 1
    local tid = ns.N((time() % 100000) * 10 + transfer % 10)
    local out = {}
    for i, c in ipairs(chunks) do
        out[i] = tid .. "/" .. i .. "/" .. #chunks .. "/" .. c
    end
    return out
end

-- chat = PARTY / RAID / GUILD / WHISPER (target = player name)
function ns.Share(pf, chat, target)
    pf = pf or ns.Profile()
    if not pf then
        return false, "No list to share."
    end
    if #pf.items == 0 then
        return false, "This list is empty: add items first."
    end
    if not SHARE_CHATS[chat] then
        return false, "Pick where to send it."
    end
    if chat == "WHISPER" then
        target = ns.Trim(target)
        if target == "" or string.find(target, "[%s|]") or #target > 48 then
            return false, "Type the player's name (no spaces)."
        end
        if is_me(target) then
            return false, "That is you."
        end
    else
        target = nil
        if not ns.CanShareTo(chat) then
            return false, "You are not in a " .. SHARE_CHATS[chat] .. "."
        end
    end
    if #outq > 40 then
        return false, "Still sending the last share, wait a moment."
    end
    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local okL, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if okL and locked then
            return false, "The game blocks addon chat right now (boss fight or timed run). Try again after."
        end
    end
    local lines = ns.ShareLines(pf)
    for _, l in ipairs(lines) do
        enqueue({ text = l, chat = chat, target = target })
    end
    if ns.db.opts.shareData then
        for _, c in ipairs(ns.SharePayload(pf)) do
            enqueue({ text = c, chat = chat, target = target, addon = true })
        end
    end
    return true, "Sent \"" .. pf.name .. "\" to " .. (target or SHARE_CHATS[chat]) .. "."
end

-- receiving
local inbox, lastOffer = {}, {}
function ns.ReadShare(payload, sender)
    local ver, name, list = string.match(payload, "^(%d+);([^;]*);(.*)$")
    if ver ~= "1" then
        return nil
    end
    name = ns.CleanName(name)
    if name == "" then
        name = "Shared list"
    end
    local items, seen = {}, {}
    -- "<id>:<need>" or "<id>:<need>:<low>" (older versions ignore the low part)
    for id, need, low in string.gmatch(list, "(%d+):(%d+):?(%d*)") do
        id = valid_id(id)
        if id and not seen[id] and #items < ns.MAX_ITEMS then
            seen[id] = true
            local e = { id = id, need = num(need, 1, 1, ns.MAX_NEED, true) }
            local l = num(tonumber(low), 0, 0, ns.MAX_NEED, true)
            if l > 0 then
                e.low = l
            end
            items[#items + 1] = e
        end
    end
    if #items == 0 then
        return nil
    end
    return { name = name, items = items, sender = ns.CleanName(short_name(sender)) }
end

function ns.ImportShare(offer)
    if type(offer) ~= "table" or type(offer.items) ~= "table" then
        return false
    end
    if #ns.char.profiles >= ns.MAX_PROFILES then
        ns.Print("you have " .. ns.MAX_PROFILES .. " lists, delete one to import this.")
        return false
    end
    local pf = { name = "", on = true, alerts = true, items = clean_items(offer.items) }
    local base = offer.name
    if offer.sender and offer.sender ~= "" then
        base = ns.Cut(offer.name, 12) .. " " .. offer.sender
    end
    pf.name = ns.UniqueName(base, pf)
    table.insert(ns.char.profiles, pf)
    for _, it in ipairs(pf.items) do
        ns.ItemName(it)
    end
    ns.SelectProfile(#ns.char.profiles)
    ns.Print("imported the list \"" .. pf.name .. "\" (" .. ns.N(#pf.items) .. " items).")
    return true, pf
end

ns.OnEvent("CHAT_MSG_ADDON", function(prefix, text, channel, sender)
    if prefix ~= ADDON_PREFIX or type(text) ~= "string" or type(sender) ~= "string" then
        return
    end
    if not ns.char or not ns.db.opts.acceptShares or is_me(sender) then
        return
    end
    local tid, seq, total, body = string.match(text, "^(%d+)/(%d+)/(%d+)/(.*)$")
    seq, total = tonumber(seq), tonumber(total)
    if not tid or not seq or not total or total < 1 or total > 12 or seq < 1 or seq > total then
        return
    end
    local now = GetTime()
    for k, b in pairs(inbox) do
        if now - b.at > 60 then
            inbox[k] = nil
        end
    end
    local key = sender .. "#" .. tid
    local b = inbox[key]
    if not b then
        b = { parts = {}, n = 0, total = total, at = now }
        inbox[key] = b
    end
    if b.total ~= total or b.parts[seq] then
        return
    end
    b.parts[seq] = body
    b.n = b.n + 1
    if b.n < total then
        return
    end
    inbox[key] = nil
    local offer = ns.ReadShare(table.concat(b.parts), sender)
    if not offer then
        return
    end
    if lastOffer[sender] and now - lastOffer[sender] < 10 then
        return
    end
    lastOffer[sender] = now
    ns.Print(offer.sender .. " shared the list \"" .. offer.name .. "\" (" .. ns.N(#offer.items) .. " items) with you.")
    ns.Fire("shareoffer", offer)
end)

-- ------------------------------------------------------------ slash command
local HELP = {
    "|cffffffff/bnote|r  open or close the notebook",
    "|cffffffff/bnote notes|r, |cffffffff/bnote bag|r  open a tab",
    "|cffffffff/bnote check|r  check your bags now",
    "|cffffffff/bnote button|r  show or hide the floating button",
    "|cffffffff/bnote minimap|r  show or hide the minimap button",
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
        ns.CheckNow()
    elseif cmd == "button" then
        ns.db.ui.hidden = not ns.db.ui.hidden
        ns.Fire("options")
        ns.Print(ns.db.ui.hidden and "button hidden. |cffffffff/bnote button|r shows it again." or "button shown.")
    elseif cmd == "minimap" or cmd == "mm" then
        ns.db.ui.minimap = not ns.db.ui.minimap
        ns.Fire("options")
        ns.Print(ns.db.ui.minimap and "minimap button shown." or "minimap button hidden. |cffffffff/bnote minimap|r shows it again.")
    elseif cmd == "lock" or cmd == "unlock" then
        ns.db.ui.locked = (cmd == "lock")
        ns.Fire("options")
        ns.Print(ns.db.ui.locked and "buttons locked." or "buttons unlocked: drag them where you like.")
    elseif cmd == "reset" then
        ns.db.ui.button, ns.db.ui.window = nil, nil
        ns.db.ui.hidden = false
        ns.db.ui.minimap = true
        ns.db.ui.mmAngle = 200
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
-- Never rebind SlashCmdList itself (taints the secure slash dispatch);
-- only add our own key.
SlashCmdList["BAGNOTEBOOK"] = function(msg)
    ns.Safe("slash", ns.Slash, msg)
end
