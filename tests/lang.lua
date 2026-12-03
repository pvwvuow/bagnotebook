-- Persian mode tests on the fake client. Run from the addon folder: lua5.1 tests/lang.lua ./
local DIR = (arg and arg[1]) or './'
package.path = DIR .. 'tests/?.lua;' .. package.path
local M = dofile(DIR .. 'tests/mock.lua')
local BS = string.char(92)
local NLC = string.char(10)

local passed, failed = 0, 0
local function ok(cond, what)
    if cond then
        passed = passed + 1
    else
        failed = failed + 1
        print('FAIL: ' .. what)
    end
end
local function has(s, sub)
    return type(s) == 'string' and string.find(s, sub, 1, true) ~= nil
end
-- shaped Persian is made of presentation forms: their UTF-8 starts with the byte 0xEF
local function persian(s)
    return type(s) == 'string' and string.find(s, string.char(0xEF), 1, true) ~= nil
end

-- the fake client gets what Persian mode needs
local Obj = getmetatable(UIParent)
Obj.SetFont = function(self, f, s, fl)
    self.font, self.fsize, self.fflags = f, s, fl or ''
    return true
end
Obj.GetFont = function(self)
    return self.font or 'Fonts/FRIZQT__.TTF', self.fsize or 12, self.fflags or ''
end
Obj.SetJustifyH = function(self, j)
    self.just = j
end
Obj.GetJustifyH = function(self)
    return self.just or 'LEFT'
end
Obj.SetWordWrap = function(self, v)
    self.wrapv = v
end
Obj.GetWordWrap = function(self)
    if self.wrapv == nil then
        return true
    end
    return self.wrapv
end
Obj.GetStringWidth = function(self)
    return #self.text * 3
end
Obj.GetNumPoints = function(self)
    return #self.points
end
Obj.GetPoint = function(self, i)
    local q = self.points[i or 1]
    if q then
        return q[1], q[2], q[3], q[4], q[5]
    end
end
Obj.GetChildren = function(self)
    return unpack(self.children)
end
Obj.GetRegions = function(self)
    return
end
Obj.NumLines = function(self)
    return #(self.lines or {})
end
local tl = {}
for i = 1, 8 do
    tl[i] = M.new('FontString', GameTooltip, 'GameTooltipTextLeft' .. i)
