-- The dead that gather on land nobody holds. Every kind of land has a force of them with a threat
-- level: it rises each day that nobody fights there and falls when their camps are burnt down. The
-- level says how far they get: small camps, then outposts, at last a stronghold that sends raids
-- at a town's walls. They are never gone for good: the level has a floor, and camps come back.
-- world: none
--
-- A camp is a place and a size (1 to 5), known for the whole world and saved with every player who
-- is in it, as the threat levels are. Between the camps packs of them go about, by day and by night: how many, how big
-- and how strong follows from the threat (danger.luau). Its bodies are only there while somebody is near. At night the camps around a town send
-- their dead to it. They never set foot on lit land (town.lit: what a closed ring of walls
-- encloses): they stand in the dark around it, and take what was left outside. Nights that nobody
-- sees are worked out (town.dead_unseen), and never cost a town more than it can get over.

local lands = require("lands")
local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local combat = require("combat")
local danger = require("danger")
local warbands = require("warbands")
local town = require("town")
local nodes = require("nodes")
local walk = require("walk")
local foes = require("foes")
local city = require("city")
local H = {}

local host = {} -- see H.setup
function H.setup(h)
    host = h
end

---------------------------------------------------------------- the numbers

H.LANDS = { "plains", "forest", "mountains", "desert", "tundra", "volcano" } -- (as game.biome calls them)
local FIRST_THREAT, FLOOR, TOP = 12, 5, 100 -- the threat level of a land on the first day, at least, at most
local RISES = 5 -- more of it for a day without a fight there
local FALLS = { 6, 9, 13, 18, 26 } -- less of it for a camp that is burnt down, by size
local KEPT = 2 -- and for a place whose dead are beaten
local FIGHT = { 8, 14, 22, 32 } -- so many of the dead beaten in a day count as a fight, by the level of the land
local STEPS = { 20, 40, 80 } -- from these on it is uneasy, dangerous, deadly
H.WORDS = {
    { "Calm", "#9BE08A", "Few of the dead are about, but whatever is worth something is kept." },
    { "Uneasy", "#F2D06B", "The dead have camps here, and packs of them go about." },
    { "Dangerous", "#F29A4A", "The dead have outposts here, and come when they hear a fight. Be ready." },
    { "Deadly", "#F0604A", "The dead hold this land. Fight one pack and the next is upon you: come well armed, and bring soldiers." },
}
H.MOST, H.BIGGEST = 40, 5 -- camps in a world, and how big one gets
local AROUND = 420 -- metres around a place in which a land has at most as many camps as its threat allows
local GROWS = 0.75 -- chance that a camp grows in a day
local BREEDS, YOUNG = 3, 0.45 -- from this size on it may send out a new camp, with this chance a day
local REST = 2 -- dawns before a land where a camp was burnt down gets a new one
local SENDS = { 0, 1, 3, 5, 5 } -- how many a camp sends to a town in a night, by size
local RAID, RAIDS = 10, 0.5 -- how many a stronghold sends on a night of a raid, and the chance of one
local HEADS = { 5, 9, 15, 22, 30 } -- the dead in a camp, by size
local NESTS = { 1, 1, 2, 3, 4 } -- to be burst before it is gone
local AGAIN = { 25, 20, 15, 11, 8 } -- seconds until its nests have made a new one for one that fell
local NEST_HP = 110 -- and 30 more for each size
local FIRST = { 95, 150 } -- metres from a town (or the start) where the first camp comes up
local STEP = { 45, 75 } -- and from a camp to the one it sends out
local CLEAR = 42 -- no camp nearer than this to a building
local APART = 40 -- or to another camp
local REACH = 190 -- camps this near to a town send their dead there at night
local TROOP = 20 -- at most so many stand around a town
local AWAKE, ASLEEP = 75, 100 -- metres from a player at which a camp is there, and is gone again
local NEAR = 120 -- a town with a player this near has its nights played out
local WALLS = 0.2 -- how much of their blows a wall feels: there must be time to come and help
local AGE = 2 -- from this age on the dead come for a town: a new one has no walls yet
local AWAY = 3 -- nights with the dead, at most, while the world was closed

-- What comes, by the size of the camp. rig: nil for the land's own (LOOK).
local KINDS = {
    walker = { name = "Walker", hp = 40, damage = 8, speed = 1.7, every = 1.5, reach = 1.7, sight = 15, wreck = 9, xp = 8, from = 1, share = 10 },
    runner = { name = "Runner", hp = 26, damage = 6, speed = 4.1, every = 1.1, reach = 1.7, sight = 18, wreck = 6, xp = 10, from = 2, share = 4 },
    spitter = { name = "Spitter", hp = 45, damage = 9, speed = 1.6, every = 2.8, reach = 1.7, range = 14, sight = 18, wreck = 7, xp = 14, from = 3, share = 2 },
    brute = { name = "Brute", hp = 240, damage = 20, speed = 2.1, every = 2.1, reach = 2.4, sight = 15, wreck = 30, scale = 1.5, xp = 40, from = 4, share = 1 },
}
local ORDER = { "walker", "runner", "spitter", "brute" }
local HOW = {} -- the same for each level of the threat: they hit harder
for i, lv in danger.LEVELS do
    HOW[i] = {}
    for kind, k in KINDS do
        HOW[i][kind] = table.clone(k)
        HOW[i][kind].damage = k.damage * lv.harm
    end
end

-- The bodies of each land: { walker =, runner =, spitter =, brute = } (what is missing is as in LOOK.other).
H.LOOK = {
    other = { walker = "zombie_farmer", runner = "zombie_farmer", spitter = "zombie_spitter", brute = "zombie_brute" },
}
for _, c in city.LIST do
    H.LOOK[c.biome] = c.look or { walker = c.zombie, runner = c.zombie }
end

---------------------------------------------------------------- what is known

local camps = {} -- { x, y, z, size, down (how many fell a while ago), body (while it is there) }
local all = {} -- entity id -> one of the dead
local nests = {} -- entity id -> its camp
local threat = {} -- [land] = its level, FLOOR to TOP
local rest = {} -- [land] = dawns before a new camp may come up there
local fought = {} -- [land] = how many of the dead fell there today
local days = 0 -- dawns since the game was started
local on = false
local world = nil -- the key of the world these are in
local kept = {} -- [world] = { text, at }: worlds closed since the game was started
H.camps, H.all = camps, all
H.NAMES = { "Camp of the dead", "Camp of the dead", "Outpost of the dead", "Outpost of the dead", "Stronghold of the dead" }

