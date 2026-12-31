-- The assassin, the third of the new classes: a selfish thief of strength, between the ranger and
-- the wizard. Everything at once, then knives until the next moment. Five skills: throws, shadows,
-- movement that attacks, marks, and the Surges, each of which makes one of the other four far more
-- than it was. Unlike the other classes, each skill has four versions of its own.
-- What all new classes share is in school.luau; the bar and the cooldowns are in spells.luau.
-- world: none
--
-- How it works inside:
-- * Whatever is done is done by a body (c.who): the player's, or a shade's (a shadow of the Surge of
--   Shadows, a Shadow Twin). `perform` does it with the first and then with all that follow it.
-- * c.roll is the one critical blow an action can be, shared by all who do it; a body that has a sure
--   one (Vanish, Shadow Step) uses it up with the first action that hits.
-- * Marks listen to the "damage" event, so the blows of friends count too.
-- Bosses are hurt and marked by all of it, but nothing here moves or holds them (C.heavy).

local kit = require("kit/core")
local health = require("kit/health")
local C = require("combat")
local aiming = require("aim")
local flair = require("flair")
local school = require("school")
local gear = require("gear")
local moves = require("moves")
local people = require("people")
local stride = require("stride")
local walk = require("walk")
local title = require("title")

local M = {}

-- (one list for each skill)
M.KINDS = {
    { "kunai", "boomerang", "bola", "bomb" },
    { "vanish", "decoy", "twin", "nightfall" },
    { "cuts", "line", "step", "hook" },
    { "death", "blood", "leech", "slow" },
    { "proliferation", "storms", "shadows", "lightning" },
}
M.NAME = {
    kunai = "Kunai fan", boomerang = "Boomerang", bola = "Bola", bomb = "Smoke bomb",
    vanish = "Vanish", decoy = "Decoy", twin = "Shadow Twin", nightfall = "Nightfall",
    cuts = "Phantom Cut", line = "Rending Line", step = "Shadow Step", hook = "Grapple Hook",
    death = "Death", blood = "Blood", leech = "Leech", slow = "Slow",
    proliferation = "Proliferation", storms = "Storms", shadows = "Shadows", lightning = "Lightning",
}
M.COLOUR = { -- behind the skills
    kunai = "#56687C", boomerang = "#A0662A", bola = "#7A5636", bomb = "#4E8A34",
    vanish = "#4A4A66", decoy = "#6A4AA0", twin = "#7A3AA8", nightfall = "#2E3470",
    cuts = "#A83A56", line = "#B03A34", step = "#5A3AA8", hook = "#7A6236",
    death = "#5C2E8C", blood = "#A82A30", leech = "#2E8A50", slow = "#2C6EA0",
    proliferation = "#8A2E8C", storms = "#40708C", shadows = "#4A2E80", lightning = "#A08A1C",
}
M.LIGHT = { -- what glows
    kunai = "#cfe0f0", boomerang = "#ffb860", bola = "#e8c090", bomb = "#8fdc50",
    vanish = "#a8a0d8", decoy = "#b890ff", twin = "#b06cff", nightfall = "#6a78ff",
    cuts = "#ff7898", line = "#ff6a5c", step = "#a878ff", hook = "#e8c878",
    death = "#b060ff", blood = "#ff4a4a", leech = "#50e88c", slow = "#64c4ff",
    proliferation = "#e060ff", storms = "#90dcff", shadows = "#9060ff", lightning = "#ffe650",
}
M.ICON, M.TITLE = "i_as_", "The shadow arts"
M.SAY = "Four ways for each skill, all yours from the start. V opens this page. Point at a picture to read more."

M.picks = school.picks("as_pick", M.NAME, { "kunai", "vanish", "cuts", "death", "storms" })

function M.element(p, k)
    return M.picks.of(p)[k]
end

-- What spells.luau has to give: sooner(p, share) takes a share off the time until skills 1 to 4 are ready.
local host = { sooner = function(_p, _share) end }
function M.setup(h)
    host = h
end

local magic = school.magic
M.magic = magic
local up, play, keep, floor_of = school.up, school.play, school.keep, school.floor_of
local dist = kit.dist

local FROM_BEHIND = 1.35 -- times the damage, out of a Nightfall
local TWIN = 0.4 -- what a Shadow Twin's blows are worth
local WAVES, BETWEEN = 3, 0.16 -- the Surge of Storms

local function stands(p)
    return game.entity(p) ~= nil and not health.is_dead(p)
end

local S = { {}, {}, {}, {}, {} }
M.SKILLS = S

---------------------------------------------------------------- bodies: the player's and the shades'

-- id -> { id, p, master (whose moves it repeats), sort ("shadow", "twin", "decoy"), k (times the damage),
-- ends, foe, sure, unseen, n }. It is also the walker of walk.luau.
local shades = {}
local surge = {} -- player -> { kind, ends, ... } while a Surge lasts

local function followers(who)
    local list = {}
    for _, s in shades do
        if s.master == who and s.sort ~= "decoy" then
            table.insert(list, s)
        end
    end
    table.sort(list, function(a, b)
        return a.id < b.id
    end)
    return list
end

local function surging(p, kind)
    return surge[p] ~= nil and surge[p].kind == kind
end

local function flash(name, pos, el, more)
    more = more or {}
    more.color = M.LIGHT[el] or el
    return game.flare(name, pos, more)
end

-- The foe this body means, within `range` of it.
local function look(c, range)
    return C.target(c.who, c.aim, c.eye, range)
end

-- Where a throw goes.
local function goal_of(c, range)
    local _, e = look(c, range)
    if e then
        return up(e.pos, 0.9)
    end
    local wall = game.raycast(c.eye, c.aim, range)
    return if wall then wall.point else { x = c.eye.x + c.aim.x * range, y = c.eye.y + c.aim.y * range, z = c.eye.z + c.aim.z * range }
end

-- Where it looks, on the ground.
local function spot_of(c, range)
    return floor_of(C.spot(c.who, c.aim, c.eye, range))
end

---------------------------------------------------------------- blows

local function make_sure(c)
    if shades[c.who] then
        shades[c.who].sure = true
    else
        C.buff(c.p, "sure", 12, { label = "Next hit crits" })
    end
end

-- 1, or C.CRIT: one answer for all that one action hits.
local function crit_of(c)
    if c.sure == nil then
        local s = shades[c.who]
        if s then
            c.sure = s.sure == true
            s.sure = nil
        else
            c.sure = C.of(c.p).buffs.sure ~= nil
            C.unbuff(c.p, "sure")
        end
    end
    if c.sure then
        return C.CRIT
    end
    c.roll.is = c.roll.is or C.crit(c.p)
    return c.roll.is
end

