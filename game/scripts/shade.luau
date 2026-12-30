-- After-images: whoever falls in the wild leaves themselves behind. The same
-- body, gone over to the void, gets up where they fell, with what was in their
-- bag. (What they had equipped stays with them; it only looks as if it had it too.)
-- It is weak, keeps to that place, and gives the things back when it is beaten.
-- world: none
--
-- A save needs the things, the place and what it looks like (main.luau, "dying").

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local people = require("people")
local items = require("items")
local gear = require("gear")
local combat = require("combat")
local walk = require("walk")
local stride = require("stride")
local foes = require("foes")
local flair = require("flair")
local I = items.I
local M = {}

combat.FOES.afterimage = true

local RISE = 1.9 -- the clip "rise"
local SIGHT, LEASH = 11, 24 -- how far it notices someone, and how far it goes from where it rose
local PACE = 2.7 -- slower than anyone walks
local REACH, LANDS, LONG, EVERY = 2, 0.68, 1.2, 2.1 -- its one blow, seen coming (the clip "strike")
local LIFE, HARM = 45, 8 -- a few blows, and nobody dies of one of its own
local STUCK = 4 -- seconds without a way before it steps through the void

local host = {}
-- h.playing(p): in the world, not at a menu. h.fell(p, pos, by): beaten, the things of p lie at pos.
function M.setup(h)
    host = h
end

local all = {} -- entity id -> after-image
M.all = all

-- Can one stand here at all? Not in water, nor where there is no floor.
function M.fits(pos)
    local floor = game.raycast({ x = pos.x, y = pos.y + 0.5, z = pos.z }, { x = 0, y = -1, z = 0 }, 3)
    local at = floor and { x = pos.x, y = floor.point.y + 0.02, z = pos.z }
    if not at or not combat.room(at) or game.voxel({ x = at.x, y = at.y + 0.4, z = at.z }) == "water" then
        return nil
    end
    return at
end

-- The best weapon among what they had on, and the armour.
local function look(stacks)
    local hand, best, armour = nil, 0, {}
    for _, s in stacks do
        local d = I[s.id]
        local worth = if d.class then 40 else d.damage or 0
        if worth > best then
            hand, best = s.id, worth
        end
        if d.part and not armour[d.part] then
            armour[d.part] = s.id
        end
    end
    return hand, armour
end

-- Themselves, gone over to the void: their hair and clothes, and what they had on.
local function dress(id, self, hand, armour)
    people.body(id, self.look, self.outfit, true, armour)
    gear.show(id, hand, armour, false, false, nil, nil, nil, people.head(self.look, armour[1], true, armour[2]))
end

-- `worn`: what they had on, for its looks alone. `again`: it was there already (a world opened again).
function M.raise(p, pos, worn, again)
    local hand, armour = look(worn)
    local id = game.spawn({
        kind = "afterimage", name = kit.name(p) .. "'s after-image", pos = pos, yaw = game.random(0, 359), rig = "shade_wayfarer",
        props = { max_hp = LIFE, hp = LIFE, owner = p },
    })
    if not id then
        return nil
    end
    game.set_movement({ walk = PACE, run = PACE, jump = 1.235 }, id)
    local self = { look = people.look(p), outfit = people.outfit(p) }
    dress(id, self, hand, armour)
    local now = game.time()
    all[id] = { id = id, p = p, home = pos, harm = HARM, self = self, hand = hand, armour = armour, next = 0, stay = now + (if again then 0.5 else RISE + 0.4), smoke = 0, seen = now }
    if not again then
        pcall(game.play, id, "rise")
        flair.effect("shadow_burst", { x = pos.x, y = pos.y + 0.5, z = pos.z })
        sound.at("shade_rise", pos, 0.5)
        game.after(RISE, function()
            if game.entity(id) then
                pcall(game.play, id, nil)
            end
        end)
    end
    return id
end

local function forget(w)
    all[w.id] = nil
    walk.halt(w)
    gear.forget(w.id)
end

-- Gone without a fight: its player leaves, or a new one takes its things over.
function M.drop(id)
    local w = all[id]
    if w then
        forget(w)
    end
    if game.entity(id) then
        game.remove(id)
    end
end

local halt = stride.halt
local function go(w, e, pos, near, pace, whom)
    return stride.go(w, e, pos, near, PACE * pace, whom)
