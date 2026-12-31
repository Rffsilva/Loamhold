-- The wizard, the second of the new classes: "the person that can bend reality because he
-- understands reality". Five skills, each in four versions, one for each force: gravity, space,
-- time and matter. A wand, whose clicks are weak on purpose: without spells up a wizard is.
-- What all new classes share is in school.luau; the bar and the cooldowns are in spells.luau.
-- world: none
--
-- {12} in a tip is 12 made stronger by the wand and Intelligence. A version may have a time of
-- its own until it is ready again (cd); else the one in classes.luau counts.
-- Bosses are hurt by all of it, but nothing here moves them or holds them (C.heavy).

local kit = require("kit/core")
local health = require("kit/health")
local C = require("combat")
local aiming = require("aim")
local flair = require("flair")
local school = require("school")

local M = {}

M.KINDS = { "gravity", "space", "time", "matter" }
M.NAME = { gravity = "Gravity", space = "Space", time = "Time", matter = "Matter" }
M.COLOUR = { gravity = "#6A45C8", space = "#1C8F9C", time = "#B8861C", matter = "#CC3A74" } -- behind the skills
M.LIGHT = { gravity = "#a884ff", space = "#5cf0f0", time = "#ffd45a", matter = "#ff6aa8" } -- what glows
M.ICON, M.TITLE = "i_wz_", "The forces"
M.SAY = "One force for each skill, all yours from the start. V opens this page. Point at a picture to read more."

local DENIAL, BACK = 5, 5 -- seconds a denial lasts, and how far back time goes
local AURA = 12

M.picks = school.picks("wz_pick", M.NAME, { "gravity", "gravity", "space", "matter", "gravity" })

-- The force a skill is in.
function M.element(p, k)
    return M.picks.of(p)[k]
end

local magic, swing = school.magic, school.swing
M.magic = magic
local at, up, play, keep, floor_of, hand, throw_to, fly = C.at, school.up, school.play, school.keep, school.floor_of, school.hand, school.throw_to, school.fly

-- Push a foe away from a place. Bosses stand.
local function push(id, from, speed, lift)
    if not C.heavy(id) then
        C.throw(id, from, speed, lift)
    end
end

-- Something drawn on somebody until its time is over: put the answer in a buff's on_end.
local function shine(p, name, el, light)
    local loop = game.flare(name, p, { color = M.LIGHT[el] })
    local lamp = game.light(p, light or 5, { color = M.LIGHT[el], strength = 0.7 })
    return function()
        if loop then
            game.flare_stop(loop)
        end
        if lamp then
            game.unmark(lamp)
        end
    end
end

-- Is c.p still there to do it?
local function stands(p)
    return game.entity(p) ~= nil and not health.is_dead(p)
end

local S = { {}, {}, {}, {}, {} }
M.SKILLS = S

---------------------------------------------------------------- 1: Lance

local function lance(c, el, speed, land, size)
    local id = fly(c, throw_to(c, 40), { speed = speed, model = "p_wz_" .. el, fx = "arcane_hit", radius = size or 0.3 }, land)
    if id then
        game.flare("wz_tail", id, { color = M.LIGHT[el] })
    end
end

S[1].gravity = {
    name = "Gravity Lance", brief = "{40} damage, throws foes back", act = "cast", tip = "A heavy bolt: {40} damage, and the foe and all within 2.5 m of it are thrown away from you",
    cast = function(c)
        play("sk_evoker_1", c.pos, 0.2)
        local harm = magic(c.p, 40)
        lance(c, "gravity", 30, function(id, pos)
            play("boss_slam", pos, 0.25)
            game.flare("wz_push", pos, { dir = c.aim, color = M.LIGHT.gravity })
            for _, other in C.around(up(pos, -0.8), 2.5) do
                push(other, c.pos, 14, 5)
            end
            if id then
                push(id, c.pos, 14, 5)
                local crit = C.crit(c.p)
                C.hurt(c.p, id, harm * crit, "arcane_hit", crit > 1)
            end
        end)
    end,
}

