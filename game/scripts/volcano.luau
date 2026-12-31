-- What makes the volcano land more than dark ground: pools and streams of
-- lava, pagodas on lava rock with a chest at the top, stone lions that wake
-- and spit fire, and the Monkey King, who has something to say about it all.
-- world: none
--
-- This is the land where you mind your feet: the lava lies a step down, so
-- that whoever is pushed or slips falls in, and the ways across are narrow.
-- Lava is ordinary ground (the material "lava"), laid near players as they
-- come: always in the same places, so nothing about it is saved. It burns
-- whoever stands on it. Emberpaw and the palm-leaf fan keep one cool.

local lands = require("lands")
local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local saves = require("saves")
local flair = require("flair")
local land = require("land")
local city = require("city")
local bosses = require("bosses")
local flames = require("flames")
local dungeon = require("dungeon")
local places = require("places")

local M = {}
local host = {} -- ground(x, z), free(x, z): nothing stands there, playing(p), heat(p): what is left of the harm, 0 to 1, note, give: set by main

local CELL = 26 -- one pool at most in each square of this many metres
local SEES = 5 -- squares around a player that are looked at
local BURN, EVERY = 14, 0.5 -- what lava does to whoever is in it, and how often

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + (c or 0) * 37.719) * 43758.5453
    return v - math.floor(v)
end

---------------------------------------------------------------- lava

local laid = {} -- squares done (for as long as the game runs: the ground itself stays changed)
local pools = {} -- middles of pools, for smoke and sound

-- (to: up to this z, else one cell)
local function lava_at(x, y, z, to)
    to = to or z + 1
    land.box({ x = x, y = y - 1, z = z }, { x = x + 1, y = y, z = to }, nil)
    land.box({ x = x, y = y - 2, z = z }, { x = x + 1, y = y - 1, z = to }, "lava")
end

-- One cell of open ground: its height, or nothing if it is not ours to change.
local function open(x, z)
    if lands.of(x + 0.5, z + 0.5) ~= "volcano" or not host.free(x, z) then
        return nil
    end
    local y = game.ground(x + 0.5, z + 0.5)
    if not y or y < 1 then
        return nil
    end
    y = math.round(y)
    local under = game.voxel({ x = x + 0.5, y = y - 0.5, z = z + 0.5 })
    if under ~= "ash" and under ~= "basalt" then
        return nil -- a tree, a wall, something somebody built
    end
    if land.changed(x, y, z) or land.changed(x, y - 1, z) then
        return nil
    end
    return y
end

