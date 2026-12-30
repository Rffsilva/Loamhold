-- Night raids: the void opens a gate outside a town and comes for what lies in its warehouses.
-- world: none
--
-- The gate and the bodies are void.luau's (tame: they do nothing by themselves). Here they are led:
-- thieves go for the warehouses and carry goods back through the gate, fighters and shooters go for
-- whoever is in the way, breakers for walls and towers. When no thief is left, or it takes too long, the others go home too and the gate closes.
-- Break the gate and it gives back what went through it.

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
local R = {}

local FAR = 120 -- a town further away than this from every player has its raids worked out
local LEFT = 150 -- with nobody this near any more the raid is over: they got away with what they hold
local LONG = 260 -- seconds until they go home
local BAG, GRAB = 45, 15 -- what one thief carries off, and takes at a time
local RISE = 10 -- seconds someone who fell lies there before they get up as one of theirs
local CLEAR = 14 -- a gate stays this far from every building
local GATE_HP = 260 -- times how strong they are

local host = {}
function R.setup(h)
    host = h
end

local all = {} -- id -> raider
local groups = {} -- raids under way

-- What a raid is mostly made of, known at dusk: how much more of that kind comes, from which age, and what helps.
local LEANS = {
    { kind = "void_thief", age = 1, name = "thieves", tip = "keep people close to the warehouses" },
    { kind = "void_fighter", age = 1, name = "fighters", tip = "stand behind walls and gates" },
    { kind = "void_shooter", age = 2, name = "shooters", tip = "run them down, riders do it best" },
    { kind = "void_breaker", age = 3, name = "wall breakers", tip = "watchtowers and archers stop them" },
}
local LEAN = 0.45
local function lean_of(t)
    local list = {}
    for _, l in LEANS do
        if t.age >= l.age then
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

local function over(g)
    dark(g)
    local t = g.t
    local i = table.find(groups, g)
    if i then
        table.remove(groups, i)
    end
    void.shut(g.gate, "beaten")
    if t.builds[1] and town.towns[t.name] == t then
        local lost = t.raid and t.raid.lost or 0
        town.tell(t, "The raid is over: " .. g.fell .. " of " .. g.n .. " fell. " .. (if next(g.took) then "They got away with " .. town.cost_text(g.took) else "They got nothing") .. (if lost > 0 then ", and you lost " .. lost .. " people" else ""), 9)
        if not next(g.took) and lost == 0 then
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

-- Gone from here, with what it holds.
local function away(w, e)
    local g = w.group
    if w.bag then
        g.took[w.bag.res] = (g.took[w.bag.res] or 0) + w.bag.n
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

-- Back to the gate, or just away when it is broken.
local function homeward(w, e, now, pace)
    local g = w.group
    w.since = w.since or now
    local to, near = g.gate.pos, 1.3
    if g.gate.state == "shut" then
        local d = combat.flat({ x = e.pos.x - g.m.x, y = 0, z = e.pos.z - g.m.z })
        if kit.dist(e.pos, g.m) > g.far + 6 or now > w.since + 25 then
            away(w, e)
            return
        end
        local x, z = e.pos.x + d.x * 10, e.pos.z + d.z * 10
        to, near = { x = x, y = nodes.ground(x, z) or e.pos.y, z = z }, 3
    elseif kit.dist(e.pos, to) < 1.9 * g.gate.scale then
        pcall(game.play, g.gate.id, "shake", { once = true })
        away(w, e)
        return
    end
    local how = walk.go(w, e, to, near, (if w.bag then w.how.laden or w.how.speed else w.how.speed) * pace, 1300)
    clip(w, if how == "walking" then (if w.bag then "carry" elseif w.how.laden then "run" else "walk") else nil)
    if how == "stuck" and now > w.since + 12 then
        away(w, e) -- shut in: it steps back through the void
    end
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

-- The nearest of the people within `far`.
local function prey_of(w, e, far)
    local best, prey = far, nil
    local taunted = combat.taunted(w.id)
    if taunted then
        prey = game.entity(taunted)
        return prey, kit.dist(prey.pos, e.pos)
    end
    for _, u in w.group.t.units do
        local o = game.entity(u.id)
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
    if w.home or g.home then
        homeward(w, e, now, pace)
        return
    end
    local steals, shoots, breaks = w.kind == "void_thief", w.kind == "void_shooter", w.kind == "void_breaker"
    local store = breaks and wall_near(w, e, now) or store_near(t, e.pos)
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
    if steals then
        prey = nil
    end
    if not prey and w.store ~= store then -- (each its own place along the walls)
        w.store, w.spot = store, town.edge_of(store, e.pos, w.id % 30)
    end
    local goal = if prey then prey.pos else w.spot
    local how = walk.go(w, e, goal, if prey then w.how.reach * 0.7 elseif shoots then 7 else 0.8, w.how.speed * pace, 1300)
    clip(w, if how == "walking" then (if steals then "run" else "walk") else nil)
    if not shoots and (how == "stuck" or not prey) then
        local b = beside(e, if prey then goal else town.middle_of(store))
        if b and (how == "stuck" or b.kind ~= "wall" or not w.way) then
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
                        town.hurt(b, w.how.damage * g.might * (if there then 0.4 elseif breaks then 1.6 else 1), at.pos)
                    end
                end)
            else
                clip(w, nil)
            end
        end
    end