S[1].space = {
    name = "Space Rend", brief = "{22} to all in a cone, 8 m. Every 3 s", act = "slash", cd = 3, tip = "Space tears in a cone in front of you: {22} damage to every foe within 8 m. Ready sooner than the others",
    cast = function(c)
        play("suit_blink", c.pos, 0.3)
        play("whoosh", c.pos, 0.4)
        local harm = magic(c.p, 22)
        game.flare("wz_rend", { x = c.eye.x + c.aim.x * 0.8, y = c.eye.y - 0.4, z = c.eye.z + c.aim.z * 0.8 }, { dir = c.aim, color = M.LIGHT.space })
        local crit
        for _, id in C.cone(c.pos, c.aim, 8, 0.72) do
            if game.can_see(c.p, id) then
                crit = crit or C.crit(c.p)
                C.hurt(c.p, id, harm * crit, "arcane_hit", crit > 1)
            end
        end
    end,
}

S[1].time = {
    name = "Time Lance", brief = "Only {10} damage, but every second", act = "cast", cd = 1, tip = "The weakest lance, {10} damage, and ready again after a second: keep throwing",
    cast = function(c)
        play("zap_shot", c.pos, 0.22)
        local harm = magic(c.p, 10)
        lance(c, "time", 42, function(id, pos)
            if id then
                play("magic_hit", pos, 0.25)
                local crit = C.crit(c.p)
                C.hurt(c.p, id, harm * crit, "arcane_hit", crit > 1)
            end
        end)
    end,
}

S[1].matter = {
    name = "Matter Lance", brief = "{34} damage, bursts into shrapnel: {16}", act = "cast", tip = "{34} damage, and where it lands it bursts: shrapnel does {16} to all other foes within 5 m",
    cast = function(c)
        play("throw", c.pos, 0.4)
        play("fire_cast", c.pos, 0.18)
        local harm, shard = magic(c.p, 34), magic(c.p, 16)
        lance(c, "matter", 28, function(id, pos)
            play("rock_break", pos, 0.5)
            game.flare("wz_shrapnel", pos, { color = M.LIGHT.matter })
            local others = C.around(up(pos, -0.8), 5)
            local crit = if id or #others > 0 then C.crit(c.p) else 1
            for _, other in others do
                if other ~= id then
                    C.hurt(c.p, other, shard * crit, "steel_hit", crit > 1)
                end
            end
            if id then
                C.hurt(c.p, id, harm * crit, "arcane_hit", crit > 1)
            end
        end)
    end,
}

---------------------------------------------------------------- 2: Reality Augment

local FAR = 20

S[2].gravity = {
    name = "Gravity Well", brief = "Holds foes, {11} a second for 6 seconds", act = "slam", tip = "Where you look, everything weighs too much to move: for 6 seconds foes within 4.5 m are held in place and take {11} damage a second",
    cast = function(c)
        local pos = floor_of(C.spot(c.p, c.aim, c.eye, FAR))
        play("quake", pos, 0.35)
        game.flare("wz_well", pos, { seconds = 6, color = M.LIGHT.gravity })
        game.light(up(pos, 1.2), 7, { color = M.LIGHT.gravity, strength = 1.6, seconds = 6 })
        local harm, beat = magic(c.p, 11), 0
        C.zone({ pos = pos, radius = 4.5, seconds = 6, every = 0.25, tick = function()
            beat += 1
            for _, id in C.around(pos, 4.5) do
                if not C.heavy(id) then
                    C.root(id, 0.5)
                end
                if beat % 4 == 1 then
                    C.hurt(c.p, id, harm, "arcane_hit")
                end
            end
            if beat % 4 == 1 then
                play("thump", pos, 0.3)
            end
        end })
    end,
}

S[2].space = {
    name = "Implosion", brief = "{46} damage, pulls foes to the middle", act = "slam", tip = "Space falls in on itself where you look: foes within 6 m are pulled to the middle and take {46} damage",
    cast = function(c)
        local pos = floor_of(C.spot(c.p, c.aim, c.eye, FAR))
        play("suit_blink", pos, 0.4)
        game.flare("wz_implode", pos, { color = M.LIGHT.space })
        local harm = magic(c.p, 46)
        game.after(0.25, function()
            if not stands(c.p) then
                return
            end
            play("boom", pos, 0.25)
            local foes = C.around(pos, 6)
            local crit = if #foes > 0 then C.crit(c.p) else 1
            for _, id in foes do
                if not C.heavy(id) then
                    C.pull(id, pos)
                end
                C.hurt(c.p, id, harm * crit, "arcane_hit", crit > 1)
            end
        end)
    end,
}