local function show(s)
    if s.unseen then
        s.unseen = nil
        game.show(s.id)
    end
end

local nights = {} -- { p, pos, ends }: the circles of Nightfall
local NIGHT = 7

local function in_night(p, pos)
    for _, n in nights do
        if n.p == p and dist(n.pos, pos) < NIGHT then
            return true
        end
    end
    return false
end

local function behind(pos, e)
    local a = math.rad(e.yaw or 0)
    local to = C.flat({ x = pos.x - e.pos.x, z = pos.z - e.pos.z })
    return to.x * math.cos(a) + to.z * math.sin(a) < -0.2
end

-- A blow of a click or a skill. `harm` is for the player's own body.
local function hit(c, id, harm, fx)
    local e, me = game.entity(id), game.entity(c.who)
    if not e then
        return false
    end
    local crit = crit_of(c)
    harm *= c.k * crit
    if me and in_night(c.p, me.pos) and behind(me.pos, e) then
        harm *= FROM_BEHIND
    end
    if shades[c.who] then
        show(shades[c.who])
    end
    return C.hurt(c.p, id, harm, fx or "steel_hit", crit > 1)
end

-- Harm that goes on by itself: no critical blow, and it gives nobody away.
local function wound(p, id, harm)
    if C.foe(id) and not game.hidden(id) then
        return game.damage(id, harm * C.power(p), p) == true
    end
    return false
end

---------------------------------------------------------------- who does what is done

-- What a shade sees as it does the same.
local function eyes_of(s, c)
    local e = game.entity(s.id)
    if not e then
        return nil
    end
    local eye = up(e.pos, 1.5)
    local foe = s.sort == "shadow" and s.foe and game.entity(s.foe)
    local to = if foe then up(foe.pos, 0.9) else goal_of(c, 30)
    return { p = c.p, who = s.id, e = e, pos = e.pos, eye = eye, aim = C.unit(to.x - eye.x, to.y - eye.y, to.z - eye.z), me = c.me, k = s.k * c.k, roll = c.roll, wave = c.wave }
end

local CLICK = 0 -- (as the number of a skill)

-- c does it, and all who follow c after it. Twins only throw and slash.
local function perform(c, k, cast, clip)
    local no, cd = cast(c)
    if no then
        return no
    end
    for n, s in followers(c.who) do
        if s.sort == "shadow" or k <= 1 then
            game.after(0.06 * n, function()
                local mine = shades[s.id] and stands(c.p) and eyes_of(s, c)
                if mine then
                    walk.face(s, { x = mine.pos.x + mine.aim.x, y = mine.pos.y, z = mine.pos.z + mine.aim.z })
                    moves.act(s.id, clip)
                    s.clip = nil
                    perform(mine, k, cast, clip)
                end
            end)
        end
    end
    return nil, cd
end

-- The same body a moment later, with where it looks then.
local function later(c, wave)
    local e = game.entity(c.p)
    local aim, eye = c.aim, up(e.pos, 1.5)
    if kit.is_player(c.p) then -- (not an ally of the ring)
        aim, eye = aiming.of(c.p)
    end
    return { p = c.p, who = c.p, e = e, pos = e.pos, aim = aim, eye = eye, me = c.me, k = 1, roll = {}, wave = wave }
end

-- A throw: three times in a row during the Surge of Storms.
local function throw(c, k, cast, clip)
    local no, cd = perform(c, k, cast, clip)
    if not no and surging(c.p, "storms") then
        for n = 1, WAVES - 1 do
            game.after(BETWEEN * n, function()
                if stands(c.p) then
                    perform(later(c, n), k, cast, clip)
                end
            end)
        end
    end
    return no, cd
end

---------------------------------------------------------------- 1: Throws

-- Something that only looks: a blade that flies and hurts nobody.
local function dart(c, dir, far, model)
    local from = school.hand(c)
    game.shoot({ from = from, dir = dir, speed = 40, owner = c.p, damage = 0, model = model, effect = "steel_hit", sound = "", life = far / 40, radius = 0.02 })
end

local function turned(v, a)
    return { x = v.x * math.cos(a) - v.z * math.sin(a), y = v.y, z = v.x * math.sin(a) + v.z * math.cos(a) }
end

S[1].kunai = {
    name = "Kunai fan", brief = "{44} damage to all in front, 9 m", act = "flick", tip = "A fan of kunai: {44} damage to every foe within 9 m in front of you",
    cast = function(c)
        play("as_fan", c.pos, 0.35)
        flash("as_fan", { x = c.eye.x + c.aim.x * 0.8, y = c.eye.y - 0.4, z = c.eye.z + c.aim.z * 0.8 }, "kunai", { dir = c.aim })
        for i = -3, 3 do
            dart(c, turned(c.aim, i * 0.17), 9, "p_as_kunai")
        end
        local harm = magic(c.p, 44)
        for _, id in C.cone(c.pos, c.aim, 9, 0.72) do
            if game.can_see(c.who, id) then
                hit(c, id, harm)
            end
        end
    end,
}

local OUT, SPEED = 22, 24
S[1].boomerang = {
    name = "Boomerang", brief = "{22} out and {22} back, 22 m far", act = "flick", tip = "It flies 22 m in a line and comes back to you: {22} damage to every foe in its way, both times",
    cast = function(c)
        play("throw", c.pos, 0.4)
        local to = goal_of(c, OUT)
        local from = school.hand(c)
        local d = C.unit(to.x - from.x, to.y - from.y, to.z - from.z)
        local wall = game.raycast(from, d, OUT)
        local far = if wall then math.max(0.5, wall.distance - 0.4) else OUT
        local id = game.spawn({ kind = "totem", pos = from, model = "p_as_boomerang", scale = 1.1, size = { x = 0.3, y = 0.2, z = 0.3 } })
        flash("as_whirl", id, "boomerang")
        local harm, struck, went, back, last, spin = magic(c.p, 22), {}, 0, false, game.time(), 0
        local at = from
        C.zone({ pos = from, radius = 1, seconds = 4, every = 0, tick = function(z)
            local now = game.time()
            local go = SPEED * (now - last)
            last = now
            local me = game.entity(c.who) or game.entity(c.p)
            if not id or not game.entity(id) or not me then
                z.over = true
                return
            end
            if not back then
                went += go
                at = { x = from.x + d.x * went, y = from.y + d.y * went, z = from.z + d.z * went }
                if went >= far then
                    back, struck = true, {}
                    play("as_spin", at, 0.25)
                end
            else
                local home = up(me.pos, 1.1)
                local left = dist(home, at)
                if left < 0.9 + go then
                    z.over = true
                    play("as_catch", home, 0.25)
                    return
                end
                local k = go / left
                at = { x = at.x + (home.x - at.x) * k, y = at.y + (home.y - at.y) * k, z = at.z + (home.z - at.z) * k }
            end
            spin = (spin + 47) % 360
            game.move(id, at, spin)
            for _, foe in C.around(up(at, -0.8), 1.4) do
                if not struck[foe] then
                    struck[foe] = true
                    play("sword_hit", at, 0.3)
                    hit(c, foe, harm)
                end
            end
        end, on_end = function()
            if id and game.entity(id) then
                game.remove(id)
            end
        end })
    end,
}

