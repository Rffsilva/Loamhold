-- What stands about in each land besides its city: ruins, camps, wells. Big
-- models (sites.luau) are laid here, and taken away again without a trace.
-- world: none
--
-- The land is cut into pieces of CELL metres. What stands in a piece (nothing, in about half
-- of them) is always the same, worked out from its place alone: nothing of it is saved. What
-- players change there is put back over it (land.again). A place with `band` has its dead,
-- who come when somebody is near; one with `chest` keeps something for each player once.

local kit = require("kit/core")
local combat = require("combat")
local danger = require("danger")
local land = require("land")
local lands = require("lands")
local fields = require("fields")
local nodes = require("nodes")
local warbands = require("warbands")
local SITES = require("sites")
local M = {}
M.SITES = SITES

local CELL = 92
local WHOLE, OUTER = 9, 6 -- the most that keep a place together: at its middle, and in each band round it
local LAY, WAKE = 170, 62 -- metres from a player: the place is laid, its dead come
M.on = false

-- biome -> what may stand in a piece: share (of all pieces), sites (one of them), name (on the
-- map once seen; none: not shown), chest = { x, y, z in the site }, loot, guard, band = { people, how many
-- when the land is calm (danger.luau: guards), x, z; without them: beside the chest }. **Nothing with a chest
-- goes without a band** (Ricardo, 2026-12-31).
M.LANDS = {
    plains = {
        ground = "meadow",
        { share = 0.08, sites = { "r_villa" }, name = "Lost villa", chest = { 4, 0, 20 }, loot = "house", band = { "rome", 4 }, around = { "r_cypress", 5 } },
        { share = 0.05, sites = { "r_villa" }, name = "Lost villa", chest = { 24, 0, 21 }, loot = "house", band = { "rome", 6, 14, -8 }, around = { "r_cypress", 6 } },
        { share = 0.08, sites = { "r_well" }, around = { "r_olive", 2 } },
        { share = 0.07, sites = { "r_shrine" }, name = "Shrine", chest = { 6, 0.5, 3 }, loot = "gift", band = { "rome", 3 }, around = { "r_cypress", 4 } },
        { share = 0.06, sites = { "r_aqueduct1", "r_aqueduct2", "r_aqueduct3" }, name = "Aqueduct" },
        { share = 0.06, sites = { "r_camp" }, name = "Camp of the dead", chest = { 18, 0, 7 }, loot = "camp", band = { "rome", 11, 11, 11 }, guard = true },
        -- marble to mine, concrete to take: a statue, a quarry, the great buildings
        { share = 0.05, sites = { "r_monument" }, name = "Statue" },
        { share = 0.07, sites = { "r_quarry" }, name = "Marble quarry", pits = { { 2, -1, 2, 18, 0, 16 }, { 4, -2, 4, 16, -1, 14 }, { 7, -3, 6, 14, -2, 12 } } },
        { share = 0.05, sites = { "r_temple" }, name = "Temple", chest = { 5, 2, 21 }, loot = "gift", band = { "rome", 9, 9, -3 }, guard = true, around = { "r_cypress", 4 } },
        { share = 0.04, sites = { "r_triumph" }, name = "Triumphal arch", band = { "rome", 4, 7, -5 } },
        { share = 0.07, band = { "rome", 4, 0, 0 } }, -- a patrol on its way
        { share = 0.06, sites = { "r_olive", "r_cypress" }, around = { "r_olive", 3 } },
    },
    volcano = {
        ground = "ash",
        { share = 0.06, sites = { "v_teahouse" }, name = "Tea house", chest = { 2, 0, 5 }, loot = "tea", band = { "court", 3 } },
        { share = 0.05, band = { "court", 3, 0, 0 } }, -- two monks and a fire demon on their way
    },
    forest = {
        ground = "grass", bumps = 5, tries = 7,
        { share = 0.08, sites = { "k_henge" }, name = "Stone ring", chest = { 8, 1.1, 8 }, loot = "gift", band = { "druids", 5 } },
        { share = 0.07, sites = { "k_dolmen" }, name = "Old grave", chest = { 4, 0, 4 }, loot = "gift", band = { "celt", 5, 4, -9 } },
        { share = 0.09, sites = { "k_hamlet" }, name = "Round houses", chest = { 7, 0, 14 }, loot = "hut", band = { "celt", 6, 12, 7 } },
        { share = 0.09, sites = { "k_camp" }, name = "Camp of the clans", chest = { 11, 0, 17 }, loot = "clans", band = { "celt", 11, 11, 9 }, guard = true },
        { share = 0.06, sites = { "k_log" } },
        { share = 0.06, sites = { "k_stone" } },
        { share = 0.06, sites = { "k_spring" }, name = "Holy spring" },
        { share = 0.05, sites = { "k_idol_site" }, name = "Wooden god" },
        { share = 0.12, sites = { "k_oak" } },
        { share = 0.12, band = { "celt", 5, 0, 0 } }, -- nothing to see there. That is the point.
    },
    mountains = {
        ground = "grass", bumps = 7, tries = 7,
        { share = 0.09, sites = { "i_terraces" }, name = "Terraces", band = { "inca", 4, 12, 0 } },
        { share = 0.08, sites = { "i_tambo" }, name = "Messengers' house", chest = { 5, 0, 11 }, loot = "tambo", band = { "inca", 5, 11, 4 } },
        { share = 0.1, sites = { "i_camp" }, name = "Camp of the sun", chest = { 12, 0, 20 }, loot = "sun", band = { "inca", 11, 11, 6 }, guard = true },
        { share = 0.09, sites = { "i_watch" }, name = "Watchtowers", band = { "inca", 5, 13, 6 }, guard = true },
        { share = 0.06, sites = { "i_hitching" }, name = "Post of the sun", chest = { 5, 2, 2 }, loot = "gift", band = { "inca", 3 } },
        { share = 0.06, sites = { "i_kings" }, name = "Kings of old" },
        { share = 0.06, sites = { "i_fall" }, name = "Waterfall" },
        { share = 0.06, sites = { "i_mine" }, name = "Old mine" },
        { share = 0.05, sites = { "i_huaca" }, name = "Holy stone" },
        { share = 0.08, sites = { "i_cairn" } },
        { share = 0.1, band = { "inca", 4, 0, 0 } }, -- up on some rock
    },
    desert = {
        ground = "sand", bumps = 7, tries = 7,
        { share = 0.08, sites = { "e_temple" }, name = "Temple of the jackal", chest = { 11, 0, 23 }, loot = "tomb", band = { "egypt", 9, 12, 14 }, guard = true },
        { share = 0.09, sites = { "e_mastaba" }, name = "Tomb of a lord", chest = { 4, 0, 8 }, loot = "tomb", band = { "egypt", 5, 9, 0 } },
        { share = 0.07, sites = { "e_pyramid" }, name = "Small pyramid", chest = { 9, 0, 2 }, loot = "gift", band = { "egypt", 5, 10, -3 } },
        { share = 0.08, sites = { "e_embalmers" }, name = "Embalmers' tents", chest = { 5, 0, 13 }, loot = "salted", band = { "egypt", 9, 11, 7 }, guard = true },
        { share = 0.12, sites = { "e_oasis" }, name = "Oasis", pits = { { 2, -1, 3, 14, 0, 13 } } },
        { share = 0.07, sites = { "e_saltpan" }, name = "Salt lake" },
        { share = 0.05, sites = { "e_obelisk" }, name = "Obelisks" },
        { share = 0.05, sites = { "e_colossi" }, name = "Kings of stone" },
        { share = 0.05, sites = { "e_boat" }, name = "Boat of the sun" },
        { share = 0.04, sites = { "e_pillar" }, name = "Lone pillar" },
        { share = 0.04, sites = { "e_cart" }, name = "Broken cart" },
        { share = 0.08, band = { "egypt", 5, 0, 0 } },
    },
    tundra = {
        ground = "snow", bumps = 6, tries = 6,
        { share = 0.09, sites = { "n_hall" }, name = "Hall of a jarl", chest = { 24, 0, 8 }, loot = "jarl", band = { "norse", 9, 14, 1 }, guard = true },
        { share = 0.06, sites = { "n_stave" }, name = "House of the old gods", chest = { 5, 0, 13 }, loot = "gift", band = { "norse", 5, 9, 0 } },
        { share = 0.08, sites = { "n_yard" }, name = "Shipyard", chest = { 7, 0, 13 }, loot = "ships", band = { "norse", 6, 13, 1 } },
        { share = 0.10, sites = { "n_tents" }, name = "Camp of a crew", chest = { 13, 0, 9 }, loot = "ships", band = { "norse", 8, 9, 1 } },
        { share = 0.07, sites = { "n_cutting" }, name = "Peat cutting" },
        { share = 0.06, sites = { "n_catch" }, name = "Fishers' racks", chest = { 13, 0, 5 }, loot = "ships", band = { "norse", 4 } },
        { share = 0.05, sites = { "n_stones" }, name = "Ship of stones" },
        { share = 0.05, sites = { "n_whale" }, name = "Bones of a whale" },
        { share = 0.06, sites = { "n_rows" }, name = "Rune stones" },
        { share = 0.05, sites = { "n_house" }, name = "Snowed-in house", chest = { 14, 0, 6 }, loot = "jarl", band = { "norse", 3 } },
        { share = 0.03, sites = { "n_fishing" }, name = "Fishing hole" },
        { share = 0.03, sites = { "n_melt" }, name = "Stone where no snow lies" },
        { share = 0.10, band = { "norse", 5, 0, 0 } },
    },
}

