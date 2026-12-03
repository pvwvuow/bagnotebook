-- Bag Notebook - Lang.lua: Persian mode.
-- English stays the default and is untouched. With the language on Persian, every text of
-- the addon's own windows is looked up in Lang_fa.lua, shaped (Persian letters need their
-- joined forms, the game does not do it) and shown in a Persian font. Nothing here can break
-- the addon: all of it runs protected, and a text that is not known simply stays English.
-- Chat lines, the middle-of-screen alert and the game's own chat font cannot show Persian,
-- they stay English.
local _, ns = ...
if type(ns) ~= 'table' then
    ns = _G.BagNotebook
end
local FA, Shape = ns.FA, ns.Shape
if type(ns) ~= 'table' or type(FA) ~= 'table' or type(Shape) ~= 'table' or type(Shape.line) ~= 'function' then
    return
end

local NL = string.char(10)
local BS = string.char(92)
local TANWIN = string.char(0xD9, 0x8B)
local FONT = 'Interface' .. BS .. 'AddOns' .. BS .. (ns.ADDON or 'BagNotebook') .. BS .. 'Fonts' .. BS .. 'WoWFAChat.ttf'

local L = {}
ns.Lang = L
L.FONT = FONT
local on = false
local reg = {} -- FontString -> record (false = leave alone)
local list = {} -- the records, in order
local edits = {} -- EditBox records
local mirrors = {} -- check row -> record
local mlist = {}
local probe
local strip, refresh_strip

-- calls a method that an older client may not have, never fails
local function m(o, name, ...)
    local f = o[name]
    if type(f) == 'function' then
        local ok, a, b, c = pcall(f, o, ...)
        if ok then
            return a, b, c
        end
    end
    return nil
end

local function tab(v)
    if type(v) == 'table' then
        return v
    end
    return nil
end

-- ------------------------------------------------------------ translating
local function time_fa(s)
    local out = {}
    for num, u in string.gmatch(s, '(%d+)(%a)') do
        local w = FA.UNIT[u]
        if not w then
            return s
        end
        out[#out + 1] = num .. ' ' .. w
    end
    if #out == 0 then
        return s
    end
    return table.concat(out, ' و ')
end

local translate
local function fill(tpl, caps)
    return (string.gsub(tpl, '{(%a?)(%d)}', function(k, n)
        local c = caps[tonumber(n)]
        if c == nil then
            return ''
        end
        if k == 't' then
            return time_fa(c)
        elseif k == 'T' then
            return translate(c) or c
        elseif k == 'm' then
            return FA.MON[c] or c
        end
        return c
    end))
end

local function run_list(tbl, en)
    for i = 1, #tbl do
        local e = tbl[i]
        local caps = { string.match(en, e[1]) }
        if caps[1] ~= nil then
            local t = e[2]
            if type(t) == 'function' then
                local ok, r = pcall(t, caps)
                if ok and type(r) == 'string' then
                    return r
                end
            else
                return fill(t, caps)
            end
        end
    end
    return nil
end

-- kind: nil = one of our own texts, 'raw' / 'item' = the player's own text (note and item
-- names): only the few fixed fallbacks are translated
translate = function(en, kind)
    if type(en) ~= 'string' or en == '' then
        return nil
    end
    if kind == 'raw' or kind == 'item' then
        return FA.S[en] or run_list(FA.PI, en)
    end
    return FA.D[en] or run_list(FA.P, en)
end
L.T = translate

-- ------------------------------------------------------------- shaping
local function shape1(s)
    s = string.gsub(s, TANWIN, '')
    local ok, r = pcall(Shape.line, s)
    if ok and type(r) == 'string' then
        return r
    end
    return s
end

