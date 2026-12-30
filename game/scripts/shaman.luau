-- The shaman, the first of the new classes: five skills, each in four versions, one for
-- each element, and a mace whose right click changes with the element in it.
-- "Stand your ground": what is called stays where it was called, and the shaman fights
-- inside it. The bar, the cooldowns and the clicks' rhythm are in spells.luau.
-- world: none
--
-- To change a number, change it in N. A tip shows the numbers as they are for the player:
-- {12} in it is 12 made stronger by the mace, Intelligence and an avatar.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local saves = require("saves")
local classes = require("classes")
local C = require("combat")
local flair = require("flair")
local city = require("city")
local aim = require("aim")

local M = {}

M.ELEMENTS = { "fire", "water", "earth", "air" }
M.NAME = { fire = "Fire", water = "Water", earth = "Earth", air = "Air" }
M.COLOUR = { fire = "#D9481F", water = "#2468D8", earth = "#8A5A2C", air = "#5FC7C0" } -- behind the skills
M.LIGHT = { fire = "#ff8a30", water = "#4aa8ff", earth = "#e8b070", air = "#b8fff4" } -- what glows

local CLICK_BY_STR, MAGIC_BY_INT, SOONER_BY_SPI = 0.08, 0.06, 0.04
local AVATAR, STRONGER = 15, 1.4 -- seconds an avatar lasts, and how much stronger the four skills are
local IMBUED = 20
local TOTEM = 15

---------------------------------------------------------------- a player's choices

local mine = {} -- player -> { pick = { element for each skill }, light, glow, ... }

local function of(p)
    local m = mine[p]
    if not m then
        m = { pick = { "fire", "water", "earth", "air", "fire" } }
        local k = 0
        for el in string.gmatch(saves.data(p, "sh_pick") or "", "%a+") do
            k += 1
            if M.NAME[el] and k <= 5 then
                m.pick[k] = el
            end
        end
        mine[p] = m
    end
    return m
end

-- The element a skill is in now: the avatar's, while there is one.
function M.element(p, k)
    local avatar = C.of(p).buffs.avatar
    return if avatar and k <= 4 then avatar.el else of(p).pick[k]
end

-- The element in the mace, or nil.
function M.imbued(p)
    local b = C.of(p).buffs
    return b.imbue and (if b.avatar then b.avatar.el else b.imbue.el)
end

function M.pick(p, k, el)
    local m = of(p)
    if m.pick[k] and M.NAME[el] then
        m.pick[k] = el
        saves.set_data(p, "sh_pick", table.concat(m.pick, ","))
    end
end

---------------------------------------------------------------- how strong

local function tier(p)
    local t = classes.TIER[C.of(p).weapon or ""]
    return if t then t.strength else 1
end

-- Skills and all that heals or burns: the mace, Intelligence, an avatar.
local function magic(p, n)
    return n * tier(p) * (1 + MAGIC_BY_INT * C.stat(p, "int")) * (if C.of(p).buffs.avatar then STRONGER else 1)
end

-- The swing of the mace: the mace and Strength, never Intelligence.
local function swing(p, n)
    return n * tier(p) * (1 + CLICK_BY_STR * C.stat(p, "str"))
end

-- How long a skill takes to be ready again.
function M.cooldown(p, seconds)
    return seconds * math.max(0.4, 1 - SOONER_BY_SPI * C.stat(p, "spi"))
end

---------------------------------------------------------------- small things all of it uses

local at = C.at

local function up(pos, y)
    return { x = pos.x, y = pos.y + y, z = pos.z }
end

local function play(name, pos, volume)
    sound.at(name, pos, volume or 0.25)
end

-- A buff that is given again and again by something close by: only its end moves.
local function keep(q, key, seconds, b)
    local has = C.of(q).buffs[key]
    if has then
        has.ends = game.time() + seconds
    else
        C.buff(q, key, seconds, b)
    end
end

-- Heal a friend: how strong it is is the healer's matter.
local function mend(p, q, amount, quiet)
    local e = game.entity(q)
    if not e or health.is_dead(q) then
        return
    end
    if C.on_heal and kit.is_player(q) then
        C.on_heal(q)
    end
    health.heal(q, amount * (1 + (C.power(p) - 1) * 0.6))
    if quiet then
        game.flare("sh_mend", q)
    else
        flair.effect("heal_aura", e.pos)
    end
end

local function burn(p, id, total, seconds)
    C.dot(p, id, "burn", total, seconds, "fire_hit")
end

local function floor_of(pos)
    local down = game.raycast(up(pos, 0.6), { x = 0, y = -1, z = 0 }, 6)
    return if down then down.point else pos
