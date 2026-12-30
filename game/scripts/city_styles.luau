-- How each of the six dead cities looks. A builder gets the city's grid
-- (city.luau): put(x0, y0, z0, x1, y1, z1, code) fills cells, pave() paints
-- the street, building() names something that can fall, nest() a nest.
-- world: none

local AIR, WALL, FRAME, FLOOR, ROOF, GLASS, STONE, TRIM, LIGHT, CLOTH, OTHER = 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11
local S = 96
local M = {}

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

-- Sixteen lots of 17 x 17 m with streets between and a wide road each way.
local LOTS = { 3, 25, 54, 76 }
local LOT = 17
local STREETS = { { 0, 3 }, { 20, 25 }, { 42, 54 }, { 71, 76 }, { 93, 96 } }

local function streets(c, material)
    for _, s in STREETS do
        c:pave(s[1], 0, s[2], S, material)
        c:pave(0, s[1], S, s[2], material)
    end
end

local function lots(fn, breathe)
    for i, x in LOTS do
        for k, z in LOTS do
            fn(x, z, i, k)
            breathe()
        end
    end
end

-- Steps inside, up one storey (4 m), along x from (x, z); `back` runs the
-- other way. The floor above is open over them.
local function steps(c, x, y, z, back, code)
    for i = 0, 3 do
        local sx = if back then x + 4 - i else x + i
        c:put(sx, y, z, sx + 1, y + i + 1, z + 1, code)
    end
    c:put(x, y + 3, z, x + 5, y + 4, z + 1, AIR)
    local last = if back then x + 1 else x + 3
    c:put(last, y + 3, z, last + 1, y + 4, z + 1, code)
    c:put(x, y + 4, z, x + 5, y + 7, z + 1, AIR)
end

-- A house of storeys 4 m high: walls, windows, floors, steps and a door.
-- o: wall, low (the ground floor's wall), beams, glass (how many windows are
-- whole), over (the upper storeys reach out), bay (metres between windows).
local function house(c, x0, z0, w, d, floors, seed, o)
    local x1, z1 = x0 + w, z0 + d
    for f = 0, floors - 1 do
        local y = f * 4
        local out = if o.over and f > 0 then 1 else 0
        local a0, b0, a1, b1 = x0 - out, z0 - out, x1 + out, z1 + out
        local wall = if f == 0 then o.low or o.wall else o.wall
        c:put(a0, y, b0, a1, y + 4, b1, wall)
        c:put(a0 + 1, y, b0 + 1, a1 - 1, y + 3, b1 - 1, AIR)
        c:put(a0, y + 3, b0, a1, y + 4, b1, FLOOR)
        if o.beams and (f > 0 or not o.low) then
            for _, x in { a0, a1 - 1 } do
                for _, z in { b0, b1 - 1 } do
                    c:put(x, y, z, x + 1, y + 4, z + 1, FRAME)
                end
            end
            for x = a0 + 4, a1 - 4, 4 do
                c:put(x, y, b0, x + 1, y + 3, b0 + 1, FRAME)
                c:put(x, y, b1 - 1, x + 1, y + 3, b1, FRAME)
            end
            for z = b0 + 4, b1 - 4, 4 do
                c:put(a0, y, z, a0 + 1, y + 3, z + 1, FRAME)
                c:put(a1 - 1, y, z, a1, y + 3, z + 1, FRAME)
            end
            c:put(a0, y + 3, b0, a1, y + 4, b0 + 1, FRAME)
            c:put(a0, y + 3, b1 - 1, a1, y + 4, b1, FRAME)
        end
        -- windows, some whole, some broken
        local bay = o.bay or 4
        local function window(x, z, ax)
            local h = hash(x * 3 + seed, z * 7, f)
            local code = if h < (o.glass or 0.5) then GLASS else AIR
            local wide = o.wide or 1
            if h < 0.93 then
                if ax then
                    c:put(x, y + 1, z, x + wide, y + (o.tall or 2), z + 1, code)
                else
                    c:put(x, y + 1, z, x + 1, y + (o.tall or 2), z + wide, code)
                end
            end
        end
        for x = a0 + 2, a1 - 2 - (o.wide or 1), bay do
            window(x, b0, true)
            window(x, b1 - 1, true)
        end
        for z = b0 + 2, b1 - 2 - (o.wide or 1), bay do
            window(a0, z, false)
            window(a1 - 1, z, false)
        end
    end
    -- doors front and back
    local mx, mz = x0 + w // 2, z0 + d // 2
    if hash(seed, 1, 1) < 0.5 then
        c:put(mx, 0, z0, mx + 2, 3, z0 + 1, AIR)
        c:put(mx - 1, 0, z1 - 1, mx + 1, 3, z1, AIR)
    else
        c:put(x0, 0, mz, x0 + 1, 3, mz + 2, AIR)
        c:put(x1 - 1, 0, mz - 1, x1, 3, mz + 1, AIR)
    end
    for f = 0, floors - 1 - (if o.no_roof_way then 1 else 0) do
        if w >= 8 and d >= 6 then
            steps(c, x0 + 1, f * 4, if f % 2 == 0 then z0 + 1 else z1 - 2, false, FLOOR)
        end
    end
    return floors * 4
end

-- A pitched roof along x or z.
local function gable(c, x0, z0, x1, z1, y, code, gable_code)
    local along_x = x1 - x0 >= z1 - z0
    local half = (if along_x then z1 - z0 else x1 - x0) // 2
    for i = 0, half do
        if along_x then
            if z0 + i < z1 - i then
                c:put(x0, y + i, z0 + i, x1, y + i + 1, z1 - i, gable_code)
                c:put(x0 + 1, y + i, z0 + i, x1 - 1, y + i + 1, z1 - i, AIR)
                c:put(x0, y + i, z0 + i, x1, y + i + 1, z0 + i + 1, code)
                c:put(x0, y + i, z1 - i - 1, x1, y + i + 1, z1 - i, code)
            end
        elseif x0 + i < x1 - i then
            c:put(x0 + i, y + i, z0, x1 - i, y + i + 1, z1, gable_code)
            c:put(x0 + i, y + i, z0 + 1, x1 - i, y + i + 1, z1 - 1, AIR)
            c:put(x0 + i, y + i, z0, x0 + i + 1, y + i + 1, z1, code)
            c:put(x1 - i - 1, y + i, z0, x1 - i, y + i + 1, z1, code)
        end
    end
    return y + half + 1
end

local function ball(c, x, y, z, r, code, low)
    for yy = low or -r, r do
        local a = math.sqrt(math.max(0, r * r - yy * yy))
        for zz = -math.floor(a), math.floor(a) do
            local b = math.floor(math.sqrt(math.max(0, a * a - zz * zz)))
            c:put(x - b, y + yy, z + zz, x + b + 1, y + yy + 1, z + zz + 1, code)
        end
    end
end

local function lamp(c, x, z, tall)
    c:put(x, 0, z, x + 1, tall or 4, z + 1, FRAME)
    c:put(x, tall or 4, z, x + 1, (tall or 4) + 1, z + 1, LIGHT)
end

local function lamps(c, tall)
    for _, x in { 22, 42, 53, 73 } do
        for _, z in { 12, 34, 62, 84 } do
            if hash(x, z, 5) < 0.75 then
                lamp(c, x, z, tall)
            end
        end
    end
end

---------------------------------------------------------------- Harrowgate: a Roman city

-- A column of marble on a stone foot, with a head as wide.
local function column(c, x, y, z, tall, broken)
    c:put(x, y, z, x + 1, y + tall - (broken or 0), z + 1, TRIM)
end