local bound = {} -- foe -> until when a bola holds it

-- For the repeated throws: another foe in front, who is not held yet.
local function free_foe(c, range)
    local best, dot = nil, 0.5
    for id, e in C.foes_near(c.eye, range) do
        local to = C.unit(e.pos.x - c.eye.x, e.pos.y + 0.8 - c.eye.y, e.pos.z - c.eye.z)
        local d = to.x * c.aim.x + to.y * c.aim.y + to.z * c.aim.z
        if d > dot and (bound[id] or 0) < game.time() and game.can_see(c.who, id) then
            best, dot = e, d
        end
    end
    return best
end

local stack -- (below)
S[1].bola = {
    name = "Bola", brief = "{14} damage, holds a foe 3 s, 2 mark stacks", act = "flick", tip = "Weights on a rope: {14} damage, the foe can't move for 3 seconds, and if it is marked the mark grows by 2 more. Bosses are not held",
    cast = function(c)
        play("as_bola", c.pos, 0.35)
        local other = c.wave and free_foe(c, 26)
        local to = if other then up(other.pos, 0.9) else goal_of(c, 26)
        local harm = magic(c.p, 14)
        school.fly(c, to, { speed = 30, gravity = 4, model = "p_as_bola", fx = "steel_hit", radius = 0.35 }, function(id, pos)
            if not id then
                return
            end
            play("as_catch", pos, 0.35)
            hit(c, id, harm)
            if game.entity(id) then
                if not C.heavy(id) then
                    C.root(id, 3)
                    bound[id] = game.time() + 3
                    flash("as_bound", id, "bola", { seconds = 3 })
                end
                stack(c.p, id, 2)
            end
        end)
    end,
}

local CLOUD, CLOUD_FOR = 4.5, 8
S[1].bomb = {
    name = "Smoke bomb", brief = "{8} a second for 8 s; half their blows miss", act = "flick", tip = "A cloud of poison for 8 seconds, 9 m wide: foes in it take {8} damage a second and half of their blows and shots miss. Of a boss's, a quarter",
    cast = function(c)
        play("throw", c.pos, 0.35)
        local to = spot_of(c, 20)
        if c.wave then -- beside the first one
            local a = math.atan2(c.aim.z, c.aim.x) + (if c.wave == 1 then 1.9 else -1.9)
            to = floor_of({ x = to.x + math.cos(a) * 5, y = to.y + 0.5, z = to.z + math.sin(a) * 5 })
        end
        local harm = magic(c.p, 8) * c.k
        school.fly(c, up(to, 0.2), { speed = 18, gravity = 14, model = "p_as_bomb", fx = "nature_hit", radius = 0.2 }, function(_, pos)
            pos = floor_of(pos)
            play("as_smoke", pos, 0.45)
            flash("as_cloud", pos, "bomb")
            C.zone({ pos = pos, radius = CLOUD, seconds = CLOUD_FOR, every = 1, tick = function()
                for _, id in C.around(pos, CLOUD) do
                    C.dim(id, "smoke", 0.5, 1.2)
                    wound(c.p, id, harm)
                end
            end })
        end)
    end,
}

---------------------------------------------------------------- the shades themselves

local function leave(s, quietly)
    if shades[s.id] ~= s then
        return
    end
    shades[s.id] = nil
    stride.halt(s)
    gear.forget(s.id)
    local e = game.entity(s.id)
    if e then
        if not quietly then
            flash("as_puff", up(e.pos, 0.9), if s.sort == "decoy" then "decoy" else "twin")
        end
        game.remove(s.id)
    end
    if s.done then
        s.done(e and e.pos)
    end
end

local function dismiss(p, sort)
    for _, s in table.clone(shades) do
        if s.p == p and (not sort or s.sort == sort) then
            leave(s)
        end
    end
end

local function shade(c, sort, pos, seconds, more)
    local e = game.entity(c.p)
    local rig = if sort == "decoy" then "player" else "person_dark"
    local props = if sort == "decoy" then { hp = more.hp, max_hp = more.hp } else { shade = true }
    local id = game.spawn({ kind = "ally", name = if sort == "decoy" then e.name else "Shadow", pos = pos, yaw = e.yaw, rig = rig, props = props })
    if not id then
        return nil
    end
    local s = { id = id, p = c.p, master = c.who, sort = sort, k = 1, ends = game.time() + seconds, n = 1 }
    for key, v in more or {} do
        s[key] = v
    end
    shades[id] = s
    if sort == "decoy" then
        people.be(id, people.look(c.p), people.outfit(c.p))
        gear.copy(c.p, id)
    else
        gear.show(id, C.of(c.p).weapon, {}, false, false)
        game.flare("as_shade", id, { color = M.LIGHT.twin })
    end
    return s
end

-- A place on the ground beside somebody, first on the side `dir` points to.
local function beside(pos, dir, far)
    local a = math.atan2(dir.z, dir.x)
    for _, turn in { 0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, math.pi } do
        local x, z = pos.x + math.cos(a + turn) * far, pos.z + math.sin(a + turn) * far
        for _, y in { 0.05, 1.05, -0.95, 2.05, -1.95 } do
            local at = { x = x, y = pos.y + y, z = z }
            if C.room(at) and not game.raycast(up(pos, 1.2), C.unit(x - pos.x, y, z - pos.z), far) then
                local floor = game.raycast(up(at, 0.2), { x = 0, y = -1, z = 0 }, 1.6)
                if floor then
                    return up(floor.point, 0.03)
                end
            end
        end
    end
    return nil
end

local function put(c, spot, yaw)
    if c.who == c.p then
        if yaw then
            title.turn(c.p, yaw)
        end
        C.undrive(c.p)
        C.soften(c.p, 2)
        game.move(c.p, spot, yaw)
        game.launch(c.p, { x = 0, y = 0, z = 0 })
    elseif game.entity(c.who) then
        walk.place(shades[c.who], spot, yaw)
    end
    c.pos = spot
end

local function streak(from, to, el)
    if dist(from, to) > 0.8 then
        flash("as_streak", up(from, 0.9), el, { target = up(to, 0.9) })
    end
end

