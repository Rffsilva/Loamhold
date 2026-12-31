-- The void: a dying world that has nothing left, so it comes for ours. The air
-- tears, a gate opens, and what walks out of it looks for something to carry
-- back. Its creatures come from nowhere else.
-- world: none
--
-- A gate is closed by beating all that came out, or by breaking it, which
-- throws back what went through. Left alone it closes when it has taken
-- enough, and the next one near there is bigger.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local combat = require("combat")
local danger = require("danger")
local walk = require("walk")
local stride = require("stride")
local foes = require("foes")
local flair = require("flair")
local M = {}

local TEAR = 20 -- seconds from the first glow to the first creature
local OPENING, CLOSING = 1.2, 0.9 -- the gate's clips
local HP, TOUGHER = 180, 60 -- a gate's health, and more for each time it is bigger
local AWAY = 120 -- metres without anyone: the gate is let go
local WORK = 38 -- how far from its gate a creature looks for things and people
local LAST = 20 -- seconds a gate stays when all are beaten but it holds goods
local MOST = 3 -- how many times bigger
local RIFT = { hp = 110, scale = 0.7, near = 30, away = 60, most = 2 } -- an old, small gate in a cave

local SHADES = { villager = "villager", militia = "villager", slinger = "villager", warrior = "warrior", knight = "warrior", archer = "archer", crossbow = "archer" } -- as what someone of a town rises

-- kind -> what it is. Damage grows a little with the days.
M.KINDS = {
    void_thief = { name = "Void thief", rig = "void_thief", hp = 22, damage = 3, speed = 4.3, laden = 3.3, reach = 1.5, long = 0.85, lands = 0.46, every = 1.6 },
    void_fighter = { name = "Void fighter", rig = "void_fighter", hp = 48, damage = 8, speed = 3.5, reach = 2.1, long = 1.25, lands = 0.68, every = 2 },
    -- these come only to towns, led by raid.luau. breaks: times this against walls, gates and towers
    void_shooter = { name = "Void shooter", rig = "void_shooter", hp = 34, damage = 9, speed = 3.4, reach = 15, long = foes.SHOT, lands = foes.DRAW, every = 3 },
    void_breaker = { name = "Void breaker", rig = "void_breaker", hp = 170, damage = 22, speed = 2.1, reach = 2.7, long = 1.9, lands = 1.08, every = 2.8, breaks = 1.6 },
    void_climber = { name = "Void climber", rig = "void_fighter", hp = 44, damage = 7, speed = 3.3, reach = 2.1, long = 1.25, lands = 0.68, every = 2 },
    void_colossus = { name = "Void colossus", rig = "void_breaker", scale = 1.6, hp = 420, damage = 34, speed = 1.9, reach = 3.7, long = 1.9, lands = 1.08, every = 3, breaks = 2 },
    void_hurler = { name = "Void siege engine", rig = "void_hurler", hp = 240, damage = 60, speed = 1.5, reach = 36, long = 3.2, lands = 1.28, every = 7, size = { x = 2, y = 2.6, z = 2 } },
    -- one of a town who fell with a gate open (M.fall); its body is that of who it was
    void_fallen = { name = "Risen villager", rig = "shade_villager", hp = 40, damage = 7, speed = 2.7, reach = 2, long = 1.2, lands = 0.68, every = 2.1 },
}
for kind in M.KINDS do
    combat.FOES[kind] = true
end
combat.FOES.void_gate = true
combat.FOES.void_ladder = true -- (what raiders lean on a wall, raid.luau)

-- playing(p); fell(id, by): a creature or a gate was beaten; loose(pos, r): things that lie
-- about, { id, pos }; pick(id): takes one up, its stack; ripe(pos, r): ripe crops, { key, pos };
-- reap(key): its stack; snatch(p): a stack out of a bag, or nil; spill(stack, pos, push);
-- old(kind, pos): one of the creatures that have lived below for long, its id; safe(pos): the
-- rift of this cave was broken; made_safe(pos); deep(q): far enough below ground for one;
-- cave_spot(pos): a place for a rift; animal(species, pos); label(stack); spot(pos, least, most): a place for a gate; hint(p, text, s).
local host = {}
function M.setup(h)
    host = h