end

-- The next one comes out of the gate.
local function come_out(g)
    local kind = table.remove(g.out, 1)
    local k, a = void.KINDS[kind], math.rad(g.gate.yaw)
    local side = (game.random() - 0.5) * 0.9 * g.gate.scale
    local x, z = g.gate.pos.x + math.cos(a) * 0.9 - math.sin(a) * side, g.gate.pos.z + math.sin(a) * 0.9 + math.cos(a) * side
    local id = void.body(kind, { x = x, y = math.max(g.gate.pos.y, nodes.ground(x, z) or 0) + 0.05, z = z }, g.gate.yaw, { hp = k.hp * g.might, props = { raid = true } })
    if id then
        all[id] = { id = id, kind = kind, how = k, group = g, next = 0, stay = game.time() + 0.5 }
        game.effect("shadow_burst", { x = x, y = g.gate.pos.y + 0.8, z = z })
    else
        g.left -= 1
    end
end

local function lead(g, now)
    local t = g.t
    local near = false
    for _, q in kit.players() do
        near = near or kit.dist(q.pos, g.m) < LEFT
    end
    if not t.builds[1] or not near then -- nobody sees the end of it
        g.left -= #g.out
        g.out = {}
        for _, w in table.clone(all) do
            if w.group == g then
                away(w, game.entity(w.id))
            end
        end
        over(g)
        return
    end
    if g.gate.state == "shut" and not g.broken then
        g.broken, g.home = true, true
        g.left -= #g.out
        g.fell += #g.out
        g.out = {}
        if next(g.took) then
            for res, n in g.took do
                town.recover(t, res, n)
            end
            town.tell(t, "The gate breaks and gives back " .. town.cost_text(g.took), 7)
            g.took = {}
        else
            town.tell(t, "The gate breaks! No more of them come", 6)
        end
    end
    if g.out[1] and g.gate.state == "open" and now >= math.max(g.next, g.gate.next) then
        g.next = now + 0.8
        come_out(g)
    end
    if not g.home and #g.out == 0 then
        local thieves = 0
        for _, w in all do
            thieves += if w.group == g and (w.kind == "void_thief" or w.kind == "void_fallen") and not w.home then 1 else 0
        end
        g.home = (thieves == 0 and now > (g.lies or 0)) or now > g.till or #t.units == 0 -- (nobody left: enough)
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
    for id, w in all do
        if (id + tick) % 7 == 0 then
            think(w, now)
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

local function tear(t, side, seconds)
    local pos, at = gate_spot(t, side or game.random(0, 7))
    if not pos then
        return nil
    end
    local m, might = town.middle_of(t.builds[1]), town.might(t)
    return void.open({ pos = pos, yaw = math.deg(math.atan2(m.z - pos.z, m.x - pos.x)), scale = 1.3 + 0.25 * t.age, hp = GATE_HP * might, tear = seconds, tame = true }), at
end

-- Who comes, by the town's age: how much of each kind.
local WHO = {
    { void_thief = 0.65, void_fighter = 0.35 },
    { void_thief = 0.58, void_fighter = 0.27, void_shooter = 0.15 },
    { void_thief = 0.5, void_fighter = 0.24, void_shooter = 0.16, void_breaker = 0.1 },
    { void_thief = 0.45, void_fighter = 0.23, void_shooter = 0.2, void_breaker = 0.12 },
}

-- A raid comes through a gate. `side`: 0 to 7, nil: any; gate: the one that tears open already.
function R.raid(t, n, side, gate, lean)
    if not gate or gate.state == "shut" then
        gate, side = tear(t, side, 4)
        if not gate then
            return 0
        end
    end
    local m, now = town.middle_of(t.builds[1]), game.time()
    local g = { t = t, m = m, gate = gate, far = kit.dist(gate.pos, m), took = {}, out = {}, left = n, n = n, fell = 0, might = town.might(t), next = 0, till = now + LONG }
    local had = {}
    for i = 1, n do -- the kind furthest behind its share comes next
        local most, kind
        for k, share in WHO[t.age] or WHO[4] do
            share = if lean then share * (1 - LEAN) + (if k == lean.kind then LEAN else 0) else share
            local behind = share * i - (had[k] or 0) + (if k == "void_thief" then 0.01 else 0)
            if not most or behind > most then
                most, kind = behind, k
            end
        end
        had[kind] = (had[kind] or 0) + 1
        table.insert(g.out, kind)
    end
    g.ring = now + 4 -- (the horn first)
    table.insert(groups, g)
    t.alarmed = now + LONG * 2 -- (the bell is rung below until it is over)
    t.raid = { side = side, from = COMPASS[side + 1], n = n, group = g, lost = 0, since = now }
    town.tell(t, "The void comes from the " .. COMPASS[side + 1] .. ": " .. n .. " of them", 6)
    for _, q in kit.players() do
        if t.p == q.id or kit.dist(q.pos, m) < FAR then
            sound.to(q.id, "horn", 0.7)
        end
    end
    return n