-- A round arch over a way of `wide` metres along x (or z), `deep` thick: only its curve, put over an opening.
local function vault(c, x, y, z, wide, deep, along_x, code)
    for k = 0, wide // 2 - 1 do
        local r = wide / 2
        local up = math.floor(math.sqrt(math.max(0, r * r - (r - k - 0.5) ^ 2)))
        for _, at in { k, wide - 1 - k } do
            if along_x then
                c:put(x + at, y + up, z, x + at + 1, y + wide // 2 + 1, z + deep, code)
            else
                c:put(x, y + up, z + at, x + deep, y + wide // 2 + 1, z + at + 1, code)
            end
        end
    end
end

function M.harrowgate(c, breathe)
    -- two great roads crossing, lanes between the houses
    c:pave(43, 0, 53, S, c.street)
    c:pave(0, 43, S, 53, c.street)
    for _, a in { 3, 21 } do
        c:pave(a - 3, 3, a, 43, c.street)
        c:pave(3, a - 3, 43, a, c.street)
        c:pave(a - 3, 53, a, 93, c.street)
        c:pave(3, a + 50, 43, a + 53, c.street)
    end
    local shop = { wall = WALL, low = GLASS, bay = 3, glass = 0, tall = 3 }
    -- north west: tenements, four and five floors high, with shops under awnings
    for i, x in { 3, 24 } do
        for k, z in { 3, 24 } do
            local seed = i * 10 + k
            local top = house(c, x + 1, z + 1, 16, 16, 3 + math.floor(hash(seed, 1, 0) * 3), seed, shop)
            c:put(x, 4, z, x + 18, 5, z + 18, FRAME)
            c:put(x + 1, 4, z + 1, x + 17, 5, z + 17, FLOOR)
            c:put(x + 2, 4, z + 2, x + 7, 8, z + 3, AIR) -- (the steps go up here)
            for a = 2, 13, 5 do
                c:put(x + a, 0, z + 16, x + a + 3, 3, z + 17, AIR)
                c:put(x + a, 3, z + 17, x + a + 3, 4, z + 19, CLOTH)
            end
            -- roofs of tile round an open court
            for r = 0, 2 do
                c:put(x + r, top + r, z + r, x + 18 - r, top + r + 1, z + 18 - r, ROOF)
                c:put(x + r + 2, top + r, z + r + 2, x + 16 - r, top + r + 1, z + 16 - r, AIR)
            end
            c:building(x, z, x + 18, z + 18, top + 3, "tenement")
            if seed ~= 22 then
                c:nest(x + 9, 0, z + 9)
            end
            breathe()
        end
    end
    -- north east: the forum. A temple at its head, columns down both sides, a rider's block in the middle
    c:pave(53, 3, 93, 43, "travertine")
    c:put(61, 0, 5, 85, 3, 25, STONE)
    for n = 0, 5 do
        c:put(65, 0, 25 + n, 81, 3 - n // 2, 26 + n, FRAME)
    end
    c:put(64, 3, 6, 82, 12, 18, WALL)
    c:put(65, 3, 7, 81, 12, 17, AIR)
    c:put(64, 3, 6, 82, 5, 18, GLASS)
    c:put(65, 3, 7, 81, 5, 17, AIR)
    c:put(70, 3, 17, 76, 9, 18, AIR)
    c:put(72, 3, 9, 74, 5, 11, FRAME) -- the god is gone, somebody else sits here
    c:put(71, 3, 8, 75, 4, 12, FRAME)
    for n = 0, 7 do
        column(c, 62 + n * 3 + (if n > 3 then 1 else 0), 3, 23, 9, if n == 6 then 4 else 0)
        if n < 6 then
            column(c, 62, 3, 6 + n * 3, 9)
            column(c, 84, 3, 6 + n * 3, 9, if n == 4 then 3 else 0)
        end
    end
    c:put(61, 12, 5, 85, 13, 25, TRIM)
    c:put(65, 12, 7, 81, 13, 17, AIR)
    gable(c, 61, 5, 85, 25, 13, ROOF, TRIM)
    c:put(76, 11, 18, 86, 26, 26, AIR) -- a corner of the roof came down
    c:building(61, 5, 85, 25, 25, "temple")
    breathe()
    for _, x in { 54, 90 } do
        for z = 8, 41, 3 do
            column(c, x, 0, z, 6, if hash(x, z, 2) < 0.2 then 3 else 0)
        end
        c:put(if x == 54 then 53 else 92, 0, 7, if x == 54 then 54 else 93, 7, 42, WALL)
        c:put(if x == 54 then 53 else 90, 6, 7, if x == 54 then 56 else 93, 7, 42, ROOF)
        c:building(if x == 54 then 53 else 90, 7, if x == 54 then 56 else 93, 42, 7, "colonnade")
    end
    c:put(71, 0, 34, 76, 2, 39, STONE)
    c:put(72, 2, 35, 75, 4, 38, FRAME)
    c:put(72, 4, 36, 73, 6, 37, TRIM) -- of the statue only the legs are left
    c:put(74, 4, 36, 75, 5, 37, TRIM)
    c:nest(66, 0, 33)
    breathe()
    -- south east: the arena, rows of seats round the sand, arches outside
    local mx, mz = 73, 73
    c:pave(54, 54, 92, 92, "sand")
    for z = -20, 20 do
        for x = -20, 20 do
            local r = math.sqrt(x * x + z * z)
            if r >= 11 and r < 20 then
                local row = math.floor((r - 11) / 1.5)
                local gate = math.abs(x) < 2 or math.abs(z) < 2
                local high = 3 + row
                c:put(mx + x, 0, mz + z, mx + x + 1, high, mz + z + 1, if r < 12 then GLASS else STONE)
                if r >= 18.4 then
                    local a = math.floor((math.atan2(z, x) + math.pi) * 19 / 3)
                    local fallen = math.sin(math.atan2(z, x) * 2 + 0.6) > 0.55
                    local top = if fallen then 7 + a % 3 else 14
                    c:put(mx + x, 0, mz + z, mx + x + 1, top, mz + z + 1, FRAME)
                    if a % 3 ~= 0 then -- the arches, one row over the other
                        for floor = 1, if fallen then 0 else 2 do
                            c:put(mx + x, floor * 5 - 1, mz + z, mx + x + 1, floor * 5 + 2, mz + z + 1, AIR)
                        end
                    end
                end
                if gate then
                    c:put(mx + x, 0, mz + z, mx + x + 1, 4, mz + z + 1, AIR)
                end
            end
        end
        breathe()
    end
    c:building(53, 53, 94, 94, 15, "arena")
    c:nest(mx, 0, mz)
    -- south west: the baths under their dome, two houses round a court, a market
    c:put(3, 0, 55, 21, 8, 72, WALL)
    c:put(4, 0, 56, 20, 8, 71, AIR)
    c:put(3, 0, 55, 21, 2, 72, GLASS)
    c:put(4, 0, 56, 20, 2, 71, AIR)
    c:put(10, 0, 55, 14, 5, 56, AIR)
    c:put(20, 0, 62, 21, 4, 65, AIR)
    ball(c, 12, 8, 63, 8, STONE, 0)
    ball(c, 12, 8, 63, 7, AIR, 0)
    c:put(11, 14, 62, 14, 18, 65, AIR)
    c:put(3, 7, 55, 21, 8, 56, FRAME)
    c:put(3, 7, 71, 21, 8, 72, FRAME)
    c:put(7, 0, 58, 17, 1, 69, TRIM)
    c:put(8, 0, 59, 16, 1, 68, AIR)
    c:building(3, 55, 21, 72, 18, "baths")
    for k, q in { { 24, 55 }, { 3, 75 } } do
        local x, z = q[1], q[2]
        c:put(x, 0, z, x + 18, 5, z + 17, WALL)
        c:put(x + 1, 0, z + 1, x + 17, 5, z + 16, AIR)
        c:put(x, 0, z, x + 18, 1, z + 17, GLASS)
        c:put(x + 1, 0, z + 1, x + 17, 1, z + 16, AIR)
        for r = 0, 1 do
            c:put(x - r + 1, 6 - r, z - r + 1, x + 17 + r, 7 - r, z + 16 + r, ROOF)
            c:put(x + 6 - r, 6 - r, z + 5 - r, x + 12 + r, 7 - r, z + 12 + r, AIR)
        end
        for _, o in { { 5, 4 }, { 12, 4 }, { 5, 12 }, { 12, 12 }, { 5, 8 }, { 12, 8 } } do
            column(c, x + o[1], 0, z + o[2], 5)
        end
        c:put(x + 7, 0, z + 6, x + 11, 1, z + 11, TRIM)
        c:put(x + 8, 0, z + 7, x + 10, 1, z + 10, AIR)
        c:put(x + 8, 0, z, x + 10, 3, z + 1, AIR)
        c:put(x + 17, 0, z + 8, x + 18, 3, z + 10, AIR)
        c:building(x, z, x + 18, z + 17, 7, "house")
        if k == 2 then
            c:nest(x + 3, 0, z + 8)
        end
        breathe()
    end
    for n = 0, 5 do
        local x, z = 25 + (n % 3) * 6, 78 + (n // 3) * 8
        for _, o in { { 0, 0 }, { 3, 0 }, { 0, 3 }, { 3, 3 } } do
            c:put(x + o[1], 0, z + o[2], x + o[1] + 1, 3, z + o[2] + 1, OTHER)
        end
        c:put(x, 3, z, x + 4, 4, z + 4, CLOTH)
        c:put(x + 1, 0, z + 1, x + 3, 1, z + 2, OTHER)
    end
    -- the water comes in on arches along the lane, over the wall, as far as the baths
    for z = 0, 54, 6 do
        c:put(21, 0, z, 23, 15, math.min(z + 2, 55), FRAME)
        if z < 48 then
            vault(c, 21, 11, z + 2, 4, 2, false, FRAME)
        end
    end
    c:put(21, 14, 0, 23, 15, 31, FRAME)
    c:put(21, 14, 38, 23, 15, 55, FRAME)
    breathe()
    -- the wall: four gates between towers, and here and there a gap
    for n = 0, S - 1 do
        if n < 43 or n >= 53 then
            local h = 6 + n % 2 - (if hash(n // 7, 2, 7) < 0.2 then 4 else 0)
            for _, e in { 0, S - 2 } do
                c:put(n, 0, e, n + 1, h, e + 2, STONE)
                c:put(e, 0, n, e + 2, h, n + 1, STONE)
            end
        end
    end
    for _, e in { 0, S - 3 } do
        for _, n in { 40, 53 } do
            c:put(n, 0, e, n + 3, 10, e + 3, STONE)
            c:put(e, 0, n, e + 3, 10, n + 3, STONE)
        end
        c:put(43, 7, e, 53, 10, e + 3, FRAME)
        vault(c, 43, 2, e, 10, 3, true, FRAME)
        c:put(e, 7, 43, e + 3, 10, 53, FRAME)
        vault(c, e, 2, 43, 10, 3, false, FRAME)
        c:building(40, e, 56, e + 3, 10, "gate")
        c:building(e, 40, e + 3, 56, 10, "gate")
    end
    -- the crossing: a round basin, and braziers that still burn
    for _, q in { { 41, 41 }, { 54, 41 }, { 41, 54 }, { 54, 54 }, { 46, 20 }, { 50, 30 }, { 46, 74 }, { 50, 64 }, { 20, 46 }, { 30, 50 }, { 64, 46 }, { 76, 50 } } do
        c:put(q[1], 0, q[2], q[1] + 1, 1, q[2] + 1, FRAME)
        c:put(q[1], 1, q[2], q[1] + 1, 2, q[2] + 1, LIGHT)
    end
    c:put(45, 0, 45, 51, 1, 51, TRIM)
    c:put(46, 0, 46, 50, 1, 50, AIR)
    column(c, 48, 0, 48, 4)
end

---------------------------------------------------------------- Rootholm: a town in giant trees

-- A house round as a drum under a cone of thatch that comes down low, with a fire in its middle.
local function round_house(c, mx, mz, r, turn, bare)
    local wall = 3
    for z = -r, r do
        local a = math.floor(math.sqrt((r + 0.4) ^ 2 - z * z))
        local b = if math.abs(z) < r then math.floor(math.sqrt((r - 0.6) ^ 2 - z * z)) else -1
        c:put(mx - a, 0, mz + z, mx + a + 1, wall, mz + z + 1, WALL)
        if b >= 0 then
            c:put(mx - b, 0, mz + z, mx + b + 1, wall, mz + z + 1, AIR)
        end
    end
    for k = 0, 7 do -- posts in the wall
        local a = k * math.pi / 4 + 0.39
        local x, z = math.round(math.cos(a) * r), math.round(math.sin(a) * r)
        c:put(mx + x, 0, mz + z, mx + x + 1, wall, mz + z + 1, FRAME)
    end
    local top = r + 3
    for y = 0, top - 1 do
        local out = (r + 1.6) * (1 - y / top)
        for z = -math.floor(out), math.floor(out) do
            local a = math.floor(math.sqrt(math.max(0, out * out - z * z)))
            local inner = out - 1.7
            local b = if math.abs(z) <= inner then math.floor(math.sqrt(inner * inner - z * z)) else -1
            if b < 0 then
                c:put(mx - a, wall + y, mz + z, mx + a + 1, wall + y + 1, mz + z + 1, ROOF)
            else
                c:put(mx - a, wall + y, mz + z, mx - b, wall + y + 1, mz + z + 1, ROOF)
                c:put(mx + b + 1, wall + y, mz + z, mx + a + 1, wall + y + 1, mz + z + 1, ROOF)
            end
        end
    end
    c:put(mx, wall + top - 1, mz, mx + 1, wall + top + 1, mz + 1, FRAME)
    if bare then -- the rain has come in
        ball(c, mx + 3, wall + 3, mz - 2, 2, AIR)
    end
    local w = ({ { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } })[turn + 1]
    local dx, dz = w[1] * r, w[2] * r
    c:put(mx + dx - math.abs(w[2]), 0, mz + dz - math.abs(w[1]), mx + dx + 1 + math.abs(w[2]), wall, mz + dz + 1 + math.abs(w[1]), AIR)
    c:put(mx, 0, mz, mx + 1, 1, mz + 1, LIGHT)
    return wall + top + 1
end

-- A man of willow, as high as a house. What burned in him nobody asks.
local function willow_man(c, mx, mz)
    c:put(mx - 4, 0, mz - 2, mx + 5, 1, mz + 3, STONE)
    for _, x in { -3, 1 } do
        c:put(mx + x, 1, mz - 1, mx + x + 2, 7, mz + 1, FRAME)
    end
    c:put(mx - 3, 7, mz - 2, mx + 3, 14, mz + 2, FRAME)
    c:put(mx - 2, 8, mz - 1, mx + 2, 13, mz + 1, AIR)
    for y = 8, 12, 2 do -- a cage: one sees through it
        c:put(mx - 2, y, mz - 2, mx + 2, y + 1, mz + 2, AIR)
        c:put(mx - 3, y, mz - 1, mx + 3, y + 1, mz + 1, AIR)
        c:put(mx, y, mz - 2, mx + 1, y + 1, mz + 2, TRIM)
    end
    for _, s in { -1, 1 } do
        local x = if s < 0 then mx - 7 else mx + 3
        c:put(x, 12, mz - 1, x + 4, 14, mz + 1, FRAME)
        c:put(if s < 0 then x else x + 2, 7, mz - 1, if s < 0 then x + 2 else x + 4, 12, mz + 1, FRAME)
    end
    c:put(mx - 2, 14, mz - 1, mx + 2, 18, mz + 2, FRAME)
    c:put(mx - 2, 16, mz + 1, mx - 1, 17, mz + 2, LIGHT)
    c:put(mx + 1, 16, mz + 1, mx + 2, 17, mz + 2, LIGHT)
    for _, s in { -1, 1 } do
        c:put(mx + (if s < 0 then -3 else 2), 17, mz, mx + (if s < 0 then -2 else 3), 21, mz + 1, FRAME)
        c:put(mx + (if s < 0 then -5 else 2), 19, mz, mx + (if s < 0 then -2 else 5), 20, mz + 1, FRAME)
    end
    c:building(mx - 7, mz - 2, mx + 7, mz + 3, 21, "willow")
end

function M.rootholm(c, breathe)
    streets(c, c.street)
    local DECK = 11
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 100
        local mx, mz = x + 8, z + 8
        if (i + k) % 2 == 0 then
            -- a tree as wide as a house, steps winding round it, a deck above
            local tall = 27 + math.floor(hash(seed, 1, 1) * 8)
            c:put(mx - 2, 0, mz - 2, mx + 3, tall, mz + 3, FRAME)
            for _, r in { { -3, 0 }, { 3, 0 }, { 0, -3 }, { 0, 3 } } do
                c:put(mx + r[1], 0, mz + r[2], mx + r[1] + 1, 3, mz + r[2] + 1, FRAME)
            end
            ball(c, mx, tall, mz, 8, CLOTH, -4)
            c:put(mx - 2, tall - 6, mz - 2, mx + 3, tall + 3, mz + 3, FRAME)
            for _, r in { { -7, 3 }, { 7, -3 }, { 2, 7 }, { -3, -7 } } do
                ball(c, mx + r[1], tall - 4, mz + r[2], 4, CLOTH, -2)
            end
            c:put(mx - 6, DECK - 1, mz - 6, mx + 7, DECK, mz + 7, FLOOR)
            -- a ring of cells around the trunk, one step up at each
            local ring = {}
            for a = -3, 3 do table.insert(ring, { a, -3 }) end
            for a = -2, 3 do table.insert(ring, { 3, a }) end
            for a = 2, -3, -1 do table.insert(ring, { a, 3 }) end
            for a = 2, -2, -1 do table.insert(ring, { -3, a }) end
            for s = 0, DECK - 1 do
                local q = ring[s + 1]
                c:put(mx + q[1], 0, mz + q[2], mx + q[1] + 1, s + 6, mz + q[2] + 1, AIR)
                c:put(mx + q[1], math.max(0, s - 1), mz + q[2], mx + q[1] + 1, s + 1, mz + q[2] + 1, FLOOR)
            end
            -- a cabin on the deck and a rail
            c:put(mx + 3, DECK, mz - 6, mx + 7, DECK + 4, mz + 2, WALL)
            c:put(mx + 4, DECK, mz - 5, mx + 6, DECK + 3, mz + 1, AIR)
            c:put(mx + 4, DECK, mz + 1, mx + 5, DECK + 2, mz + 2, AIR)
            c:put(mx + 6, DECK + 1, mz - 3, mx + 7, DECK + 2, mz - 1, GLASS)
            c:put(mx + 2, DECK + 4, mz - 7, mx + 8, DECK + 5, mz + 3, ROOF)
            for a = -6, 6, 3 do
                c:put(mx - 6, DECK, mz + a, mx - 5, DECK + 1, mz + a + 1, TRIM)
            end
            c:building(x, z, x + LOT, z + LOT, 47, "tree")
            -- bridges to the trees beside it
            for _, w in { { 1, 1 }, { 1, -1 } } do
                local ni, nk = i + w[1], k + w[2]
                if LOTS[ni] and LOTS[nk] then
                    local tx, tz = LOTS[ni] + 8, LOTS[nk] + 8
                    local n = math.max(math.abs(tx - mx), math.abs(tz - mz))
                    for t = 6, n - 6 do
                        local bx, bz = math.round(mx + (tx - mx) * t / n), math.round(mz + (tz - mz) * t / n)
                        c:put(bx, DECK - 1, bz, bx + 2, DECK, bz + 2, FLOOR)
                    end
                end
            end
        else
            -- round houses: a big one, or three small ones round a yard
            local turn = math.floor(hash(seed, 2, 2) * 4)
            if hash(seed, 3, 2) < 0.55 then
                local top = round_house(c, mx, mz, 6, turn, hash(seed, 4, 2) < 0.4)
                c:building(x, z, x + LOT, z + LOT, top, "cabin")
            else
                for n, at in { { 4, 4 }, { 12, 5 }, { 7, 12 } } do
                    local top = round_house(c, x + at[1], z + at[2], if n == 2 then 2 else 3, (turn + n) % 4)
                    local r = if n == 2 then 4 else 5
                    c:building(x + math.max(0, at[1] - r), z + math.max(0, at[2] - r), x + math.min(LOT, at[1] + r), z + math.min(LOT, at[2] + r), top, "cabin")
                end
            end
            if (i == 1 and k == 2) or (i == 4 and k == 3) or (i == 3 and k == 4) or (i == 2 and k == 1) then
                c:nest(x + 8, 0, z + 8)
            end
        end
    end, breathe)
    -- a ring of stones where the ways cross, and the man of willow in it
    for k = 0, 11 do
        local a = k * math.pi / 6 + 0.26
        local x, z = math.round(48 + math.cos(a) * 9), math.round(48 + math.sin(a) * 9)
        if c:get(x, 0, z) == AIR then
            local tall = 3 + math.floor(hash(k, 1, 9) * 3)
            c:put(x, 0, z, x + 1, tall, z + 1, STONE)
            if k % 3 == 0 then
                c:put(x, tall - 1, z, x + 1, tall, z + 1, LIGHT)
            end
        end
    end
    willow_man(c, 48, 48)
    -- a fence of trunks round it all, broken here and there, open where the ways go out
    for a = 0, S - 2, 2 do
        if (a < 41 or a > 53) and hash(a, 3, 31) > 0.1 then
            for side = 0, 3 do
                local tall = 4 + math.floor(hash(a, side, 32) * 3)
                if hash(a, side, 33) < 0.12 then
                    tall = 1
                end
                if side == 0 then
                    c:put(a, 0, 0, a + 2, tall, 1, FRAME)
                elseif side == 1 then
                    c:put(a, 0, S - 1, a + 2, tall, S, FRAME)
                elseif side == 2 then
                    c:put(0, 0, a, 1, tall, a + 2, FRAME)
                else
                    c:put(S - 1, 0, a, S, tall, a + 2, FRAME)
                end
            end
        end
    end
    for n = 1, 30 do
        -- roots, stumps and glowing caps between
        local x, z = math.floor(hash(n, 1, 21) * 92) + 2, math.floor(hash(n, 2, 21) * 92) + 2
        if c:get(x, 0, z) == AIR and c:get(x, 1, z) == AIR then
            if n % 3 == 0 then
                c:put(x, 0, z, x + 1, 2, z + 1, TRIM)
                c:put(x, 2, z, x + 1, 3, z + 1, LIGHT)
            else
                c:put(x, 0, z, x + 2, 1, z + 1, FRAME)
            end
        end
    end
end

---------------------------------------------------------------- Cinderforge: the goldsmiths of the sun

-- A house of fitted stone under steep thatch. long: along x, else along z. door: 1 or -1, the side it opens to.
local function stone_house(c, x, z, w, d, along, door, bare)
    c:put(x, 0, z, x + w, 4, z + d, WALL)
    c:put(x + 1, 0, z + 1, x + w - 1, 4, z + d - 1, AIR)
    c:put(x, 4, z, x + w, 5, z + d, FRAME)
    c:put(x + 1, 4, z + 1, x + w - 1, 5, z + d - 1, AIR)
    local deep = if along then d else w
    local half = math.ceil(deep / 2)
    for k = 0, half - 1 do -- the roof, and the gables under it
        local y = 4 + k
        if along then
            c:put(x, y, z + k, x + 1, y + 1, z + d - k, WALL)
            c:put(x + w - 1, y, z + k, x + w, y + 1, z + d - k, WALL)
            if not bare then
                c:put(x - 1, y, z - 1 + k, x + w + 1, y + 1, z + k + 1, ROOF)
                c:put(x - 1, y, z + d - k - 1, x + w + 1, y + 1, z + d - k + 1, ROOF)
            end
        else
            c:put(x + k, y, z, x + w - k, y + 1, z + 1, WALL)
            c:put(x + k, y, z + d - 1, x + w - k, y + 1, z + d, WALL)
            if not bare then
                c:put(x - 1 + k, y, z - 1, x + k + 1, y + 1, z + d + 1, ROOF)
                c:put(x + w - k - 1, y, z - 1, x + w - k + 1, y + 1, z + d + 1, ROOF)
            end
        end
    end
    if along then
        local m, zz = x + math.floor(w / 2), if door > 0 then z + d - 1 else z
        c:put(m - 1, 0, zz, m + 1, 3, zz + 1, AIR)
        c:put(m - 2, 3, zz, m + 2, 4, zz + 1, FRAME)
        for a = x + 2, x + w - 3, 3 do
            if math.abs(a - m) > 2 then
                c:put(a, 1, zz, a + 1, 3, zz + 1, AIR)
            end
        end
    else
        local m, xx = z + math.floor(d / 2), if door > 0 then x + w - 1 else x
        c:put(xx, 0, m - 1, xx + 1, 3, m + 1, AIR)
        c:put(xx, 3, m - 2, xx + 1, 4, m + 2, FRAME)
    end
    return 4 + half + 1
end

-- The sun, a disc of gold that looks along z (both ways). r: how big.
local function sun(c, mx, my, z, r)
    for y = -r - 1, r + 1 do
        for x = -r - 1, r + 1 do
            local d = math.sqrt(x * x + y * y)
            if d < r + 0.4 or (d < r + 1.5 and (x + y) % 2 == 0 and (x * y == 0 or math.abs(math.abs(x) - math.abs(y)) < 2)) then
                c:put(mx + x, my + y, z, mx + x + 1, my + y + 1, z + 1, TRIM)
            end
        end
    end
    for _, s in { -1, 1 } do
        c:put(mx + s * 2, my + 1, z, mx + s * 2 + 1, my + 2, z + 1, FRAME)
    end
    c:put(mx - 1, my - 2, z, mx + 2, my - 1, z + 1, FRAME)
end

function M.cinderforge(c, breathe)
    streets(c, c.street)
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 200
        local r = hash(seed, 1, 1)
        if i == 2 and k == 2 then
            -- the temple: four great steps, a stair up the front, a house of gold on top
            for n = 0, 3 do
                c:put(x + n * 2, n * 3, z + n * 2, x + 17 - n * 2, n * 3 + 3, z + 17 - n * 2, WALL)
                c:put(x + n * 2, n * 3 + 2, z + n * 2, x + 17 - n * 2, n * 3 + 3, z + 17 - n * 2, FRAME)
            end
            for y = 0, 11 do -- it begins out in the street, one can walk up
                c:put(x + 6, 0, z - 4 + y, x + 11, y + 1, z - 3 + y, STONE)
                c:put(x + 6, y + 1, z - 4 + y, x + 11, 14, z - 3 + y, AIR)
            end
            c:put(x + 6, 12, z + 8, x + 11, 16, z + 11, WALL)
            c:put(x + 7, 12, z + 9, x + 10, 15, z + 10, AIR)
            c:put(x + 8, 12, z + 8, x + 9, 14, z + 9, AIR)
            c:put(x + 6, 15, z + 8, x + 11, 16, z + 11, TRIM)
            sun(c, x + 8, 20, z + 9, 3)
            c:building(x, z, x + 17, z + 17, 25, "temple")
            c:nest(x + 8, 12, z + 9)
        elseif r < 0.4 then
            -- a yard with a house on each side
            local bare = hash(seed, 2, 2)
            c:put(x, 0, z, x + 17, 3, z + 17, WALL)
            c:put(x + 1, 0, z + 1, x + 16, 3, z + 16, AIR)
            c:put(x + 7, 0, z, x + 10, 3, z + 1, AIR)
            c:put(x + 7, 0, z + 16, x + 10, 3, z + 17, AIR)
            stone_house(c, x + 1, z + 1, 5, 6, false, 1, bare < 0.3)
            stone_house(c, x + 11, z + 1, 5, 6, false, -1, bare > 0.3 and bare < 0.5)
            stone_house(c, x + 1, z + 10, 5, 6, false, 1, bare > 0.8)
            stone_house(c, x + 11, z + 10, 5, 6, false, -1, false)
            c:building(x, z, x + 17, z + 8, 9, "houses")
            c:building(x, z + 9, x + 17, z + 17, 9, "houses")
            c:put(x + 7, 0, z + 7, x + 10, 1, z + 10, STONE)
            c:put(x + 8, 0, z + 8, x + 9, 1, z + 9, LIGHT)
            for a = 3, 13, 10 do
                c:put(x + 6, 3, z + a, x + 11, 4, z + a + 1, CLOTH)
            end
        elseif r < 0.62 then
            -- where the gold was melted: a long hall, three furnaces, their chimneys through the roof
            local top = stone_house(c, x, z + 3, 17, 10, true, 1, false)
            c:put(x, 0, z + 6, x + 1, 3, z + 9, AIR)
            c:put(x + 16, 0, z + 6, x + 17, 3, z + 9, AIR)
            for a = 2, 12, 5 do
                c:put(x + a, 0, z + 4, x + a + 3, 13, z + 7, STONE)
                c:put(x + a + 1, 3, z + 5, x + a + 2, 13, z + 6, AIR)
                c:put(x + a + 1, 0, z + 5, x + a + 2, 2, z + 7, LIGHT)
                c:put(x + a, 12, z + 4, x + a + 3, 13, z + 7, FRAME)
                c:put(x + a + 1, 12, z + 5, x + a + 2, 13, z + 6, AIR)
            end
            c:put(x + 3, 0, z + 10, x + 5, 1, z + 11, TRIM)
            c:put(x + 12, 0, z + 10, x + 14, 2, z + 11, TRIM)
            c:building(x, z + 3, x + 17, z + 13, math.max(top, 13), "foundry")
        elseif r < 0.82 then
            -- steps of earth with walls, all gone wild
            for n = 0, 4 do
                c:put(x + n, n * 2, z + n * 3, x + 17 - n, n * 2 + 2, z + 17, WALL)
                c:put(x + n + 1, n * 2 + 1, z + n * 3 + 1, x + 16 - n, n * 2 + 2, z + 16, FLOOR)
                c:put(x + 7, n * 2, z + n * 3, x + 9, n * 2 + 1, z + n * 3 + 1, AIR)
                c:put(x + 7, n * 2 + 1, z + n * 3, x + 9, n * 2 + 2, z + n * 3 + 2, AIR)
            end
            c:building(x, z, x + 17, z + 17, 10, "terraces")
        else
            -- round stores in two rows, a tower to throw from between them
            for n, at in { { 3, 3 }, { 13, 3 }, { 3, 13 }, { 13, 13 } } do
                for y = 0, 7 do
                    local w = if y < 5 then 3.3 else 4.2 - (y - 4) * 1.1
                    for zz = -3, 3 do
                        local q = w * w - zz * zz
                        if q >= 0 then
                            local a = math.floor(math.sqrt(q))
                            c:put(x + at[1] - a, y, z + at[2] + zz, x + at[1] + a + 1, y + 1, z + at[2] + zz + 1, if y < 5 then WALL else ROOF)
                            local b = (w - 1) ^ 2 - zz * zz
                            if y < 5 and b >= 0 then
                                b = math.floor(math.sqrt(b))
                                c:put(x + at[1] - b, y, z + at[2] + zz, x + at[1] + b + 1, y + 1, z + at[2] + zz + 1, AIR)
                            end
                        end
                    end
                end
                local s = if at[2] < 8 then 3 else -3
                c:put(x + at[1], 0, z + at[2] + s, x + at[1] + 1, 2, z + at[2] + s + 1, AIR)
                c:building(x + at[1] - 3, z + at[2] - 3, x + at[1] + 4, z + at[2] + 4, 8, "store" .. n)
            end
            c:put(x + 6, 0, z + 6, x + 11, 9, z + 11, STONE)
            c:put(x + 6, 9, z + 6, x + 11, 10, z + 11, WALL)
            c:put(x + 7, 9, z + 7, x + 10, 10, z + 10, AIR)
            for y = 0, 8 do
                c:put(x + 11 + (if y < 5 then 0 else 1), y, z + 6 + (if y < 5 then y else 9 - y), x + 12 + (if y < 5 then 0 else 1), y + 1, z + 7 + (if y < 5 then y else 9 - y), WALL)
            end
            c:building(x + 6, z + 6, x + 11, z + 11, 10, "tower")
        end
        if (i == 1 and k == 1) or (i == 4 and k == 2) or (i == 1 and k == 4) or (i == 3 and k == 4) then
            c:nest(x + 8, 0, z - 1)
        end
    end, breathe)
    -- the sun where the ways cross, on a step of its own
    c:put(43, 0, 45, 54, 1, 52, STONE)
    c:put(44, 1, 47, 53, 3, 50, WALL)
    sun(c, 48, 8, 48, 5)
    -- a bridge of rope and planks over the wide road, from tower to tower
    for _, z in { 2, 36, 58, 91 } do
        c:put(45, 0, z, 51, 9, z + 4, WALL)
        c:put(46, 0, z, 50, 5, z + 4, AIR)
        c:put(45, 8, z, 51, 9, z + 4, FRAME)
        c:building(45, z, 51, z + 4, 9, "gate")
    end
    for _, s in { { 6, 36 }, { 62, 91 } } do
        for z = s[1], s[2] - 1 do
            local t = (z - s[1] + 0.5) / (s[2] - s[1])
            local y = 8 - math.floor(3 * (1 - (2 * t - 1) ^ 2) + 0.4)
            if hash(z, 4, 41) > 0.12 then
                c:put(46, y, z, 50, y + 1, z + 1, OTHER)
            end
            c:put(45, y + 1, z, 46, y + 2, z + 1, GLASS)
            c:put(50, y + 1, z, 51, y + 2, z + 1, GLASS)
        end
    end
    -- the wall of great stones: it goes in and out like teeth
    for a = 0, S - 4, 4 do
        if a < 40 or a > 52 then
            local out = if (a // 4) % 2 == 0 then 0 else 1
            for side = 0, 3 do
                local tall = if hash(a, side, 43) < 0.15 then 2 else 5
                if side == 0 then
                    c:put(a, 0, out, a + 4, tall, out + 1, STONE)
                elseif side == 1 then
                    c:put(a, 0, S - 1 - out, a + 4, tall, S - out, STONE)
                elseif side == 2 then
                    c:put(out, 0, a, out + 1, tall, a + 4, STONE)
                else
                    c:put(S - 1 - out, 0, a, S - out, tall, a + 4, STONE)
                end
            end
        end
    end
    lamps(c, 5)
end

---------------------------------------------------------------- Sunspire: the city of a king

-- A needle of stone with a point of gold, 3 x 3 at its foot.
local function needle(c, x, z, tall)
    c:put(x - 1, 0, z - 1, x + 4, 1, z + 4, STONE)
    c:put(x, 1, z, x + 3, tall // 2, z + 3, STONE)
    c:put(x, tall // 2, z, x + 3, tall // 2 + 1, z + 3, ROOF)
    c:put(x + 1, tall // 2 + 1, z + 1, x + 2, tall, z + 2, STONE)
    c:put(x + 1, tall, z + 1, x + 2, tall + 2, z + 2, TRIM)
end

local function palm(c, x, z, tall)
    c:put(x, 0, z, x + 1, tall, z + 1, OTHER)
    c:put(x - 2, tall, z, x + 3, tall + 1, z + 1, GLASS)
    c:put(x, tall, z - 2, x + 1, tall + 1, z + 3, GLASS)
    for _, d in { { -3, 0 }, { 3, 0 }, { 0, -3 }, { 0, 3 }, { -1, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 } } do
        c:put(x + d[1], tall - 1, z + d[2], x + d[1] + 1, tall, z + d[2] + 1, GLASS)
    end
end

-- One tower of a temple's gate: it grows narrower, painted bands, a cornice.
local function pylon(c, x, z, w, tall)
    for n = 0, 2 do
        local y0, y1 = n * tall // 3, (n + 1) * tall // 3
        c:put(x + n // 2, y0, z + n // 2, x + w - n // 2, y1, z + 4 - n // 2, STONE)
        c:put(x + n // 2, y1 - 1, z + n // 2, x + w - n // 2, y1, z + 4 - n // 2, if n == 2 then TRIM else ROOF)
    end
    c:put(x, tall, z, x + w, tall + 1, z + 4, STONE)
end

function M.sunspire(c, breathe)
    streets(c, c.street)
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 300
        if i == 2 and k == 3 then
            -- the great temple: a gate between two towers, a court of columns, the dark room at its end
            pylon(c, x, z, 7, 15)
            pylon(c, x + 10, z, 7, 15)
            c:put(x + 7, 7, z + 1, x + 10, 9, z + 3, STONE)
            c:put(x + 8, 7, z, x + 9, 9, z + 1, TRIM)
            for _, a in { 2, 14 } do -- masts with a flag
                c:put(x + a, 0, z - 1, x + a + 1, 18, z, OTHER)
                c:put(x + a + 1, 16, z - 1, x + a + 3, 18, z, CLOTH)
            end
            c:put(x, 0, z + 4, x + 1, 6, z + 17, STONE)
            c:put(x + 16, 0, z + 4, x + 17, 6, z + 17, STONE)
            c:put(x, 0, z + 16, x + 17, 6, z + 17, STONE)
            for a = 3, 12, 3 do
                if a ~= 6 and a ~= 9 then
                    continue
                end
                for b = 6, 14, 4 do
                    local cx = if a == 6 then x + 4 else x + 12
                    c:put(cx, 0, z + b, cx + 1, 5, z + b + 1, STONE)
                    c:put(cx, 4, z + b, cx + 1, 5, z + b + 1, ROOF)
                end
            end
            c:put(x + 1, 5, z + 5, x + 5, 6, z + 16, STONE)
            c:put(x + 12, 5, z + 5, x + 16, 6, z + 16, STONE)
            c:put(x + 6, 0, z + 11, x + 11, 5, z + 16, STONE)
            c:put(x + 7, 0, z + 11, x + 10, 4, z + 15, AIR)
            c:put(x + 6, 5, z + 11, x + 11, 6, z + 16, TRIM)
            c:put(x + 8, 0, z + 14, x + 9, 2, z + 15, TRIM)
            c:building(x, z, x + 17, z + 17, 19, "temple")
            c:nest(x + 8, 0, z + 8)
        elseif i == 3 and k == 2 then
            -- a pyramid, white once, its point still gold; a way in, and a small room
            for n = 0, 8 do
                c:put(x + n, n * 2, z + n, x + 17 - n, n * 2 + 2, z + 17 - n, if n == 8 then TRIM elseif n % 3 == 2 then WALL else STONE)
            end
            c:put(x + 7, 0, z, x + 10, 3, z + 6, AIR)
            c:put(x + 5, 0, z + 6, x + 12, 4, z + 12, AIR)
            c:put(x + 7, 0, z + 10, x + 10, 1, z + 11, TRIM)
            c:building(x, z, x + 17, z + 17, 18, "pyramid")
        elseif (i == 1 and k == 2) or (i == 4 and k == 3) or (i == 2 and k == 1) then
            -- a garden behind a wall: palms round a tiled pool
            c:put(x, 0, z, x + 17, 3, z + 17, WALL)
            c:put(x + 1, 0, z + 1, x + 16, 3, z + 16, AIR)
            c:put(x + 7, 0, z, x + 10, 3, z + 1, AIR)
            c:put(x + 7, 0, z + 16, x + 10, 3, z + 17, AIR)
            c:put(x + 4, 0, z + 4, x + 13, 1, z + 13, STONE)
            c:pave(x + 5, z + 5, x + 12, z + 12, "woad")
            c:put(x + 5, 0, z + 5, x + 12, 1, z + 12, AIR)
            for n, at in { { 2, 3 }, { 14, 2 }, { 3, 14 }, { 14, 13 }, { 2, 8 } } do
                palm(c, x + at[1], z + at[2], 5 + n % 3)
            end
            c:put(x + 6, 3, z + 13, x + 11, 4, z + 16, CLOTH)
            c:put(x + 6, 0, z + 13, x + 7, 3, z + 14, FRAME)
            c:put(x + 10, 0, z + 13, x + 11, 3, z + 14, FRAME)
            c:building(x, z, x + 17, z + 17, 9, "garden")
        else
            -- flat houses, each storey smaller than the one below
            local f = 2 + math.floor(hash(seed, 1, 1) * 3)
            local x0, z0, w, d = x, z, LOT, LOT
            local top = 0
            for n = 0, f - 1 do
                local y = n * 4
                c:put(x0, y, z0, x0 + w, y + 4, z0 + d, WALL)
                c:put(x0 + 1, y, z0 + 1, x0 + w - 1, y + 3, z0 + d - 1, AIR)
                c:put(x0 + 1, y + 3, z0 + 1, x0 + w - 1, y + 4, z0 + d - 1, FLOOR)
                for a = 2, w - 3, 3 do
                    if hash(seed + n, a, 2) < 0.7 then
                        c:put(x0 + a, y + 1, z0, x0 + a + 1, y + 2, z0 + 1, AIR)
                        c:put(x0 + a, y + 1, z0 + d - 1, x0 + a + 1, y + 2, z0 + d, AIR)
                    end
                end
                -- a low wall round the roof, beam ends below it
                c:put(x0, y + 4, z0, x0 + w, y + 5, z0 + d, WALL)
                c:put(x0 + 1, y + 4, z0 + 1, x0 + w - 1, y + 5, z0 + d - 1, AIR)
                for a = 1, w - 2, 3 do
                    c:put(x0 + a, y + 3, z0 - 1, x0 + a + 1, y + 4, z0, FRAME)
                end
                top = y + 5
                local cut = 3 + math.floor(hash(seed, n, 4) * 2)
                if hash(seed, n, 5) < 0.5 then
                    x0 += cut
                end
                if hash(seed, n, 6) < 0.5 then
                    z0 += cut
                end
                w -= cut
                d -= cut
            end
            for n = 0, f - 1 do
                -- a way up, clear of the storey above
                c:put(x + LOT - 3, 0, z + 6, x + LOT - 1, 3, z + 7, AIR)
            end
            steps(c, x + 6, 0, z + 9, false, FLOOR)
            c:put(x + 7, 0, z, x + 9, 3, z + 1, AIR)
            c:put(x, 0, z + 11, x + 1, 3, z + 13, AIR)
            -- an awning over the door
            c:put(x + 5, 4, z - 3, x + 12, 5, z, CLOTH)
            c:put(x + 5, 0, z - 3, x + 6, 4, z - 2, FRAME)
            c:put(x + 11, 0, z - 3, x + 12, 4, z - 2, FRAME)
            c:building(x, z, x + LOT, z + LOT, top, "house")
        end
        if (i == 1 and k == 1) or (i == 4 and k == 1) or (i == 4 and k == 4) then
            c:nest(x + 3, 0, z + 3)
        end
    end, breathe)
    -- the way of the king: needles where the ways cross, rams of stone along it
    needle(c, 44, 44, 19)
    needle(c, 49, 44, 19)
    needle(c, 44, 49, 19)
    needle(c, 49, 49, 19)
    for z = 5, 88, 7 do
        if z < 38 or z > 55 then
            for _, x in { 43, 51 } do
                c:put(x, 0, z, x + 2, 1, z + 4, STONE)
                c:put(x, 1, z + 1, x + 2, 2, z + 4, STONE)
                c:put(x, 1, z, x + 2, 3, z + 1, STONE)
                c:put(x, 2, z, x + 2, 3, z + 1, ROOF)
            end
        end
    end
    -- the town wall, thicker at its foot, with a gate on each side
    for _, e in { 0, S - 2 } do
        for _, r in { { 0, 43 }, { 53, S } } do
            c:put(r[1], 0, e, r[2], 7, e + 2, WALL)
            c:put(e, 0, r[1], e + 2, 7, r[2], WALL)
        end
        c:put(43, 6, e, 53, 8, e + 2, STONE)
        c:put(e, 6, 43, e + 2, 8, 53, STONE)
        c:put(47, 6, e, 49, 8, e + 2, TRIM)
        c:put(e, 6, 47, e + 2, 8, 49, TRIM)
        for _, a in { 40, 53 } do
            c:put(a, 0, e, a + 3, 10, e + 2, STONE)
            c:put(e, 0, a, e + 2, 10, a + 3, STONE)
            c:put(a, 9, e, a + 3, 10, e + 2, ROOF)
            c:put(e, 9, a, e + 2, 10, a + 3, ROOF)
        end
    end
    for n = 0, S - 1, 2 do
        if n < 40 or n > 56 then
            for _, e in { 0, S - 1 } do
                c:put(n, 7, e, n + 1, 8, e + 1, WALL)
                c:put(e, 7, n, e + 1, 8, n + 1, WALL)
            end
        end
    end
    lamps(c, 3)
end

---------------------------------------------------------------- Frostport: longhouses round a frozen harbour

-- A longhouse along x: low walls, a high roof under snow, a door at each end, a fire down the middle.
local function longhouse(c, x0, z0, w, d, tall, seed)
    local x1, z1, half = x0 + w, z0 + d, d // 2
    c:put(x0, 0, z0, x1, tall, z1, WALL)
    c:put(x0 + 1, 0, z0 + 1, x1 - 1, tall, z1 - 1, AIR)
    for a = x0, x1 - 1, 4 do
        c:put(a, 0, z0, a + 1, tall, z0 + 1, FRAME)
        c:put(a, 0, z1 - 1, a + 1, tall, z1, FRAME)
    end
    gable(c, x0, z0 - 1, x1, z1 + 1, tall, ROOF, WALL)
    for i = 0, half do -- what lies on it, not everywhere
        local a, b = x0 + math.floor(hash(seed, i, 1) * 4), x1 - math.floor(hash(seed, i, 2) * 4)
        if i % 3 ~= 1 then
            c:put(a, tall + i + 1, z0 - 1 + i, b, tall + i + 2, z0 + i, 10)
            c:put(a, tall + i + 1, z1 - i, b, tall + i + 2, z1 + 1 - i, 10)
        end
    end
    local mz = z0 + half
    for _, e in { x0, x1 - 1 } do -- the crossed beams over each door
        local wide = if tall > 5 then 2 else 1
        c:put(e, 0, mz - wide, e + 1, 2 + wide, mz + wide, AIR)
        c:put(e, 2 + wide, mz - wide - 1, e + 1, 3 + wide, mz + wide + 1, FRAME)
        c:put(e, tall + half + 1, mz - 1, e + 1, tall + half + 2, mz + 1, FRAME)
        c:put(e, tall + half + 2, mz - 2, e + 1, tall + half + 3, mz - 1, FRAME)
        c:put(e, tall + half + 2, mz + 1, e + 1, tall + half + 3, mz + 2, FRAME)
    end
    c:put(x0 + 3, tall - 1, z0 + 1, x0 + 4, tall, z1 - 1, FRAME)
    c:put(x1 - 4, tall - 1, z0 + 1, x1 - 3, tall, z1 - 1, FRAME)
    c:put(x0 + 5, 0, mz, x1 - 5, 1, mz + 1, STONE)
    if hash(seed, 7, 7) < 0.5 then
        c:put(x0 + w // 2, 1, mz, x0 + w // 2 + 1, 2, mz + 1, LIGHT)
    end
    c:put(x0 + 3, 0, z0 + 1, x1 - 3, 1, z0 + 2, FLOOR) -- benches
    return tall + half + 2
end

-- A longship in the ice, along x: bow and stern drawn up high, shields along the side, its sail hanging.
local function longship(c, x, z, long, sail)
    c:put(x + 2, 0, z + 1, x + long - 2, 1, z + 4, WALL)
    c:put(x + 1, 1, z, x + long - 1, 2, z + 5, WALL)
    c:put(x + 2, 1, z + 1, x + long - 2, 2, z + 4, AIR)
    for a = 3, long - 4, 2 do
        c:put(x + a, 2, z, x + a + 1, 3, z + 1, if a % 4 == 3 then TRIM else CLOTH)
        c:put(x + a, 2, z + 4, x + a + 1, 3, z + 5, if a % 4 == 3 then CLOTH else TRIM)
    end
    for _, e in { 0, long - 1 } do
        c:put(x + e, 1, z + 2, x + e + 1, 6, z + 3, FRAME)
    end
    c:put(x - 1, 5, z + 2, x, 6, z + 3, TRIM)
    c:put(x + long, 5, z + 2, x + long + 1, 6, z + 3, FRAME)
    local m = x + long // 2
    c:put(m, 1, z + 2, m + 1, 11, z + 3, FRAME)
    if sail then
        c:put(m, 9, z - 1, m + 1, 10, z + 6, FRAME)
        for b = -1, 5 do
            c:put(m, 5 + b % 2, z + b, m + 1, 9, z + b + 1, if b % 2 == 0 then CLOTH else 10)
        end
    end
end

function M.frostport(c, breathe)
    streets(c, c.street)
    c:pave(74, 3, 93, 93, "su_ice")
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 400
        if i == 4 then
            -- the harbour
            if k == 1 or k == 3 then
                longship(c, x + 1, z + 2, 15, k == 3)
                longship(c, x + 2, z + 11, 13, k == 1)
            elseif k == 2 then -- a ship never finished: keel and ribs on the slip
                c:put(x + 1, 0, z + 8, x + 16, 1, z + 9, FRAME)
                for a = 2, 14, 2 do
                    c:put(x + a, 0, z + 6, x + a + 1, 1, z + 11, FRAME)
                    c:put(x + a, 1, z + 5, x + a + 1, 3, z + 6, WALL)
                    c:put(x + a, 1, z + 11, x + a + 1, 3, z + 12, WALL)
                end
                c:put(x + 1, 1, z + 8, x + 2, 5, z + 9, FRAME)
                for n = 0, 2 do
                    c:put(x + 3 + n * 4, 0, z + 1, x + 6 + n * 4, 2 - n % 2, z + 3, FLOOR)
                    c:put(x + 3 + n * 4, 0, z + 14, x + 5 + n * 4, 1 + n % 2, z + 16, CLOTH)
                end
            else -- the boat house, and racks for the catch
                c:building(x, z, x + 17, z + 9, longhouse(c, x, z + 1, 17, 7, 4, seed), "house")
                for n = 0, 1 do
                    for a = 1, 13, 4 do
                        c:put(x + a, 0, z + 11 + n * 4, x + a + 1, 3, z + 12 + n * 4, FRAME)
                    end
                    c:put(x + 1, 3, z + 11 + n * 4, x + 14, 4, z + 12 + n * 4, FRAME)
                    for a = 2, 12, 2 do
                        c:put(x + a, 2, z + 11 + n * 4, x + a + 1, 3, z + 12 + n * 4, 10)
                    end
                end
            end
            c:put(x - 4, 0, z + 8, x + 12, 1, z + 10, if k == 2 then AIR else FLOOR) -- a jetty between them
        elseif i == 2 and k == 3 then
            -- the hall of the jarls: broad, high, gold on its gable
            local top = longhouse(c, x, z + 1, 17, 15, 7, seed)
            for _, e in { x, x + 16 } do
                c:put(e, 8, z + 8, e + 1, 12, z + 9, TRIM)
                for _, b in { 5, 11 } do
                    c:put(e, 0, z + b, e + 1, 8, z + b + 1, TRIM)
                end
            end
            for a = 4, 12, 4 do
                c:put(x + a, 0, z + 5, x + a + 1, 10, z + 6, FRAME)
                c:put(x + a, 0, z + 11, x + a + 1, 10, z + 12, FRAME)
            end
            c:put(x + 13, 0, z + 6, x + 16, 1, z + 11, STONE)
            c:put(x + 14, 1, z + 8, x + 15, 2, z + 9, TRIM)
            c:put(x + 15, 1, z + 8, x + 16, 4, z + 9, TRIM)
            c:building(x, z, x + 17, z + 17, top, "hall")
            c:nest(x + 8, 0, z + 3)
        elseif i == 3 and k == 2 then
            -- the house of the old gods: roof over roof, a dragon's head on each
            c:put(x + 1, 0, z + 1, x + 16, 1, z + 16, STONE)
            local y = 1
            for n, r in { 6, 4, 2 } do
                local a0, b0, a1, b1 = x + 8 - r, z + 8 - r, x + 9 + r, z + 9 + r
                local h = if n == 1 then 5 else 3
                c:put(a0, y, b0, a1, y + h, b1, WALL)
                c:put(a0 + 1, y, b0 + 1, a1 - 1, y + h, b1 - 1, AIR)
                for _, a in { a0, a1 - 1 } do
                    for _, b in { b0, b1 - 1 } do
                        c:put(a, y, b, a + 1, y + h, b + 1, FRAME)
                    end
                end
                for s = 0, 1 do
                    c:put(a0 - 1 + s, y + h + s, b0 - 1 + s, a1 + 1 - s, y + h + s + 1, b1 + 1 - s, if s == 1 then 10 else ROOF)
                end
                c:put(a0 + 2, y + h, b0 + 2, a1 - 2, y + h + 2, b1 - 2, AIR)
                for _, a in { a0 - 2, a1 + 1 } do
                    c:put(a, y + h + 1, z + 8, a + 1, y + h + 3, z + 9, TRIM)
                end
                y += h + 2
            end
            c:put(x + 7, y, z + 7, x + 10, y + 2, z + 10, ROOF)
            c:put(x + 8, y + 2, z + 8, x + 9, y + 7, z + 9, FRAME)
            c:put(x + 8, y + 6, z + 7, x + 9, y + 7, z + 10, TRIM)
            c:put(x + 7, 1, z + 2, x + 10, 4, z + 3, AIR)
            c:put(x + 7, 0, z, x + 10, 1, z + 1, STONE)
            for _, a in { 6, 8, 10 } do
                c:put(x + a, 1, z + 12, x + a + 1, 4, z + 13, FRAME)
                c:put(x + a, 4, z + 12, x + a + 1, 5, z + 13, TRIM)
            end
            c:building(x, z, x + 17, z + 17, y + 8, "temple")
        elseif i == 2 and k == 2 then
            -- where they held their council: stones in the shape of a ship round a fire
            for a = 0, 16, 2 do
                local w = math.floor(7 * math.sin((a + 0.5) / 17 * math.pi) + 0.5)
                local h = 2 + (if a < 3 or a > 13 then 3 else 0) + a % 3 // 2
                c:put(x + a, 0, z + 8 - w, x + a + 1, h, z + 9 - w, STONE)
                c:put(x + a, 0, z + 8 + w, x + a + 1, h, z + 9 + w, STONE)
            end
            c:put(x + 7, 0, z + 7, x + 10, 1, z + 10, STONE)
            c:put(x + 8, 1, z + 8, x + 9, 2, z + 9, LIGHT)
        else
            -- two houses to a lot, one of them at times burnt down to its posts
            for n = 0, 1 do
                local b = z + n * 9 + 1
                if hash(seed, n, 3) < 0.2 then
                    for a = 0, 16, 4 do
                        c:put(x + a, 0, b, x + a + 1, 2 + a % 3, b + 1, OTHER)
                        c:put(x + a, 0, b + 6, x + a + 1, 4 - a % 3, b + 7, OTHER)
                    end
                    c:put(x + 4, 0, b + 3, x + 13, 1, b + 4, STONE)
                    c:put(x + 1, 0, b + 1, x + 6, 1, b + 3, 10)
                else
                    local cut = math.floor(hash(seed, n, 4) * 4)
                    c:building(x, b - 1, x + 17, b + 8, longhouse(c, x + cut, b, 17 - cut, 7, 4, seed + n * 50), "house")
                end
            end
        end
        if (i == 1 and k == 1) or (i == 3 and k == 4) or (i == 4 and k == 2) then
            c:nest(x + 9, 0, z + 9)
        end
    end, breathe)
    -- sharpened logs round it all, a gate where each road comes in, the sea gate wide open
    for n = 0, S - 1 do
        local h = 5 + math.floor(hash(n, 1, 9) * 2.4)
        for _, e in { 0, S - 1 } do
            if n < 43 or n >= 53 then
                c:put(n, 0, e, n + 1, h, e + 1, FRAME)
                if e == 0 or n < 25 or n > 70 then
                    c:put(e, 0, n, e + 1, h, n + 1, FRAME)
                end
            end
        end
    end
    for _, a in { 40, 53 } do
        for _, e in { 0, S - 3 } do
            for _, at in { { a, e }, { e, a } } do -- a tower on four legs at each side of a gate
                local x, z = at[1], at[2]
                c:put(x, 0, z, x + 3, 8, z + 3, FRAME)
                c:put(x + 1, 0, z, x + 2, 6, z + 3, AIR)
                c:put(x, 0, z + 1, x + 3, 6, z + 2, AIR)
                c:put(x, 8, z, x + 3, 9, z + 3, WALL)
                c:put(x + 1, 8, z + 1, x + 2, 9, z + 2, AIR)
                c:put(x + 1, 8, z + 1, x + 2, 9, z + 2, LIGHT)
            end
        end
    end
    -- drifts in the lanes, wood for the winter
    for n = 1, 22 do
        local x, z = 21 + math.floor(hash(n, 3, 41) * 3), 2 + math.floor(hash(n, 4, 41) * 90)
        if n % 2 == 0 then
            x, z = 2 + math.floor(hash(n, 4, 43) * 68), 71 + math.floor(hash(n, 3, 43) * 3)
        end
        if c:get(x, 0, z) == AIR then
            c:put(x, 0, z, x + 2, 1, z + 2, if n % 5 == 0 then OTHER else 10)
            c:put(x, 1, z, x + 1, if n % 5 == 0 then 2 else 1, z + 2, if n % 5 == 0 then OTHER else 10)
        end
    end
    lamps(c, 6)
end

---------------------------------------------------------------- Lanternfall: pagodas and lanterns

-- A tiled roof that reaches out past the walls, its corners turned up. ring:
-- only what is outside the walls, for a tower that goes on above it.
local function eaves(c, x0, z0, x1, z1, y, out, ring)
    local a0, b0, a1, b1 = x0 - out, z0 - out, x1 + out, z1 + out
    if ring then
        c:put(a0, y, b0, a1, y + 1, z0, ROOF)
        c:put(a0, y, z1, a1, y + 1, b1, ROOF)
        c:put(a0, y, z0, x0, y + 1, z1, ROOF)
        c:put(x1, y, z0, a1, y + 1, z1, ROOF)
    else
        c:put(a0, y, b0, a1, y + 1, b1, ROOF)
    end
    for _, x in { a0, a1 - 1 } do
        for _, z in { b0, b1 - 1 } do
            c:put(x, y + 1, z, x + 1, y + 2, z + 1, ROOF)
        end
    end
end

-- A whole roof: the eaves, then steps up to a ridge.
local function hip(c, x0, z0, x1, z1, y)
    eaves(c, x0, z0, x1, z1, y, 1)
    local n, up = 0, y + 1
    while x1 - x0 - 2 * n > 0 and z1 - z0 - 2 * n > 0 do
        c:put(x0 + n, up, z0 + n, x1 - n, up + 1, z1 - n, ROOF)
        n += 2
        up += 1
    end
    return up
end

local function pagoda(c, mx, mz, storeys, widest)
    for f = 0, storeys - 1 do
        local h, y = math.max(4, widest - f // 2), f * 4
        local x0, z0, x1, z1 = mx - h, mz - h, mx + h + 1, mz + h + 1
        c:put(x0, y, z0, x1, y + 4, z1, if f == 0 then STONE else WALL)
        c:put(x0 + 1, y, z0 + 1, x1 - 1, y + 3, z1 - 1, AIR)
        c:put(x0, y + 3, z0, x1, y + 4, z1, FLOOR)
        for x = x0, x1 - 1, h do
            for z = z0, z1 - 1, h do
                if x ~= mx or z ~= mz then
                    c:put(x, y, z, x + 1, y + 3, z + 1, FRAME)
                end
            end
        end
        for _, q in { -2, 2 } do -- openings to look out of
            c:put(mx + q, y + 1, z0, mx + q + 1, y + 3, z1, AIR)
            c:put(x0, y + 1, mz + q, x1, y + 3, mz + q + 1, AIR)
        end
        if f > 0 then -- (the lines above went through the middle: nothing stands there)
            c:put(x0 + 1, y, z0 + 1, x1 - 1, y + 3, z1 - 1, AIR)
        end
        eaves(c, x0, z0, x1, z1, y + 3, 2, true)
        for _, x in { x0 - 2, x1 + 1 } do
            for _, z in { z0 - 2, z1 + 1 } do
                c:put(x, y + 2, z, x + 1, y + 3, z + 1, LIGHT)
            end
        end
    end
    for _, q in { { mx - 1, mz - widest }, { mx - 1, mz + widest } } do
        c:put(q[1], 0, q[2], q[1] + 3, 3, q[2] + 1, AIR)
    end
    for f = 0, storeys - 2 do
        local h = math.max(4, widest - f // 2)
        steps(c, mx - h + 2, f * 4, if f % 2 == 0 then mz - h + 2 else mz + h - 2, false, FLOOR)
    end
    local h = math.max(4, widest - (storeys - 1) // 2)
    local top = hip(c, mx - h, mz - h, mx + h + 1, mz + h + 1, storeys * 4)
    c:put(mx, top, mz, mx + 1, top + 5, mz + 1, TRIM)
    c:put(mx - 1, top, mz - 1, mx + 2, top + 2, mz + 2, TRIM) -- (a thick foot: a ring halfway up the pole looks like a cross)
    c:building(mx - widest - 2, mz - widest - 2, mx + widest + 3, mz + widest + 3, top + 5, "pagoda")
end

-- A low hall under a tiled roof; door: the side it opens to.
local function low_hall(c, x0, z0, x1, z1, door, seed)
    c:put(x0, 0, z0, x1, 4, z1, WALL)
    c:put(x0 + 1, 0, z0 + 1, x1 - 1, 4, z1 - 1, AIR)
    for x = x0, x1 - 1, math.max(2, (x1 - x0 - 1) // 3) do
        c:put(x, 0, z0, x + 1, 4, z0 + 1, FRAME)
        c:put(x, 0, z1 - 1, x + 1, 4, z1, FRAME)
    end
    for _, x in { x0, x1 - 1 } do
        for _, z in { z0, z1 - 1 } do
            c:put(x, 0, z, x + 1, 4, z + 1, FRAME)
        end
    end
    local mx, mz = (x0 + x1) // 2, (z0 + z1) // 2
    if door == "z1" then
        c:put(mx - 1, 0, z1 - 1, mx + 1, 3, z1, AIR)
    elseif door == "x1" then
        c:put(x1 - 1, 0, mz - 1, x1, 3, mz + 1, AIR)
    else
        c:put(x0, 0, mz - 1, x0 + 1, 3, mz + 1, AIR)
    end
    if hash(seed, x0, z0) < 0.7 then -- a paper window on the far side
        if door == "z1" then
            c:put(mx - 1, 1, z0, mx + 2, 3, z0 + 1, GLASS)
        else
            c:put(mx - 1, 1, z0, mx, 3, z0 + 1, GLASS)
        end
    end
    c:put(mx, 0, mz, mx + 1, 1, mz + 1, FLOOR)
    local top = hip(c, x0, z0, x1, z1, 4)
    c:building(x0 - 1, z0 - 1, x1 + 1, z1 + 1, top, "hall")
    return top
end

function M.lanternfall(c, breathe)
    streets(c, c.street)
    -- rivers of lava down the wide roads: three metres to walk on either side, and a few bridges
    for _, a in { { 8, 21 }, { 26, 39 }, { 57, 70 }, { 75, 88 } } do
        c:pave(45, a[1], 51, a[2], "lava")
        c:pave(a[1], 45, a[2], 51, "lava")
    end
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 500
        if (i == 2 and k == 2) or (i == 4 and k == 3) then
            pagoda(c, x + 8, z + 8, if i == 2 then 7 else 5, 7)
            c:nest(x + 11, 0, z + 11)
        elseif hash(seed, 1, 1) < 0.62 then
            -- a house around a courtyard, a wall and a gate to the street
            low_hall(c, x + 1, z + 1, x + 16, z + 6, "z1", seed)
            low_hall(c, x + 1, z + 8, x + 5, z + 15, "x1", seed)
            low_hall(c, x + 12, z + 8, x + 16, z + 15, "x0", seed)
            c:put(x + 5, 0, z + 15, x + 12, 3, z + 16, STONE)
            c:put(x + 5, 3, z + 15, x + 12, 4, z + 16, ROOF)
            c:put(x + 7, 0, z + 15, x + 10, 3, z + 16, AIR)
            c:put(x + 8, 0, z + 10, x + 9, 1, z + 11, STONE) -- where incense burns
            c:put(x + 8, 1, z + 10, x + 9, 2, z + 11, LIGHT)
            if (i == 1 and k == 1) or (i == 4 and k == 1) or (i == 1 and k == 4) then
                c:nest(x + 8, 0, z + 12)
            end
        else
            -- a tea house of two storeys
            local top = 0
            for f = 0, 1 do
                local n = f * 1
                local x0, z0, x1, z1, y = x + 2 + n, z + 2 + n, x + 15 - n, z + 15 - n, f * 4
                c:put(x0, y, z0, x1, y + 4, z1, WALL)
                c:put(x0 + 1, y, z0 + 1, x1 - 1, y + 3, z1 - 1, AIR)
                c:put(x0, y + 3, z0, x1, y + 4, z1, FLOOR)
                for q = 0, 12 - 2 * n, 3 do
                    for _, e in { z0, z1 - 1 } do
                        c:put(math.min(x0 + q, x1 - 1), y, e, math.min(x0 + q, x1 - 1) + 1, y + 3, e + 1, FRAME)
                        c:put(x0 + q + 1, y + 1, e, math.min(x0 + q + 3, x1 - 1), y + 3, e + 1, if hash(seed, q, e) < 0.6 then GLASS else AIR)
                    end
                end
                if f == 0 then
                    eaves(c, x0, z0, x1, z1, 3, 1, true)
                else
                    top = hip(c, x0, z0, x1, z1, 8)
                end
            end
            c:put(x + 8, 0, z + 14, x + 10, 3, z + 15, AIR)
            c:put(x + 7, 0, z + 2, x + 9, 3, z + 3, AIR)
            steps(c, x + 4, 0, z + 4, false, FLOOR)
            for _, q in { 5, 11 } do -- a counter and tables
                c:put(x + q, 0, z + 9, x + q + 2, 1, z + 10, FLOOR)
            end
            for _, q in { 4, 12 } do
                c:put(x + q, 2, z + 15, x + q + 1, 3, z + 16, LIGHT)
            end
            c:building(x + 1, z + 1, x + 16, z + 16, top, "tea house")
        end
    end, breathe)
    -- the drum tower over the crossing, open below both ways
    c:put(43, 0, 43, 53, 6, 53, STONE)
    c:put(46, 0, 43, 50, 4, 53, AIR)
    c:put(43, 0, 46, 53, 4, 50, AIR)
    for _, x in { 44, 47, 48, 51 } do
        for _, z in { 44, 51 } do
            c:put(x, 6, z, x + 1, 10, z + 1, FRAME)
        end
    end
    c:put(46, 6, 46, 50, 9, 50, CLOTH) -- the drum
    c:put(46, 7, 45, 50, 8, 51, TRIM)
    local top = hip(c, 44, 44, 52, 52, 10)
    c:put(47, top, 47, 49, top + 3, 49, TRIM)
    c:building(43, 43, 53, 53, top + 3, "drum tower")
    -- lanterns strung over the wide roads
    for _, a in { 6, 14, 30, 38, 58, 66, 82, 90 } do
        for _, q in { 42, 53 } do
            c:put(q, 0, a, q + 1, 6, a + 1, FRAME)
            c:put(a, 0, q, a + 1, 6, q + 1, FRAME)
        end
        c:put(42, 6, a, 54, 7, a + 1, FRAME)
        c:put(a, 6, 42, a + 1, 7, 54, FRAME)
        for n = 45, 51, 3 do
            if hash(a, n, 3) < 0.8 then
                c:put(n, 5, a, n + 1, 6, a + 1, LIGHT)
            end
            if hash(n, a, 4) < 0.8 then
                c:put(a, 5, n, a + 1, 6, n + 1, LIGHT)
            end
        end
    end
    -- the town wall: a walk along the top, and four gates under roofs of their own
    for n = 0, S - 1 do
        if n < 42 or n >= 54 then
            local h = if hash(n // 3, 1, 9) < 0.12 then 3 else 6
            for _, e in { 0, S - 2 } do
                c:put(n, 0, e, n + 1, h, e + 2, STONE)
                c:put(e, 0, n, e + 2, h, n + 1, STONE)
            end
            if h == 6 and n % 2 == 0 then
                c:put(n, 6, 0, n + 1, 7, 1, STONE)
                c:put(n, 6, S - 1, n + 1, 7, S, STONE)
                c:put(0, 6, n, 1, 7, n + 1, STONE)
                c:put(S - 1, 6, n, S, 7, n + 1, STONE)
            end
        end
    end
    for _, e in { 0, S - 3 } do
        for _, q in { 41, 53 } do
            c:put(q, 0, e, q + 2, 8, e + 3, FRAME)
            c:put(e, 0, q, e + 3, 8, q + 2, FRAME)
        end
        c:put(41, 6, e, 55, 8, e + 3, FRAME)
        c:put(e, 6, 41, e + 3, 8, 55, FRAME)
        hip(c, 41, e, 55, e + 3, 8)
        hip(c, e, 41, e + 3, 55, 8)
    end
end

return M
