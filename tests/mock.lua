-- A small fake of the WoW client API: enough to load Bag Notebook, fire
-- events, click buttons and type text. Run: lua5.1 tests/run.lua
local M = {}
M.time = 1000
M.events = {}
M.prints = {}
M.center = {}
M.sounds = 0
M.bags = {} -- [bag] = { [slot] = { id=, count= } }
M.bank = {} -- itemID -> count
M.items = {} -- itemID -> { name=, quality=, icon= } (cached in the client)
M.unknown = {} -- itemID -> true: the server says no such item
M.combat = false
M.instance = nil -- nil or { kind=, name=, id= }
M.cursor = nil
M.timers = {}
M.KNOWN_EVENTS = {
    ADDON_LOADED = 1, PLAYER_LOGIN = 1, PLAYER_ENTERING_WORLD = 1, PLAYER_LEAVING_WORLD = 1,
    ZONE_CHANGED_NEW_AREA = 1, READY_CHECK = 1, BAG_UPDATE_DELAYED = 1, BAG_UPDATE = 1,
    PLAYERBANKSLOTS_CHANGED = 1, BANKFRAME_OPENED = 1, PLAYER_REGEN_ENABLED = 1,
    GET_ITEM_INFO_RECEIVED = 1, PLAYER_LOGOUT = 1, UI_SCALE_CHANGED = 1, DISPLAY_SIZE_CHANGED = 1,
    CHAT_MSG_ADDON = 1, GROUP_ROSTER_UPDATE = 1, PLAYER_GUILD_UPDATE = 1,
}
M.chat = {} -- { text=, chat=, target= } sent with SendChatMessage
M.addon = {} -- { prefix=, text=, chat=, target= } sent with SendAddonMessage
M.prefixes = {}
M.group, M.raid, M.guild = false, false, false

local frames = {}
M.frames = frames
local Obj = {}
Obj.__index = function(t, k)
    local v = rawget(Obj, k)
    if v then
        return v
    end
    -- any other widget method (Capitalised): a harmless no-op; fields stay nil
    if type(k) == "string" and string.find(k, "^%u") then
        return function()
            return nil
        end
    end
    return nil
end

local function new(kind, parent, name)
    local o = setmetatable({
        kind = kind, parent = parent, name = name, scripts = {}, shown = true, w = 0, h = 0,
        text = "", alpha = 1, scale = 1, points = {}, children = {}, regions = {}, level = 1,
        events = {}, focus = false, min = 0, max = 0, value = 0, vscroll = 0, maxLetters = 0,
    }, Obj)
    if parent then
        table.insert(parent.children, o)
        o.level = (parent.level or 1) + 1
    end
    if name then
        _G[name] = o
    end
    return o
end
M.new = new

function Obj:GetObjectType() return self.kind end
function Obj:GetName() return self.name end
function Obj:GetParent() return self.parent end
function Obj:SetScript(k, f) self.scripts[k] = f end
function Obj:GetScript(k) return self.scripts[k] end
function Obj:HookScript(k, f)
    local old = self.scripts[k]
    if old then
        self.scripts[k] = function(...) old(...) f(...) end
    else
        self.scripts[k] = f
    end
end
function Obj:Fire(k, ...)
    local f = self.scripts[k]
    if f then
        return f(self, ...)
    end
end
function Obj:Show()
    if self.name == "BagNotebookConfirm" and not self.shown then
        table.insert(M.popups, { name = "CONFIRM", msg = self.msg and self.msg.text })
    end
    local was = self:IsVisible()
    self.shown = true
    if not was and self:IsVisible() then
        M.cascade(self, "OnShow")
    end
end
function Obj:Hide()
    local was = self:IsVisible()
    self.shown = false
    if was then
        M.cascade(self, "OnHide")
    end
end
function M.cascade(o, k)
    o:Fire(k)
    for _, c in ipairs(o.children) do
        if c.shown then
            M.cascade(c, k)
        end
    end
end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:IsShown() return self.shown end
function Obj:IsVisible()
    local o = self
    while o do
        if not o.shown then
            return false
        end
        o = o.parent
    end
    return true
