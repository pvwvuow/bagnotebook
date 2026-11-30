-- Bag Notebook - UI.lua: the floating button and the window.
-- Window = Notes tab (list + editor), Bag list tab (packing list + "From bags"
-- picker) and a Settings page behind the gear. Plain frames only, no XML and no
-- Blizzard templates, so it looks and works the same on every client.

local _, ns = ...
if type(ns) ~= "table" then
    ns = _G.BagNotebook
end

local UI = {}
ns.UI = UI

local C = {
    bg = { 0.055, 0.058, 0.07, 0.95 },
    head = { 0.09, 0.095, 0.115, 1 },
    field = { 0.03, 0.032, 0.04, 0.9 },
    btn = { 0.14, 0.145, 0.17, 1 },
    line = { 1, 1, 1, 0.09 },
    accent = { 1, 0.784, 0.25, 1 },
    text = { 0.93, 0.93, 0.94, 1 },
    muted = { 0.58, 0.6, 0.65, 1 },
    red = { 1, 0.38, 0.38, 1 },
    green = { 0.36, 0.88, 0.47, 1 },
    orange = { 1, 0.6, 0.12, 1 },
    track = { 1, 1, 1, 0.05 },
    thumb = { 1, 1, 1, 0.28 },
}
UI.C = C

local W, H = 340, 440 -- window
local CW, CH = 324, 372 -- content area
local BOOK_ICON = "Interface\\Icons\\INV_Misc_Book_09"