end

-- A place in front to put something, not in a wall.
local function ahead(c, far)
    return floor_of(C.beyond(c.pos, c.aim, far) or c.pos)
end

local function hand(c)
    return { x = c.eye.x + c.aim.x * 0.7 - c.aim.z * 0.25, y = c.eye.y + c.aim.y * 0.7 - 0.25, z = c.eye.z + c.aim.z * 0.7 + c.aim.x * 0.25 }
end

-- Where a throw goes: to whom the player means (an ally too, when `ally`), or as far as they look.
local function throw_to(c, range, ally)
    if ally then
        local best, closest = nil, 0.97
        for _, q in C.friends(c.p, range) do
            local e = q ~= c.p and game.entity(q)
            if e then
                local to = C.unit(e.pos.x - c.eye.x, e.pos.y + 1 - c.eye.y, e.pos.z - c.eye.z)
                local dot = to.x * c.aim.x + to.y * c.aim.y + to.z * c.aim.z
                if dot > closest and game.can_see(c.p, q) then
                    best, closest = e, dot
                end
            end
        end
        if best then
            return up(best.pos, 0.9)
        end
    end
    local _, e = C.target(c.p, c.aim, c.eye, range)
    if e then
        return up(e.pos, 0.9)
    end
    local wall = game.raycast(c.eye, c.aim, range)
    return if wall then wall.point else { x = c.eye.x + c.aim.x * range, y = c.eye.y + c.aim.y * range, z = c.eye.z + c.aim.z * range }
end

local function fly(c, to, spec, land)
    local from = hand(c)
    local far = kit.dist(from, to)
    local t = far / spec.speed
    spec.from = from
    spec.dir = { x = to.x - from.x, y = to.y - from.y + 0.5 * (spec.gravity or 0) * t * t, z = to.z - from.z }
    return C.shoot(c.p, spec, land), t
end

---------------------------------------------------------------- the skills

