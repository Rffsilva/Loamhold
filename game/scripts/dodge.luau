-- The dodge everyone has: a quick low step the way you walk, or back when you stand still.
-- While it lasts nothing hits you. It takes stamina, and needs ground under the feet.
-- world: none
local C = require("combat")
local stamina = require("stamina")
local moves = require("moves")
local sound = require("sound")

local M = {}

M.KEY = "C"
M.TIRES = 20
M.SPEED, M.SECONDS = 12, 0.3 -- 3.6 metres
M.REST = 0.3 -- seconds before the next one

local ready = {} -- player -> when they may again

-- True if it began, or nothing and why not (when there is something to say).
function M.press(p)
    local m, me, now = game.motion(p), C.of(p), game.time()
    if not m or game.seat(p) or m.mode ~= "walk" or not m.on_ground or m.in_water or me.dash or me.driven or now < (ready[p] or 0) then
        return nil
    elseif game.movement(p).run <= 0 then
        return nil, "You are held fast"
    elseif not stamina.ready(p) then
        return nil, "Out of breath: rest a moment"
    end
    local dir = { x = m.walking.x, y = 0, z = m.walking.z }
    if math.abs(dir.x) + math.abs(dir.z) < 0.1 then
        local a = game.aim(p) or { x = 1, z = 0 }
        dir = { x = -a.x, y = 0, z = -a.z }
    end
    ready[p] = now + M.SECONDS + M.REST
    stamina.spend(p, M.TIRES)
    me.channel = nil
    C.buff(p, "dodge", M.SECONDS, { immune = true })
    local soft = me.soft
    C.dash(p, dir, M.SPEED, M.SECONDS)
    me.soft = soft -- (over an edge the fall counts as ever)
    moves.act(p, "dodge")
    sound.at("whoosh", game.entity(p).pos, 0.25)
    game.track("dodge", p)
    return true
end

game.on("leave", function(p)
    ready[p] = nil
end)

return M