S[2].time = {
    name = "Time Rush", brief = "Friends inside: faster in all they do, 8 s", act = "call", tip = "Time runs ahead where you look: for 8 seconds you and friends within 5 m walk 35% faster, strike 40% faster and have your skills back 40% sooner",
    cast = function(c)
        local pos = floor_of(C.spot(c.p, c.aim, c.eye, FAR))
        play("sk_evoker_3", pos, 0.25)
        play("sk_mage_4", pos, 0.2)
        game.flare("wz_rush", pos, { seconds = 8, color = M.LIGHT.time })
        game.light(up(pos, 1.5), 7, { color = M.LIGHT.time, strength = 1.2, seconds = 8 })
        C.zone({ pos = pos, radius = 5, seconds = 8, every = 0.25, tick = function()
            for _, q in C.friends(c.p, 5, pos) do
                keep(q, "time_rush", 0.6, { label = "Time Rush", speed = 1.35, haste = 1.4 })
            end
        end })
    end,
}

-- The wall: 6 m across the way the wizard looks. Foes and their shots do not pass; friends do.
local HALF, THICK, TALL = 3.2, 1, 2.8
S[2].matter = {
    name = "Wall of Spikes", brief = "{34} damage, then a wall for 8 seconds", act = "slam", tip = "Spikes rise where you look: {34} damage to foes there. For 8 seconds they stand as a wall, 6 m wide: foes and their shots don't pass, and who runs into it takes {8}",
    cast = function(c)
        local pos = floor_of(C.spot(c.p, c.aim, c.eye, FAR))
        local f = C.flat(c.aim)
        play("spikes", pos, 0.5)
        play("rock_break", pos, 0.4)
        game.flare("wz_spikes", pos, { dir = f, color = M.LIGHT.matter })
        local id = game.spawn({ kind = "totem", pos = { x = pos.x, y = pos.y - 0.1, z = pos.z }, yaw = math.deg(math.atan2(f.z, f.x)), model = "wz_wall", size = { x = 0.8, y = 2.2, z = 0.8 } })
        local harm, prick = magic(c.p, 34), magic(c.p, 8)
        -- how far a place is behind the wall (seen by the wizard) and along it; nil: not at it
        local function by(where, deep)
            local x, z, y = where.x - pos.x, where.z - pos.z, where.y - pos.y
            local behind, along = x * f.x + z * f.z, x * -f.z + z * f.x
            return if math.abs(along) < HALF and math.abs(behind) < deep and y > -1.5 and y < TALL then behind else nil
        end
        local sore, crit = {}, nil
        for _, foe in C.around(pos, 4) do
            if by(game.entity(foe).pos, 1.8) then
                crit = crit or C.crit(c.p)
                push(foe, c.pos, 6, 5)
                C.hurt(c.p, foe, harm * crit, "steel_hit", crit > 1)
                sore[foe] = game.time() + 0.8
            end
        end
        local side = {} -- foe -> on which side it was when it came
        local beat = 0
        C.zone({ pos = pos, radius = HALF, seconds = 8, every = 0, tick = function()
            for shot in C.hostile do
                local e = game.entity(shot)
                if not e then
                    C.hostile[shot] = nil
                elseif by(e.pos, 0.8) then
                    C.hostile[shot] = nil
                    game.remove(shot)
                    flair.effect("steel_hit", e.pos)
                    play("dig_stone", e.pos, 0.4)
                end
            end
            beat += 1
            if beat % 3 ~= 0 then
                return
            end
            for foe, e in C.foes_near(pos, 6) do
                local behind = by(e.pos, THICK)
                if not behind then
                    side[foe] = if (e.pos.x - pos.x) * f.x + (e.pos.z - pos.z) * f.z < 0 then -1 else 1
                else
                    local s = side[foe] or 1
                    C.sweep(foe, 0.3)
                    push(foe, { x = e.pos.x - f.x * s, y = e.pos.y, z = e.pos.z - f.z * s }, 6, 2.6)
                    if game.time() >= (sore[foe] or 0) then
                        sore[foe] = game.time() + 0.8
                        C.hurt(c.p, foe, prick, "steel_hit")
                    end
                end
            end
        end, on_end = function()
            play("rock_break", pos, 0.3)
            flair.effect("poof", pos)
            if id and game.entity(id) then
                game.remove(id)
            end
        end })
    end,
}

---------------------------------------------------------------- 3: Reality Denial