-- Where a shade of the Surge goes: each to a foe of its own, if there are enough.
local function own_foe(s, near)
    local taken = {}
    for _, o in shades do
        if o ~= s and o.p == s.p and o.foe then
            taken[o.foe] = true
        end
    end
    local best, d0 = nil, 1e9
    for id, e in C.foes_near(near, 18) do
        local d = dist(e.pos, near) + (if taken[id] then 30 else 0)
        if d < d0 and not game.hidden(id) then
            best, d0 = id, d
        end
    end
    return best
end

local function think(s, now)
    local me, own = game.entity(s.id), game.entity(s.p)
    if not me then
        shades[s.id] = nil
        gear.forget(s.id)
        return
    elseif not own or health.is_dead(s.p) or now >= s.ends or (s.master ~= s.p and not shades[s.master]) then
        leave(s)
        return
    end
    if s.unseen and now > s.unseen then
        show(s)
    end
    if s.sort == "decoy" then
        if now >= (s.call or 0) then
            s.call = now + 1
            for _, id in C.around(me.pos, 10) do
                C.taunt(id, s.id, 1.6)
            end
        end
    elseif s.sort == "shadow" then
        local foe = s.foe and game.entity(s.foe)
        if not foe or dist(foe.pos, own.pos) > 26 then
            s.foe = own_foe(s, own.pos)
            foe = s.foe and game.entity(s.foe)
        end
        local to = if foe then foe.pos else own.pos
        local d = dist(to, me.pos)
        if d > 7 or (s.stuck or 0) > 6 then
            local a = s.n * 2.1
            local at = beside(to, { x = math.cos(a), z = math.sin(a) }, 1.6)
            if at then
                streak(me.pos, at, "shadows")
                walk.place(s, at)
            end
            s.stuck = 0
        elseif d > 2.4 then
            local how = stride.go(s, me, to, 1.7, 7.5, s.foe or s.p, "run")
            s.stuck = if how == "stuck" then (s.stuck or 0) + 1 else 0
        else
            stride.halt(s)
            if foe then
                walk.face(s, to)
            end
        end
    end
end

game.every(0.1, function()
    local now = game.time()
    for _, s in table.clone(shades) do
        think(s, now)
    end
    for i = #nights, 1, -1 do
        if now >= nights[i].ends then
            table.remove(nights, i)
        end
    end
    for id, till in bound do
        if now > till then
            bound[id] = nil
        end
    end
end)

-- A twin stands beside whoever it is the shadow of, a little behind, and glides after them.
game.on("tick", function(dt)
    for _, s in shades do
        local m = s.sort == "twin" and game.entity(s.master)
        local e = m and game.entity(s.id)
        if m and e then
            local a = math.rad(m.yaw)
            local f = { x = math.cos(a), z = math.sin(a) }
            local to = { x = m.pos.x + f.z * 1.1 - f.x * 0.5, y = m.pos.y, z = m.pos.z - f.x * 1.1 - f.z * 0.5 }
            local d = dist(to, e.pos)
            local k = if d > 8 then 1 else math.min(1, dt * 9)
            if d > 0.02 then
                game.move(s.id, { x = e.pos.x + (to.x - e.pos.x) * k, y = e.pos.y + (to.y - e.pos.y) * k, z = e.pos.z + (to.z - e.pos.z) * k }, m.yaw)
            end
            stride.clip(s, if d > 0.35 then "run" else nil)
        end
    end
end)

kit.on("death", function(id)
    local s = shades[id]
    if s then
        leave(s)
    end
end)

---------------------------------------------------------------- 2: Shadows

local UNSEEN = 5
S[2].vanish = {
    name = "Vanish", brief = "Unseen for 5 seconds; your next hit crits", act = "call", tip = "Nobody sees you for 5 seconds and you walk 20% faster. The first blow shows you again, and it always crits",
    cast = function(c)
        play("sk_rogue_3", c.pos, 0.25)
        flash("as_puff", up(c.pos, 0.9), "vanish")
        local s = shades[c.who]
        if s then
            s.unseen = game.time() + UNSEEN
            game.hide(s.id)
        else
            C.buff(c.p, "vanish", UNSEEN, { label = "Vanished", hidden = true, speed = 1.2 })
            C.lose(c.p)
        end
        make_sure(c)
    end,
}

S[2].decoy = {
    name = "Decoy", brief = "Foes strike your copy; it bursts: {40}", act = "call", tip = "A copy of you stands before you for 8 seconds. Foes within 10 m go for it, and when it falls or its time is over it bursts: {40} damage within 4 m. Bosses are not fooled",
    cast = function(c)
        play("sk_rogue_2", c.pos, 0.25)
        flash("as_puff", up(c.pos, 0.9), "decoy")
        local harm = magic(c.p, 40) * c.k
        local at
        shade(c, "decoy", beside(c.pos, c.aim, 1) or c.pos, 8, { hp = 60 + magic(c.p, 60), done = function(pos)
            pos = pos or at
            if not pos or not game.entity(c.p) then
                return
            end
            play("boom", pos, 0.22)
            flash("as_burst", up(pos, 0.8), "decoy")
            for _, id in C.around(pos, 4) do
                wound(c.p, id, harm)
            end
        end })
        at = c.pos
        if c.who == c.p then
            C.lose(c.p)
        end
    end,
}

S[2].twin = {
    name = "Shadow Twin", brief = "Repeats your throws and slashes at 40%", act = "call", tip = "For 8 seconds a shadow stands beside you and repeats every throw and every slash for 40% of the damage",
    cast = function(c)
        play("sk_rogue_2", c.pos, 0.25)
        flash("as_puff", up(c.pos, 0.9), "twin")
        shade(c, "twin", c.pos, 8, { k = TWIN })
        if c.who == c.p then
            C.buff(c.p, "twin", 8, { label = "Shadow Twin" })
        end
    end,
}

S[2].nightfall = {
    name = "Nightfall", brief = "A dark circle: foes lose you, 35% from behind", act = "call", tip = "Night falls around you, 14 m wide, for 7 seconds. In it foes can't see you, also when you strike, and your blows from behind do 35% more. Bosses still see you",
    cast = function(c)
        local pos = floor_of(c.pos)
        play("as_night", pos, 0.4)
        game.flare("as_night", pos, { color = M.LIGHT.nightfall })
        table.insert(nights, { p = c.p, pos = pos, ends = game.time() + 7 })
        C.zone({ pos = pos, radius = NIGHT, seconds = 7, every = 0.15, tick = function()
            local e = game.entity(c.p)
            if e and dist(e.pos, pos) < NIGHT then
                keep(c.p, "night", 0.4, { label = "In the dark", dark = true })
                C.lose(c.p)
            end
        end })
    end,
}

---------------------------------------------------------------- marks

