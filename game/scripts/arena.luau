-- The fighting simulator: a ring of its own, opened from the main menu, to try the classes in.
-- Practice dummies, hurt dummies to heal, a stand with every class's weapon, and four bells: a few
-- weak enemies, a boss, allies who play other classes, and quiet. Nothing done here is saved.
-- world: none
--
-- To the rest of the game it is a world (worlds.practise) with `arena = true`. A class of classes.LIST
-- is on the menu and on a stand by itself; to let an ally play it, add a line to PLAYS.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local classes = require("classes")
local combat = require("combat")
local spells = require("spells")
local bosses = require("bosses")
local worlds = require("worlds")
local aiming = require("aim")
local moves = require("moves")
local foes = require("foes")
local gear = require("gear")
local walk = require("walk")
local stride = require("stride")
local flair = require("flair")
local void = require("void")
local land = require("land")
local M = {}

-- arm(p, item): the class weapon into the hand; hint(p, text, s); feed(p): never hungry here
local host = {}

-- Level grass, far from where worlds are and from the first land.
local X, Y, Z = -400, 5, 900
local MID = { x = X + 0.5, y = Y, z = Z + 0.5 }
local RING = 15 -- as far as the floor of a boss (bosses.luau): it closes there for a fight
local WIDE = 25 -- to the wall
M.AT = { start = { X, Z + 9 }, found = {} }

function M.on()
    local w = worlds.current()
    return w ~= nil and w.arena == true
end

-- Every class, those of the new system first.
function M.classes()
    local list = {}
    for _, new in { true, false } do
        for _, c in classes.LIST do
            if (c.new == true) == new then
                table.insert(list, c)
            end
        end
    end
    return list
end

function M.start()
    return { x = MID.x, y = Y + 0.1, z = MID.z + 9 }
end

---------------------------------------------------------------- the place

local built = false -- the blocks stay when everyone has gone: laid once in each run of the game

local function lay()
    local function box(x0, y0, z0, x1, y1, z1, m)
        land.box({ x = X + x0, y = Y + y0, z = Z + z0 }, { x = X + x1, y = Y + y1, z = Z + z1 }, m)
    end
    local W, R = WIDE, RING
    for d = 4, 1, -1 do -- down or up to the land around
        box(-W - d, d, -W - d, W + 1 + d, 24, W + 1 + d, nil)
        box(-W - d, -10, -W - d, W + 1 + d, -d, W + 1 + d, "ruin_stone")
    end
    box(-W, 0, -W, W + 1, 24, W + 1, nil)
    box(-W, -10, -W, W + 1, 0, W + 1, "ruin_stone")
    box(-R - 1, -1, -R - 1, R + 2, 0, R + 2, "lib_stone")
    box(-R, -1, -R, R + 1, 0, R + 1, "sand")
    for _, s in { { -W, -W, W + 1, -W + 1 }, { -W, W, W + 1, W + 1 }, { -W, -W, -W + 1, W + 1 }, { W, -W, W + 1, W + 1 } } do
        box(s[1], 0, s[2], s[3], 6, s[4], "lib_stone")
    end
    for _, a in { -W, -8, 8, W } do
        for _, b in { { a, -W }, { a, W }, { -W, a }, { W, a } } do
            box(b[1], 6, b[2], b[1] + 1, 7, b[2] + 1, "glowshard")
        end
    end
    box(-W + 1, 0, -W + 3, W, 2, -W + 6, "lib_stone") -- the step the weapons float over
end

-- The bells stand inside the ring, or they could not be reached in a boss fight.
local BELLS = {
    { id = "foes", name = "Enemies", x = -6 },
    { id = "boss", name = "Boss", x = -2 },
    { id = "allies", name = "Allies", x = 2 },
    { id = "quiet", name = "Quiet", x = 6 },
}
local COLOUR = { foes = "#FF8A70", boss = "#FFB04A", allies = "#8FE88F", quiet = "#BFD8FF" }