local function shape(s)
    if not string.find(s, NL, 1, true) then
        return shape1(s)
    end
    local out = {}
    for line in string.gmatch(s .. NL, '(.-)' .. NL) do
        out[#out + 1] = (line == '') and '' or shape1(line)
    end
    return table.concat(out, NL)
end
L.shape = shape

local function width_of(size, logical)
    if not probe then
        probe = UIParent:CreateFontString(nil, 'ARTWORK')
        probe:SetAlpha(0)
        m(probe, 'SetWordWrap', false)
    end
    probe:SetFont(FONT, size or 12, '')
    probe:SetText(shape1(logical))
    return tonumber(probe:GetStringWidth()) or 0
end

-- break a (logical) text into lines of at most width pixels; new lines are kept
local function wrap(text, width, size)
    local lines = {}
    for para in string.gmatch(text .. NL, '(.-)' .. NL) do
        local cur = ''
        for word in string.gmatch(para, '%S+') do
            local try = (cur == '') and word or (cur .. ' ' .. word)
            if cur ~= '' and width_of(size, try) > width then
                lines[#lines + 1] = cur
                cur = word
            else
                cur = try
            end
        end
        lines[#lines + 1] = cur
    end
    return lines
end

local function wrapped_shape(fa, width, size)
    local okW, lines = pcall(wrap, fa, width, size)
    if not okW then
        return shape(fa)
    end
    local t = {}
    for i = 1, #lines do
        t[i] = (lines[i] == '') and '' or shape1(lines[i])
    end
    return table.concat(t, NL)
end

-- ---------------------------------------------------------- font strings
local function render(rec)
    local fs, en = rec.fs, rec.en
    if not on or type(en) ~= 'string' then
        rec.set(fs, en)
        return
    end
    local okT, fa = pcall(translate, en, rec.kind)
    if not okT or not fa then
        rec.set(fs, en) -- not known: stays as it is
        return
    end
    local out
    if rec.wrap then
        local w = tonumber(m(fs, 'GetWidth')) or 0
        if w > 30 then
            out = wrapped_shape(fa, w - 2, rec.size)
        end
    end
    rec.set(fs, out or shape(fa))
end

local function adopt(fs, kind)
    if type(fs) ~= 'table' then
        return nil
    end
    if reg[fs] ~= nil then
        return reg[fs] or nil
    end
    if type(fs.SetText) ~= 'function' then
        return nil
    end
    local rec = { fs = fs, kind = kind, set = fs.SetText }
    local cur = m(fs, 'GetText')
    rec.en = type(cur) == 'string' and cur or ''
    local font, size, flags = m(fs, 'GetFont')
    if font and size then
        rec.font, rec.size, rec.flags = font, size, flags
    end
    rec.just = m(fs, 'GetJustifyH') or 'LEFT'
    rec.wrap = m(fs, 'GetWordWrap') and true or false
    local np = tonumber(m(fs, 'GetNumPoints')) or 0
    local w = tonumber(m(fs, 'GetWidth')) or 0
    reg[fs] = rec
    list[#list + 1] = rec
    fs.SetText = function(self, t)
        rec.en = t
        render(rec)
    end
    if rec.size then
        m(fs, 'SetFont', FONT, rec.size, rec.flags or '')
    end
    if kind == nil and rec.just == 'LEFT' and (np >= 2 or w > 0) then
        m(fs, 'SetJustifyH', 'RIGHT')
    end
    if rec.wrap then
        m(fs, 'SetWordWrap', false) -- the lines are broken here, in the right order
    end
    render(rec)
    return rec
end

local function release(rec)
    local fs = rec.fs
    fs.SetText = nil
    if rec.font and rec.size then
        m(fs, 'SetFont', rec.font, rec.size, rec.flags or '')
    end
    m(fs, 'SetJustifyH', rec.just or 'LEFT')
    m(fs, 'SetWordWrap', rec.wrap)
    m(fs, 'SetText', rec.en)
    reg[fs] = nil
end

local function adopt_edit(eb)
    if edits[eb] ~= nil then
        return
    end
    local font, size, flags = m(eb, 'GetFont')
    if font and size then
        edits[eb] = { eb = eb, font = font, size = size, flags = flags }
        m(eb, 'SetFont', FONT, size, flags or '')
    else
        edits[eb] = false
    end
end

-- a check box row: the box goes to the right, the text next to it
local function apply_mirror(rec)
    local b, box = rec.b, rec.box
    box:ClearAllPoints()
    box:SetPoint('RIGHT', b, 'RIGHT', -rec.ind, 0)
    b.label:ClearAllPoints()
    b.label:SetPoint('RIGHT', box, 'LEFT', -8, 0)
    b.label:SetPoint('LEFT', b, 'LEFT', 2, 0)
    b.label:SetJustifyH('RIGHT')
end

local function unmirror(rec)
    local b, box = rec.b, rec.box
    box:ClearAllPoints()
    box:SetPoint('LEFT', b, 'LEFT', rec.ind, 0)
    b.label:ClearAllPoints()
    b.label:SetPoint('LEFT', box, 'RIGHT', 8, 0)
    b.label:SetPoint('RIGHT', b, 'RIGHT', -2, 0)
    b.label:SetJustifyH('LEFT')
end

local function mirror(b)
    if mirrors[b] ~= nil then
        return
    end
    local box
    for _, c in ipairs({ b:GetChildren() }) do
        box = c
        break
    end
    if not box then
        mirrors[b] = false
        return
    end
    local _, _, _, x = box:GetPoint(1)
    local rec = { b = b, box = box, ind = tonumber(x) or 0 }
    mirrors[b] = rec
    mlist[#mlist + 1] = rec
    apply_mirror(rec)
end

local function scan(f, depth)
    if type(f) ~= 'table' or (depth or 0) > 12 then
        return
    end
    local ot = f.GetObjectType and f:GetObjectType()
    if ot == 'FontString' then
        adopt(f)
        return
    end
    if ot == 'EditBox' then
        adopt_edit(f)
    end
    if f.isCheck and f.label then
        pcall(mirror, f)
    end
    if f.GetRegions then
        for _, r in ipairs({ f:GetRegions() }) do
            if type(r) == 'table' and r.GetObjectType and r:GetObjectType() == 'FontString' then
                adopt(r)
            end
        end
    end
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do
            scan(c, (depth or 0) + 1)
        end
    end
end

-- the texts that are the player's own (note titles, item names): font only
local function mark()
    local _, _, pages = ns.UI.Frames()
    if type(pages) == 'table' then
        local nlist = pages.notes and pages.notes.list
        for _, r in ipairs((nlist and nlist.rows) or {}) do
            adopt(r.title, 'raw')
            adopt(r.sub, 'raw')
        end
        local blist = pages.bag and pages.bag.list
        for _, r in ipairs((blist and blist.rows) or {}) do
            adopt(r.name, 'item')
        end
        local plist = pages.bag and pages.bag.profPanel and pages.bag.profPanel.list
        for _, r in ipairs((plist and plist.rows) or {}) do
            adopt(r.name, 'raw')
        end
    end
    local peek = _G.BagNotebookPeek
    for _, r in ipairs((peek and peek.rows) or {}) do
        adopt(r.name, 'item')
    end
    local _, rpop = ns.UI.ReminderQueue()
    if rpop then
        adopt(rpop.title, 'raw')
        adopt(rpop.body, 'raw')
    end
end

local function scan_all()
    mark()
    scan(_G.BagNotebookFrame)
    scan(_G.BagNotebookButton)
    scan(_G.BagNotebookMinimapButton)
    scan(_G.BagNotebookPeek)
    scan(_G.BagNotebookReminder)
end

-- ---------------------------------------------------------------- tooltips
local tipRecs = {}
local tipBusy = false

local function ours(f)
    local roots = { _G.BagNotebookFrame, _G.BagNotebookButton, _G.BagNotebookMinimapButton, _G.BagNotebookPeek, _G.BagNotebookReminder }
    local n = 0
    while type(f) == 'table' and n < 40 do
        for i = 1, 5 do
            if roots[i] ~= nil and roots[i] == f then
                return true
            end
        end
        f = f.GetParent and f:GetParent() or nil
        n = n + 1
    end
    return false
end

local function tip_restore()
    for i = #tipRecs, 1, -1 do
        local r = tipRecs[i]
        if r.font and r.size then
            m(r.fs, 'SetFont', r.font, r.size, r.flags or '')
        end
        m(r.fs, 'SetWordWrap', r.wrap)
        m(r.fs, 'SetJustifyH', r.just or 'LEFT')
        tipRecs[i] = nil
    end
end

local function tip_pass()
    if not on or tipBusy or not GameTooltip then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    local okO, owner = pcall(GameTooltip.GetOwner, GameTooltip)
    if not okO or not ours(owner) then
        return
    end
    local okN, n = pcall(GameTooltip.NumLines, GameTooltip)
    if not okN or type(n) ~= 'number' then
        return
    end
    local nm = GameTooltip:GetName() or 'GameTooltip'
    local changed = false
    for i = 1, n do
        local fs = tab(_G[nm .. 'TextLeft' .. i])
        if fs then
            local t = m(fs, 'GetText')
            local fa = type(t) == 'string' and translate(t)
            if fa then
                local font, size, flags = m(fs, 'GetFont')
                size = tonumber(size) or 12
                tipRecs[#tipRecs + 1] = { fs = fs, font = font, size = size, flags = flags, just = m(fs, 'GetJustifyH'), wrap = m(fs, 'GetWordWrap') and true or false }
                m(fs, 'SetFont', FONT, size, flags or '')
                m(fs, 'SetWordWrap', false)
                m(fs, 'SetJustifyH', 'RIGHT')
                fs:SetText(wrapped_shape(fa, 250, size))
                changed = true
            end
        end
    end
    if changed then
        tipBusy = true
        pcall(GameTooltip.Show, GameTooltip) -- lay it out again for the new texts
        tipBusy = false
    end
end

-- ----------------------------------------------------------------- popups
local POP = { BAGNOTEBOOK_DELETE_NOTE = true, BAGNOTEBOOK_DELETE_LIST = true, BAGNOTEBOOK_IMPORT = true }
local popRecs = {}
local popHooked = {}

local function find_dialog(which)
    if type(StaticPopup_FindVisible) == 'function' then
        local ok, d = pcall(StaticPopup_FindVisible, which)
        if ok and type(d) == 'table' then
            return d
        end
    end
    for i = 1, 4 do
        local f = tab(_G['StaticPopup' .. i])
        if f and f.which == which and f:IsShown() then
            return f
        end
    end
    return nil
end

local function pop_restore()
    for i = #popRecs, 1, -1 do
        local r = popRecs[i]
        if r.font and r.size then
            m(r.fs, 'SetFont', r.font, r.size, r.flags or '')
        end
        m(r.fs, 'SetWordWrap', r.wrap)
        popRecs[i] = nil
    end
end

local function pop_text(fs, width)
    if not fs then
        return
    end
    local t = m(fs, 'GetText')
    local fa = type(t) == 'string' and translate(t)
    if not fa then
        return
    end
    local font, size, flags = m(fs, 'GetFont')
    size = tonumber(size) or 14
    popRecs[#popRecs + 1] = { fs = fs, font = font, size = size, flags = flags, wrap = m(fs, 'GetWordWrap') and true or false }
    m(fs, 'SetFont', FONT, size, flags or '')
    m(fs, 'SetWordWrap', false)
    fs:SetText(wrapped_shape(fa, width, size))
end

local function popup_fix(which)
    local d = find_dialog(which)
    if not d then
        return
    end
    pop_restore()
    local nm = d.GetName and d:GetName()
    pop_text(tab(d.Text) or tab(d.text) or (nm and tab(_G[nm .. 'Text'])), 280)
    for i = 1, 2 do
        local b = tab(d['button' .. i]) or tab(d['Button' .. i]) or (nm and tab(_G[nm .. 'Button' .. i]))
        if b and b.GetFontString then
            pop_text(tab(b:GetFontString()), 100)
        end
    end
    if not popHooked[d] and d.HookScript then
        popHooked[d] = true
        d:HookScript('OnHide', pop_restore)
    end
end

-- ---------------------------------------------------------------- on / off
local fontChecked
local function norm(s)
    return string.lower((string.gsub(tostring(s), '/', BS)))
end
local function font_ok()
    if fontChecked ~= nil then
        return fontChecked
    end
    local ok, res = pcall(function()
        local t = UIParent:CreateFontString(nil, 'ARTWORK')
        local r = t:SetFont(FONT, 12, '')
        local gf = t:GetFont()
        if r == false then
            return false
        end
        if type(gf) == 'string' and norm(gf) ~= norm(FONT) then
            return false
        end
        return true
    end)
    fontChecked = (ok and res) and true or false
    return fontChecked
end

local EVENTS = { 'options', 'counts', 'items', 'notes', 'profiles', 'reminders', 'roster' }

local function enable()
    if on then
        return
    end
    on = true
    scan_all()
    for _, rec in ipairs(list) do
        render(rec)
    end
    for _, name in ipairs(EVENTS) do
        ns.Fire(name)
    end
end

local function disable()
    if not on then
        return
    end
    on = false
    for _, rec in ipairs(list) do
        release(rec)
    end
    list = {}
    for _, e in pairs(edits) do
        if e then
            m(e.eb, 'SetFont', e.font, e.size, e.flags or '')
        end
    end
    edits = {}
    for _, rec in ipairs(mlist) do
        pcall(unmirror, rec)
    end
    mlist, mirrors = {}, {}
    tip_restore()
    pop_restore()
    for _, name in ipairs(EVENTS) do
        ns.Fire(name)
    end
end

function L.IsOn()
    return on
end

function ns.GetLang()
    return (ns.db and ns.db.lang == 'fa') and 'fa' or 'en'
end

function ns.SetLang(code, quiet)
    if not ns.db then
        return false
    end
    code = (code == 'fa') and 'fa' or 'en'
    if code == 'fa' then
        if not font_ok() then
            if not quiet then
                ns.Print('the Persian font could not be loaded: staying in English.')
            end
            return false
        end
        ns.db.lang = 'fa'
        enable()
    else
        ns.db.lang = 'en'
        disable()
    end
    if refresh_strip then
        refresh_strip()
    end
    if not quiet then
        ns.Print(code == 'fa' and 'language: Persian' or 'language: English')
    end
    return true
end

-- ---------------------------------------------- the language row (settings)
local function build_strip()
    local _, _, pages = ns.UI.Frames()
    local p = pages and pages.settings
    if not p or strip then
        return
    end
    local UI = ns.UI
    strip = CreateFrame('Frame', nil, p)
    strip:SetSize(324, 24)
    strip:SetPoint('TOPLEFT', p, 'TOPLEFT', 0, 0)
    local lab = strip:CreateFontString(nil, 'OVERLAY')
    pcall(lab.SetFontObject, lab, _G.GameFontHighlightSmall)
    local c = UI.C.text
    lab:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    lab:SetJustifyH('LEFT')
    lab:SetPoint('LEFT', strip, 'LEFT', 2, 0)
    lab:SetText('Language')
    strip.bEn = UI.Button(strip, 'English', 84, 20, function()
        ns.SetLang('en')
    end)
    strip.bEn:SetPoint('RIGHT', strip, 'RIGHT', -92, 0)
    strip.bFa = UI.Button(strip, shape1('فارسی'), 84, 20, function()
        ns.SetLang('fa')
    end)
    strip.bFa:SetPoint('RIGHT', strip, 'RIGHT', -2, 0)
    reg[strip.bFa.label] = false -- always Persian, whatever the language is
    pcall(strip.bFa.label.SetFont, strip.bFa.label, FONT, 12, '')
    -- the settings list below starts under this row
    local sf = p.scroll
    if sf then
        local h = tonumber(sf:GetHeight()) or 0
        sf:ClearAllPoints()
        sf:SetPoint('TOPLEFT', p, 'TOPLEFT', 0, -26)
        if h > 60 then
            sf:SetHeight(h - 26)
        end
        if p.bodyH then
            p.bodyH = p.bodyH + 26
        end
        if p.SetOffset then
            p:SetOffset(0)
        end
    end
    refresh_strip()
end

refresh_strip = function()
    if not strip then
        return
    end
    local C = ns.UI.C
    local fa = ns.GetLang() == 'fa'
    strip.bEn:SetEdge(fa and C.line or C.accent)
    strip.bFa:SetEdge(fa and C.accent or C.line)
end

-- ----------------------------------------------------- hooks and commands
local function hook(tbl, name, fn)
    if type(tbl) == 'table' and type(tbl[name]) == 'function' then
        pcall(hooksecurefunc, tbl, name, fn)
    end
end

local function late(frame)
    return function()
        if on then
            pcall(function()
                mark()
                scan(frame())
            end)
        end
    end
end
hook(ns.UI, 'ShowPeek', late(function()
    return _G.BagNotebookPeek
end))
hook(ns.UI, 'NextReminderPopup', late(function()
    return _G.BagNotebookReminder
end))
hook(ns.UI, 'OpenLow', late(function()
    local _, _, pages = ns.UI.Frames()
    return pages and pages.bag and pages.bag.lowPanel
end))

if GameTooltip then
    pcall(hooksecurefunc, GameTooltip, 'Show', function()
        if on then
            pcall(tip_pass)
        end
    end)
    pcall(GameTooltip.HookScript, GameTooltip, 'OnHide', tip_restore)
    pcall(GameTooltip.HookScript, GameTooltip, 'OnTooltipCleared', tip_restore)
end
if type(StaticPopup_Show) == 'function' then
    pcall(hooksecurefunc, 'StaticPopup_Show', function(which)
        if on and POP[which] and not (InCombatLockdown and InCombatLockdown()) then
            pcall(popup_fix, which)
        end
    end)
end

local oldSlash = ns.Slash
if type(oldSlash) == 'function' then
    ns.Slash = function(msg)
        local c = string.lower(ns.Trim(msg))
        if c == 'fa' or c == 'farsi' or c == 'persian' then
            ns.SetLang('fa')
        elseif c == 'en' or c == 'english' then
            ns.SetLang('en')
        elseif c == 'lang' or c == 'language' then
            ns.UI.Open('settings')
        else
            oldSlash(msg)
            if c == 'help' or c == '?' then
                ns.Print('|cffffffff/bnote fa|r, |cffffffff/bnote en|r  Persian or English')
            end
        end
    end
end

ns.On('login', function()
    ns.Safe('language row', build_strip)
    if ns.db and ns.db.lang == 'fa' then
        ns.Safe('language', ns.SetLang, 'fa', true)
    end
end)