-- foe -> player -> { p, foe, kind, main, ends, n (stacks), dealt, last }. `main` is false on what is
-- marked in passing by the Surge of Lightning: it pops too, but the player's own bar shows the main one.
local marks = {}
local MARK, MOST, WITHIN = 8, 10, 20
local MARKED = { death = "Death mark", blood = "Blood mark", leech = "Leech mark", slow = "Slow mark" }

local function mark_of(p, id)
    return marks[id] and marks[id][p]
end

-- The player's main mark, or nil.
local function main_mark(p)
    for _, of in marks do
        local m = of[p]
        if m and m.main then
            return m
        end
    end
    return nil
end

local function grouped(p)
    return C.friends(p, WITHIN)
end

-- What a mark gives while it is on, by its stacks.
local GIVES = {
    death = function() end,
    blood = function(m, left)
        for _, q in grouped(m.p) do
            C.buff(q, "as_blood", left, { label = "Blood rush x" .. m.n, breath = 0.15 * m.n, speed = 1 + 0.02 * m.n })
        end
    end,
    leech = function(m, left)
        C.buff(m.p, "as_leech", left, { haste = 1 + 0.04 * m.n })
        C.dim(m.foe, "leech", 0.04 * m.n, left)
    end,
    slow = function(m, left)
        C.slow(m.foe, left, 1 - 0.06 * m.n)
    end,
}

local POPS = {
    death = function(m, dead)
        if not dead and m.dealt > 0 then
            game.damage(m.foe, m.dealt * math.min(0.45, 0.25 + 0.02 * m.n), m.p)
        end
    end,
    blood = function(m)
        for _, q in grouped(m.p) do
            C.buff(q, "as_frenzy", 3 + 0.5 * m.n, { label = "Frenzy", flat = magic(m.p, 4) })
        end
    end,
    leech = function(m)
        host.sooner(m.p, math.min(0.6, 0.06 * m.n))
    end,
    slow = function(m, dead)
        if not dead then
            local e = game.entity(m.foe)
            local s = math.min(3, 1 + 0.25 * m.n)
            -- (C.stun takes off more than half for those two: here it is half)
            C.stun(m.foe, s * (if e and e.kind == "boss" then 2 elseif e and e.kind == "warden" then 1.25 else 1))
        end
    end,
}

local function told(m)
    if m.main then
        C.buff(m.p, "as_mark", math.max(0.1, m.ends - game.time()), { label = MARKED[m.kind] .. " x" .. m.n })
    end
end

local function drawn(m)
    local size = math.floor(m.n / 3)
    if m.size ~= size then
        m.size = size
        if m.loop then
            game.flare_stop(m.loop)
        end
        m.loop = flash("as_mark", m.foe, m.kind, { scale = 0.8 + 0.2 * size })
    end
end

local function unmark(m)
    if marks[m.foe] then
        marks[m.foe][m.p] = nil
        if not next(marks[m.foe]) then
            marks[m.foe] = nil
        end
    end
    if m.loop then
        game.flare_stop(m.loop)
    end
    if m.main and game.entity(m.p) then
        C.unbuff(m.p, "as_mark")
    end
end

local function pop(m, dead)
    unmark(m)
    local e = game.entity(m.foe)
    if e and game.entity(m.p) then
        play("as_pop", e.pos, 0.4)
        flash("as_pop", up(e.pos, 1), m.kind, { scale = 0.9 + 0.06 * m.n })
        POPS[m.kind](m, dead)
    end
end

function stack(p, id, more)
    local m = mark_of(p, id)
    if m then
        m.n = math.min(MOST, m.n + more)
        GIVES[m.kind](m, math.max(0.1, m.ends - game.time()))
        told(m)
        drawn(m)
    end
end

local function mark(p, id, kind, main)
    local old = mark_of(p, id)
    if old then
        pop(old)
        if not C.foe(id) then
            return
        end
    end
    if main then -- one real mark at a time: the one before pops
        local was = main_mark(p)
        if was then
            pop(was)
        end
    end
    local m = { p = p, foe = id, kind = kind, main = main, ends = game.time() + MARK, n = 1, dealt = 0, last = {} }
    marks[id] = marks[id] or {}
    marks[id][p] = m
    stack(p, id, 0)
    local e = game.entity(id)
    play("as_mark", e.pos, 0.35)
    flash("lh_burst", up(e.pos, 1), kind)
    return m
end

