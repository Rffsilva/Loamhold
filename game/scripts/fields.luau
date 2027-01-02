-- The fields: wheat and high grass over the plains, laid as players come near.
-- world: none
--
-- A field is only a look and something to gather: its plants are of `liquid`
-- materials, so everybody walks through, shots and the aim go past, and
-- land.name says "air" there. What one builds takes a plant's place. Cut ones
-- are back when the world is opened again; nothing of a field is saved.

local kit = require("kit/core")
local land = require("land")
local lands = require("lands")
local nodes = require("nodes")
local sound = require("sound")
local M = {}

local SIDE = 4 -- a piece is 4 x 4 m
local FAR = 38 -- pieces around a player: about 150 m
local SKIN = 1 / 16 -- a piece holds the top of the ground, too: blades grow from it, and far off it has the field's colour
local WORK = 3 -- ms of a tick at most, while somebody plays
M.on = false
M.KINDS = {
    wheat = { one = "f_wheat", four = { "f_wheat1", "f_wheat2", "f_wheat3" }, label = "wheat" },
    grass = { one = "f_grass", four = { "f_grass1", "f_grass2", "f_grass3" }, label = "high grass" },
    fern = { one = "f_fern", four = { "f_fern1", "f_fern2", "f_fern3" }, label = "ferns", bare = "grass" },
    reed = { one = "f_grass", four = { "f_grass1", "f_grass2", "f_grass3" }, label = "reeds", on = "sand" }, -- the green edge of the desert's rivers
}
local free = function(_x, _z)
    return true
end -- may something grow here? (set by main)

-- What was laid, packed: players cross thousands of pieces a minute, and all scripts together
-- have 64 MB (a table a piece filled them in a quarter of an hour).
-- A chunk is 32 x 32 pieces: `all`, 2 bytes a piece: 0 not looked at yet, 1 nothing here, or
-- 2 + its kind's number - 1 + 4 x (its lowest height + 512) and UNEVEN; `cells`, only where a piece
-- is uneven: a byte a cell, how much higher than that it is, or NONE.
local CHUNK, UNEVEN, NONE = 32, 32768, 255
local KINDS = { "wheat", "grass", "fern", "reed" }
local NUMBER = {}
for i, k in KINDS do
    NUMBER[k] = i - 1
end
local chunks = {} -- by place -> { all, cells }