end
function Obj:SetSize(w, h) self.w, self.h = w, h end
function Obj:SetWidth(w) self.w = w end
function Obj:SetHeight(h) self.h = h end
function Obj:GetWidth() return self.w end
function Obj:GetHeight() return self.h end
function Obj:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Obj:ClearAllPoints() self.points = {} end
function Obj:GetCenter() return 500, 400 end
function Obj:GetEffectiveScale() return self.scale end
function Obj:SetScale(s) self.scale = s end
function Obj:GetScale() return self.scale end
function Obj:SetAlpha(a) self.alpha = a end
function Obj:GetAlpha() return self.alpha end
function Obj:GetFrameLevel() return self.level end
function Obj:SetFrameLevel(l) self.level = l end
function Obj:CreateTexture() local t = new("Texture", self) return t end
function Obj:CreateFontString() local t = new("FontString", self) return t end
function Obj:SetText(t)
    t = t == nil and "" or tostring(t)
    if self.maxLetters > 0 and #t > self.maxLetters then
        t = string.sub(t, 1, self.maxLetters)
    end
    self.text = t
    if self.parent and self.parent.name == "BagNotebookCenter" and t ~= "" then
        table.insert(M.center, t)
    end
    if self.kind == "EditBox" then
        self:Fire("OnTextChanged", false)
    end
end
function Obj:GetText() return self.text end
function Obj:SetMaxLetters(n) self.maxLetters = n end
function Obj:GetNumLetters() return #self.text end
function Obj:Insert(s) self:Type(s) end
-- the player typing (OnTextChanged with userInput = true)
function Obj:Type(s)
    local t = self.text .. s
    if self.maxLetters > 0 and #t > self.maxLetters then
        t = string.sub(t, 1, self.maxLetters)
    end
    self.text = t
    self:Fire("OnTextChanged", true)
end
function Obj:SetFocus()
    if M.focused and M.focused ~= self then
        M.focused:ClearFocus()
    end
    M.focused = self
    self.focus = true
    self:Fire("OnEditFocusGained")
end
function Obj:ClearFocus()
    if self.focus then
        self.focus = false
        if M.focused == self then
            M.focused = nil
        end
        self:Fire("OnEditFocusLost")
    end
end
function Obj:HasFocus() return self.focus end
function Obj:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
function Obj:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function Obj:SetTexture(t) self.texture = t end
function Obj:SetVertexColor(r, g, b, a) self.vcolor = { r, g, b, a } end
function Obj:RegisterEvent(e)
    if not M.KNOWN_EVENTS[e] then
        error("Attempt to register unknown event \"" .. e .. "\"")
    end
    self.events[e] = true
    M.events[e] = M.events[e] or {}
    table.insert(M.events[e], self)
end
function Obj:SetMinMaxValues(a, b)
    self.min, self.max = a, b
    if self.value < a or self.value > b then
        self.value = math.max(a, math.min(b, self.value))
        self:Fire("OnValueChanged", self.value)
    end
end
function Obj:SetValue(v)
    v = math.max(self.min, math.min(self.max, v))
    self.value = v
    self:Fire("OnValueChanged", v)
end
function Obj:GetValue() return self.value end
function Obj:SetVerticalScroll(v) self.vscroll = v end
function Obj:GetVerticalScroll() return self.vscroll end
function Obj:GetVerticalScrollRange() return 0 end
function Obj:IsMouseOver() return false end
function Obj:SetEnabled(v) self.disabled = not v end
function Obj:IsEnabled() return not self.disabled end
function Obj:Click(button)
    if self.disabled then
        return
    end
    self:Fire("OnClick", button or "LeftButton")
end
function Obj:GetOwner() return self.owner end
function Obj:SetOwner(o) self.owner = o self.lines = {} end
function Obj:AddLine(t) self.lines = self.lines or {} table.insert(self.lines, t) end
function Obj:AddDoubleLine(a, b) self.lines = self.lines or {} table.insert(self.lines, a .. " | " .. b) end
function Obj:SetHyperlink() end
function Obj:AddMessage(t) table.insert(M.prints, t) end
function Obj:StartMoving() self.isMoving = true end
function Obj:StopMovingOrSizing() self.isMoving = false end