end

local gates, all = {}, {} -- gates standing; entity id -> creature
M.gates, M.all = gates, all
local claimed = {} -- thing -> the thief that goes for it
local grown = {} -- { pos, n }: where gates went home fed

local function up(pos, y)
    return { x = pos.x, y = pos.y + y, z = pos.z }
end

-- Heard from far off, weaker with the way.
local function far(name, pos, volume)
    for _, q in kit.players() do
        local d = kit.dist(q.pos, pos)
        if d < 110 then
            sound.to(q.id, name, volume / (1 + d / 30))
        end
    end
end

local function tell(g, text, seconds)
    for _, q in kit.players() do
        if host.playing(q.id) and kit.dist(q.pos, g.pos) < 90 then
            host.hint(q.id, text, seconds)
        end
    end
end

---------------------------------------------------------------- gates

-- Tear the air open. o: pos, yaw, scale, hp, tear (seconds of warning), out (a list
-- of kinds), quota (how much it wants), n (how many times bigger), tame (its
-- creatures are led by someone else, and it closes only when told).
function M.open(o)
    local g = {
        pos = o.pos, yaw = o.yaw or 0, scale = o.scale or 1, hp = o.hp or HP, state = "tearing", opens = game.time() + (o.tear or TEAR),
        out = o.out or {}, quota = o.quota or 1, n = o.n or 0, tame = o.tame, took = {}, next = 0, hum = 0,
    }
    g.id = game.spawn({ kind = "void_rip", pos = g.pos, yaw = g.yaw, model = "void_rip", scale = g.scale })
    g.light = game.light(g.id, 9, { color = "#b45cff", strength = 2, flicker = 0.4, height = 1.6 })
    table.insert(gates, g)
    return g
end

local function in_front(g)
    local a = math.rad(g.yaw)
    local side = (game.random() - 0.5) * 0.9 * g.scale
    return { x = g.pos.x + math.cos(a) * 0.7 - math.sin(a) * side, y = g.pos.y, z = g.pos.z + math.sin(a) * 0.7 + math.cos(a) * side }
end

-- What walks out of a gate.
local function come_out(g, kind)
    local k = M.KINDS[kind]
    local pos = in_front(g)
    local id = M.body(kind, pos, g.yaw, { hp = (k.hp + 6 * g.n) * danger.TOUGH, props = { tough = danger.TOUGH } })
    if not id then
        return
    end
    local now = game.time()
    all[id] = { id = id, kind = kind, how = k, gate = g, harm = k.damage + g.n, next = 0, stay = now + 0.5, seen = now, smoke = 0, bad = {} }
    flair.effect("shadow_burst", up(pos, 0.8))
end

-- A creature of the void, without a will of its own. o: hp, props, rig.
function M.body(kind, pos, yaw, o)
    local k = M.KINDS[kind]
    local props = { max_hp = o.hp or k.hp, hp = o.hp or k.hp }
    for key, v in o.props or {} do
        props[key] = v
    end
    local id = game.spawn({ kind = kind, name = k.name, pos = pos, yaw = yaw, rig = o.rig or k.rig, scale = k.scale, size = k.size, props = props })
    if id then
        game.set_movement({ walk = k.speed, run = k.speed, jump = 1.235 }, id)
        if kind == "void_shooter" then
            foes.arm(id, "void_bow")
        end
    end
    return id
end

local RISE = 1.9 -- the clip "rise"

