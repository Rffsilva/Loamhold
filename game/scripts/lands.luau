-- Where a world lies and what stands where in it. All worlds share one vast land (worlds/main/world.toml):
-- its kinds of land are about 7.5 km across, ten minutes on a horse. Each world begins somewhere of its own
-- in it, in the kind of land the player chose; the lairs and dead cities then look for a fair place in the
-- lands around that start.
-- world: none
local M = {}

M.LIST = {
    { id = "overland", name = "The Overland", about = "Rolling grass and scattered trees. The kindest place to begin.", biome = "plains" },
    { id = "deepwood", name = "Deepwood", about = "Forest on every side: timber at your door, and dark under the leaves.", biome = "forest" },
    { id = "highcrags", name = "High Crags", about = "Steep mountains with coal and iron near the top. Mind your step.", biome = "mountains" },
    { id = "sunreach", name = "Sunreach", about = "Open desert. Wide views, little wood: look for trees early.", biome = "desert" },
    { id = "frostmark", name = "Frostmark", about = "Snow and pines, far from anywhere.", biome = "tundra" },
    { id = "emberpeaks", name = "Emberpeaks", about = "Ash, lava and red maples under dark peaks. Mind where you step.", biome = "volcano" },
}
M.HARDS = {
    { id = "peaceful", name = "Peaceful", about = "No creatures come at night or underground, and you never starve.", harm = 0.6, calm = true },
    { id = "normal", name = "Normal", about = "The game as it is meant to be.", harm = 1 },
    { id = "hard", name = "Hard", about = "Creatures hit half again as hard, and you get hungry sooner.", harm = 1.5, hunger = 1.5 },
}
M.BY, M.HARD = {}, {}
for _, l in M.LIST do
    M.BY[l.id] = l
end
for _, h in M.HARDS do
    M.HARD[h.id] = h
end

---------------------------------------------------------------- which land is this?

-- The land leads over from one kind to the next: thin woods lie before the forest, foothills before the
-- mountains, and the sea or a strait between some. Scripts want one of the six: ask M.of, never game.biome.
local SAME = { steppe = "plains" } -- (a second kind with its own place in the climate, or it could not have trees)
local BELONGS = { woods = "forest", foothills = "mountains" }
local function raw(x, z)
    local b = game.biome(x, z)
    return SAME[b] or b
end
local PIECE = 64 -- metres: beaches and water are looked at once in each square of this size
local shores = {}

local function shore(x, z)
    local cx, cz = x // PIECE, z // PIECE
    local key = cx .. "," .. cz
    local land = shores[key]
    if not land then
        local mx, mz = (cx + 0.5) * PIECE, (cz + 0.5) * PIECE
        for _, r in { 200, 500, 1000, 1700, 2600, 4000, 6000 } do
            local n, most = {}, 0
            for k = 0, 11 do
                local a = k * math.pi / 6
                local b = raw(mx + math.cos(a) * r, mz + math.sin(a) * r)
                b = BELONGS[b] or b
                if b and b ~= "sea" then
                    n[b] = (n[b] or 0) + 1
                    if n[b] > most then
                        most, land = n[b], b
                    end
                end
            end
            if land then
                break
            end
        end
        land = land or "plains"
        shores[key] = land
    end
    return land
end

-- The land a place belongs to: one of the six. The sea and its beaches belong to the nearest one.
function M.of(x, z)
    local b = raw(x, z)
    return if b == "sea" then shore(x, z) else BELONGS[b] or b
end

-- Is there water over the ground here: a river, a lake, the sea? Rivers lie above the height of the sea,
-- so `y < 1` does not find them. y: the ground's height, if it is known already.
function M.wet(x, z, y)
    y = y or game.ground(x, z)
    return y == nil or y < 0 or game.voxel({ x = x, y = y + 0.5, z = z }) == "water"
end

-- Real water, not only a hole below the height of the sea.
function M.water(x, z)
    local y = game.ground(x, z)
    return y ~= nil and game.voxel({ x = x, y = y + 0.5, z = z }) == "water"
end

-- The kind as the land itself has it: also "woods", "foothills", "sea".
function M.exact(x, z)
    return raw(x, z)
end

---------------------------------------------------------------- a new world

-- The names in a layout, in the order they are saved, with their kind of land and how much room they need.
-- home, away: how far from the start (in the land one begins in) or from the first step into that land
-- (every other one), in metres, at least and at most. New ones only at the end.
local LAIR, CITY = { home = { 700, 1700 }, away = { 1800, 4200 } }, { home = { 1000, 2400 }, away = { 1200, 3600 } }
local SITES = {
    { "harrow", "plains", 24, LAIR }, { "bramble", "forest", 24, LAIR }, { "crag", "mountains", 24, LAIR }, { "dune", "desert", 24, LAIR }, { "rime", "tundra", 24, LAIR },
    { "harrowgate", "plains", 62, CITY }, { "rootholm", "forest", 62, CITY }, { "cinderforge", "mountains", 62, CITY }, { "sunspire", "desert", 62, CITY }, { "frostport", "tundra", 62, CITY },
    { "heart", nil, 24, { home = { 2600, 4200 } } },
    { "bull", "volcano", 24, LAIR }, { "lanternfall", "volcano", 62, CITY },
}
local APART = 500 -- metres between any two of them

