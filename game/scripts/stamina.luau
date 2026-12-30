-- Stamina: running, jumping and dodging tire you, a rest brings it back.
-- world: none
--
-- Out of breath you still walk, and still jump one block high (not one jump right after the other), so nobody is ever stuck.
-- What makes it come back sooner is a number called `breath` on a buff (combat.buff) or a
-- worn piece: breath = 1 is twice as fast, and they add up. Rock tea has it.
-- A skill that is a dodge has `tires` in classes.luau: what it takes.

local kit = require("kit/core")
local health = require("kit/health")
local C = require("combat")

local M = {}

M.MAX = 100
M.RUN = 5 -- a second: 20 seconds of running
M.JUMP = 10 -- ten jumps in a row
M.PANT = 1.3 -- out of breath: seconds from one small jump to the next
M.WAIT = 1 -- seconds after the last effort before it comes back
M.REST, M.WALK = 20, 12 -- a second, standing and walking
M.AGAIN = 30 -- out of breath until there is this much again
M.HUNGRY = 0.5 -- times, with less food than STARVED
M.STARVED = 20

local mine = {} -- player -> { left, busy (time of the last effort), vy, shown, colour, said }

local host = { food = function(_)
    return 100
end, hint = function(_, _, _) end }
function M.setup(h)
    host = h
end

local function of(p)
    local f = mine[p]
    if not f then
        f = { left = M.MAX, busy = -10, vy = 0, said = -1000 }
        mine[p] = f
    end
    return f
end

local function tire(p, on)
    local m = C.of(p)
    if (m.weary or false) ~= on then
        m.weary = if on then true else nil
        C.refresh(p)
    end
end

function M.left(p)
    return of(p).left
end

function M.weary(p)
    return C.of(p).weary == true
end

-- Whether there is breath for a dodge. Any is enough, so the last one is never refused for a little.
function M.ready(p)
    return not kit.is_player(p) or not M.weary(p)
end

function M.spend(p, n)
    if not kit.is_player(p) then
        return -- (an ally that is no player never tires)
    end
    local f = of(p)
    f.left, f.busy = math.max(0, f.left - n), game.time()
    if f.left <= 0 and not M.weary(p) then
        tire(p, true)
        if game.time() - f.said > 120 then
            f.said = game.time()
            host.hint(p, "Out of breath. Walk or stand still for a moment.", 4)
        end
    end
end

function M.fill(p)
    of(p).left = M.MAX
    tire(p, false)
end

local function show(p, f)
    local n = if f.left < M.MAX then math.floor(f.left) else nil
    if f.shown ~= n then
        f.shown = n
        game.ui_set(p, "stam", n)
    end
    local colour = if M.weary(p) then "#E0533A" else "#8CD867"
    if f.colour ~= colour then
        f.colour = colour
        game.ui_set(p, "stam_c", colour)
    end
end

game.on("tick", function(dt)
    local now = game.time()
    for _, p in game.players() do
        local m = game.entity(p) and game.motion(p)
        if m then
            local f = of(p)
            local v = m.velocity
            local pace = math.sqrt(v.x * v.x + v.z * v.z)
            -- on their own feet: not riding, flying, or carried by a suit or a skill
            local me = C.of(p)
            local own = not game.seat(p) and m.mode == "walk" and not me.driven and not me.dash and not m.in_water
            if health.is_dead(p) then
                M.fill(p)
            elseif own and m.jumping and v.y > 3 and f.vy < 1 then
                if M.weary(p) then
                    f.busy = now -- the small jump is free, but no rest
                    game.movement_effect(p, "panting", { jump = 0 }, M.PANT)
                else
                    M.spend(p, M.JUMP)
                end
            elseif own and m.running and m.on_ground and pace > 1 and not M.weary(p) then
                M.spend(p, M.RUN * dt)
            elseif f.left < M.MAX and now - f.busy >= M.WAIT then
                local rate = (if pace > 1 and not game.seat(p) then M.WALK else M.REST) * (1 + C.armour(p, "breath"))
                f.left = math.min(M.MAX, f.left + rate * (if host.food(p) < M.STARVED then M.HUNGRY else 1) * dt)
                if f.left >= M.AGAIN then
                    tire(p, false)
                end
            end
            f.vy = v.y
            show(p, f)
        end
    end
end)

game.on("leave", function(p)
    mine[p] = nil
end)

return M
