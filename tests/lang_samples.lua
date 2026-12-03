-- Persian mode: the texts the code builds while it runs must all find their Persian text.
-- Run from the addon folder: lua5.1 tests/lang_samples.lua ./
local DIR = (arg and arg[1]) or './'
package.path = DIR .. 'tests/?.lua;' .. package.path
local M = dofile(DIR .. 'tests/mock.lua')
local ns = {}
M.Load(DIR, ns)
for _, f in ipairs({ 'Shape.lua', 'Lang_fa.lua', 'Lang.lua' }) do
    assert(loadfile(DIR .. f))('BagNotebook', ns)
end
local T = ns.Lang.T
local NLC = string.char(10)
local function q(s)
    return (string.gsub(s, '`', string.char(34)))
end

local passed, failed = 0, 0
local function ok(cond, what)
    if cond then
        passed = passed + 1
    else
        failed = failed + 1
        print('FAIL: ' .. what)
    end
end

local samples = {
    'Added Hearthstone.', 'Removed Hearthstone.', 'No note has `x` in it.', 'Made the list `Raid`.',
    'Renamed to `Raid`.', 'Deleted `Raid`.', 'You have 3, you need 5.', 'Orange at 100 or fewer.',
    'Orange from 100 down to 20, red under 20. Silent unless you turn on chat or sound in Settings.',
    'Off. Set an amount to see this item orange before it runs out (you need 20).',
    'Share `Default`  (7 items)', 'Share `Default`  (1 item)', '7 items', '1 item',
    'List: Default  (2/3)', 'Bag list  |cffff6060(3)|r', 'All packed, 2 getting low', 'All 7 packed',
    'All 7 packed  |cffff9a1e2 low|r', 'All 7 packed  (quiet: no alerts)', '(quiet: no alerts)', '(list is off)',
    '2 of 9 missing  (list is off)', '2 of 9 missing  |cffff9a1e1 low|r  (quiet: no alerts)', '2 missing (quiet lists)',
    '1 item missing', '3 items missing',
    'Click: open   Right-click: settings   Drag: move', 'Click: open   Right-click: settings   Locked',
    'Bag Notebook 1.4.0. Type /bnote for commands.', 'Bag Notebook . Type /bnote for commands.',
    '+2 more', '...and 3 more', 'Reminds you in 12m 05s  (at 21:30)', 'Reminder in 3h 05m',
    'Reminder in 5m: Buy arrows', 'in 2d 4h', 'in 45s', 'You are not in a party.', 'You are not in a guild.',
    'Minutes must be 1 to 10080 (7 days).', 'This list is full (100 items).',
    'You have 20 lists, the most it can keep.', 'You have 500 notes, the most it can keep. Delete one first.',
    'More than one item in your bags matches `x`. Type more of the name.',
    'No item called `x` in your bags. Drag it here, use From bags, or type its item ID.',
    'Sent `Default` to party.', 'Sent `Default` to Friend-Realm.', '02 Dec 18:20', 'Edited 02 Dec 18:20',
    'Delete the note `Hi`?' .. NLC .. 'This can not be undone.',
    'Delete the list `Raid` and its 5 items?',
    'Bag Notebook: Friend shared a list with you:' .. NLC .. '`Mix` (12 items)' .. NLC .. NLC .. 'Add it to your lists?',
    'No notes yet.' .. NLC .. 'Click + New note to write one.',
    'This list is empty.' .. NLC .. NLC .. 'Drag an item here, click From bags,' .. NLC .. 'or type its name above.',
    'Active: counted and warns you.' .. NLC .. 'Quiet: counted, never warns (no alerts, no red ring).' .. NLC .. 'Off: ignored completely.' .. NLC .. 'Click to change.',
}
for _, s in ipairs(samples) do
    local en = q(s)
    local fa = T(en)
    ok(fa ~= nil, 'has a Persian text: ' .. en)
    if fa then
        ok(not string.find(fa, '{', 1, true) and not string.find(fa, '@@', 1, true), 'no placeholder left: ' .. en)
        ok(type(ns.Lang.shape(fa)) == 'string', 'can be shaped: ' .. en)
    end
end

for en, fa in pairs(ns.FA.D) do
    ok(type(ns.Lang.shape(fa)) == 'string' and ns.Lang.shape(fa) ~= '', 'shapes: ' .. en)
end

-- the player's own texts must not be translated by accident
for _, s in ipairs({ 'Done', 'Share', 'Target', 'Add', 'Active', 'Notes', 'Hearthstone', 'Delete' }) do
    ok(T(s, 'raw') == nil and T(s, 'item') == nil, 'a note or item called ' .. s .. ' stays as typed')
end

print(string.format('%d passed, %d failed', passed, failed))
if failed > 0 then
    os.exit(1)
end