-- What a chest may hold: { item, at least, at most, how often }.
M.LOOT = {
    house = { { "bread", 1, 3, 1 }, { "gold", 2, 6, 1 }, { "olives", 2, 5, 0.6 }, { "olive_oil", 1, 2, 0.4 }, { "flax", 2, 5, 0.6 }, { "ingot", 1, 3, 0.5 }, { "tonic", 1, 1, 0.35 }, { "lantern", 1, 2, 0.4 } },
    hut = { { "bread", 1, 3, 1 }, { "rope", 2, 5, 1 }, { "vervain", 1, 3, 0.7 }, { "vervain_seeds", 1, 3, 0.6 }, { "gold", 1, 4, 0.8 }, { "hide", 2, 4, 0.6 }, { "healing_draught", 1, 1, 0.35 } },
    clans = { { "arrow", 8, 16, 1 }, { "rope", 4, 8, 1 }, { "amber", 3, 6, 0.9 }, { "healing_draught", 1, 2, 0.6 }, { "gold", 3, 7, 1 }, { "ingot", 1, 4, 0.7 }, { "starstone", 1, 1, 0.3 } },
    tambo = { { "nuts", 4, 10, 1 }, { "bread", 1, 3, 0.6 }, { "qompi", 1, 3, 0.8 }, { "rope", 1, 3, 0.6 }, { "gold", 1, 4, 0.8 }, { "tonic", 1, 1, 0.35 } },
    sun = { { "arrow", 8, 16, 1 }, { "qompi", 3, 6, 1 }, { "silver", 2, 5, 0.9 }, { "nuts", 4, 8, 0.8 }, { "gold", 3, 7, 1 }, { "copper", 2, 6, 0.7 }, { "starstone", 1, 1, 0.3 } },
    tomb = { { "papyrus", 3, 7, 1 }, { "papyrus_map", 1, 1, 0.6 }, { "gold", 3, 8, 1 }, { "salt", 2, 5, 0.6 }, { "cloth", 2, 5, 0.7 }, { "crystal", 1, 2, 0.4 }, { "starstone", 1, 1, 0.3 } },
    salted = { { "salt", 3, 8, 1 }, { "papyrus", 2, 5, 1 }, { "cloth", 3, 6, 0.8 }, { "dates", 3, 6, 0.8 }, { "gold", 1, 4, 0.8 }, { "tonic", 1, 1, 0.4 } },
    jarl = { { "beer", 1, 3, 1 }, { "gold", 3, 8, 1 }, { "sailcloth", 2, 5, 0.8 }, { "ingot", 2, 5, 0.8 }, { "barley", 3, 6, 0.8 }, { "hide", 2, 4, 0.6 }, { "starstone", 1, 1, 0.3 } },
    ships = { { "sailcloth", 3, 6, 1 }, { "smoked_fish", 2, 5, 0.9 }, { "barley", 2, 6, 0.8 }, { "peat", 3, 8, 0.7 }, { "rope", 2, 4, 0.5 }, { "gold", 1, 4, 0.8 }, { "tonic", 1, 1, 0.35 } },
    gift = { { "gold", 3, 7, 1 }, { "tonic", 1, 2, 0.7 }, { "glowshard", 1, 3, 0.6 } },
    tea = { { "tea_leaves", 3, 6, 1 }, { "rock_tea", 1, 2, 0.8 }, { "tea_seeds", 1, 3, 0.6 }, { "gold", 2, 5, 0.7 }, { "sulfur", 1, 3, 0.5 } },
    camp = { { "arrow", 8, 16, 1 }, { "ingot", 2, 5, 1 }, { "gold", 4, 9, 1 }, { "bread", 2, 4, 0.8 }, { "tonic", 1, 2, 0.6 }, { "starstone", 1, 1, 0.3 } },
}

