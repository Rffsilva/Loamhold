-- What the class skills are made of: who can be hit, stuns and slows, damage
-- over time, shields, buffs, dashes, ground that burns, beams and bolts.
-- world: none

local kit = require("kit/core")
local trees = require("trees")
local health = require("kit/health")
local npc = require("kit/npc")

local C = {}

local FOES = { gloomling = true, rattler = true, puffcap = true, warden = true, dummy = true }
C.FOES = FOES
C.FIXED = { nest = true, void_gate = true, void_ladder = true, void_hurler = true } -- foes that stand in one place whatever strikes them

local function at(e, up)
    return { x = e.pos.x, y = e.pos.y + (up or 1), z = e.pos.z }
end
C.at = at

local function unit(x, y, z)
    local l = math.sqrt(x * x + y * y + z * z)
    if l < 1e-6 then
        return { x = 1, y = 0, z = 0 }
    end
    return { x = x / l, y = y / l, z = z / l }
end
C.unit = unit

local flair = require("flair")
local people = require("people")

local function flat(v)
    return unit(v.x, 0, v.z)
end
C.flat = flat

local function foe(id)
    local e = id and game.entity(id)
    return if e and FOES[e.kind] then e else nil
end
C.foe = foe

-- The name and health (0 to 100) at the top of a player's screen; no name: nothing there. Further
-- down while the bar of a raid is in that place (C.low, set by raid.luau).
C.low = {}
C.boss = {} -- player -> true while the big bar of a boss is up (set by bosses.luau): it has the name and health already
function C.show_foe(p, name, hp)
    local at, other = "foe", "foe2"
    if C.low[p] then
        at, other = other, at
    end
    game.ui_set(p, at, name)
    game.ui_set(p, at .. "_hp", if name then hp else nil)
    game.ui_set(p, other, nil)
    game.ui_set(p, other .. "_hp", nil)
end

---------------------------------------------------------------- pictures

local function cubes(name, pos, radius, n)
    for k = 1, n or 10 do
        local a = k / (n or 10) * math.pi * 2
        game.effect(name, { x = pos.x + math.cos(a) * radius, y = pos.y + 0.15, z = pos.z + math.sin(a) * radius })
    end
end

function C.ring(name, pos, radius, n)
    cubes(name, pos, radius, n)
    flair.wave(name, pos, radius)
end

function C.beam(name, from, to, step)
    flair.beam(name, from, to)
    local d = kit.dist(from, to)
    local n = math.clamp(math.ceil(d / (step or 0.8)), 1, 24)
    for k = 1, n do
        local t = k / n
        game.effect(name, { x = from.x + (to.x - from.x) * t, y = from.y + (to.y - from.y) * t, z = from.z + (to.z - from.z) * t })
    end
end

---------------------------------------------------------------- a player in a fight

local mine = {} -- player -> { buffs, soft, dash, channel }

function C.of(p)
    local m = mine[p]
    if not m then
        m = { buffs = {}, soft = 0, seen = 0 }
        mine[p] = m
    end
    return m
end

function C.forget(p)
    mine[p] = nil
end

