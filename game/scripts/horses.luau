-- Horses that follow a player with wheat, home to a stable in a town.
-- world: none
--
-- A wild one is an animal like the others (main.luau); once fed it is led from here. In a stable it
-- is one of the town's "horses", which its riders need (town.luau).

local kit = require("kit/core")
local town = require("town")
local walk = require("walk")
local sound = require("sound")
local M = {}

local HOME = 13 -- metres from the middle of a stable where it is home
local LOST = 90 -- further from who leads it than this it goes its own way

local host = {}
function M.setup(h)
    host = h
end

local led = {} -- id -> { id, p, far }

-- The horse goes after a player from now on. Returns its new id.
function M.lead(p, id)
    local e = game.entity(id)
    if not e then
        return nil
    end
    game.remove(id)
    local new = game.spawn({ kind = "animal", name = "Horse", pos = e.pos, yaw = e.yaw, rig = "horse", script = "townsman", props = { species = "horse", led = p, max_hp = 40 } })
    if new then
        led[new] = { id = new, p = p, since = game.time() }
    end
    return new
end

-- The stable a horse stands at, if any.
local function stable_at(pos)
    for _, t in town.towns do
        for _, b in t.builds do
            if b.kind == "stable" and b.done and kit.dist(town.middle_of(b), pos) < HOME then
                return t, b
            end
        end
    end
    return nil
end

game.every(0.4, function()
    for id, w in led do
        local e, o = game.entity(id), game.entity(w.p)
        if not e then
            led[id] = nil
            walk.halt(w)
            continue
        end
        local t = stable_at(e.pos)
        if t and town.room(t, "horses") >= 1 then
            t.stock.horses += 1
            t.dirty = true
            led[id] = nil
            walk.halt(w)
            game.remove(id)
            require("flair").effect("poof", e.pos)
            sound.at("horse", e.pos, 0.4)
            host.did(w.p, e.pos)
            host.note(w.p, "The horse is home. " .. town.title(t) .. " has " .. math.floor(t.stock.horses) .. " now", 5)
        elseif not o or kit.dist(o.pos, e.pos) > LOST then
            led[id] = nil
            walk.halt(w)
            game.remove(id)
            if o then
                host.note(w.p, "You lost your horse: it went its own way", 5)
            end
        else
            local how = walk.go(w, e, o.pos, 3, if kit.dist(o.pos, e.pos) > 8 then 7 else 4.6, 1300)
            if how == "stuck" and kit.dist(o.pos, e.pos) > 12 then
                w.stuck = (w.stuck or 0) + 1
                if w.stuck > 15 then -- no way for it: it finds one by itself
                    w.stuck = 0
                    local x, z = o.pos.x + 2, o.pos.z + 2
                    local y = walk.height(math.floor(x), math.floor(z))
                    if y and math.abs(y - o.pos.y) < 3 then
                        walk.place(w, { x = x, y = y + 0.02, z = z })
                    end
                end
            end
        end
    end
end)

return M