function CreateFrame(kind, name, parent)
    local f = new(kind, parent, name)
    table.insert(frames, f)
    return f
end

UIParent = new("Frame", nil, "UIParent")
UIParent.w, UIParent.h = 1920, 1080
DEFAULT_CHAT_FRAME = new("Frame", UIParent)
Minimap = new("Frame", UIParent, "Minimap")
Minimap.w, Minimap.h = 140, 140
M.cursorX, M.cursorY = 0, 0
function GetCursorPosition() return M.cursorX, M.cursorY end
GameTooltip = new("GameTooltip", UIParent, "GameTooltip")
GameTooltip.shown = false
RaidWarningFrame = new("Frame", UIParent)
UIErrorsFrame = new("Frame", UIParent)
StackSplitFrame = new("Frame", UIParent)
StackSplitFrame.shown = false
UISpecialFrames = {}
StaticPopupDialogs = {}
M.popups = {}
-- the addon must never write into Blizzard's popup/special-frame tables
-- (taint on the Forever client); its own confirm frame is used instead
function M.AcceptPopup()
    local f = _G.BagNotebookConfirm
    assert(f and f:IsShown(), "confirm frame shown")
    f.yes:Click()
end
YES, NO = "Yes", "No"
ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 }, [2] = { r = 0.1, g = 1, b = 0.1 }, [3] = { r = 0, g = 0.44, b = 0.87 }, [4] = { r = 0.64, g = 0.21, b = 0.93 } }
ChatTypeInfo = { RAID_WARNING = { r = 1, g = 0.28, b = 0 } }
SOUNDKIT = { RAID_WARNING = 8959 }
NUM_BAG_SLOTS = 4
SlashCmdList = {}

function RaidNotice_AddMessage(_, text) table.insert(M.center, text) end
function PlaySound() M.sounds = M.sounds + 1 end
function GetTime() return M.time end
function time() return math.floor(M.time) end
function UnitName(u)
    if u == "target" then return M.targetName, M.targetRealm end
    return "Tester"
end
function GetRealmName() return "Realm" end
function InCombatLockdown() return M.combat end
function UnitAffectingCombat() return M.combat end
function IsShiftKeyDown() return M.shift or false end
function IsInInstance()
    if M.instance then return true, M.instance.kind end
    return false, "none"
end
function GetInstanceInfo()
    local i = M.instance
    if not i then return "World", "none", 0, "", 0, 0, false, 0 end
    return i.name, i.kind, 1, "Normal", 5, 0, false, i.id
end
function GetCursorInfo()
    if M.cursor then return "item", M.cursor, "|cffffffff|Hitem:" .. M.cursor .. "::::|h[x]|h|r" end
    return nil
end
function ClearCursor() M.cursor = nil end
function ChatEdit_GetActiveWindow() return M.chatOpen and {} or nil end
function ChatEdit_InsertLink(link) return false end
function hooksecurefunc(a, b, c)
    if type(a) == "string" then
        local old = _G[a]
        _G[a] = function(...) local r = old(...) b(...) return r end
    else
        local old = a[b]
        a[b] = function(...) local r = old(...) c(...) return r end
    end
end
local function iteminfo(id)
    if type(id) == "string" then
        for k, v in pairs(M.items) do
            if string.lower(v.name) == string.lower(id) then
                id = k
            end
        end
        if type(id) == "string" then return nil end
    end
    local it = M.items[id]
    if not it then return nil end
    return it.name, "|cffffffff|Hitem:" .. id .. "::::|h[" .. it.name .. "]|h|r", it.quality or 1, 1, 1, "Misc", "Misc", 20, "", it.icon or 134400