end

-- No way there on foot (a wall, a pillar): it goes through the void.
local function through(w, e, prey)
    if stride.through(w, e, prey, w.home, LEASH) then
        w.stay = game.time() + 0.8 -- time to turn round
    end
end

local function find_prey(w, e, now)
    local best, prey = nil, nil
    for _, q in kit.players() do
        if host.playing(q.id) and not health.is_dead(q.id) and not game.prop(q.id, "hidden") and not game.hidden(q.id) then
            local d = kit.dist(q.pos, e.pos)
            local sight = if w.angry == q.id and now < w.angry_till then 40 else SIGHT
            if d < sight and kit.dist(q.pos, w.home) < LEASH and (not best or d < best) then
                best, prey = d, q
            end
        end
    end
    return prey, best
end

local function strike(w, e, prey, now)
    halt(w)
    w.next, w.stay = now + EVERY, now + LONG
    walk.face(w, prey.pos)
    sound.at("shade_voice", e.pos, 0.35)
    foes.blow(w.id, "strike", LONG, LANDS, function(at)
        sound.at("whoosh", at.pos, 0.3)
        local o = foes.still(at, prey.id, REACH + 0.35)
        if o then
            game.damage(prey.id, w.harm, w.id)
            flair.effect("shadow_hit", { x = o.pos.x, y = o.pos.y + 1, z = o.pos.z })
        end
    end)
end

local function think(w, now)
    local e = game.entity(w.id)
    if not e then
        forget(w)
        return
    end
    if now >= w.smoke then
        w.smoke = now + 0.7
        game.effect("shadow_trail", { x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z })
    end
    local ill = combat.status(w.id)
    if foes.stunned(w.id) or (ill and ill.root > now) then
        halt(w)
        return
    elseif now < w.stay then
        return
    end
    local prey, far = find_prey(w, e, now)
    if prey then
        w.seen = now
        if far < REACH and math.abs(prey.pos.y - e.pos.y) < 1.6 then
            w.lost = nil
            if now >= w.next then
                strike(w, e, prey, now)
            else
                halt(w)
                walk.face(w, prey.pos)
            end
            return
        end
        go(w, e, prey.pos, REACH * 0.7, if ill and ill.slow > now then ill.by else 1, prey.id)
        -- nearer than ever counts as a way
        if not w.lost or far < w.lost.far - 0.5 then
            w.lost = { far = far, at = now }
        elseif now - w.lost.at > STUCK then
            w.lost = nil
            through(w, e, prey)
        end
        return
    end
    w.lost = nil
    if kit.dist(e.pos, w.home) > 1.6 then
        if go(w, e, w.home, 1, 0.8) == "stuck" or now - w.seen > 25 then
            halt(w)
            game.move(w.id, w.home)
        end
    else
        halt(w)
        if now - w.seen > 6 then -- left alone it is whole again
            health.heal(w.id, 2)
        end
    end
end

local tick = 0
game.on("tick", function()
    tick += 1
    if next(all) then
        local now = game.time()
        for id, w in table.clone(all) do
            if (id + tick) % 6 == 0 then
                think(w, now)
            end
        end
    end
end)

kit.on("damage", function(id, _, by)
    local w = all[id]
    if w then
        halt(w) -- it may be thrown: where it lands the way is found anew
        w.stay = math.max(w.stay, game.time() + 0.4)
        if by and kit.is_player(by) then
            w.angry, w.angry_till = by, game.time() + 8
        end
    end
end)

kit.on("death", function(id, by)
    local w = all[id]
    if not w then
        return
    end
    local e = game.entity(id)
    forget(w)
    local pos = if e then e.pos else w.home
    sound.at("shade_die", pos, 0.5)
    local body = e and game.spawn({ kind = "corpse", pos = pos, yaw = e.yaw, rig = e.rig })
    if body then
        dress(body, w.self, w.hand, w.armour)
        pcall(game.play, body, "die")
        game.after(2, function()
            gear.forget(body)
            if game.entity(body) then
                flair.effect("shadow_burst", { x = pos.x, y = pos.y + 0.3, z = pos.z })
                game.remove(body)
            end
        end)
    end
    host.fell(w.p, pos, by)
end)

return M