local echoing = false
kit.on("damage", function(id, amount, by)
    local of = marks[id]
    if not of or amount <= 0 or not by or echoing then
        return
    end
    local now, e = game.time(), game.entity(id)
    for p, m in table.clone(of) do
        local own = by == p
        if own then
            m.dealt += amount
        end
        local g = own and m.main and surge[p]
        if g and g.kind == "proliferation" then
            echoing = true
            for other in g.spread do
                local o = game.entity(other)
                if o and other ~= id then
                    if now > (g.drawn or 0) then
                        flash("as_link", up(e.pos, 1), "proliferation", { target = up(o.pos, 1) })
                    end
                    game.damage(other, amount * g.share, p)
                end
            end
            if now > (g.drawn or 0) then
                g.drawn = now + 0.25
            end
            echoing = false
        end
        -- (many small blows at once are one; a friend's count for all but the mark of Death)
        if (own or (m.kind ~= "death" and not C.foe(by))) and now - (m.last[by] or -1) >= 0.15 then
            m.last[by] = now
            stack(p, id, 1)
        end
    end
end)

kit.on("death", function(id)
    for _, m in table.clone(marks[id] or {}) do
        pop(m, true)
    end
end)

game.every(0.1, function()
    local now = game.time()
    for id, of in table.clone(marks) do
        for p, m in table.clone(of) do
            if not game.entity(p) or not game.entity(id) then
                unmark(m)
            elseif now >= m.ends then
                pop(m)
            end
        end
    end
end)

---------------------------------------------------------------- 3: Movement that attacks

local function riding(c)
    return c.who == c.p and game.seat(c.p) ~= nil
end

local JUMPS, ALONE, REACH = 6, 5, 8
S[3].cuts = {
    name = "Phantom Cut", brief = "Jump between up to 6 foes, {18} each", act = "slash", tip = "You jump from foe to foe within 8 m, up to 6 of them, and cut each for {18}; you end beside the last. If there is only one it is cut 5 times for {13}",
    cast = function(c)
        if riding(c) then
            return "Not while you ride"
        end
        local first = look(c, REACH)
        local left, list = {}, {}
        for _, id in C.around(c.pos, REACH) do
            if id ~= first and game.can_see(c.who, id) then
                table.insert(left, id)
            end
        end
        if first and C.foe(first) then
            table.insert(list, first)
        end
        local at = if #list > 0 then game.entity(first).pos else c.pos
        while #left > 0 and #list < JUMPS do -- always the nearest next
            local best, d0 = 1, 1e9
            for i, id in left do
                local d = dist(game.entity(id).pos, at)
                if d < d0 then
                    best, d0 = i, d
                end
            end
            local id = table.remove(left, best)
            table.insert(list, id)
            at = game.entity(id).pos
        end
        if #list == 0 then
            return "No foe within " .. REACH .. " m"
        end
        local times = if #list == 1 then ALONE else #list
        local harm = magic(c.p, if #list == 1 then 13 else 18)
        local from = c.pos
        for i = 1, times do
            local id = list[math.min(i, #list)]
            local function cut()
                local e, me = game.entity(id), game.entity(c.who)
                if not e or not me or not stands(c.p) then
                    return
                end
                -- to its other side, so that every cut goes through it
                local through = C.flat({ x = e.pos.x - from.x, z = e.pos.z - from.z })
                local a = if #list == 1 then i * 2.2 else 0
                local spot = beside(e.pos, turned(through, a), 1.5)
                if spot then
                    streak(from, spot, "cuts")
                    put(c, spot, if i == times then math.deg(math.atan2(e.pos.z - spot.z, e.pos.x - spot.x)) else nil)
                    from = spot
                end
                play("sword_swing", e.pos, 0.2)
                play("sword_hit", e.pos, 0.3)
                flash("as_cross", up(e.pos, 1), "cuts")
                hit(c, id, harm)
            end
            if i == 1 then
                cut()
            else
                game.after(0.11 * (i - 1), cut)
            end
        end
    end,
}

local LINE = 10
S[3].line = {
    name = "Rending Line", brief = "Dash 10 m: {28}, then they are pushed together", act = "thrust", tip = "Dash 10 m and cut everyone in the way for {28}. Then your afterimage follows and pushes them together, up to you",
    cast = function(c)
        if riding(c) then
            return "Not while you ride"
        end
        local f, from = C.flat(c.aim), c.pos
        local harm, cut = magic(c.p, 28), {}
        flash("as_after", c.who, "line")
        play("sk_rogue_2", c.pos, 0.3)
        play("sword_swing", c.pos, 0.3)
        local function along(pos)
            for _, id in C.around(pos, 1.8) do
                if not cut[id] then
                    cut[id] = true
                    play("sword_hit", pos, 0.3)
                    hit(c, id, harm)
                end
            end
        end
        local function finish(to)
            streak(from, to, "line")
            game.after(0.3, function()
                local me = game.entity(c.who)
                if not me then
                    return
                end
                local heart = { x = me.pos.x - f.x * 2, y = me.pos.y, z = me.pos.z - f.z * 2 }
                play("whoosh", heart, 0.35)
                flash("as_push", up(from, 0.9), "line", { target = up(heart, 0.9) })
                for id in cut do
                    local e = game.entity(id)
                    if e and not C.heavy(id) then
                        -- (not all in one point)
                        local a = id * 2.4
                        C.pull(id, { x = heart.x + math.cos(a) * 0.5, y = heart.y, z = heart.z + math.sin(a) * 0.5 })
                    end
                end
            end)
        end
        if c.who == c.p then
            C.dash(c.p, { x = f.x, y = 0, z = f.z }, 26, LINE / 26, along, finish)
            return
        end
        local to = C.beyond(from, f, LINE) or from
        for k = 0, dist(from, to), 1.5 do
            along({ x = from.x + f.x * k, y = from.y, z = from.z + f.z * k })
        end
        put(c, to)
        finish(to)
    end,
}

S[3].step = {
    name = "Shadow Step", brief = "Behind the marked foe; your next hit crits", act = "slash", tip = "You are behind the foe you marked, up to 30 m away, or else behind the one you look at within 18 m. Your next hit always crits",
    cast = function(c)
        if riding(c) then
            return "Not while you ride"
        end
        local m = main_mark(c.p)
        local id = if c.who == c.p and m and dist(game.entity(m.foe).pos, c.pos) < 30 then m.foe else look(c, 18)
        local e = id and game.entity(id)
        if not e then
            return "Mark a foe, or look at one within 18 m"
        end
        local a = math.rad(e.yaw or 0)
        local spot = beside(e.pos, { x = -math.cos(a), z = -math.sin(a) }, if e.kind == "boss" then 2.4 else 1.5)
        if not spot then
            return "There is no room beside it"
        end
        play("sk_rogue_2", c.pos, 0.3)
        flash("as_puff", up(c.pos, 0.9), "step")
        streak(c.pos, spot, "step")
        put(c, spot, math.deg(math.atan2(e.pos.z - spot.z, e.pos.x - spot.x)))
        flash("as_puff", up(spot, 0.9), "step")
        make_sure(c)
    end,
}

local ROPE = 22
S[3].hook = {
    name = "Grapple Hook", brief = "Pulls you up to 22 m; stabs a foe for {36}", act = "flick", tip = "The hook pulls you to where you aim, up to 22 m away. If that is a foe you arrive with a heavy stab: {36} damage",
    cast = function(c)
        if riding(c) then
            return "Not while you ride"
        end
        local id, e = look(c, ROPE)
        local wall = not e and game.raycast(c.eye, c.aim, ROPE)
        if not e and not wall then
            return "Nothing to hook within " .. ROPE .. " m"
        end
        local to = if e then up(e.pos, 0.6) else { x = wall.point.x + wall.normal.x * 0.5, y = wall.point.y + (if wall.normal.y > 0.5 then 0.3 else 0), z = wall.point.z + wall.normal.z * 0.5 }
        play("suit_rope", c.pos, 0.25)
        play("arrow_hit", to, 0.35)
        local harm = magic(c.p, 36)
        local function arrive(pos)
            if id and game.entity(id) then
                play("sk_rogue_1", pos, 0.35)
                flash("as_cross", up(game.entity(id).pos, 1), "hook")
                hit(c, id, harm)
                if c.who == c.p then
                    moves.act(c.p, "thrust")
                end
            end
        end
        if c.who ~= c.p then
            local spot = beside(if e then e.pos else to, { x = -c.aim.x, z = -c.aim.z }, 1.5)
            if spot then
                streak(c.pos, spot, "hook")
                put(c, spot)
                arrive(spot)
            end
            return
        end
        local rope = flash("as_rope", c.p, "hook", { target = to, seconds = 1.6, offset = { x = 0, y = 1.05, z = 0 } })
        local slow, last = 0, c.pos
        C.soften(c.p, 3)
        C.zone({ pos = c.pos, radius = 1, seconds = 1.6, every = 0, tick = function(z)
            local me = game.entity(c.p)
            local foe = id and game.entity(id)
            if not me or health.is_dead(c.p) or (id and not foe) or C.of(c.p).dash then
                z.over = true
                return
            end
            to = if foe then up(foe.pos, 0.6) else to
            local d = { x = to.x - me.pos.x, y = to.y - me.pos.y, z = to.z - me.pos.z }
            local far = math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
            slow = if dist(me.pos, last) < 0.1 then slow + 1 else 0
            last = me.pos
            if far < (if foe then (if foe.kind == "boss" then 3 else 1.9) else 0.9) or slow > 8 then
                z.over = true
                if far < 4 then
                    arrive(me.pos)
                end
                return
            end
            local s = 28 / far
            C.drive(c.p, { x = d.x * s, y = d.y * s, z = d.z * s })
        end, on_end = function()
            if rope then
                game.flare_stop(rope)
            end
            if game.entity(c.p) then
                C.undrive(c.p)
                game.launch(c.p, { x = 0, y = if id then 0 else 4, z = 0 })
            end
        end })
    end,
}

---------------------------------------------------------------- 4: Marks

local MARKS = {
    death = { "Mark of Death", "Pops for 25% and more of what you dealt", "when it ends it does 25% of all the damage you dealt to it meanwhile, and 2% more for every hit, up to 45%. Only your own blows count" },
    blood = { "Mark of Blood", "Hits give all breath and speed, then a frenzy", "every hit on it gives you and friends within 20 m 15% faster stamina and 2% speed. When it ends all of you do {4} more damage with every blow, for 3 seconds and half a second more for every hit" },
    leech = { "Mark of Leech", "Hits steal attack speed, then cooldowns", "every hit steals 4% of its blows and makes you strike and recover your skills 4% faster. When it ends the skills you wait for are ready sooner, 6% for every hit" },
    slow = { "Mark of Slowness", "Hits slow it, then it is stunned", "every hit slows it by 6% more. When it ends it is stunned for 1 second and a quarter more for every hit, up to 3. Bosses half as long" },
}
for el, w in MARKS do
    S[4][el] = {
        name = w[1], brief = w[2], act = "flick", tip = "Mark the foe you look at within 25 m for 8 seconds, up to 10 hits: " .. w[3],
        cast = function(c)
            local id = look(c, 25)
            if not id or not C.foe(id) then
                return "Look at a foe within 25 m"
            end
            streak(c.pos, game.entity(id).pos, el)
            mark(c.p, id, el, c.who == c.p)
        end,
    }
end

---------------------------------------------------------------- 5: Surges

local LONG = { proliferation = 10, storms = 8, shadows = 8, lightning = 8 }
local SPREAD, FEAR = 10, 4

local function over(p)
    local g = surge[p]
    if g then
        surge[p] = nil
        for _, loop in g.loops do
            game.flare_stop(loop)
        end
        if g.lamp then
            game.unmark(g.lamp)
        end
        if g.finish then
            g.finish()
        end
    end
end

local function begin(c, kind, buff)
    local p = c.p
    over(p)
    local g = { kind = kind, ends = game.time() + LONG[kind], loops = {} }
    surge[p] = g
    play("as_surge", c.pos, 0.5)
    game.flare("as_surge", p, { color = M.LIGHT[kind] })
    table.insert(g.loops, game.flare("as_surge_" .. kind, p, { color = M.LIGHT[kind] }))
    g.lamp = game.light(p, 6, { color = M.LIGHT[kind], strength = 0.8 })
    buff.label = "Surge of " .. M.NAME[kind]
    buff.on_end = function()
        if surge[p] == g then
            over(p)
        end
    end
    C.buff(p, "surge", LONG[kind], buff)
    return g
end

S[5].proliferation = {
    name = "Surge of Proliferation", brief = "Foes near it share its wounds, then flee", act = "call", tip = "For 10 seconds every foe within 10 m of the one you marked takes 60% of the damage you do to it. At the end they all flee in fear, longer the more hits the mark has. Without a mark it marks the foe you look at; if that one falls the mark goes to the next",
    cast = function(c)
        local p = c.p
        local m = main_mark(p)
        local kind = M.element(p, 4)
        if not m then
            local id = look(c, 25)
            if not id or not C.foe(id) then
                return "Mark a foe, or look at one within 25 m"
            end
            m = mark(p, id, kind, true)
        end
        local g = begin(c, "proliferation", {})
        g.spread, g.share = {}, 0.6
        m.ends = math.max(m.ends, g.ends)
        stack(p, m.foe, 0)
        local at, n = game.entity(m.foe).pos, m.n
        local function let(id)
            if g.spread[id] then
                game.flare_stop(g.spread[id])
            end
            g.spread[id] = nil
        end
        g.finish = function()
            local now = main_mark(p)
            n = if now then now.n else n
            for id in table.clone(g.spread) do
                let(id)
                C.fear(id, at, math.min(FEAR, 2 + 0.2 * n))
            end
            if now then
                C.fear(now.foe, at, math.min(FEAR, 2 + 0.2 * n))
                pop(now)
            end
            play("sk_rogue_4", at, 0.3)
            game.flare("lh_wave", at, { color = M.LIGHT.proliferation, scale = SPREAD })
        end
        C.zone({ pos = at, radius = SPREAD, seconds = LONG.proliferation, every = 0.2, tick = function(z)
            if surge[p] ~= g then
                z.over = true
                return
            end
            local now = main_mark(p)
            if not now then -- it fell: on to the nearest
                local best, d0 = nil, 1e9
                for id, e in C.foes_near(at, SPREAD + 4) do
                    local d = dist(e.pos, at)
                    if d < d0 then
                        best, d0 = id, d
                    end
                end
                now = best and mark(p, best, kind, true)
                if not now then
                    return
                end
                now.ends, now.n = math.max(now.ends, g.ends), n
                stack(p, now.foe, 0)
            end
            at, n = game.entity(now.foe).pos, now.n
            local near = {}
            for _, id in C.around(at, SPREAD) do
                if id ~= now.foe then
                    near[id] = true
                    if not g.spread[id] then
                        g.spread[id] = flash("as_spread", id, "proliferation") or 0
                    end
                end
            end
            for id in table.clone(g.spread) do
                if not near[id] then
                    let(id)
                end
            end
        end })
    end,
}

S[5].storms = {
    name = "Surge of Storms", brief = "Every throw three times, for 8 seconds", act = "call", tip = "For 8 seconds every throw is repeated three times in a row, your knives too: three fans, three boomerangs, bolas for three foes, three clouds side by side",
    cast = function(c)
        begin(c, "storms", {})
    end,
}

S[5].shadows = {
    name = "Surge of Shadows", brief = "Four of you for 8 seconds, each with every skill", act = "call", tip = "You split: for 8 seconds three shadows fight beside you, each at a foe of its own. They do whatever you do, all skills too, and do as much damage as you. Then you are one again",
    cast = function(c)
        local p = c.p
        local g = begin(c, "shadows", { rig = if people.is_person(c.e.rig) then "person_dark" else nil })
        dismiss(p, "twin")
        for n = 1, 3 do
            local a = math.atan2(c.aim.z, c.aim.x) + n * math.pi / 2
            local at = beside(c.pos, { x = math.cos(a), z = math.sin(a) }, 1.4) or c.pos
            local s = shade({ p = p, who = p }, "shadow", at, LONG.shadows + 1, { n = n })
            if s then
                streak(c.pos, at, "shadows")
            end
        end
        g.finish = function()
            local me = game.entity(p)
            for _, s in table.clone(shades) do
                if s.p == p and s.sort ~= "decoy" then
                    local e = game.entity(s.id)
                    if e and me then
                        streak(e.pos, me.pos, "shadows")
                    end
                    leave(s)
                end
            end
            if me then
                play("sk_rogue_2", me.pos, 0.35)
                flash("as_burst", up(me.pos, 0.8), "shadows")
            end
        end
    end,
}

S[5].lightning = {
    name = "Surge of Lightning", brief = "60% faster; move and cut again and again", act = "call", tip = "For 8 seconds you move 60% faster and your third skill is ready again after half a second. Whoever you pass through is cut for {18} and marked. You can still be hit",
    cast = function(c)
        local p = c.p
        local g = begin(c, "lightning", { speed = 1.6, rig = if people.is_person(c.e.rig) then "person_bolt" else nil })
        host.sooner(p, 1, 3)
        local harm, next_cut, from = magic(p, 18), {}, c.pos
        C.zone({ pos = c.pos, radius = 1.6, seconds = LONG.lightning, every = 0.1, tick = function(z)
            local e = game.entity(p)
            if surge[p] ~= g or not e then
                z.over = true
                return
            end
            local way, now = dist(from, e.pos), game.time()
            local steps = math.clamp(math.ceil(way / 1.5), 1, 16)
            if way > 1 then
                streak(from, e.pos, "lightning")
            end
            for i = 1, steps do -- all along the way since the last look
                local t = i / steps
                for _, id in C.around({ x = from.x + (e.pos.x - from.x) * t, y = from.y + (e.pos.y - from.y) * t, z = from.z + (e.pos.z - from.z) * t }, 1.7) do
                    if now >= (next_cut[id] or 0) then
                        next_cut[id] = now + 0.8
                        play("zap_shot", e.pos, 0.2)
                        flash("as_cross", up(game.entity(id).pos, 1), "lightning")
                        if not mark_of(p, id) then
                            mark(p, id, M.element(p, 4), false)
                        end
                        wound(p, id, harm)
                    end
                end
            end
            from = e.pos
        end })
    end,
}

---------------------------------------------------------------- the skills as the bar calls them

for k, kinds in S do
    for _, s in kinds do
        local cast = s.cast
        s.cast = function(c)
            c.who, c.k, c.roll = c.p, 1, {}
            if k == 5 then
                return cast(c)
            elseif k == 1 then
                return throw(c, 1, cast, s.act)
            end
            local no, cd = perform(c, k, cast, s.act)
            if not no and k == 3 and surging(c.p, "lightning") then
                return nil, 0.5
            end
            return no, cd
        end
    end
end

---------------------------------------------------------------- the clicks: Strength only, as with every new class

-- Left click: a quick, close slash at all in front.
local other = false -- every second cut goes back
function M.swing(c, strike)
    c.who, c.k, c.roll = c.p, 1, {}
    local harm = school.swing(c.p, strike.damage)
    perform(c, CLICK, function(b)
        play("sword_swing", b.pos, 0.14)
        other = not other
        flash(if other then "as_cut" else "as_cut_back", { x = b.pos.x + b.aim.x * 0.5, y = b.pos.y + 1.05 + b.aim.y * 0.5, z = b.pos.z + b.aim.z * 0.5 }, "kunai", { dir = b.aim })
        local first = look(b, strike.reach)
        local list = C.cone(b.pos, b.aim, strike.reach, 0.45)
        if first and not table.find(list, first) then -- (an animal, or one above)
            table.insert(list, first)
        end
        for i, id in list do
            if i == 1 then
                play("sword_hit", game.entity(id).pos, 0.26)
            end
            if id == first or game.can_see(b.who, id) then
                hit(b, id, harm)
            end
        end
    end, "cut")
end

-- Right click: a throwing knife. Returns the body's clip and the seconds until the next one.
function M.second(c)
    c.who, c.k, c.roll = c.p, 1, {}
    local harm = school.swing(c.p, 9)
    throw(c, CLICK, function(b)
        play("as_knife", b.pos, 0.28)
        school.fly(b, goal_of(b, 32), { speed = 46, model = "p_as_knife", fx = "steel_hit", radius = 0.22 }, function(id, pos)
            if id then
                play("sk_rogue_1", pos, 0.2)
                hit(b, id, harm)
            end
        end)
    end, "flick")
    return "flick", 0.35
end

---------------------------------------------------------------- what the player sees

local AT_WORK = { [2] = { "vanish", "twin", "night" }, [4] = { "as_mark" }, [5] = { "surge" } }

function M.view(p, k)
    local el = M.element(p, k)
    local s, on = S[k][el], nil
    for _, key in AT_WORK[k] or {} do
        on = on or C.of(p).buffs[key] ~= nil or nil
    end
    return { name = s.name, tip = school.words(M, p, s.tip), icon = M.ICON .. k .. "_" .. el, colour = M.COLOUR[el], on = on, cd = s.cd }
end

M.HEAD = { x = 0.32, y = -0.08, z = 0 } -- the point of the knife, from the middle of the hand
M.EYES = { x = 0.8, y = -0.2, z = 0.45 }

function M.glow(p)
    school.glow(p, { class = "assassin", head = M.HEAD, eyes = M.EYES })
end

function M.reset(p)
    local g = surge[p]
    if g then
        g.finish = nil
        over(p)
    end
    dismiss(p)
    for _, of in table.clone(marks) do
        if of[p] then
            unmark(of[p])
        end
    end
end

-- For the tests and the developer menu: what is going on around a player.
function M.about(p)
    local list, n = {}, 0
    for _, s in shades do
        if s.p == p then
            list[s.sort] = (list[s.sort] or 0) + 1
        end
    end
    for _, of in marks do
        n += if of[p] then 1 else 0
    end
    local m = main_mark(p)
    return { shades = list, marks = n, stacks = m and m.n, foe = m and m.foe, surge = surge[p] and surge[p].kind }
end

school.CLASS.assassin = M

return M