local function hash(a, b)
    local v = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
    return v - math.floor(v)
end

-- A seed of letters or digits as a number.
local function number_of(text)
    local n = 7
    for i = 1, #text do
        n = (n * 31 + string.byte(text, i)) % 1000003
    end
    return n
end

-- How uneven the ground is around a place, and how low it lies.
local function rough(ground, x, z, r, rest)
    local low, high = math.huge, -math.huge
    for dx = -r, r, r do
        for dz = -r, r, r do
            rest() -- (ground nobody has looked at yet takes a while)
            local y = ground(x + dx + 0.5, z + dz + 0.5) or -20
            low, high = math.min(low, y), math.max(high, y)
        end
    end
    return high - low, low
end

local STEP, WIDE = 400, 45 -- the lands around a start are looked over every 400 m, 18 km each way
local ENOUGH = 45 -- so many of those squares make a land worth the journey: about 7 square kilometres
local LANDS = { "plains", "forest", "mountains", "desert", "tundra", "volcano" }

-- What lies around a place: for each land its squares { x, z, far, inner }, the nearest first, and only
-- the first piece of it one comes to that is large enough. nil when one of the six is missing.
local function survey(sx, sz, rest)
    local kind, side = {}, WIDE * 2 + 1
    for i = -WIDE, WIDE do
        for k = -WIDE, WIDE do
            kind[(i + WIDE) * side + k + WIDE] = raw(sx + i * STEP, sz + k * STEP)
            if k % 3 == 0 then
                rest()
            end
        end
    end
    local function at(i, k)
        return if math.abs(i) <= WIDE and math.abs(k) <= WIDE then kind[(i + WIDE) * side + k + WIDE] else nil
    end
    local found, seen = {}, {}
    -- the nearest first: whole rings of them (sorting eight thousand at once would take a tick too long)
    local rings, order = {}, {}
    for i = -WIDE, WIDE do
        for k = -WIDE, WIDE do
            local r = math.floor(math.sqrt(i * i + k * k))
            rings[r] = rings[r] or {}
            table.insert(rings[r], { i, k })
        end
        rest()
    end
    for r = 0, WIDE * 2 do
        for _, o in rings[r] or {} do
            table.insert(order, o)
        end
        rest()
    end
    for _, o in order do
        local b = at(o[1], o[2])
        local id = o[1] * 1000 + o[2]
        if not b or b == "sea" or BELONGS[b] or found[b] or seen[id] then
            continue
        end
        -- all of this piece
        local list, n = { { o[1], o[2] } }, 1
        seen[id] = true
        while n <= #list do
            local c = list[n]
            n += 1
            if n % 200 == 0 then
                rest()
            end
            for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
                local i, k = c[1] + d[1], c[2] + d[2]
                if at(i, k) == b and not seen[i * 1000 + k] then
                    seen[i * 1000 + k] = true
                    table.insert(list, { i, k })
                end
            end
        end
        rest()
        if #list >= ENOUGH then
            local cells = {}
            local near = {}
            for n, c in list do
                local i, k = c[1], c[2]
                local far = math.sqrt(i * i + k * k)
                local r = math.floor(far * 4)
                near[r] = near[r] or {}
                table.insert(near[r], {
                    x = sx + i * STEP, z = sz + k * STEP, far = far * STEP,
                    inner = at(i + 1, k) == b and at(i - 1, k) == b and at(i, k + 1) == b and at(i, k - 1) == b,
                })
                if n % 200 == 0 then
                    rest()
                end
            end
            for r = 0, WIDE * 8 do
                for _, c in near[r] or {} do
                    table.insert(cells, c)
                end
            end
            rest()
            found[b] = cells
        end
        rest()
    end
    for _, b in LANDS do
        if not found[b] then
            return nil
        end
    end
    return found
end

