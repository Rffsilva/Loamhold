-- Night raids: the void opens gates round a town and comes for what lies in its warehouses, and for its people.
-- world: none
--
-- What comes, through how many gates and in how many steps, is siege.luau's: one squad out of each gate in
-- each step. The gates and the bodies are void.luau's (tame: they do nothing by themselves). Here they are led:
-- thieves carry goods and people back through a gate, fighters and shooters go for whoever is in the way,
-- climbers lean ladders on the walls and everyone uses them, brutes break walls, gates and towers, and engines throw
-- over them from far off. A gate that is broken gives back what went through it, and the squads it still
-- had stay away; with the last one gone the rest flee. They also go home once they have enough, or it takes too long.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local nodes = require("nodes")
local combat = require("combat")
local horde = require("horde")
local town = require("town")
local walk = require("walk")
local foes = require("foes")
local void = require("void")
local siege = require("siege")
local flair = require("flair")
local R = {}

local FAR = 120 -- a town further away than this from every player has its raids worked out
local LEFT = 150 -- with nobody this near any more the raid is over: they got away with what they hold
local LONG = 170 -- seconds after the last step began until they go home
local STEP, REST = 75, 6 -- the next step begins after this long, or this long after most of the last one fell
local ALIVE = 24 -- raiders about at once: the others wait in their gates
local BAG, GRAB = 45, 15 -- what one thief carries off, and takes at a time
local RISE = 10 -- seconds someone who fell lies there before they get up as one of theirs
local CLEAR = 14 -- a gate stays this far from every building
local LEAVE = 0.6 -- of the villagers are left alone, and never fewer than 3
local PEOPLE = 45 -- what one of the people is worth to them, in goods
local ENOUGH = 14 -- goods for each raider that came: with that much they go home
local WEAK = 0.12 -- of a blow is left against walls, gates and towers, from all but those who are there to break them
local GATE_HP = 220 -- times how strong they are

local host = {}
function R.setup(h)
    host = h
end

local all = {} -- id -> raider
local groups = {} -- raids under way