-- cleared(p, by): nobody keeps this place any more, until the next day;
-- free(x, z): may a place stand here? (lairs, cities, towns, the start); chest(x, y, z, turn, key, loot): puts one.
local host = {}
function M.setup(h)
    host = h
end

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end
M.hash = hash

---------------------------------------------------------------- laying a site

-- From a place in a site (metres) to the world. A site turned by t quarters keeps its middle.
local function out(p, x, z)
    local dx, dz = x - p.w / 2, z - p.d / 2
    if p.turn == 1 then
        dx, dz = -dz, dx
    elseif p.turn == 2 then
        dx, dz = -dx, -dz
    elseif p.turn == 3 then
        dx, dz = dz, -dx
    end
    return p.x + dx, p.z + dz
end
M.out = out

-- The corners in the world: x0, z0, x1, z1.
local function bounds(p, more)
    local w, d = p.w, p.d
    if p.turn % 2 == 1 then
        w, d = d, w
    end
    return math.floor(p.x - w / 2 - more), math.floor(p.z - d / 2 - more), math.ceil(p.x + w / 2 + more), math.ceil(p.z + d / 2 + more)
end
M.bounds = bounds

-- A record for a site with its middle at x, z on the ground y. Whole metres stay whole.
function M.site(name, x, y, z, turn)
    local s = SITES[name]
    local p = { site = name, w = s[1], d = s[2], y = y, turn = turn or 0 }
    local w, d = p.w, p.d
    if p.turn % 2 == 1 then
        w, d = d, w
    end
    p.x = math.floor(x) + (w % 2) / 2
    p.z = math.floor(z) + (d % 2) / 2
    return p
