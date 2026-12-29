-- After-images: whoever falls in the wild leaves themselves behind. The same
-- body, gone over to the void, gets up where they fell, with their armour on
-- and all their things. It is weaker than they were, keeps to that place, and
-- gives everything back when it is beaten.
-- world: none
--
-- What it wears, holds and can do is read from the things it carries, so a
-- save needs only those and the place (main.luau, "dying").

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local heroes = require("heroes")
local items = require("items")
local gear = require("gear")
local combat = require("combat")
local walk = require("walk")
local foes = require("foes")
local flair = require("flair")
local I = items.I
local M = {}

combat.FOES.afterimage = true

local RISE = 1.9 -- the clip "rise"
local SIGHT, LEASH = 11, 24 -- how far it notices someone, and how far it goes from where it rose
local PACE = 2.7 -- slower than anyone walks
local REACH, LANDS, LONG, EVERY = 2, 0.68, 1.2, 2.1 -- its one blow, seen coming (the clip "strike")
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

-- The best weapon among the things, and the armour.
local function look(stacks)
    local hand, best, armour, pieces = nil, 0, {}, 0
    for _, s in stacks do
        local d = I[s.id]
        local worth = if d.class then 40 elseif d.equip then d.damage or 0 else 0
        if worth > best then
            hand, best = s.id, worth
        end
        if d.part and not armour[d.part] then
            armour[d.part] = s.id
            pieces += 1
        end
    end
    return hand, best, armour, pieces
end

-- `stacks`: the things it holds. `again`: it was there already (a world opened again).
function M.raise(p, pos, stacks, again)
    local hand, best, armour, pieces = look(stacks)
    local hp = 40 + 9 * pieces
    local id = game.spawn({
        kind = "afterimage", name = kit.name(p) .. "'s after-image", pos = pos, yaw = game.random(0, 359), rig = "shade_" .. heroes.of(p),
        props = { max_hp = hp, hp = hp, owner = p },
    })
    if not id then
        return nil
    end
    game.set_movement({ walk = PACE, run = PACE, jump = 1.235 }, id)
    gear.show(id, hand, armour, false, false)
    local now = game.time()
    all[id] = { id = id, p = p, home = pos, harm = math.clamp(math.floor(best * 0.3), 6, 14), hand = hand, armour = armour, next = 0, stay = now + (if again then 0.5 else RISE + 0.4), smoke = 0, seen = now }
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

local function clip(w, name)
    if w.clip ~= name then
        w.clip = name
        pcall(game.play, w.id, name)
    end
end

local function halt(w)
    walk.halt(w)
    if w.after then
        game.stop(w.id)
        w.after = nil
    end
    clip(w, nil)
end

-- Over open land by walk.luau; in caves and houses by the engine (as companion.luau does).
local function go(w, e, pos, near, pace, whom)
    local from_y = walk.height(math.floor(e.pos.x), math.floor(e.pos.z))
    local to_y = walk.height(math.floor(pos.x), math.floor(pos.z))
    if from_y and to_y and math.abs(from_y - e.pos.y) < 1.5 and math.abs(to_y - pos.y) < 4 then
        if w.after then
            game.stop(w.id)
            w.after = nil
        end
        local how = walk.go(w, e, pos, near, PACE * pace, 1300)
        clip(w, if how == "walking" then "walk" else nil)
        return how
    end
    walk.halt(w)
    if w.after ~= (whom or 0) or not game.walking(w.id) then
        w.after = whom or 0
        clip(w, nil)
        if whom then
            pcall(game.follow, w.id, whom, near, { later = true })
        else
            pcall(game.walk_to, w.id, pos, { later = true })
        end
    end
    return "walking"
end

-- No way there on foot (a wall, a pillar): it goes through the void and comes
-- out beside them, on a floor if there is one, else hanging in the air.
local function through(w, e, prey)
    local spot = nil
    for k = 0, 7 do
        local a = k * math.pi / 4
        local at = combat.beyond(prey.pos, { x = math.cos(a), y = 0, z = math.sin(a) }, 1.5)
        if at and kit.dist(at, prey.pos) > 0.9 and kit.dist(at, w.home) < LEASH then
            local floor = game.raycast({ x = at.x, y = at.y + 0.3, z = at.z }, { x = 0, y = -1, z = 0 }, 0.8)
            spot = if floor or not spot then at else spot
            if floor then
                break
            end
        end
    end
    if spot then
        halt(w)
        flair.effect("shadow_burst", { x = e.pos.x, y = e.pos.y + 0.8, z = e.pos.z })
        game.move(w.id, spot)
        flair.effect("shadow_burst", { x = spot.x, y = spot.y + 0.8, z = spot.z })
        sound.at("shade_rise", spot, 0.35)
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
        gear.show(body, w.hand, w.armour, false, false)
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
