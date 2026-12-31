-- First person through the player's real body: the camera stands at the eyes and
-- the figure everyone sees is drawn, a step back so that the head is behind the
-- camera. What the arms and the weapon do in third person is what the player sees,
-- and effects on the weapon stay on it. For the new classes (shaman, wizard, assassin).
-- The upper body plays clips made for this view (own_* in assets/motions/player).
-- world: none
local M = {}

-- How the engine shows it (game.set_camera's `body`): the neck this far behind the camera, the figure and its arms set a
-- little up and ahead so that a swing passes through the view, and how far the arms follow it up and down.
M.BODY = { back = 0.3, side = -0.08, up = 0.18, arms = 0.15, follow = 70, lean = 0 }
M.CLIPS = { slash = "own_slash", slash_back = "own_slash_back", slam = "own_slam", cut = "own_cut", cut_back = "own_cut_back", thrust = "own_cut", flick = "own_flick", cast = "own_cast", call = "own_call", palms = "own_palms", smash = "own_slam", dodge = "own_dodge" }

local on = {} -- player -> their rig
local pair = {} -- player -> a weapon in each hand

local people = require("people")

-- Bodies that have the clips: people, and the suits of a person's size.
function M.fits(rig)
    return people.is_person(rig) or string.sub(rig, 1, 5) == "suit_" and string.sub(rig, 1, 10) ~= "suit_morel"
end

-- The lowest part of the back: all from there up plays the clips, and the legs go on walking.
function M.back(p)
    local e = game.entity(p)
    return if e and not people.is_person(e.rig) then "spine" else "belly"
end

function M.on(p)
    return on[p] ~= nil
end

-- Standing ready, the weapon in view; the legs walk by themselves.
function M.rest(p)
    -- No fade, here and in moves.luau: while one clip fades into the next the engine lets the walk
    -- below show through, which leans, and the head or the weapon fills the view for a moment.
    pcall(game.play, p, if pair[p] then "own_ready_two" else "own_ready", { over = M.back(p), fade = 0 })
end

-- Begin or end it. True if that changed something (then the camera has to be set again).
function M.set(p, yes, two)
    local e = game.entity(p)
    local was = on[p]
    if e and (pair[p] or false) ~= (two or false) then
        pair[p] = two or nil
        if yes and was then
            M.rest(p)
        end
    end
    if not e or (was ~= nil) == yes and not (was and was ~= e.rig) then
        return false
    end
    if yes then
        on[p] = e.rig
        M.rest(p)
    else
        on[p] = nil
        pcall(game.play, p, nil)
    end
    return true
end

function M.forget(p)
    on[p], pair[p] = nil, nil
end

return M