end

-- bare: the ground is not made level for it.
function M.lay(p, bare)
    local s = SITES[p.site]
    if not bare then
        local x0, z0, x1, z1 = bounds(p, 1)
        land.box({ x = x0, y = p.y, z = z0 }, { x = x1, y = p.y + s.tall - s.deep + 2, z = z1 }, nil)
        if lands.of(p.x, p.z) == "forest" then -- no tree is left standing over it
            land.box({ x = x0, y = p.y, z = z0 }, { x = x1, y = p.y + 15, z = z1 }, nil)
        end
    end
    for _, q in p.kind and p.kind.pits or {} do -- what is dug out of the ground there
        local ax, az = out(p, q[1], q[3])
        local bx, bz = out(p, q[4], q[6])
        land.box({ x = math.min(ax, bx), y = p.y + q[2], z = math.min(az, bz) }, { x = math.max(ax, bx), y = p.y + q[5], z = math.max(az, bz) }, nil)
    end
    for _, m in s do
        if type(m) == "table" then
            local x, z = out(p, m[2], m[4])
            land.stamp(m[1], { x = x, y = p.y - s.deep + m[3], z = z }, p.turn * 90)
        end
    end
    local x0, z0, x1, z1 = bounds(p, 1)
    fields.forget(x0, z0, x1, z1)
    land.after_edits(function()
        land.again(x0, z0, x1, z1)
    end)
    p.laid = true
end

