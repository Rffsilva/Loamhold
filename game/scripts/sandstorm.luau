-- Sandstorms in the desert: now and then the wind rises, and for a minute or so one sees no
-- farther than a few steps. A sand veil (utility.luau) lets its wearer see through it.
-- world: none
--
-- One storm for the whole world, felt by whoever is out in the desert. `M.blowing(pos)` says if
-- it blows at a place, for foes that use it (`M.blind(p)`: and that player has no veil).

local kit = require("kit/core")
local lands = require("lands")
local sound = require("sound")

local M = {}

M.LASTS = { 70, 110 } -- seconds
M.ONE_IN = 70 -- the chance each 5 seconds: about every six minutes
M.WARNING = 8 -- seconds from the first gust to the wall of sand
-- What one sees of it: without a veil, and with one.
M.LOOK = {
    bare = { fog_m = 13, sky_colour = "#c79a5c", horizon_colour = "#c79a5c", sun_strength = 0.35, saturation = 0.8 },
    veil = { fog_m = 95, sky_colour = "#cfae7c", horizon_colour = "#d2b385", sun_strength = 0.7, saturation = 0.9 },
}

local host = {} -- out(p): out in the world under the open sky, veil(p), note(p, text, seconds), light(p): their usual light again
function M.setup(h)
    host = h
end

local starts, ends = nil, nil
local seen = {} -- player -> the look they have now
local told = {}

local function desert(pos)
    return lands.of(pos.x, pos.z) == "desert"
end

function M.start(seconds, soon)
    local now = game.time()
    starts = now + (if soon then 0.5 else M.WARNING)
    ends = starts + (seconds or game.random(M.LASTS[1], M.LASTS[2]))
    table.clear(told)
end

function M.stop()
    starts, ends = nil, nil
end

function M.on()
    return ends ~= nil and game.time() >= starts and game.time() < ends
end

function M.blowing(pos)
    return M.on() and desert(pos)
end

function M.blind(p)
    return seen[p] == "bare"
end

local function show(p, look)
    if seen[p] == look then
        return
    end
    seen[p] = look
    host.light(p) -- (their own settings, without the storm)
    if look then
        game.set_lighting(M.LOOK[look], p)
    end
end

game.every(5, function()
    if not ends and #game.players() > 0 and game.random(M.ONE_IN) == 1 then
        M.start()
    end
end)

game.every(0.5, function()
    local now = game.time()
    if ends and now >= ends then
        M.stop()
    end
    local on = M.on()
    for _, q in kit.players() do
        local p = q.id
        local here = ends ~= nil and host.out(p) and desert(q.pos)
        if here and not on and not told[p] then
            told[p] = true
            host.note(p, if host.veil(p) then "The wind rises: a sandstorm. Your veil will let you see." else "The wind rises: a sandstorm is coming.", 5)
            sound.to(p, "blizzard", 0.35, "nature")
        end
        show(p, if here and on then (if host.veil(p) then "veil" else "bare") else nil)
        if here and on and math.floor(now * 2) % 2 == 0 then
            require("flair").effect("sandstorm", { x = q.pos.x - 5, y = q.pos.y + 1.6, z = q.pos.z - 2 }, { x = 1, y = 0, z = 0.35 })
        end
    end
end)

function M.forget(p)
    seen[p], told[p] = nil, nil
end

return M