S[3].gravity = {
    name = "Deny Gravity", brief = "Jump three times as high for 5 seconds", act = "call", tip = "For 5 seconds you jump three times as high and no fall hurts you, even when you are out of breath",
    cast = function(c)
        play("leap", c.pos, 0.5)
        play("sk_mage_3", c.pos, 0.2)
        C.soften(c.p, DENIAL + 2.5) -- (and the way down from the last jump)
        C.buff(c.p, "no_gravity", DENIAL, { label = "No gravity", lift = 3, light = true, on_end = shine(c.p, "wz_float", "gravity") })
    end,
}

-- The place the player looks at, if there is room: beside a wall, not in it. Not through one either.
local function landing(c, range)
    local wall = game.raycast(c.eye, c.aim, range)
    local far = if wall then wall.distance else range
    for back = 0.4, math.min(far - 1, 6), 0.4 do
        local k = far - back
        local pos = { x = c.eye.x + c.aim.x * k, y = c.eye.y + c.aim.y * k, z = c.eye.z + c.aim.z * k }
        local down = game.raycast(pos, { x = 0, y = -1, z = 0 }, 40)
        if down then
            local spot = up(down.point, 0.05)
            if C.room(spot) then
                return spot
            end
        end
        -- (looking at the edge of a ledge: up on it)
        if wall and back < 0.5 then
            local over = { x = wall.point.x + c.aim.x * 0.5, y = wall.point.y + 1.6, z = wall.point.z + c.aim.z * 0.5 }
            local top = not game.voxel(over) and game.raycast(over, { x = 0, y = -1, z = 0 }, 1.6)
            if top and top.distance > 0.1 and C.room(up(top.point, 0.05)) then
                return up(top.point, 0.05)
            end
        end
    end
    return nil
end

S[3].space = {
    name = "Deny Space", brief = "Be where you look, up to 22 m away", act = "cast", tip = "The way between you and the place you look at is gone: you are there at once, up to 22 m away",
    cast = function(c)
        if game.seat(c.p) then
            return "Not while you ride"
        end
        local spot = landing(c, 22)
        if not spot then
            return "There is no room to stand there"
        end
        play("sk_mage_3", c.pos, 0.3)
        game.flare("wz_blink", c.pos, { color = M.LIGHT.space })
        C.soften(c.p, 2)
        game.move(c.p, spot)
        game.launch(c.p, { x = 0, y = 0, z = 0 })
        game.flare("wz_blink", spot, { color = M.LIGHT.space })
    end,
}

-- Where each wizard was and what hurt them in the last seconds.
local past = {} -- player -> { places = { { t, pos } }, hurt = { { t, amount } } }

local function trim(list, now)
    while list[1] and list[1].t < now - BACK do
        table.remove(list, 1)
    end
end

