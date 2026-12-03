-- Bag Notebook - Shape.lua: Arabic-script reshaper and bidi for font strings.
-- The same code as WoWFA's Shape.lua (the game draws Persian letters as typed, so they need
-- their joined forms, and a right-to-left line must be put in visual order).
local _, ns = ...
if type(ns) ~= 'table' then
    ns = _G.BagNotebook
end

local M = {}

local RJ = 1
local DJ = 2
local F = {}
local function d(letter, form)
    F[letter] = { DJ, form, form + 1, form + 2, form + 3 }
end
local function r(letter, form)
    F[letter] = { RJ, form, form + 1 }
end
local function hj(letter, form)
    F[letter] = { RJ, form, form }
end

hj(0x0621, 0xFE80)
r(0x0622, 0xFE81)
r(0x0623, 0xFE83)
r(0x0624, 0xFE85)
r(0x0625, 0xFE87)
d(0x0626, 0xFE89)
r(0x0627, 0xFE8D)
d(0x0628, 0xFE8F)
r(0x0629, 0xFE93)
d(0x062A, 0xFE95)
d(0x062B, 0xFE99)
d(0x062C, 0xFE9D)
d(0x062D, 0xFEA1)
d(0x062E, 0xFEA5)
r(0x062F, 0xFEA9)
r(0x0630, 0xFEAB)
r(0x0631, 0xFEAD)
r(0x0632, 0xFEAF)
d(0x0633, 0xFEB1)
d(0x0634, 0xFEB5)
d(0x0635, 0xFEB9)
d(0x0636, 0xFEBD)
d(0x0637, 0xFEC1)
d(0x0638, 0xFEC5)
d(0x0639, 0xFEC9)
d(0x063A, 0xFECD)
d(0x0641, 0xFED1)
d(0x0642, 0xFED5)
d(0x0643, 0xFED9)
d(0x0644, 0xFEDD)
d(0x0645, 0xFEE1)
d(0x0646, 0xFEE5)
d(0x0647, 0xFEE9)
r(0x0648, 0xFEED)
r(0x0649, 0xFEEF)
d(0x064A, 0xFEF1)
d(0x067E, 0xFB56)
d(0x0686, 0xFB7A)
r(0x0698, 0xFB8A)
d(0x06A9, 0xFB8E)
d(0x06AF, 0xFB92)
d(0x06CC, 0xFBFC)
r(0x06C0, 0xFBA4)
d(0x06AD, 0xFBD3)

local HAMZA = 0x0621
local LAM = 0x0644
local LAM_ALEF = {
    [0x0622] = { 0xFEF5, 0xFEF6 },
    [0x0623] = { 0xFEF7, 0xFEF8 },
    [0x0625] = { 0xFEF9, 0xFEFA },
    [0x0627] = { 0xFEFB, 0xFEFC },
}

local ZWNJ = 0x200C

local function is_mark(cp)
    return (cp >= 0x064B and cp <= 0x065F) or cp == 0x0670 or (cp >= 0x06D6 and cp <= 0x06DC)
end

local function is_arabic(cp)
    return (cp >= 0x0600 and cp <= 0x06FF) or (cp >= 0xFB50 and cp <= 0xFDFF) or (cp >= 0xFE70 and cp <= 0xFEFF)
end

local function is_alnum(cp)
    return cp ~= nil
        and ((cp >= 0x41 and cp <= 0x5A) or (cp >= 0x61 and cp <= 0x7A) or (cp >= 0x30 and cp <= 0x39)
        or (cp >= 0x6F0 and cp <= 0x6F9) or (cp >= 0x660 and cp <= 0x669))
end

local GLUE_MID = { [0x2E] = true, [0x2F] = true, [0x2D] = true, [0x5F] = true, [0x3A] = true, [0x27] = true, [0x26] = true }