end
C_Item = {
    GetItemInfo = iteminfo,
    GetItemIconByID = function(id) return M.items[id] and (M.items[id].icon or 134400) or 134400 end,
    GetItemCount = function(id, bank)
        local n = 0
        for _, slots in pairs(M.bags) do
            for _, s in pairs(slots) do
                if s.id == id then n = n + s.count end
            end
        end
        if bank then n = n + (M.bank[id] or 0) end
        return n
    end,
    RequestLoadItemDataByID = function(id) M.requested = (M.requested or 0) + 1 end,
}
C_Container = {
    GetContainerNumSlots = function(bag) return (bag >= 0 and bag <= 4) and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local s = M.bags[bag] and M.bags[bag][slot]
        if not s then return nil end
        return { itemID = s.id, stackCount = s.count, hyperlink = "|Hitem:" .. s.id .. "|h" }
    end,
}
C_Timer = {
    After = function(sec, fn) table.insert(M.timers, { at = M.time + sec, fn = fn }) end,
}
C_AddOns = { GetAddOnMetadata = function() return "1.0.0" end }
C_ChatInfo = {
    RegisterAddonMessagePrefix = function(p) M.prefixes[p] = true return true end,
    SendAddonMessage = function(prefix, text, chat, target)
        assert(#prefix <= 16 and #text <= 255, "addon message too long: " .. #text)
        table.insert(M.addon, { prefix = prefix, text = text, chat = chat, target = target })
    end,
}
function SendChatMessage(text, chat, lang, target)
    assert(#text <= 255, "chat message too long: " .. #text)
    table.insert(M.chat, { text = text, chat = chat, target = target })
end
function IsInGroup() return M.group or M.raid end
function IsInRaid() return M.raid end
function IsInGuild() return M.guild end
function UnitExists(u) return u == "target" and M.targetName ~= nil end
function UnitIsPlayer() return true end
function Ambiguate(n) return (string.match(n, "^([^%-]+)")) or n end
date = os.date
unpack = unpack or table.unpack

-- LEGACY = true: an older client (no C_Timer, C_Container, C_Item, raid notice)
if LEGACY then
    local ci, cc = C_Item, C_Container
    GetItemInfo = ci.GetItemInfo
    GetItemCount = ci.GetItemCount
    GetItemIcon = ci.GetItemIconByID
    GetContainerNumSlots = cc.GetContainerNumSlots
    function GetContainerItemInfo(bag, slot)
        local i = cc.GetContainerItemInfo(bag, slot)
        if not i then return nil end
        return 134400, i.stackCount, false, 1, false, false, i.hyperlink, false, false, i.itemID
    end
    C_Item, C_Container, C_AddOns = nil, nil, nil
    GetAddOnMetadata = function() return "1.0.0" end
    RaidNotice_AddMessage = nil
    function UIErrorsFrame:AddMessage(t) table.insert(M.center, t) end
    -- C_Timer gone: the addon's own OnUpdate timer runs; Advance drives OnUpdate
    C_Timer = nil
end

-- move time forward, running due timers in order
function M.Advance(sec)
    if LEGACY then
        local target = M.time + sec
        while M.time < target do
            M.time = math.min(target, M.time + 0.05)
            for _, f in ipairs(frames) do
                if f.shown and f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.05) end
            end
        end
        return
    end
    local target = M.time + sec
    while true do
        local best, bi = nil, nil
        for i, t in ipairs(M.timers) do
            if t.at <= target and (not best or t.at < best.at) then
                best, bi = t, i
            end
        end
        if not best then break end
        table.remove(M.timers, bi)
        if best.at > M.time then M.time = best.at end
        best.fn()
    end
    M.time = target
end

function M.Event(e, ...)
    for _, f in ipairs(M.events[e] or {}) do
        f:Fire("OnEvent", e, ...)
    end
end

function M.SetBag(bag, slot, id, count)
    M.bags[bag] = M.bags[bag] or {}
    M.bags[bag][slot] = id and { id = id, count = count or 1 } or nil
end

function M.Load(dir, ns)
    for _, f in ipairs({ "Core.lua", "UI.lua" }) do
        local chunk = assert(loadfile(dir .. f))
        chunk("BagNotebook", ns)
    end
end

return M
