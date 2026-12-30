-- Drawn light over the small cubes: what a spell or a boss's blow looks like
-- when it lands. Called with the names of our own cube effects (assets/effects);
-- the drawn ones are in assets/flares, coloured by school.
-- world: none

local M = {}

local COLOR = {
    blood = "#e0443a", steel = "#dfe8f2", holy = "#ffd45a", frost = "#8fdcff", shadow = "#8a4fd0", fire = "#ff8a14", storm = "#58b4ff",
    nature = "#6fd04a", jade = "#3fd8a0", arcane = "#c070ff", fel = "#9cff3a", earth = "#ffb84a", bone = "#e8dcc0",
}
local BURST = { blood = "lh_cut", steel = "lh_cut", fire = "lh_fire", frost = "lh_frost", earth = "lh_slam" } -- others: lh_burst
local PER_TICK = 6 -- a crowd struck at once does not fill the screen
local WARN = { [1.8] = "lh_warn_18", [2] = "lh_warn_20", [2.2] = "lh_warn_22", [2.5] = "lh_warn_25", [2.6] = "lh_warn_26", [5] = "lh_warn_50" }

local tick, used = -1, 0
local function draw(name, where, opts)
    if game.tick() ~= tick then
        tick, used = game.tick(), 0
    end
    if used >= PER_TICK then
        return false
    end
    used += 1
    game.flare(name, where, opts)
    return true
end

-- What is smoke, water and fire in the world, not a spell, is drawn lifelike in place
-- of the cubes. Over the most a tick draws, the cubes of old stand in.
local REAL = {
    poof = "lh_puff", smoke = "lh_vanish", splash = "lh_splash", fire_breath = "lh_breath", floor_fire = "lh_floor_fire", incense = "lh_incense",
    explosion = "lh_boom",
}

-- As game.effect, and a drawn burst with it when the effect is one.
function M.effect(name, pos, dir, material)
    if REAL[name] and draw(REAL[name], pos, { dir = dir }) then
        return
    end
    game.effect(name, pos, dir, material)
    if name == "sandstorm" then
        draw("lh_sand", pos, { dir = dir })
        return
    end
    if name == "heal_aura" or name == "holy_aura" then
        draw("lh_heal", pos, { color = if name == "holy_aura" then COLOR.holy else nil })
        return
    end
    local school, what = string.match(name, "^(%a+)_(%a+)$")
    if what == "burst" and COLOR[school] then
        draw(BURST[school] or "lh_burst", pos, { color = COLOR[school] })
    end
end

-- A pick on something hard: dir is the way the struck face looks.
function M.spark(point, dir)
    draw("lh_spark", point, { dir = dir })
end

-- How far a spell reaches, over the ground.
function M.wave(name, pos, radius)
    local color = COLOR[string.match(name, "^(%a+)_") or ""]
    if color and radius >= 2 then
        draw("lh_wave", pos, { color = color, scale = radius })
    end
end

-- From a hand to a foe. Says whether it drew one.
function M.beam(name, from, to)
    local school = string.match(name, "^(%a+)_trail$")
    if not school or not COLOR[school] or school == "steel" then
        return false
    end
    draw(if school == "storm" then "lh_bolt" else "lh_beam", from, { target = to, color = COLOR[school] })
    return true
end

-- A warned circle fills up; it is full when the blow lands.
function M.warn(at, radius, seconds, color)
    local name = WARN[seconds]
    if name then
        game.flare(name, at, { color = color, scale = radius })
    end
end

-- What burns or falls for as long as it does, only while somebody is near: each second
-- the ones to show are named again ({ key, name, where, player }), and the rest go out.
local loops = {} -- key -> flare id
local NEAR, MOST = 45, 16
function M.keep(want)
    local on = {}
    for i, w in want do
        if i > MOST then
            break
        end
        on[w.key] = true
        if not loops[w.key] then
            loops[w.key] = game.flare(w.name, w.where, { player = w.player })
        end
    end
    for key, id in loops do
        if not on[key] then
            game.flare_stop(id)
            loops[key] = nil
        end
    end
end

-- Adds a fire or a smoke to what M.keep is to show, if one of the players is near it.
function M.near(want, players, key, name, x, y, z)
    for _, q in players do
        if math.abs(q.pos.x - x) < NEAR and math.abs(q.pos.z - z) < NEAR and math.abs(q.pos.y - y) < NEAR then
            table.insert(want, { key = key, name = name, where = { x = x, y = y, z = z } })
            return
        end
    end
end

return M