local function decode(s)
    local cps = {}
    local i = 1
    local n = #s
    while i <= n do
        local b = string.byte(s, i)
        local cp, step
        if b < 0x80 then
            cp, step = b, 1
        elseif b < 0xE0 then
            cp, step = (b - 0xC0) * 64 + (string.byte(s, i + 1) or 0) - 0x80, 2
        elseif b < 0xF0 then
            cp, step = (b - 0xE0) * 4096 + ((string.byte(s, i + 1) or 0) - 0x80) * 64 + (string.byte(s, i + 2) or 0) - 0x80, 3
        else
            cp, step = (b - 0xF0) * 262144 + ((string.byte(s, i + 1) or 0) - 0x80) * 4096 + ((string.byte(s, i + 2) or 0) - 0x80) * 64 + (string.byte(s, i + 3) or 0) - 0x80, 4
        end
        cps[#cps + 1] = cp
        i = i + step
    end
    return cps
end

local function encode(cp)
    if cp < 0x80 then
        return string.char(cp)
    end
    if cp < 0x800 then
        return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
    end
    if cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
    end
    return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64, 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

function M.reshape(cps, cols)
    local n = #cps
    local out = {}
    local oc = cols and {} or nil
    local i = 1
    while i <= n do
        local cp = cps[i]
        if cp == ZWNJ then
            i = i + 1
        elseif is_mark(cp) then
            out[#out + 1] = cp
            if oc then
                oc[#out] = cols[i]
            end
            i = i + 1
        else
            local f = F[cp]
            if not f then
                out[#out + 1] = cp
                if oc then
                    oc[#out] = cols[i]
                end
                i = i + 1
            else
                local prev_ok = false
                local j = i - 1
                while j >= 1 and is_mark(cps[j]) do
                    j = j - 1
                end
                if j >= 1 and cps[j] ~= ZWNJ then
                    local pf = F[cps[j]]
                    prev_ok = pf ~= nil and pf[1] == DJ
                end
                local k = i + 1
                while k <= n and is_mark(cps[k]) do
                    k = k + 1
                end
                local next_cp = (k <= n and cps[k] ~= ZWNJ) and cps[k] or nil
                local lam = (cp == LAM and next_cp and LAM_ALEF[next_cp]) or nil
                if lam then
                    out[#out + 1] = prev_ok and lam[2] or lam[1]
                    if oc then
                        oc[#out] = cols[i]
                    end
                    i = k + 1
                else
                    local form
                    if f[1] == DJ then
                        local next_joins = next_cp ~= nil and next_cp ~= HAMZA and F[next_cp] ~= nil
                        if prev_ok and next_joins then
                            form = f[5]
                        elseif prev_ok then
                            form = f[3]
                        elseif next_joins then
                            form = f[4]
                        else
                            form = f[2]
                        end
                    else
                        form = prev_ok and f[3] or f[2]
                    end
                    out[#out + 1] = form
                    if oc then
                        oc[#out] = cols[i]
                    end
                    i = i + 1
                end
            end
        end
    end
    return out, oc
end

local function to_string(cps)
    local out = {}
    for i = 1, #cps do
        out[i] = encode(cps[i])
    end
    return table.concat(out)
end

function M.shape_only(text)
    return to_string((M.reshape(decode(text))))
end

local MIRROR = { ['('] = ')', [')'] = '(', ['['] = ']', [']'] = '[', ['{'] = '}', ['}'] = '{', ['<'] = '>', ['>'] = '<' }

local function latin_number_before(cps, idx)
    local c = cps[idx - 1]
    if not (c and ((c >= 0x30 and c <= 0x39) or (c >= 0x6F0 and c <= 0x6F9) or (c >= 0x660 and c <= 0x669))) then
        return false
    end
    for j = idx - 2, 1, -1 do
        c = cps[j]
        if (c >= 0x41 and c <= 0x5A) or (c >= 0x61 and c <= 0x7A) then
            return true
        end
        local digit = (c >= 0x6F0 and c <= 0x6F9) or (c >= 0x660 and c <= 0x669)
        if not digit and is_arabic(c) then
            return false
        end
    end
    return false
end

local function classify(cps, idx)
    local cp = cps[idx]
    if is_alnum(cp) then
        return 'L'
    end
    if cp == 0x66A and latin_number_before(cps, idx) then
        return 'L'
    end
    if is_arabic(cp) then
        return 'R'
    end
    local p, nx = cps[idx - 1], cps[idx + 1]
    if cp == 0x24 then
        return is_alnum(nx) and 'L' or 'N'
    elseif cp == 0x25 then
        return is_alnum(p) and 'L' or 'N'
    elseif cp == 0x2B or (cp == 0x2D and not is_alnum(p)) then
        if is_alnum(nx) or (is_alnum(p) and not is_alnum(nx)) then
            return 'L'
        end
        return 'N'
    elseif GLUE_MID[cp] then
        return (is_alnum(p) and is_alnum(nx)) and 'L' or 'N'
    end
    return 'N'
end

function M.bidi(cps, cols)
    local runs = {}
    local cur, curc, kind = {}, {}, nil
    local function flush()
        if #cur > 0 then
            runs[#runs + 1] = { kind = kind, cps = cur, cols = curc }
        end
    end
    for idx, cp in ipairs(cps) do
        local k = classify(cps, idx)
        if k ~= kind then
            flush()
            cur, curc, kind = {}, {}, k
        end
        cur[#cur + 1] = cp
        curc[#curc + 1] = cols and cols[idx] or 0
    end
    flush()

    do
        local function has_letter(run)
            for _, cp in ipairs(run.cps) do
                if (cp >= 0x41 and cp <= 0x5A) or (cp >= 0x61 and cp <= 0x7A) then
                    return true
                end
            end
            return false
        end
        local function money_next(ri)
            local j = ri + 1
            while runs[j] and runs[j].kind == 'N' do
                j = j + 1
            end
            local nx = runs[j]
            if not nx or nx.kind ~= 'L' then
                return false
            end
            local w = {}
            for _, cp in ipairs(nx.cps) do
                if (cp >= 0x41 and cp <= 0x5A) or (cp >= 0x61 and cp <= 0x7A) then
                    w[#w + 1] = string.char(cp)
                else
                    break
                end
            end
            local word = string.lower(table.concat(w))
            return word == 'gold' or word == 'silver' or word == 'copper'
        end
        local prev = 'R'
        for ri, run in ipairs(runs) do
            if run.kind == 'R' then
                prev = 'R'
            elseif run.kind == 'L' then
                if has_letter(run) then
                    prev = 'L'
                elseif prev == 'R' and not money_next(ri) then
                    run.kind = 'E'
                end
            end
        end
    end

    local i = 1
    while i <= #runs do
        if runs[i].kind == 'N' then
            local j = i
            while j <= #runs and runs[j].kind == 'N' do
                j = j + 1
            end
            local left = (i > 1 and runs[i - 1].kind) or 'R'
            local right = (j <= #runs and runs[j].kind) or 'R'
            if left == 'E' then
                left = 'R'
            end
            if right == 'E' then
                right = 'R'
            end
            local k = (left == right) and left or 'R'
            for x = i, j - 1 do
                runs[x].kind = k
            end
            i = j
        else
            i = i + 1
        end
    end

    local merged = {}
    for _, run in ipairs(runs) do
        local last = merged[#merged]
        if last and last.kind == run.kind and run.kind ~= 'E' then
            for x, cp in ipairs(run.cps) do
                last.cps[#last.cps + 1] = cp
                last.cols[#last.cols + 1] = run.cols[x]
            end
        else
            merged[#merged + 1] = run
        end
    end
    runs = merged

    local out, outc = {}, {}
    for ri = #runs, 1, -1 do
        local run = runs[ri]
        if run.kind == 'R' then
            local clusters, ci = {}, 1
            while ci <= #run.cps do
                local cl = { cps = { run.cps[ci] }, cols = { run.cols[ci] } }
                ci = ci + 1
                while ci <= #run.cps and is_mark(run.cps[ci]) do
                    cl.cps[#cl.cps + 1] = run.cps[ci]
                    cl.cols[#cl.cols + 1] = run.cols[ci]
                    ci = ci + 1
                end
                clusters[#clusters + 1] = cl
            end
            for k = #clusters, 1, -1 do
                local cl = clusters[k]
                for x, cp in ipairs(cl.cps) do
                    local ch = encode(cp)
                    out[#out + 1] = (#ch == 1 and MIRROR[ch]) or ch
                    outc[#outc + 1] = cl.cols[x]
                end
            end
        else
            for x, cp in ipairs(run.cps) do
                out[#out + 1] = encode(cp)
                outc[#outc + 1] = run.cols[x]
            end
        end
    end
    if cols then
        return out, outc
    end
    return table.concat(out)
end

local function parse_colors(cps)
    local out, cols, hexes, idx_of = {}, {}, {}, {}
    local cur = 0
    local i, n = 1, #cps
    while i <= n do
        local cp = cps[i]
        local hex = nil
        if cp == 0x7C and cps[i + 1] == 0x63 and i + 9 <= n then
            local parts = {}
            for j = i + 2, i + 9 do
                local dg = cps[j]
                if dg and ((dg >= 0x30 and dg <= 0x39) or (dg >= 0x41 and dg <= 0x46) or (dg >= 0x61 and dg <= 0x66)) then
                    parts[#parts + 1] = string.char(dg)
                else
                    parts = nil
                    break
                end
            end
            if parts then
                hex = table.concat(parts)
            end
        end
        if hex then
            local id = idx_of[hex]
            if not id then
                hexes[#hexes + 1] = hex
                id = #hexes
                idx_of[hex] = id
            end
            cur = id
            i = i + 10
        elseif cp == 0x7C and cps[i + 1] == 0x72 then
            cur = 0
            i = i + 2
        else
            out[#out + 1] = cp
            cols[#cols + 1] = cur
            i = i + 1
        end
    end
    return out, cols, hexes
end

function M.line(text)
    if not string.find(text, '|c%x%x%x%x%x%x%x%x') then
        return M.bidi((M.reshape(decode(text))))
    end
    local cps, cols, hexes = parse_colors(decode(text))
    local rcps, rcols = M.reshape(cps, cols)
    local out, outc = M.bidi(rcps, rcols)
    local res, cur = {}, 0
    for i, ch in ipairs(out) do
        local c = outc[i] or 0
        if c ~= cur then
            if cur ~= 0 then
                res[#res + 1] = '|r'
            end
            if c ~= 0 then
                res[#res + 1] = '|c' .. hexes[c]
            end
            cur = c
        end
        res[#res + 1] = ch
    end
    if cur ~= 0 then
        res[#res + 1] = '|r'
    end
    return table.concat(res)
end

ns.Shape = M