local function pool(ci, ck)
    local x0 = ci * CELL + 5 + math.floor(hash(ci, ck, 2) * (CELL - 10))
    local z0 = ck * CELL + 5 + math.floor(hash(ci, ck, 3) * (CELL - 10))
    local y0 = open(x0, z0)
    if not y0 then
        return
    end
    -- a pool, or a lake with one narrow winding way across
    local lake = hash(ci, ck, 8) < 0.45
    local r = if lake then 6 + hash(ci, ck, 4) * 4 else 1.8 + hash(ci, ck, 4) * 2.4
    local a = hash(ci, ck, 9) * math.pi
    local ax, az = math.cos(a), math.sin(a)
    local n, wide = 0, math.ceil(r) + 1
    for dx = -wide, wide do
        local from, high = nil, nil -- cells of one height in a row are laid at once: there are thousands of them
        for dz = -wide, wide + 1 do
            local d = math.sqrt(dx * dx + dz * dz)
            local way = lake and math.abs(dx * az - dz * ax + math.sin((dx * ax + dz * az) * 0.55) * 1.8) < 1.05
            local lay = nil
            if dz <= wide and not way and d <= r + (hash(x0 + dx, z0 + dz, 5) - 0.5) * 1.2 then
                local y = open(x0 + dx, z0 + dz)
                if y and math.abs(y - y0) <= 2 then
                    lay = y
                    n += 1
                end
            end
            if from and lay ~= high then
                lava_at(x0 + dx, high, z0 + from, z0 + dz)
                from = nil
            end
            if lay and not from then
                from, high = dz, lay
            end
        end
    end
    if n < 4 then
        return
    end
    pools[ci .. "," .. ck] = { x = x0 + 0.5, y = y0, z = z0 + 0.5 }
    -- some run over: down the hill, always to the lowest place beside
    if not lake and hash(ci, ck, 6) < 0.6 then
        local x, z, y, from = x0, z0, y0, nil
        for _ = 1, 26 do
            local bx, bz, by
            for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
                if not (from and from[1] == -d[1] and from[2] == -d[2]) then
                    local h = open(x + d[1], z + d[2])
                    if not h then -- (lava laid already counts as ground here)
                        local g = game.ground(x + d[1] + 0.5, z + d[2] + 0.5)
                        h = if g and g > 1 and math.abs(x + d[1] - x0) + math.abs(z + d[2] - z0) < 7 then math.round(g) + 1 else nil
                    end
                    if h and (not by or h + hash(x + d[1], z + d[2], 7) * 0.5 < by) then
                        bx, bz, by = d[1], d[2], h + hash(x + d[1], z + d[2], 7) * 0.5
                    end
                end
            end
            if not by or by > y + 1.4 then
                break
            end
            x, z, y, from = x + bx, z + bz, math.floor(by), { bx, bz }
            for w = 0, 1 do
                local wx, wz = x + (if bz ~= 0 then w else 0), z + (if bx ~= 0 then w else 0)
                local h = open(wx, wz)
                if h and math.abs(h - y) <= 1 then
                    lava_at(wx, h, wz)
                end
            end
        end
    end
end

game.every(0.4, function()
    if not M.on then
        return
    end
    local done = 0
    for _, q in kit.players() do
        if not host.playing(q.id) then
            continue
        end
        local ci, ck = math.floor(q.pos.x / CELL), math.floor(q.pos.z / CELL)
        for ring = 0, SEES do
            for di = -ring, ring do
                for dk = -ring, ring do
                    if math.max(math.abs(di), math.abs(dk)) == ring then
                        local key = (ci + di) .. "," .. (ck + dk)
                        if not laid[key] and dungeon.settled("volcano", (ci + di + 0.5) * CELL, (ck + dk + 0.5) * CELL) then
                            laid[key] = true
                            if hash(ci + di, ck + dk, 1) < 0.55 and lands.of((ci + di + 0.5) * CELL, (ck + dk + 0.5) * CELL) == "volcano" then
                                pool(ci + di, ck + dk)
                                done += 1
                                if done >= 2 or game.time_left() < 15 then
                                    return
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)

local told = {} -- player -> when they were last told about lava
game.every(EVERY, function()
    if not M.on then
        return
    end
    for _, q in kit.players() do
        if not host.playing(q.id) or health.is_dead(q.id) then
            continue
        end
        local on = false
        for _, s in { { 0, 0 }, { 0.25, 0.25 }, { -0.25, -0.25 }, { 0.25, -0.25 }, { -0.25, 0.25 } } do
            on = on or game.voxel({ x = q.pos.x + s[1], y = q.pos.y - 0.12, z = q.pos.z + s[2] }) == "lava"
        end
        local heat = if on then host.heat(q.id) else 0
        if heat > 0 then
            game.damage(q.id, BURN * heat)
            game.effect("fire_hit", { x = q.pos.x, y = q.pos.y + 0.3, z = q.pos.z })
            sound.at("fire_hit", q.pos, 0.15)
            if game.time() > (told[q.id] or 0) then
                told[q.id] = game.time() + 60
                host.note(q.id, "Lava burns: get off it.", 3)
            end
        end
    end
end)

-- Sparks over the pools near someone.
game.every(1.3, function()
    if not M.on then
        return
    end
    for _, q in kit.players() do
        local ci, ck = math.floor(q.pos.x / CELL), math.floor(q.pos.z / CELL)
        local at = pools[(ci + game.random(-1, 1)) .. "," .. (ck + game.random(-1, 1))]
        if at then
            game.effect("fire_hit", { x = at.x + game.random() * 2 - 1, y = at.y + 0.2, z = at.z + game.random() * 2 - 1 })
        end
    end
end)