local function chunk(px, pz, make)
    local k = (px // CHUNK + 32768) * 65536 + pz // CHUNK + 32768
    local c = chunks[k]
    if not c and make then
        c = { all = buffer.create(CHUNK * CHUNK * 2) }
        chunks[k] = c
    end
    return c, (px % CHUNK) * CHUNK + pz % CHUNK
end

local function looked(px, pz)
    local c, i = chunk(px, pz)
    return c ~= nil and buffer.readu16(c.all, i * 2) ~= 0
end

-- ys: the height of each cell, false where nothing grows; nil: nothing here at all.
local function keep(px, pz, kind, ys)
    local c, i = chunk(px, pz, true)
    local low, same = nil, true
    for n = 0, SIDE * SIDE - 1 do
        local y = ys and ys[n]
        if y then
            same = same and (low == nil or y == low)
            low = math.min(low or y, y)
        else
            same = false
        end
    end
    if not low then
        buffer.writeu16(c.all, i * 2, 1)
        return
    end
    buffer.writeu16(c.all, i * 2, 2 + NUMBER[kind] + 4 * (low + 512) + (if same then 0 else UNEVEN))
    if not same then
        c.cells = c.cells or buffer.create(CHUNK * CHUNK * SIDE * SIDE)
        for n = 0, SIDE * SIDE - 1 do
            local y = ys[n]
            buffer.writeu8(c.cells, i * SIDE * SIDE + n, if y then math.min(y - low, NONE) else NONE)
        end
    end
end

-- The kind of a piece and the heights of its cells (as `keep` takes them), or nil.
local function piece_of(px, pz)
    local c, i = chunk(px, pz)
    local v = if c then buffer.readu16(c.all, i * 2) else 0
    if v < 2 then
        return nil
    end
    local uneven = v >= UNEVEN
    v = v % UNEVEN - 2
    local low, ys = v // 4 - 512, {}
    for n = 0, SIDE * SIDE - 1 do
        local up = if uneven then buffer.readu8(c.cells, i * SIDE * SIDE + n) else 0
        ys[n] = up ~= NONE and low + up
    end
    return KINDS[v % 4 + 1], ys
end

function M.setup(fn)
    free = fn
end

function M.clear()
    M.on = false
    table.clear(chunks)
end

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

local function smooth(x, z, wide, salt)
    local a, b = x / wide, z / wide
    local i, k = math.floor(a), math.floor(b)
    local u, v = a - i, b - k
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    local low = hash(i, k, salt) * (1 - u) + hash(i + 1, k, salt) * u
    local high = hash(i, k + 1, salt) * (1 - u) + hash(i + 1, k + 1, salt) * u
    return low * (1 - v) + high * v
end

-- What grows at a place: "wheat", "grass" or nil. Fields have straight edges and
-- a path between them, as sown long ago; the grass goes where it likes.
function M.grows(x, z)
    local land_is = lands.of(x, z)
    if land_is == "forest" then
        return if smooth(x, z, 22, 23) > 0.5 then "fern" else nil
    elseif land_is == "desert" then
        for k = 0, 5 do -- (green as far as the water reaches)
            local a, r = k * math.pi / 3 + 0.4, 5 + 8 * smooth(x, z, 13, 29)
            local wx, wz = math.floor(x + math.cos(a) * r) + 0.5, math.floor(z + math.sin(a) * r) + 0.5
            if lands.water(wx, wz) and lands.exact(wx, wz) == "desert" then -- (not by the sea)
                return "reed"
            end
        end
        return nil
    elseif land_is ~= "plains" then
        return nil
    end
    local i, k = math.floor(x / 52), math.floor(z / 40)
    local h = hash(i, k, 91)
    if h < 0.34 and x - i * 52 >= 4 and z - k * 40 >= 4 then
        return "wheat"
    elseif smooth(x, z, 34, 17) > 0.52 then
        return "grass"
    end
    return nil
end

local function lay(px, pz)
    local x0, z0 = px * SIDE, pz * SIDE
    local kind = M.grows(x0 + 2, z0 + 2)
    if not kind then
        keep(px, pz)
        return false
    end
    local ys, first, level, some = {}, nil, true, false
    for dx = 0, SIDE - 1 do
        for dz = 0, SIDE - 1 do
            local x, z = x0 + dx, z0 + dz
            local y = game.ground(x + 0.5, z + 0.5)
            y = y and (if kind == "fern" then nodes.ground(x + 0.5, z + 0.5) else math.round(y)) -- (ferns grow under the trees)
            if not y or y < (if kind == "reed" then 0 else 1) or not free(x, z) or land.name(x, y - 1, z) ~= (M.KINDS[kind].on or "grass") or land.name(x, y, z) ~= "air" or land.changed(x, y, z) then
                y = false
            end
            first = first or y
            level = level and y ~= false and y == first
            some = some or y ~= false
            ys[dx * SIDE + dz] = y
        end
    end
    keep(px, pz, kind, ys)
    if not some then
        return false
    end
    local k, turn = M.KINDS[kind], math.floor(hash(px, pz, 5) * 4) * 90
    if level then
        game.stamp(k.four[math.floor(hash(px, pz, 4) * #k.four) + 1], { x = x0 + 2, y = first - SKIN, z = z0 + 2 }, turn)
    else
        for dx = 0, SIDE - 1 do
            for dz = 0, SIDE - 1 do
                local y = ys[dx * SIDE + dz]
                if y then
                    game.stamp(k.one, { x = x0 + dx + 0.5, y = y - SKIN, z = z0 + dz + 0.5 }, (dx + dz * 3) % 4 * 90)
                end
            end
        end
    end
    return true
end

local ring = {} -- the pieces around, nearest first
for dx = -FAR, FAR do
    for dz = -FAR, FAR do
        local d = dx * dx + dz * dz
        if d <= FAR * FAR then
            table.insert(ring, { dx, dz, d })
        end
    end
end
table.sort(ring, function(a, b)
    return if a[3] ~= b[3] then a[3] < b[3] elseif a[1] ~= b[1] then a[1] < b[1] else a[2] < b[2]
end)

local seen = {} -- player -> { px, pz, how far through the ring }
game.on("tick", function()
    if not M.on or land.waiting() > 200 then
        return
    end
    local began, stamps = game.clock(), 0
    for _, p in kit.players() do
        local px, pz = math.floor(p.pos.x / SIDE), math.floor(p.pos.z / SIDE)
        local s = seen[p.id]
        if not s or math.abs(s[1] - px) + math.abs(s[2] - pz) > 5 then
            s = { px, pz, 1 }
            seen[p.id] = s
        end
        while s[3] <= #ring do
            local r = ring[s[3]]
            local x, z = s[1] + r[1], s[2] + r[2]
            if not looked(x, z) then
                stamps += if lay(x, z) then 1 else 0
                if stamps >= 3 or game.clock() - began > WORK or game.time_left() < 12 then
                    s[3] += 1
                    return
                end
            end
            s[3] += 1
        end
    end
end)

-- The land changed here: a place was laid over it, or is gone again and may grow over.
function M.forget(x0, z0, x1, z1)
    for px = x0 // SIDE, (x1 - 1) // SIDE do
        for pz = z0 // SIDE, (z1 - 1) // SIDE do
            local c, i = chunk(px, pz)
            if c then
                buffer.writeu16(c.all, i * 2, 0)
            end
        end
    end
    for _, s in seen do
        s[3] = 1
    end
end

-- The plant in a cell: its kind, or nil.
function M.at(x, y, z)
    local px, pz = x // SIDE, z // SIDE
    local c, i = chunk(px, pz)
    local v = if c then buffer.readu16(c.all, i * 2) else 0
    if v < 2 then
        return nil
    end
    local low = (v % UNEVEN - 2) // 4 - 512
    if v >= UNEVEN then
        local up = buffer.readu8(c.cells, i * SIDE * SIDE + (x - px * SIDE) * SIDE + z - pz * SIDE)
        low = if up == NONE then nil else low + up
    end
    return if low == y and land.name(x, y, z) == "air" then KINDS[(v % UNEVEN - 2) % 4 + 1] else nil
end

-- Cut the plants within r cells of one, on one level. Returns how many of each kind went.
function M.cut(x, y, z, r)
    local got = {}
    for dx = -r, r do
        for dz = -r, r do
            local cx, cz = x + dx, z + dz
            for dy = 0, -1, -1 do
                for up = dy, -dy do
                    local kind = M.at(cx, y + up, cz)
                    if kind then
                        local px, pz = cx // SIDE, cz // SIDE
                        local _, ys = piece_of(px, pz)
                        ys[(cx - px * SIDE) * SIDE + cz - pz * SIDE] = false
                        keep(px, pz, kind, ys)
                        game.box({ x = cx, y = y + up, z = cz }, { x = cx + 1, y = y + up + 1, z = cz + 1 }, nil)
                        if land.name(cx, y + up - 1, cz) == "grass" then
                            game.box({ x = cx, y = y + up - SKIN, z = cz }, { x = cx + 1, y = y + up, z = cz + 1 }, M.KINDS[kind].bare or "meadow")
                        end
                        got[kind] = (got[kind] or 0) + 1
                    end
                end
            end
        end
    end
    if next(got) then
        local at = { x = x + 0.5, y = y + 0.4, z = z + 0.5 }
        game.effect("nature_hit", at)
        sound.at("dig", at, 0.3, "leaves")
    end
    return got
end

return M