-- home: is it the land of the start? Then the distances count from there, else from where one steps into it.
local function place_all(want, sx, sz, ground, rest, found)
    local at, taken = { start = { sx, sz } }, {}
    for _, s in SITES do
        local land = s[2] or want
        local home = land == want
        local gate = if home then { x = sx, z = sz } else found[land][1]
        local span = if home then s[4].home else s[4].away
        local best, cost, looks = nil, nil, 0
        for round = 1, 4 do -- (further apart from what was asked with each round, never too close to another)
            local least, most = span[1] / (1 + 0.4 * (round - 1)), span[2] * (1 + 0.5 * (round - 1))
            for n, c in found[land] do
                for try = 0, 1 do
                    -- somewhere in the square, not always on its corner
                    local x = math.floor(c.x + (hash(c.x + try * 7, c.z) - 0.5) * STEP * 0.9)
                    local z = math.floor(c.z + (hash(c.z, c.x + try * 7) - 0.5) * STEP * 0.9)
                    local far = math.sqrt((x - gate.x) ^ 2 + (z - gate.z) ^ 2)
                    if far < least or far > most or not (c.inner or round > 2) or raw(x, z) ~= land then
                        continue
                    end
                    local clear = true
                    for _, t in taken do
                        if math.sqrt((x - t[1]) ^ 2 + (z - t[2]) ^ 2) < APART then
                            clear = false
                            break
                        end
                    end
                    if clear and looks < 36 and hash(x, z) < 0.6 then
                        looks += 1
                        local bumps, deep = rough(ground, x, z, if s[3] > 30 then 40 else 13, rest)
                        local bad = bumps + hash(z, x) * 3 + (if deep < 2 then 40 else 0)
                        if not cost or bad < cost then
                            best, cost = { x, z }, bad
                        end
                    end
                end
                if n % 2 == 0 or looks > 0 then
                    rest()
                end
            end
            if best and cost < 40 then
                break
            end
        end
        if not best then
            return nil
        end
        at[s[1]] = best
        table.insert(taken, best)
    end
    return at
end

local REACH, SPREAD = 70000, 9000 -- worlds begin at most so far out; no two of one player this near each other

-- Find a start for a new world. `ground(x, z)`: the height there; rest(): called often, may wait for the
-- next tick; starts: where the player's other worlds begin. Always the same for the same land and seed,
-- unless another world begins there already.
function M.find(land, seed, ground, rest, starts)
    local want, n = M.BY[land].biome, number_of(land .. seed)
    for k = 1, 6000 do
        local sx = math.floor((hash(n, k) * 2 - 1) * REACH)
        local sz = math.floor((hash(k, n) * 2 - 1) * REACH)
        rest() -- (a place nobody has asked about yet costs about a millisecond)
        local ok = raw(sx, sz) == want
        for _, s in starts or {} do
            ok = ok and math.max(math.abs(s[1] - sx), math.abs(s[2] - sz)) > SPREAD
        end
        for j = 0, if ok then 15 else -1 do -- the same kind of land all around
            rest()
            local a, r = j * math.pi / 4, if j < 8 then 300 else 1100
            ok = ok and raw(sx + math.cos(a) * r, sz + math.sin(a) * r) == want
        end
        if ok then
            local uneven, low = rough(ground, sx, sz, 6, rest)
            local found = low >= 2 and uneven <= 9 and survey(sx, sz, rest)
            local at = found and place_all(want, sx, sz, ground, rest, found)
            if at then
                return at, k
            end
        end
    end
    return M.FIRST, 0
end

-- The same for a start that is known: how M.FIRST below was made.
function M.around(sx, sz, ground, rest)
    local found = survey(sx, sz, rest)
    return found and place_all(M.of(sx, sz), sx, sz, ground, rest, found)
end

-- Which way it is, in words, from one place to another: "2.4 km to the north-east". (North is -z, as on the map.)
local WAYS = { [0] = "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }
function M.way(from_x, from_z, x, z)
    local dx, dz = x - from_x, z - from_z
    local far = math.sqrt(dx * dx + dz * dz)
    local text = if far < 950 then math.max(50, math.round(far / 50) * 50) .. " m" else string.format("%.1f km", far / 1000)
    return text .. " to the " .. WAYS[math.floor(math.atan2(dz, dx) / (math.pi / 4) + 0.5) % 8], far
end

-- The nearest land of a kind from a place: x, z, or nil within 25 km. rest(): as above.
function M.nearest(kind, x, z, rest)
    for r = 250, 25000, 250 do
        local n = math.min(72, math.ceil(r * math.pi * 2 / 400))
        for k = 0, n - 1 do
            local a = k / n * math.pi * 2
            local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
            if raw(px, pz) == kind then
                return px, pz
            end
        end
        rest()
    end
    return nil
end

-- The land of the first world, of the shared one and of the play tests.
M.FIRST = {
    start = { 36, 18 }, harrow = { 331, -715 }, bramble = { 6740, -2396 }, crag = { 1669, 6772 }, dune = { -7283, -1190 },
    rime = { 7771, 815 }, harrowgate = { 1384, -517 }, rootholm = { 5894, -2284 }, cinderforge = { 2664, 5938 }, sunspire = { -7326, -2445 },
    frostport = { 7514, -1155 }, heart = { -1880, -2685 }, bull = { -7045, 9278 }, lanternfall = { -10018, 6468 },
}

local ORDER = { "start" }
for _, s in SITES do
    table.insert(ORDER, s[1])
end

function M.write(at)
    local out = {}
    for _, k in ORDER do
        table.insert(out, at[k][1] .. "," .. at[k][2])
    end
    return table.concat(out, " ")
end

function M.read(text)
    local at, i = {}, 0
    for x, z in string.gmatch(text, "(%-?%d+),(%-?%d+)") do
        i += 1
        if ORDER[i] then
            at[ORDER[i]] = { tonumber(x), tonumber(z) }
        end
    end
    return if i >= #ORDER then at else nil
end

return M