---------------------------------------------------------------- shrines
-- A small roof by the way with a cloth in it that is washed in fire, for whoever comes to take it.
-- One at most in each square of WAY metres, always in the same place. Taken is taken: the land
-- remembers the cloth's own cell, and the rest is put up again around it.

local WAY = 110
local shrined = {}
M.shrines = {} -- { pos }

local SHRINE = { -- across, up, forward (it opens to the front), what
    { 0, 0, -1, "city_blocks" }, { 0, 0, 0, "city_blocks" }, { 0, 1, -1, "city_plaster" }, { 0, 2, -1, "city_plaster" },
}
for a = -2, 2 do
    for f = -2, 1 do
        table.insert(SHRINE, { a, 3, f, "jade_tile" })
        if math.abs(a) < 2 then
            table.insert(SHRINE, { a, -1, f, "city_blocks" })
        end
    end
end
for _, a in { -1, 1 } do
    for up = 0, 2 do
        table.insert(SHRINE, { a, up, -1, "red_lacquer" })
    end
    table.insert(SHRINE, { 2 * a, 2, 1, "paper_lamp" })
    table.insert(SHRINE, { 2 * a, 4, 1, "jade_tile" })
    table.insert(SHRINE, { 2 * a, 4, -2, "jade_tile" })
end
for a = -1, 1 do
    table.insert(SHRINE, { a, 4, -1, "jade_tile" })
end
table.insert(SHRINE, { 0, 5, -1, "city_gold" })

local function shrine(si, sk)
    for k = 1, 14 do
        local x = math.floor((si + 0.1 + 0.8 * hash(si, sk, 50 + k)) * WAY)
        local z = math.floor((sk + 0.1 + 0.8 * hash(si, sk, 80 + k)) * WAY)
        local y, fits = open(x, z), true
        for dx = -2, 2 do
            for dz = -2, 2 do
                local h = y and fits and open(x + dx, z + dz) or nil -- (each look costs: none once it is clear)
                fits = fits and h ~= nil and math.abs(h - y) <= 1
            end
        end
        if y and (fits or land.changed(x, y + 1, z)) then
            local turn = math.floor(hash(si, sk, 70) * 4)
            for _, c in SHRINE do
                local a, f = c[1], c[3]
                for _ = 1, turn do
                    a, f = -f, a
                end
                if not land.changed(x + a, y + c[2], z + f) then
                    land.box({ x = x + a, y = y + c[2], z = z + f }, { x = x + a + 1, y = y + c[2] + 1, z = z + f + 1 }, c[4])
                end
            end
            if not land.changed(x, y + 1, z) then
                land.set(nil, "hung_cloth", x, y + 1, z, turn, true)
            end
            table.insert(M.shrines, { pos = { x = x + 0.5, y = y, z = z + 0.5 }, turn = turn })
            return
        end
    end
end