-- ------------------------------------------------------------------ widgets
local function tex(parent, layer, c, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    if c then
        t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
    end
    return t
end

local function set_font(obj, name)
    local fo = _G[name]
    if fo then
        obj:SetFontObject(fo)
    else
        obj:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    end
end

local function text(parent, font, c, justify, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    set_font(fs, font or "GameFontHighlightSmall")
    c = c or C.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function border(f, c)
    c = c or C.line
    f.edges = {}
    for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = tex(f, "BORDER", c)
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT")
            t:SetPoint(side .. "RIGHT")
            t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side)
            t:SetPoint("BOTTOM" .. side)
            t:SetWidth(1)
        end
        f.edges[i] = t
    end
    f.SetEdge = function(self, cc)
        for _, t in ipairs(self.edges) do
            t:SetColorTexture(cc[1], cc[2], cc[3], cc[4] or 1)
        end
    end
end

local function tip(f, title, body)
    f:HookScript("OnEnter", function(self)
        if not GameTooltip then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(title, 1, 1, 1)
        if body then
            GameTooltip:AddLine(body, 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    f:HookScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
end

function UI.Button(parent, label, w, h, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.bg = tex(b, "BACKGROUND", C.btn)
    b.bg:SetAllPoints()
    border(b)
    local hl = tex(b, "HIGHLIGHT", C.accent, 0.12)
    hl:SetAllPoints()
    b.label = text(b, "GameFontHighlightSmall", C.text, "CENTER")
    b.label:SetPoint("LEFT", b, "LEFT", 3, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", -3, 0)
    b.label:SetText(label)
    b:SetScript("OnClick", function(self, button)
        if onClick then
            ns.Safe("click", onClick, self, button)
        end
    end)
    b:SetScript("OnDisable", function(self)
        self.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    end)
    b:SetScript("OnEnable", function(self)
        self.label:SetTextColor(C.text[1], C.text[2], C.text[3])
    end)
    return b
end

function UI.Edit(parent, w, h, placeholder, maxLetters)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(w, h)
    e:SetAutoFocus(false)
    set_font(e, "ChatFontNormal")
    e:SetTextColor(C.text[1], C.text[2], C.text[3])
    e:SetTextInsets(6, 6, 0, 0)
    if maxLetters then
        e:SetMaxLetters(maxLetters)
    end
    local bg = tex(e, "BACKGROUND", C.field)
    bg:SetAllPoints()
    border(e)
    e.ph = text(e, "GameFontDisableSmall", C.muted)
    e.ph:SetPoint("LEFT", e, "LEFT", 7, 0)
    e.ph:SetPoint("RIGHT", e, "RIGHT", -6, 0)
    e.ph:SetText(placeholder or "")
    local function ph()
        e.ph:SetShown(e:GetText() == "" and not e:HasFocus())
    end
    e.UpdatePlaceholder = ph
    e:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    e:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    e:SetScript("OnEditFocusGained", function(self)
        self:SetEdge(C.accent)
        ph()
    end)
    e:SetScript("OnEditFocusLost", function(self)
        self:SetEdge(C.line)
        self:HighlightText(0, 0)
        ph()
    end)
    e:SetScript("OnTextChanged", ph)
    ph()
    return e
end

-- vertical scroll bar: onChange(value) when the player drags it
function UI.Bar(parent, h, onChange)
    local s = CreateFrame("Slider", nil, parent)
    s:SetSize(6, h)
    pcall(s.SetOrientation, s, "VERTICAL")
    s:EnableMouse(true)
    local track = tex(s, "BACKGROUND", C.track)
    track:SetAllPoints()
    local thumb = tex(s, "OVERLAY", C.thumb)
    thumb:SetSize(6, 30)
    if not pcall(s.SetThumbTexture, s, thumb) then
        pcall(s.SetThumbTexture, s, "Interface\\Buttons\\WHITE8X8")
    end
    s.thumb = thumb
    s:SetMinMaxValues(0, 0)
    pcall(s.SetValueStep, s, 1)
    pcall(s.SetObeyStepOnDrag, s, true)
    s:SetValue(0)
    local quiet = false
    s:SetScript("OnValueChanged", function(_, v)
        if not quiet then
            ns.Safe("bar", onChange, v)
        end
    end)
    -- max = scroll range, value = position, frac = visible part (thumb size)
    s.Set = function(self, max, value, frac)
        max = math.max(0, tonumber(max) or 0)
        quiet = true
        self:SetMinMaxValues(0, max)
        self:SetValue(math.min(max, math.max(0, tonumber(value) or 0)))
        quiet = false
        if frac then
            thumb:SetHeight(math.max(18, math.min(h, h * frac)))
        end
        self:SetShown(max > 0)
    end
    s:Hide()
    return s
end

-- a list with a fixed pool of rows: make(list, width) -> row, fill(row, item, index)
function UI.List(parent, w, h, rowH, make, fill)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f.data, f.rows, f.offset = {}, {}, 0
    f.visible = math.max(1, math.floor(h / rowH))
    f.bar = UI.Bar(f, h, function(v)
        f:SetOffset(math.floor((tonumber(v) or 0) + 0.5), true)
    end)
    f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    for i = 1, f.visible do
        local r = make(f, w - 10)
        r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(i - 1) * rowH)
        r:Hide()
        f.rows[i] = r
    end
    f.empty = text(f, "GameFontDisable", C.muted, "CENTER")
    f.empty:SetPoint("CENTER", f, "CENTER", -5, 0)
    f.empty:SetWidth(w - 40)
    f.empty:SetWordWrap(true)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        local step = (IsShiftKeyDown and IsShiftKeyDown()) and self.visible or 1
        self:SetOffset(self.offset - delta * step)
    end)
    function f:SetOffset(v, fromBar)
        local max = math.max(0, #self.data - self.visible)
        v = math.floor(math.max(0, math.min(max, tonumber(v) or 0)))
        self.offset = v
        if not fromBar then
            self.bar:Set(max, v, self.visible / math.max(1, #self.data))
        end
        self:Redraw()
    end
    function f:SetData(list, emptyText)
        self.data = list or {}
        self.empty:SetText(emptyText or "")
        self.empty:SetShown(#self.data == 0)
        self:SetOffset(self.offset)
    end
    function f:Redraw()
        for i, r in ipairs(self.rows) do
            local item = self.data[self.offset + i]
            if item ~= nil then
                r.item = item
                ns.Safe("row", fill, r, item, self.offset + i)
                r:Show()
            else
                r.item = nil
                r:Hide()
            end
        end
    end
    function f:ScrollToEnd()
        self:SetOffset(#self.data)
    end
    return f
end

local function check(parent, w, label, desc, get, set, indent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 22)
    local box = CreateFrame("Frame", nil, b)
    box:SetSize(14, 14)
    box:SetPoint("LEFT", b, "LEFT", indent or 0, 0)
    local bg = tex(box, "BACKGROUND", C.field)
    bg:SetAllPoints()
    border(box)
    local mark = tex(box, "ARTWORK", C.accent)
    mark:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
    local hl = tex(b, "HIGHLIGHT", C.accent, 0.06)
    hl:SetAllPoints()
    b.label = text(b, "GameFontHighlightSmall", C.text)
    b.label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", -2, 0)
    b.label:SetText(label)
    if desc then
        tip(b, label, desc)
    end
    b.isCheck = true
    b.Update = function(self)
        local on = get() and true or false
        local dim = self.dimmed and self.dimmed() or false
        mark:SetShown(on)
        mark:SetAlpha(dim and 0.35 or 1)
        local c = dim and C.muted or C.text
        self.label:SetTextColor(c[1], c[2], c[3])
    end
    b:SetScript("OnClick", function(self)
        ns.Safe("option", set, not get())
        ns.Fire("options")
    end)
    return b
end

-- ---------------------------------------------------------- positions
-- saved as a fraction of the screen (survives resolution and UI scale changes)
local function clamp01(v)
    return math.max(0, math.min(1, v))
end

local function screen()
    local s = UIParent:GetEffectiveScale()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if not s or not w or not h or s <= 0 or w <= 0 or h <= 0 then
        return nil
    end
    return w * s, h * s
end

local function save_pos(f, key)
    local cx, cy = f:GetCenter()
    local sw, sh = screen()
    local s = f:GetEffectiveScale()
    if not cx or not cy or not sw or not s or s <= 0 then
        return
    end
    ns.db.ui[key] = { x = clamp01(cx * s / sw), y = clamp01(cy * s / sh) }
end

local function apply_pos(f, key, dx, dy)
    f:ClearAllPoints()
    local p = ns.db.ui[key]
    local sw, sh = screen()
    local s = f:GetEffectiveScale()
    if p and sw and s and s > 0 then
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p.x * sw / s, p.y * sh / s)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", dx or 0, dy or 0)
    end
end

local function make_movable(f, handle, key, canMove, dx, dy)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function()
        if canMove and not canMove() then
            return
        end
        f.moving = true
        f:StartMoving()
    end)
    handle:SetScript("OnDragStop", function()
        if not f.moving then
            return
        end
        f.moving = false
        f:StopMovingOrSizing()
        if f.SetUserPlaced then
            pcall(f.SetUserPlaced, f, false)
        end
        save_pos(f, key)
        apply_pos(f, key, dx, dy)
        f.draggedAt = GetTime()
    end)
    f:HookScript("OnHide", function()
        if f.moving then
            f.moving = false
            f:StopMovingOrSizing()
            save_pos(f, key)
        end
    end)
end

-- ------------------------------------------------------------- state
local win, btn, mm -- mm = the minimap button
local pages = {}
local view = "notes" -- notes / editor / bag / settings
local editing = nil -- the note open in the editor
local tabs = {}
UI.state = function()
    return view, editing
end

local function cursor_item()
    if type(GetCursorInfo) ~= "function" then
        return nil
    end
    local kind, id, link = GetCursorInfo()
    if kind ~= "item" then
        return nil
    end
    return tonumber(id) or ns.LinkID(link)
end

local hint_token = 0
local function hint(msg, bad)
    local p = pages.bag
    if not p then
        if msg then
            ns.Print(msg)
        end
        return
    end
    hint_token = hint_token + 1
    local t = hint_token
    if msg then
        local c = bad and C.red or C.green
        p.hint:SetTextColor(c[1], c[2], c[3])
        p.hint:SetText(msg)
        ns.After(5, function()
            if t == hint_token then
                hint(nil)
            end
        end)
    else
        p.hint:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        p.hint:SetText("Drag items onto the list, or use From bags. - and + set how many.")
    end
end

-- add an item from any source; tells the player what happened
function UI.AddItem(id)
    local ok, msg, it = ns.AddItem(id)
    if ok then
        local name = ns.ItemName(it)
        hint("Added " .. name .. ".")
        if not (win and win:IsShown() and view == "bag") then
            ns.Print("added " .. name .. " to your bag list.")
        end
        if pages.bag and pages.bag.list then
            pages.bag.list:ScrollToEnd()
        end
    else
        hint(msg, true)
        if not (win and win:IsShown() and view == "bag") then
            ns.Print(msg)
        end
    end
    return ok
end

-- the item on the cursor (dragged from a bag) goes on the list; the item
-- itself stays where it was
local function take_cursor()
    local id = cursor_item()
    if not id then
        return false
    end
    if ClearCursor then
        ClearCursor()
    end
    UI.AddItem(id)
    return true
end
UI.TakeCursor = take_cursor

local function drop_target(f)
    f:EnableMouse(true)
    f:SetScript("OnReceiveDrag", take_cursor)
    f:HookScript("OnMouseUp", function()
        if cursor_item() then
            take_cursor()
        end
    end)
end

-- ----------------------------------------------------------- notes pages
local finish_edit, open_note, show

local function build_notes(p)
    p.new = UI.Button(p, "+ New note", 92, 22, function()
        local n, err = ns.NewNote()
        if not n then
            ns.Print(err)
            return
        end
        open_note(n.id, true)
    end)
    p.new:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    p.search = UI.Edit(p, CW - 98, 22, "Search notes", 60)
    p.search:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    p.search:HookScript("OnTextChanged", function()
        p.list.offset = 0
        UI.RefreshNotes()
    end)
    p.list = UI.List(p, CW, CH - 30, 38, function(list, w)
        local r = CreateFrame("Button", nil, list)
        r:SetSize(w, 36)
        local hl = tex(r, "HIGHLIGHT", C.accent, 0.07)
        hl:SetAllPoints()
        local sep = tex(r, "BORDER", C.line)
        sep:SetPoint("BOTTOMLEFT")
        sep:SetPoint("BOTTOMRIGHT")
        sep:SetHeight(1)
        r.title = text(r, "GameFontHighlight", C.text)
        r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 6, -4)
        r.title:SetPoint("RIGHT", r, "RIGHT", -86, 0)
        r.date = text(r, "GameFontDisableSmall", C.muted, "RIGHT")
        r.date:SetPoint("TOPRIGHT", r, "TOPRIGHT", -4, -5)
        r.date:SetWidth(80)
        r.sub = text(r, "GameFontDisableSmall", C.muted)
        r.sub:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 6, 5)
        r.sub:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        r:SetScript("OnClick", function(self)
            if self.item then
                open_note(self.item.id)
            end
        end)
        return r
    end, function(r, n)
        r.title:SetText(ns.NoteTitle(n))
        if n.remindAt then
            r.date:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
            r.date:SetText("in " .. ns.FormatLeft(n.remindAt - time()))
        else
            r.date:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            r.date:SetText((n.updated or 0) > 0 and date("%d %b %H:%M", n.updated) or "")
        end
        local pv = ns.NotePreview(n)
        r.sub:SetText(pv ~= "" and pv or " ")
    end)
    p.list:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -30)
end

function UI.RefreshNotes()
    local p = pages.notes
    if not p then
        return
    end
    local filter = p.search:GetText()
    local data = ns.NotesSorted(filter)
    local empty
    if #ns.db.notes == 0 then
        empty = "No notes yet.\nClick + New note to write one."
    else
        empty = "No note has \"" .. ns.Plain(filter) .. "\" in it."
    end
    p.list:SetData(data, empty)
end

local remMsgToken = 0
local function build_editor(p)
    p.back = UI.Button(p, "< Notes", 62, 22, function()
        show("notes")
    end)
    p.back:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    p.del = UI.Button(p, "Delete", 58, 22, function()
        if not editing then
            return
        end
        if ns.NoteIsEmpty(editing) then
            ns.DeleteNote(editing.id)
            editing = nil
            show("notes")
            return
        end
        if StaticPopupDialogs and StaticPopup_Show then
            StaticPopup_Show("BAGNOTEBOOK_DELETE_NOTE", ns.Cut(ns.NoteTitle(editing), 60), nil, editing.id)
        else
            ns.DeleteNote(editing.id)
            editing = nil
            show("notes")
        end
    end)
    p.del:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    p.rem = UI.Button(p, "Remind", 56, 22, function()
        UI.ToggleRemind()
    end)
    p.rem:SetPoint("RIGHT", p.del, "LEFT", -6, 0)
    tip(p.rem, "Timer / reminder", "Get reminded about this note in some minutes or at a time.")
    p.title = UI.Edit(p, CW - 62 - 58 - 56 - 18, 22, "Title (optional)", ns.MAX_TITLE)
    p.title:SetPoint("TOPLEFT", p.back, "TOPRIGHT", 6, 0)
    p.title:HookScript("OnTextChanged", function(self, user)
        if user and editing then
            editing.title = self:GetText()
            editing.updated = time()
            p.saved:SetText("Saved")
        end
    end)
    local toBody = function()
        p.body:SetFocus()
    end
    p.title:SetScript("OnEnterPressed", toBody)
    p.title:SetScript("OnTabPressed", toBody)

    local box = CreateFrame("Frame", nil, p)
    box:SetSize(CW, CH - 30 - 20)
    box:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -30)
    local bg = tex(box, "BACKGROUND", C.field)
    bg:SetAllPoints()
    border(box)
    p.box = box

    local sfw, sfh = CW - 22, CH - 30 - 20 - 10
    local sf = CreateFrame("ScrollFrame", nil, box)
    sf:SetSize(sfw, sfh)
    sf:SetPoint("TOPLEFT", box, "TOPLEFT", 7, -5)
    p.sf = sf
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetWidth(sfw)
    eb:SetHeight(sfh)
    eb:SetMaxLetters(ns.MAX_BODY)
    set_font(eb, "ChatFontNormal")
    eb:SetTextColor(C.text[1], C.text[2], C.text[3])
    eb:SetTextInsets(0, 0, 2, 2)
    sf:SetScrollChild(eb)
    p.body = eb

    p.bar = UI.Bar(box, sfh, function(v)
        sf:SetVerticalScroll(v)
    end)
    p.bar:SetPoint("TOPRIGHT", box, "TOPRIGHT", -4, -5)
    local function bar()
        local range = tonumber(sf:GetVerticalScrollRange()) or 0
        local total = range + sfh
        p.bar:Set(range, sf:GetVerticalScroll(), sfh / math.max(1, total))
    end
    p.UpdateBar = bar
    local function ensure_cursor()
        if not eb.curY then
            return
        end
        local range = tonumber(sf:GetVerticalScrollRange()) or 0
        local cur = tonumber(sf:GetVerticalScroll()) or 0
        local top, h = eb.curY, eb.curH or 14
        if top < cur then
            cur = top
        elseif top + h > cur + sfh then
            cur = top + h - sfh
        end
        cur = math.max(0, math.min(range, cur))
        sf:SetVerticalScroll(cur)
        bar()
    end
    eb:SetScript("OnCursorChanged", function(_, _, y, _, h)
        eb.curY = -(tonumber(y) or 0)
        eb.curH = tonumber(h) or 14
        ensure_cursor()
        -- the scroll range is updated one frame later: look again then
        ns.After(0, ensure_cursor)
    end)
    eb:SetScript("OnTextChanged", function(self, user)
        if user and editing then
            editing.body = self:GetText()
            editing.updated = time()
            p.saved:SetText("Saved")
        end
        p.count:SetText(ns.N(self:GetNumLetters()) .. " / " .. ns.N(ns.MAX_BODY))
        sf:UpdateScrollChildRect()
        bar()
    end)
    eb:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    eb:SetScript("OnTabPressed", function(self)
        self:Insert("    ")
    end)
    sf:SetScript("OnScrollRangeChanged", bar)
    sf:SetScript("OnVerticalScroll", bar)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, delta)
        local range = tonumber(sf:GetVerticalScrollRange()) or 0
        local v = (tonumber(sf:GetVerticalScroll()) or 0) - delta * 28
        sf:SetVerticalScroll(math.max(0, math.min(range, v)))
        bar()
    end)
    -- a click on the empty part of the page puts the cursor in the text
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function()
        eb:SetFocus()
        pcall(eb.SetCursorPosition, eb, eb:GetNumLetters())
    end)
    sf:EnableMouse(true)
    sf:SetScript("OnMouseDown", function()
        eb:SetFocus()
    end)

    p.saved = text(p, "GameFontDisableSmall", C.muted)
    p.saved:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 2, 3)
    p.saved:SetWidth(96)
    p.count = text(p, "GameFontDisableSmall", C.muted, "RIGHT")
    p.count:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -2, 3)
    p.remText = text(p, "GameFontHighlightSmall", C.accent, "CENTER")
    p.remText:SetPoint("BOTTOM", p, "BOTTOM", 0, 3)
    p.remText:SetWidth(150)

    -- the reminder panel (over the top of the page)
    local pr = CreateFrame("Frame", nil, p)
    pr:SetSize(CW, 118)
    pr:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -28)
    pr:SetFrameLevel(p:GetFrameLevel() + 20)
    pr:EnableMouse(true)
    local prbg = tex(pr, "BACKGROUND", C.head, 1)
    prbg:SetAllPoints()
    border(pr, C.accent)
    pr.head = text(pr, "GameFontNormal", C.accent)
    pr.head:SetPoint("TOPLEFT", pr, "TOPLEFT", 8, -8)
    pr.head:SetText("Remind me about this note")
    pr.done = UI.Button(pr, "Done", 50, 20, function()
        UI.ToggleRemind(false)
    end)
    pr.done:SetPoint("TOPRIGHT", pr, "TOPRIGHT", -6, -5)
    local function lbl(t, x, y)
        local fs = text(pr, "GameFontHighlightSmall", C.text)
        fs:SetPoint("TOPLEFT", pr, "TOPLEFT", x, y)
        fs:SetText(t)
        return fs
    end
    lbl("In", 8, -38)
    pr.mins = UI.Edit(pr, 40, 20, "min", 5)
    pr.mins:SetPoint("TOPLEFT", pr, "TOPLEFT", 26, -33)
    if pr.mins.SetNumeric then
        pcall(pr.mins.SetNumeric, pr.mins, true)
    end
    lbl("min", 70, -38)
    local function result(ok, err)
        if ok then
            pr.msg = nil
            remMsgToken = remMsgToken + 1
            pr.mins:ClearFocus()
            pr.clock:ClearFocus()
            UI.RefreshReminder()
        else
            UI.RemindMessage(err)
        end
    end
    local function start(m)
        if editing then
            result(ns.StartTimer(editing.id, m))
        end
    end
    pr.start = UI.Button(pr, "Start", 44, 20, function()
        start(pr.mins:GetText())
    end)
    pr.start:SetPoint("TOPLEFT", pr, "TOPLEFT", 96, -33)
    pr.mins:SetScript("OnEnterPressed", function()
        start(pr.mins:GetText())
    end)
    local x = 146
    for _, pre in ipairs({ { "5m", 5 }, { "15m", 15 }, { "30m", 30 }, { "1h", 60 } }) do
        local b = UI.Button(pr, pre[1], 40, 20, function()
            start(pre[2])
        end)
        b:SetPoint("TOPLEFT", pr, "TOPLEFT", x, -33)
        x = x + 43
    end
    lbl("At", 8, -64)
    pr.clock = UI.Edit(pr, 52, 20, "21:30", 5)
    pr.clock:SetPoint("TOPLEFT", pr, "TOPLEFT", 26, -59)
    local function at()
        if editing then
            result(ns.SetClock(editing.id, pr.clock:GetText()))
        end
    end
    pr.set = UI.Button(pr, "Set", 40, 20, at)
    pr.set:SetPoint("TOPLEFT", pr, "TOPLEFT", 82, -59)
    pr.clock:SetScript("OnEnterPressed", at)
    local h = lbl("24-hour time, your computer's clock", 128, -64)
    h:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    pr.status = text(pr, "GameFontHighlightSmall", C.muted)
    pr.status:SetPoint("BOTTOMLEFT", pr, "BOTTOMLEFT", 8, 10)
    pr.status:SetWidth(CW - 90)
    pr.clear = UI.Button(pr, "Clear", 56, 20, function()
        if editing then
            ns.ClearReminder(editing.id)
            UI.RefreshReminder()
        end
    end)
    pr.clear:SetPoint("BOTTOMRIGHT", pr, "BOTTOMRIGHT", -6, 6)
    pr:Hide()
    p.remPanel = pr