game.every(0.1, function()
    local now = game.time()
    for _, p in game.players() do
        local e = game.entity(p)
        local w = e and C.of(p).weapon
        if not w or not string.find(w, "_wand") or health.is_dead(p) then
            past[p] = nil
            continue
        end
        local h = past[p] or { places = {}, hurt = {} }
        past[p] = h
        local last = h.places[#h.places]
        if last and kit.dist(last.pos, e.pos) > 60 then
            table.clear(h.places) -- (another world, or a long way by a gate: no road back)
        end
        table.insert(h.places, { t = now, pos = e.pos })
        trim(h.places, now)
        trim(h.hurt, now)
    end
end)

kit.on("damage", function(id, amount)
    if past[id] and amount > 0 then
        table.insert(past[id].hurt, { t = game.time(), amount = amount })
    end
end)

S[3].time = {
    name = "Deny Time", brief = "Back to where you were 5 seconds ago, unhurt", act = "call", tip = "The last 5 seconds have not happened: you are back where you were, and all the damage you took in them is undone",
    cast = function(c)
        if game.seat(c.p) then
            return "Not while you ride"
        end
        local h, now = past[c.p], game.time()
        local first = h and h.places[1]
        if not first then
            return "There is nothing to go back to yet"
        end
        trim(h.hurt, now)
        local spot
        for _, was in h.places do -- (a block may stand there now: then a little later on the way)
            if C.room(up(was.pos, 0.05)) then
                spot = up(was.pos, 0.05)
                break
            end
        end
        if not spot then
            return "There is no room to go back to"
        end
        play("wz_rewind", c.pos, 0.4)
        game.flare("wz_rewind", c.pos, { color = M.LIGHT.time })
        local from = up(c.pos, 0.9)
        for k = #h.places, 1, -8 do -- the way back, for all to see
            local to = up(h.places[k].pos, 0.9)
            if kit.dist(from, to) > 0.7 then
                game.flare("wz_way", from, { target = to, color = M.LIGHT.time })
                from = to
            end
        end
        local lost = 0
        for _, one in h.hurt do
            lost += one.amount
        end
        C.soften(c.p, 2)
        game.move(c.p, spot)
        game.launch(c.p, { x = 0, y = 0, z = 0 })
        if lost > 0 then
            health.heal(c.p, lost)
        end
        past[c.p] = nil -- (what is undone can't be undone again)
        game.flare("wz_rewind", spot, { color = M.LIGHT.time })
    end,
}

S[3].matter = {
    name = "Deny Matter", brief = "Plasma for 5 seconds: {16} to foes you pass", act = "call", tip = "For 5 seconds you are plasma: nothing can hurt you, and every foe you pass through takes {16} damage. Walls still stop you",
    cast = function(c)
        play("fire_cast", c.pos, 0.3)
        play("sk_mage_5", c.pos, 0.15)
        local harm, next_hit = magic(c.p, 16), {}
        C.soften(c.p, DENIAL + 1)
        local dark = shine(c.p, "wz_plasma", "matter", 7)
        local eyes = aiming.eyes(c.p) and game.flare("wz_plasma_eyes", c.p, { player = c.p, color = M.LIGHT.matter })
        C.buff(c.p, "plasma", DENIAL, { label = "Plasma", untouched = true, speed = 1.25, form = "wz_plasma_body", on_end = function()
            dark()
            if eyes then
                game.flare_stop(eyes)
            end
        end })
        C.zone({ pos = c.pos, radius = 1.6, seconds = DENIAL, every = 0.1, tick = function(z)
            local e = game.entity(c.p)
            if not e or not C.of(c.p).buffs.plasma then
                z.over = true
                return
            end
            local now = game.time()
            for _, id in C.around(e.pos, 1.6) do
                if now >= (next_hit[id] or 0) then
                    next_hit[id] = now + 0.8
                    play("zap_shot", e.pos, 0.2)
                    C.hurt(c.p, id, harm, "arcane_hit")
                end
            end
        end })
    end,
}

---------------------------------------------------------------- 4: Aura

-- An aura goes where the wizard goes. beat(e) every `every` seconds.
local function aura(c, el, label, buff, every, beat)
    play("sk_paladin_1", c.pos, 0.2)
    game.flare("sh_gather", c.p, { color = M.LIGHT[el] })
    buff.label, buff.on_end = label, shine(c.p, "wz_aura_" .. el, el)
    C.buff(c.p, "wz_aura", AURA, buff)
    C.zone({ pos = c.pos, radius = 1, seconds = AURA, every = every, tick = function(z)
        local e = game.entity(c.p)
        if not e or C.of(c.p).buffs.wz_aura ~= buff then
            z.over = true
            return
        end
        beat(e, z)
    end })
end

S[4].gravity = {
    name = "Orbit", brief = "Rocks circle you: {9} a second to foes near", act = "call", tip = "Rocks circle you for 12 seconds: foes within 3.2 m take {9} damage a second",
    cast = function(c)
        local harm = magic(c.p, 9)
        aura(c, "gravity", "Orbit", {}, 1, function(e)
            for _, id in C.around(e.pos, 3.2) do
                play("rock_break", e.pos, 0.2)
                C.hurt(c.p, id, harm, "steel_hit")
            end
        end)
    end,
}

S[4].space = {
    name = "Repel", brief = "Foes can't come near you, 12 seconds", act = "call", tip = "For 12 seconds space grows between you and your foes: whoever comes within 4 m is pushed away. Bosses are not",
    cast = function(c)
        aura(c, "space", "Repel", {}, 0.15, function(e)
            local any = false
            for _, id in C.around(e.pos, 4) do
                if not C.heavy(id) then
                    any = true
                    C.sweep(id, 0.4)
                    push(id, e.pos, 8, 2.6)
                end
            end
            if any and game.time() > (c.me.repelled or 0) then
                c.me.repelled = game.time() + 0.5
                play("whoosh", e.pos, 0.25)
                game.flare("lh_wave", e.pos, { color = M.LIGHT.space, scale = 4 })
            end
        end)
    end,
}

S[4].time = {
    name = "Slow Time", brief = "Foes near you are slow, their shots fall", act = "call", tip = "For 12 seconds time crawls within 7 m of you: foes there move at less than half their pace, and their shots drop to the ground",
    cast = function(c)
        local beat = 0
        aura(c, "time", "Slow Time", {}, 0, function(e)
            for shot in C.hostile do
                local s = game.entity(shot)
                if not s then
                    C.hostile[shot] = nil
                elseif kit.dist(s.pos, up(e.pos, 1)) < 7 then
                    C.hostile[shot] = nil
                    game.remove(shot)
                    -- what falls is a harmless likeness of it
                    game.shoot({ from = s.pos, dir = { x = e.pos.x - s.pos.x, y = 0, z = e.pos.z - s.pos.z }, speed = 1.2, gravity = 7, owner = c.p, damage = 0, model = s.model, effect = "steel_hit", sound = "", life = 2, radius = 0.02 })
                    game.flare("wz_stop", s.pos, { color = M.LIGHT.time })
                    play("sk_mage_4", s.pos, 0.1)
                end
            end
            beat += 1
            if beat % 8 == 1 then
                for _, id in C.around(e.pos, 7) do
                    if not C.heavy(id) then
                        C.slow(id, 0.6, 0.45)
                    end
                end
            end
        end)
    end,
}

S[4].matter = {
    name = "Hardening", brief = "You take 45% less damage, friends near 20%", act = "call", tip = "For 12 seconds matter hardens around you: blows do 45% less to you, and 20% less to friends within 8 m",
    cast = function(c)
        aura(c, "matter", "Hardening", { cut = 0.45 }, 0.5, function()
            for _, q in C.friends(c.p, 8) do
                if q ~= c.p then
                    keep(q, "hardened", 1.2, { label = "Hardened", cut = 0.2 })
                end
            end
        end)
    end,
}

---------------------------------------------------------------- 5: Singularity

-- radius: how far it pulls; pull: metres a second; seconds; burst: damage at the end, within `wide`.
local HOLE = {
    gravity = { radius = 14, pull = 24, seconds = 4, burst = 90, wide = 6 },
    space = { radius = 9, pull = 9, seconds = 6, burst = 90, wide = 6, self = true },
    time = { radius = 9, pull = 11, seconds = 4, burst = 70, wide = 9 },
    matter = { radius = 9, pull = 11, seconds = 4, burst = 110, wide = 10 },
}
local VIEW = { far = 8, up = 1.6, side = 2.4 } -- who is the hole sees it from behind: from inside it all would be black
local HOLD = 1.7 -- this near the middle nothing is pulled any more

local function hole(c, el)
    local h = HOLE[el]
    local pos = if h.self then c.pos else floor_of(C.spot(c.p, c.aim, c.eye, 25))
    local harm, burst = magic(c.p, 16), magic(c.p, h.burst)
    play("wz_hole", pos, 0.5)
    local done
    if h.self then
        done = shine(c.p, "wz_hole_self", el, 9)
    else
        game.flare("wz_hole", pos, { color = M.LIGHT[el], seconds = h.seconds, scale = if el == "gravity" then 1.4 else 1 })
        game.light(up(pos, 1.6), 11, { color = M.LIGHT[el], strength = 2, seconds = h.seconds })
    end
    local function finish()
        if done then
            done()
            done = nil
        end
        if not stands(c.p) then
            return
        end
        play("boom", pos, 0.5)
        play(if el == "time" then "sk_mage_4" elseif el == "matter" then "rock_break" else "thunder", pos, 0.4)
        game.flare(if el == "matter" then "wz_end_matter" elseif el == "time" then "wz_end_time" else "wz_end", pos, { color = M.LIGHT[el] })
        for _, id in C.around(pos, h.wide) do
            if el == "time" then
                C.stun(id, 4)
            end
            C.hurt(c.p, id, burst, "arcane_hit")
        end
    end
    local beat = 0
    if h.self then
        C.buff(c.p, "hole", h.seconds + 0.2, { label = "Singularity", form = "pe_none", view = VIEW })
    end
    C.zone({ pos = pos, radius = h.radius, seconds = h.seconds, every = 0.2, tick = function(z)
        if h.self then
            local e = game.entity(c.p)
            if not e or not C.of(c.p).buffs.hole or health.is_dead(c.p) then
                z.over = true
                return
            end
            pos = e.pos
        end
        beat += 1
        for _, id in C.around(pos, h.radius) do
            local e = game.entity(id)
            local far = kit.dist({ x = e.pos.x, y = pos.y, z = e.pos.z }, pos)
            if far > HOLD then
                C.drag(id, pos, h.pull)
            elseif not h.self and not C.heavy(id) then
                C.root(id, 0.4)
            end
            if beat % 5 == 1 then
                C.hurt(c.p, id, harm, "arcane_hit")
            end
        end
    end, on_end = finish })
end

local HOLES = {
    gravity = { "Gravity Hole", "Pulls from 14 m, very fast. Ends with {90}", "it pulls much faster and from 14 m away, and ends with a blast of {90}" },
    space = { "Become the Hole", "You are the black hole, 6 s. Ends with {90}", "you are the black hole yourself: foes within 9 m are pulled to you wherever you go, for 6 seconds, and it ends with a blast of {90} around you. Have a way out ready" },
    time = { "Time Hole", "Ends with {70} and a stun of 4 seconds", "when it ends every foe within 9 m takes {70} and is stunned for 4 seconds" },
    matter = { "Matter Hole", "Ends in shrapnel: {110} within 10 m", "when it ends it throws out all it swallowed: shrapnel does {110} to foes within 10 m" },
}
for el, w in HOLES do
    S[5][el] = {
        name = w[1], brief = w[2], act = "call", tip = "A black hole pulls foes in and does {16} damage a second: " .. w[3],
        cast = function(c)
            hole(c, el)
        end,
    }
end

-- The wand's blast keeps the colour of the last force used.
for _, kinds in S do
    for el, s in kinds do
        local cast = s.cast
        s.cast = function(c)
            local no, cd = cast(c)
            if not no then
                C.of(c.p).force = el
            end
            return no, cd
        end
    end
end

---------------------------------------------------------------- the clicks: weak, both of them

-- They count Strength only, so they fall behind as Intelligence makes the spells grow.

-- Left click landed: a swing of the wand itself, at what was aimed at (an animal too) and any other
-- foe right in front.
function M.strike(p, id, damage)
    local crit = C.crit(p)
    local harm = swing(p, damage) * crit
    local aim, eye = game.aim(p)
    C.hurt(p, id, harm, "steel_hit", crit > 1)
    for _, other in if aim then C.cone(eye, aim, 3.2, 0.4) else {} do
        if other ~= id then
            C.hurt(p, other, harm, "steel_hit", crit > 1)
        end
    end
end

-- Right click: a wand blast, in the colour of the force used last. One weighty shot a second: it
-- can't be spammed, that is what the left click is for. Returns the body's clip and the seconds
-- until the next one.
function M.second(c)
    local color = M.LIGHT[c.me.force or M.element(c.p, 1)]
    local harm = swing(c.p, 12)
    play("zap_shot", c.pos, 0.18)
    local id = fly(c, throw_to(c, 40), { speed = 42, model = "p_wz_bolt", fx = "arcane_hit", radius = 0.25 }, function(id, pos)
        game.flare("lh_burst", pos, { color = color })
        if id then
            play("magic_hit", pos, 0.22)
            local crit = C.crit(c.p)
            C.hurt(c.p, id, harm * crit, "arcane_hit", crit > 1)
        end
    end)
    if id then
        game.flare("wz_blast", id, { color = color })
    end
    return "cast", 1
end

---------------------------------------------------------------- what the player sees

local AT_WORK = { [3] = { "no_gravity", "plasma" }, [4] = { "wz_aura" }, [5] = { "hole" } }

function M.view(p, k)
    local el = M.element(p, k)
    local s, on = S[k][el], nil
    for _, key in AT_WORK[k] or {} do
        on = on or C.of(p).buffs[key] ~= nil or nil
    end
    return { name = s.name, tip = school.words(M, p, s.tip), icon = M.ICON .. k .. "_" .. el, colour = M.COLOUR[el], on = on, cd = s.cd }
end

M.HEAD = { x = 0.6, y = -0.16, z = 0 } -- the end of the wand, from the middle of the hand
M.EYES = { x = 0.95, y = -0.17, z = 0.52 }

function M.glow(p)
    school.glow(p, { class = "wizard", head = M.HEAD, eyes = M.EYES })
end

function M.reset(p)
    past[p] = nil
end

school.CLASS.wizard = M

return M