-- What a raid is mostly made of, known at dusk: how much more of that kind comes, from which age, and what helps.
local LEANS = {
    { kind = "void_thief", age = 1, name = "thieves", tip = "Against thieves: keep people close to the warehouses" },
    { kind = "void_fighter", age = 1, name = "fighters", tip = "Against fighters: stand behind walls and gates" },
    { kind = "void_shooter", age = 2, name = "shooters", tip = "Against shooters: run them down, riders do it best" },
    { kind = "void_breaker", age = 3, forts = true, name = "brutes", tip = "Against brutes: watchtowers and archers stop them" },
}
local function lean_of(t, has)
    local list = {}
    for _, l in LEANS do
        if t.age >= l.age and (has.forts or not l.forts) then
            table.insert(list, l)
        end
    end
    return if game.random() < 0.75 then list[game.random(1, #list)] else nil -- (now and then a bit of everything)
end

-- The light over the hall goes out.
local function dark(g)
    for _, id in g.lights or {} do
        pcall(game.unmark, id)
    end
    g.lights = nil
end

-- Goods and people, in words.
local function haul(took, folk)
    local text = if next(took) then town.cost_text(took) else nil
    local people = if folk > 0 then folk .. (if folk == 1 then " villager" else " villagers") else nil
    return if text and people then text .. " and " .. people else text or people
end

local function drop_ladder(l)
    l.gone = true
    if game.entity(l.id) then
        game.remove(l.id)
    end
end

local function over(g)
    dark(g)
    for _, l in g.ladders do
        drop_ladder(l)
    end
    local t = g.t
    local i = table.find(groups, g)
    if i then
        table.remove(groups, i)
    end
    local took, folk = {}, 0
    for _, gr in g.gates do
        if gr.gate then
            void.shut(gr.gate, "beaten")
        end
        for res, n in gr.took do
            took[res] = (took[res] or 0) + n
        end
        folk += gr.folk
    end
    if t.builds[1] and town.towns[t.name] == t then
        local lost = t.raid and t.raid.lost or 0
        town.tell(t, "The raid is over: " .. g.fell .. " of " .. g.n .. " fell. " .. (if haul(took, folk) then "They got away with " .. haul(took, folk) else "They got nothing") .. (if lost > 0 then ", and you lost " .. lost .. " people" else ""), 9)
        if not next(took) and folk == 0 and lost == 0 then
            town.credit(t, "raids")
        end
        t.raid, t.alarmed = nil, 0
        sound.at("bell", town.middle_of(t.builds[1]), 0.3)
    end
end

local function forget(w)
    all[w.id] = nil
    walk.halt(w)
    w.group.left -= 1
    if w.captive then
        if w.captive.held == w.id then
            town.free(w.captive)
        end
        w.captive = nil
    end
end

-- Is a gate of the raid open? The nearest one to a place, its own first.
local function way_out(g, pos, own)
    if own and own.gate and own.gate.state == "open" then
        return own
    end
    local best, at
    for _, gr in g.gates do
        if gr.gate and gr.gate.state == "open" then
            local d = kit.dist(gr.gate.pos, pos)
            if not best or d < best then
                best, at = d, gr
            end
        end
    end
    return at
end

-- They fall: what they carried goes back.
kit.on("death", function(id)
    local w = all[id]
    if w then
        forget(w)
        w.group.fell += 1
        if w.bag then
            town.recover(w.group.t, w.bag.res, w.bag.n)
            town.tell(w.group.t, "Taken back: " .. w.bag.n .. " " .. town.good(w.bag.res))
        end
    end
end)

-- Gone from here, with what it holds. gr: through this gate, which can still be broken.
local function away(w, e, gr)
    local g = w.group
    gr = gr or g.gates[1]
    if w.bag then
        gr.took[w.bag.res] = (gr.took[w.bag.res] or 0) + w.bag.n
        g.got += w.bag.n
    end
    local u = w.captive
    if u and u.held == w.id and g.t.by_id[u.id] then
        w.captive = nil
        gr.folk += 1
        g.got += PEOPLE
        town.gone(g.t, u)
        town.tell(g.t, "They took one of your people through the gate! Break it to get them back", 7)
    end
    forget(w)
    if e then
        game.effect("shadow_burst", { x = e.pos.x, y = e.pos.y + 0.7, z = e.pos.z })
        sound.at("void_snatch", e.pos, 0.5)
        game.remove(w.id)
    end
end

-- The warehouse nearest to a raider.
local function store_near(t, pos)
    local best, at
    for _, b in t.builds do
        if b.done and town.B[b.kind].store then
            local d = kit.dist(town.middle_of(b), pos)
            if not best or d < best then
                best, at = d, b
            end
        end
    end
    return at or t.builds[1]
end

-- A hand in the warehouse: one good into its arms.
local function grab(w, e)
    local t = w.group.t
    if w.bag then
        w.bag.n += select(2, town.steal(t, GRAB, w.bag.res))
    else
        local res, n = town.steal(t, GRAB)
        if n > 0 then
            w.bag = { res = res, n = n }
            game.attach(w.id, "torso", town.load_model(res), { offset = { x = 0.05, y = 0.72, z = 0 } })
        end
    end
    town.alarm(t, "Void thieves are in your warehouse!")
    sound.at("dig", e.pos, 0.25, "planks")
    if not w.bag or w.bag.n >= BAG or w.bag.n == w.bag.last then
        w.home = true
    else
        w.bag.last = w.bag.n
    end
end

local function clip(w, name)
    if w.clip ~= name then
        w.clip = name
        pcall(game.play, w.id, name)
    end
end

-- A building next to a raider, the one towards `to` first.
local function beside(e, to)
    local d = combat.flat({ x = to.x - e.pos.x, y = 0, z = to.z - e.pos.z })
    for _, s in { { d.x, d.z }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
        for _, r in { 0.8, 1.5, 2.1 } do
            local b = town.building_at(e.pos.x + s[1] * r, e.pos.z + s[2] * r)
            if b and b.prog > 0 and b.kind ~= "farm" and e.pos.y < b.y + 5 then
                return b
            end
        end
    end
    return nil
end

-- One strike: `land` runs when it lands.
local function strike(w, at, land)
    walk.halt(w)
    w.next, w.stay = game.time() + w.how.every, game.time() + w.how.long
    walk.face(w, at)
    w.clip = nil
    foes.blow(w.id, "strike", w.how.long, w.how.lands, function(e)
        if all[w.id] then
            land(e)
        end
    end)
end

-- Up a ladder and down on the other side: moved by hand, a step each tick (below).
local UP, OVER, DOWN = 1.7, 0.5, 0.6
local function cross(w, e, l, side, now)
    walk.halt(w)
    l.next = now + 0.8
    local a, b = l.ends[side], l.ends[-side]
    w.climb = { a = a, b = b, top = l.top, at = now, yaw = math.deg(math.atan2(b.z - a.z, b.x - a.x)) }
    w.stay = now + UP + OVER + DOWN + 0.1
    w.via, w.spot, w.store, w.barred = nil, nil, nil, nil
    clip(w, if w.how.laden and (w.bag or w.captive) then "carry" else "walk")
end
local function climb(w, now)
    local c = w.climb
    local s = now - c.at
    local function on(k)
        return c.a.x + (c.b.x - c.a.x) * k, c.a.z + (c.b.z - c.a.z) * k
    end
    local x, z, y
    if s < UP then
        x, z = on(0.12)
        y = c.a.y + (c.top - c.a.y) * s / UP
    elseif s < UP + OVER then
        x, z = on(0.12 + 0.6 * (s - UP) / OVER)
        y = c.top
    else
        local k = math.min(1, (s - UP - OVER) / DOWN)
        x, z = on(0.72 + 0.28 * k)
        y = c.top + (c.b.y - c.top) * k * k
    end
    game.move(w.id, { x = x, y = y, z = z }, c.yaw)
    if s >= UP + OVER + DOWN then
        w.climb = nil
        w.at = nil
    end
end

-- On which side of a ladder's wall someone is: 1 where it was put up, -1 behind it.
local function side_of(l, pos)
    local a, b = l.ends[1], l.ends[-1]
    local mx, mz = (a.x + b.x) / 2, (a.z + b.z) / 2
    return if (pos.x - mx) * (a.x - b.x) + (pos.z - mz) * (a.z - b.z) >= 0 then 1 else -1
end

-- Shut out (or in): to a ladder, if one stands near.
local function find_ladder(w, e, now)
    if now < (w.no_ladder or 0) then
        return false
    end
    local best, at = 40, nil
    for i = #w.group.ladders, 1, -1 do
        local l = w.group.ladders[i]
        if l.gone or l.wall.gone or not game.entity(l.id) then
            drop_ladder(l)
            table.remove(w.group.ladders, i)
        else
            local d = kit.dist(l.ends[1], e.pos)
            if d < best then
                best, at = d, l
            end
        end
    end
    w.via = at and { l = at, side = side_of(at, e.pos), till = now + 25 }
    w.no_ladder = now + 3
    return at ~= nil
end

-- On the way to a ladder and over it. True: that is what it does now.
local function by_ladder(w, e, now, pace)
    local v = w.via
    if not v then
        return false
    end
    local foot = v.l.ends[v.side]
    if v.l.gone or not game.entity(v.l.id) or now > v.till then
        w.via = nil
        return false
    end
    if (e.pos.x - foot.x) ^ 2 + (e.pos.z - foot.z) ^ 2 < 1.7 then
        walk.halt(w)
        if now >= (v.l.next or 0) then
            cross(w, e, v.l, v.side, now)
        else
            clip(w, nil)
        end
        return true
    end
    local how = walk.go(w, e, foot, 0.8, w.how.speed * pace, 1300)
    if how == "stuck" and kit.dist(e.pos, foot) > 2 then
        w.via, w.no_ladder = nil, now + 8
        return false
    end
    clip(w, if how == "walking" then (if w.bag or w.captive then "carry" else "walk") else nil)
    return true
end

-- Back to a gate, or just away when all are broken.
local function homeward(w, e, now, pace)
    local g = w.group
    w.since = w.since or now
    local full = w.bag or w.captive
    if by_ladder(w, e, now, pace) then
        return
    end
    local gr = way_out(g, e.pos, w.gate)
    local to, near
    if not gr then
        w.flee = w.flee or now
        local d = combat.flat({ x = e.pos.x - g.m.x, y = 0, z = e.pos.z - g.m.z })
        if kit.dist(e.pos, g.m) > g.far + 6 or now > w.flee + 25 then
            if w.captive then
                town.free(w.captive) -- (no gate to take them through)
                w.captive = nil
            end
            away(w, e)
            return
        end
        local x, z = e.pos.x + d.x * 10, e.pos.z + d.z * 10
        to, near = { x = x, y = nodes.ground(x, z) or e.pos.y, z = z }, 3
    elseif kit.dist(e.pos, gr.gate.pos) < 1.9 * gr.gate.scale or (w.kind == "void_hurler" and now > w.since + 8) then
        pcall(game.play, gr.gate.id, "shake", { once = true })
        away(w, e, gr)
        return
    else
        to, near = gr.gate.pos, 1.3
    end
    local how = walk.go(w, e, to, near, (if full then w.how.laden or w.how.speed else w.how.speed) * pace, 1300)
    clip(w, if how == "walking" then (if full then "carry" elseif w.how.laden then "run" else "walk") else nil)
    if how == "stuck" and not find_ladder(w, e, now) and now > w.since + 12 then
        away(w, e, gr) -- shut in: it steps back through the void
    end
end

-- A climber leans its ladder on the nearest wall, where there is room on both sides. The wall it goes for, or nil.
local function lean_place(b, pos)
    local best, at
    for k = 0, b.len - 1 do
        local x, z = b.x + (if b.turn == 0 then k else 0), b.z + (if b.turn == 0 then 0 else k)
        local dx, dz = if b.turn == 0 then 0 else 1, if b.turn == 0 then 1 else 0
        local y1, y2 = walk.height(x + dx, z + dz), walk.height(x - dx, z - dz)
        if y1 and y2 and math.abs(y1 - y2) <= 2.5 then
            local one = { x = x + 0.5 + dx, y = y1 + 0.02, z = z + 0.5 + dz }
            local two = { x = x + 0.5 - dx, y = y2 + 0.02, z = z + 0.5 - dz }
            if kit.dist(two, pos) < kit.dist(one, pos) then
                one, two = two, one
            end
            local d = kit.dist(one, pos)
            if not best or d < best then
                best, at = d, { [1] = one, [-1] = two, top = (b.ys and b.ys[k + 1] or b.y) + 3.55 }
            end
        end
    end
    return at
end
local function put_ladder(w, e, now)
    if now >= (w.look or 0) or not w.wall or w.wall.gone then
        w.look, w.wall, w.lean = now + 5, nil, nil
        local best = 45
        for _, b in w.group.t.builds do
            if b.done and b.kind == "wall" then
                local d = kit.dist(town.middle_of(b), e.pos)
                for _, l in w.group.ladders do
                    d += if l.wall == b then 30 else 0 -- (each its own piece)
                end
                if d < best then
                    local at = lean_place(b, e.pos)
                    if at then
                        best, w.wall, w.lean = d, b, at
                    end
                end
            end
        end
    end
    local at = w.lean
    if not at then
        return false
    end
    if (e.pos.x - at[1].x) ^ 2 + (e.pos.z - at[1].z) ^ 2 > 2 then
        local how = walk.go(w, e, at[1], 0.8, w.how.speed, 1300)
        clip(w, if how == "walking" then "walk" else nil)
        return how ~= "stuck"
    end
    walk.halt(w)
    w.ladder = false
    game.detach(w.id, "torso")
    local x, z = at[1].x * 0.86 + at[-1].x * 0.14, at[1].z * 0.86 + at[-1].z * 0.14
    local hp = 45 * w.group.might
    local id = game.spawn({ kind = "void_ladder", name = "Ladder", pos = { x = x, y = at[1].y, z = z }, yaw = math.deg(math.atan2(at[-1].z - z, at[-1].x - x)), model = "void_ladder", scale = 0.78, size = { x = 0.8, y = 3.8, z = 0.8 }, props = { max_hp = hp, hp = hp, raid = true } })
    if id then
        table.insert(w.group.ladders, { id = id, wall = w.wall, ends = at, top = at.top, next = now + 0.6 })
        sound.at("build", at[1], 0.5, "planks")
        town.alarm(w.group.t, "A ladder leans on your wall!")
    end
    return true
end

-- An engine throws: a ring on the ground shows where it will land.
local FLIGHT, SPLASH = 2.3, 3
local function throw(w, e, b, now)
    local g, m = w.group, town.middle_of(b)
    local at = { x = m.x + (game.random() - 0.5) * 2, y = b.y, z = m.z + (game.random() - 0.5) * 2 }
    walk.halt(w)
    walk.face(w, at)
    w.next, w.stay, w.clip = now + w.how.every, now + w.how.long, nil
    sound.at("bow_draw", e.pos, 0.9)
    flair.warn(at, SPLASH, w.how.lands + FLIGHT, "#b45cff")
    game.ring({ x = at.x, y = at.y + 0.1, z = at.z }, SPLASH, { color = "#b45cff", seconds = w.how.lands + FLIGHT, size = 5 })
    foes.blow(w.id, "shoot", w.how.long, w.how.lands, function(o)
        local from = { x = o.pos.x, y = o.pos.y + 4.4, z = o.pos.z }
        local dx, dz, G = at.x - from.x, at.z - from.z, 12
        local vx, vy, vz = dx / FLIGHT, (at.y + 1 - from.y + 0.5 * G * FLIGHT * FLIGHT) / FLIGHT, dz / FLIGHT
        sound.at("throw", from, 0.8)
        game.shoot({ from = from, dir = { x = vx, y = vy, z = vz }, speed = math.sqrt(vx * vx + vy * vy + vz * vz), gravity = G, owner = w.id, damage = 0, model = "p_rock", sound = "", life = FLIGHT + 0.3 })
        for k = 1, 7 do -- (a trail of the void behind it)
            local s = k * 0.28
            game.after(s, function()
                game.effect("shadow_trail", { x = from.x + vx * s, y = from.y + vy * s - 0.5 * G * s * s, z = from.z + vz * s })
            end)
        end
        game.after(FLIGHT, function()
            if not table.find(groups, g) then
                return
            end
            flair.effect("shadow_burst", { x = at.x, y = at.y + 1, z = at.z })
            game.effect("explosion", { x = at.x, y = at.y + 0.5, z = at.z })
            sound.at("boss_slam", at, 0.6)
            if not b.gone then
                town.hurt(b, w.how.damage * g.might * (if town.B[b.kind].tiers then 1 else 0.4), at)
            end
            for _, u in table.clone(g.t.units) do
                local q = game.entity(u.id)
                if q and kit.dist(q.pos, at) < SPLASH then
                    game.damage(u.id, 14 * g.might)
                end
            end
            for _, q in kit.players() do
                if kit.dist(q.pos, at) < SPLASH and not health.is_dead(q.id) then
                    game.damage(q.id, 14 * g.might)
                    game.shake(q.id, 0.8, 0.4)
                end
            end
        end)
    end)
end
-- What it throws at: towers first, then walls and gates, then what is nearest (never the hall).
local function mark_of(w, e)
    local best, at
    for i, b in w.group.t.builds do
        if i > 1 and b.done then
            local d = kit.dist(town.middle_of(b), e.pos)
            if d < w.how.reach and d > 7 then
                d += if b.kind == "tower" then 0 elseif town.B[b.kind].tiers then 50 else 100
                if not best or d < best then
                    best, at = d, b
                end
            end
        end
    end
    return at
end

-- One of the people a thief can carry off: the nearest villager no other goes for, while the town has enough.
local function victim_of(w, e, now)
    local g = w.group
    local u = w.victim
    if u and (u.held or not g.t.by_id[u.id] or not game.entity(u.id)) then
        u, w.victim = nil, nil
    end
    if u or now < (w.look or 0) then
        return u
    end
    w.look = now + 1.5
    local people, taken = 0, {}
    for _, o in g.t.units do
        people += if o.kind == "villager" and not o.held then 1 else 0
    end
    for _, o in all do
        if o.victim and o ~= w then
            taken[o.victim] = true
            people -= if not o.captive then 1 else 0
        end
    end
    if people <= g.floor then
        return nil
    end
    local best = 32
    for _, o in g.t.units do
        local q = o.kind == "villager" and not o.held and not taken[o] and game.entity(o.id)
        local d = q and kit.dist(q.pos, e.pos)
        if d and d < best then
            best, w.victim = d, o
        end
    end
    return w.victim
end

-- What a breaker is for: the nearest wall, gate or tower, looked for now and then.
local function wall_near(w, e, now)
    if now >= (w.look or 0) or (w.wall and w.wall.gone) then
        w.look, w.wall = now + 4, nil
        local best = 45
        for _, b in w.group.t.builds do
            if b.done and town.B[b.kind].tiers then
                local d = kit.dist(town.middle_of(b), e.pos)
                if d < best then
                    best, w.wall = d, b
                end
            end
        end
    end
    return w.wall
end

-- A tower a shooter can reach.
local function tower_near(w, e)
    for _, b in w.group.t.builds do
        if b.kind == "tower" and b.done and kit.dist(town.middle_of(b), e.pos) < w.how.reach then
            return b
        end
    end
    return nil
end

-- Enough of the villagers fell: they leave the rest alone, or there would be no town to come back to.
local function spared(g)
    local n = 0
    for _, u in g.t.units do
        n += if u.kind == "villager" then 1 else 0
    end
    return n <= g.floor
end

-- The nearest of the people within `far`.
local function prey_of(w, e, far)
    local best, prey = far, nil
    local taunted = combat.taunted(w.id)
    if taunted then
        prey = game.entity(taunted)
        return prey, kit.dist(prey.pos, e.pos)
    end
    local spare = spared(w.group)
    for _, u in w.group.t.units do
        local o = not u.held and (u.def.soldier or not spare) and game.entity(u.id)
        local d = o and kit.dist(o.pos, e.pos)
        if d and d < best then
            best, prey = d, o
        end
    end
    for _, q in kit.players() do
        local d = kit.dist(q.pos, e.pos)
        if d < best and not health.is_dead(q.id) and not game.prop(q.id, "hidden") then
            best, prey = d, game.entity(q.id)
        end
    end
    return prey, best
end

local function think(w, now)
    local e = game.entity(w.id)
    local g = w.group
    if not e then
        away(w)
        return
    end
    local ill = combat.status(w.id)
    if foes.stunned(w.id) or (ill and ill.root > now) then
        walk.halt(w)
        clip(w, nil)
        return
    end
    local t = g.t
    if not t.builds[1] or now < (w.stay or 0) then -- in the middle of a blow
        return
    end
    local pace = if ill and ill.slow > now then ill.by else 1
    if w.climb then
        return
    elseif w.home or g.home then
        homeward(w, e, now, pace)
        return
    elseif w.kind == "void_hurler" then
        local b = mark_of(w, e)
        if b and now >= w.next then
            throw(w, e, b, now)
        elseif b then
            walk.halt(w)
            clip(w, nil)
        else
            local how = walk.go(w, e, g.m, 14, w.how.speed * pace, 1300)
            clip(w, if how == "walking" then "walk" else nil)
        end
        return
    end
    local steals, shoots, breaks = w.kind == "void_thief", w.kind == "void_shooter", w.how.breaks ~= nil
    local store = breaks and wall_near(w, e, now) or store_near(t, e.pos)
    if w.ladder and w.look_up then -- once it knows the town is shut it goes straight for a wall
        if put_ladder(w, e, now) then
            return
        end
        w.look_up = nil
    end
    -- thieves and breakers only fight who stands before them
    local prey, d = prey_of(w, e, if steals or breaks then w.how.reach elseif shoots then 18 else 13)
    if shoots and now >= w.next then
        local tower = not prey and tower_near(w, e)
        if tower or (prey and d < w.how.reach and game.can_see(w.id, prey.id)) then
            walk.halt(w)
            w.next, w.stay, w.clip = now + w.how.every, now + w.how.long, nil
            local at = if tower then town.middle_of(tower) else prey.pos
            walk.face(w, at)
            void.shoot(w.id, if tower then { x = at.x, y = tower.y + 5, z = at.z } else prey.id, w.how.damage * g.might)
            if tower then
                game.after(w.how.lands + kit.dist(at, e.pos) / 22, function()
                    if not tower.gone then
                        town.hurt(tower, w.how.damage * g.might, at)
                    end
                end)
            end
            return
        end
    end
    if prey and d < (if shoots then w.how.reach * 0.8 else w.how.reach) then
        if shoots then
            walk.halt(w)
            clip(w, nil)
        elseif now >= w.next then
            strike(w, prey.pos, function(at)
                local o = foes.still(at, prey.id, w.how.reach + 0.35)
                if o then
                    game.damage(prey.id, w.how.damage * g.might, w.id)
                    sound.at("tool_hit", o.pos, 0.3)
                    game.effect("shadow_hit", { x = o.pos.x, y = o.pos.y + 1, z = o.pos.z })
                end
            end)
        else
            walk.halt(w)
            clip(w, nil)
        end
        return
    end
    if by_ladder(w, e, now, pace) then
        return
    end
    if steals then
        prey = nil
        local u = w.folk and victim_of(w, e, now)
        local o = u and game.entity(u.id)
        if o and kit.dist(o.pos, e.pos) < w.how.reach + 0.3 then
            if now >= w.next then
                u.cower = now + 1.5 -- (frozen with fear)
                strike(w, o.pos, function(at)
                    if g.t.by_id[u.id] and not u.held and foes.still(at, u.id, w.how.reach + 0.8) then
                        town.seize(u, w.id)
                        w.captive, w.home = u, true
                        sound.at("void_snatch", at.pos, 0.6)
                        town.alarm(t, "They carry off one of your people! Stop the thief")
                    end
                end)
            end
            return
        elseif o then
            prey, pace = o, pace * 1.35 -- (after them, faster than anyone runs)
        end
    end
    if not prey and w.store ~= store then -- (each its own place along the walls)
        w.store, w.spot = store, town.edge_of(store, e.pos, w.id % 30)
    end
    local goal = if prey then prey.pos else w.spot
    local barred = now < (w.barred or -99) + 14 -- a gate fell shut before it: it stays there and hacks at it, or takes a ladder
    if barred then
        walk.halt(w)
    end
    local how = if barred then "stuck" else walk.go(w, e, goal, if prey then w.how.reach * 0.7 elseif shoots then 7 else 0.8, w.how.speed * pace, 1300)
    clip(w, if how == "walking" then (if steals then "run" else "walk") else nil)
    if how == "stuck" and not breaks and now >= (w.busy or 0) then -- shut out: over a ladder, or it waits for the brutes and hacks away meanwhile
        if w.folk and w.victim then
            w.victim, w.look = nil, now + 6
        end
        if w.ladder and put_ladder(w, e, now) then
            w.look_up = true
            return
        elseif find_ladder(w, e, now) then
            return
        end
    end
    if not shoots and (how == "stuck" or not prey) then
        local b = beside(e, if prey then goal else town.middle_of(store))
        if b and (how == "stuck" or how == "there" or b == store) then -- (what they only pass by is left alone)
            if b == store then
                w.busy = now + 2.5 -- (it stands where it wants to be, not shut out)
            end
            walk.halt(w)
            w.to = { x = goal.x, y = goal.y, z = goal.z }
            w.short, w.again = true, now + 2
            if now >= w.next then
                strike(w, town.middle_of(b), function(at)
                    local there = town.B[b.kind].store and b.done and not b.gone
                    if there and steals then
                        if town.rich(t) then
                            grab(w, at)
                        else
                            w.home = true
                        end
                    elseif not b.gone then
                        town.hurt(b, w.how.damage * g.might * (if there then 0.4 elseif breaks then w.how.breaks elseif town.B[b.kind].tiers then WEAK else 0.5), at.pos)
                    end
                end)
            else
                clip(w, nil)
            end
        end
    end
end

-- The next one comes out of a gate.
local function come_out(g, gr)
    local gate, kind = gr.gate, table.remove(gr.out, 1)
    local k, a = void.KINDS[kind], math.rad(gate.yaw)
    local side = (game.random() - 0.5) * 0.9 * gate.scale
    local x, z = gate.pos.x + math.cos(a) * 0.9 - math.sin(a) * side, gate.pos.z + math.sin(a) * 0.9 + math.cos(a) * side
    local folk = kind == "void_thief" and g.t.age >= 2 and not gr.catcher -- one in each squad comes for the people, and takes more to stop
    local id = void.body(kind, { x = x, y = math.max(gate.pos.y, nodes.ground(x, z) or 0) + 0.05, z = z }, gate.yaw, { hp = k.hp * g.might * (if folk then 2.5 else 1), props = { raid = true } })
    if id then
        local w = { id = id, kind = kind, how = k, group = g, gate = gr, next = 0, stay = game.time() + 0.5 }
        all[id] = w
        if kind == "void_climber" then
            w.ladder = true
            game.attach(id, "torso", "void_ladder", { offset = { x = -0.25, y = -1, z = 0.1 }, turn = { 14, 0, 0 }, scale = 0.62 })
        elseif folk then
            w.folk, gr.catcher = true, true
        end
        game.effect("shadow_burst", { x = x, y = gate.pos.y + 0.8, z = z })
    else
        g.left -= 1
    end
end

-- The squads of the next step gather in their gates.
local function step_up(g, now)
    g.step += 1
    g.step_at, g.thin = now, nil
    if g.step == g.plan.steps then
        g.till = now + LONG
    end
    for i, gr in g.gates do
        if not gr.broken then
            gr.catcher = nil
            for _, kind in siege.squad(g.plan, g.step, i, g.has, g.lean and g.lean.kind) do
                table.insert(gr.out, kind)
            end
        end
    end
    local s = siege.AGES[g.plan.age].steps[g.step]
    if g.step > 1 then
        local hollow = (s.tool == "c" and not g.has.walls) or (s.tool == "b" and not g.has.forts)
        town.tell(g.t, "Step " .. g.step .. " of " .. g.plan.steps .. ". " .. (if hollow then "More of them come" else s.say), 7)
        for _, q in kit.players() do
            if g.t.p == q.id or kit.dist(q.pos, g.m) < FAR then
                sound.to(q.id, "horn", 0.6)
            end
        end
    end
end

-- A gate is broken: what went through comes back, and the squads it still had stay away.
local function gate_down(g, gr)
    local t = g.t
    gr.broken = true
    local lost = #gr.out + (g.plan.steps - g.step) * siege.SQUAD
    g.left -= lost
    g.fell += lost
    gr.out = {}
    local shut = 0
    for _, o in g.gates do
        shut += if o.broken then 1 else 0
    end
    local back = haul(gr.took, gr.folk)
    for res, n in gr.took do
        town.recover(t, res, n)
        g.got -= n
    end
    for k = 1, gr.folk do
        local a = math.rad(gr.gate.yaw) + (k - 2) * 0.6
        local x, z = gr.gate.pos.x + math.cos(a) * 2, gr.gate.pos.z + math.sin(a) * 2
        town.add_unit(t, "villager", { x = x, y = nodes.ground(x, z) or gr.gate.pos.y, z = z })
        g.got -= PEOPLE
    end
    gr.took, gr.folk = {}, 0
    if shut == #g.gates then
        g.home = true
        town.tell(t, (if back then "The last gate breaks and gives back " .. back else "The last gate breaks") .. "! The raid is broken", 8)
    else
        town.tell(t, (if back then "A gate breaks and gives back " .. back else "A gate breaks! No more come out of it") .. ". " .. #g.gates - shut .. (if #g.gates - shut == 1 then " is" else " are") .. " left", 7)
    end
end

local function lead(g, now)
    local t = g.t
    local near = false
    for _, q in kit.players() do
        near = near or kit.dist(q.pos, g.m) < LEFT
    end
    if not t.builds[1] or not near then -- nobody sees the end of it
        for _, w in table.clone(all) do
            if w.group == g then
                away(w, game.entity(w.id), way_out(g, g.m, w.gate))
            end
        end
        over(g)
        return
    end
    for _, gr in g.gates do
        if gr.gate and gr.gate.state == "shut" and not gr.broken then
            gate_down(g, gr)
        end
    end
    local alive, thieves, waiting = 0, 0, 0
    for _, w in all do
        if w.group == g then
            alive += 1
            thieves += if (w.kind == "void_thief" or w.kind == "void_climber") and not w.home then 1 else 0
        end
    end
    if g.home then
        for _, gr in g.gates do -- those not out yet stay where they are
            g.left -= #gr.out
            gr.out = {}
        end
        g.left = alive
    else
        for _, gr in g.gates do
            if gr.out[1] and gr.gate.state == "open" and alive < ALIVE and now >= math.max(gr.next, gr.gate.next) then
                gr.next = now + 0.8
                alive += 1
                come_out(g, gr)
            end
            waiting += #gr.out
        end
        if g.got >= ENOUGH * g.n then
            g.home = true
            town.tell(t, "They have enough, and turn back to their gates. Break one, and it gives back what went through", 8)
        elseif waiting == 0 and g.step < g.plan.steps then
            if alive <= g.plan.gates * siege.SQUAD * 0.3 then
                g.thin = g.thin or now + REST
            end
            if now > g.step_at + STEP or (g.thin and now > g.thin) then
                step_up(g, now)
            end
        elseif waiting == 0 then
            g.home = (thieves == 0 and now > (g.lies or 0)) or now > g.till or #t.units == 0 -- (nobody left: enough)
        end
    end
    if g.left <= 0 then
        over(g)
    end
end

local tick = 0
game.on("tick", function()
    if not groups[1] and not next(all) then
        return
    end
    tick += 1
    local now = game.time()
    for id, w in table.clone(all) do
        if w.climb and game.entity(id) then
            climb(w, now)
        end
        if (id + tick) % 7 == 0 then
            think(w, now)
        end
        -- who is carried off rides on its hands
        local u = w.captive
        local e = u and u.held == id and game.entity(u.id) and game.entity(id)
        if e then
            game.move(u.id, { x = e.pos.x, y = e.pos.y + 0.85, z = e.pos.z }, e.yaw + 90)
        end
    end
    if tick % 5 == 0 then
        for _, g in table.clone(groups) do
            lead(g, now)
        end
    end
end)

local COMPASS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }

-- Where a gate can stand outside a town, on a side (0 to 7, from the east round to the south) or
-- on the first after it that has room. Returns the place and the side.
local function gate_spot(t, side)
    local m = town.middle_of(t.builds[1])
    for k = 0, 7 do
        for r = 32, 92, 6 do
            local a = (side + k) * math.pi / 4 + (game.random() - 0.5) * 0.4
            local x, z = math.floor(m.x + math.cos(a) * r) + 0.5, math.floor(m.z + math.sin(a) * r) + 0.5
            local free = true
            for _, b in t.builds do
                local o = town.middle_of(b)
                if (o.x - x) ^ 2 + (o.z - z) ^ 2 < CLEAR * CLEAR then
                    free = false
                    break
                end
            end
            local y = free and nodes.ground(x, z)
            if y and y >= 1 and walk.height(math.floor(x), math.floor(z)) then
                return { x = x, y = y, z = z }, (side + k) % 8
            end
        end
    end
    return nil
end

local function names(sides)
    local list = {}
    for i, side in sides do
        list[i] = COMPASS[side + 1]
    end
    return if #list > 1 then table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list] else list[1]
end

-- n sides of a town, spread round it.
local function sides_of(n)
    local first, out = game.random(0, 7), {}
    for i = 1, n do
        out[i] = (first + math.floor((i - 1) * 8 / n + 0.5)) % 8
    end
    return out
end

local function tear(t, side, seconds, taken)
    local pos, at = gate_spot(t, side)
    if not pos or table.find(taken, at) then
        return nil
    end
    local m, might = town.middle_of(t.builds[1]), town.might(t)
    return void.open({ pos = pos, yaw = math.deg(math.atan2(m.z - pos.z, m.x - pos.x)), scale = 1.3 + 0.25 * t.age, hp = GATE_HP * might, tear = seconds, tame = true }), at
end

-- The gates of a raid begin to tear. Returns them ({ gate, side }), fewer where there is no room.
local function tear_all(t, plan, seconds)
    local out, taken = {}, {}
    for _, side in sides_of(plan.gates) do
        local gate, at = tear(t, side, seconds, taken)
        if gate then
            table.insert(out, { gate = gate, side = at })
            table.insert(taken, at)
        end
    end
    return out, taken
end

local function floor_of(t)
    local n = 0
    for _, u in t.units do
        n += if u.kind == "villager" then 1 else 0
    end
    return math.max(3, math.ceil(n * LEAVE))
end

-- A raid comes. o: plan (siege.luau; nil: what the town draws), gates (those that tear open
-- already), has, lean. Returns how many come.
function R.raid(t, o)
    o = o or {}
    local plan, gates, sides = table.clone(o.plan or town.raid_plan(t)), o.gates, {}
    if not gates or #gates == 0 then
        gates = tear_all(t, plan, 4)
    end
    if #gates == 0 then
        return 0
    end
    plan.gates = #gates
    plan.n = plan.gates * plan.steps * siege.SQUAD
    local m, now = town.middle_of(t.builds[1]), game.time()
    local g = { t = t, m = m, gates = {}, ladders = {}, plan = plan, has = o.has or town.forts(t), lean = o.lean, far = 0, got = 0, left = plan.n, n = plan.n, fell = 0, might = siege.might(plan.age), step = 0, till = now + 999, floor = floor_of(t) }
    for i, q in gates do
        g.gates[i] = { gate = q.gate, side = q.side, out = {}, took = {}, folk = 0, next = 0 }
        g.far = math.max(g.far, kit.dist(q.gate.pos, m))
        sides[i] = q.side
    end
    g.ring = now + 4 -- (the horn first)
    step_up(g, now)
    table.insert(groups, g)
    t.alarmed = now + 1200 -- (the bell is rung below until it is over)
    t.raid = { side = sides[1], sides = sides, from = names(sides), n = plan.n, group = g, lost = 0, since = now }
    town.tell(t, "The void comes from the " .. names(sides) .. ": " .. plan.n .. " of them. " .. siege.AGES[plan.age].steps[1].say, 7)
    for _, q in kit.players() do
        if t.p == q.id or kit.dist(q.pos, m) < FAR then
            sound.to(q.id, "horn", 0.7)
        end
    end
    return plan.n
end

-- Who falls while the gate is open gets up as one of theirs, unless it closes in time. (A horse just runs.)
town.fallen = function(t, u, e)
    local g = t.raid and t.raid.group
    local gr = g and not g.home and g.plan.age >= 2 and way_out(g, e.pos) -- (looters raise nobody)
    if not gr or u.def.line == "horse" then
        return false
    end
    g.lies = game.time() + RISE + 3 -- (the others wait for them)
    void.fall(e, gr.gate, RISE, { hp = u.def.hp * 0.7, props = { raid = true } }, function(id)
        if not table.find(groups, g) then
            game.remove(id)
            return
        end
        all[id] = { id = id, kind = "void_fallen", how = void.KINDS.void_fallen, group = g, gate = gr, next = 0, stay = 0 }
        g.left += 1
        g.n += 1
        if not g.told then
            g.told = true
            town.tell(t, "The fallen rise for the void! Break the gates to stop it", 7)
        end
    end)
    return true
end

-- One raider at a place (the developer menu).
function R.one(t, kind, pos)
    local m = town.middle_of(t.builds[1])
    local gr = { gate = { pos = pos, state = "open", next = 0, scale = 1, yaw = 0 }, side = 0, out = { kind }, took = {}, folk = 0, next = 0 }
    local g = { t = t, m = m, gates = { gr }, ladders = {}, plan = { age = t.age, gates = 1, steps = 1, n = 1 }, has = town.forts(t), far = 60, got = 0, left = 1, n = 1, fell = 0, might = town.might(t), step = 1, floor = floor_of(t), step_at = game.time(), till = game.time() + LONG, lies = game.time() + 60 }
    table.insert(groups, g)
    come_out(g, gr)
end

-- Called at dusk, `seconds` before night: who will come tonight, and from where, is known now.
function R.dusk(seconds)
    for _, t in town.towns do
        if not t.loading and t.builds[1].done and not t.raid then
            if (t.nights or 0) >= 1 and not horde.raiding(t) and town.tempts(t) then
                local plan, has = town.raid_plan(t), town.forts(t)
                local gates, sides = {}, {}
                for _, q in kit.players() do
                    if #gates == 0 and kit.dist(q.pos, town.middle_of(t.builds[1])) < FAR then
                        gates, sides = tear_all(t, plan, seconds)
                    end
                end
                if #gates == 0 then
                    sides = sides_of(plan.gates)
                else
                    plan.gates = #gates
                    plan.n = plan.gates * plan.steps * siege.SQUAD
                end
                local lean, tool = lean_of(t, has), siege.tool(plan, has)
                t.raid = { side = sides[1], sides = sides, from = names(sides), n = plan.n, plan = plan, has = has, at = game.time() + seconds, lost = 0, gates = gates, lean = lean }
                town.tell(t, "The air tears in the " .. names(sides) .. ". At nightfall: " .. plan.n .. " of the void" .. (if plan.steps > 1 then " in " .. plan.steps .. " steps" else "") .. (if lean then ", more " .. lean.name .. " than usual" else ""), 7)
                local tip = if tool then siege.TIPS[tool] elseif lean then lean.tip else nil
                if tip then
                    game.after(7.5, function()
                        if t.raid and t.raid.at then
                            town.tell(t, tip, 7)
                        end
                    end)
                end
                sound.at("horn", town.middle_of(t.builds[1]), 0.35)
            else
                t.calm = true
            end
        end
    end
end

-- Where the raiders of a town are now, all together: a place, and how many; or nil.
function R.where(t)
    local x, z, n = 0, 0, 0
    for id, w in all do
        local e = w.group.t == t and game.entity(id)
        if e then
            x, z, n = x + e.pos.x, z + e.pos.z, n + 1
        end
    end
    if n == 0 and t.raid then
        local g = t.raid.group
        local q = if g then way_out(g, g.m) or g.gates[1] else t.raid.gates[1]
        return q and q.gate.pos, 0
    end
    return if n > 0 then { x = x / n, z = z / n } else nil, n
end

-- How the raid on a town stands, in a line (nil: none), and its colour.
function R.news(t)
    local r = t.raid
    if not r then
        return nil
    elseif r.at then
        return (if #r.sides > 1 then "Gates in the " else "Gate in the ") .. r.from .. ": " .. r.n .. " come in " .. math.max(1, math.ceil(r.at - game.time())) .. " s", "#FFC23D"
    end
    local g, now = r.group, game.time()
    local m, near, robbed, runs, held, waiting = town.middle_of(t.builds[1]), math.huge, false, 0, 0, false
    for _, gr in g.gates do
        waiting = waiting or gr.out[1] ~= nil
    end
    for id, w in all do
        local e = w.group == g and game.entity(id)
        if e then
            near = math.min(near, kit.dist(e.pos, m))
            robbed = robbed or (w.bag ~= nil and not w.home)
            runs += if w.home and w.bag then 1 else 0
            held += if w.captive then 1 else 0
        end
    end
    local what
    if held > 0 then
        what = "they carry off " .. held .. " of your people"
    elseif robbed then
        what = "they are in your warehouse"
    elseif runs > 0 then
        what = runs .. " run off with your goods"
    else
        for _, b in t.builds do
            if b.hit and now - b.hit < 4 then
                what = "they break your " .. string.lower(town.B[b.kind].name)
                break
            end
        end
    end
    what = what or (if g.home then "they go home" elseif waiting then "more come out" elseif near < 1e6 then math.floor(near) .. " m from the hall" else "far off")
    return "Raid from the " .. r.from .. (if g.plan.steps > 1 then ", step " .. g.step .. " of " .. g.plan.steps else "") .. ": " .. g.left .. " left, " .. what, "#FF6A5A"
end

-- The alarm. Whoever is near a town that is raided, or founded it, sees it in a bar at the top of the
-- screen: before nightfall that a gate opens, and from then on that the town is under attack and how
-- many are left. They hear the horn, then the bell again and again, and the fight music
-- (main.luau asks R.alarm). A red light burns over the hall, seen from far off.
local RING = 11 -- seconds from bell to bell
local alarmed = {} -- player -> their town is under attack

function R.alarm(p)
    return alarmed[p] == true
end

local function beacon(g)
    if not g.lights then
        local m = town.middle_of(g.t.builds[1])
        local top = { x = m.x, y = m.y + 11, z = m.z } -- (over the roof of every age)
        g.lights = {
            game.light(top, 34, { color = "#ff3a24", strength = 4, flicker = 0.5 }),
            game.beam({ x = m.x, y = m.y + 17, z = m.z }, { x = m.x, y = m.y + 70, z = m.z }, { color = "#ff4a30", size = 14, seconds = 0 }),
        }
    end
end

local blink = false
game.every(0.5, function()
    blink = not blink
    local now = game.time()
    for _, g in groups do
        if g.t.raid and g.t.raid.group == g and g.t.builds[1] then
            beacon(g)
        end
    end
    for _, q in kit.players() do
        local at -- (one under attack before one that only waits for the night)
        for _, t in town.towns do
            if t.raid and t.builds[1] and (t.p == q.id or kit.dist(q.pos, town.middle_of(t.builds[1])) < FAR) and (not at or t.raid.group) then
                at = t
            end
        end
        local text, color, title, left
        local g = at and at.raid.group
        if at then
            text, color = R.news(at)
            title = if g then (if at.p == q.id then "Your village" else town.title(at)) .. " is under attack" elseif #at.raid.sides > 1 then #at.raid.sides .. " void gates open" else "A void gate opens"
            left = g and math.clamp(math.ceil(100 * g.left / g.n), 1, 100)
            if g then
                color = if blink then "#FFD2C8" else "#FF6A5A"
            end
        end
        if g and now >= (g.ring or 0) then
            sound.to(q.id, "bell", 0.5)
            game.after(0.9, function()
                sound.to(q.id, "bell", 0.5)
            end)
        end
        alarmed[q.id] = g ~= nil
        combat.low[q.id] = at ~= nil
        game.ui_set(q.id, "t_raid", text)
        game.ui_set(q.id, "t_raidc", color)
        game.ui_set(q.id, "t_raidh", title)
        game.ui_set(q.id, "t_raidn", left)
    end
    for _, g in groups do
        if now >= (g.ring or 0) then
            g.ring = now + RING
        end
    end
end)
game.on("leave", function(p)
    alarmed[p], combat.low[p] = nil, nil
end)

-- Called when night falls.
function R.nightfall()
    for _, t in town.towns do
        local near = false
        for _, q in kit.players() do
            near = near or (t.builds[1] ~= nil and kit.dist(q.pos, town.middle_of(t.builds[1])) < FAR)
        end
        if not t.loading and t.builds[1].done then
            t.nights = (t.nights or 0) + 1
            local plan, calm = t.raid, t.calm
            t.raid, t.calm = nil, nil
            if plan and not plan.at then
                t.raid = plan -- the last one is still here
            elseif plan or (not calm and t.nights > 1 and not horde.raiding(t) and town.tempts(t)) then -- the first night is quiet
                if near then
                    R.raid(t, plan)
                else -- nobody is there to see it
                    for _, q in plan and plan.gates or {} do
                        void.shut(q.gate, "gone")
                    end
                    local text = town.raid_news(town.raid_unseen(t, if plan then plan.n else town.raiders(t)))
                    for _, q in kit.players() do
                        host.note(q.id, "Word from the " .. string.lower(town.title(t)) .. ": " .. text, 9)
                    end
                end
            end
            t.dirty = true
        end
    end
end

function R.clear()
    for _, g in groups do
        dark(g)
    end
    table.clear(all)
    table.clear(groups)
    table.clear(alarmed)
    table.clear(combat.low)
    for _, key in { "t_raid", "t_raidc", "t_raidh", "t_raidn" } do
        game.ui_set(nil, key, nil)
    end
end

return R