end

function UI.RemindMessage(msg)
    local p = pages.editor
    if not p then
        return
    end
    remMsgToken = remMsgToken + 1
    local t = remMsgToken
    p.remPanel.msg = msg
    UI.RefreshReminder()
    ns.After(4, function()
        if t == remMsgToken then
            p.remPanel.msg = nil
            UI.RefreshReminder()
        end
    end)
end

function UI.RefreshReminder()
    local p = pages.editor
    if not p then
        return
    end
    local n = editing
    local at = n and n.remindAt
    if at then
        local left = ns.FormatLeft(at - time(), true)
        p.remText:SetText("Reminder in " .. left)
        p.rem:SetEdge(C.accent)
    else
        p.remText:SetText("")
        p.rem:SetEdge(C.line)
    end
    local pr = p.remPanel
    if pr:IsShown() then
        if pr.msg then
            pr.status:SetTextColor(C.red[1], C.red[2], C.red[3])
            pr.status:SetText(pr.msg)
        elseif at then
            pr.status:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
            pr.status:SetText("Reminds you in " .. ns.FormatLeft(at - time(), true) .. "  (at " .. date("%H:%M", at) .. ")")
        else
            pr.status:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            pr.status:SetText("No reminder set.")
        end
        pr.clear:SetEnabled(at ~= nil)
    end
end

function UI.ToggleRemind(want)
    local p = pages.editor
    if not p then
        return
    end
    local pr = p.remPanel
    if want == nil then
        want = not pr:IsShown()
    end
    if not want then
        pr.mins:ClearFocus()
        pr.clock:ClearFocus()
    end
    pr.msg = nil
    pr:SetShown(want and true or false)
    UI.RefreshReminder()
end

open_note = function(id, focusBody)
    local n = ns.GetNote(id)
    if not n then
        show("notes")
        return
    end
    if editing and editing ~= n then
        finish_edit()
    end
    editing = n
    local p = pages.editor
    show("editor")
    p.title:SetText(n.title)
    p.body:SetText(n.body)
    p.title:UpdatePlaceholder()
    p.saved:SetText((n.updated or 0) > 0 and ("Edited " .. date("%d %b %H:%M", n.updated)) or "")
    p.count:SetText(ns.N(p.body:GetNumLetters()) .. " / " .. ns.N(ns.MAX_BODY))
    pcall(p.body.SetCursorPosition, p.body, 0)
    p.sf:SetVerticalScroll(0)
    p.sf:UpdateScrollChildRect()
    p.UpdateBar()
    UI.ToggleRemind(false)
    if focusBody or ns.Trim(n.body) == "" then
        p.body:SetFocus()
    end
end
UI.OpenNote = open_note

-- leave the editor: the text is saved on every key already; an empty new
-- note is not kept
finish_edit = function()
    local p = pages.editor
    if p then
        p.title:ClearFocus()
        p.body:ClearFocus()
        if p.remPanel:IsShown() then
            UI.ToggleRemind(false)
        end
    end
    if editing then
        local n = editing
        editing = nil
        if p then
            -- the boxes are the truth (covers a client that skipped a change event)
            local t, b = p.title:GetText(), p.body:GetText()
            if type(t) == "string" and type(b) == "string" and (t ~= n.title or b ~= n.body) then
                n.title, n.body, n.updated = t, b, time()
            end
        end
        if ns.NoteIsEmpty(n) then
            ns.DeleteNote(n.id)
        end
    end
end
UI.FinishEdit = finish_edit

-- -------------------------------------------------------------- bag page
local STATE_LABEL = { active = "Active", quiet = "Quiet", off = "Off" }
local STATE_COLOR = { active = C.green, quiet = C.accent, off = C.muted }
UI.STATE_LABEL = STATE_LABEL

local function build_bag(p)
    p.prof = UI.Button(p, "", CW - 72 - 62 - 8, 22, function()
        UI.ToggleProfiles()
    end)
    p.prof:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    p.prof.label:SetJustifyH("LEFT")
    p.prof.label:SetPoint("LEFT", p.prof, "LEFT", 8, 0)
    tip(p.prof, "Lists", "Switch lists (profiles), make new ones, rename or delete them.")
    p.state = UI.Button(p, "", 72, 22, function()
        ns.CycleProfileState(ns.char.current)
    end)
    p.state:SetPoint("LEFT", p.prof, "RIGHT", 4, 0)
    tip(p.state, "List state", "Active: counted and warns you.\nQuiet: counted, never warns (no alerts, no red ring).\nOff: ignored completely.\nClick to change.")
    p.shareBtn = UI.Button(p, "Share", 62, 22, function()
        UI.ToggleShare()
    end)
    p.shareBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    tip(p.shareBtn, "Share", "Send this list to party, raid, guild or a player.")

    p.add = UI.Edit(p, CW - 54 - 76 - 8, 22, "Item name or ID", 120)
    p.add:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -28)
    local function add_typed()
        local id, err = ns.Resolve(p.add:GetText())
        if not id then
            hint(err, true)
            return
        end
        if UI.AddItem(id) then
            p.add:SetText("")
        end
    end
    p.add:SetScript("OnEnterPressed", add_typed)
    p.addBtn = UI.Button(p, "Add", 54, 22, add_typed)
    p.addBtn:SetPoint("LEFT", p.add, "RIGHT", 4, 0)
    p.pick = UI.Button(p, "From bags", 76, 22, function()
        UI.TogglePicker()
    end)
    p.pick:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -28)
    tip(p.pick, "From bags", "Pick items straight from what you carry.")

    p.hint = text(p, "GameFontDisableSmall", C.muted)
    p.hint:SetPoint("TOPLEFT", p, "TOPLEFT", 2, -56)
    p.hint:SetWidth(CW - 4)

    local listH = CH - 72 - 28
    p.list = UI.List(p, CW, listH, 30, function(list, w)
        local r = CreateFrame("Frame", nil, list)
        r:SetSize(w, 28)
        r.bg = tex(r, "BACKGROUND", C.red, 0)
        r.bg:SetAllPoints()
        local sep = tex(r, "BORDER", C.line)
        sep:SetPoint("BOTTOMLEFT")
        sep:SetPoint("BOTTOMRIGHT")
        sep:SetHeight(1)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(22, 22)
        r.icon:SetPoint("LEFT", r, "LEFT", 3, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.del = UI.Button(r, "x", 18, 18, function(b)
            local it = b:GetParent().item
            if it then
                local name = ns.ItemName(it)
                ns.RemoveItem(it.id)
                hint("Removed " .. name .. ".")
            end
        end)
        r.del:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        tip(r.del, "Remove from the list")
        r.plus = UI.Button(r, "+", 18, 18, function(b)
            local it = b:GetParent().item
            if it then
                ns.SetNeed(it.id, it.need + ((IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1))
            end
        end)
        r.plus:SetPoint("RIGHT", r.del, "LEFT", -8, 0)
        tip(r.plus, "Need one more", "Shift-click: 10 more")
        r.count = text(r, "GameFontHighlightSmall", C.text, "CENTER")
        r.count:SetWidth(58)
        r.count:SetPoint("RIGHT", r.plus, "LEFT", -2, 0)
        -- the count is a button: click it to set the early (orange) warning
        r.cbtn = CreateFrame("Button", nil, r)
        r.cbtn:SetAllPoints(r.count)
        local chl = tex(r.cbtn, "HIGHLIGHT", C.accent, 0.1)
        chl:SetAllPoints()
        r.cbtn:SetScript("OnClick", function(b)
            local it = b:GetParent().item
            if it then
                UI.OpenLow(it)
            end
        end)
        tip(r.cbtn, "Early warning", "Click to turn this item orange before it runs out.")
        r.minus = UI.Button(r, "-", 18, 18, function(b)
            local it = b:GetParent().item
            if it then
                ns.SetNeed(it.id, it.need - ((IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1))
            end
        end)
        r.minus:SetPoint("RIGHT", r.count, "LEFT", -2, 0)
        tip(r.minus, "Need one less", "Shift-click: 10 less")
        r.name = text(r, "GameFontHighlightSmall", C.text)
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 7, 0)
        r.name:SetPoint("RIGHT", r.minus, "LEFT", -6, 0)
        r:EnableMouse(true)
        r:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" and self.item then
                UI.OpenLow(self.item)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if not self.item or not GameTooltip then
                return
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. ns.N(self.item.id))
            if not ok then
                GameTooltip:AddLine(ns.ItemName(self.item), 1, 1, 1)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("You have " .. ns.N(ns.counts[self.item.id] or 0) .. ", you need " .. ns.N(self.item.need) .. ".", 1, 0.82, 0)
            if (self.item.low or 0) > 0 then
                GameTooltip:AddLine("Orange at " .. ns.N(self.item.low) .. " or fewer.", C.orange[1], C.orange[2], C.orange[3])
            end
            GameTooltip:AddLine("Right-click: early (orange) warning", C.muted[1], C.muted[2], C.muted[3])
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function()
            if GameTooltip then
                GameTooltip:Hide()
            end
        end)
        drop_target(r)
        return r
    end, function(r, it)
        local name, _, q, known = ns.ItemName(it)
        r.icon:SetTexture(ns.ItemIcon(it.id))
        r.name:SetText(name)
        if known then
            r.name:SetTextColor(ns.QualityColor(q))
        else
            r.name:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        end
        local have = ns.counts[it.id] or 0
        local short = have < it.need
        local low = not short and ns.IsLow(it, have)
        local c = (short and C.red) or (low and C.orange) or C.green
        r.count:SetText(ns.N(have) .. " / " .. ns.N(it.need))
        r.count:SetTextColor(c[1], c[2], c[3])
        local bc = short and C.red or C.orange
        r.bg:SetColorTexture(bc[1], bc[2], bc[3], (short or low) and 0.08 or 0)
        r.minus:SetEnabled(it.need > 1)
        r.plus:SetEnabled(it.need < ns.MAX_NEED)
    end)
    p.list:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -72)
    drop_target(p.list)

    p.status = text(p, "GameFontHighlightSmall", C.muted)
    p.status:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 2, 5)
    p.status:SetWidth(CW - 100)
    p.check = UI.Button(p, "Check now", 86, 20, function()
        ns.CheckNow()
    end)
    p.check:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
    tip(p.check, "Check now", "Lists in chat what is missing from your bags (active and quiet lists).")

    -- the picker: every item in the bags, one click adds it
    local pk = CreateFrame("Frame", nil, p)
    pk:SetSize(CW, CH - 58)
    pk:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -58)
    pk:SetFrameLevel(p:GetFrameLevel() + 20)
    pk:EnableMouse(true)
    local pbg = tex(pk, "BACKGROUND", C.bg, 1)
    pbg:SetAllPoints()
    border(pk, C.accent)
    pk.title = text(pk, "GameFontNormal", C.accent)
    pk.title:SetPoint("TOPLEFT", pk, "TOPLEFT", 8, -8)
    pk.title:SetText("Click an item to add it")
    pk.close = UI.Button(pk, "Done", 54, 20, function()
        UI.TogglePicker(false)
    end)
    pk.close:SetPoint("TOPRIGHT", pk, "TOPRIGHT", -6, -5)
    local COLS, SZ, GAP = 8, 34, 4
    pk.list = UI.List(pk, CW - 12, CH - 58 - 36, SZ + GAP, function(list)
        local r = CreateFrame("Frame", nil, list)
        r:SetSize(COLS * (SZ + GAP), SZ)
        r.cells = {}
        for i = 1, COLS do
            local b = CreateFrame("Button", nil, r)
            b:SetSize(SZ, SZ)
            b:SetPoint("LEFT", r, "LEFT", (i - 1) * (SZ + GAP), 0)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetAllPoints()
            b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            border(b)
            local hl = tex(b, "HIGHLIGHT", { 1, 1, 1 }, 0.18)
            hl:SetAllPoints()
            b.n = text(b, "NumberFontNormal", C.text, "RIGHT")
            b.n:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
            b.on = tex(b, "OVERLAY", C.green)
            b.on:SetSize(8, 8)
            b.on:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
            b:SetScript("OnClick", function(self)
                if self.entry then
                    UI.AddItem(self.entry.id)
                    UI.RefreshPicker()
                end
            end)
            b:SetScript("OnEnter", function(self)
                if not self.entry or not GameTooltip then
                    return
                end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. ns.N(self.entry.id)) then
                    GameTooltip:AddLine("Item #" .. ns.N(self.entry.id), 1, 1, 1)
                end
                GameTooltip:AddLine(ns.FindItem(self.entry.id) and "On your list" or "Click to add", 0.36, 0.88, 0.47)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function()
                if GameTooltip then
                    GameTooltip:Hide()
                end
            end)
            r.cells[i] = b
        end
        return r
    end, function(r, group)
        for i, b in ipairs(r.cells) do
            local e = group[i]
            b.entry = e
            if e then
                b.icon:SetTexture(ns.ItemIcon(e.id))
                b.n:SetText(e.count > 1 and ns.N(e.count) or "")
                local listed = ns.FindItem(e.id) ~= nil
                b.icon:SetDesaturated(listed)
                b.icon:SetAlpha(listed and 0.45 or 1)
                b.on:SetShown(listed)
                b:Show()
            else
                b:Hide()
            end
        end
    end)
    pk.list:SetPoint("TOPLEFT", pk, "TOPLEFT", 6, -32)
    pk.cols = COLS
    pk:Hide()
    pk:SetScript("OnShow", function()
        ns.pickerOpen = true
    end)
    pk:SetScript("OnHide", function()
        ns.pickerOpen = false
    end)
    p.picker = pk
    UI.BuildProfiles(p)
    UI.BuildShare(p)
    hint(nil)