-- How much harder this player hits than anyone (the fighter's tree).
function C.power(p)
    local k = trees.power(p)
    for _, b in C.of(p).buffs do
        k *= b.might or 1
    end
    return k
end

-- A stat of the fighter's tree: "str", "agi", "int" or "spi", in points. `stats` in C.of(p)
-- stands in for the tree where there is one (the simulator).
function C.stat(p, id)
    local own = C.of(p).stats
    return own and own[id] or trees.rank(p, id)
end

-- How much faster someone strikes and their skills come back (the earth totem's drums).
function C.haste(p)
    local k = 1
    for _, b in C.of(p).buffs do
        k *= b.haste or 1
    end
    return k
end

---------------------------------------------------------------- critical blows

-- Not a coin thrown each time: a bag of blows with one critical in it. At 10% that is one of
-- ten; every blow that is none makes the next one likelier (1 in 9, 1 in 8...), and a critical
-- fills the bag again. The weapon's glow shows how likely it is. Only what a player does
-- themselves counts, once each: a click or a cast that can be critical (shaman.luau).
C.CRIT = 1.75 -- times the damage or the healing
local CHANCE, BY_AGILITY = 0.1, 0.02

-- What armour gives (items.SETS), the pieces together: "sooner", "crit" or "threat". main.luau
-- says what is worn.
function C.armour(p, what)
    local worn, n = C.of(p).armour, 0
    for _, b in C.of(p).buffs do
        n += if type(b[what]) == "number" then b[what] else 0 -- (a wonder's gift)
    end
    return (worn and worn[what] or 0) + n
end

-- How likely the first blow of the bag is.
function C.crit_first(p)
    return CHANCE + BY_AGILITY * C.stat(p, "agi") + C.armour(p, "crit")
end

function C.crit_chance(p)
    local first = C.crit_first(p)
    local left = 1 - (C.of(p).dull or 0) * first
    return if left <= first then 1 else first / left
end

-- 1, or C.CRIT when this one is critical.
function C.crit(p)
    local m = C.of(p)
    if game.random() < C.crit_chance(p) then
        m.dull = 0
        m.crit_at = game.time()
        return C.CRIT
    end
    m.dull = (m.dull or 0) + 1
    return 1
end

-- No harm from falling for a while (after a leap).
function C.soften(p, seconds)
    local m = C.of(p)
    m.soft = math.max(m.soft, game.time() + seconds)
end

function C.is_soft(p)
    return C.of(p).suited or C.of(p).soft > game.time()
end

local WALK, RUN, JUMP, GRAVITY = 4.4, 6.4, 1.235, 24
local WEARY = 1.16 -- the highest jump when out of breath (stamina.luau). The ticks take 0.12 off: below 1.13 no block is climbed

local function body(p)
    if not kit.is_player(p) then
        return -- (an ally that is no player keeps its own pace)
    end
    local m = C.of(p)
    local base = m.base or {}
    local speed, hidden, light, dark = 1 + 0.04 * trees.rank(p, "feet"), nil, nil, nil
    local jump, gravity = base.jump or JUMP, base.gravity or GRAVITY
    for _, b in m.buffs do
        speed *= b.speed or 1
        jump = (b.jump or jump) * (b.lift or 1)
        gravity = b.gravity or gravity
        hidden = hidden or b.hidden
        light = light or b.light
        dark = dark or b.dark
    end
    if m.dash then
        speed, jump = 0, 0 -- the dash carries them
    end
    if m.weary and not light then
        jump = math.min(jump, WEARY)
    end
    if speed == 1 and not m.weary and jump == JUMP and gravity == GRAVITY and not next(base) and not m.air then
        game.set_movement(nil, p)
    else
        local walk = base.walk or WALK
        game.set_movement({ walk = walk * speed, run = (if m.weary then walk else base.run or RUN) * speed, jump = jump, gravity = gravity, step = base.step, air_accel = m.air }, p)
    end
    game.set_prop(p, "hidden", hidden or dark)
    -- unseen for real: other players and bots no longer see the body
    if hidden then
        game.hide(p)
    elseif game.hidden(p) then
        game.show(p)
    end
end

C.refresh = body -- after a change in the trees

-- How someone moves before any buffs: { walk, run, jump, gravity, step }, or
-- nil for the usual (see suits.luau).
function C.base(p, moves)
    C.of(p).base = moves
    body(p)
end

-- Fly a player at the velocity v, called every tick. A push the player's own
-- machine knows of (game.set_motion), so the picture glides: a new launch each
-- tick would come as a surprise to it, and the view would shake. Gravity goes
-- on as ever. loose: the walking keys still pull at the speed.
function C.drive(p, v, loose)
    local m, now = C.of(p), game.motion(p)
    if not now then
        return
    end
    local air = if loose then nil else 0
    if m.air ~= air then
        m.air = air
        body(p)
    end
    m.driven = true
    local w, g = now.velocity, game.movement(p).gravity
    local a = { x = (v.x - w.x) * 30, y = (v.y - w.y) * 30 - g, z = (v.z - w.z) * 30 }
    if now.on_ground or a.x * a.x + a.y * a.y + a.z * a.z > 190 * 190 then
        game.launch(p, v)
        a = { x = 0, y = -g, z = 0 }
    end
    game.set_motion(p, { gravity = 0, accel = a })
end

function C.undrive(p)
    local m = mine[p]
    if m and m.driven then
        m.driven, m.air = nil, nil
        if game.entity(p) then
            game.set_motion(p, nil)
            body(p)
        end
    end
end

-- b: label, and any of cut (share of damage taken away), immune (to blows), untouched (nothing at all hurts), hidden,
-- light (jumps as high as `lift` says, also when out of breath),
-- dark (foes can't see them, also when they strike; others do), flat (more damage with every blow), dmg (times, skills only), might (times, everything), leech (share of damage healed), speed (times), jump, lift (times the jump), gravity,
-- regen (health a second), shield (damage it takes), charges (blows it
-- softens), thorns (slows who strikes), haste (times), breath (stamina.luau: 1 is twice as fast back), guard (fn(by): true
-- when this blow is stopped), arm, rig, claws, on_end, form (a model drawn in place of the whole body and all it wears:
-- people.form), view (seen from outside meanwhile: { far, up, side }, aim.luau).
-- The one form they are drawn in, or their own body: what is seen from outside goes before the others.
local function reform(p)
    local form, first = nil, false
    for _, b in C.of(p).buffs do
        if b.form and not first then
            form, first = b.form, b.view ~= nil
        end
    end
    people.form(p, form)
    return form ~= nil
end

function C.buff(p, key, seconds, b)
    C.unbuff(p, key)
    b.ends = game.time() + seconds
    C.of(p).buffs[key] = b
    if b.form then
        reform(p)
    elseif b.rig then
        game.rig(p, b.rig)
    end
    body(p)
end

function C.unbuff(p, key)
    local m = C.of(p)
    local b = m.buffs[key]
    if b then
        m.buffs[key] = nil
        if game.entity(p) then
            local formed = b.form ~= nil and reform(p)
            if (b.rig or b.form) and not formed then
                if m.rig then
                    game.rig(p, m.rig)
                else
                    people.own_body(p)
                end
            end
            body(p)
            if b.on_end then
                b.on_end()
            end
        end
    end
end

function C.unbuff_all(p)
    for key in table.clone(C.of(p).buffs) do
        C.unbuff(p, key)
    end
end

function C.shape(p)
    for _, b in C.of(p).buffs do
        if b.claws then
            return b
        end
    end
    return nil
end

-- What reaches a player: shields and stances first.
health.filter(function(id, amount, by)
    local m = mine[id]
    if not m then
        local e = game.entity(id)
        if e and e.kind == "dummy" then
            -- the practice dummy never falls
            return math.min(amount, health.get(id) - 1)
        end
        return nil
    end
    for _, b in m.buffs do
        if b.untouched then
            return 0
        end
    end
    if not by or by == id then
        return nil -- hunger, drowning and falls are your own business
    end
    if C.misses(by) then
        return 0
    end
    for key, b in table.clone(m.buffs) do
        if b.immune or (b.guard and amount > 0 and b.guard(by)) then
            amount = 0
        end
        amount *= 1 - (b.cut or 0)
        if b.charges and amount > 0 then
            amount *= 0.25
            b.charges -= 1
            local e = game.entity(id)
            game.effect("bone_hit", at(e))
            if b.charges <= 0 then
                C.unbuff(id, key)
            end
        end
        if b.thorns and foe(by) then
            C.slow(by, 3, 0.4)
            game.effect("frost_hit", at(game.entity(by)))
        end
        if b.shield and amount > 0 then
            local k = math.min(amount, b.shield)
            b.shield -= k
            amount -= k
            game.effect(b.fx or "holy_hit", at(game.entity(id)))
            if b.shield <= 0 then
                C.unbuff(id, key)
            end
        end
    end
    if amount > 0 and m.gain then
        m.gain(amount * 0.5)
    end
    return amount
end)

-- Hurt a foe with a skill (crit: it was a critical one). Returns true if that ended it.
function C.hurt(p, id, amount, fx, crit)
    local e = game.entity(id)
    if not e or (not FOES[e.kind] and e.kind ~= "animal") or game.hidden(id) then
        return false
    end
    local m = C.of(p)
    local leech, flat = 0, 0
    amount *= C.power(p)
    for key, b in table.clone(m.buffs) do
        amount *= b.dmg or 1
        leech += b.leech or 0
        flat += b.flat or 0
        if b.hidden then
            C.unbuff(p, key) -- striking gives you away
        end
    end
    amount += flat
    m.target, m.seen = id, game.time()
    if fx then
        flair.effect(fx, at(e))
    end
    if leech > 0 then
        health.heal(p, amount * leech)
    end
    C.critical = crit -- for whoever shows the number (feel.luau)
    local ended = game.damage(id, amount, p) == true
    C.critical = nil
    if crit then
        game.flare("sh_crit", at(e))
    end
    return ended
end

function C.heal(p, amount, fx)
    local e = game.entity(p)
    if e and not health.is_dead(p) then
        if C.on_heal then
            C.on_heal(p)
        end
        health.heal(p, amount * (1 + (C.power(p) - 1) * 0.6))
        flair.effect(fx or "heal_aura", e.pos)
    end
end

-- In the fighting simulator (arena.luau): the allies who fight along, and the dummies there to be healed.
C.allies = function()
    return {}
end
C.hurt_dummies = C.allies

-- The player and friends close by (or close to `pos`); allies too, so a heal for friends reaches them.
function C.friends(p, radius, pos)
    local e, list = game.entity(p), {}
    pos = pos or (e and e.pos)
    if not pos then
        return list
    end
    for _, q in kit.players() do
        if not health.is_dead(q.id) and kit.dist(q.pos, pos) <= radius then
            table.insert(list, q.id)
        end
    end
    for _, others in { C.allies(), C.hurt_dummies() } do
        for _, o in others do
            if kit.dist(o.pos, pos) <= radius then
                table.insert(list, o.id)
            end
        end
    end
    return list
end

---------------------------------------------------------------- finding what to hit

function C.around(pos, radius)
    local list = {}
    for _, id in game.hit_sphere({ x = pos.x, y = pos.y + 0.8, z = pos.z }, radius) do
        if foe(id) then
            table.insert(list, id)
        end
    end
    return list
end

-- Foes in front: within range and within `wide` (cosine) of the aim.
function C.cone(pos, aim, range, wide)
    local list = {}
    local f = flat(aim)
    for _, id in C.around(pos, range) do
        local e = game.entity(id)
        local to = flat({ x = e.pos.x - pos.x, z = e.pos.z - pos.z })
        if to.x * f.x + to.z * f.z >= wide or kit.dist(e.pos, pos) < 1.2 then
            table.insert(list, id)
        end
    end
    return list
end

-- What the player means: what is under the crosshair, or the foe nearest to it.
function C.target(p, aim, eye, range)
    local pass = { p }
    for _, id in game.entities("companion") do
        table.insert(pass, id)
    end
    for _, id in game.entities("ally") do
        table.insert(pass, id)
    end
    for _, id in game.entities("totem") do
        table.insert(pass, id)
    end
    local hit = game.hit_scan(eye, aim, range, pass)
    if hit and hit.id then
        local e = game.entity(hit.id)
        if e and (FOES[e.kind] or e.kind == "animal") then
            return hit.id, e
        end
    end
    local best, best_dot
    for id, e in C.foes_near(eye, range) do
        local to = unit(e.pos.x - eye.x, e.pos.y + 0.8 - eye.y, e.pos.z - eye.z)
        local dot = to.x * aim.x + to.y * aim.y + to.z * aim.z
        local need = if kit.dist(e.pos, eye) < 4 then 0.75 else 0.94
        if dot > need and (not best or dot > best_dot) and game.can_see(p, id) then
            best, best_dot = id, dot
        end
    end
    if best then
        return best, game.entity(best)
    end
    return nil
end

function C.foes_near(pos, range)
    local list = {}
    for kind in FOES do
        for _, id in game.near(pos, range, kind) do
            list[id] = game.entity(id)
        end
    end
    return list
end

-- Where the player looks, on the ground, at most `range` away.
function C.spot(p, aim, eye, range)
    local _, e = C.target(p, aim, eye, range)
    if e then
        return { x = e.pos.x, y = e.pos.y, z = e.pos.z }
    end
    local hit = game.raycast(eye, aim, range)
    local pos = if hit then hit.point else { x = eye.x + aim.x * range, y = eye.y + aim.y * range, z = eye.z + aim.z * range }
    local down = game.raycast({ x = pos.x - aim.x * 0.3, y = pos.y + 0.6, z = pos.z - aim.z * 0.3 }, { x = 0, y = -1, z = 0 }, 30)
    return if down then down.point else pos
end

---------------------------------------------------------------- stuns, roots, slows, fear, poison

local ill = {} -- foe -> { stun, root, slow, by, fear, dots }

-- What a foe suffers now (its stun, root, slow, by, fear), or nil.
function C.status(id)
    return ill[id]
end

-- Foes that are not moved by the engine (zombies.luau) are thrown by this:
-- it returns true when it took care of one.
C.mover = nil
local function launch(id, v)
    if not (C.mover and C.mover(id, v)) then
        game.launch(id, v)
    end
end

local function of(id)
    local s = ill[id]
    if not s then
        s = { fx = "stars", stun = 0, root = 0, slow = 0, by = 1, fear = 0, dots = {} }
        ill[id] = s
    end
    return s
end

-- Stuns, roots and slows are the engine's movement effects: they multiply
-- with each other and leave a boss's own size and pace alone.
local function set_moves(id, s)
    if not game.entity(id) then
        return
    end
    local now = game.time()
    for _, k in { "stun", "root", "slow" } do
        if s[k] > now then
            local left = s[k] - now
            local how = if k == "stun" then { stun = true } elseif k == "root" then { speed = 0, jump = 0 } else { speed = s.by }
            -- things that do not walk (a sapling, a root) have no pace to change
            pcall(game.movement_effect, id, k, how, left)
        end
    end
end

local function length(id, seconds)
    local kind = game.entity(id).kind
    return if kind == "warden" then seconds * 0.4 elseif kind == "boss" then seconds * 0.25 else seconds
end

function C.stun(id, seconds, fx)
    local e = foe(id)
    if e then
        local s = of(id)
        s.stun = math.max(s.stun, game.time() + length(id, seconds))
        s.fx = fx or "stars"
        game.set_prop(id, "busy_until", math.max(s.stun, s.fear))
        game.stop(id)
        set_moves(id, s)
        game.effect(s.fx, at(e, 1.6))
    end
end

function C.root(id, seconds)
    if foe(id) then
        local s = of(id)
        s.root = math.max(s.root, game.time() + length(id, seconds))
        set_moves(id, s)
    end
end

function C.slow(id, seconds, by)
    if foe(id) then
        local s = of(id)
        s.slow, s.by = game.time() + seconds, by
        set_moves(id, s)
    end
end

function C.fear(id, from, seconds)
    local e = foe(id)
    if not e or e.kind == "dummy" or C.FIXED[e.kind] then
        return
    end
    if e.kind == "zombie" then
        C.slow(id, seconds, 0.3) -- the dead know no fear, but they shrink back
        C.throw(id, from, 6, 3)
        return
    end
    if e.kind == "warden" or e.kind == "boss" then
        C.slow(id, seconds, 0.5)
        return
    end
    local s = of(id)
    s.fear = game.time() + seconds
    game.set_prop(id, "busy_until", math.max(s.stun, s.fear))
    game.stop(id)
    local away = flat({ x = e.pos.x - from.x, z = e.pos.z - from.z })
    for _, far in { 12, 7, 4 } do
        local x, z = e.pos.x + away.x * far, e.pos.z + away.z * far
        local y = game.ground(x, z)
        if y and math.abs(y - e.pos.y) < 6 then
            local ok, found = pcall(game.walk_to, id, { x = x, y = y, z = z }, { run = true })
            if ok and found then
                break
            end
        end
    end
end

-- Foes go after p for a while, whoever is nearer (the avatar of earth). Every script that
-- chooses whom a foe goes for asks C.taunted; those of the kits turn to whoever strikes them.
function C.taunt(id, p, seconds)
    local e = foe(id)
    if e and e.kind ~= "dummy" and not C.FIXED[e.kind] then
        local s = of(id)
        local new = C.taunted(id) ~= p
        s.taunt, s.taunt_till = p, game.time() + seconds
        if not new then
            return
        end
        if e.kind == "rattler" then
            npc.alert(id, p)
        else
            kit.emit("damage", id, 0, p, health.get(id))
        end
    end
end

-- The player who called this foe out, or nil.
function C.called(id)
    local s = ill[id]
    local p = s and s.taunt
    return if p and s.taunt_till > game.time() and game.entity(p) and not health.is_dead(p) then p else nil
end

-- Threat: what a player's blows are worth to a foe when it chooses whom to go for. Metal armour
-- makes them worth more. Bosses count it for everyone (bosses.luau). Other foes go for whoever is
-- near, as ever, until someone in metal hurts them: then for that player, as long as nobody else's
-- threat is higher and the blows go on.
local HOLDS, FAR = 8, 30 -- seconds since the last blow, metres
local dims = {} -- foe -> { sum, by = { key -> { share, ends } } }
local drawn = {} -- foe -> { by = { player -> threat }, last = { player -> when }, to }

function C.threat(p, amount)
    return amount * (1 + C.armour(p, "threat"))
end

local function drawn_to(id)
    local d = drawn[id]
    if not d then
        return nil
    end
    local best, top = nil, 0
    local e, now = game.entity(id), game.time()
    for p, n in d.by do
        local o = game.entity(p)
        if not e or not o or health.is_dead(p) or now - d.last[p] > HOLDS or kit.dist(o.pos, e.pos) > FAR then
            d.by[p], d.last[p] = nil, nil
        elseif n * (if d.to == p then 1.15 else 1) > top then
            best, top = p, n * (if d.to == p then 1.15 else 1)
        end
    end
    if not best then
        drawn[id] = nil
        return nil
    end
    d.to = best
    return if C.armour(best, "threat") > 0 then best else nil
end

-- The player this foe has to go after now (called out, or drawn by metal armour), or nil.
function C.taunted(id)
    return C.called(id) or drawn_to(id)
end

-- Foes lose track of p: nobody is after them any more, until they are seen or strike again.
function C.lose(p)
    for _, d in drawn do
        d.by[p], d.last[p] = nil, nil
    end
    for _, s in ill do
        if s.taunt == p then
            s.taunt, s.taunt_till = nil, 0
        end
    end
end

-- Can foes not see p now (a rogue unseen, someone in smoke)? For all that picks whom to go after.
function C.hidden(p)
    return game.prop(p, "hidden") == true or game.hidden(p) == true
end

-- The walkers of the kit turn to whoever strikes them: tell them who it is instead.
local TURN = { gloomling = true, puffcap = true, warden = true, rattler = true }
local telling = false
kit.on("damage", function(id, amount, by)
    if telling or amount <= 0 or not by or not kit.is_player(by) or kit.is_player(id) then
        return
    end
    local d = drawn[id]
    if not d and C.armour(by, "threat") <= 0 then
        return -- (nobody in metal: no need to count)
    end
    d = d or { by = {}, last = {} }
    drawn[id] = d
    d.by[by], d.last[by] = (d.by[by] or 0) + C.threat(by, amount), game.time()
    local to = C.taunted(id)
    if to and to ~= by then
        local e = game.entity(id)
        if d.told ~= to then
            d.told = to
            game.track("drew_foe", to)
        end
        if e and TURN[e.kind] then
            game.after(0, function()
                if game.entity(id) and game.entity(to) then
                    telling = true
                    if e.kind == "rattler" then
                        npc.alert(id, to)
                    else
                        kit.emit("damage", id, 0, to, health.get(id))
                    end
                    telling = false
                end
            end)
        end
    end
end)
kit.on("death", function(id)
    drawn[id], dims[id] = nil, nil
end)

-- A wound that goes on: `total` damage in `seconds`, once a second.
function C.dot(p, id, key, total, seconds, fx, more)
    if game.entity(id) then
        local m = more or {}
        of(id).dots[key] = { by = p, left = seconds, each = total / seconds, fx = fx, next = game.time() + 1, leech = m.leech or 0, on_death = m.on_death }
    end
end

-- Throw a foe: `speed` away from a place, `up` into the air.
function C.throw(id, from, speed, up)
    local e = foe(id)
    if e and e.kind ~= "dummy" and not C.FIXED[e.kind] then
        local k = if e.kind == "warden" then 0.3 else 1
        local away = flat({ x = e.pos.x - from.x, z = e.pos.z - from.z })
        launch(id, { x = away.x * speed * k, y = up * k, z = away.z * speed * k })
    end
end

-- Bosses: what drags and holds the others does not move them.
function C.heavy(id)
    local e = game.entity(id)
    return e == nil or e.kind == "boss" or e.kind == "warden" or e.kind == "dummy" or C.FIXED[e.kind] == true
end

-- What a drag or a wave has hold of does not walk or strike meanwhile. No stars: it is not stunned.
function C.sweep(id, seconds)
    if foe(id) then
        local s = of(id)
        local till = game.time() + seconds
        s.swept = till
        s.stun = math.max(s.stun, till)
        game.set_prop(id, "busy_until", math.max(s.stun, s.fear))
    end
end

-- Drag a foe over the ground towards a place, again and again while something pulls at it.
function C.drag(id, to, speed)
    local e = foe(id)
    if e and not C.heavy(id) then
        local x, z = to.x - e.pos.x, to.z - e.pos.z
        local far = math.sqrt(x * x + z * z)
        local k = math.min(speed, far * 4) / math.max(far, 0.01) -- (it does not shoot past the middle)
        game.stop(id)
        C.sweep(id, 0.35)
        launch(id, { x = x * k, y = 3.2, z = z * k })
    end
end

-- A share of a foe's blows and shots comes to nothing for a while (an assassin's smoke, the mark of
-- Leech). No luck: with a half it is every second one. Bosses lose half as much.
function C.dim(id, key, share, seconds)
    if foe(id) then
        local d = dims[id] or { sum = 0, by = {} }
        dims[id] = d
        d.by[key] = { share = share, ends = game.time() + seconds }
    end
end

function C.misses(id)
    local d = dims[id]
    if not d then
        return false
    end
    local share, now = 0, game.time()
    for key, b in d.by do
        if b.ends < now then
            d.by[key] = nil
        else
            share += b.share
        end
    end
    local e = game.entity(id)
    if share == 0 or not e then
        dims[id] = nil
        return false
    end
    d.sum += math.min(share, 0.7) * (if e.kind == "boss" or e.kind == "warden" then 0.5 else 1)
    if d.sum < 1 then
        return false
    end
    d.sum -= 1
    game.effect("poof", at(e, 1.4))
    return true
end

-- Pull a foe through the air to a place.
function C.pull(id, to)
    local e = foe(id)
    if not e or e.kind == "dummy" or e.kind == "warden" or C.FIXED[e.kind] then
        return
    end
    local d = kit.dist(e.pos, to)
    local t = math.clamp(d / 22, 0.3, 0.9)
    game.stop(id)
    launch(id, { x = (to.x - e.pos.x) / t, y = math.clamp((to.y - e.pos.y) / t + 0.5 * GRAVITY * t, 2, 25), z = (to.z - e.pos.z) / t })
    local s = of(id)
    s.stun = math.max(s.stun, game.time() + t + 0.8)
    game.set_prop(id, "busy_until", s.stun)
end

local function suffer(id, s, now)
    for key, d in s.dots do
        if now >= d.next then
            d.next += 1
            d.left -= 1
            local e = game.entity(id)
            local amount = d.each * C.power(d.by)
            game.effect(d.fx, at(e))
            if d.leech > 0 then
                health.heal(d.by, amount * d.leech)
            end
            if d.left <= 0 then
                s.dots[key] = nil
            end
            local ended = game.damage(id, amount, d.by) == true
            if ended then
                if d.on_death then
                    d.on_death(e)
                end
                return
            end
        end
    end
end

game.every(0.2, function()
    local now = game.time()
    for id, s in ill do
        local e = game.entity(id)
        if not e then
            ill[id] = nil
        else
            suffer(id, s, now)
            if not game.entity(id) then
                ill[id] = nil
            else
                if s.stun > math.max(now, s.swept or 0) and (s.star or 0) < now then
                    s.star = now + 0.7
                    game.effect(s.fx, at(e, 1.6))
                end
                local sick = math.max(s.stun, s.root, s.slow, s.taunt_till or 0)
                if sick < now and s.fear < now and not next(s.dots) then
                    ill[id] = nil
                end
            end
        end
    end
end)

function C.ailing(id)
    local s = ill[id]
    if not s then
        return nil
    end
    local now = game.time()
    return if s.stun > now then "stunned" elseif s.fear > now then "afraid" elseif s.root > now then "held" elseif s.slow > now then "slowed" elseif next(s.dots) then "wounded" else nil
end

---------------------------------------------------------------- bolts

C.hostile = {} -- shots of foes in the air (id -> true), written by whoever lets one off: a totem of air catches them

local shots = {}

-- spec: from, dir, speed, gravity, model, life, trail (effect), radius;
-- on_hit(target or nil, pos).
function C.shoot(p, spec, on_hit, hops)
    local id = game.shoot({
        from = spec.from, dir = spec.dir, speed = spec.speed or 30, gravity = spec.gravity or 0, owner = p, life = spec.life or 2,
        radius = spec.radius or 0.3, model = spec.model, effect = spec.fx or "steel_hit", sound = "",
    })
    if id then
        shots[id] = { p = p, spec = spec, on_hit = on_hit, ends = game.time() + (spec.life or 2) + 0.5, hops = hops or 0 }
    end
    return id
end

game.on("projectile_hit", function(hit)
    local s = shots[hit.id]
    if not s then
        return
    end
    shots[hit.id] = nil
    local e = hit.target and game.entity(hit.target)
    if e and (e.is_player or e.kind == "companion" or e.kind == "ally" or e.kind == "oath" or e.kind == "totem") and s.hops < 3 then
        -- friends do not stop it
        local d = unit(s.spec.dir.x, s.spec.dir.y, s.spec.dir.z)
        local again = table.clone(s.spec)
        again.from = { x = hit.pos.x + d.x * 1.3, y = hit.pos.y + d.y * 1.3, z = hit.pos.z + d.z * 1.3 }
        C.shoot(s.p, again, s.on_hit, s.hops + 1)
        return
    end
    s.on_hit(if e and (FOES[e.kind] or e.kind == "animal") then hit.target else nil, hit.pos)
end)

---------------------------------------------------------------- ground that does something

local zones = {}

-- z: pos, radius, seconds, every, fx, tick(), on_end()
function C.zone(z)
    z.ends, z.next, z.show = game.time() + z.seconds, 0, 0
    table.insert(zones, z)
    return z
end

---------------------------------------------------------------- dashes and everything by the tick

-- Move a player fast along dir for a while. step(pos) runs each tick. The
-- engine carries them (see C.drive), so the view does not shake.
function C.dash(p, dir, speed, seconds, step, done)
    local d, m = flat(dir), C.of(p)
    C.undrive(p)
    local up = if dir.y and dir.y > 0.2 then dir.y * speed else 0
    m.dash = { x = d.x * speed, z = d.z * speed, ends = game.time() + seconds, step = step, done = done, speed = speed }
    body(p)
    game.launch(p, { x = 0, y = 0, z = 0 })
    game.set_motion(p, { velocity = { x = d.x * speed, y = up - 0.8, z = d.z * speed }, gravity = 0 })
    C.soften(p, seconds + 1.5)
end

-- fn() every `every` seconds, `times` times, as long as the player stands
-- and holds the same weapon.
function C.channel(p, times, every, fn)
    C.of(p).channel = { left = times, every = every, next = 0, fn = fn }
end

function C.stop_dash(p)
    local m = C.of(p)
    if m.dash then
        m.dash = nil
        if game.entity(p) then
            game.set_motion(p, nil)
            body(p)
        end
    end
end

local function end_dash(p, m, e)
    local d = m.dash
    C.stop_dash(p)
    game.launch(p, { x = d.x * 0.15, y = 0, z = d.z * 0.15 })
    if d.done then
        d.done(e.pos)
    end
end
C.end_dash = end_dash

game.on("tick", function(dt)
    local now = game.time()
    for p, m in mine do
        local e = game.entity(p)
        if e and health.is_dead(p) then
            C.stop_dash(p)
            m.channel = nil
        elseif e then
            local d = m.dash
            if d then
                if now >= d.ends or (d.step and d.step(e.pos) == false) then
                    end_dash(p, m, e)
                else
                    -- a ledge one block high is jumped
                    local went = if d.last then kit.dist({ x = d.last.x, y = 0, z = d.last.z }, { x = e.pos.x, y = 0, z = e.pos.z }) else 1
                    d.last = e.pos
                    d.slow = if went < d.speed * dt * 0.3 then (d.slow or 0) + 1 else 0
                    if d.slow >= 2 and not d.hop then
                        d.hop = 4
                    end
                    if d.hop and d.hop > 0 then
                        d.hop -= 1
                        game.launch(p, { x = 0, y = if d.hop > 0 then 9.3 else 0, z = 0 })
                    end
                end
            end
            local c = m.channel
            if c and now >= c.next then
                c.next = now + c.every
                c.left -= 1
                if c.fn(e) == false or c.left <= 0 then
                    m.channel = nil
                end
            end
            for key, b in table.clone(m.buffs) do
                if now >= b.ends then
                    C.unbuff(p, key)
                elseif b.regen and now >= (b.beat or 0) then
                    b.beat = now + 1
                    health.heal(p, b.regen)
                end
            end
        end
    end
    for id, s in shots do
        if now > s.ends then
            shots[id] = nil
        elseif s.spec.trail and game.tick() % 2 == 0 then
            local e = game.entity(id)
            if e then
                game.effect(s.spec.trail, e.pos)
            end
        end
    end
    for i = #zones, 1, -1 do
        local z = zones[i]
        if now >= z.ends or z.over then
            table.remove(zones, i)
            if z.on_end then
                z.on_end()
            end
        else
            if z.fx and now >= z.show then -- (without fx the caller draws it)
                z.show = now + 0.5
                cubes(z.fx, z.pos, z.radius, math.ceil(z.radius * 2.5))
                for _ = 1, 3 do
                    local a, r = game.random() * 6.28, game.random() * z.radius
                    game.effect(z.fx, { x = z.pos.x + math.cos(a) * r, y = z.pos.y + 0.1, z = z.pos.z + math.sin(a) * r })
                end
            end
            if now >= z.next then
                z.next = now + (z.every or 1)
                z.tick(z)
            end
        end
    end
end)

---------------------------------------------------------------- standing somewhere else at once

-- Room for a person at this place?
function C.room(pos)
    for _, up in { 0.1, 0.9, 1.7 } do
        for _, s in { { 0.28, 0.28 }, { -0.28, 0.28 }, { 0.28, -0.28 }, { -0.28, -0.28 } } do
            local m = game.voxel({ x = pos.x + s[1], y = pos.y + up, z = pos.z + s[2] })
            if m and m ~= "water" then
                return false
            end
        end
    end
    return true
end

-- This place, or the surface above it where it is solid now: up to 0.41.0 caves opened under
-- the sky, and somebody may have a bed, or have fallen, in a mouth that is closed since.
function C.dug_out(at, ground)
    if C.room(at) then
        return at
    end
    return { x = at.x, y = (ground(at.x, at.z) or at.y) + 0.1, z = at.z }
end

-- This place, or the nearest one beside it when another player stands on it:
-- two in one spot see only the inside of each other. here(q): is q in the world, not at a menu?
function C.beside(p, at, ground, here)
    local function free(pos)
        for _, q in game.players() do
            local e = q ~= p and here(q) and game.entity(q)
            if e and math.abs(e.pos.x - pos.x) < 1 and math.abs(e.pos.z - pos.z) < 1 and math.abs(e.pos.y - pos.y) < 2 then
                return false
            end
        end
        return true
    end
    if free(at) then
        return at
    end
    for _, far in { 1.5, 2.5, 3.5 } do
        for k = 0, 7 do
            local x, z = at.x + far * math.cos(k * math.pi / 4), at.z + far * math.sin(k * math.pi / 4)
            local pos = { x = x, y = ground(x, z) or at.y, z = z }
            if math.abs(pos.y - at.y) <= 2 and C.room(pos) and free(pos) then
                return pos
            end
        end
    end
    return at
end

-- The furthest place along a flat direction a person can stand, up to `far`.
function C.beyond(pos, dir, far)
    local d = flat(dir)
    for k = far, 1, -0.5 do
        for _, up in { 0, 1, 2, -1, -2 } do
            local q = { x = pos.x + d.x * k, y = pos.y + up + 0.05, z = pos.z + d.z * k }
            if C.room(q) then
                local e = { x = pos.x, y = pos.y + 1.2, z = pos.z }
                local to = { x = q.x - e.x, y = q.y + 1.2 - e.y, z = q.z - e.z }
                local wall = game.hit_scan(e, unit(to.x, to.y, to.z), kit.dist(e, { x = q.x, y = q.y + 1.2, z = q.z }), game.entities())
                if not wall then
                    return q
                end
            end
        end
    end
    return nil
end

return C
