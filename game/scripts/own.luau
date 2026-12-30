-- First person through the player's real body: the camera stands at the eyes and
-- the figure everyone sees is drawn, a step back so that the head is behind the
-- camera. What the arms and the weapon do in third person is what the player sees,
-- and effects on the weapon stay on it. For the new classes (now the shaman).
-- The upper body plays clips made for this view (own_* in assets/motions/player).
-- world: none
local M = {}

local BACK, LEFT = -0.3, -0.08 -- the body, from its place: metres ahead and to the right
local REACH = 0.1 -- the arms come this much forward at the shoulders
local UPRIGHT = 9 -- degrees back while running
local SHOULDER = { x = -0.2, y = -0.24 } -- from the eyes: metres ahead and up
local STEEP = 70 -- degrees the arms follow the view up and down
M.CLIPS = { slash = "own_slash", slash_back = "own_slash_back", slam = "own_slam", cast = "own_cast", call = "own_call", palms = "own_palms", smash = "own_slam", dodge = "own_dodge" }

local on = {} -- player -> { rig, pitch, fast }

local heroes = require("heroes")

-- Bodies that have the clips: people, and the suits of a person's size.
function M.fits(rig)
    return heroes.is_person(rig) or string.sub(rig, 1, 5) == "suit_" and string.sub(rig, 1, 10) ~= "suit_morel"
end

-- The lowest part of the back: all from there up plays the clips, and the legs go on walking.
function M.back(p)
    local e = game.entity(p)
    return if e and not heroes.is_person(e.rig) then "spine" else "belly"
end

function M.on(p)
    return on[p] ~= nil
end

-- Standing ready, the weapon in view; the legs walk by themselves.
function M.rest(p)
    -- No fade, here and in moves.luau: while one clip fades into the next the engine lets the walk
    -- below show through, which leans, and the head or the weapon fills the view for a moment.
    pcall(game.play, p, "own_ready", { over = M.back(p), fade = 0 })
end

-- aside: 0 to 1, how much they step to the right; the walk then turns the body in, and the mace with it.
local function arms(p, pitch, fade, aside)
    -- looking up, the shoulders come along: turned only in place, the arms would rise before the eyes
    local a = math.rad(math.clamp(pitch, 0, 50))
    local x, y = SHOULDER.x * math.cos(a) - SHOULDER.y * math.sin(a) - SHOULDER.x, SHOULDER.x * math.sin(a) + SHOULDER.y * math.cos(a) - SHOULDER.y
    for _, part in { "arm_r", "arm_l" } do
        local out = if part == "arm_r" then aside or 0 else 0
        game.bend(p, part, { shift = { REACH + x, y - 0.06 * out, 0.16 * out }, turn = { 0, 0, pitch }, fade = fade })
    end
end

-- Begin or end it. True if that changed something (then the camera has to be set again).
function M.set(p, yes)
    local e = game.entity(p)
    local was = on[p]
    if not e or (was ~= nil) == yes and not (was and was.rig ~= e.rig) then
        return false
    end
    if yes then
        on[p] = { rig = e.rig, pitch = 0 }
        game.bend(p, "hips", { shift = { BACK, 0, LEFT }, fade = 0 })
        arms(p, 0, 0)
        M.rest(p)
    else
        on[p] = nil
        for _, part in { "hips", "belly", "spine", "arm_r", "arm_l" } do
            pcall(game.bend, p, part)
        end
        pcall(game.play, p, nil)
    end
    return true
end

game.on("tick", function()
    for p, s in on do
        local d = game.entity(p) and game.aim(p)
        if d then
            local pitch = math.clamp(math.deg(math.asin(math.clamp(d.y, -1, 1))), -STEEP, STEEP)
            -- running bodies lean forward: this one must not, or the head comes before the eyes
            local v = game.motion(p).velocity
            local flat = math.max(0.01, math.sqrt(d.x * d.x + d.z * d.z))
            local aside = math.clamp((v.z * d.x - v.x * d.z) / flat / 4.4, 0, 1)
            aside = math.floor(aside * 4 + 0.5) / 4
            if math.abs(pitch - s.pitch) > 1 or aside ~= s.aside then
                arms(p, pitch, if aside ~= s.aside then 0.12 else 0.05, aside)
                s.pitch, s.aside = pitch, aside
            end
            local fast = v.x * v.x + v.z * v.z > 25
            if fast ~= s.fast then
                s.fast = fast
                game.bend(p, M.back(p), { turn = { 0, 0, if fast then UPRIGHT else 0 }, fade = 0.2 })
            end
        end
    end
end)

function M.forget(p)
    on[p] = nil
end

return M