-- Someone of a town (e: their entity as they fell) lies where they fell. If gate g still
-- stands after `wait` seconds, they get up as the void's; risen(id) runs once they
-- are on their feet. Else they are let be. o: hp, props.
function M.fall(e, g, wait, o, risen)
    local pos, yaw = e.pos, e.yaw
    local body = game.spawn({ kind = "corpse", pos = pos, yaw = yaw, rig = e.rig })
    if not body then
        return
    end
    pcall(game.play, body, "die")
    for k = 2, wait - 1 do -- the void is seen to gather over them
        game.after(k, function()
            if g.state == "open" and game.entity(body) then
                game.effect("shadow_trail", up(pos, 0.3))
                if k >= wait - 3 then
                    game.effect("shadow_burst", up(pos, 0.3))
                end
            end
        end)
    end
    game.after(wait, function()
        if not game.entity(body) then
            return
        end
        game.remove(body)
        if g.state ~= "open" then
            flair.effect("poof", pos)
            return
        end
        local rig = "shade_" .. (SHADES[string.match(e.rig, "^town_(%a+)$") or ""] or "villager")
        local id = M.body("void_fallen", pos, yaw, { hp = o.hp, props = o.props, rig = rig })
        if not id then
            return
        end
        pcall(game.play, id, "rise")
        flair.effect("shadow_burst", up(pos, 0.5))
        sound.at("shade_rise", pos, 0.5)
        game.after(RISE, function()
            if game.entity(id) then
                pcall(game.play, id, nil)
                risen(id)
            end
        end)
    end)
end

-- A shooter draws and lets go at someone, or at a place (a wall, a tower).
function M.shoot(id, prey, damage)
    foes.draw(id, prey, { speed = 22, gravity = 4, damage = damage or M.KINDS.void_shooter.damage, bow = "void_bow", arrow = "p_void" })
end

local function let_go(w)
    local a = w.load and w.load.animal
    if a and game.entity(a) then
        game.set_prop(a, "busy_until", 0)
        local e = game.entity(w.id)
        if e then
            game.move(a, up(e.pos, 0.1))
        end
    end
    if w.aim and claimed[w.aim.key] == w.id then
        claimed[w.aim.key] = nil
    end
    w.aim = nil
end

local function forget(w)
    let_go(w)
    all[w.id] = nil
    walk.halt(w)
end

local function vanish(w)
    local e = game.entity(w.id)
    forget(w)
    if e then
        flair.effect("shadow_burst", up(e.pos, 0.7))
        game.remove(w.id)
    end
end