end

-- an overlay panel under the top row of the bag page
local function overlay(p, title)
    local f = CreateFrame("Frame", nil, p)
    f:SetSize(CW, CH - 28)
    f:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -28)
    f:SetFrameLevel(p:GetFrameLevel() + 30)
    f:EnableMouse(true)
    local bg = tex(f, "BACKGROUND", C.bg, 1)
    bg:SetAllPoints()
    border(f, C.accent)
    f.title = text(f, "GameFontNormal", C.accent)
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    f.title:SetWidth(CW - 80)
    f.title:SetText(title)
    f.status = text(f, "GameFontHighlightSmall", C.muted)
    f.status:SetWidth(CW - 16)
    f.Say = function(self, msg, bad)
        local c = bad and C.red or C.green
        self.status:SetTextColor(c[1], c[2], c[3])
        self.status:SetText(msg or "")
        self.sayToken = (self.sayToken or 0) + 1
        local t = self.sayToken
        ns.After(5, function()
            if self.sayToken == t then
                self.status:SetText("")
            end
        end)
    end
    f:Hide()
    return f
end

-- ---- lists (profiles)
function UI.BuildProfiles(p)
    local pp = overlay(p, "Your lists")
    pp.done = UI.Button(pp, "Done", 54, 20, function()
        UI.ToggleProfiles(false)
    end)
    pp.done:SetPoint("TOPRIGHT", pp, "TOPRIGHT", -6, -5)
    pp.list = UI.List(pp, CW - 12, 9 * 28, 28, function(list, w)
        local r = CreateFrame("Button", nil, list)
        r:SetSize(w, 26)
        r.sel = tex(r, "BACKGROUND", C.accent, 0.1)
        r.sel:SetAllPoints()
        local hl = tex(r, "HIGHLIGHT", C.accent, 0.07)
        hl:SetAllPoints()
        r.name = text(r, "GameFontHighlight", C.text)
        r.name:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.name:SetPoint("RIGHT", r, "RIGHT", -150, 0)
        r.n = text(r, "GameFontDisableSmall", C.muted, "RIGHT")
        r.n:SetWidth(64)
        r.n:SetPoint("RIGHT", r, "RIGHT", -78, 0)
        r.state = UI.Button(r, "", 66, 20, function(b)
            local idx = b:GetParent().index
            if idx then
                ns.CycleProfileState(idx)
            end
        end)
        r.state:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        r:SetScript("OnClick", function(self)
            if self.index then
                ns.SelectProfile(self.index)
                pp.name:SetText(ns.Profile().name)
            end
        end)
        return r
    end, function(r, pf, i)
        r.index = i
        r.name:SetText(pf.name)
        local cur = i == ns.char.current
        r.sel:SetShown(cur)
        local c = cur and C.accent or C.text
        r.name:SetTextColor(c[1], c[2], c[3])
        r.n:SetText(ns.N(#pf.items) .. (#pf.items == 1 and " item" or " items"))
        local st = ns.ProfileState(pf)
        r.state.label:SetText(STATE_LABEL[st])
        local sc = STATE_COLOR[st]
        r.state.label:SetTextColor(sc[1], sc[2], sc[3])
    end)
    pp.list:SetPoint("TOPLEFT", pp, "TOPLEFT", 6, -30)
    pp.name = UI.Edit(pp, CW - 12 - 50 - 62 - 56 - 12, 22, "List name", ns.MAX_PROFILE_NAME)
    pp.name:SetPoint("BOTTOMLEFT", pp, "BOTTOMLEFT", 6, 8)
    pp.new = UI.Button(pp, "New", 50, 22, function()
        local ok, err = ns.NewProfile(pp.name:GetText())
        if ok then
            pp:Say("Made the list \"" .. ns.Profile().name .. "\".")
            pp.name:ClearFocus()
        else
            pp:Say(err, true)
        end
    end)
    pp.new:SetPoint("LEFT", pp.name, "RIGHT", 4, 0)
    pp.name:SetScript("OnEnterPressed", function()
        pp.new:Click()
    end)
    pp.rename = UI.Button(pp, "Rename", 62, 22, function()
        local ok, err = ns.RenameProfile(ns.char.current, pp.name:GetText())
        if ok then
            pp:Say("Renamed to \"" .. ns.Profile().name .. "\".")
            pp.name:ClearFocus()
        else
            pp:Say(err, true)
        end
    end)
    pp.rename:SetPoint("LEFT", pp.new, "RIGHT", 4, 0)
    pp.del = UI.Button(pp, "Delete", 56, 22, function()
        local pf = ns.Profile()
        if #ns.char.profiles <= 1 then
            pp:Say("This is your only list. Make another one first.", true)
            return
        end
        if #pf.items > 0 and StaticPopupDialogs and StaticPopup_Show then
            StaticPopup_Show("BAGNOTEBOOK_DELETE_LIST", pf.name, ns.N(#pf.items), pf)
            return
        end
        local name = pf.name
        local ok, err = ns.DeleteProfile(ns.char.current)
        pp:Say(ok and ("Deleted \"" .. name .. "\".") or err, not ok)
    end)
    pp.del:SetPoint("LEFT", pp.rename, "RIGHT", 4, 0)
    pp.status:SetPoint("BOTTOMLEFT", pp, "BOTTOMLEFT", 8, 36)
    p.profPanel = pp
end

function UI.RefreshProfiles()
    local p = pages.bag
    if not p or not p.profPanel:IsShown() then
        return
    end
    p.profPanel.list:SetData(ns.char.profiles)
end

local function close_overlays(except)
    local p = pages.bag
    if not p then
        return
    end
    if except ~= "picker" then
        UI.TogglePicker(false)
    end
    if except ~= "profiles" and p.profPanel:IsShown() then
        p.profPanel.name:ClearFocus()
        p.profPanel:Hide()
    end
    if except ~= "share" and p.sharePanel:IsShown() then
        p.sharePanel.who:ClearFocus()
        p.sharePanel:Hide()
    end
    if except ~= "low" and p.lowPanel and p.lowPanel:IsShown() then
        p.lowPanel.edit:ClearFocus()
        p.lowPanel:Hide()
    end
end
UI.CloseOverlays = close_overlays

-- the early-warning editor: one small panel for the item you clicked
local function build_low(p)
    local f = CreateFrame("Frame", nil, p)
    f:SetSize(CW - 40, 150)
    f:SetPoint("TOP", p, "TOP", 0, -84)
    f:SetFrameLevel(p:GetFrameLevel() + 40)
    f:EnableMouse(true)
    local bg = tex(f, "BACKGROUND", C.bg, 1)
    bg:SetAllPoints()
    border(f, C.orange)
    f.title = text(f, "GameFontNormal", C.orange)
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
    f.title:SetWidth(CW - 60)
    f.title:SetText("Early warning")
    f.item = text(f, "GameFontHighlightSmall", C.text)
    f.item:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
    f.item:SetWidth(CW - 60)
    local l = text(f, "GameFontHighlightSmall", C.muted)
    l:SetPoint("TOPLEFT", f.item, "BOTTOMLEFT", 0, -9)
    l:SetText("Orange at")
    local function apply(v)
        local it = f.target
        if not it then
            return
        end
        v = math.floor(tonumber(v) or 0)
        if v < 0 then
            v = 0
        end
        if v > 0 and v < it.need then
            v = it.need -- below what you need it would never show
        end
        ns.SetLow(it.id, v)
        UI.FillLow()
    end
    f.minus = UI.Button(f, "-", 20, 20, function()
        local it = f.target
        if it then
            local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
            local v = (it.low or 0) - step
            if v < it.need then
                v = 0
            end
            apply(v)
        end
    end)
    f.minus:SetPoint("LEFT", l, "RIGHT", 8, 0)
    f.edit = UI.Edit(f, 54, 20, "off", 4)
    pcall(f.edit.SetNumeric, f.edit, true)
    f.edit:SetPoint("LEFT", f.minus, "RIGHT", 3, 0)
    f.edit:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        apply(self:GetText())
    end)
    f.plus = UI.Button(f, "+", 20, 20, function()
        local it = f.target
        if it then
            local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
            local v = math.max(it.need, (it.low or 0) + step)
            if (it.low or 0) == 0 then
                v = it.need + step - 1
            end
            apply(math.min(ns.MAX_NEED, v))
        end
    end)
    f.plus:SetPoint("LEFT", f.edit, "RIGHT", 3, 0)
    local l2 = text(f, "GameFontHighlightSmall", C.muted)
    l2:SetPoint("LEFT", f.plus, "RIGHT", 8, 0)
    l2:SetText("or fewer")
    f.info = text(f, "GameFontDisableSmall", C.muted)
    f.info:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -12)
    f.info:SetWidth(CW - 60)
    f.info:SetWordWrap(true)
    f.info:SetJustifyV("TOP")
    f.info:SetHeight(40)
    f.off = UI.Button(f, "Turn off", 70, 20, function()
        apply(0)
    end)
    f.off:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 8)
    f.done = UI.Button(f, "Done", 60, 20, function()
        if f.edit:HasFocus() then
            apply(f.edit:GetText())
        end
        f.edit:ClearFocus()
        f:Hide()
    end)
    f.done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 8)
    f:Hide()
    p.lowPanel = f
    return f