local function flat(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

-- What the dead look out for: finished town centers, or where the world begins.
local function hearts()
    local list = {}
    for _, t in town.towns do
        if t.builds[1] and t.builds[1].done then
            local m = town.middle_of(t.builds[1])
            table.insert(list, { x = m.x, z = m.z, t = t })
        end
    end
    if #list == 0 then
        local s = host.start()
        if s then
            table.insert(list, s)
        end
    end
    return list
end

local function nearest(list, pos)
    local best, at
    for _, o in list do
        local d = flat(o, pos)
        if not best or d < best then
            best, at = d, o
        end
    end
    return at, best or math.huge
end

---------------------------------------------------------------- the threat level of a land

local function land_of(o)
    return lands.of(o.x, o.z) or "plains"
end

function H.threat(land)
    return threat[land] or FIRST_THREAT
end

-- 1 to 4, see H.WORDS
function H.level(land)
    local v = H.threat(land)
    return 1 + (if v >= STEPS[1] then 1 else 0) + (if v >= STEPS[2] then 1 else 0) + (if v >= STEPS[3] then 1 else 0)
end

local function change(land, n)
    threat[land] = math.clamp(H.threat(land) + n, FLOOR, TOP)
end

-- How big a camp gets there: a camp, from "dangerous" on an outpost, at "deadly" a stronghold.
local function most_size(land)
    return math.clamp(1 + H.threat(land) // 20, 1, H.BIGGEST)
end

-- May that land have one more camp around here?
local function allowed(land, pos)
    local n = 0
    for _, c in camps do
        n += if c.land == land and flat(c, pos) < AROUND then 1 else 0
    end
    return (rest[land] or 0) == 0 and n < danger.LEVELS[H.level(land)].camps
end

-- For the screen: { land, threat, word, color, about }, or nil in a peaceful world.
function H.here(pos)
    if not on then
        return nil
    end
    local land = land_of(pos)
    local w = H.WORDS[H.level(land)]
    return { land = land, threat = H.threat(land), word = w[1], color = w[2], about = w[3] }
end

-- For the developer menu.
function H.set_threat(land, v)
    threat[land] = math.clamp(v, FLOOR, TOP)
end

-- How many live in a camp, or go about in a pack.
local function n_of(c)
    return math.max(0, (c.heads or HEADS[c.size]) - (c.down or 0))
end

---------------------------------------------------------------- where a camp may come up

local function level(x, z)
    local y = nodes.ground(x, z)
    if not y or y < 1 or not walk.height(math.floor(x), math.floor(z)) then
        return nil
    end
    for _, d in { { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } } do
        local o = nodes.ground(x + d[1], z + d[2])
        if not o or math.abs(o - y) > 2 then
            return nil
        end
    end
    return y
end

local function room(x, z)
    local here = { x = x, z = z }
    if select(2, nearest(camps, here)) < APART or not host.free(x, z) then
        return nil
    end
    for _, t in town.towns do
        for _, b in t.builds do
            if flat(town.middle_of(b), here) < CLEAR then
                return nil
            end
        end
    end
    for _, q in kit.players() do -- never before somebody's eyes
        if flat(q.pos, here) < 55 then
            return nil
        end
    end
    return level(x, z)
end

-- A place `least` to `most` metres from `from`, the one nearest to `to` of a few.
local function place(from, least, most, to)
    local best, spot
    for _ = 1, 14 do
        local a, r = game.random() * math.pi * 2, least + game.random() * (most - least)
        local x, z = math.floor(from.x + math.cos(a) * r) + 0.5, math.floor(from.z + math.sin(a) * r) + 0.5
        local y = room(x, z)
        if y then
            local d = if to then flat(to, { x = x, z = z }) else 0
            if not best or d < best then
                best, spot = d, { x = x, y = y, z = z }
            end
            if not to then
                break
            end
        end
    end
    return spot
end

local function found(spot, size)
    local c = { x = spot.x, y = spot.y, z = spot.z, land = land_of(spot), size = size or 1, down = 0 }
    table.insert(camps, c)
    return c
end
H.found = found

local COMPASS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }
local function way(from, to)
    return COMPASS[math.floor(math.deg(math.atan2(to.z - from.z, to.x - from.x)) / 45 + 0.5) % 8 + 1]
end

---------------------------------------------------------------- a day goes by

-- With every camp the world can hold taken: the one farthest from everybody makes room.
local function make_room(list)
    if #camps < H.MOST then
        return true
    end
    local far, at = 500, nil
    for i, c in camps do
        local d = select(2, nearest(list, c))
        for _, q in kit.players() do
            d = math.min(d, flat(q.pos, c))
        end
        if d > far and not c.body then
            far, at = d, i
        end
    end
    if at then
        table.remove(camps, at)
    end
    return at ~= nil
end

-- The threat rises where nobody fought, the camps grow as far as it lets them, and spread.
-- quiet: nobody is told (days nobody saw).
function H.day(quiet)
    if not on then
        return
    end
    days += 1
    for _, land in H.LANDS do
        local was = H.level(land)
        if (fought[land] or 0) < FIGHT[was] then
            change(land, RISES)
        end
        if H.level(land) > was and not quiet then
            for _, q in kit.players() do
                if host.playing(q.id) and land_of(q.pos) == land then
                    local w = H.WORDS[H.level(land)]
                    kit.message(q.id, "Nobody fought the dead in the " .. land .. ". Threat: " .. string.lower(w[1]) .. ". " .. w[3], 7)
                end
            end
        end
    end
    table.clear(fought)
    local list = hearts()
    for _, c in table.clone(camps) do
        c.down = 0
        c.raids = c.size == H.BIGGEST and game.random() < RAIDS
        local was = H.NAMES[c.size]
        if c.size < most_size(c.land) and game.random() < GROWS then
            c.size += 1
            H.redraw(c)
            local h, far = nearest(list, c)
            if H.NAMES[c.size] ~= was and h and h.t and far < REACH and not quiet then
                town.tell(h.t, "The dead have built up their camp in the " .. way(h, c) .. ": it is " .. (if c.size == H.BIGGEST then "a stronghold now, and will send raids at your walls" else "an outpost now"), 8)
            end
        end
        if c.size >= BREEDS and allowed(c.land, c) and game.random() < YOUNG and make_room(list) then
            local to = nearest(list, c)
            local spot = to and place(c, STEP[1], STEP[2], to)
            if spot then
                found(spot)
                if to.t and not quiet then
                    town.tell(to.t, "The dead spread: a new camp " .. math.floor(flat(to, spot)) .. " m to the " .. way(to, spot), 7)
                end
            end
        end
    end
    for _, h in list do
        if select(2, nearest(camps, h)) > REACH and allowed(land_of(h), h) and make_room(list) then
            -- (a wide town leaves no room near it: then farther out, but somewhere they always are)
            local spot = place(h, FIRST[1], FIRST[2]) or place(h, FIRST[2], FIRST[2] * 2)
            if spot then
                found(spot)
                if h.t and not quiet then
                    town.tell(h.t, "The dead gather " .. math.floor(flat(h, spot)) .. " m to the " .. way(h, spot) .. ". Left alone, their camp grows", 8)
                end
            end
        end
    end
    for land, n in table.clone(rest) do
        rest[land] = if n > 1 then n - 1 else nil
    end
end

-- Whoever goes somewhere finds the dead of that land there, as many as its threat says.
local function meet(q)
    local land = land_of(q.pos)
    if not allowed(land, q.pos) or not make_room(hearts()) then
        return
    end
    -- the first one near, the others all about
    local spot = if select(2, nearest(camps, q.pos)) > 170 then place(q.pos, 95, 160) else place(q.pos, 95, 330)
    if spot then
        found(spot, game.random(math.max(1, most_size(land_of(spot)) - 2), most_size(land_of(spot))))
    end
end

local function sends(c)
    return if c.raids then RAID else SENDS[c.size]
end

-- Does a stronghold raid this town, now or in the coming night? It is settled at dawn (raid.luau
-- keeps the void away that night).
function H.raiding(t)
    local b = t.builds[1]
    if not on or not b or t.age < AGE then
        return false
    end
    local m = town.middle_of(b)
    for _, c in camps do
        if c.raids and flat(c, m) < REACH then
            return true
        end
    end
    return false
end

-- How many of the dead come to a town in a night.
function H.strength(t)
    local m, n = town.middle_of(t.builds[1]), 0
    for _, c in camps do
        if flat(c, m) < REACH then
            n += sends(c)
        end
    end
    return math.min(TROOP, n)
end

---------------------------------------------------------------- bodies

local function rig_of(kind, x, z)
    local look = H.LOOK[lands.of(x, z) or "other"] or H.LOOK.other
    return look[kind] or H.LOOK.other[kind]
end

local function pick_kind(size)
    local sum = 0
    for _, kind in ORDER do
        sum += if KINDS[kind].from <= size then KINDS[kind].share else 0
    end
    local r = game.random() * sum
    for _, kind in ORDER do
        if KINDS[kind].from <= size then
            r -= KINDS[kind].share
            if r <= 0 then
                return kind
            end
        end
    end
    return "walker"
end

-- (into the light they never go; walk.luau asks this of every step)
local function lit(x, z)
    return town.lit(x + 0.5, z + 0.5)
end

local function body(kind, x, z, o)
    local y = nodes.ground(x, z)
    if not y then
        return nil
    end
    local lv = if o.siege then 1 else H.level(o.camp.land) -- (a town's nights are as hard as they were)
    local k = HOW[lv][kind]
    local props = danger.body(k.hp, danger.LEVELS[lv].health)
    props.type = kind
    local id = game.spawn({
        kind = "zombie", name = k.name, pos = { x = x, y = y + 0.05, z = z }, yaw = game.random(360), rig = rig_of(kind, x, z), scale = k.scale, props = props,
    })
    if not id then
        return nil
    end
    game.set_movement({ walk = k.speed, run = k.speed, jump = 1.235 }, id)
    local w = { id = id, kind = kind, how = k, camp = o.camp, siege = o.siege, home = { x = x, z = z }, next = 0, stay = game.time() + game.random() * 0.5, shun = lit, bee = true, lv = danger.LEVELS[lv], pace = k.speed * (0.88 + 0.24 * game.random()), bad = {} }
    all[id] = w
    return w
end

local function forget(w)
    all[w.id] = nil
    walk.halt(w)
end

local function crumble(w)
    local e = game.entity(w.id)
    forget(w)
    if e then
        game.effect("dust", { x = e.pos.x, y = e.pos.y + 0.8, z = e.pos.z }, { x = 0, y = 1, z = 0 }, "dirt")
        game.remove(w.id)
    end
end

---------------------------------------------------------------- a camp that somebody is near

-- What each people of the dead builds: { home =, mark =, wall =, high =, hall = } (models; what is
-- missing is as in STYLE.other). high stands in an outpost, the hall only in a stronghold.
H.STYLE = {
    other = { home = "horde_tent", mark = "horde_stake", wall = "horde_fence", high = "horde_totem", hall = "horde_totem" },
}
for land, name in { plains = "roman", forest = "celtic", mountains = "inca", desert = "egyptian", tundra = "norse", volcano = "chinese" } do
    H.STYLE[land] = { home = "horde_" .. name .. "_home", mark = "horde_" .. name .. "_mark", wall = "horde_" .. name .. "_wall", hall = "horde_" .. name .. "_hall" }
end

-- What stands there, by size: { what, how far from the middle, which way (in turns), size from which on }.
local THINGS = {
    { "mark", 4.5, 0.05, 1 }, { "mark", 4.8, 0.55, 1 }, { "home", 6, 0.3, 1 }, { "home", 7, 0.68, 2 },
    { "home", 7.5, 0.95, 3 }, { "high", 3.4, 0.45, 3 }, { "home", 8, 0.12, 4 }, { "mark", 6.5, 0.8, 4 }, { "hall", 8, 0.5, 5 }, { "high", 7.5, 0.2, 5 },
}
-- An outpost has a wall on some sides, a stronghold all round, but for the way in.
for i, size in { 3, 5, 3, 4, 5, 3, 4, 5, 3, 5, 4, 3, 5, 4, 3 } do
    table.insert(THINGS, { "wall", 12, i / 16 + 0.0625, size })
end
local NEST_AT = { { 0, 0 }, { 5.5, 0.15 }, { 6, 0.62 }, { 9, 0.28 } }

local function around(c, far, turn)
    local a = (turn + (c.x * 0.37 + c.z * 0.61) % 1) * math.pi * 2 -- (each camp turned its own way, always the same)
    local x, z = c.x + math.cos(a) * far, c.z + math.sin(a) * far
    return { x = x, y = nodes.ground(x, z) or c.y, z = z }, math.deg(a)
end

local function furnish(c)
    local g, style = c.body, H.STYLE[c.land] or H.STYLE.other
    for i, t in THINGS do
        if t[4] <= c.size and not g.things[i] then
            local pos, yaw = around(c, t[2], t[3])
            if walk.height(math.floor(pos.x), math.floor(pos.z)) then
                g.things[i] = game.spawn({ kind = "horde_thing", pos = pos, yaw = yaw, model = style[t[1]] or H.STYLE.other[t[1]] })
            end
        end
    end
    for i = g.made + 1, NESTS[c.size] do
        local pos = around(c, NEST_AT[i][1], NEST_AT[i][2])
        local hp = NEST_HP + 30 * c.size
        local id = game.spawn({ kind = "nest", name = "Nest", pos = pos, model = "zombie_nest", size = { x = 1.8, y = 1.9, z = 1.8 }, props = danger.body(hp) })
        if id then
            nests[id] = c
            g.nests += 1
            game.light(id, 7, { color = "#9cff5a", strength = 1.2, flicker = 0.3, height = 1.6 })
        end
        g.made = i
    end
end

local function open(c)
    c.body = { things = {}, nests = 0, made = 0, n = 0, more = game.time() + AGAIN[c.size] }
    furnish(c)
end

-- It grew while somebody was near.
function H.redraw(c)
    if c.body then
        furnish(c)
    end
end

local function close(c)
    for id, o in table.clone(nests) do
        if o == c then
            nests[id] = nil
            game.remove(id)
        end
    end
    for _, id in c.body.things do
        if game.entity(id) then
            game.remove(id)
        end
    end
    for _, w in table.clone(all) do
        if w.camp == c and not w.siege then
            forget(w)
            game.remove(w.id)
        end
    end
    c.body = nil
end

local function fallen(c, by)
    local at = table.find(camps, c)
    if at then
        table.remove(camps, at)
    end
    for id in nests do
        if nests[id] == c then
            nests[id] = nil
        end
    end
    for _, w in table.clone(all) do
        if w.camp == c then
            game.after(0.3 + game.random() * 2.2, function()
                if all[w.id] == w then
                    crumble(w)
                end
            end)
        end
    end
    for i, id in c.body.things do
        game.after(1 + 0.15 * i, function()
            local e = game.entity(id)
            if e then
                require("flair").effect("poof", e.pos)
                game.remove(id)
            end
        end)
    end
    c.body = nil
    change(c.land, -FALLS[c.size])
    rest[c.land] = REST
    fought[c.land] = (fought[c.land] or 0) + FIGHT[H.level(c.land)]
    game.track("horde_cleared", by)
    host.cleared(c, by, H.WORDS[H.level(c.land)][1])
    local h, far = nearest(hearts(), c)
    if h and h.t and far < REACH then
        local left = 0
        for _, o in camps do
            left += if flat(o, h) < REACH then 1 else 0
        end
        town.tell(h.t, if left == 0 then "No camp of the dead is left around the town. It stays quiet for a while, but they always come back" else left .. (if left == 1 then " camp" else " camps") .. " of the dead left around the town", 7)
    end
end

-- How many go about under the sky, and is that all there may be?
local function crowd()
    local n = 0
    for _ in all do
        n += 1
    end
    for _, band in warbands.bands do
        n += if band.floor then 0 else #band.units
    end
    return n
end
danger.count = crowd
local function full()
    return crowd() >= danger.MOST + danger.EACH * math.max(0, #kit.players() - 1)
end

-- Those who live there, on their feet: many at once while nobody is close enough to see it.
local function fill(c, now, close)
    local g = c.body
    g.n = 0
    for _, w in all do
        g.n += if w.camp == c and not w.siege then 1 else 0
    end
    if (c.down or 0) > 0 and now > g.more then -- the nests make new ones, slowly
        g.more = now + AGAIN[c.size]
        c.down -= 1
    end
    for _ = 1, if g.n >= n_of(c) or full() then 0 elseif close < 40 then 1 else math.min(4, n_of(c) - g.n) do
        local pos = around(c, 2.5 + game.random() * (3 + 1.4 * c.size), game.random())
        if walk.height(math.floor(pos.x), math.floor(pos.z)) then
            body(pick_kind(c.size), pos.x, pos.z, { camp = c })
        end
    end
end

---------------------------------------------------------------- a night around a town

local sieges = {} -- { t, m, out = { kinds still to come }, camp = {}, people, builds, looked }

-- A place in the dark, `more` metres outside the light, this way (radians) from the town center.
local function dark_spot(s, a, more)
    local x, z, last = s.m.x, s.m.z, 14
    if s.t.light then
        for r = 4, 150, 3 do
            if town.lit(x + math.cos(a) * r, z + math.sin(a) * r) then
                last = r + 3
            end
        end
    end
    for r = last + more, last + more + 12, 3 do
        local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
        if walk.height(math.floor(px), math.floor(pz)) and not town.lit(px, pz) then
            return { x = px, y = nodes.ground(px, pz) or s.m.y, z = pz }
        end
    end
    return nil
end

local function siege_of(t)
    for _, s in sieges do
        if s.t == t then
            return s
        end
    end
    return nil
end

-- They come for a town: n of them, from the camps around it.
function H.siege(t, n)
    if siege_of(t) then
        return 0
    end
    local m, list = town.middle_of(t.builds[1]), {}
    for _, c in camps do
        if flat(c, m) < REACH then
            for _ = 1, math.max(1, sends(c)) do -- (more of them from the big ones)
                table.insert(list, c)
            end
        end
    end
    if #list == 0 or n < 1 then
        return 0
    end
    local raid
    for _, c in list do
        raid = if c.raids then c else raid
    end
    local s = { t = t, m = m, n = n, out = {}, fell = 0, next = 0, looked = 0, people = {}, builds = {}, walls = {} }
    for i = 1, n do
        local c = list[(i * 7) % #list + 1]
        table.insert(s.out, { camp = c, kind = pick_kind(c.size) })
    end
    table.insert(sieges, s)
    game.track(if raid then "horde_raid" else "horde_siege", kit.players()[1] and kit.players()[1].id)
    town.tell(t, (if raid then "A raid! " else "") .. n .. " of the dead come " .. (if raid then "from the stronghold in the " .. way(m, raid) else "out of the " .. way(m, list[1])) .. (if not t.light then ". The town has no closed ring of lit walls!" elseif #town.exposed(t) > 0 then ". What stands outside the lit walls is in danger" elseif raid then ". They will go for your walls: don't let them make a gap" else ". Behind lit walls you are safe"), 8)
    for _, q in kit.players() do
        if flat(q.pos, m) < NEAR then
            sound.to(q.id, if raid then "horn" else "zombie_groan", 0.6)
        end
    end
    return n
end

-- One more arrives: on the way from its camp, out of everybody's sight.
local function arrive(s, now)
    local o = table.remove(s.out)
    local dx, dz = s.m.x - o.camp.x, s.m.z - o.camp.z
    local far = math.sqrt(dx * dx + dz * dz)
    for share = 0.75, 0, -0.15 do
        local x, z = o.camp.x + dx * share + (game.random() - 0.5) * 14, o.camp.z + dz * share + (game.random() - 0.5) * 14
        local seen = far * (1 - share) < 24 or town.lit(x, z) or not walk.height(math.floor(x), math.floor(z))
        for _, q in kit.players() do
            seen = seen or flat(q.pos, { x = x, z = z }) < 42
        end
        for _, b in if seen then {} else s.t.builds do
            seen = seen or flat(town.middle_of(b), { x = x, z = z }) < 16
        end
        if not seen then
            local w = body(o.kind, x, z, { camp = o.camp, siege = s })
            if w then
                w.raids = o.camp.raids
                w.angle = math.atan2(z - s.m.z, x - s.m.x) + (game.random() - 0.5) * 2.2 -- (they spread around it)
            end
            return
        end
    end
    s.n -= 1
end

-- Who and what is out in the dark, looked up now and then for all of them.
local function look_out(s, now)
    s.looked = now + 1
    s.people = {}
    for _, u in s.t.units do
        local e = game.entity(u.id)
        if e and not town.lit(e.pos.x, e.pos.z) then
            table.insert(s.people, e)
        end
    end
    s.builds, s.walls = {}, {}
    for _, b in s.t.builds do -- (a wall is only worn down until its lamps are out: town.overrun)
        if b.len and b.done and s.t.light and not town.overrun(b) then
            table.insert(s.walls, b)
        end
    end
    for _, b in town.exposed(s.t) do
        if b.hp > b.max * 0.2 then
            table.insert(s.builds, b)
        end
    end
end

---------------------------------------------------------------- packs, between the camps

-- The land is cut into pieces of danger.PIECE metres. Each has a place for a pack, another one every day; whether one
-- is there follows from the threat of the land. Nothing of it is saved. Beaten, it is gone until the next day.
local packs = {} -- "cx,cz" -> false (no room there), or { x, y, z, land, size, heads, down, body, luck }
local packs_of = 0 -- the day these are from
local PIECE = danger.PIECE
local FROM, UNSEEN, GONE = 82, 44, 108 -- metres from a player: a pack is there, but never comes up nearer than this; it is let go
H.packs = packs

local function luck(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

local function pack_at(cx, cz)
    local x = math.floor((cx + 0.15 + 0.7 * luck(cx, cz, days + 3)) * PIECE) + 0.5
    local z = math.floor((cz + 0.15 + 0.7 * luck(cx, cz, days + 5)) * PIECE) + 0.5
    local here = { x = x, z = z }
    if select(2, nearest(camps, here)) < 24 or not host.free(x, z) or town.lit(x, z) then
        return false
    end
    local s = host.start()
    if s and flat(s, here) < 48 then
        return false
    end
    for _, t in town.towns do
        for _, b in t.builds do
            if flat(town.middle_of(b), here) < CLEAR then
                return false
            end
        end
    end
    local y = level(x, z)
    return if y then { x = x, y = y, z = z, land = land_of(here), down = 0, luck = luck(cx, cz, days + 7) } else false
end

local function wake(k)
    local lv = danger.LEVELS[H.level(k.land)]
    k.size = H.level(k.land) + 1 -- (which kinds: as in a camp of this size)
    k.heads = k.heads or game.random(lv.size[1], lv.size[2])
    k.body, k.at, k.on = true, { x = k.x, z = k.z }, game.time() + 8 + 10 * game.random()
    for i = 1, k.heads - k.down do
        local a = i * 2.4
        local x, z = k.x + math.cos(a) * (0.8 + 0.45 * i), k.z + math.sin(a) * (0.8 + 0.45 * i)
        if walk.height(math.floor(x), math.floor(z)) then
            body(pick_kind(k.size), x, z, { camp = k })
        end
    end
end

-- On to another place in its piece of land, all of them together.
local function wander(k, now)
    k.on = now + 14 + 16 * game.random()
    local a, r = game.random() * math.pi * 2, 6 + 10 * game.random()
    local x, z = k.x + math.cos(a) * r, k.z + math.sin(a) * r
    if not walk.height(math.floor(x), math.floor(z)) or town.lit(x, z) then
        return
    end
    k.at = { x = x, z = z }
    for _, w in all do
        if w.camp == k then
            local b = w.id * 2.4
            w.home = { x = x + math.cos(b) * 2.2, z = z + math.sin(b) * 2.2 }
        end
    end
end

local function roam()
    if packs_of ~= days then -- a new day: other packs. Those somebody is near stay until they are let go.
        packs_of = days
        for key, k in table.clone(packs) do
            if not k or not k.body then
                packs[key] = nil
            end
        end
    end
    local hour = game.time_of_day() or 12
    local more = if hour >= 20 or hour < 5 then danger.NIGHT else 1
    local fresh = 0
    for _, q in kit.players() do
        if not host.playing(q.id) or host.below(q.pos) then
            continue
        end
        local cx, cz = math.floor(q.pos.x / PIECE), math.floor(q.pos.z / PIECE)
        for dx = -2, 2 do
            for dz = -2, 2 do
                local key = (cx + dx) .. "," .. (cz + dz)
                local k = packs[key]
                if k == nil and fresh < 4 then
                    fresh += 1
                    k = pack_at(cx + dx, cz + dz)
                    packs[key] = k
                end
                if k and not k.body and (not k.heads or k.down < k.heads) and k.luck < danger.LEVELS[H.level(k.land)].packs * more then
                    local near = math.huge
                    for _, o in kit.players() do
                        near = math.min(near, flat(o.pos, k))
                    end
                    if near > UNSEEN and near < FROM and not full() then
                        wake(k)
                        return -- (one at a time)
                    end
                end
            end
        end
    end
end

local function mind(now)
    local left = {}
    for _, w in all do
        left[w.camp] = true
    end
    for _, k in packs do
        if not k or not k.body then
            continue
        end
        local d = math.huge
        for _, q in kit.players() do
            d = math.min(d, flat(q.pos, k.at))
        end
        if not left[k] then
            k.body, k.down = nil, k.heads
        elseif d > GONE then
            for _, w in table.clone(all) do
                if w.camp == k then
                    forget(w)
                    game.remove(w.id)
                end
            end
            k.body = nil
        elseif now > k.on then
            wander(k, now)
        end
    end
end

-- One of them has seen somebody: whoever is within `far` metres comes, too.
danger.call = function(pos, prey, far)
    if not on or not prey then
        return
    end
    local till = game.time() + 12
    for id, w in all do
        local e = not w.siege and game.entity(id)
        if e and flat(e.pos, pos) < far then
            w.angry, w.angry_till = prey.id, till
        end
    end
    warbands.rouse(pos, far)
end
danger.level = function(pos)
    return if on then H.level(land_of(pos)) else 1
end
danger.won = function(pos, heads)
    if on then
        local land = land_of(pos)
        fought[land] = (fought[land] or 0) + heads
        change(land, -KEPT)
    end
end

---------------------------------------------------------------- what one of them does

local function alive(q)
    return host.playing(q.id) and not health.is_dead(q.id) and not combat.hidden(q.id)
end

local function prey_of(w, e, now)
    local taunted = combat.taunted(w.id)
    local o = taunted and game.entity(taunted)
    if o then
        return o, kit.dist(o.pos, e.pos)
    end
    local best, prey
    for _, q in kit.players() do
        local d = kit.dist(q.pos, e.pos)
        local far = if w.angry == q.id and now < w.angry_till then 40 else w.how.sight
        if d < far and (not best or d < best) and (w.bad[q.id] or 0) < now and alive(q) and not town.lit(q.pos.x, q.pos.z) and (w.siege or flat(q.pos, w.camp) < w.lv.leash) then
            best, prey = d, q
        end
    end
    for _, u in if w.siege then w.siege.people else danger.troops() do -- (soldiers somebody brought along)
        local d = kit.dist(u.pos, e.pos)
        if d < w.how.sight and (not best or d < best) and game.entity(u.id) then
            best, prey = d, game.entity(u.id)
        end
    end
    return prey, best
end

local function strike(w, at, now, land)
    walk.halt(w)
    walk.face(w, at)
    w.next, w.stay = now + w.how.every, now + 0.7
    foes.blow(w.id, "attack", nil, 0.35, function(e)
        if all[w.id] == w then
            land(e)
        end
    end)
end

local function bite(w, prey, now)
    strike(w, prey.pos, now, function(e)
        local o = foes.still(e, prey.id, w.how.reach + 0.4)
        if o then
            sound.at(if w.kind == "brute" then "thump" else "zombie_bite", o.pos, 0.35)
            game.damage(prey.id, w.how.damage, w.id)
        end
    end)
end

local function spit(w, prey, now)
    strike(w, prey.pos, now, function(e)
        local o = game.entity(prey.id)
        if not o then
            return
        end
        local from = { x = e.pos.x, y = e.pos.y + 1.5, z = e.pos.z }
        local dx, dy, dz = o.pos.x - from.x, o.pos.y + 1.2 - from.y, o.pos.z - from.z
        local t = math.sqrt(dx * dx + dy * dy + dz * dz) / 15
        local id = game.shoot({ from = from, dir = { x = dx, y = dy + 0.5 * 9 * t * t, z = dz }, speed = 15, gravity = 9, life = 3, owner = w.id, radius = 0.25, damage = w.how.damage, model = "p_spit", effect = "nature_hit", sound = "" })
        if id then
            combat.hostile[id] = true
            sound.at("zombie_spit", from, 0.25)
        end
    end)
end

-- Out of the light, or it undoes them.
local function burning(w, e, now)
    w.burn = w.burn or now + 5
    if now > w.burn then
        crumble(w)
        return
    end
    if now > (w.smoke or 0) then
        w.smoke = now + 0.8
        require("flair").effect("poof", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
    end
    w.shun = nil -- (every step out of it is through it)
    local s = w.siege
    local from = if s then s.m else w.camp
    local spot = if s then dark_spot(s, math.atan2(e.pos.z - from.z, e.pos.x - from.x), 4) else { x = from.x, y = from.y, z = from.z }
    if spot then
        walk.go(w, e, spot, 1.5, w.pace * 1.5, 700)
    end
end

-- Outside a town with nobody to get at: they stand there and look in, and walk on along the walls.
local function lurk(w, e, now)
    local s = w.siege
    if not w.spot or now > w.till then
        w.angle += (game.random() - 0.5) * 0.7
        w.spot, w.till = dark_spot(s, w.angle, 7 + (w.id % 5) * 1.6), now + 9 + 14 * game.random()
    end
    if w.spot and walk.go(w, e, w.spot, 1.5, w.pace, 900) == "there" and now > (w.look or 0) then
        w.look = now + 3 + 4 * game.random()
        walk.face(w, s.m)
        if game.random() < 0.15 then
            sound.at("zombie_groan", { x = e.pos.x, y = e.pos.y + 1.5, z = e.pos.z }, 0.2)
        end
    end
end

-- To a building outside the light, and at it.
local function wreck(w, e, now)
    local s, b = w.siege, w.mark
    local list = if w.raids and s.walls[1] then s.walls else s.builds
    if not b or b.gone or not table.find(list, b) or now > w.mark_till then
        local best
        b = nil
        for _, o in list do
            local d = flat(town.middle_of(o), e.pos) + (w.id % 7) * (o.x % 5)
            if (not best or d < best) and (w.bad[o] or 0) < now then
                best, b = d, o
            end
        end
        if not b then
            return false
        end
        w.mark, w.mark_till, w.edge = b, now + 40, town.edge_of(b, e.pos, w.id % 30)
        if b.len and town.lit(w.edge.x, w.edge.z) then
            w.edge = town.edge_of(b, e.pos)
        end
        if town.lit(w.edge.x, w.edge.z) then -- (they only get at it from inside)
            w.bad[b], w.mark = now + 30, nil
            return false
        end
    end
    if flat(w.edge, e.pos) < 2.2 then
        if now >= w.next then
            strike(w, town.middle_of(b), now, function(at)
                town.gnaw(b, w.how.wreck * (if b.len then WALLS else 1), at.pos)
            end)
        else
            walk.halt(w)
        end
        return true
    end
    if walk.go(w, e, w.edge, 1.4, w.pace, 1100) == "stuck" then
        w.bad[b] = now + 20
        w.mark = nil
    end
    return true
end

local function think(w, now)
    local e = game.entity(w.id)
    if not e then
        forget(w)
        return
    end
    local ill = combat.status(w.id)
    if foes.stunned(w.id) or (ill and ill.root > now) then
        walk.halt(w)
        return
    elseif now < w.stay then
        return
    end
    if town.lit(e.pos.x, e.pos.z) then
        burning(w, e, now)
        return
    end
    w.burn, w.shun = nil, lit
    local slow = if ill and ill.slow > now then ill.by else 1
    if w.going then -- the morning: back to the camp, and gone once nobody sees it
        local seen = false
        for _, q in kit.players() do
            seen = seen or kit.dist(q.pos, e.pos) < 38
        end
        if not seen or now > w.going then
            crumble(w)
            return
        end
    end
    local prey, d = prey_of(w, e, now)
    if prey and not w.siege and d < w.how.sight and now > (w.told or 0) then -- it sees them itself: others hear it
        w.told = now + 12
        danger.call(e.pos, prey, w.lv.call)
        game.track("dead_called")
    end
    if prey then
        if d < w.how.reach + 0.2 and math.abs(prey.pos.y - e.pos.y) < 1.8 then
            if now >= w.next then
                bite(w, prey, now)
            else
                walk.halt(w)
            end
            return
        elseif w.how.range and d < w.how.range and game.can_see(w.id, prey.id) then
            if now >= w.next then
                spit(w, prey, now)
            else
                walk.halt(w)
            end
            return
        end
        -- (a way is only looked for again when they have moved a good bit; each comes from a side of its own)
        if not w.chased or flat(w.chased, prey.pos) > math.max(0.8, d * 0.25) then
            local r, a = math.min(1.1, d * 0.2), w.id * 2.4
            w.chased = { x = prey.pos.x, z = prey.pos.z }
            w.goal = { x = prey.pos.x + math.cos(a) * r, y = prey.pos.y, z = prey.pos.z + math.sin(a) * r }
            if not walk.height(math.floor(w.goal.x), math.floor(w.goal.z)) then
                w.goal.x, w.goal.z = prey.pos.x, prey.pos.z
            end
        end
        if walk.go(w, e, w.goal, w.how.reach * 0.4, w.pace * slow, 900) == "stuck" then
            w.bad[prey.id] = now + 4
        end
        if now > (w.call or 0) then
            w.call = now + 6 + 6 * game.random()
            sound.at("zombie_groan", { x = e.pos.x, y = e.pos.y + 1.5, z = e.pos.z }, 0.2)
        end
        return
    end
    w.goal, w.chased = nil, nil
    if w.going then
        walk.go(w, e, { x = w.camp.x, y = w.camp.y, z = w.camp.z }, 4, w.pace, 900)
    elseif w.siege then
        if not wreck(w, e, now) then
            lurk(w, e, now)
        end
    elseif flat(e.pos, w.home) > 5 then
        walk.go(w, e, { x = w.home.x, y = e.pos.y, z = w.home.z }, 1.5, w.pace * 0.8, 900)
    elseif now > (w.look or 0) then -- shuffles about
        w.look = now + 5 + 9 * game.random()
        local a = game.random() * math.pi * 2
        local x, z = w.home.x + math.cos(a) * 3, w.home.z + math.sin(a) * 3
        if walk.height(math.floor(x), math.floor(z)) then
            walk.go(w, e, { x = x, y = e.pos.y, z = z }, 0.8, w.pace * 0.5, 200)
        end
    end
end

---------------------------------------------------------------- every tick

local tick = 0
game.on("tick", function()
    if not on or (not next(all) and not sieges[1]) then
        return
    end
    tick += 1
    local now = game.time()
    for id, w in table.clone(all) do
        if (id + tick) % 8 == 0 then
            think(w, now)
        end
    end
    for _, s in sieges do
        if s.out[1] and now >= s.next then
            s.next = now + 0.7
            arrive(s, now)
        end
        if now >= s.looked then
            look_out(s, now)
        end
    end
end)

game.every(20, function()
    for _, q in if on then kit.players() else {} do
        if host.playing(q.id) then
            meet(q)
        end
    end
end)

game.every(0.5, function()
    if not on then
        return
    end
    local now = game.time()
    roam()
    mind(now)
    for i = #sieges, 1, -1 do
        local s = sieges[i]
        local seen, left = false, #s.out
        for _, q in kit.players() do
            seen = seen or flat(q.pos, s.m) < NEAR + 50
        end
        if not seen or not s.t.builds[1] then -- everybody left: the rest of the night is worked out
            for _, w in table.clone(all) do
                if w.siege == s then
                    left += 1
                    forget(w)
                    game.remove(w.id)
                end
            end
            table.remove(sieges, i)
            if s.t.builds[1] and left > 0 then
                town.dead_unseen(s.t, left)
            end
        end
    end
    for _, c in table.clone(camps) do
        local d = math.huge
        for _, q in kit.players() do
            if host.playing(q.id) then
                d = math.min(d, flat(q.pos, c))
            end
        end
        if not c.body and d < AWAKE then
            open(c)
        elseif c.body and d > ASLEEP then
            close(c)
        end
        if c.body then
            fill(c, now, d)
        end
    end
end)

-- Dusk: a raid from a stronghold is seen coming.
function H.dusk()
    for _, t in town.towns do
        if not t.loading and H.raiding(t) then
            town.tell(t, "Drums from the stronghold of the dead: they raid your walls tonight" .. (if t.light then "" else ", and the ring of lit walls has a gap"), 9)
            for _, q in kit.players() do
                if flat(q.pos, town.middle_of(t.builds[1])) < NEAR then
                    sound.to(q.id, "horn", 0.35)
                end
            end
        end
    end
end

-- Night falls: every town that has something to lose is visited.
function H.nightfall()
    if not on then
        return
    end
    for _, t in town.towns do
        if not t.loading and t.builds[1] and t.builds[1].done and t.age >= AGE then
            local n = if t.raid then 0 else H.strength(t) -- (never the void and the dead in one night)
            local near = false
            for _, q in kit.players() do
                near = near or flat(q.pos, town.middle_of(t.builds[1])) < NEAR
            end
            if n > 0 and near then
                H.siege(t, n)
            elseif n > 0 then
                local r = town.dead_unseen(t, n)
                if not r.shut then
                    town.tell(t, "Word from the " .. string.lower(town.title(t)) .. ": " .. town.dead_news(r), 9)
                end
            end
        end
    end
end

-- Dawn: those around the towns go home, and the camps have grown.
function H.dawn()
    if not on then
        return
    end
    local now = game.time()
    for _, s in table.clone(sieges) do
        town.tell(s.t, "The dead go back to their camps" .. (if s.fell > 0 then ": " .. s.fell .. " of " .. s.n .. " fell" else ""), 6)
    end
    table.clear(sieges)
    for _, w in all do
        if w.siege then
            w.going = now + 25
        end
    end
    H.day()
end

---------------------------------------------------------------- struck, and beaten

-- Whoever comes back to where they left the world may stand among the dead: these do not notice them
-- until they have done something (a few steps, a blow), and ARRIVED seconds at most.
local ARRIVED, STEPS, HEAD_START = 60, 3, 10
local arrived = {}
function H.arrived(p)
    local e = game.entity(p)
    if e then
        arrived[p] = { x = e.pos.x, z = e.pos.z }
        combat.buff(p, "arrived", ARRIVED, { dark = true, on_end = function()
            arrived[p] = nil
        end })
        if on and H.level(land_of(e.pos)) > 2 and not town.lit(e.pos.x, e.pos.z) and not host.below(e.pos) then
            kit.message(p, "The dead have not noticed you yet.", 6)
        end
    end
end
game.every(0.25, function()
    for p, at in table.clone(arrived) do
        local e = game.entity(p)
        if not e then
            arrived[p] = nil
        elseif not at.off and flat(e.pos, at) > STEPS then
            at.off = true
            local b = combat.of(p).buffs.arrived
            if b then
                b.ends = math.min(b.ends, game.time() + HEAD_START)
            end
        end
    end
end)

kit.on("damage", function(id, _, by)
    if by and arrived[by] and by ~= id then
        combat.unbuff(by, "arrived")
    end
    local w = all[id]
    if w then
        walk.halt(w) -- it may be thrown: where it lands the way is found anew
        w.stay = math.max(w.stay, game.time() + 0.25)
        if by and kit.is_player(by) then
            w.angry, w.angry_till = by, game.time() + 8
            w.bad[by] = nil
        end
    end
end)

local lying = 0
kit.on("death", function(id, by)
    local c = nests[id]
    if c then
        local e = game.entity(id)
        nests[id] = nil
        game.effect("nature_burst", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
        sound.at("nest_burst", e.pos, 0.4)
        if c.body then
            c.body.nests -= 1
            if c.body.nests <= 0 then
                fallen(c, by)
            end
        end
        return
    end
    local w = all[id]
    if not w then
        return
    end
    forget(w)
    if w.siege then
        w.siege.fell += 1
    end
    if by then -- (soldiers and towers fight for the land too)
        fought[w.camp.land] = (fought[w.camp.land] or 0) + 1
    end
    w.camp.down = math.min(w.camp.heads or HEADS[w.camp.size], (w.camp.down or 0) + 1)
    local e = game.entity(id)
    sound.at("zombie_die", e.pos, 0.2)
    if lying < 16 then
        local left = game.spawn({ kind = "corpse", pos = e.pos, yaw = e.yaw, rig = e.rig, scale = e.scale })
        if left then
            lying += 1
            pcall(game.play, left, "die")
            game.after(2.6, function()
                lying -= 1
                if game.entity(left) then
                    game.effect("dust", { x = e.pos.x, y = e.pos.y + 0.3, z = e.pos.z }, { x = 0, y = 1, z = 0 }, "dirt")
                    game.remove(left)
                end
            end)
        end
    end
    if by and kit.is_player(by) then
        game.track("zombie_fell", by)
        host.fell(by, w.kind, e.pos, w.how.xp)
    end
end)

---------------------------------------------------------------- told and drawn

-- The nearest camp within `far` metres: { x, z, size }, or nil.
function H.near(pos, far)
    local c, d = nearest(camps, pos)
    return if c and d < far then c else nil
end


-- For the developer menu.
function H.put(pos, size)
    on = true
    return found(pos, size)
end

---------------------------------------------------------------- saving

local num = function(n, w)
    return string.format("%0" .. w .. "d", n)
end

local function text()
    local levels = {}
    for _, land in H.LANDS do
        table.insert(levels, land .. "=" .. H.threat(land) .. "/" .. (rest[land] or 0) .. "/" .. (fought[land] or 0))
    end
    local out = { table.concat(levels, ",") }
    for _, c in camps do
        table.insert(out, num(math.floor(c.x) + 100000, 6) .. num(math.floor(c.z) + 100000, 6) .. c.size)
    end
    return table.concat(out, ";")
end

-- Everybody in the world has it in their save, as they have the day.
function H.text()
    return if on then text() else nil
end

-- The first player comes into a world. calm: a peaceful one has no camps. saved: what their save says.
function H.enter(key, calm, saved)
    H.clear()
    world, on = key, not calm
    local k = kept[key]
    kept[key] = nil
    if not on then
        return
    end
    local parts = string.split(if k then k.text else saved or "", ";")
    for land, v, days, n in string.gmatch(parts[1], "(%a+)=(%d+)/(%d+)/(%d+)") do
        H.set_threat(land, tonumber(v))
        rest[land] = if days ~= "0" then tonumber(days) else nil
        fought[land] = tonumber(n)
    end
    if parts[1] == "" then -- a new world: no camp on the first day
        for _, land in H.LANDS do
            rest[land] = 1
        end
    end
    for i = 2, #parts do
        local x, z, size = string.match(parts[i], "^(%d%d%d%d%d%d)(%d%d%d%d%d%d)(%d)$")
        if x then
            x, z = tonumber(x) - 99999.5, tonumber(z) - 99999.5
            found({ x = x, y = nodes.ground(x, z) or 0, z = z }, math.clamp(tonumber(size), 1, H.BIGGEST))
        end
    end
    H.while_away(if k then game.time() - k.at else 0)
end

-- The days the world was closed: the camps grew, and came to the towns at night.
function H.while_away(seconds)
    local days = seconds // host.day_seconds
    if days < 1 then
        return
    end
    for i = 1, math.min(days, 8) do
        H.day(true)
        if i <= AWAY then
            for _, t in town.towns do
                local n = if not t.loading and t.builds[1] and t.builds[1].done and t.age >= AGE then H.strength(t) else 0
                if n > 0 then
                    local news = town.dead_news(town.dead_unseen(t, n))
                    if i == math.min(days, AWAY) then -- (one line, not one for each night)
                        game.after(12, function()
                            if town.towns[t.name] == t then
                                town.tell(t, town.title(t) .. ": " .. news, 9)
                            end
                        end)
                    end
                end
            end
        end
    end
end

-- The world is closed: main.luau takes the bodies away.
function H.clear()
    if on and world then
        kept[world] = { text = text(), at = game.time() }
    end
    on, world = false, nil
    table.clear(threat)
    table.clear(rest)
    table.clear(fought)
    for _, w in all do
        walk.halt(w)
    end
    table.clear(all)
    table.clear(nests)
    table.clear(camps)
    table.clear(packs)
    table.clear(sieges)
end

return H
