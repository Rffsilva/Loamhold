-- How those that belong to nobody's kit get about: over open land by
-- walk.luau, in caves and houses by the engine (as companion.luau does). A
-- walker is any table with an `id`; it keeps `clip` and `after` in it.
-- world: none

local sound = require("sound")
local kit = require("kit/core")
local combat = require("combat")
local walk = require("walk")
local flair = require("flair")
local S = {}

function S.clip(w, name)
    if w.clip ~= name then
        w.clip = name
        pcall(game.play, w.id, name)
    end
end

function S.halt(w)
    walk.halt(w)
    if w.after then
        game.stop(w.id)
        w.after = nil
    end
    S.clip(w, nil)
end

-- To within `near` of a place, or after `whom`. `clip`: what it plays on the
-- way (walk). Answers as walk.go does.
function S.go(w, e, pos, near, speed, whom, clip)
    local from_y = walk.height(math.floor(e.pos.x), math.floor(e.pos.z))
    local to_y = walk.height(math.floor(pos.x), math.floor(pos.z))
    if from_y and to_y and math.abs(from_y - e.pos.y) < 1.5 and math.abs(to_y - pos.y) < 4 then
        if w.after then
            game.stop(w.id)
            w.after = nil
        end
        local how = walk.go(w, e, pos, near, speed, 1300)
        S.clip(w, if how == "walking" then clip or "walk" else nil)
        return how
    end
    walk.halt(w)
    if w.after ~= (whom or 0) or not game.walking(w.id) then
        w.after = whom or 0
        S.clip(w, nil)
        if whom then
            pcall(game.follow, w.id, whom, near, { later = true })
        else
            pcall(game.walk_to, w.id, pos, { later = true })
        end
    end
    return "walking"
end

-- Through the void: gone here, and out again beside `prey`, on a floor if there
-- is one, else hanging in the air; never `leash` or more from `home`.
function S.through(w, e, prey, home, leash)
    local spot = nil
    for k = 0, 7 do
        local a = k * math.pi / 4
        local at = combat.beyond(prey.pos, { x = math.cos(a), y = 0, z = math.sin(a) }, 1.5)
        if at and kit.dist(at, prey.pos) > 0.9 and kit.dist(at, home) < leash then
            local floor = game.raycast({ x = at.x, y = at.y + 0.3, z = at.z }, { x = 0, y = -1, z = 0 }, 0.8)
            spot = if floor or not spot then at else spot
            if floor then
                break
            end
        end
    end
    if spot then
        S.halt(w)
        flair.effect("shadow_burst", { x = e.pos.x, y = e.pos.y + 0.8, z = e.pos.z })
        game.move(w.id, spot)
        flair.effect("shadow_burst", { x = spot.x, y = spot.y + 0.8, z = spot.z })
        sound.at("shade_rise", spot, 0.35)
    end
    return spot ~= nil
end

return S