end

function UI.FillLow()
    local p = pages.bag
    local f = p and p.lowPanel
    if not f or not f:IsShown() then
        return
    end
    local it = f.target
    if not it or not ns.FindItem(it.id) then
        f:Hide() -- the item was removed or the list changed
        return
    end
    f.item:SetText(ns.ItemName(it))
    local low = it.low or 0
    if not f.edit:HasFocus() then
        f.edit:SetText(low > 0 and ns.N(low) or "")
        f.edit.UpdatePlaceholder()
    end
    f.minus:SetEnabled(low > 0)
    f.plus:SetEnabled(low < ns.MAX_NEED)
    f.off:SetEnabled(low > 0)
    if low > 0 then
        f.info:SetText("Orange from " .. ns.N(low) .. " down to " .. ns.N(it.need) .. ", red under " .. ns.N(it.need) .. ". Silent unless you turn on chat or sound in Settings.")
    else
        f.info:SetText("Off. Set an amount to see this item orange before it runs out (you need " .. ns.N(it.need) .. ").")
    end
end

function UI.OpenLow(it)
    local p = pages.bag
    if not p or not it then
        return
    end
    local f = p.lowPanel or build_low(p)
    close_overlays("low")
    f.target = it
    f:Show()
    UI.FillLow()
end

function UI.ToggleProfiles(want)
    local p = pages.bag
    if not p then
        return
    end
    local pp = p.profPanel
    if want == nil then
        want = not pp:IsShown()
    end
    if want then
        close_overlays("profiles")
        pp.name:SetText(ns.Profile().name)
        pp.status:SetText("")
        pp:Show()
        UI.RefreshProfiles()
    else
        pp.name:ClearFocus()
        pp:Hide()
    end
end

