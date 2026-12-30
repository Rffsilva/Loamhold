-- The roads of the towns: two metres of paving, flush with the ground, that people walk faster on.
-- They are no buildings (town.luau): nobody works on them, raiders leave them alone, and a building
-- put on one takes its place.
-- world: none

local land = require("land")
local nodes = require("nodes")
local bag = require("bag")
local R = {}

R.FASTER = 1.75
local FIRM = 2.4 -- on Roman concrete
local FAR = 12 -- cells one block of it covers
local THICK = 0.125
local PER, PARTS = 33, 16 -- pieces of road in one text of a save, and texts
R.MOST = 1600 -- cells of a town

local cells = {} -- key -> { x, z, y, t (the town), top (what was there before) }

local function key(x, z)
    return (x + 524288) * 1048576 + z + 524288
end

function R.at(x, z)
    return cells[key(x, z)]
end

local function pave(c)
    local lo, hi = { x = c.x, y = c.y - THICK, z = c.z }, { x = c.x + 1, y = c.y, z = c.z + 1 }
    land.box(lo, hi, if c.firm then "roman_concrete" elseif (c.x * 7 + c.z * 13) % 5 == 0 then "lib_stone_dark" else "lib_stone")
end

function R.lay(t, x, z, y, firm)
    local k = key(x, z)
    if cells[k] then
        return false
    end
    local c = { x = x, z = z, y = y, t = t, top = game.voxel({ x = x + 0.5, y = y - THICK / 2, z = z + 0.5 }) or "dirt", firm = firm or nil }
    cells[k] = c
    t.roads = (t.roads or 0) + 1
    pave(c)
    return true
end

-- How much faster people walk there, or nil.
function R.speed(x, z)
    local c = cells[key(x, z)]
    return c and (if c.firm then FIRM else R.FASTER)
end

-- One block of concrete poured on a road: how many cells near there took it.
function R.pour(x, z)
    local first = cells[key(x, z)]
    local list, seen, n = { first }, { [first] = true }, 0
    local i = 1
    while list[i] and i < 400 and n < FAR do
        local c = list[i]
        i += 1
        if not c.firm then
            c.firm = true
            n += 1
            pave(c)
        end
        for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
            local o = cells[key(c.x + d[1], c.z + d[2])]
            if o and o.t == first.t and not seen[o] then
                seen[o] = true
                table.insert(list, o)
            end
        end
    end
    first.t.dirty = true
    return n
end

-- Gone; `bare`: something else is put there, so the ground is not mended.
function R.lift(x, z, bare)
    local k = key(x, z)
    local c = cells[k]
    if not c then
        return false
    end
    cells[k] = nil
    c.t.roads -= 1
    c.t.dirty = true
    if not bare then
        land.box({ x = x, y = c.y - THICK, z = z }, { x = x + 1, y = c.y, z = z + 1 }, c.top)
    end
    return true
end

-- How much of the straight way between two places has a road close by, 0 to 1.
function R.share(a, b)
    local n, on = 10, 0
    for i = 0, n do
        local x, z = math.floor(a.x + (b.x - a.x) * i / n), math.floor(a.z + (b.z - a.z) * i / n)
        for _, d in { { 0, 0 }, { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 } } do
            if cells[key(x + d[1], z + d[2])] then
                on += 1
                break
            end
        end
    end
    return on / (n + 1)
end

---------------------------------------------------------------- saving: straight pieces, { x, z, y, 2 * length + (1: along z) }

function R.write(t, set)
    local list, done = {}, {}
    local mine = {}
    for k, c in cells do
        if c.t == t then
            table.insert(mine, c)
        end
    end
    table.sort(mine, function(a, b)
        return if a.x ~= b.x then a.x < b.x else a.z < b.z
    end)
    local function long(c, dx, dz)
        local n = 1
        while n < 31 do
            local o = cells[key(c.x + dx * n, c.z + dz * n)]
            if not o or o.t ~= t or o.y ~= c.y or o.firm ~= c.firm or done[o] then
                break
            end
            n += 1
        end
        return n
    end
    for _, c in mine do
        if not done[c] then
            local a, b = long(c, 1, 0), long(c, 0, 1)
            local along = b > a
            local n = math.max(a, b)
            for i = 0, n - 1 do
                done[cells[key(c.x + (if along then 0 else i), c.z + (if along then i else 0))]] = true
            end
            table.insert(list, bag.num(c.x + 100000, 3) .. bag.num(c.z + 100000, 3) .. bag.num(c.y + 64 + (if c.firm then 2000 else 0), 2) .. bag.num(n * 2 + (if along then 1 else 0), 1))
        end
    end
    for i = 1, PARTS do
        local text = table.concat(list, "", math.min(#list + 1, (i - 1) * PER + 1), math.min(#list, i * PER))
        set("tr" .. i, if text ~= "" then text else nil)
    end
end

-- The pieces of a save; R.read lays one of them.
function R.pieces(get)
    local list = {}
    for i = 1, PARTS do
        local text = get("tr" .. i) or ""
        for at = 1, #text - 8, 9 do
            table.insert(list, string.sub(text, at, at + 8))
        end
    end
    return list
end

function R.read(t, q)
    local x, z, y, n = bag.read(q, 1, 3) - 100000, bag.read(q, 4, 3) - 100000, bag.read(q, 7, 2) - 64, bag.read(q, 9, 1)
    local firm = y > 1000 -- (of concrete)
    y -= if firm then 2000 else 0
    for k = 0, n // 2 - 1 do
        R.lay(t, x + (if n % 2 == 1 then 0 else k), z + (if n % 2 == 1 then k else 0), y, firm)
    end
end

-- A town is gone from the world (nil: all of them).
function R.clear(t)
    for k, c in cells do
        if not t or c.t == t then
            cells[k] = nil
        end
    end
end

return R