-- how: "beaten", "broken", "full", "dawn" or "gone" (nobody is there to see it).
function M.shut(g, how, by)
    if g.state == "shut" then
        return
    end
    local open = g.state == "open"
    g.state = "shut"
    if g.rift then
        g.rift.took = if how == "gone" then g.took else nil -- it is found again as it was left
        g.rift.gate = nil
        for id in g.kin do
            local e = how ~= "gone" and game.entity(id)
            if e then
                flair.effect("poof", e.pos)
                game.remove(id)
            end
        end
    end
    local at = table.find(gates, g)
    if at then
        table.remove(gates, at)
    end
    for _, w in table.clone(all) do
        if w.gate == g then
            local stack = w.load and w.load.stack
            local e = game.entity(w.id)
            if stack and e and how ~= "gone" then
                host.spill(stack, up(e.pos, 0.5))
            end
            vanish(w)
        end
    end
    if game.entity(g.id) then
        game.remove(g.id) -- (its light and its flare go with it)
    end
    if how == "gone" then
        return
    end
    if open then
        local body = game.spawn({ kind = "corpse", pos = g.pos, yaw = g.yaw, rig = "void_gate", scale = g.scale })
        if body then
            pcall(game.play, body, "close")
            game.after(CLOSING, function()
                if game.entity(body) then
                    game.remove(body)
                end
            end)
        end
        far("void_shut", g.pos, 0.7)
        flair.effect("shadow_burst", up(g.pos, 1.6))
    end
    if how == "broken" then
        local a = math.rad(g.yaw)
        for i, t in g.took do
            local push = { x = math.cos(a) * (1 + i % 3) + game.random() - 0.5, z = math.sin(a) * (1 + i % 3) + game.random() - 0.5 }
            local pos = { x = g.pos.x, y = g.pos.y + 0.8, z = g.pos.z }
            if t.stack then
                host.spill(t.stack, pos, push)
            else
                host.animal(t.species, { x = pos.x + push.x, y = g.pos.y + 0.2, z = pos.z + push.z })
            end
        end
        game.flare("lh_void_open", g.pos, { scale = g.scale, dir = { x = math.cos(a), y = 0, z = math.sin(a) } })
    end
    if g.rift and how == "broken" then
        table.remove(M.rifts, table.find(M.rifts, g.rift))
        host.made_safe(g.pos)
        tell(g, "The old rift is broken. This cave is safe now.", 6)
        return
    elseif g.tame then
        return
    end
    if how == "full" then
        for i = #grown, 1, -1 do
            if kit.dist(grown[i].pos, g.pos) < 150 then
                table.remove(grown, i)
            end
        end
        table.insert(grown, { pos = g.pos, n = math.min(MOST, g.n + 1) })
        tell(g, "The void has what it wanted. Its next gate near here will be bigger.", 7)
    elseif how == "beaten" then
        tell(g, "The gate closes. Nothing is left to come out.", 5)
    elseif how == "broken" then
        tell(g, if #g.took > 0 then "The gate breaks and throws back what it took!" else "The gate breaks!", 5)
    elseif how == "dawn" and open then
        tell(g, "The gate fades with the night.", 4)
    end
    if (how == "beaten" or how == "broken") and host.closed then
        host.closed(g, how, by)
    end
end

-- An old rift goes on letting things out for as long as someone is near.
local function rift_think(g, now)
    local people, close = 0, false
    for _, q in kit.players() do
        if host.playing(q.id) and not health.is_dead(q.id) then
            local d = kit.dist(q.pos, g.pos)
            people += if d < RIFT.near then 1 else 0
            close = close or d < RIFT.away
        end
    end
    if not game.entity(g.id) or not close then
        M.shut(g, "gone")
        return
    end
    if people == 0 or now < g.next then
        return
    end
    local n = 0
    for id in g.kin do
        if game.entity(id) then
            n += 1
        else
            g.kin[id] = nil
        end
    end
    for _, w in all do
        n += if w.gate == g then 1 else 0
    end
    g.next = now + 9 + 5 * game.random()
    if n < RIFT.most + people - 1 then
        local roll = game.random()
        if roll < 0.35 then
            come_out(g, "void_thief")
        else
            local id = host.old(if roll < 0.65 then "gloomling" elseif roll < 0.85 then "rattler" else "puffcap", in_front(g))
            if id then
                g.kin[id] = true
            end
        end
        pcall(game.play, g.id, "shake", { once = true })
        sound.at("void_snatch", g.pos, 0.3)
    end
end

local function gate_think(g, now)
    if g.rift then
        rift_think(g, now)
        return
    end
    local near = false
    for _, q in kit.players() do
        near = near or (host.playing(q.id) and kit.dist(q.pos, g.pos) < AWAY)
    end
    if not game.entity(g.id) or (not near and not g.tame) then
        M.shut(g, "gone")
        return
    end
    if g.state == "tearing" then
        if now >= g.hum then
            g.hum = now + 3.6
            far("void_tear", g.pos, 0.9)
            game.effect("shadow_burst", up(g.pos, 1.6))
        end
        if now < g.opens then
            return
        end
        g.state, g.next = "open", now + OPENING + 0.3
        game.remove(g.id)
        g.id = game.spawn({
            kind = "void_gate", name = "Void gate", pos = g.pos, yaw = g.yaw, rig = "void_gate", scale = g.scale,
            size = { x = 1.5 * g.scale, y = 3.1 * g.scale, z = 1.5 * g.scale }, props = { max_hp = g.hp, hp = g.hp },
        })
        pcall(game.play, g.id, "open")
        local id = g.id
        game.after(OPENING, function()
            if game.entity(id) then
                pcall(game.play, id, "idle")
            end
        end)
        g.light = game.light(id, 14 * g.scale, { color = "#b45cff", strength = 3.5, flicker = 0.25, height = 1.7 * g.scale })
        game.flare("lh_void_open", g.pos, { scale = g.scale, dir = { x = math.cos(math.rad(g.yaw)), y = 0, z = math.sin(math.rad(g.yaw)) } })
        game.flare("lh_void_column", id, { scale = g.scale })
        far("void_open", g.pos, 1)
        if not g.tame then
            tell(g, "A void gate is open. Its thieves come for whatever they can carry.", 6)
        end
        return
    end
    if g.tame then
        return
    end
    if #g.out > 0 and now >= g.next then
        come_out(g, table.remove(g.out, 1))
        g.next = now + 1.1
    end
    local left, goods = 0, 0
    for _, w in all do
        if w.gate == g then
            left += 1
            goods += if w.load then 1 else 0
        end
    end
    if not g.leaving and #g.took >= g.quota then
        g.leaving = now + 14
        table.clear(g.out)
    end
    if g.leaving then
        if left == 0 or now > g.leaving then
            M.shut(g, "full")
        end
    elseif left == 0 and #g.out == 0 then
        if #g.took == 0 then
            M.shut(g, "beaten")
        elseif not g.last then
            g.last = now + LAST
            tell(g, "The gate falters. Break it and it gives back what it took!", 6)
        elseif now > g.last then
            M.shut(g, "beaten")
        end
    end
end

---------------------------------------------------------------- rifts in the caves

M.rifts = {} -- { pos, yaw, took, gate }: those found so far in this world

-- An old rift stands here from now on, until it is broken.
function M.rift(pos, yaw)
    local rift = { pos = pos, yaw = yaw }
    table.insert(M.rifts, rift)
    M.wake(rift)
    return rift
end

-- Someone is near one: it is there to be seen.
function M.wake(rift)
    local g = {
        pos = rift.pos, yaw = rift.yaw, scale = RIFT.scale, state = "open", out = {}, quota = 1e9, n = 0, took = rift.took or {},
        next = game.time() + 5, hum = 0, rift = rift, kin = {},
    }
    g.id = game.spawn({
        kind = "void_gate", name = "Old rift", pos = g.pos, yaw = g.yaw, rig = "void_gate", scale = g.scale,
        size = { x = 1.1, y = 2.2, z = 1.1 }, props = { max_hp = RIFT.hp, hp = RIFT.hp },
    })
    pcall(game.play, g.id, "idle")
    game.light(g.id, 9, { color = "#b45cff", strength = 2.5, flicker = 0.35, height = 1.2 })
    rift.gate = g
    table.insert(gates, g)
end

game.every(2, function()
    for _, q in kit.players() do
        if not host.playing(q.id) or health.is_dead(q.id) then
            continue
        end
        local known = false
        for _, rift in M.rifts do
            local d = kit.dist(rift.pos, q.pos)
            known = known or d < 45
            if d < 40 and not rift.gate then
                M.wake(rift)
            end
        end
        if not known and host.deep(q) and not host.safe(q.pos) then
            local at = host.cave_spot(q.pos)
            if at then
                M.rift(at, math.deg(math.atan2(q.pos.z - at.z, q.pos.x - at.x)))
            end
        end
    end
end)

---------------------------------------------------------------- thieves

-- Is what a thief goes for still there? Its place, or nil.
local function still_there(t)
    if t.what == "crop" then
        return host.ripe_at(t.key) and t.pos
    end
    local e = game.entity(t.id)
    if not e or (t.what == "player" and (health.is_dead(t.id) or game.hidden(t.id) or game.prop(t.id, "hidden") or not host.playing(t.id))) then
        return nil
    end
    return e.pos
end

-- The nearest thing to take that no other thief goes for. People last: they hit back.
local function choose(w, e, now)
    local home = w.gate.pos
    local best, found = nil, nil
    local function offer(what, key, id, pos, more)
        if kit.dist(pos, home) > WORK or (claimed[key] and claimed[key] ~= w.id) or (w.bad[key] or 0) > now then
            return
        end
        local d = kit.dist(pos, e.pos) + more
        if not best or d < best then
            best, found = d, { what = what, key = key, id = id, pos = pos }
        end
    end
    for _, t in host.loose(home, WORK) do
        offer("drop", t.id, t.id, t.pos, 0)
    end
    for _, id in game.near(home, WORK, "animal") do
        local a = game.entity(id)
        if a and (game.prop(id, "busy_until") or 0) < now and a.props.species ~= "wolf" and a.props.species ~= "wildcat" and a.props.species ~= "salamander" then
            offer("animal", id, id, a.pos, 2)
        end
    end
    for _, t in host.ripe(home, WORK) do
        offer("crop", t.key, nil, t.pos, 0)
    end
    for _, q in kit.players() do
        if still_there({ what = "player", id = q.id }) then
            offer("player", -q.id, q.id, q.pos, 12)
        end
    end
    return found
end

local function show_load(w, stack)
    game.attach(w.id, "torso", "i_" .. stack.id, { offset = { x = 0.05, y = 0.72, z = 0 }, scale = host.small(stack) })
end

local function grab(w, t)
    let_go(w)
    local e = game.entity(w.id)
    if t.what == "animal" then
        local a = game.entity(t.id)
        if not a or kit.dist(a.pos, e.pos) > 2.6 then
            return
        end
        game.stop(t.id)
        w.load = { animal = t.id, species = a.props.species }
        host.cry(t.id)
    else
        local stack
        if t.what == "drop" then
            stack = host.pick(t.id)
        elseif t.what == "crop" then
            stack = host.reap(t.key)
        else
            local o = foes.still(e, t.id, w.how.reach + 0.4)
            if not o then
                return
            end
            game.damage(t.id, w.harm, w.id)
            stack = host.snatch(t.id)
            if stack then
                host.hint(t.id, "A void thief took " .. stack.n .. " " .. host.label(stack) .. ". Stop it before it reaches the gate!", 5)
            else
                w.bad[t.key] = game.time() + 12 -- nothing on them that it could carry
            end
        end
        if not stack then
            return
        end
        w.load = { stack = stack }
        show_load(w, stack)
    end
    sound.at("void_snatch", e.pos, 0.45)
end

local function steal(w, e, t, pos, now)
    stride.halt(w)
    walk.face(w, pos)
    w.stay, w.next = now + w.how.long, now + w.how.every
    foes.blow(w.id, "strike", w.how.long, w.how.lands, function()
        if all[w.id] and not w.load then
            grab(w, t)
        end
    end)
end

-- Through the gate, with what it holds or without.
local function through(w)
    local g, load = w.gate, w.load
    if load then
        table.insert(g.took, { stack = load.stack, species = load.species })
        if load.animal and game.entity(load.animal) then
            game.remove(load.animal)
        end
        w.load = nil
        sound.at("void_snatch", g.pos, 0.6)
        if #g.took < g.quota and not g.rift then -- and back for more
            table.insert(g.out, w.kind)
            g.next = math.max(g.next, game.time() + 3)
        end
    end
    pcall(game.play, g.id, "shake", { once = true })
    vanish(w)
end

-- Without a way on foot it goes the way it came.
local function homeward(w, e, speed, clip, now)
    local how = stride.go(w, e, w.gate.pos, 1.3, speed, nil, clip)
    if how == "stuck" then
        w.shut_in = w.shut_in or now
    end
    w.back = w.back or now
    if how == "there" or kit.dist(e.pos, w.gate.pos) < 1.4 or (w.shut_in and now > w.shut_in + 2) or now > w.back + 25 then
        through(w)
    end
end

local function thief(w, e, pace, now)
    if w.load or w.gate.leaving then
        homeward(w, e, (if w.load then w.how.laden else w.how.speed) * pace, if w.load then "carry" else "run", now)
        return
    end
    local pos = w.aim and still_there(w.aim)
    if not pos or now > w.till or kit.dist(pos, w.gate.pos) > WORK + 8 then
        if w.aim and pos then
            w.bad[w.aim.key] = now + 15 -- too long after it
        end
        let_go(w)
        if now < (w.look or 0) then
            stride.halt(w)
            return
        end
        w.look = now + 0.7
        w.aim = choose(w, e, now)
        if not w.aim then
            if kit.dist(e.pos, w.gate.pos) > 5 then
                stride.go(w, e, w.gate.pos, 4, w.how.speed * pace, nil, "run")
            else
                stride.halt(w)
            end
            return
        end
        claimed[w.aim.key], w.till = w.id, now + 22
        pos = w.aim.pos
    end
    local dx, dz = pos.x - e.pos.x, pos.z - e.pos.z
    if dx * dx + dz * dz < w.how.reach ^ 2 and math.abs(pos.y - e.pos.y) < 1.8 then
        if now >= w.next then
            steal(w, e, w.aim, pos, now)
        else
            stride.halt(w)
        end
        return
    end
    local how = stride.go(w, e, pos, w.how.reach * 0.7, w.how.speed * pace, if w.aim.what == "player" then w.aim.id else nil, "run")
    if how == "stuck" or how == "there" then -- no way, or it is out of reach above or below
        w.bad[w.aim.key] = now + 15
        let_go(w)
    end
end

---------------------------------------------------------------- fighters

local function find_prey(w, e, now)
    local best, prey = nil, nil
    local taunted = combat.taunted(w.id)
    if taunted then
        local q = game.entity(taunted)
        return q, kit.dist(q.pos, e.pos)
    end
    for _, q in kit.players() do
        if still_there({ what = "player", id = q.id }) and kit.dist(q.pos, w.gate.pos) < WORK then
            local d = kit.dist(q.pos, e.pos)
            if d < (if w.angry == q.id and now < w.angry_till then 40 else 20) and (not best or d < best) and (w.bad[q.id] or 0) < now then
                best, prey = d, q
            end
        end
    end
    return prey, best
end

local function fighter(w, e, pace, now)
    if w.gate.leaving then
        homeward(w, e, w.how.speed * pace, "walk", now)
        return
    end
    local prey, d = find_prey(w, e, now)
    if not prey then
        if kit.dist(e.pos, w.gate.pos) > 4.5 then
            stride.go(w, e, w.gate.pos, 3.5, w.how.speed * 0.7 * pace, nil, "walk")
        else
            stride.halt(w)
        end
        return
    end
    if d < w.how.reach and math.abs(prey.pos.y - e.pos.y) < 1.6 then
        stride.halt(w)
        walk.face(w, prey.pos)
        if now >= w.next then
            w.next, w.stay = now + w.how.every, now + w.how.long
            sound.at("void_growl", e.pos, 0.35)
            foes.blow(w.id, "strike", w.how.long, w.how.lands, function(at)
                sound.at("whoosh", at.pos, 0.3)
                local o = foes.still(at, prey.id, w.how.reach + 0.35)
                if o then
                    game.damage(prey.id, w.harm, w.id)
                    flair.effect("shadow_hit", up(o.pos, 1))
                end
            end)
        end
        return
    end
    local how = stride.go(w, e, prey.pos, w.how.reach * 0.7, w.how.speed * pace, prey.id, "walk")
    -- no way to them for a while (a wall, a pillar): it steps through the void
    if (how ~= "stuck" and how ~= "there" and (not w.lost or d < w.lost.d - 0.5)) or not w.lost then
        w.lost = { d = d, at = now }
    elseif now - w.lost.at > 4 then
        w.lost = nil
        if stride.through(w, e, prey, w.gate.pos, WORK) then
            w.stay = now + 0.8
        else
            w.bad[prey.id] = now + 4
        end
    end
end

local function think(w, now)
    local e = game.entity(w.id)
    if not e then
        forget(w)
        return
    end
    if w.load and w.load.animal and not game.entity(w.load.animal) then
        w.load = nil
    end
    if now >= w.smoke then
        w.smoke = now + 0.9
        game.effect("shadow_trail", up(e.pos, 0.7))
    end
    local ill = combat.status(w.id)
    if foes.stunned(w.id) or (ill and ill.root > now) then
        stride.halt(w)
        return
    elseif now < w.stay then
        return
    end
    local pace = if ill and ill.slow > now then ill.by else 1
    if w.kind == "void_thief" then
        thief(w, e, pace, now)
    else
        fighter(w, e, pace, now)
    end
end

local tick = 0
game.on("tick", function()
    if not next(gates) and not next(all) then
        return
    end
    tick += 1
    local now = game.time()
    for id, w in table.clone(all) do
        if (id + tick) % 6 == 0 then
            think(w, now)
        end
        -- an animal rides on the thief's hands
        local a = w.load and w.load.animal
        local e = a and game.entity(id)
        if e and game.entity(a) then
            game.set_prop(a, "busy_until", now + 1)
            game.move(a, up(e.pos, 1.25), e.yaw + 90)
        end
    end
    if tick % 6 == 0 then
        for _, g in table.clone(gates) do
            gate_think(g, now)
        end
    end
end)

---------------------------------------------------------------- struck, and beaten

local function gate_of(id)
    for _, g in gates do
        if g.id == id then
            return g
        end
    end
    return nil
end

kit.on("damage", function(id, _, by)
    local w = all[id]
    if w then
        stride.halt(w) -- it may be thrown: where it lands the way is found anew
        w.stay = math.max(w.stay, game.time() + 0.3)
        if by and kit.is_player(by) then
            w.angry, w.angry_till = by, game.time() + 8
        end
        return
    end
    local g = by and gate_of(id)
    if g and game.time() > (g.cried or 0) then
        g.cried = game.time() + 0.4
        sound.at("void_crack", g.pos, 0.5)
        pcall(game.play, id, "shake", { once = true })
    end
end)

kit.on("death", function(id, by)
    local w = all[id]
    if w then
        local e = game.entity(id)
        local stack = w.load and w.load.stack
        forget(w)
        if stack and e then
            host.spill(stack, up(e.pos, 0.6))
        end
        host.fell(id, by)
        return
    end
    local g = gate_of(id)
    if g then
        host.fell(id, by)
        M.shut(g, "broken", by)
        return
    end
    local e = game.entity(id)
    if e and M.KINDS[e.kind] then -- one that someone else leads
        host.fell(id, by)
    end
end)

---------------------------------------------------------------- nights in the wild

local plan = nil -- { day, at = { times } }

-- Once a second at night, `left` seconds before the morning.
function M.night(day, left)
    local now = game.time()
    if not plan or plan.day ~= day then
        plan = { day = day, at = {} }
        if left > 60 then
            table.insert(plan.at, now + game.random(8, 25))
            if day > 1 and left > 200 then
                table.insert(plan.at, now + left * 0.5 + game.random(0, 25))
            end
        end
    end
    if not plan.at[1] or now < plan.at[1] or left < 45 then
        return
    end
    local opened = false
    for _, q in kit.players() do
        if host.outside(q) then
            local taken = false
            for _, g in gates do
                taken = taken or (not g.rift and kit.dist(g.pos, q.pos) < 90)
            end
            local at = not taken and host.spot(q.pos, 17, 28)
            if at then
                M.wild(at, day, q.pos)
                opened = true
            end
        end
    end
    if opened then
        table.remove(plan.at, 1)
    else
        plan.at[1] = now + 4 -- all are below ground or asleep
    end
end

-- A gate in the wild that looks towards `to`.
function M.wild(at, day, to, tear)
    local n, people = 0, 0
    for _, f in grown do
        if kit.dist(f.pos, at) < 150 then
            n = f.n
        end
    end
    for _, q in kit.players() do
        people += if kit.dist(q.pos, at) < 60 then 1 else 0
    end
    local thieves = 2 + n + math.min(2, math.max(0, people - 1))
    local fighters = 1 + math.floor(n / 2) + (if day > 3 then 1 else 0) + math.min(2, math.max(0, people - 1))
    local out = {}
    for i = 1, math.max(thieves, fighters) do
        if i <= thieves then
            table.insert(out, "void_thief")
        end
        if i <= fighters then
            table.insert(out, "void_fighter")
        end
    end
    return M.open({
        pos = at, yaw = math.deg(math.atan2(to.z - at.z, to.x - at.x)), scale = 1 + 0.15 * n, hp = HP + TOUGHER * n, tear = tear,
        out = out, quota = thieves + 1, n = n,
    })
end

function M.dawn()
    for _, g in table.clone(gates) do
        if not g.tame and not g.rift then
            M.shut(g, "dawn")
        end
    end
end

-- Another world is opened: nothing of the last one stays.
function M.clear()
    for _, g in table.clone(gates) do
        M.shut(g, "gone")
    end
    table.clear(grown)
    table.clear(M.rifts)
    plan = nil
end

-- The gate nearest to a place that one sees or hears from there, and whether it is still tearing.
function M.near(pos)
    local best, found = 90, nil
    for _, g in gates do
        local d = kit.dist(g.pos, pos)
        if d < best and (not g.rift or d < 40) then
            best, found = d, g
        end
    end
    return found, found ~= nil and found.state == "tearing"
end

return M