-- ---- share
function UI.BuildShare(p)
    local sp = overlay(p, "Share")
    sp.done = UI.Button(sp, "Done", 54, 20, function()
        UI.ToggleShare(false)
    end)
    sp.done:SetPoint("TOPRIGHT", sp, "TOPRIGHT", -6, -5)
    sp.info = text(sp, "GameFontDisableSmall", C.muted)
    sp.info:SetPoint("TOPLEFT", sp, "TOPLEFT", 8, -30)
    sp.info:SetWidth(CW - 16)
    sp.info:SetWordWrap(true)
    sp.info:SetText("Sends the list as item links anyone can click. Players with Bag Notebook can also import it.")
    local function send(chat, target)
        local ok, msg = ns.Share(ns.Profile(), chat, target)
        sp:Say(msg, not ok)
    end
    sp.chats = {}
    local x = 8
    for _, c in ipairs({ { "PARTY", "Party" }, { "RAID", "Raid" }, { "GUILD", "Guild" } }) do
        local b = UI.Button(sp, c[2], 70, 22, function()
            send(c[1])
        end)
        b:SetPoint("TOPLEFT", sp, "TOPLEFT", x, -64)
        b.chat = c[1]
        sp.chats[#sp.chats + 1] = b
        x = x + 76
    end
    sp.who = UI.Edit(sp, 140, 22, "Player name", 48)
    sp.who:SetPoint("TOPLEFT", sp, "TOPLEFT", 8, -98)
    sp.target = UI.Button(sp, "Target", 58, 22, function()
        if UnitExists and UnitExists("target") and (not UnitIsPlayer or UnitIsPlayer("target")) then
            local n, realm = UnitName("target")
            if type(n) == "string" then
                sp.who:SetText((type(realm) == "string" and realm ~= "") and (n .. "-" .. realm) or n)
                sp.who:UpdatePlaceholder()
                return
            end
        end
        sp:Say("Target a player first.", true)
    end)
    sp.target:SetPoint("LEFT", sp.who, "RIGHT", 4, 0)
    tip(sp.target, "Use my target", "Fills in the name of the player you have targeted.")
    sp.whisper = UI.Button(sp, "Whisper", 70, 22, function()
        send("WHISPER", sp.who:GetText())
    end)
    sp.whisper:SetPoint("LEFT", sp.target, "RIGHT", 4, 0)
    sp.who:SetScript("OnEnterPressed", function()
        sp.whisper:Click()
    end)
    local function opt(k)
        return function()
            return ns.db.opts[k]
        end, function(v)
            ns.db.opts[k] = v and true or false
        end
    end
    local g1, s1 = opt("shareData")
    sp.data = check(sp, CW - 16, "Also send it so their Bag Notebook can import it", "Without this they only get the chat links.", g1, s1, 0)
    sp.data:SetPoint("TOPLEFT", sp, "TOPLEFT", 8, -134)
    local g2, s2 = opt("acceptShares")
    sp.accept = check(sp, CW - 16, "Ask me when someone shares a list with me", "Off: lists other players send you are ignored.", g2, s2, 0)
    sp.accept:SetPoint("TOPLEFT", sp, "TOPLEFT", 8, -158)
    sp.status:SetPoint("TOPLEFT", sp, "TOPLEFT", 8, -192)
    sp.status:SetWordWrap(true)
    p.sharePanel = sp
end

function UI.RefreshShare()
    local p = pages.bag
    if not p or not p.sharePanel:IsShown() then
        return
    end
    local sp = p.sharePanel
    local pf = ns.Profile()
    sp.title:SetText("Share \"" .. pf.name .. "\"  (" .. ns.N(#pf.items) .. (#pf.items == 1 and " item)" or " items)"))
    for _, b in ipairs(sp.chats) do
        b:SetEnabled(ns.CanShareTo(b.chat))
    end
    sp.data:Update()
    sp.accept:Update()
end

function UI.ToggleShare(want)
    local p = pages.bag
    if not p then
        return
    end
    local sp = p.sharePanel
    if want == nil then
        want = not sp:IsShown()
    end
    if want then
        close_overlays("share")
        sp.status:SetText("")
        sp:Show()
        UI.RefreshShare()
    else
        sp.who:ClearFocus()
        sp:Hide()
    end
end

function UI.RefreshPicker()
    local p = pages.bag
    if not p or not p.picker:IsShown() then
        return
    end
    local groups, cur = {}, nil
    for _, e in ipairs(ns.BagItems()) do
        if not cur or #cur >= p.picker.cols then
            cur = {}
            groups[#groups + 1] = cur
        end
        cur[#cur + 1] = e
    end
    p.picker.list:SetData(groups, "Your bags are empty.")
end

function UI.TogglePicker(want)
    local p = pages.bag
    if not p then
        return
    end
    if want == nil then
        want = not p.picker:IsShown()
    end
    if want then
        close_overlays("picker")
    end
    p.picker:SetShown(want and true or false)
    p.pick:SetEdge(want and C.accent or C.line)
    UI.RefreshPicker()
end

function UI.RefreshBag()
    local p = pages.bag
    if not p or not ns.char then
        return
    end
    local pf = ns.Profile()
    local items = pf.items
    p.list:SetData(items, "This list is empty.\n\nDrag an item here, click From bags,\nor type its name above.")
    p.prof.label:SetText("List: " .. pf.name .. ((#ns.char.profiles > 1) and ("  (" .. ns.N(ns.char.current) .. "/" .. ns.N(#ns.char.profiles) .. ")") or ""))
    local st = ns.ProfileState(pf)
    p.state.label:SetText(STATE_LABEL[st])
    local sc = STATE_COLOR[st]
    p.state.label:SetTextColor(sc[1], sc[2], sc[3])
    p.state:SetEdge(st == "active" and C.green or C.line)
    local suffix = (st == "quiet" and "  (quiet: no alerts)") or (st == "off" and "  (list is off)") or ""
    local total, miss, lowN = #items, 0, 0
    for _, it in ipairs(items) do
        if (ns.counts[it.id] or 0) < it.need then
            miss = miss + 1
        elseif ns.IsLow(it) then
            lowN = lowN + 1
        end
    end
    if lowN > 0 then
        suffix = "  |cffff9a1e" .. ns.N(lowN) .. " low|r" .. suffix
    end
    if total == 0 then
        p.status:SetText(st ~= "active" and ns.Trim((string.gsub(suffix, "|c%x+.-|r", ""))) or "")
        p.status:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    elseif miss == 0 then
        p.status:SetTextColor(C.green[1], C.green[2], C.green[3])
        p.status:SetText("All " .. ns.N(total) .. " packed" .. suffix)
    else
        local c = st == "active" and C.red or C.muted
        p.status:SetTextColor(c[1], c[2], c[3])
        p.status:SetText(ns.N(miss) .. " of " .. ns.N(total) .. " missing" .. suffix)
    end
    UI.RefreshPicker()
    UI.RefreshProfiles()
    UI.RefreshShare()
    UI.FillLow()
end

-- --------------------------------------------------------- settings page
local function build_settings(p)
    local o = function(k)
        return function()
            return ns.db.opts[k]
        end, function(v)
            ns.db.opts[k] = v and true or false
            if k == "bank" then
                ns.Recount("silent")
            end
        end
    end
    local master = function()
        return not ns.db.opts.alerts
    end
    -- the options scroll (mouse wheel); size and reset stay fixed at the bottom
    local viewH = CH - 28
    local sf = CreateFrame("ScrollFrame", nil, p)
    sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    sf:SetSize(CW, viewH)
    local body = CreateFrame("Frame", nil, sf)
    body:SetSize(CW - 10, viewH)
    sf:SetScrollChild(body)
    p.scroll, p.body = sf, body
    local track = tex(p, "ARTWORK", C.track)
    track:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
    track:SetSize(4, viewH)
    local thumb = tex(p, "OVERLAY", C.thumb)
    thumb:SetWidth(4)
    p.offset = 0
    p.SetOffset = function(self, v)
        local max = math.max(0, (self.bodyH or 0) - viewH)
        v = math.max(0, math.min(max, math.floor((v or 0) + 0.5)))
        self.offset = v
        sf:SetVerticalScroll(v)
        local show = max > 0
        track:SetShown(show)
        thumb:SetShown(show)
        if show then
            local th = math.max(24, viewH * viewH / self.bodyH)
            thumb:SetHeight(th)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, -(viewH - th) * v / max)
        end
    end
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(_, delta)
        p:SetOffset(p.offset - (delta or 0) * 42)
    end)
    local rows = {}
    local function add(label, desc, key, indent, dim)
        local g, s = o(key)
        local c = check(body, CW - 10, label, desc, g, s, indent)
        c.dimmed = dim
        rows[#rows + 1] = c
        return c
    end
    local function head(t)
        local fs = text(body, "GameFontNormal", C.accent)
        fs:SetText(t)
        rows[#rows + 1] = fs
    end
    head("Alerts")
    add("Warn me when something is missing", "Turns every automatic alert below on or off.", "alerts", 0)
    add("When I log in", nil, "onLogin", 18, master)
    add("When I enter a dungeon or raid", nil, "onInstance", 18, master)
    add("On a ready check", nil, "onReadyCheck", 18, master)
    add("When an item drops under what I need", "Example: you drink your last potion.", "onDrop", 18, master)
    add("Wait until combat ends", "The \"running low\" alert waits for the end of the fight.", "combatWait", 18, master)
    add("Play a sound", nil, "sound", 18, master)
    add("Show it in the middle of the screen", nil, "center", 18, master)
    add("Write it in chat (with item links)", "With this and the middle-of-screen message both off, chat is used anyway.", "chat", 18, master)
    head("Getting low (orange)")
    add("Orange counter on the buttons", "Counts items at or under their early-warning amount. Set it per item: click the count in the Bag list.", "lowBadge", 0)
    add("Write it in chat when an item gets low", "Off by default: orange is meant to be quiet.", "lowChat", 18)
    add("Play a soft click when an item gets low", "Off by default.", "lowSound", 18)
    head("Counting")
    add("Count items in my bank too", "Off: only the bags count, the safe choice for \"do I have it with me\".", "bank", 0)
    head("Buttons")
    local mmc = check(body, CW - 10, "Show the minimap button", "On the edge of the minimap; drag it around the edge.", function()
        return ns.db.ui.minimap
    end, function(v)
        ns.db.ui.minimap = v and true or false
    end, 0)
    rows[#rows + 1] = mmc
    local show = check(body, CW - 10, "Show the floating button", "Hidden: open the notebook with /bnote or the minimap button.", function()
        return not ns.db.ui.hidden
    end, function(v)
        ns.db.ui.hidden = not v
    end, 0)
    rows[#rows + 1] = show
    local lock = check(body, CW - 10, "Lock both buttons in place", nil, function()
        return ns.db.ui.locked
    end, function(v)
        ns.db.ui.locked = v and true or false
    end, 0)
    rows[#rows + 1] = lock

    local y = 0
    for _, r in ipairs(rows) do
        local isHead = not r.isCheck
        if isHead and y ~= 0 then
            y = y - 6
        end
        r:SetPoint("TOPLEFT", body, "TOPLEFT", 0, y)
        y = y - (isHead and 18 or 21)
    end
    p.bodyH = -y + 4
    body:SetHeight(math.max(viewH, p.bodyH))
    p:SetOffset(0)
    p.checks = {}
    for _, r in ipairs(rows) do
        if r.isCheck then
            p.checks[#p.checks + 1] = r
        end
    end

    local sizeLabel = text(p, "GameFontHighlightSmall", C.text)
    sizeLabel:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 5)
    sizeLabel:SetText("Floating button size")
    p.size = text(p, "GameFontHighlightSmall", C.accent, "CENTER")
    p.size:SetWidth(44)
    local minus = UI.Button(p, "-", 20, 18, function()
        ns.db.ui.scale = math.max(0.6, math.floor(ns.db.ui.scale * 10 - 0.5) / 10)
        ns.Fire("options")
    end)
    minus:SetPoint("LEFT", sizeLabel, "RIGHT", 10, 0)
    p.size:SetPoint("LEFT", minus, "RIGHT", 2, 0)
    local plus = UI.Button(p, "+", 20, 18, function()
        ns.db.ui.scale = math.min(2, math.floor(ns.db.ui.scale * 10 + 1.5) / 10)
        ns.Fire("options")
    end)
    plus:SetPoint("LEFT", p.size, "RIGHT", 2, 0)
    local reset = UI.Button(p, "Reset positions", 110, 20, function()
        ns.db.ui.button, ns.db.ui.window = nil, nil
        ns.Fire("options")
    end)
    reset:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 1)
end

function UI.RefreshSettings()
    local p = pages.settings
    if not p then
        return
    end
    for _, c in ipairs(p.checks) do
        c:Update()
    end
    p.size:SetText(ns.N(ns.db.ui.scale * 100 + 0.5) .. "%")
end

function UI.Version()
    local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if type(f) == "function" then
        local ok, v = pcall(f, ns.ADDON, "Version")
        if ok and type(v) == "string" then
            return v
        end
    end
    return nil
end

-- ------------------------------------------------------------- window
local function refresh_tabs()
    local miss = #ns.missing
    tabs.bag.label:SetText(miss > 0 and ("Bag list  |cffff6060(" .. ns.N(miss) .. ")|r") or "Bag list")
    local active = (view == "bag") and "bag" or ((view == "settings") and "" or "notes")
    for key, t in pairs(tabs) do
        local on = key == active
        t.line:SetShown(on)
        local c = on and C.text or C.muted
        t.label:SetTextColor(c[1], c[2], c[3])
    end
    if win.gear then
        win.gear.icon:SetDesaturated(view ~= "settings")
        win.gear.icon:SetAlpha(view == "settings" and 1 or 0.7)
    end
end

show = function(v)
    if v ~= "editor" and view == "editor" then
        finish_edit()
    end
    if v ~= "bag" then
        close_overlays()
    end
    view = v
    for key, p in pairs(pages) do
        p:SetShown(key == v)
    end
    if v == "notes" or v == "bag" then
        ns.db.ui.tab = v
    end
    if v == "notes" then
        UI.RefreshNotes()
    elseif v == "bag" then
        ns.Recount("silent")
        UI.RefreshBag()
    elseif v == "settings" then
        UI.RefreshSettings()
    end
    refresh_tabs()
end

local function build_window()
    win = CreateFrame("Frame", "BagNotebookFrame", UIParent)
    win:SetSize(W, H)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:Hide()
    local bg = tex(win, "BACKGROUND", C.bg)
    bg:SetAllPoints()
    border(win)

    local head = CreateFrame("Frame", nil, win)
    head:SetSize(W, 30)
    head:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
    local hbg = tex(head, "BACKGROUND", C.head)
    hbg:SetAllPoints()
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(BOOK_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", head, "LEFT", 8, 0)
    local title = text(head, "GameFontNormal", C.accent)
    title:SetPoint("LEFT", icon, "RIGHT", 7, 0)
    title:SetText("Bag Notebook")
    make_movable(win, head, "window", nil, 0, 40)

    local close = UI.Button(head, "X", 22, 20, function()
        UI.Close()
    end)
    close:SetPoint("RIGHT", head, "RIGHT", -5, 0)
    local gear = CreateFrame("Button", nil, head)
    gear:SetSize(20, 20)
    gear:SetPoint("RIGHT", close, "LEFT", -6, 0)
    gear.icon = gear:CreateTexture(nil, "ARTWORK")
    gear.icon:SetAllPoints()
    gear.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
    gear.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ghl = tex(gear, "HIGHLIGHT", { 1, 1, 1 }, 0.15)
    ghl:SetAllPoints()
    gear:SetScript("OnClick", function()
        if view == "settings" then
            show(ns.db.ui.tab)
        else
            show("settings")
        end
    end)
    tip(gear, "Settings", "Bag Notebook " .. (UI.Version() or "") .. ". Type /bnote for commands.")
    win.gear = gear

    local tw = W / 2
    for i, key in ipairs({ "notes", "bag" }) do
        local t = CreateFrame("Button", nil, win)
        t:SetSize(tw, 26)
        t:SetPoint("TOPLEFT", win, "TOPLEFT", (i - 1) * tw, -30)
        local hl = tex(t, "HIGHLIGHT", C.accent, 0.06)
        hl:SetAllPoints()
        t.label = text(t, "GameFontNormal", C.text, "CENTER")
        t.label:SetPoint("CENTER", t, "CENTER", 0, 1)
        t.label:SetText(key == "notes" and "Notes" or "Bag list")
        t.line = tex(t, "ARTWORK", C.accent)
        t.line:SetHeight(2)
        t.line:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 14, 0)
        t.line:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -14, 0)
        t:SetScript("OnClick", function()
            show(key)
        end)
        drop_target(t)
        tabs[key] = t
    end
    local sep = tex(win, "BORDER", C.line)
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -56)
    sep:SetPoint("TOPRIGHT", win, "TOPRIGHT", 0, -56)

    for _, key in ipairs({ "notes", "editor", "bag", "settings" }) do
        local p = CreateFrame("Frame", nil, win)
        p:SetSize(CW, CH)
        p:SetPoint("TOPLEFT", win, "TOPLEFT", 8, -62)
        p:Hide()
        pages[key] = p
    end
    build_notes(pages.notes)
    build_editor(pages.editor)
    build_bag(pages.bag)
    build_settings(pages.settings)

    win:SetScript("OnShow", function()
        ns.Safe("show", function()
            local v = view
            if v ~= "editor" and v ~= "settings" then
                v = ns.db.ui.tab
            end
            if v == "editor" and not editing then
                v = "notes"
            end
            show(v)
        end)
    end)
    win:SetScript("OnHide", function()
        ns.Safe("hide", function()
            if view == "editor" then
                finish_edit()
                view = "notes"
            end
            close_overlays()
            pages.notes.search:ClearFocus()
            pages.bag.add:ClearFocus()
        end)
    end)
    if UISpecialFrames then
        table.insert(UISpecialFrames, "BagNotebookFrame")
    end
    apply_pos(win, "window", 0, 40)
end

-- ------------------------------------------------------ floating button
-- the hover panel: what is missing (and the next reminder), no click needed
local peek
local PW = 260
local function build_peek()
    peek = CreateFrame("Frame", "BagNotebookPeek", UIParent)
    peek:SetSize(PW, 60)
    peek:SetFrameStrata("TOOLTIP")
    peek:SetClampedToScreen(true)
    peek:Hide()
    local bg = tex(peek, "BACKGROUND", C.bg, 0.97)
    bg:SetAllPoints()
    border(peek)
    peek.bar = tex(peek, "ARTWORK", C.red)
    peek.bar:SetPoint("TOPLEFT", peek, "TOPLEFT", 1, -1)
    peek.bar:SetPoint("TOPRIGHT", peek, "TOPRIGHT", -1, -1)
    peek.bar:SetHeight(2)
    peek.title = text(peek, "GameFontNormal", C.red)
    peek.title:SetPoint("TOPLEFT", peek, "TOPLEFT", 10, -10)
    peek.title:SetWidth(PW - 20)
    peek.rows = {}
    for i = 1, 10 do
        local r = {}
        r.icon = peek:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = text(peek, "GameFontHighlightSmall", C.text)
        r.name:SetWidth(PW - 20 - 20 - 58)
        r.count = text(peek, "GameFontHighlightSmall", C.red, "RIGHT")
        r.count:SetWidth(56)
        peek.rows[i] = r
    end
    peek.more = text(peek, "GameFontDisableSmall", C.muted)
    peek.remind = text(peek, "GameFontHighlightSmall", C.accent)
    peek.remind:SetWidth(PW - 20)
    peek.hint = text(peek, "GameFontDisableSmall", C.muted)
    peek.hint:SetWidth(PW - 20)
end

function UI.FillPeek()
    if not peek then
        return
    end
    local total = ns.char and ns.OnItemCount() or 0
    local m = ns.missingOn
    local lw = ns.lowOn or {}
    local c
    if total == 0 then
        c = C.muted
        peek.title:SetText("Nothing to check: lists empty or off")
    elseif #m == 0 and #lw > 0 then
        c = C.orange
        peek.title:SetText("All packed, " .. ns.N(#lw) .. " getting low")
    elseif #m == 0 then
        c = C.green
        peek.title:SetText("All " .. ns.N(total) .. " packed")
    elseif #ns.missing == 0 then
        c = C.accent
        peek.title:SetText(ns.N(#m) .. " missing (quiet lists)")
    else
        c = C.red
        peek.title:SetText(ns.N(#m) .. (#m == 1 and " item missing" or " items missing"))
    end
    peek.title:SetTextColor(c[1], c[2], c[3])
    peek.bar:SetColorTexture(c[1], c[2], c[3], 1)
    local y = -32
    local shown = {}
    for _, it in ipairs(m) do
        shown[#shown + 1] = it
    end
    for _, it in ipairs(lw) do
        shown[#shown + 1] = it
    end
    for i, r in ipairs(peek.rows) do
        local it = shown[i]
        if it then
            local rc = (i > #m) and C.orange or C.red
            r.count:SetTextColor(rc[1], rc[2], rc[3])
            r.icon:SetTexture(ns.ItemIcon(it.id))
            r.icon:ClearAllPoints()
            r.icon:SetPoint("TOPLEFT", peek, "TOPLEFT", 10, y)
            r.name:ClearAllPoints()
            r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
            r.name:SetText(ns.ItemName(it))
            r.count:ClearAllPoints()
            r.count:SetPoint("TOPRIGHT", peek, "TOPRIGHT", -10, y - 2)
            r.count:SetText(ns.N(ns.counts[it.id] or 0) .. " / " .. ns.N(it.need))
            r.icon:Show()
            r.name:Show()
            r.count:Show()
            y = y - 19
        else
            r.icon:Hide()
            r.name:Hide()
            r.count:Hide()
        end
    end
    peek.more:ClearAllPoints()
    if #shown > #peek.rows then
        peek.more:SetPoint("TOPLEFT", peek, "TOPLEFT", 10, y - 1)
        peek.more:SetText("...and " .. ns.N(#shown - #peek.rows) .. " more")
        peek.more:Show()
        y = y - 16
    else
        peek.more:Hide()
    end
    local nr = ns.NextReminder()
    peek.remind:ClearAllPoints()
    if nr then
        y = y - 4
        peek.remind:SetPoint("TOPLEFT", peek, "TOPLEFT", 10, y)
        peek.remind:SetText("Reminder in " .. ns.FormatLeft(nr.remindAt - time()) .. ": " .. ns.NoteTitle(nr))
        peek.remind:Show()
        y = y - 17
    else
        peek.remind:Hide()
    end
    peek.hint:ClearAllPoints()
    peek.hint:SetPoint("TOPLEFT", peek, "TOPLEFT", 10, y - 5)
    peek.hint:SetText("Click: open   Right-click: settings   " .. (ns.db.ui.locked and "Locked" or "Drag: move"))
    peek:SetHeight(-y + 24)
end

function UI.ShowPeek(owner)
    if not ns.char then
        return
    end
    if not peek then
        build_peek()
    end
    if GameTooltip then
        GameTooltip:Hide()
    end
    UI.FillPeek()
    peek:ClearAllPoints()
    local cx = owner and owner.GetCenter and owner:GetCenter()
    local oscale = owner and owner.GetEffectiveScale and owner:GetEffectiveScale() or 1
    local sw = screen()
    if cx and sw and cx * oscale > sw / 2 then
        peek:SetPoint("RIGHT", owner, "LEFT", -8, 0)
    else
        peek:SetPoint("LEFT", owner, "RIGHT", 8, 0)
    end
    peek.owner = owner
    peek:Show()
end

function UI.HidePeek()
    if peek then
        peek:Hide()
        peek.owner = nil
    end
end

function UI.PeekShown()
    return peek ~= nil and peek:IsShown()
end

-- the round button (book icon in a minimap-style ring, badge); while
-- something is missing only the ring itself turns red and pulses;
-- used for the floating button and the minimap button
local function ring_button(name, parent)
    local btn = CreateFrame("Button", name, parent)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(10)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pcall(btn.SetHighlightTexture, btn, "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    -- the round tracking border has its hole at (17, -15) from the top-left
    -- corner: the disc and the icon sit in that hole
    local disc = btn:CreateTexture(nil, "BACKGROUND")
    disc:SetSize(20, 20)
    disc:SetPoint("CENTER", btn, "TOPLEFT", 17, -15)
    disc:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetSize(19, 19)
    btn.icon:SetPoint("CENTER", btn, "TOPLEFT", 17, -15)
    btn.icon:SetTexture(BOOK_ICON)
    if not (btn.icon.SetMask and pcall(btn.icon.SetMask, btn.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")) then
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local ring = btn:CreateTexture(nil, "OVERLAY")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    btn.ring = ring
    local badge = CreateFrame("Frame", nil, btn)
    badge:SetSize(15, 15)
    badge:SetPoint("CENTER", btn, "TOPLEFT", 27, -4)
    badge:SetFrameLevel(btn:GetFrameLevel() + 3)
    -- a round red dot (a real round texture: masks on plain colour
    -- textures are not round on every client)
    badge.dot = badge:CreateTexture(nil, "BACKGROUND")
    badge.dot:SetAllPoints()
    -- the portrait mask is a plain white circle: tinted, it is a clean round dot
    local okTex = pcall(badge.dot.SetTexture, badge.dot, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
    badge.dot:SetVertexColor(0.9, 0.1, 0.1, 1)
    if not okTex then
        badge.dot:SetColorTexture(0.85, 0.12, 0.12, 1)
    end
    badge.ring = badge:CreateTexture(nil, "BORDER")
    badge.ring:SetPoint("TOPLEFT", badge, "TOPLEFT", -1, 1)
    badge.ring:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", 1, -1)
    pcall(badge.ring.SetTexture, badge.ring, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
    badge.ring:SetVertexColor(0.1, 0, 0, 0.8)
    badge.n = text(badge, "GameFontHighlightSmall", { 1, 1, 1 }, "CENTER")
    badge.n:SetPoint("CENTER", badge, "CENTER", 0, 0)
    badge:Hide()
    btn.badge = badge
    -- orange dot: items getting low (sits left of the red one when both show)
    local low = CreateFrame("Frame", nil, btn)
    low:SetSize(15, 15)
    low:SetPoint("CENTER", btn, "TOPLEFT", 27, -4)
    low:SetFrameLevel(btn:GetFrameLevel() + 3)
    low.dot = low:CreateTexture(nil, "BACKGROUND")
    low.dot:SetAllPoints()
    local okLow = pcall(low.dot.SetTexture, low.dot, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
    low.dot:SetVertexColor(1, 0.55, 0.05, 1)
    if not okLow then
        low.dot:SetColorTexture(1, 0.55, 0.05, 1)
    end
    low.ring = low:CreateTexture(nil, "BORDER")
    low.ring:SetPoint("TOPLEFT", low, "TOPLEFT", -1, 1)
    low.ring:SetPoint("BOTTOMRIGHT", low, "BOTTOMRIGHT", 1, -1)
    pcall(low.ring.SetTexture, low.ring, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
    low.ring:SetVertexColor(0.12, 0.05, 0, 0.8)
    low.n = text(low, "GameFontHighlightSmall", { 0.1, 0.05, 0 }, "CENTER")
    low.n:SetPoint("CENTER", low, "CENTER", 0, 0)
    low:Hide()
    btn.lowBadge = low

    btn:SetScript("OnClick", function(self, button)
        if take_cursor() then
            return
        end
        if self.draggedAt and GetTime() - self.draggedAt < 0.2 then
            return
        end
        if button == "RightButton" then
            if win:IsShown() and view == "settings" then
                UI.Close()
            else
                UI.Open("settings")
            end
        else
            UI.Toggle()
        end
    end)
    btn:SetScript("OnReceiveDrag", take_cursor)
    btn:SetScript("OnEnter", function(self)
        if not self.moving then
            UI.ShowPeek(self)
        end
    end)
    btn:SetScript("OnLeave", function()
        UI.HidePeek()
    end)
    return btn
end

local function build_button()
    btn = ring_button("BagNotebookButton", UIParent)
    make_movable(btn, btn, "button", function()
        return not ns.db.ui.locked
    end, 0, -160)
    btn:HookScript("OnDragStart", UI.HidePeek)
end

-- ---- minimap button: sits on the minimap's edge, drag it around the edge
local function minimap_shape()
    if type(GetMinimapShape) == "function" then
        local ok, v = pcall(GetMinimapShape)
        if ok and type(v) == "string" then
            return v
        end
    end
    return "ROUND"
end

local function place_minimap()
    if not mm then
        return
    end
    local a = math.rad(ns.db.ui.mmAngle)
    local x, y = math.cos(a), math.sin(a)
    local r = ((Minimap:GetWidth() or 140) / 2) + 5
    if minimap_shape() == "SQUARE" then
        -- push the point out to the square's edge
        local m = math.max(math.abs(x), math.abs(y))
        if m > 0 then
            x, y = x / m, y / m
        end
    end
    mm:ClearAllPoints()
    mm:SetPoint("CENTER", Minimap, "CENTER", x * r, y * r)
end
UI.PlaceMinimap = place_minimap

local atan2 = math.atan2 or math.atan
function UI.MinimapAngleAt(cx, cy)
    local mx, my = Minimap:GetCenter()
    local s = Minimap:GetEffectiveScale()
    if not mx or not s or s <= 0 then
        return nil
    end
    local d = math.deg(atan2(cy / s - my, cx / s - mx))
    return (d % 360)
end

local function build_minimap()
    if type(Minimap) ~= "table" then
        return
    end
    mm = ring_button("BagNotebookMinimapButton", Minimap)
    mm:SetFrameStrata("MEDIUM")
    mm:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    mm:RegisterForDrag("LeftButton")
    local drag = CreateFrame("Frame", nil, mm)
    drag:Hide()
    drag:SetScript("OnUpdate", function()
        if type(GetCursorPosition) ~= "function" then
            return
        end
        local d = UI.MinimapAngleAt(GetCursorPosition())
        if d then
            ns.db.ui.mmAngle = d
            place_minimap()
        end
    end)
    mm:SetScript("OnDragStart", function(self)
        if ns.db.ui.locked then
            return
        end
        self.moving = true
        UI.HidePeek()
        drag:Show()
    end)
    mm:SetScript("OnDragStop", function(self)
        if not self.moving then
            return
        end
        self.moving = false
        drag:Hide()
        self.draggedAt = GetTime()
    end)
    mm:HookScript("OnHide", function(self)
        self.moving = false
        drag:Hide()
    end)
    mm.drag = drag
end

-- animation runs only while needed: the alert pulse, or the slow red pulse
-- of the ring while something is missing
local function animate(self)
    local now = GetTime()
    local untilT = self.pulseUntil
    if untilT and now >= untilT then
        self.pulseUntil = nil
        untilT = nil
        self.icon:SetAlpha(1)
        self.badge:SetAlpha(1)
    end
    if untilT then
        local s = math.abs(math.sin((untilT - now) * 5))
        self.icon:SetAlpha(0.5 + 0.5 * s)
        self.badge:SetAlpha(0.55 + 0.45 * s)
    end
    if self.warn then
        local k = 0.5 + 0.5 * math.sin(now * 3)
        self.ring:SetVertexColor(1, 0.18 + 0.27 * k, 0.18 + 0.27 * k)
    end
    if not untilT and not self.warn then
        self:SetScript("OnUpdate", nil)
    end
end

local function set_anim()
    for _, b in ipairs({ btn, mm }) do
        if b.pulseUntil or b.warn then
            b:SetScript("OnUpdate", animate)
        else
            b:SetScript("OnUpdate", nil)
            b.icon:SetAlpha(1)
            b.badge:SetAlpha(1)
        end
    end
end

local function apply_button()
    if not btn then
        return
    end
    btn:SetScale(ns.db.ui.scale)
    apply_pos(btn, "button", 0, -160)
    btn:SetShown(not ns.db.ui.hidden)
    if mm then
        place_minimap()
        mm:SetShown(ns.db.ui.minimap)
    end
end

local function refresh_badge()
    if not btn then
        return
    end
    local miss = #ns.missing
    local warn = miss > 0
    local lowN = ns.db.opts.lowBadge and #ns.low or 0
    for _, b in ipairs({ btn, mm }) do
        b.badge:SetShown(warn)
        b.badge.n:SetText(miss > 9 and "9+" or ns.N(miss))
        b.lowBadge:SetShown(lowN > 0)
        b.lowBadge.n:SetText(lowN > 9 and "9+" or ns.N(lowN))
        b.lowBadge:ClearAllPoints()
        b.lowBadge:SetPoint("CENTER", b, "TOPLEFT", warn and 12 or 27, -4)
        b.warn = warn
        if warn then
            b.ring:SetVertexColor(1, 0.3, 0.3)
        else
            b.ring:SetVertexColor(1, 1, 1)
        end
    end
    set_anim()
    if UI.PeekShown() then
        UI.FillPeek()
    end
end

-- -------------------------------------------------------------- public
function UI.Open(v)
    if not win then
        return
    end
    if v == "notes" or v == "bag" then
        ns.db.ui.tab = v
    end
    if not win:IsShown() then
        if v == "settings" then
            view = "settings"
        elseif v then
            view = v
        end
        win:Show()
    elseif v then
        show(v)
    end
end

function UI.Close()
    if win then
        win:Hide()
    end
end

function UI.Toggle()
    if not win then
        return
    end
    if win:IsShown() then
        UI.Close()
    else
        UI.Open()
    end
end

function UI.IsOpen()
    return win and win:IsShown() or false
end

UI.Frames = function()
    return win, btn, pages, tabs, mm
end

-- shift-click on an item link: into the note being written, or onto the
-- bag list while that tab is open. Chat keeps the link when it is open.
local lastLink, lastAt = nil, 0
local function on_insert_link(link)
    if type(link) ~= "string" or not win or not win:IsShown() then
        return
    end
    if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
        return
    end
    local now = GetTime()
    if link == lastLink and now - lastAt < 0.1 then
        return
    end
    lastLink, lastAt = link, now
    local consumed = false
    if view == "editor" and pages.editor.body:HasFocus() then
        pages.editor.body:Insert(link)
        consumed = true
    elseif view == "bag" then
        local id = ns.LinkID(link)
        if id then
            UI.AddItem(id)
            consumed = true
        end
    end
    -- shift-click on a stack also opens the split box: not wanted here
    if consumed then
        ns.After(0, function()
            if StackSplitFrame and StackSplitFrame.IsShown and StackSplitFrame:IsShown() then
                pcall(StackSplitFrame.Hide, StackSplitFrame)
            end
        end)
    end
end

local function hook_links()
    if type(ChatEdit_InsertLink) == "function" then
        hooksecurefunc("ChatEdit_InsertLink", function(link)
            ns.Safe("link", on_insert_link, link)
        end)
    end
    if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.InsertLink) == "function" then
        hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
            ns.Safe("link", on_insert_link, link)
        end)
    end
end

local function popups()
    if type(StaticPopupDialogs) ~= "table" then
        return
    end
    StaticPopupDialogs["BAGNOTEBOOK_DELETE_NOTE"] = {
        text = "Delete the note \"%s\"?\nThis can not be undone.",
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function(self, data)
            ns.Safe("delete", function()
                local id = data or (self and self.data)
                ns.DeleteNote(id)
                if editing and editing.id == id then
                    editing = nil
                    show("notes")
                elseif view == "notes" then
                    UI.RefreshNotes()
                end
            end)
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    StaticPopupDialogs["BAGNOTEBOOK_DELETE_LIST"] = {
        text = "Delete the list \"%s\" and its %s items?",
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function(self, data)
            ns.Safe("delete list", function()
                local pf = data or (self and self.data)
                local idx
                for i, q in ipairs(ns.char.profiles) do
                    if q == pf then
                        idx = i
                    end
                end
                local ok, err = ns.DeleteProfile(idx)
                if pages.bag then
                    pages.bag.profPanel:Say(ok and ("Deleted \"" .. (pf and pf.name or "") .. "\".") or err, not ok)
                    if pages.bag.profPanel:IsShown() then
                        pages.bag.profPanel.name:SetText(ns.Profile().name)
                    end
                end
            end)
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    StaticPopupDialogs["BAGNOTEBOOK_IMPORT"] = {
        text = "Bag Notebook: %s shared a list with you:\n%s\n\nAdd it to your lists?",
        button1 = YES or "Yes",
        button2 = NO or "No",
        OnAccept = function(self, data)
            ns.Safe("import", function()
                ns.ImportShare(data or (self and self.data))
            end)
        end,
        timeout = 60,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
end

ns.On("login", function()
    build_window()
    build_button()
    build_minimap()
    popups()
    ns.Safe("hooks", hook_links)
    apply_button()
    refresh_badge()
end)

ns.On("counts", function()
    refresh_badge()
    if win and win:IsShown() then
        refresh_tabs()
        if view == "bag" then
            UI.RefreshBag()
        end
    end
end)

ns.On("items", function()
    if win and win:IsShown() and view == "bag" then
        UI.RefreshBag()
    end
end)

ns.On("iteminfo", function()
    if win and win:IsShown() and view == "bag" then
        UI.RefreshBag()
    end
    refresh_badge()
end)

ns.On("profiles", function()
    if win and win:IsShown() and view == "bag" then
        UI.RefreshBag()
    end
    refresh_badge()
end)

-- group or guild changed: the share buttons follow
ns.On("roster", function()
    UI.RefreshShare()
end)

ns.On("shareoffer", function(offer)
    if StaticPopupDialogs and StaticPopup_Show and StaticPopupDialogs["BAGNOTEBOOK_IMPORT"] then
        StaticPopup_Show("BAGNOTEBOOK_IMPORT", offer.sender, "\"" .. offer.name .. "\" (" .. ns.N(#offer.items) .. " items)", offer)
    end
end)

ns.On("notes", function()
    if win and win:IsShown() and view == "notes" then
        UI.RefreshNotes()
    end
end)

ns.On("options", function()
    apply_button()
    refresh_badge()
    if win then
        apply_pos(win, "window", 0, 40)
        if win:IsShown() and view == "settings" then
            UI.RefreshSettings()
        end
        UI.RefreshShare()
    end
end)

ns.On("alert", function()
    if btn then
        for _, b in ipairs({ btn, mm }) do
            if b:IsShown() then
                b.pulseUntil = GetTime() + 6
            end
        end
        set_anim()
    end
end)

-- -------------------------------------------------------- reminder popup
local rq, rpop = {}, nil
local function build_rpop()
    rpop = CreateFrame("Frame", "BagNotebookReminder", UIParent)
    rpop:SetSize(300, 104)
    rpop:SetPoint("TOP", UIParent, "TOP", 0, -150)
    rpop:SetFrameStrata("DIALOG")
    rpop:SetToplevel(true)
    rpop:SetClampedToScreen(true)
    rpop:EnableMouse(true)
    local bg = tex(rpop, "BACKGROUND", C.bg, 0.97)
    bg:SetAllPoints()
    border(rpop, C.accent)
    local bar = tex(rpop, "ARTWORK", C.accent)
    bar:SetPoint("TOPLEFT", rpop, "TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", rpop, "TOPRIGHT", -1, -1)
    bar:SetHeight(2)
    local icon = rpop:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(BOOK_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(16, 16)
    icon:SetPoint("TOPLEFT", rpop, "TOPLEFT", 10, -9)
    rpop.head = text(rpop, "GameFontNormal", C.accent)
    rpop.head:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    rpop.head:SetWidth(200)
    rpop.more = text(rpop, "GameFontDisableSmall", C.muted, "RIGHT")
    rpop.more:SetPoint("TOPRIGHT", rpop, "TOPRIGHT", -10, -11)
    rpop.more:SetWidth(70)
    rpop.title = text(rpop, "GameFontHighlight", C.text)
    rpop.title:SetPoint("TOPLEFT", rpop, "TOPLEFT", 10, -32)
    rpop.title:SetWidth(280)
    rpop.body = text(rpop, "GameFontDisableSmall", C.muted)
    rpop.body:SetPoint("TOPLEFT", rpop, "TOPLEFT", 10, -50)
    rpop.body:SetWidth(280)
    local function done()
        table.remove(rq, 1)
        UI.NextReminderPopup()
    end
    rpop.open = UI.Button(rpop, "Open note", 84, 22, function()
        local e = rq[1]
        done()
        if e then
            UI.Open()
            UI.OpenNote(e.id)
        end
    end)
    rpop.open:SetPoint("BOTTOMLEFT", rpop, "BOTTOMLEFT", 10, 10)
    rpop.snooze = UI.Button(rpop, "+5 min", 64, 22, function()
        local e = rq[1]
        if e then
            local ok, err = ns.SetReminder(e.id, time() + 300, "timer")
            if not ok then
                ns.Print(err)
            end
        end
        done()
    end)
    rpop.snooze:SetPoint("LEFT", rpop.open, "RIGHT", 6, 0)
    tip(rpop.snooze, "Snooze", "Remind me again in 5 minutes.")
    rpop.dismiss = UI.Button(rpop, "Dismiss", 70, 22, done)
    rpop.dismiss:SetPoint("BOTTOMRIGHT", rpop, "BOTTOMRIGHT", -10, 10)
    rpop:Hide()
end

function UI.NextReminderPopup()
    if not rpop then
        build_rpop()
    end
    local e = rq[1]
    if not e then
        rpop:Hide()
        return
    end
    rpop.head:SetText(e.missed and "Reminder (missed)" or "Reminder")
    rpop.more:SetText(#rq > 1 and ("+" .. ns.N(#rq - 1) .. " more") or "")
    rpop.title:SetText(e.title)
    rpop.body:SetText(e.body ~= "" and e.body or " ")
    rpop:Show()
end

function UI.ReminderQueue()
    return rq, rpop
end

ns.On("reminder", function(n, missed)
    for _, e in ipairs(rq) do
        if e.id == n.id then
            return
        end
    end
    table.insert(rq, { id = n.id, title = ns.NoteTitle(n), body = ns.NotePreview(n), missed = missed })
    while #rq > 20 do
        table.remove(rq, 1)
    end
    UI.NextReminderPopup()
end)

ns.On("reminders", function()
    if win and win:IsShown() then
        if view == "notes" then
            UI.RefreshNotes()
        elseif view == "editor" then
            UI.RefreshReminder()
        end
    end
    if UI.PeekShown() then
        UI.FillPeek()
    end
end)

ns.On("tick", function()
    if win and win:IsShown() then
        if view == "editor" then
            UI.RefreshReminder()
        elseif view == "notes" and ns.NextReminder() then
            pages.notes.list:Redraw()
        end
    end
    if UI.PeekShown() and ns.NextReminder() then
        UI.FillPeek()
    end
end)

ns.On("logout", function()
    if view == "editor" then
        finish_edit()
    end
end)

-- the screen size changed: put the saved positions back on it
local resize = CreateFrame("Frame")
for _, e in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    pcall(resize.RegisterEvent, resize, e)
end
resize:SetScript("OnEvent", function()
    if ns.db and btn then
        ns.Safe("resize", function()
            place_minimap()
            apply_button()
            apply_pos(win, "window", 0, 40)
        end)
    end
end)

-- Addon Compartment (the game's addon menu), when the client has it
function BagNotebook_OnCompartmentClick(_, button)
    ns.Safe("compartment", function()
        if button == "RightButton" then
            UI.Open("settings")
        else
            UI.Toggle()
        end
    end)
end

function BagNotebook_OnCompartmentEnter(_, frame)
    ns.Safe("compartment", function()
        if ns.char then
            UI.ShowPeek(frame or btn)
        end
    end)
end

function BagNotebook_OnCompartmentLeave()
    UI.HidePeek()
end