end
GameTooltip.AddLine = function(self, t)
    self.lines = self.lines or {}
    table.insert(self.lines, t)
    tl[#self.lines].text = t
end

local function boot(ns)
    M.Load(DIR, ns)
    for _, f in ipairs({ 'Shape.lua', 'Lang_fa.lua', 'Lang.lua' }) do
        local chunk = assert(loadfile(DIR .. f))
        chunk('BagNotebook', ns)
    end
    M.Event('ADDON_LOADED', 'BagNotebook')
    M.items[6948] = { name = 'Hearthstone', quality = 1 }
    M.Event('PLAYER_LOGIN')
    M.Event('PLAYER_ENTERING_WORLD', true, false)
end

local ns = {}
boot(ns)
local win, btn, pages = ns.UI.Frames()
ok(ns.Lang and ns.FA and ns.Shape, 'Persian mode files loaded')
ok(ns.GetLang() == 'en', 'English by default')
ok(not ns.Lang.IsOn(), 'nothing is touched while English')
ok(pages.notes.new.label:GetText() == '+ New note' and rawget(pages.notes.new.label, 'SetText') == nil, 'English texts untouched')

-- ---------------------------------------------------------- the texts
local FA, T = ns.FA, ns.Lang.T
local dn = 0
for en, fa in pairs(FA.D) do
    dn = dn + 1
    ok(fa ~= '' and not has(fa, '@@') and not has(fa, '~'), 'text is finished: ' .. en)
end
for i, e in ipairs(FA.P) do
    ok(pcall(string.match, 'x', e[1]), 'pattern ' .. i .. ' compiles')
end
print('LANG dictionary: ' .. dn .. ' texts, ' .. #FA.P .. ' patterns')
ok(T('Done') == FA.D['Done'], 'exact text')
local r = T('in 12m 05s')
ok(r and has(r, '12') and has(r, '05') and not has(r, '12m'), 'time converted: ' .. tostring(r))
r = T('Edited 02 Dec 18:20')
ok(r and has(r, '02') and has(r, '18:20') and not has(r, 'Dec'), 'date converted: ' .. tostring(r))
r = T('All 7 packed')
ok(r and has(r, '7'), 'status all packed')
r = T('1 of 7 missing  |cffff9a1e2 low|r  (quiet: no alerts)')
ok(r and has(r, '|cffff9a1e2') and has(r, '|r') and not has(r, 'low') and not has(r, 'quiet'), 'status with both suffixes: ' .. tostring(r))
r = T('Reminder in 5m: Buy arrows')
ok(r and has(r, '5') and has(r, 'Buy arrows') and not has(r, '5m'), 'reminder line in the hover panel')
r = T('Sent "Default" to party.')
ok(r and has(r, 'Default') and has(r, 'Party'), 'share sent message')
ok(T('Hearthstone') == nil, 'an item name is never translated')
ok(T('Done', 'raw') == nil and T('Untitled note', 'raw') ~= nil, 'the player text: only the fixed fallbacks')
ok(T('Item #123', 'item') ~= nil and T('Unknown item #5', 'item') ~= nil, 'item fallbacks')

-- ---------------------------------------------------------- shaping
local S = ns.Shape
ok(S.line('abc 12') == 'abc 12', 'Latin passes through')
local BE = string.char(0xD8, 0xA8)
ok(S.line(BE .. BE) == string.char(0xEF, 0xBA, 0x90) .. string.char(0xEF, 0xBA, 0x91), 'two letters: final form first (visual order)')

-- ----------------------------------------------------- switch to Persian
ok(ns.SetLang('fa', true), 'switch to Persian')
ok(ns.GetLang() == 'fa' and ns.db.lang == 'fa' and ns.Lang.IsOn(), 'language saved')
local t = pages.notes.new.label:GetText()
ok(persian(t) and not has(t, 'New'), 'a button text is Persian')
ok(pages.notes.new.label.font == ns.Lang.FONT, 'in the Persian font')
ns.UI.Open('bag')
ok(persian(pages.bag.hint:GetText()), 'the hint is Persian')
ok(persian(pages.bag.check.label:GetText()), 'Check now is Persian')
ok(persian(pages.bag.prof.label:GetText()), 'list name button: List: Default')
ok(has(pages.bag.prof.label:GetText(), 'Default'), 'the list name stays')
ns.AddItem(6948)
local st = pages.bag.status:GetText()
ok(persian(st) and has(st, '1') and not has(st, 'missing'), 'the status line follows: ' .. tostring(st))
local row = pages.bag.list.rows[1]
ok(row.name:GetText() == 'Hearthstone', 'the item name stays as the game gives it')
ns.UI.AddItem(6948)
ok(persian(pages.bag.hint:GetText()), 'a message in the hint is Persian')
local old = pages.bag.hint:GetText()
pages.bag.add:SetText('')
pages.bag.add:Fire('OnEnterPressed')
ok(pages.bag.hint:GetText() ~= old and persian(pages.bag.hint:GetText()), 'an error message is Persian')
ns.UI.ToggleShare(true)
local sp = pages.bag.sharePanel
ok(has(sp.info:GetText(), NLC), 'a long text is broken into lines')
ok(persian(sp.title:GetText()) and has(sp.title:GetText(), 'Default'), 'share title')
ns.UI.ToggleShare(false)

-- settings: the language row, check boxes
ns.UI.Open('settings')
local c2 = pages.settings.checks[2]
ok(persian(pages.settings.checks[1].label:GetText()), 'a settings text is Persian')
local box = c2.children[1]
ok(box and box.points[1] and box.points[1][1] == 'RIGHT' and box.points[1][4] == -18, 'check box moved to the right side')
ok(pages.settings.bodyH > 346, 'the list still scrolls')

-- tooltips
GameTooltip:SetOwner(c2, 'ANCHOR_TOP')
GameTooltip:AddLine('Settings')
GameTooltip:AddLine('Hidden: open the notebook with /bnote or the minimap button.')
GameTooltip:Show()
ok(persian(tl[1]:GetText()) and persian(tl[2]:GetText()), 'tooltip lines are Persian')
ok(tl[1].font == ns.Lang.FONT, 'tooltip font')
GameTooltip:Hide()
ok(tl[1].font ~= ns.Lang.FONT, 'tooltip font put back when it closes')
GameTooltip:SetOwner(UIParent, 'ANCHOR_TOP')
GameTooltip:AddLine('Settings')
GameTooltip:Show()
ok(tl[1]:GetText() == 'Settings', 'a tooltip of something else is not touched')
GameTooltip:Hide()

-- popups
local dlg = M.new('Frame', UIParent, 'StaticPopup1')
dlg.which = 'BAGNOTEBOOK_DELETE_NOTE'
dlg.text = M.new('FontString', dlg, 'StaticPopup1Text')
dlg.text:SetText('Delete the note "Hi"?' .. NLC .. 'This can not be undone.')
StaticPopup_Show('BAGNOTEBOOK_DELETE_NOTE', 'Hi')
ok(persian(dlg.text:GetText()) and has(dlg.text:GetText(), 'Hi'), 'the delete popup is Persian: ' .. tostring(dlg.text:GetText()))

-- a reminder popup and the hover panel build late
ns.UI.ShowPeek(btn)
ok(_G.BagNotebookPeek and persian(_G.BagNotebookPeek.title:GetText()), 'the hover panel is Persian')
ns.UI.HidePeek()

-- the typed note: the editor gets the Persian font, the text is never touched
ns.UI.Open('notes')
pages.notes.new:Click()
pages.editor.body:Type('hello')
ok(pages.editor.body:GetText() == 'hello' and pages.editor.body.font == ns.Lang.FONT, 'the editor: own text untouched, Persian font')
pages.editor.back:Click()
ns.UI.Open('notes')
ok(pages.notes.list.rows[1].title:GetText() == 'hello', 'a note title stays as typed')

-- ----------------------------------------------------- back to English
ok(ns.SetLang('en', true), 'back to English')
ok(ns.db.lang == 'en' and not ns.Lang.IsOn(), 'language saved')
ok(pages.notes.new.label:GetText() == '+ New note', 'English text is back')
ok(rawget(pages.notes.new.label, 'SetText') == nil, 'nothing left on the font strings')
ok(c2.children[1].points[1][1] == 'LEFT', 'check box back on the left')
ok(pages.editor.body.font ~= ns.Lang.FONT, 'editor font put back')

-- ----------------------------------------------- a reload with Persian saved
BagNotebookDB = { lang = 'fa' }
M.timers, M.prints, M.events = {}, {}, {}
local ns2 = {}
boot(ns2)
ok(ns2.GetLang() == 'fa' and ns2.Lang.IsOn(), 'the saved language is applied at login')
local _, _, pg2 = ns2.UI.Frames()
ok(persian(pg2.notes.new.label:GetText()), 'texts are Persian after a reload')
ok(ns2.db.lang == 'fa', 'still saved')
SlashCmdList.BAGNOTEBOOK('en')
ok(ns2.GetLang() == 'en' and not ns2.Lang.IsOn(), '/bnote en')
SlashCmdList.BAGNOTEBOOK('fa')
ok(ns2.GetLang() == 'fa' and ns2.Lang.IsOn(), '/bnote fa')

-- ----------------------------------------- every text of the addon, listed
local function literals(path)
    local fh = assert(io.open(DIR .. path, 'rb'))
    local src = fh:read('*a')
    fh:close()
    local out, i, n = {}, 1, #src
    while i <= n do
        local c = string.sub(src, i, i)
        if c == '-' and string.sub(src, i, i + 1) == '--' then
            local e = string.find(src, NLC, i, true)
            i = (e or n) + 1
        elseif c == '"' then
            local j, buf = i + 1, {}
            while j <= n do
                local d = string.sub(src, j, j)
                if d == BS then
                    local e = string.sub(src, j + 1, j + 1)
                    buf[#buf + 1] = (e == 'n') and NLC or e
                    j = j + 2
                elseif d == '"' then
                    break
                else
                    buf[#buf + 1] = d
                    j = j + 1
                end
            end
            out[#out + 1] = table.concat(buf)
            i = j + 1
        else
            i = i + 1
        end
    end
    return out
end
local seen, missing = {}, {}
for _, path in ipairs({ 'UI.lua', 'Core.lua' }) do
    for _, s in ipairs(literals(path)) do
        if not seen[s] and string.find(s, '%a%a%a') and (string.find(s, '^%u%l') or string.find(s, '%a+ %a+')) and not string.find(s, '^Game') and not string.find(s, '^Interface') then
            seen[s] = true
            if not T(s) then
                missing[#missing + 1] = path .. ': ' .. (string.gsub(s, NLC, ' // '))
            end
        end
    end
end
print('LANG literals without a Persian text: ' .. #missing)
for _, s in ipairs(missing) do
    print('LANG   ' .. s)
end

ok(#ns.errors == 0, 'no internal errors: ' .. table.concat(ns.errors, ' / '))
ok(#ns2.errors == 0, 'no internal errors after the reload: ' .. table.concat(ns2.errors, ' / '))
print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then
    os.exit(1)
end