local hurt_ones = {} -- the dummies to heal

local function furnish()
    for _, b in BELLS do
        local id = game.spawn({ kind = "arena_bell", name = b.name, pos = { x = MID.x + b.x, y = Y, z = MID.z - 12 }, model = "trial_bell", size = { x = 1.2, y = 1.8, z = 0.6 }, props = { bell = b.id } })
        game.label(id, b.name, { height = 2.3, color = COLOUR[b.id] })
    end
    local list = M.classes()
    for i, c in list do
        local x, z = MID.x + (i - (#list + 1) / 2) * math.min(3, 44 / #list), MID.z - 20
        local id = game.spawn({ kind = "arena_stand", name = c.label, pos = { x = x, y = Y + 2.3, z = z }, model = "wp_" .. c.weapon, hover = true, scale = 0.75, size = { x = 0.9, y = 1.6, z = 0.9 }, props = { class = c.id } })
        -- Every other name stands higher, so that long ones beside each other don't overlap.
        game.label(id, c.name, { height = if i % 2 == 0 then 2.1 else 1.7, color = c.colour })
    end
    for k = -1, 1 do
        game.spawn({ kind = "dummy", name = "Practice dummy", pos = { x = MID.x + 18, y = Y, z = MID.z + k * 4 }, yaw = 180, model = "dummy", size = { x = 0.9, y = 1.8, z = 0.9 }, props = { hp = 400, max_hp = 400, keep = true } })
        local id = game.spawn({ kind = "ally", name = "Hurt dummy", pos = { x = MID.x - 18, y = Y, z = MID.z + k * 4 }, model = "dummy", size = { x = 0.9, y = 1.8, z = 0.9 }, props = { hp = 90, max_hp = 300, keep = true, guard = true } })
        table.insert(hurt_ones, id)
    end
end

function M.build()
    bosses.spar(MID)
    if not built then
        built = true
        lay()
    end
    table.clear(hurt_ones)
    furnish()
end

---------------------------------------------------------------- who fights here

local enemies, allies = {}, {} -- entity -> walker

local function here() -- players in the ring's world who stand
    local out = {}
    for _, q in kit.players() do
        if worlds.inside(q.id) and not health.is_dead(q.id) then
            table.insert(out, q)
        end
    end
    return out
end

local function count(list)
    local n = 0
    for _ in list do
        n += 1
    end
    return n
end

local function up(pos, y)
    return { x = pos.x, y = pos.y + y, z = pos.z }
end

-- A place on the sand, `far` from the middle.
local function place(far, turn)
    return { x = MID.x + math.cos(turn) * far, y = Y + 0.05, z = MID.z + math.sin(turn) * far }
end

local function away(list, id)
    local w = list[id]
    list[id] = nil
    walk.halt(w)
    combat.forget(id)
    local e = game.entity(id)
    if e then
        game.effect("poof", e.pos)
        game.remove(id)
    end
end

-- Held, stunned or slowed? Nil when it cannot move, else its pace.
local function pace(w, now)
    local ill = combat.status(w.id)
    if foes.stunned(w.id) or (ill and ill.root > now) then
        stride.halt(w)
        return nil
    end
    return if ill and ill.slow > now then ill.by else 1
end

---------------------------------------------------------------- the weak ones

local GROUP = { "void_fighter", "void_fighter", "void_shooter" }
local MOST = 12

local function call_enemies(p)
    local room = MOST - count(enemies)
    if room < #GROUP then
        host.hint(p, "The ring is full: beat some of them first.", 3)
        return
    end
    local turn = game.random() * math.pi * 2
    for i, kind in GROUP do
        local pos = place(9, turn + i * 0.45)
        local id = void.body(kind, pos, 0, { props = { raid = true, guard = true } })
        if id then
            flair.effect("shadow_burst", up(pos, 0.8))
            enemies[id] = { id = id, kind = kind, how = void.KINDS[kind], next = game.time() + 1 + 0.4 * i, stay = 0 }
        end
    end
end

-- Who called it out (an avatar of earth), else the nearest player or ally.
local function prey_of(e)
    local who = combat.taunted(e.id)
    who = who and game.entity(who)
    if who then
        return who, kit.dist(who.pos, e.pos)
    end
    local best, prey = math.huge, nil
    for _, q in here() do
        local d = kit.dist(q.pos, e.pos)
        if d < best and not game.prop(q.id, "hidden") then
            best, prey = d, q
        end
    end
    for id in allies do
        local o = game.entity(id)
        local d = o and kit.dist(o.pos, e.pos)
        if d and d < best then
            best, prey = d, o
        end
    end
    return prey, best
end

local function think_enemy(w, now)
    local e = game.entity(w.id)
    if not e then
        away(enemies, w.id)
        return
    end
    local k = pace(w, now)
    if not k or now < w.stay then
        return
    end
    local prey, d = prey_of(e)
    if not prey then
        stride.halt(w)
        return
    end
    local how, shoots = w.how, w.kind == "void_shooter"
    if d < how.reach and now >= w.next and (not shoots or game.can_see(w.id, prey.id)) then
        stride.halt(w)
        w.next, w.stay = now + how.every, now + how.long
        walk.face(w, prey.pos)
        if shoots then
            void.shoot(w.id, prey.id, how.damage)
        else
            foes.blow(w.id, "strike", how.long, how.lands, function(at)
                if enemies[w.id] and foes.still(at, prey.id, how.reach + 0.35) then
                    game.damage(prey.id, how.damage, w.id)
                end
            end)
        end
    elseif d > how.reach * 0.8 then
        stride.go(w, e, prey.pos, how.reach * 0.7, how.speed * k, prey.id)
    else
        stride.halt(w)
    end
end

---------------------------------------------------------------- the allies

-- How an ally plays a class: its body, health, and its skills, first the one it likes best.
-- { number, within how many metres of the foe (0: always), how many foes close by it wants }.
-- Only skills that need no player to steer them, and none that takes a shape or a pet.
local PLAYS = {
    warrior = { rig = "hero_smith", hp = 260, near = true, skills = { { 4, 6 }, { 3, 4, 2 }, { 5, 4 }, { 1, 4 } } },
    hunter = { rig = "hero_ranger", hp = 150, skills = { { 1, 24 }, { 2, 18 } } },
    mage = { rig = "hero_scholar", hp = 130, skills = { { 2, 6 }, { 5, 22 }, { 1, 22 } } },
    priest = { rig = "hero_minstrel", hp = 150, skills = { { 2, 0 }, { 5, 22 }, { 1, 22 } } },
}
-- Who comes: the first three that are not the ringer's own class. The healer comes last, so
-- whoever plays a healer has the healing to themselves.
local PARTY = { "warrior", "hunter", "mage", "priest" }
local CLIP = { warrior = "slash", hunter = "shoot", mage = "cast", priest = "cast" }

local function name_tag(id, name)
    local part = health.get(id) / health.max(id)
    game.label(id, name .. "  " .. math.ceil(part * 100) .. "%", { height = 2.3, color = if part > 0.6 then "#8FE88F" elseif part > 0.3 then "#FFD060" else "#FF7060" })
end

local function in_fight(id, yes) -- a boss counts them among those in its ring
    for _, f in bosses.fights do
        f.party[id] = yes
    end
end

local function call_allies(p)
    local class = spells.class_of(p)
    local have, n = {}, 0
    for _, w in allies do
        have[w.class.id] = true
        n += 1
    end
    local e = game.entity(p)
    local came = false
    for _, id in PARTY do
        if n < 3 and not have[id] and not (class and class.id == id) then
            n += 1
            came = true
            local how, c = PLAYS[id], classes.BY_ID[id]
            local pos = place(5, math.atan2(e.pos.z - MID.z, e.pos.x - MID.x) + (n - 2) * 0.7)
            local a = game.spawn({ kind = "ally", name = c.name, pos = pos, rig = how.rig, props = { hp = how.hp, max_hp = how.hp, guard = true, own_rig = how.rig } })
            if a then
                combat.base(a, { walk = 4.6, run = 4.6 })
                combat.buff(a, "ally", 1e6, { might = 0.5 }) -- they help; the fight is the player's to win
                gear.show(a, c.weapon, {}, false, false)
                flair.effect("holy_aura", pos)
                allies[a] = { id = a, class = c, how = how, n = n, next = game.time() + 1, stay = 0, ready = {} }
                name_tag(a, c.name)
                in_fight(a, true)
            end
        end
    end
    host.hint(p, if came then "They fight at your side, but nobody heals them unless you do." else "Your allies are all here.", 5)
end

-- Skill k of its class, as a player's own key would. True when it was cast.
local function cast(w, e, foe, k, now)
    local eye = up(e.pos, 1.5)
    local aim = combat.unit(foe.pos.x - eye.x, foe.pos.y + 0.9 - eye.y, foe.pos.z - eye.z)
    local why = spells.SKILLS[w.class.id][k]({ p = w.id, e = e, pos = e.pos, aim = aim, eye = eye, me = combat.of(w.id) })
    if why then
        return false
    end
    w.ready[k] = now + w.class.skills[k].cd * 1.3
    return true
end

local function strike(w, e, foe)
    local s = w.class.strike
    if not s.model then
        sound.at("sword_swing", e.pos, 0.15)
        game.after(0.2, function()
            local at, o = game.entity(w.id), game.entity(foe.id)
            if at and o and kit.dist(at.pos, o.pos) < s.reach + 1.2 + w.wide then
                combat.hurt(w.id, foe.id, s.damage, s.fx .. "_hit")
            end
        end)
        return
    end
    local from = up(e.pos, 1.3)
    local t = kit.dist(foe.pos, from) / s.speed
    sound.at(if w.class.id == "hunter" then "bow_shot" else "zap_shot", e.pos, 0.15)
    combat.shoot(w.id, {
        from = from, dir = { x = foe.pos.x - from.x, y = foe.pos.y + 0.8 + 0.5 * (s.gravity or 0) * t * t - from.y, z = foe.pos.z - from.z },
        speed = s.speed, gravity = s.gravity, model = s.model, fx = s.fx .. "_hit",
    }, function(id)
        if id then
            combat.hurt(w.id, id, s.damage)
        end
    end)
end

-- The nearest who is awake to fight; practice dummies are left to the players.
local function foe_of(e)
    local best, foe = 34, nil
    for id, o in combat.foes_near(e.pos, 34) do
        local d = kit.dist(o.pos, e.pos)
        if o.kind ~= "dummy" and d < best and not game.hidden(id) then
            best, foe = d, o
        end
    end
    return foe, best
end

local function think_ally(w, now)
    local e = game.entity(w.id)
    if not e then
        away(allies, w.id)
        return
    end
    if now < w.stay then
        return
    end
    local foe, d = foe_of(e)
    if not foe then
        -- beside the nearest player
        local q = kit.nearest_player(e.pos, 80)
        local o = q and game.entity(q)
        if o and kit.dist(o.pos, e.pos) > 6 then
            stride.go(w, e, o.pos, 2.5 + w.n, 4.6, o.id, "run")
        else
            stride.halt(w)
        end
        return
    end
    w.wide = if foe.kind == "boss" then 1.4 else 0
    d -= w.wide
    local reach = if w.how.near then w.class.strike.reach - 0.4 else 14
    if d > reach then
        stride.go(w, e, foe.pos, reach * 0.8 + w.wide, 4.6, foe.id, "run")
        return
    elseif not w.how.near and d < 4 and now > (w.back or 0) then
        -- too close for a bow or a staff: a few steps away
        w.back = now + 3
        local spot = combat.beyond(e.pos, { x = e.pos.x - foe.pos.x, y = 0, z = e.pos.z - foe.pos.z }, 6)
        if spot then
            w.stay = now + 1.1
            stride.go(w, e, spot, 0.8, 4.6, nil, "run")
            return
        end
    end
    if now < w.next then
        stride.halt(w)
        return
    end
    stride.halt(w)
    walk.face(w, foe.pos)
    w.stay = now + 0.5
    for _, s in w.how.skills do
        if now >= (w.ready[s[1]] or 0) and (s[2] == 0 or d <= s[2]) and (not s[3] or #combat.around(e.pos, 4) >= s[3]) and cast(w, e, foe, s[1], now) then
            w.next = now + 1.4
            moves.act(w.id, CLIP[w.class.id])
            return
        end
    end
    w.next = now + math.max(0.8, w.class.strike.every * 1.5)
    moves.act(w.id, CLIP[w.class.id])
    strike(w, e, foe)
end

-- For bosses.luau and combat.luau: who fights on the players' side.
combat.allies = function()
    local out = {}
    for id, w in allies do
        local e = game.entity(id)
        if e then
            table.insert(out, e)
        end
    end
    return out
end
combat.hurt_dummies = function()
    local out = {}
    for _, id in hurt_ones do
        table.insert(out, game.entity(id))
    end
    return out
end

---------------------------------------------------------------- the boss

local turn_of_boss = 1

local function awake()
    for id in bosses.fights do
        return bosses.BY[id]
    end
    return nil
end

local function call_boss(p)
    local now = awake()
    if now then
        host.hint(p, now.name .. " is here already. The bell of quiet sends it away.", 4)
        return
    end
    -- it closes the ring around everyone
    for _, q in here() do
        local x, z = math.clamp(q.pos.x, MID.x - RING + 1, MID.x + RING - 1), math.clamp(q.pos.z, MID.z - RING + 1, MID.z + RING - 1)
        if x ~= q.pos.x or z ~= q.pos.z then
            game.move(q.id, { x = x, y = Y + 0.1, z = z })
        end
    end
    local d = bosses.LIST[turn_of_boss]
    turn_of_boss = turn_of_boss % #bosses.LIST + 1
    bosses.summon(p, d.id, true)
    for id in allies do
        in_fight(id, true)
    end
end

---------------------------------------------------------------- the bells and the stands

local function send_away()
    for id in table.clone(enemies) do
        away(enemies, id)
    end
    for id in table.clone(bosses.fights) do
        bosses.stop(id)
    end
end

local RING_BELL = {
    foes = call_enemies,
    boss = call_boss,
    allies = call_allies,
    quiet = function(p)
        send_away()
        for id in table.clone(allies) do
            away(allies, id)
        end
        for _, q in here() do
            health.heal(q.id, 1000)
            local b = spells.book(q.id)
            table.clear(b.ready)
            for id in b.pools do
                b.pools[id] = 100
            end
        end
        host.hint(p, "Quiet. You are well again and every skill is ready.", 4)
    end,
}

local last_ring = 0

-- Right click on something here. True when it was one of ours.
function M.use(p, id)
    local e = game.entity(id)
    if e and e.kind == "arena_bell" then
        if game.time() - last_ring > 0.5 then
            last_ring = game.time()
            sound.at("bell", e.pos, 0.35)
            RING_BELL[e.props.bell](p)
        end
        return true
    elseif e and e.kind == "arena_stand" then
        local c = classes.BY_ID[e.props.class]
        host.arm(p, c.weapon)
        flair.effect("holy_aura", game.entity(p).pos)
        kit.message(p, c.name, 2)
        game.set_data(p, "me_sim", c.id)
        return true
    end
    return false
end

local function about(e)
    if e.kind == "arena_stand" then
        local c = classes.BY_ID[e.props.class]
        return c.name .. ": " .. c.about .. ". Right click: play it"
    end
    local bell = e.props.bell
    return "Right click: " .. (if bell == "foes" then "two void fighters and a shooter come. Ring again for more"
        elseif bell == "boss" then bosses.LIST[turn_of_boss].name .. " comes. Another boss each time"
        elseif bell == "allies" then "three allies of other classes come to fight with you"
        else "everyone leaves, and you are as good as new")
end

local looking = {}
game.every(0.3, function()
    if not M.on() then
        return
    end
    for _, q in here() do
        local aim, eye = aiming.of(q.id)
        local hit = aim and game.hit_scan(eye, aim, 6, { q.id })
        local e = hit and hit.id and game.entity(hit.id)
        if e and (e.kind == "arena_bell" or e.kind == "arena_stand") then
            if looking[q.id] ~= hit.id then
                looking[q.id] = hit.id
                host.hint(q.id, about(e), 6)
            end
        else
            looking[q.id] = nil
        end
    end
end)

---------------------------------------------------------------- how hard you hit, at the top right

local dealt = {} -- player -> { from, last, sum }: since the first blow of this bout
kit.on("damage", function(_, amount, by)
    if not by or not kit.is_player(by) or not M.on() then
        return
    end
    local now, d = game.time(), dealt[by]
    if not d or now - d.last > 5 then
        d = { from = now, sum = 0 }
        dealt[by] = d
    end
    d.sum, d.last = d.sum + amount, now
end)

function M.line(p)
    local d = dealt[p]
    local text = "Enemies " .. count(enemies) + (if awake() then 1 else 0) .. "   Allies " .. count(allies)
    if d then
        text = "Damage " .. math.floor(d.sum) .. ", " .. math.floor(d.sum / math.max(1, d.last - d.from)) .. " a second   " .. text
    end
    return text
end

---------------------------------------------------------------- by the clock

game.every(0.1, function()
    if not next(enemies) and not next(allies) then
        return
    end
    local now = game.time()
    for _, w in table.clone(enemies) do
        think_enemy(w, now)
    end
    for _, w in table.clone(allies) do
        think_ally(w, now)
    end
end)

game.every(0.5, function()
    if not M.on() then
        return
    end
    for id, w in allies do
        if game.entity(id) then
            name_tag(id, w.class.name)
        end
    end
    for _, id in hurt_ones do
        name_tag(id, "Hurt dummy")
    end
    for _, q in here() do
        host.feed(q.id)
    end
end)

-- What a hurt dummy was given drains away again.
game.every(2, function()
    if M.on() then
        for _, id in hurt_ones do
            local hp = health.get(id)
            if hp > 90 then
                game.damage(id, math.min(15, hp - 90))
            end
        end
    end
end)

kit.on("death", function(id)
    if allies[id] then
        local e, w = game.entity(id), allies[id]
        for _, q in here() do
            host.hint(q.id, "The " .. string.lower(w.class.name) .. " has fallen. The bell of allies calls another.", 4)
        end
        in_fight(id, nil)
        local body = e and game.spawn({ kind = "corpse", pos = e.pos, yaw = e.yaw, rig = e.rig })
        if body then
            pcall(game.play, body, "die")
            game.after(2.4, function()
                if game.entity(body) then
                    game.effect("poof", e.pos)
                    game.remove(body)
                end
            end)
        end
    elseif kit.is_player(id) and M.on() then
        game.after(0.2, function()
            if M.on() and #here() == 0 then
                send_away()
            end
        end)
    end
end)

function M.enter(p)
    dealt[p] = nil
    host.hint(p, "Right click a bell to call enemies, a boss or allies. Behind the bells stands a weapon for every class.", 12)
end

function M.clear()
    for _, list in { enemies, allies } do
        for id in table.clone(list) do
            away(list, id)
        end
    end
    table.clear(hurt_ones)
    table.clear(dealt)
    bosses.spar(nil)
end

function M.setup(h)
    host = h
end

return M