game.every(0.7, function()
    if not M.on or land.waiting() > 0 then
        return
    end
    for _, q in kit.players() do
        if not host.playing(q.id) then
            continue
        end
        local si, sk = math.floor(q.pos.x / WAY), math.floor(q.pos.z / WAY)
        for di = -1, 1 do
            for dk = -1, 1 do
                local key = (si + di) .. "," .. (sk + dk)
                if not shrined[key] then
                    -- the lava first, or a shrine would stand in its way
                    local mx, mz = (si + di) * WAY, (sk + dk) * WAY
                    local all = true
                    for x = mx, mx + WAY, CELL do
                        for z = mz, mz + WAY, CELL do
                            all = all and laid[math.floor(x / CELL) .. "," .. math.floor(z / CELL)] == true
                        end
                    end
                    if all then
                        shrined[key] = true
                        if hash(si + di, sk + dk, 51) < 0.85 then
                            shrine(si + di, sk + dk)
                        end
                        return
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------- guardian lions

local LION = { sees = 9, warn = 1.6, rest = 4.5, wide = 2.4, harm = 24 }
local lions = {} -- { id, pos, yaw, boss?, next, lit }

-- boss: whoever has beaten it is let by; city: whoever has freed it.
local function lion(x, y, z, yaw, key)
    local pos = { x = x, y = y, z = z }
    local id = game.spawn({ kind = "guardian_lion", name = "Guardian lion", pos = pos, yaw = yaw, model = "guardian_lion", size = { x = 1.1, y = 1.9, z = 1.1 } })
    if id then
        table.insert(lions, { id = id, pos = pos, yaw = yaw, key = key, next = 0 })
    end
    return id
end

local function look(l, lit)
    if l.lit ~= lit and game.entity(l.id) then
        l.lit = lit
        game.set_model(l.id, if lit then "guardian_lion_lit" else "guardian_lion")
    end
end

game.every(0.25, function()
    local now = game.time()
    for _, l in lions do
        if now < l.next then
            continue
        end
        local best, near
        for _, q in kit.players() do
            local d = kit.dist(q.pos, l.pos)
            local a = math.rad(l.yaw)
            local ahead = (q.pos.x - l.pos.x) * math.cos(a) + (q.pos.z - l.pos.z) * math.sin(a)
            -- (who got past it is safe from it)
            if ahead > -0.8 and d < LION.sees and (not near or d < near) and host.playing(q.id) and not health.is_dead(q.id) and not saves.data(q.id, l.key) and not bosses.fighting(q.id) then
                -- it does not see through walls
                local eye = { x = l.pos.x, y = l.pos.y + 2.1, z = l.pos.z }
                if game.can_see(eye, { x = q.pos.x, y = q.pos.y + 1.2, z = q.pos.z }) then
                    best, near = q, d
                end
            end
        end
        if not best then
            look(l, false)
            continue
        end
        l.next = now + LION.warn + LION.rest
        look(l, true)
        local at = { x = best.pos.x, y = best.pos.y, z = best.pos.z }
        flair.warn(at, LION.wide, 1.8, "#FF7A24")
        game.ring(at, LION.wide, { color = "#FF7A24", seconds = LION.warn, size = 5 })
        sound.at("roar_bull", l.pos, 0.14)
        if now > (told[l] or 0) then
            told[l] = now + 90
            host.note(best.id, "A stone lion opens its eyes: out of the circle!", 3)
        end
        game.after(LION.warn, function()
            if not M.on or not game.entity(l.id) then
                return
            end
            local from = { x = l.pos.x, y = l.pos.y + 1.7, z = l.pos.z }
            local dx, dy, dz = at.x - from.x, at.y + 0.4 - from.y, at.z - from.z
            local far = math.max(0.1, math.sqrt(dx * dx + dy * dy + dz * dz))
            flair.effect("fire_breath", from, { x = dx / far, y = dy / far, z = dz / far })
            for s = 1.5, far, 1.5 do
                game.effect("fire_trail", { x = from.x + dx / far * s, y = from.y + dy / far * s, z = from.z + dz / far * s })
            end
            flair.effect("fire_burst", { x = at.x, y = at.y + 0.3, z = at.z })
            sound.at("fire_cast", l.pos, 0.35)
            for _, q in kit.players() do
                if math.abs(q.pos.y - at.y) < 3 and math.sqrt((q.pos.x - at.x) ^ 2 + (q.pos.z - at.z) ^ 2) < LION.wide and host.playing(q.id) and not health.is_dead(q.id) then
                    game.damage(q.id, LION.harm * math.max(0.34, host.heat(q.id))) -- (the fan and Emberpaw keep off as much as the scarf)
                end
            end
            flames.put(at, 1.8, 3)
        end)
    end
end)

---------------------------------------------------------------- pagodas

M.pagodas = {} -- { pos }, for the map
local HALF = 5 -- the ground floor reaches this far from the middle
local HIGH = 4 -- a storey

-- A tall flat place in the volcano, not far from (x, z).
local function high_place(at, x, z, breathe)
    local best, most
    for r = 45, 170, 25 do
        for k = 0, 11 do
            local a = k * math.pi / 6 + r
            local px, pz = math.floor(x + math.cos(a) * r), math.floor(z + math.sin(a) * r)
            breathe()
            if lands.of(px, pz) ~= "volcano" or not host.free(px, pz) or host.taken(at, px, pz) then
                continue
            end
            local other = false
            for _, id in { "pagoda1", "pagoda2" } do
                local o = at.found[id]
                other = other or o and math.abs(o[1] - px) < 60 and math.abs(o[3] - pz) < 60
            end
            if other then
                continue
            end
            local low, high = math.huge, -math.huge
            for dx = -8, 8, 4 do
                for dz = -8, 8, 4 do
                    local y = host.ground(px + dx + 0.5, pz + dz + 0.5) or -99
                    low, high = math.min(low, y), math.max(high, y)
                end
            end
            if low > 1 then
                local good = high * 0.4 - (high - low) - r * 0.02
                if not most or good > most then
                    best, most = { px, high, pz }, good
                end
            end
        end
    end
    return best
end

local function build_pagoda(i, at)
    local x, y, z = at[1], at[2], at[3]
    local function box(x0, y0, z0, x1, y1, z1, m)
        land.box({ x = x + x0, y = y + y0, z = z + z0 }, { x = x + x1, y = y + y1, z = z + z1 }, m)
    end
    -- lava rock to stand on, with a ring of lava around it and a way in on the south side (+z)
    for k = 3, 1, -1 do
        box(-9 - k, -10, -9 - k, 10 + k, -k, 10 + k, "basalt")
    end
    box(-9, 0, -9, 10, 26, 10, nil)
    box(-9, -10, -9, 10, 0, 10, "basalt")
    box(-8, -1, -8, 9, 0, 9, nil)
    box(-8, -2, -8, 9, -1, 9, "lava")
    box(-6, -2, -6, 7, 0, 7, "city_blocks")
    box(-1, -2, 6, 2, 0, 9, "city_blocks")
    -- steps down to the land around
    for k = 1, 14 do
        box(-1, -k - 1, 9 + k, 2, -k, 10 + k, "city_blocks")
        box(-1, -k, 9 + k, 2, -k + 4, 10 + k, nil)
    end
    for f = 0, 2 do
        local h, y0 = HALF - f // 2, f * HIGH
        box(-h, y0, -h, h + 1, y0 + HIGH, h + 1, if f == 0 then "city_blocks" else "city_plaster")
        box(1 - h, y0, 1 - h, h, y0 + 3, h, nil)
        box(-h, y0 + 3, -h, h + 1, y0 + 4, h + 1, "city_planks")
        for _, px in { -h, h } do
            for _, pz in { -h, h } do
                box(px, y0, pz, px + 1, y0 + 3, pz + 1, "red_lacquer")
            end
        end
        for _, q in { -2, 2 } do
            box(q, y0 + 1, -h, q + 1, y0 + 3, 1 - h, nil)
            box(q, y0 + 1, h, q + 1, y0 + 3, h + 1, nil)
            box(-h, y0 + 1, q, 1 - h, y0 + 3, q + 1, nil)
            box(h, y0 + 1, q, h + 1, y0 + 3, q + 1, nil)
        end
        -- the eaves, their corners turned up, a lantern under each
        box(-h - 2, y0 + 3, -h - 2, h + 3, y0 + 4, -h, "jade_tile")
        box(-h - 2, y0 + 3, h + 1, h + 3, y0 + 4, h + 3, "jade_tile")
        box(-h - 2, y0 + 3, -h, -h, y0 + 4, h + 1, "jade_tile")
        box(h + 1, y0 + 3, -h, h + 3, y0 + 4, h + 1, "jade_tile")
        for _, px in { -h - 2, h + 2 } do
            for _, pz in { -h - 2, h + 2 } do
                box(px, y0 + 4, pz, px + 1, y0 + 5, pz + 1, "jade_tile")
                box(px, y0 + 2, pz, px + 1, y0 + 3, pz + 1, "paper_lamp")
            end
        end
    end
    box(-1, 0, HALF, 2, 3, HALF + 1, nil) -- the door
    -- the roof and its spire
    local h = HALF - 1
    for k = 0, 2 do
        box(-h + 2 * k, 12 + k, -h + 2 * k, h + 1 - 2 * k, 13 + k, h + 1 - 2 * k, "jade_tile")
    end
    box(0, 15, 0, 1, 18, 1, "city_gold")
    -- stairs up through the floors, along the back wall, then along the front
    for f = 0, 1 do
        local y0, sz = f * HIGH, if f == 0 then -HALF + 2 else HALF - 2
        for k = 0, 3 do
            box(-3 + k, y0, sz, -2 + k, y0 + k + 1, sz + 1, "city_planks")
            box(-3 + k, y0 + k + 1, sz, -2 + k, y0 + k + 4, sz + 1, nil)
        end
    end
    box(3, 0, -3, 4, 1, -2, "city_gold") -- where incense burns
    local chest = land.set(nil, "chest", x, y + 8, z - 2, 2)
    chest.loot = M.LOOT + i
    places.post("Pagoda", { x = x + 0.5, y = y, z = z + 15 }, 5, "court")
    M.pagodas[i] = { pos = { x = x + 0.5, y = y, z = z + 0.5 } }
    lion(x - 1.5, y, z + 9.5, 90, "won_bull")
    lion(x + 2.5, y, z + 9.5, 90, "won_bull")
    if i == 1 then
        local pos = { x = x + 0.5, y = y + 0.05, z = z + 1.5 }
        local id = game.spawn({ kind = "wukong", name = "The Monkey King", pos = pos, yaw = 90, rig = "wukong", size = { x = 0.8, y = 1.9, z = 0.8 } })
        if id then
            M.king, M.fresh = id, true
        end
    end
end

M.LOOT = 4 -- the ruins' chests come first in main's list

---------------------------------------------------------------- the Monkey King

local SAYS = {
    "Five hundred years under a mountain, and what do I find? The Bull Demon King on my road again. Lost your way too?",
    "He is an old friend of mine, and he will set his whole floor on fire. When he breathes in, look for me and stand close.",
    "The fan of palm leaf puts out any fire. He keeps it. Beat him, and it is yours: whoever holds it walks on lava.",
    "The lions at the gates only wake for strangers. Watch the circle on the ground, step out of it, and walk by while they get their breath back.",
    "Red stone in the black rock is cinnabar. A kiln turns it into crystal, and planks painted with it make a fine red wall.",
    "Yellow crust on the rock? Sulfur. It stinks, and it makes a fine bang. No bang without it, in any land.",
    "The monks grew tea on these slopes. Drink it before a fight: a clear head and quick feet. The seeds will grow at your place too.",
    "In the shrines by the road hangs a cloth they wash in fire. Nobody comes to pray any more, so take it.",
    "There is a chest at the top of this tower. I looked. It has no peaches in it, so you can have it.",
}
local heard = {}

function M.talk(p)
    local n = (heard[p] or 0) + 1
    heard[p] = if n >= #SAYS then 0 else n
    if M.king and game.entity(M.king) then
        require("moves").foe(M.king, if n % 2 == 1 then "cheer" else "spin")
    end
    sound.to(p, "ui_click", 0.2)
    host.note(p, "The Monkey King: " .. SAYS[n], 11)
    if not saves.data(p, "met_king") then
        saves.set_data(p, "met_king", true)
        host.give(p, "fireworks", 5)
        kit.message(p, "The Monkey King gives you five fireworks", 4)
    end
end

-- He looks at whoever is near.
local named = false
game.every(0.5, function()
    local e = M.king and game.entity(M.king)
    if not e then
        return
    end
    local close = kit.nearest_player(e.pos, 26) ~= nil
    if close ~= named or M.fresh then -- (his name is not read from the other end of the land)
        named, M.fresh = close, false
        game.label(M.king, if close then "The Monkey King" else nil, if close then { color = "#FFD45A", height = 2.3 } else nil)
    end
    local p = kit.nearest_player(e.pos, 8)
    local q = p and game.entity(p)
    if q then
        game.move(M.king, e.pos, math.deg(math.atan2(q.pos.z - e.pos.z, q.pos.x - e.pos.x)))
    end
end)

---------------------------------------------------------------- a world opens and closes

function M.setup(h)
    host = h
    flames.heat = h.heat
end

-- After the lairs and the cities (main, build_world). In pieces: what stands already is left alone.
function M.places(at)
    local pieces = {}
    for i, near in { "bull", "lanternfall" } do
        table.insert(pieces, function(breathe)
            if at[near] and not at.found["pagoda" .. i] then
                at.found["pagoda" .. i] = high_place(at, at[near][1], at[near][2], breathe)
            end
        end)
        table.insert(pieces, function()
            if at.found["pagoda" .. i] and not M.pagodas[i] then
                build_pagoda(i, at.found["pagoda" .. i])
            end
        end)
    end
    table.insert(pieces, function()
        local lair = bosses.lair("bull")
        if lair and not M.guarded then
            M.guarded = true
            lion(lair.pos.x - 3.5, lair.pos.y, lair.pos.z + 13.5, 90, "won_bull")
            lion(lair.pos.x + 3.5, lair.pos.y, lair.pos.z + 13.5, 90, "won_bull")
        end
        M.on = true
    end)
    return pieces
end

-- The lions inside each gate of Lanternfall, once it stands.
game.every(2, function()
    local c = city.BY.lanternfall
    if not M.on or M.gated or not c.ready then
        return
    end
    M.gated = true
    local S = city.S
    for _, q in { 45, 51 } do
        lion(c.ox + q, c.oy, c.oz + 4, 270, "city_lanternfall")
        lion(c.ox + q, c.oy, c.oz + S - 4, 90, "city_lanternfall")
        lion(c.ox + 4, c.oy, c.oz + q, 180, "city_lanternfall")
        lion(c.ox + S - 4, c.oy, c.oz + q, 0, "city_lanternfall")
    end
end)

function M.near_pagoda(x, z, r)
    for _, t in M.pagodas do
        if math.abs(x - t.pos.x) < r and math.abs(z - t.pos.z) < r then
            return true
        end
    end
    return false
end

---------------------------------------------------------------- the ways into the fire caves

local smokes = {} -- where incense burns

dungeon.LIFE.gate = {
    -- two lions on the far bank, one on each side of the end of the bridge
    wake = function(p)
        p.lions = {}
        for _, x in { 8.5, 16.5 } do
            local lx, lz = places.out(p, x, 14.5)
            table.insert(p.lions, lion(lx, p.y, lz, 270, "won_bull"))
        end
    end,
    sleep = function(p)
        for i = #lions, 1, -1 do
            if table.find(p.lions or {}, lions[i].id) then
                if game.entity(lions[i].id) then
                    game.remove(lions[i].id)
                end
                table.remove(lions, i)
            end
        end
        p.lions = nil
    end,
}
dungeon.LIFE.incense = {
    wake = function(p)
        local x, z = places.out(p, 4.5, 3.7)
        p.smoke = { x = x, y = p.y + 2.1, z = z }
        table.insert(smokes, p.smoke)
    end,
    sleep = function(p)
        local i = table.find(smokes, p.smoke)
        if i then
            table.remove(smokes, i)
        end
    end,
}

game.every(0.9, function()
    for _, s in smokes do
        for _, q in kit.players() do
            if kit.dist(q.pos, s) < 60 then
                flair.effect("incense", s)
                break
            end
        end
    end
end)

function M.clear()
    table.clear(smokes)
    M.on, M.gated, M.guarded, M.king = false, false, false, nil
    table.clear(M.pagodas)
    table.clear(lions)
    table.clear(told)
    flames.clear()
end

return M