-- The ground as if nothing had ever stood there.
function M.erase(p, ground, soil)
    local s = SITES[p.site]
    local x0, z0, x1, z1 = bounds(p, 0)
    land.box({ x = x0, y = p.y, z = z0 }, { x = x1, y = p.y + s.tall - s.deep + 1, z = z1 }, nil)
    land.box({ x = x0, y = p.y - s.deep - 1, z = z0 }, { x = x1, y = p.y - 1, z = z1 }, soil or "dirt")
    land.box({ x = x0, y = p.y - 1, z = z0 }, { x = x1, y = p.y, z = z1 }, ground)
    fields.forget(x0, z0, x1, z1)
    p.laid = false
end

-- How level the land is round a middle: the height in the middle of all looked at, and how far they lie apart.
function M.level(x, z, w, d, breathe)
    local ys = {}
    local nx, nz = math.clamp(math.ceil(w / 7), 1, 6), math.clamp(math.ceil(d / 7), 1, 6)
    for i = 0, nx do
        for k = 0, nz do
            local px, pz = math.floor(x - w / 2 + w * i / nx) + 0.5, math.floor(z - d / 2 + d * k / nz) + 0.5
            local y = nodes.ground(px, pz)
            if not y or lands.wet(px, pz, y) then
                return nil
            end
            table.insert(ys, y)
            if breathe then
                breathe()
            end
        end
    end
    table.sort(ys)
    local bumps = ys[#ys] - ys[1] -- on a slope a place is cut into the hill rather than left hanging
    return ys[math.ceil(#ys * (if bumps > 3 then 0.3 else 0.5))], bumps, ys[1]
end

---------------------------------------------------------------- what stands where

local plans = {} -- "cx,cz" -> false, or the place
M.plans = plans
M.blocked = {} -- { x0, z0, x1, z1 }: kept free of places (dungeon.luau)

local function in_blocked(x0, z0, x1, z1)
    for _, b in M.blocked do
        if x1 > b[1] and z1 > b[2] and x0 < b[3] and z0 < b[4] then
            return true
        end
    end
    return false
end
M.in_blocked = in_blocked

local function plan(cx, cz)
    local mx, mz = (cx + 0.5) * CELL, (cz + 0.5) * CELL
    local of = M.LANDS[lands.of(mx, mz) or ""]
    if not of then
        return false
    end
    local roll, kind = hash(cx, cz, 51), nil
    for _, k in of do
        if type(k) == "table" then
            roll -= k.share
            if roll < 0 then
                kind = k
                break
            end
        end
    end
    if not kind then
        return false
    end
    local site = kind.sites and kind.sites[math.floor(hash(cx, cz, 52) * #kind.sites) + 1]
    local turn = math.floor(hash(cx, cz, 53) * 4)
    local s = if site then SITES[site] else { 6, 6 }
    local room = math.max(0, CELL / 2 - math.max(s[1], s[2]) / 2 - 9)
    for try = 0, of.tries or 3 do
        local x, z = mx + (hash(cx, cz, 54 + try) * 2 - 1) * room, mz + (hash(cx, cz, 64 + try) * 2 - 1) * room
        local p = if site then M.site(site, x, 0, z, turn) else { x = math.floor(x), z = math.floor(z), w = 6, d = 6, turn = 0 }
        local x0, z0, x1, z1 = bounds(p, 2)
        local ok = lands.of(x, z) == lands.of(mx, mz) and not in_blocked(x0, z0, x1, z1)
        for _, c in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 }, { x, z } } do
            ok = ok and host.free(c[1], c[2])
        end
        if ok then
            local y, bumps, low = M.level(x, z, p.w, p.d)
            if y and low >= 1 and bumps <= (if s.deep then of.bumps or math.min(s.deep, 3) else 9) then
                p.y, p.kind, p.of, p.key = y, kind, of, "p" .. cx .. "," .. cz
                return p
            end
        end
    end
    return false
end

local function at_cell(cx, cz)
    local key = cx .. "," .. cz
    local p = plans[key]
    if p == nil then
        p = plan(cx, cz)
        plans[key] = p
    end
    return p
end

-- Does a place stand here (or `more` metres off)? Fields and what one gathers keep away.
function M.covers(x, z, more)
    if in_blocked(x, z, x, z) then
        for _, b in M.blocked do
            for _, p in b.sites or {} do
                local x0, z0, x1, z1 = bounds(p, more or 1)
                if x >= x0 and z >= z0 and x < x1 and z < z1 then
                    return p
                end
            end
        end
    end
    local p = at_cell(math.floor(x / CELL), math.floor(z / CELL))
    if p and p.site then
        local x0, z0, x1, z1 = bounds(p, more or 1)
        if x >= x0 and z >= z0 and x < x1 and z < z1 then
            return p
        end
    end
    return nil
end

-- Does one of the deep's ways in stand here? It moves on one day, and takes all built on it along.
function M.of_doors(x, z)
    for _, b in M.blocked do
        for _, p in b.sites or {} do
            local x0, z0, x1, z1 = bounds(p, 0)
            if x >= x0 and z >= z0 and x < x1 and z < z1 then
                return true
            end
        end
    end
    return false
end

local function furnish(p)
    local kind = p.kind
    if p.site then
        M.lay(p)
        p.laid = true
    end
    if kind.around then
        for i = 1, kind.around[2] do
            local a = (i + hash(p.x, p.z, 70 + i) * 0.6) / kind.around[2] * math.pi * 2
            local r = math.max(p.w, p.d) * 0.5 + 5 + hash(p.x, p.z, 80 + i) * 4
            local x, z = p.x + math.cos(a) * r, p.z + math.sin(a) * r
            local y = host.ground(math.floor(x) + 0.5, math.floor(z) + 0.5)
            if y and y >= 1 and host.free(x, z) then
                local t = M.site(kind.around[1], x, y, z, 0)
                M.lay(t, true)
            end
        end
    end
    if kind.chest then
        local x, z = out(p, kind.chest[1] + 0.5, kind.chest[3] + 0.5)
        host.chest(math.floor(x), p.y + math.floor(kind.chest[2]), math.floor(z), p.turn, p.key, kind.loot)
    end
end

---------------------------------------------------------------- who keeps a place

-- Room for a body beside something in a site (a chest): within a few metres of it, on its floor.
local function beside(p, sx, sy, sz)
    local x, z = out(p, sx + 0.5, sz + 0.5)
    local y = p.y + math.floor(sy)
    for r = 2, 5 do
        for a = 0, 7 do
            local at = { x = math.floor(x + math.cos(a * 0.785) * r) + 0.5, y = y + 0.05, z = math.floor(z + math.sin(a * 0.785) * r) + 0.5 }
            local floor = game.raycast({ x = at.x, y = y + 1.2, z = at.z }, { x = 0, y = -1, z = 0 }, 2.5)
            if floor and floor.point.y < y + 0.6 then
                at.y = floor.point.y
                if combat.room({ x = at.x, y = at.y + 0.1, z = at.z }) and not game.raycast({ x = x, y = y + 1.4, z = z }, { x = at.x - x, y = 0, z = at.z - z }, r) then
                    return at
                end
            end
        end
    end
    return nil
end

-- How many keep a place now: more, the more dangerous the land. In bands of at most nine, the
-- first at the place itself, the others round it.
local function bands_of(p, n)
    n = math.floor(n * danger.at(p).guards + 0.5)
    local list = { math.min(n, WHOLE) }
    n -= list[1]
    while n > 1 do
        local k = math.min(n, OUTER)
        k = if n - k == 1 then k - 1 else k -- (nobody stands there alone)
        table.insert(list, k)
        n -= k
    end
    return list
end

-- Once a day: beaten, they are gone until the next.
-- p.keep: { people, how many (when calm), x, y, z }, or a place's kind says it.
local function wake(p)
    local at, people, n, guard = nil, nil, nil, true
    if p.keep then
        people, n, at = p.keep[1], p.keep[2], { x = p.keep[3], y = p.keep[4], z = p.keep[5] }
    else
        local b, c = p.kind.band, p.kind.chest
        people, n, guard = b[1], b[2], p.kind.guard
        if b[3] == nil and c then
            at, guard = beside(p, c[1], c[2], c[3]), true
        end
        if not at then
            local x, z = p.x, p.z
            if p.site and b[3] then
                x, z = out(p, b[3], b[4])
            elseif p.site then -- (no room beside its chest: before it)
                x, z = out(p, p.w / 2, -3)
            end
            at = { x = x, y = if p.site then p.y else nodes.ground(x, z) or p.y, z = z }
        end
    end
    local list = bands_of(p, n)
    p.band, p.down = {}, p.down or {}
    local heads = 0
    for _, k in list do
        heads += k
    end
    local far = math.max(p.w or 8, p.d or 8) / 2 + 8
    for i, k in list do
        if p.down[i] == host.day() then
            continue
        end
        local pos = at
        if i > 1 then
            local a = (i / math.max(1, #list - 1) + hash(p.x, p.z, 91)) * math.pi * 2
            local x, z = p.x + math.cos(a) * far, p.z + math.sin(a) * far
            local y = nodes.ground(x, z)
            if not y or lands.wet(x, z, y) or math.abs(y - p.y) > 9 or not host.free(x, z) then
                p.down[i] = host.day() -- (water, a cliff: nobody stands there)
                continue
            end
            pos = { x = x, y = y, z = z }
        end
        p.band[i] = warbands.band(people, pos, {
            count = k, guard = guard and i == 1, yaw = hash(p.x, p.z, 90 + i) * 360,
            gone = function()
                p.band[i] = nil
            end,
            beaten = function(by)
                p.band[i], p.down[i] = nil, host.day()
                for j in list do
                    if p.down[j] ~= host.day() then
                        return
                    end
                end
                danger.won(p, heads)
                host.cleared(p, by)
            end,
        })
    end
    if next(p.band) == nil then
        p.band = nil
    end
end

-- May they come now? Somebody is near, but not so near as to see them come out of nothing. Whoever is
-- there all of a sudden (joined beside the chest, came through the air) has CLOSE seconds.
local CLOSE = 4
local function call_for(p, d)
    if p.band and next(p.band) == nil then
        p.band = nil
    end
    if p.band or d >= WAKE or host.calm() then
        return
    elseif d <= 24 then
        p.close = p.close or game.time() + CLOSE
        if game.time() < p.close then
            return
        end
    end
    p.close = nil
    local list = bands_of(p, if p.keep then p.keep[2] else p.kind.band[2])
    for i in list do
        if not p.down or p.down[i] ~= host.day() then
            wake(p)
            return
        end
    end
end

-- A place somebody else built is kept, too (the old ruins, the pagodas). people: nil for the land's own.
local posts = {}
function M.post(name, pos, n, people)
    table.insert(posts, { name = name, x = pos.x, y = pos.y, z = pos.z, w = 12, d = 12, turn = 0, keep = { people or danger.PEOPLE[lands.of(pos.x, pos.z) or "plains"] or "rome", n, pos.x, pos.y, pos.z } })
end

game.every(0.5, function()
    if not M.on or land.waiting() > 60 then
        return
    end
    local worked = false
    for _, q in kit.players() do
        for _, p in posts do
            call_for(p, math.sqrt((p.x - q.pos.x) ^ 2 + (p.z - q.pos.z) ^ 2))
        end
        local cx, cz = math.floor(q.pos.x / CELL), math.floor(q.pos.z / CELL)
        for r = 0, 2 do
            for dx = -r, r do
                for dz = -r, r do
                    if math.max(math.abs(dx), math.abs(dz)) == r and not worked then
                        local fresh = plans[(cx + dx) .. "," .. (cz + dz)] == nil
                        local p = at_cell(cx + dx, cz + dz)
                        worked = fresh
                        if p then
                            local d = math.sqrt((p.x - q.pos.x) ^ 2 + (p.z - q.pos.z) ^ 2)
                            if not p.done and d < LAY then
                                p.done = true
                                furnish(p)
                                worked = true
                            elseif p.done and p.kind.band then
                                call_for(p, d)
                            end
                            p.found = p.found or d < 40
                        end
                    end
                end
            end
        end
    end
end)

function M.clear()
    M.on = false
    table.clear(plans)
    table.clear(posts)
    table.clear(M.blocked)
end

return M