end

-- Who falls while the gate is open gets up as one of theirs, unless it closes in time. (A horse just runs.)
town.fallen = function(t, u, e)
    local g = t.raid and t.raid.group
    if not g or g.gate.state ~= "open" or u.def.line == "horse" then
        return false
    end
    g.lies = game.time() + RISE + 3 -- (the others wait for them)
    void.fall(e, g.gate, RISE, { hp = u.def.hp * 0.7, props = { raid = true } }, function(id)
        if not table.find(groups, g) then
            game.remove(id)
            return
        end
        all[id] = { id = id, kind = "void_fallen", how = void.KINDS.void_fallen, group = g, next = 0, stay = 0 }
        g.left += 1
        g.n += 1
        if not g.told then
            g.told = true
            town.tell(t, "The fallen rise for the void! Break the gate to stop it", 7)
        end
    end)
    return true
end

-- One raider at a place (the developer menu).
function R.one(t, kind, pos)
    local m = town.middle_of(t.builds[1])
    local g = { t = t, m = m, gate = { pos = pos, state = "shut", scale = 1, yaw = 0 }, broken = true, far = 60, took = {}, out = { kind }, left = 1, n = 1, fell = 0, might = town.might(t), next = 0, till = game.time() + LONG }
    table.insert(groups, g)
    come_out(g)
end

-- Called at dusk, `seconds` before night: who will come tonight, and from where, is known now.
function R.dusk(seconds)
    for _, t in town.towns do
        if not t.loading and t.builds[1].done and not t.raid then
            if (t.nights or 0) >= 1 and town.envied(t) and not horde.raiding(t) and game.random() >= 0.12 * town.rank("quiet") then
                local gate, side
                for _, q in kit.players() do
                    if not gate and kit.dist(q.pos, town.middle_of(t.builds[1])) < FAR then
                        gate, side = tear(t, nil, seconds)
                    end
                end
                side = side or game.random(0, 7)
                t.raid = { side = side, from = COMPASS[side + 1], n = town.raiders(t), at = game.time() + seconds, lost = 0, gate = gate, lean = lean_of(t) }
                local lean = t.raid.lean
                town.tell(t, "The air tears in the " .. COMPASS[side + 1] .. ". At nightfall: " .. t.raid.n .. " of the void" .. (if lean then ", mostly " .. lean.name else ""), 7)
                if lean then
                    game.after(7.5, function()
                        if t.raid and t.raid.at then
                            town.tell(t, "Against " .. lean.name .. ": " .. lean.tip, 7)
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
        local gate = t.raid.gate or (t.raid.group and t.raid.group.gate)
        return gate and gate.pos, 0
    end
    return if n > 0 then { x = x / n, z = z / n } else nil, n
end

-- How the raid on a town stands, in a line (nil: none), and its colour.
function R.news(t)
    local r = t.raid
    if not r then
        return nil
    elseif r.at then
        return "Gate in the " .. r.from .. ": " .. r.n .. (if r.lean then ", mostly " .. r.lean.name .. "," else " come") .. " in " .. math.max(1, math.ceil(r.at - game.time())) .. " s", "#FFC23D"
    end
    local g, now = r.group, game.time()
    local m, near, robbed, runs = town.middle_of(t.builds[1]), math.huge, false, 0
    for id, w in all do
        local e = w.group == g and game.entity(id)
        if e then
            near = math.min(near, kit.dist(e.pos, m))
            robbed = robbed or (w.bag ~= nil and not w.home)
            runs += if w.home and w.bag then 1 else 0
        end
    end
    local what
    if robbed then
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
    what = what or (if g.home then "they go home" elseif g.out[1] then "more come out of the gate" elseif near < 1e6 then math.floor(near) .. " m from the hall" else "far off")
    return "Raid from the " .. r.from .. ": " .. g.left .. " left, " .. what, "#FF6A5A"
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
            title = if g then (if at.p == q.id then "Your village" else town.title(at)) .. " is under attack" else "A void gate opens"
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
            elseif plan or (not calm and t.nights > 1 and town.envied(t) and not horde.raiding(t) and game.random() >= 0.12 * town.rank("quiet")) then -- the first night is quiet
                local n = if plan then plan.n else town.raiders(t)
                if near then
                    R.raid(t, n, plan and plan.side, plan and plan.gate, plan and plan.lean)
                else -- nobody is there to see it
                    if plan and plan.gate then
                        void.shut(plan.gate, "gone")
                    end
                    local text = town.raid_news(town.raid_unseen(t, n))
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
