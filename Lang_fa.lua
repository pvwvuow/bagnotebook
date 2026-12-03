-- Bag Notebook - Lang_fa.lua: the Persian texts (English -> Persian).
-- D = exact texts. P = patterns for texts with numbers or names in them: a template is a
-- string with {1} (the capture), {t1} (a time like 12m 05s), {T1} (a capture translated too),
-- {m1} (a month), or a function(caps) -> string.
-- S / PI = the only texts that may be translated where the text is the player's own
-- (note names, item names).
-- In every Persian text: ~ is a half space (ZWNJ), @@ is a new line.
local _, ns = ...
if type(ns) ~= 'table' then
    ns = _G.BagNotebook
end
local FA = { D = {}, P = {}, S = {}, PI = {} }
ns.FA = FA

local NL = string.char(10)
local ZW = string.char(226, 128, 140)
local function nl(s)
    return (string.gsub(s, '@@', NL))
end
local function fa(s)
    return (string.gsub(nl(s), '~', ZW))
end
local function d(en, text)
    FA.D[nl(en)] = fa(text)
end
local function p(pat, tpl)
    if type(tpl) == 'string' then
        tpl = fa(tpl)
    end
    FA.P[#FA.P + 1] = { nl(pat), tpl }
end
FA.fa = fa

FA.UNIT = { s = fa('ثانیه'), m = fa('دقیقه'), h = fa('ساعت'), d = fa('روز') }
FA.MON = {
    Jan = 'ژانویه', Feb = 'فوریه', Mar = 'مارس', Apr = 'آوریل', May = 'مه', Jun = 'ژوئن',
    Jul = 'ژوئیه', Aug = 'اوت', Sep = 'سپتامبر', Oct = 'اکتبر', Nov = 'نوامبر', Dec = 'دسامبر',
}

local WHERE = { party = 'Party', raid = 'Raid', guild = 'گیلد', whisper = 'ویسپر' }
local function where(w)
    return WHERE[string.lower(w)] or w
end

-- the text after "All 7 packed" / "1 of 7 missing": an orange part and a quiet / off part
function FA.sfx(s)
    local out = ''
    local n, rest = string.match(s, '^  |cffff9a1e(%d+) low|r(.*)$')
    if n then
        out = out .. '  |cffff9a1e' .. n .. fa(' مورد رو به اتمام') .. '|r'
        s = rest
    end
    if s == '  (quiet: no alerts)' then
        out = out .. fa('  (بی~صدا: بدون هشدار)')
    elseif s == '  (list is off)' then
        out = out .. fa('  (لیست خاموش است)')
    end
    return out
end

-- player's own texts: only these may be translated
FA.S['Untitled note'] = fa('یادداشت بدون عنوان')
FA.PI[1] = { '^Item #(%d+)$', fa('آیتم #{1}') }
FA.PI[2] = { '^Unknown item #(%d+)$', fa('آیتم ناشناخته #{1}') }

-- ---------------------------------------------------------------- window
d('Notes', 'یادداشت~ها')
d('Bag list', 'لیست بگ')
p('^Bag list  |cffff6060%((%d+)%)|r$', 'لیست بگ  |cffff6060({1})|r')
d('Settings', 'تنظیمات')
d('Language', 'زبان')
p('^Bag Notebook (.-)%. Type /bnote for commands%.$', 'Bag Notebook {1}. برای دیدن دستورها /bnote را بنویسید.')

-- ------------------------------------------------------------ notes page
d('+ New note', '+ یادداشت جدید')
d('Search notes', 'جستجو در یادداشت~ها')
d('No notes yet.@@Click + New note to write one.', 'هنوز یادداشتی ندارید.@@روی «+ یادداشت جدید» بزنید و بنویسید.')
p([[^No note has "(.*)" in it%.$]], 'یادداشتی با «{1}» پیدا نشد.')
d('< Notes', '< یادداشت~ها')
d('Delete', 'حذف')
d('Remind', 'یادآوری')
d('Timer / reminder', 'تایمر / یادآوری')
d('Get reminded about this note in some minutes or at a time.', 'این یادداشت را بعد از چند دقیقه یا در یک ساعت مشخص به شما یادآوری می~کند.')
d('Title (optional)', 'عنوان (اختیاری)')
d('Saved', 'ذخیره شد')
p('^Edited (%d+) (%a+) (%d+:%d+)$', 'ویرایش: {1} {m2} {3}')
p('^(%d+) (%a+) (%d+:%d+)$', '{1} {m2} {3}')
d('Remind me about this note', 'یادآوری این یادداشت')
d('Done', 'تمام')
d('In', 'بعد از')
d('min', 'دقیقه')
d('Start', 'شروع')
d('At', 'ساعت')
d('Set', 'ثبت')
d([[24-hour time, your computer's clock]], 'ساعت 24 ساعته، طبق ساعت کامپیوتر')
d('Clear', 'پاک کردن')
d('No reminder set.', 'یادآوری تنظیم نشده است.')
p('^Reminder in (%d+%a[ %w]-): (.*)$', 'یادآوری تا {t1} دیگر: {2}')
p('^Reminder in (%d+%a[ %w]*)$', 'یادآوری تا {t1} دیگر')
p('^Reminds you in (%d+%a[ %w]-)  %(at (%d+:%d+)%)$', 'یادآوری تا {t1} دیگر  (ساعت {2})')
p('^in (%d+%a[ %w]*)$', '{t1} دیگر')
d('Reminder', 'یادآوری')
d('Reminder (missed)', 'یادآوری (از دست رفته)')
d('Open note', 'باز کردن')
d('+5 min', '+5 دقیقه')
d('Snooze', 'به تعویق')
d('Remind me again in 5 minutes.', '5 دقیقه بعد دوباره یادآوری کن.')
d('Dismiss', 'بستن')
p('^%+(%d+) more$', '+{1} مورد دیگر')
p('^%.%.%.and (%d+) more$', '...و {1} مورد دیگر')

-- messages of the reminder code
d('Type the minutes, for example 15.', 'تعداد دقیقه را بنویسید، مثلاً 15.')
p('^Minutes must be 1 to (%d+) %(7 days%)%.$', 'دقیقه باید بین 1 تا {1} (7 روز) باشد.')
d('Use 24-hour time, for example 21:30.', 'ساعت را به صورت 24 ساعته بنویسید، مثلاً 21:30.')
d('That note is gone.', 'آن یادداشت دیگر وجود ندارد.')
d('That is not a valid time.', 'این زمان معتبر نیست.')
d('That time has already passed.', 'این زمان گذشته است.')
p('^You have (%d+) notes, the most it can keep%. Delete one first%.$', '{1} یادداشت دارید و بیشتر از این نگهداری نمی~شود. اول یکی را حذف کنید.')

-- ----------------------------------------------------------- bag page
d('Active', 'فعال')
d('Quiet', 'بی~صدا')
d('Off', 'خاموش')
d('off', 'خاموش')
d('Lists', 'لیست~ها')
d('Switch lists (profiles), make new ones, rename or delete them.', 'بین لیست~ها جابه~جا شوید، لیست جدید بسازید، نامشان را عوض کنید یا حذفشان کنید.')
d('List state', 'وضعیت لیست')
d('Active: counted and warns you.@@Quiet: counted, never warns (no alerts, no red ring).@@Off: ignored completely.@@Click to change.', 'فعال: شمرده می~شود و هشدار می~دهد.@@بی~صدا: شمرده می~شود ولی هشدار نمی~دهد (بدون هشدار و بدون حلقه~ی قرمز).@@خاموش: کاملاً نادیده گرفته می~شود.@@برای تغییر کلیک کنید.')
d('Share', 'اشتراک')
d('Send this list to party, raid, guild or a player.', 'این لیست را برای Party، Raid، گیلد یا یک بازیکن بفرستید.')
d('Item name or ID', 'نام آیتم یا ID')
d('Add', 'افزودن')
d('From bags', 'از بگ~ها')
d('Pick items straight from what you carry.', 'آیتم~ها را مستقیم از چیزهایی که همراه دارید انتخاب کنید.')
d('Drag items onto the list, or use From bags. - and + set how many.', 'آیتم را بکشید روی لیست یا «از بگ~ها» را بزنید. با - و + تعداد را تعیین کنید.')
d('Remove from the list', 'حذف از لیست')
d('Need one more', 'یکی بیشتر لازم است')
d('Shift-click: 10 more', 'با Shift: 10 تا بیشتر')
d('Need one less', 'یکی کمتر لازم است')
d('Shift-click: 10 less', 'با Shift: 10 تا کمتر')
d('Early warning', 'هشدار زودهنگام')
d('Click to turn this item orange before it runs out.', 'کلیک کنید تا این آیتم قبل از تمام شدن نارنجی شود.')
p('^You have (%d+), you need (%d+)%.$', '{1} تا دارید، {2} تا لازم است.')
p('^Orange at (%d+) or fewer%.$', 'نارنجی در {1} یا کمتر.')
d('Right-click: early (orange) warning', 'راست~کلیک: هشدار زودهنگام (نارنجی)')
d('On your list', 'در لیست شماست')
d('Click to add', 'برای افزودن کلیک کنید')
p('^Item #(%d+)$', 'آیتم #{1}')
p('^Unknown item #(%d+)$', 'آیتم ناشناخته #{1}')
d('Check now', 'الان بررسی کن')
d('Lists in chat what is missing from your bags (active and quiet lists).', 'در چت نشان می~دهد چه چیزی در بگ شما نیست (لیست~های فعال و بی~صدا).')
d('Click an item to add it', 'روی یک آیتم کلیک کنید تا اضافه شود')
d('Your bags are empty.', 'بگ~های شما خالی است.')
d('This list is empty.@@@@Drag an item here, click From bags,@@or type its name above.', 'این لیست خالی است.@@@@یک آیتم را اینجا بکشید، «از بگ~ها» را بزنید@@یا نامش را در بالا بنویسید.')
d('(quiet: no alerts)', '(بی~صدا: بدون هشدار)')
d('(list is off)', '(لیست خاموش است)')
p('^All (%d+) packed(.*)$', function(c)
    return fa('هر ') .. c[1] .. fa(' مورد آماده است') .. FA.sfx(c[2])
end)
p('^(%d+) of (%d+) missing(.*)$', function(c)
    return c[1] .. fa(' از ') .. c[2] .. fa(' مورد در بگ نیست') .. FA.sfx(c[3])
end)

-- lists (profiles)
d('Your lists', 'لیست~های شما')
p('^List: (.*)$', 'لیست: {1}')
d('List name', 'نام لیست')
d('New', 'جدید')
d('Rename', 'تغییر نام')
p('^(%d+) items?$', '{1} آیتم')
d('Type a name for the list first.', 'اول یک نام برای لیست بنویسید.')
p('^You have (%d+) lists, the most it can keep%.$', '{1} لیست دارید و بیشتر از این نگهداری نمی~شود.')
d('That list is gone.', 'آن لیست دیگر وجود ندارد.')
d('This is your only list. Make another one first.', 'این تنها لیست شماست. اول یک لیست دیگر بسازید.')
p([[^Made the list "(.*)"%.$]], 'لیست «{1}» ساخته شد.')
p([[^Renamed to "(.*)"%.$]], 'نام لیست به «{1}» تغییر کرد.')
p([[^Deleted "(.*)"%.$]], '«{1}» حذف شد.')

-- hints when adding items
p('^Added (.*)%.$', '{1} اضافه شد.')
p('^Removed (.*)%.$', '{1} حذف شد.')
d('Type an item name or ID, or drag an item onto the list.', 'نام یا ID آیتم را بنویسید یا آیتم را روی لیست بکشید.')
p([[^More than one item in your bags matches "(.*)"%. Type more of the name%.$]], 'بیش از یک آیتم در بگ شما با «{1}» جور است. بخش بیشتری از نام را بنویسید.')
p([[^No item called "(.*)" in your bags%. Drag it here, use From bags, or type its item ID%.$]], 'آیتمی به نام «{1}» در بگ شما نیست. آن را اینجا بکشید، «از بگ~ها» را بزنید یا ID آیتم را بنویسید.')
d('Not ready yet.', 'هنوز آماده نیست.')
d('That is not a valid item.', 'این آیتم معتبر نیست.')
d('Already on your list.', 'از قبل در لیست شماست.')
p('^This list is full %((%d+) items%)%.$', 'این لیست پر است ({1} آیتم).')

-- early warning panel
d('Orange at', 'نارنجی در')
d('or fewer', 'یا کمتر')
d('Turn off', 'خاموش کردن')
p('^Orange from (%d+) down to (%d+), red under (%d+)%. Silent unless you turn on chat or sound in Settings%.$', 'از {1} تا {2} نارنجی، کمتر از {3} قرمز. بی~صداست، مگر اینکه چت یا صدا را در تنظیمات روشن کنید.')
p('^Off%. Set an amount to see this item orange before it runs out %(you need (%d+)%)%.$', 'خاموش. یک مقدار تعیین کنید تا این آیتم قبل از تمام شدن نارنجی شود ({1} تا لازم دارید).')

-- share panel
p([[^Share "(.*)"  %((%d+) items?%)$]], 'اشتراک «{1}»  ({2} آیتم)')
d('Sends the list as item links anyone can click. Players with Bag Notebook can also import it.', 'لیست را به شکل لینک آیتم می~فرستد که همه می~توانند روی آن کلیک کنند. بازیکنانی که Bag Notebook دارند می~توانند آن را وارد هم بکنند.')
d('Guild', 'گیلد')
d('Player name', 'نام بازیکن')
d('Target', 'تارگت')
d('Use my target', 'استفاده از تارگت من')
d('Fills in the name of the player you have targeted.', 'نام بازیکنی را که تارگت کرده~اید می~نویسد.')
d('Whisper', 'ویسپر')
d('Also send it so their Bag Notebook can import it', 'برای وارد کردن در Bag Notebook گیرنده هم بفرست')
d('Without this they only get the chat links.', 'بدون این، فقط لینک~های چت را دریافت می~کنند.')
d('Ask me when someone shares a list with me', 'وقتی کسی لیستی برایم می~فرستد از من بپرس')
d('Off: lists other players send you are ignored.', 'خاموش: لیست~هایی که بازیکنان دیگر می~فرستند نادیده گرفته می~شوند.')
d('Target a player first.', 'اول یک بازیکن را تارگت کنید.')
d('No list to share.', 'لیستی برای اشتراک نیست.')
d('This list is empty: add items first.', 'این لیست خالی است: اول آیتم اضافه کنید.')
d('Pick where to send it.', 'مقصد را انتخاب کنید.')
d([[Type the player's name (no spaces).]], 'نام بازیکن را بنویسید (بدون فاصله).')
d('That is you.', 'این خودتان هستید.')
p('^You are not in a (%a+)%.$', function(c)
    return fa('شما در ') .. where(c[1]) .. fa(' نیستید.')
end)
d('Still sending the last share, wait a moment.', 'هنوز اشتراک قبلی در حال ارسال است، کمی صبر کنید.')
d('The game blocks addon chat right now (boss fight or timed run). Try again after.', 'بازی همین حالا چت ادآن~ها را مسدود کرده است (مبارزه با باس یا Mythic+). بعداً دوباره تلاش کنید.')
p([[^Sent "(.*)" to (.*)%.$]], function(c)
    return fa('«') .. c[1] .. fa('» به ') .. where(c[2]) .. fa(' ارسال شد.')
end)

-- -------------------------------------------------------- settings page
d('Alerts', 'هشدارها')
d('Getting low (orange)', 'رو به اتمام (نارنجی)')
d('Counting', 'شمارش')
d('Buttons', 'دکمه~ها')
d('Warn me when something is missing', 'وقتی چیزی کم است هشدار بده')
d('Turns every automatic alert below on or off.', 'همه~ی هشدارهای خودکار زیر را روشن یا خاموش می~کند.')
d('When I log in', 'هنگام ورود به بازی')
d('When I enter a dungeon or raid', 'هنگام ورود به دانجن یا Raid')
d('On a ready check', 'هنگام Ready Check')
d('When an item drops under what I need', 'وقتی آیتمی از مقدار لازم کمتر شود')
d('Example: you drink your last potion.', 'مثلاً آخرین Potion خود را می~نوشید.')
d('Wait until combat ends', 'تا پایان نبرد صبر کن')
d([[The "running low" alert waits for the end of the fight.]], 'هشدار «در حال تمام شدن» تا پایان مبارزه منتظر می~ماند.')
d('Play a sound', 'پخش صدا')
d('Show it in the middle of the screen', 'نمایش در وسط صفحه')
d('Write it in chat (with item links)', 'نوشتن در چت (با لینک آیتم)')
d('With this and the middle-of-screen message both off, chat is used anyway.', 'اگر این گزینه و نمایش وسط صفحه هر دو خاموش باشند، باز هم از چت استفاده می~شود.')
d('Orange counter on the buttons', 'شمارنده~ی نارنجی روی دکمه~ها')
d('Counts items at or under their early-warning amount. Set it per item: click the count in the Bag list.', 'آیتم~هایی را می~شمارد که به مقدار هشدار زودهنگامشان رسیده~اند. برای هر آیتم جدا تنظیم می~شود: در لیست بگ روی تعداد کلیک کنید.')
d('Write it in chat when an item gets low', 'وقتی آیتمی رو به اتمام است در چت بنویس')
d('Off by default: orange is meant to be quiet.', 'پیش~فرض خاموش است: نارنجی قرار است بی~صدا باشد.')
d('Play a soft click when an item gets low', 'وقتی آیتمی رو به اتمام است صدای کلیک آرام پخش کن')
d('Off by default.', 'پیش~فرض خاموش است.')
d('Count items in my bank too', 'آیتم~های بانک را هم بشمار')
d([[Off: only the bags count, the safe choice for "do I have it with me".]], 'خاموش: فقط بگ~ها شمرده می~شوند؛ انتخاب مطمئن برای «همراهم هست یا نه».')
d('Show the minimap button', 'نمایش دکمه~ی Minimap')
d('On the edge of the minimap; drag it around the edge.', 'روی لبه~ی Minimap؛ آن را دور لبه بکشید.')
d('Show the floating button', 'نمایش دکمه~ی شناور')
d('Hidden: open the notebook with /bnote or the minimap button.', 'پنهان: دفترچه را با /bnote یا دکمه~ی Minimap باز کنید.')
d('Lock both buttons in place', 'قفل کردن هر دو دکمه')
d('Floating button size', 'اندازه~ی دکمه~ی شناور')
d('Reset positions', 'بازنشانی جایگاه~ها')

-- ------------------------------------------------------ hover panel
d('Nothing to check: lists empty or off', 'چیزی برای بررسی نیست (لیست خالی یا خاموش)')
p('^All packed, (%d+) getting low$', 'همه آماده؛ {1} مورد رو به اتمام')
p('^(%d+) missing %(quiet lists%)$', '{1} مورد در بگ نیست (لیست~های بی~صدا)')
p('^(%d+) items? missing$', '{1} مورد در بگ نیست')
p('^Click: open   Right%-click: settings   (.*)$', function(c)
    return fa('کلیک: بازکردن   راست~کلیک: تنظیمات   ') .. (c[1] == 'Locked' and fa('قفل') or fa('کشیدن: جابه~جایی'))
end)

-- ----------------------------------------------------------- popups
d('Yes', 'بله')
d('No', 'خیر')
p([[^Delete the note "(.*)"%?@@This can not be undone%.$]], 'یادداشت «{1}» حذف شود؟@@این کار قابل بازگشت نیست.')
p([[^Delete the list "(.*)" and its (%d+) items%?$]], 'لیست «{1}» و {2} آیتم آن حذف شود؟')
p([[^Bag Notebook: (.-) shared a list with you:@@"(.*)" %((%d+) items%)@@@@Add it to your lists%?$]], 'Bag Notebook: {1} یک لیست برای شما فرستاد:@@«{2}» ({3} آیتم)@@@@به لیست~های شما اضافه شود؟')