-- [skill][element] = { name, brief (on the page), tip, act (the body's clip), cast(c) }: cast returns words when it
-- can't be done. c = { p, e, pos, aim, eye, me }.
local S = { {}, {}, {}, {}, {} }
M.SKILLS = S

---------------- 1: Hurl Element

S[1].fire = {
    name = "Hurl Fire", brief = "{40} damage, then it burns for {24} more", act = "cast", tip = "{40} damage, and it burns for {24} more over 6 seconds. The most in all",
    cast = function(c)
        play("fire_cast", c.pos, 0.25)
        local hit, dot = magic(c.p, 40), magic(c.p, 24)
        fly(c, throw_to(c, 40), { speed = 28, model = "p_fire", trail = "fire_trail", fx = "fire_burst" }, function(id, pos)
            play("fire_hit", pos, 0.3)
            flair.effect("fire_burst", pos)
            if id then
                burn(c.p, id, dot, 6)
                local crit = C.crit(c.p)
                C.hurt(c.p, id, hit * crit, nil, crit > 1)
            end
        end)
    end,
}

S[1].water = {
    name = "Hurl Water", brief = "{18} to foes, heals friends {28}, all within 4 m", act = "cast", tip = "A bubble that bursts at a foe or a friend: {18} damage to foes, {28} healing to friends within 4 m",
    cast = function(c)
        play("sk_shaman_3", c.pos, 0.22)
        local harm, heal = magic(c.p, 18), magic(c.p, 28)
        local burst = false
        local function land(pos)
            if burst then
                return
            end
            burst = true
            play("splash", pos, 0.5)
            game.flare("sh_bubble_burst", pos)
            local foes, friends = C.around(up(pos, -0.8), 4), C.friends(c.p, 4, pos)
            if #foes + #friends == 0 then
                return
            end
            local crit = C.crit(c.p)
            for _, id in foes do
                C.hurt(c.p, id, harm * crit, nil, crit > 1)
            end
            for _, q in friends do
                mend(c.p, q, heal * crit)
            end
        end
        local to = throw_to(c, 30, true)
        local id, t = fly(c, to, { speed = 20, model = "p_bubble", trail = "frost_trail", fx = "frost_hit" }, function(_, pos)
            land(pos)
        end)
        -- (a friend doesn't stop it: it bursts when it gets there)
        game.after(t, function()
            if not burst then
                if id and game.entity(id) then
                    game.remove(id)
                end
                land(to)
            end
        end)
    end,
}

S[1].earth = {
    name = "Hurl Earth", brief = "{50} damage and a stun of 2 seconds", act = "smash", tip = "A rock: {50} damage at once, and the foe is stunned for 2 seconds",
    cast = function(c)
        play("throw", c.pos, 0.5)
        local harm = magic(c.p, 50)
        fly(c, throw_to(c, 30), { speed = 24, gravity = 8, model = "p_rock", trail = "earth_hit", fx = "earth_hit", radius = 0.4 }, function(id, pos)
            play("rock_break", pos, 0.5)
            flair.effect("earth_burst", pos)
            if id then
                C.stun(id, 2)
                local crit = C.crit(c.p)
                C.hurt(c.p, id, harm * crit, nil, crit > 1)
            end
        end)
    end,
}

S[1].air = {
    name = "Hurl Lightning", brief = "{26} damage, jumps to four more foes", act = "cast", tip = "Lightning: {26} damage, and it jumps on to four more foes close by, a little weaker each time",
    cast = function(c)
        local id, e = C.target(c.p, c.aim, c.eye, 24)
        if not id then
            return "Look at a foe within 24 m"
        end
        play("sk_shaman_1", c.pos, 0.28)
        local from, done, crit = hand(c), {}, C.crit(c.p)
        local harm = magic(c.p, 26) * crit
        for _ = 1, 5 do
            done[id] = true
            local pos = at(e)
            flair.beam("storm_trail", from, pos)
            local feet = e.pos
            C.hurt(c.p, id, harm, "storm_hit", crit > 1)
            from, harm, id = pos, harm * 0.85, nil
            for _, other in C.around(feet, 7) do
                if not done[other] then
                    id, e = other, game.entity(other)
                    break
                end
            end
            if not id then
                break
            end
        end
    end,
}

---------------- 2: Call Element

S[2].fire = {
    name = "Volcano", brief = "Lava: {10} damage a second for 8 seconds", act = "slam", tip = "A small volcano opens in front of you. For 8 seconds its lava does {10} damage a second to foes within 4.5 m",
    cast = function(c)
        local pos = ahead(c, 2.5)
        play("quake", pos, 0.25)
        play("sk_shaman_2", pos, 0.3)
        local id = game.spawn({ kind = "totem", pos = pos, model = "volcano" })
        game.flare("sh_volcano", pos, { seconds = 8 })
        game.light(up(pos, 1.5), 9, { color = "#ff7a28", strength = 2.5, flicker = 0.4, seconds = 8.5 })
        flair.effect("earth_burst", pos)
        local harm = magic(c.p, 10)
        C.zone({ pos = pos, radius = 4.5, seconds = 8, every = 1, tick = function()
            play("fire_hit", pos, 0.16)
            for _, foe in C.around(pos, 4.5) do
                C.hurt(c.p, foe, harm, "fire_hit")
            end
        end, on_end = function()
            if id and game.entity(id) then
                game.effect("poof", pos)
                game.remove(id)
            end
        end })
    end,
}

S[2].water = {
    name = "Rain", brief = "{5} damage and {5} healing a second, 8 seconds", act = "call", tip = "Rain falls where you stand for 8 seconds: each second {5} damage to foes and {5} healing to friends within 6 m",
    cast = function(c)
        local pos = floor_of(c.pos)
        play("sk_shaman_3", pos, 0.25)
        game.flare("sh_rain", pos, { seconds = 8 })
        local harm = magic(c.p, 5)
        C.zone({ pos = pos, radius = 6, seconds = 8, every = 1, tick = function(z)
            z.beat = (z.beat or 0) + 1
            if z.beat % 3 == 1 then
                play("rain_loop", pos, 0.35)
            end
            for _, foe in C.around(pos, 6) do
                C.hurt(c.p, foe, harm, "frost_hit")
            end
            for _, q in C.friends(c.p, 6, pos) do
                mend(c.p, q, harm, true)
            end
        end })
    end,
}

S[2].earth = {
    name = "Standing Stones", brief = "Shields friends for {35}, {18} damage", act = "slam", tip = "Stones rise around you: {18} damage to foes within 6 m, and friends there get a shield that takes the next {35} damage (12 seconds at most)",
    cast = function(c)
        local pos = floor_of(c.pos)
        play("sk_shaman_4", pos, 0.35)
        local harm, shield = magic(c.p, 18), magic(c.p, 35)
        game.after(0.2, function()
            if not game.entity(c.p) then
                return
            end
            game.flare("sh_stones", pos)
            flair.wave("earth_burst", pos, 6)
            local crit = C.crit(c.p)
            for _, id in C.around(pos, 6) do
                C.hurt(c.p, id, harm * crit, "earth_hit", crit > 1)
            end
            for _, q in C.friends(c.p, 6, pos) do
                C.buff(q, "stones", 12, { label = "Stone shield", shield = shield * crit, fx = "earth_hit" })
                game.flare("sh_shield_up", q)
            end
        end)
    end,
}

S[2].air = {
    name = "Lightning Strike", brief = "{30} damage around you, throws foes back", act = "call", tip = "Lightning strikes you, and does you no harm: {30} damage to foes within 6 m, and they are thrown back",
    cast = function(c)
        local harm = magic(c.p, 30)
        play("sk_shaman_1", c.pos, 0.2)
        game.after(0.25, function()
            local e = game.entity(c.p)
            if not e or health.is_dead(c.p) then
                return
            end
            local pos = e.pos
            play("thunder", pos, 0.55)
            game.flare("sh_strike", pos)
            flair.wave("storm_burst", pos, 6)
            local foes = C.around(pos, 6)
            local crit = if #foes > 0 then C.crit(c.p) else 1
            for _, id in foes do
                C.throw(id, pos, 11, 5)
                C.hurt(c.p, id, harm * crit, "storm_hit", crit > 1)
            end
        end)
    end,
}

---------------- 3: Summon Totem

-- Foes' shots in the air, for the totem of air: whoever lets one off says so.
local flying = C.hostile

local function totem(c, el, every, tick)
    -- in front, but to the left: in the middle it would hide the foes behind it
    local f = C.flat(c.aim)
    local pos = floor_of(C.beyond(c.pos, { x = f.x * 0.75 + f.z * 0.66, y = 0, z = f.z * 0.75 - f.x * 0.66 }, 2.3) or c.pos)
    play("sk_shaman_4", pos, 0.2)
    flair.effect("earth_burst", pos)
    local id = game.spawn({ kind = "totem", pos = pos, model = "totem_" .. el, size = { x = 0.6, y = 1.7, z = 0.6 } })
    local loop = game.flare("sh_totem", pos, { color = M.LIGHT[el], seconds = TOTEM })
    game.light(up(pos, 1.6), 5, { color = M.LIGHT[el], strength = 1.2, seconds = TOTEM })
    C.zone({ pos = pos, radius = 1, seconds = TOTEM, every = every, tick = function()
        tick(pos, id)
    end, on_end = function()
        game.effect("poof", pos)
        if loop then
            game.flare_stop(loop)
        end
        if id and game.entity(id) then
            game.remove(id)
        end
    end })
end

S[3].fire = {
    name = "Fire Totem", brief = "Shoots the closest foe: {10} a second", act = "slam", tip = "Shoots the closest foe within 14 m each second: {10} damage. Stands for 15 seconds",
    cast = function(c)
        local harm = magic(c.p, 10)
        totem(c, "fire", 1, function(pos)
            local from = up(pos, 1.9)
            local best, near = nil, 14
            for id, e in C.foes_near(pos, 14) do
                local d = kit.dist(e.pos, pos)
                if d < near and not game.hidden(id) and game.can_see(from, id) then
                    best, near = e, d
                end
            end
            if best then
                play("fire_cast", from, 0.14)
                C.shoot(c.p, { from = from, dir = { x = best.pos.x - from.x, y = best.pos.y + 0.8 - from.y, z = best.pos.z - from.z }, speed = 24, model = "p_fire", trail = "fire_trail", fx = "fire_hit" }, function(id)
                    if id then
                        C.hurt(c.p, id, harm, "fire_hit")
                    end
                end)
            end
        end)
    end,
}

S[3].water = {
    name = "Water Totem", brief = "Heals who is hurt the most: {10} a second", act = "slam", tip = "Each second it heals the friend within 12 m who is hurt the most: {10}. Stands for 15 seconds",
    cast = function(c)
        local heal = magic(c.p, 10)
        totem(c, "water", 1, function(pos)
            local best, low = nil, 0.995
            for _, q in C.friends(c.p, 12, pos) do
                local share = health.get(q) / health.max(q)
                if share < low then
                    best, low = q, share
                end
            end
            if best then
                play("heal", pos, 0.14)
                game.flare("lh_beam", up(pos, 1.7), { target = at(game.entity(best)), color = M.LIGHT.water })
                mend(c.p, best, heal, true)
            end
        end)
    end,
}

S[3].earth = {
    name = "Earth Totem", brief = "Drums: strikes and skills 30% faster", act = "slam", tip = "Drums: friends within 8 m strike 30% faster and their skills are ready 30% sooner. Stands for 15 seconds",
    cast = function(c)
        local beat = 0
        totem(c, "earth", 0.5, function(pos)
            beat += 1
            play("thump", pos, if beat % 2 == 1 then 0.3 else 0.16)
            if beat % 2 == 1 then
                game.flare("lh_wave", pos, { color = M.LIGHT.earth, scale = 8 })
            end
            for _, q in C.friends(c.p, 8, pos) do
                keep(q, "drums", 1.2, { label = "Drums", haste = 1.3 })
            end
        end)
    end,
}

S[3].air = {
    name = "Air Totem", brief = "Pulls in the shots of foes near it", act = "slam", tip = "Pulls in the shots foes let off at you and your friends within 9 m. Stands for 15 seconds",
    cast = function(c)
        totem(c, "air", 0, function(pos)
            for id in flying do
                local e = game.entity(id)
                if not e then
                    flying[id] = nil
                elseif kit.dist(e.pos, pos) < 9 then
                    flying[id] = nil
                    local top = up(pos, 1.6)
                    game.remove(id)
                    flair.beam("storm_trail", top, e.pos)
                    flair.effect("storm_hit", e.pos)
                    play("zap_shot", pos, 0.2)
                end
            end
        end)
    end,
}

---------------- 4: Imbue Weapon

local BLOW = { -- what the right click does with an element in the mace
    fire = "Your right click bursts into flame: {14} more damage to all foes around it, and they burn for {9}. Left clicks do {4} fire damage more",
    water = "Your right click also brings up water that heals you and friends close by for {14}",
    earth = "Your right click raises a stone in front of you: it stops one blow, then bursts for {24} damage",
    air = "Your right click sends out a wave of air, 12 m far: {16} damage to every foe in its way",
}
local BLOW_BRIEF = {
    fire = "Right click explodes: {14} around it", water = "Right click heals friends: {14}",
    earth = "Right click: a stone blocks a blow, then {24}", air = "Right click: a wave, 12 m, {16} damage",
}
for el, tip in BLOW do
    S[4][el] = {
        name = M.NAME[el] .. " Mace", brief = BLOW_BRIEF[el], act = "call", tip = tip .. ". Lasts 20 seconds",
        cast = function(c)
            play("sk_paladin_1", c.pos, 0.2)
            C.buff(c.p, "imbue", IMBUED, { label = "Imbued", el = el })
            game.flare("sh_gather", c.p, { color = M.LIGHT[el] })
        end,
    }
end

---------------- 5: Avatar of the Elements

local AVATARS = {
    fire = { brief = "A firestorm: {9} a second to foes near you", tip = "Foes within 5 m burn: {9} damage each second, and more after", buff = {} },
    water = { brief = "A vortex heals friends near you: {8} a second", tip = "A vortex moves with you: it heals you and friends within 7 m for {8} each second", buff = {} },
    earth = { brief = "Skin of rock, and foes go for you", tip = "Your skin is rock: blows do 60% less, and foes within 10 m go for you", buff = { cut = 0.6 } },
    air = { brief = "Very fast, and lightning around you: {14}", tip = "The eye of the storm: you are far faster, friends close by are faster, and lightning strikes the foes around you in turn for {14}", buff = { speed = 1.75, lift = 1.3 } },
}

local host = {} -- ready(p): the four skills can be used at once (spells.luau)
function M.setup(h)
    host = h
end

for el, a in AVATARS do
    S[5][el] = {
        name = "Avatar of " .. M.NAME[el], brief = a.brief, act = "call", tip = a.tip .. ". For 15 seconds your other skills are " .. string.lower(M.NAME[el]) .. ", 40% stronger, and ready at once",
        cast = function(c)
            play("sk_evoker_3", c.pos, 0.35)
            play(if el == "air" then "thunder" elseif el == "water" then "splash" elseif el == "earth" then "quake" else "fire_hit", c.pos, 0.5)
            local loop = game.flare("sh_avatar_" .. el, c.p)
            local light = game.light(c.p, 7, { color = M.LIGHT[el], strength = 0.9, flicker = if el == "fire" then 0.4 else 0.1 })
            local b = table.clone(a.buff)
            b.label, b.el, b.next, b.turn = "Avatar of " .. M.NAME[el], el, 0, 0
            b.on_end = function()
                if loop then
                    game.flare_stop(loop)
                end
                if light then
                    game.unmark(light)
                end
            end
            C.buff(c.p, "avatar", AVATAR, b)
            game.flare("sh_become", c.p, { color = M.LIGHT[el] })
            host.ready(c.p)
        end,
    }
end

local BEAT = {
    fire = function(p, e)
        for _, id in C.around(e.pos, 5) do
            burn(p, id, magic(p, 6), 3)
            C.hurt(p, id, magic(p, 9), "fire_hit")
        end
        return 1
    end,
    water = function(p)
        for _, q in C.friends(p, 7) do
            mend(p, q, magic(p, 8), true)
        end
        return 1
    end,
    earth = function(p, e)
        for _, id in C.around(e.pos, 10) do
            C.taunt(id, p, 3)
        end
        return 1
    end,
    -- One foe after the other, on a steady beat: nobody is left out, nothing is left to luck.
    air = function(p, e, b)
        for _, q in C.friends(p, 9) do
            if q ~= p then
                keep(q, "tailwind", 1.5, { label = "Tailwind", speed = 1.35 })
            end
        end
        local foes = C.around(e.pos, 9)
        if #foes > 0 then
            table.sort(foes)
            b.turn = b.turn % #foes + 1
            local f = game.entity(foes[b.turn])
            game.flare("lh_bolt", up(f.pos, 8), { target = at(f), color = M.LIGHT.air })
            play("zap_shot", f.pos, 0.3)
            C.hurt(p, foes[b.turn], magic(p, 14), "storm_hit")
        end
        return 0.7
    end,
}

game.every(0.1, function()
    local now = game.time()
    for p in mine do
        local b, e = C.of(p).buffs.avatar, game.entity(p)
        if b and e and now >= b.next then
            b.next = now + BEAT[b.el](p, e, b)
        end
    end
end)

---------------------------------------------------------------- the clicks

-- Left click landed on a foe.
function M.strike(p, id, damage)
    local crit = C.crit(p)
    local fire = M.imbued(p) == "fire"
    C.hurt(p, id, (swing(p, damage) + (if fire then magic(p, 4) else 0)) * crit, if fire then "fire_hit" else "steel_hit", crit > 1)
end

-- The stone in front (earth in the mace): it stops the first blow from ahead, then bursts.
local function stone(p, harm)
    local function spot(e)
        local a = math.rad(e.yaw or 0)
        return { x = e.pos.x + math.cos(a) * 1.15, y = e.pos.y, z = e.pos.z + math.sin(a) * 1.15 }
    end
    local me = game.entity(p)
    local slab = game.spawn({ kind = "totem", pos = spot(me), yaw = me.yaw, model = "p_stone" })
    game.flare("sh_stone", spot(me))
    local burst = false
    local along = game.every(0, function() -- it goes where the shaman goes
        local e = game.entity(p)
        if e and slab and game.entity(slab) then
            game.move(slab, spot(e), e.yaw)
        end
    end)
    local function go()
        if burst then
            return
        end
        burst = true
        game.cancel(along)
        if slab and game.entity(slab) then
            game.remove(slab)
        end
        local e = game.entity(p)
        if not e or health.is_dead(p) then
            return
        end
        local a = math.rad(e.yaw or 0)
        local aim = { x = math.cos(a), y = 0, z = math.sin(a) }
        local pos = { x = e.pos.x + aim.x * 1.4, y = e.pos.y + 0.9, z = e.pos.z + aim.z * 1.4 }
        play("rock_break", pos, 0.6)
        game.flare("sh_stone_burst", pos, { dir = aim })
        local foes = C.cone(e.pos, aim, 5, 0.3)
        local crit = if #foes > 0 then C.crit(p) else 1
        for _, id in foes do
            C.hurt(p, id, harm * crit, "earth_hit", crit > 1)
        end
    end
    C.buff(p, "stone", 2.5, { label = "Stone in front", on_end = go, guard = function(by)
        local e, o = game.entity(p), game.entity(by)
        if not e or not o or burst then
            return false
        end
        local a = math.rad(e.yaw or 0)
        local to = C.flat({ x = o.pos.x - e.pos.x, z = o.pos.z - e.pos.z })
        if to.x * math.cos(a) + to.z * math.sin(a) < 0.35 then
            return false -- from the side or behind
        end
        play("dig_stone", e.pos, 0.6)
        game.after(0, function()
            C.unbuff(p, "stone")
        end)
        return true
    end })
end

-- The wave of air: every foe in its way once, until it meets a wall.
local function wave(c, harm)
    local far, speed, width = 12, 26, 1.7
    local wall = game.raycast(c.eye, c.aim, far)
    far = if wall then wall.distance else far
    game.flare("sh_wave", { x = c.eye.x + c.aim.x * 0.8, y = c.eye.y - 0.35, z = c.eye.z + c.aim.z * 0.8 }, { dir = c.aim })
    local done, went, crit = {}, 1, nil
    local timer
    timer = game.every(0.034, function()
        went += speed * 0.034
        local pos = { x = c.eye.x + c.aim.x * went, y = c.eye.y - 1.4 + c.aim.y * went, z = c.eye.z + c.aim.z * went }
        for _, id in C.around(pos, width) do
            if not done[id] and game.entity(c.p) then
                done[id] = true
                crit = crit or C.crit(c.p)
                C.hurt(c.p, id, harm * crit, "steel_hit", crit > 1)
            end
        end
        if went >= far then
            game.cancel(timer)
            if wall then
                city.hit(wall.point, 1, 40, c.p)
            end
        end
    end)
end

-- Right click. Returns the body's clip and the seconds until the next one.
function M.second(c)
    local p, el = c.p, M.imbued(c.p)
    if el == "air" then
        play("whoosh", c.pos, 0.5)
        play("suit_jet", c.pos, 0.12)
        wave(c, magic(p, 16))
        return "slash", 1.1
    elseif el == "earth" then
        play("build_stone", c.pos, 0.6)
        stone(p, magic(p, 24))
        return "palms", 4
    end
    play("sword_swing", c.pos, 0.3)
    local harm = swing(p, 18)
    game.after(0.24, function()
        local e = game.entity(p)
        if not e or health.is_dead(p) then
            return
        end
        local f = C.flat(c.aim)
        local pos = floor_of({ x = e.pos.x + f.x * 1.8, y = e.pos.y + 0.3, z = e.pos.z + f.z * 1.8 })
        play("boss_slam", pos, 0.28)
        game.shake(p, 0.4, 0.2)
        local foes = C.cone(e.pos, f, 4, 0.3)
        local around = if el == "fire" then C.around(pos, 4) else {}
        local crit = if #foes + #around > 0 or el == "water" then C.crit(p) else 1
        game.flare("sh_slam", pos, { color = if el then M.LIGHT[el] else "#d8c8b0" })
        for _, id in foes do
            C.hurt(p, id, harm * crit, "steel_hit", crit > 1)
        end
        if el == "fire" then
            play("fire_hit", pos, 0.4)
            game.flare("lh_fire", up(pos, 0.4), { scale = 1.5 })
            for _, id in around do
                burn(p, id, magic(p, 9), 3)
                C.hurt(p, id, magic(p, 14) * crit, "fire_hit", crit > 1)
            end
        elseif el == "water" then
            play("splash", pos, 0.5)
            game.flare("sh_spring", pos)
            for _, q in C.friends(p, 5, pos) do
                mend(p, q, magic(p, 14) * crit, true)
            end
        end
        if city.at(pos.x, pos.z, 4) then
            city.hit(up(pos, 1), 1.2, harm * 2, p)
        end
    end)
    return "slam", 1.15
end

---------------------------------------------------------------- what the player sees

-- A tip with its numbers as they are for this player now.
local function words(p, text)
    return (string.gsub(text, "{(%d+)}", function(n)
        return tostring(math.round(magic(p, tonumber(n)) * C.power(p)))
    end))
end

-- One skill as it is now: name, tip, icon, colour, whether it is at work.
function M.view(p, k)
    local el = M.element(p, k)
    local s = S[k][el]
    local on = C.of(p).buffs[if k == 4 then "imbue" elseif k == 5 then "avatar" else ""] ~= nil
    return { name = s.name, tip = words(p, s.tip), icon = "i_sh_" .. k .. "_" .. el, colour = M.COLOUR[el], on = on or nil }
end

-- The page where the elements are chosen (assets/ui/shaman.glass).
function M.draw(p)
    local rows, m = {}, of(p)
    for k, s in classes.BY_ID.shaman.skills do
        local cells = {}
        for i, el in M.ELEMENTS do
            local v = S[k][el]
            cells[i] = { name = v.name, brief = words(p, v.brief), icon = { icon = "i_sh_" .. k .. "_" .. el, tip = v.name .. "\n" .. words(p, v.tip) }, color = M.COLOUR[el], on = m.pick[k] == el }
        end
        rows[k] = { key = tostring(k), name = s.name, cd = "Every " .. math.round(M.cooldown(p, s.cd)) .. " s", a = cells[1], b = cells[2], c = cells[3], d = cells[4] }
    end
    game.ui_set(p, "sh_rows", rows)
end

-- A click there: "a.3" is fire for skill 3.
function M.click(p, id)
    local col, k = string.match(id, "^([abcd])%.(%d)$")
    local el = col and M.ELEMENTS[string.byte(col) - 96]
    if el then
        M.pick(p, tonumber(k), el)
    end
end

-- The model of what is in the hand: the glowshard mace is lit by the element in it.
function M.look(p, item)
    local el = item == "glow_mace" and M.imbued(p)
    return if el then "glow_mace_" .. el else item
end

-- Where the player sees the head of their own mace: forward, up and right of their eyes.
M.EYES = { x = 0.95, y = -0.17, z = 0.52 }
local function before(p)
    local d, eye = game.aim(p)
    if not d then
        return nil
    end
    local f = C.flat(d)
    local rise = math.sqrt(math.max(0, 1 - d.y * d.y))
    local o = M.EYES -- (right is -f.z, f.x; up leans back as the player looks up)
    return {
        x = eye.x + d.x * o.x - f.x * d.y * o.y - f.z * o.z,
        y = eye.y + d.y * o.x + rise * o.y,
        z = eye.z + d.z * o.x - f.z * d.y * o.y + f.x * o.z,
    }
end

-- An avatar blazes from head to foot in the colour of the element. The avatars themselves,
-- through their own eyes, see it on their arms and at the edge of the view.
local function blaze(p, m)
    local b = game.entity(p) and C.of(p).buffs.avatar
    local eyes = b and not aim.third(p)
    local look = if not b then "" elseif eyes then b.el .. "o" else b.el
    local n = if b then #kit.players() else 0
    if m.avatar_look == look and m.avatar_seen == n then
        return
    end
    m.avatar_look, m.avatar_seen = look, n
    for _, id in m.blaze or {} do
        game.flare_stop(id)
    end
    m.blaze = {}
    if b then
        for _, q in kit.players() do
            local id = game.flare(if eyes and q.id == p then "sh_aura_eyes" else "sh_aura", p, { player = q.id, color = M.AURA[b.el] })
            if id then
                table.insert(m.blaze, id)
            end
        end
    end
end
M.AURA = { fire = "#ff7a1e", water = "#2f8cff", earth = "#e8a83c", air = "#8fe4ff" }

-- The glow of the mace: brighter the likelier the next blow is a critical one.
local GLOWS = { 0.6, 1.1, 1.8, 2.8 }
function M.glow(p, out)
    local m = of(p)
    local dull = (C.of(p).dull or 0) * (0.1 + 0.02 * C.stat(p, "agi"))
    local step = if not out or not game.entity(p) then 0 else 1 + math.min(3, math.floor(dull * 4.2))
    local el = M.imbued(p)
    local own = not aim.third(p) and not aim.own.on(p) -- (an animal shape or a suit: only the mace is seen)
    local look = if step == 0 then "" else step .. (el or "") .. (if own then "o" else "")
    if m.look == look then
        return
    end
    m.look = look
    if m.light then
        game.unmark(m.light)
        m.light = nil
    end
    for _, id in m.loops or {} do
        game.flare_stop(id)
    end
    m.loops = {}
    if step == 0 then
        return
    end
    if step > 1 or el then
        local color = if el then M.LIGHT[el] else "#ffd890"
        m.light = game.light(p, 2.5 + step, { color = color, strength = GLOWS[step], height = 1.2, side = 0.45, ahead = 0.6 })
    end
    -- Everyone sees it on the mace in the shaman's hand. Through their own eyes the mace is
    -- held closer to the camera: for them it burns on something unseen that is kept there.
    if own and not (m.spot and game.entity(m.spot)) then
        m.spot = game.spawn({ kind = "mace_glow", pos = before(p) })
    elseif m.spot and not own then
        game.remove(m.spot)
        m.spot = nil
    end
    for _, q in kit.players() do
        local eyes = own and q.id == p
        local how = if eyes then { player = p, scale = 1.15 } else { part = "hand_r", offset = M.HEAD, player = q.id }
        for _, name in { if step > 1 then "sh_glow_" .. step else "", if el then "sh_imbue_" .. el else "" } do
            local id = name ~= "" and game.flare(name, if eyes then m.spot else p, how)
            if id then
                table.insert(m.loops, id)
            end
        end
    end
end

game.on("tick", function()
    for p, m in mine do
        blaze(p, m)
        if m.spot and game.entity(m.spot) and next(m.loops or {}) then
            local pos = before(p)
            if pos then
                game.move(m.spot, pos)
            end
        end
    end
end)
M.HEAD = { x = 0.5, y = -0.13, z = 0 } -- the head of the mace, from the middle of the hand

function M.reset(p)
    if mine[p] then
        M.glow(p, false)
        for _, id in mine[p].blaze or {} do
            game.flare_stop(id)
        end
        if mine[p].spot and game.entity(mine[p].spot) then
            game.remove(mine[p].spot)
        end
        mine[p] = nil
    end
end

return M
