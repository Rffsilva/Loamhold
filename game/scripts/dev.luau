-- The developer menu (F3, or from the pause menu): try anything at once,
-- without collecting it first. Nothing here is kept between starts.
-- world: none
--
-- Every button of assets/ui/dev.glass is one entry of a list made here; its id
-- is "list_number", so what a click does stands next to what the button says.

local lands = require("lands")
local on_server = require("on_server")
local sound = require("sound")
local kit = require("kit/core")
local dungeon = require("dungeon")
local health = require("kit/health")
local items = require("items")
local bag = require("bag")
local land = require("land")
local classes = require("classes")
local combat = require("combat")
local spells = require("spells")
local suits = require("suits")
local town = require("town")
local raid = require("raid")
local siege = require("siege")
local trains = require("trains")
local events = require("events")
local next_event = 0
local bosses = require("bosses")
local trees = require("trees")
local city = require("city")
local zombies = require("zombies")
local void = require("void")
local warbands = require("warbands")
local pets = require("pets")
local horde = require("horde")
local merchants = require("merchants")
local stamina = require("stamina")

local M = {}

M.ON = true -- false: the game has no developer menu at all

local I, B = items.I, items.B
local DAY = 14 -- minutes in a day, as in main
local FLY = 22 -- metres a second
local EACH = 48 -- items on one page of a group

local host = {}
local mine = {} -- player -> what they have switched on

local function of(p)
    local d = mine[p]
    if not d then
        d = { page = "player", group = 1, at = 1, speed = 1, many = 1, share = 100, note = "" }
        mine[p] = d
    end
    return d
end

---------------------------------------------------------------- who, and what the others ask

-- Only whoever started the game; friends who came in may not.
function M.allowed(p)
    if not M.ON or on_server then
        return false
    end
    local first = p
    for _, q in game.players() do
        first = math.min(first, q)
    end
    return first == p
end

function M.is_open(p)
    return host.st ~= nil and host.st(p).menu == "dev"
end

local function on(p, key)
    return mine[p] ~= nil and mine[p][key] == true
end

function M.god(p)
    return on(p, "god") or (mine[p] ~= nil and M.is_open(p) and #game.players() == 1)
end

function M.free(p) -- crafting costs nothing
    return on(p, "free")
end

function M.quick(p) -- blocks break at a touch
    return on(p, "quick")
end

health.filter(function(id, amount)
    return if mine[id] and M.god(id) then 0 else amount
end)

---------------------------------------------------------------- small help

local function note(p, text)
    of(p).note = text
end

local function data(p, key)
    return (host.data or game.data)(p, key)
end

local function set_data(p, key, value)
    (host.set_data or game.set_data)(p, key, value)
end

local function big(word)
    return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
end

-- A building of a town, done at once, on the nearest place there is for it.
local function put_up(t, kind)
    t.age = #town.AGES
    for _, res in town.KINDS do
        t.stock[res] = math.max(t.stock[res], 1400)
    end
    local m = town.middle_of(t.builds[1])
    for r = 12, 48, 4 do
        for a = 0, 11 do
            local x, z = m.x + math.cos(a * math.pi / 6) * r, m.z + math.sin(a * math.pi / 6) * r
            local y = host.ground(x, z)
            local b = y and town.build(t, kind, { x = x, y = y, z = z })
            if b then
                b.prog = 1
                return b
            end
        end
        if game.time_left() < 15 then
            return nil
        end
    end
    return nil
end

-- A closed ring of finished walls round the town, `r` metres from its middle, with a gate in the
-- south: a piece at a time. done(why): why is nil when all went well.
local function ring(t, r, done)
    t.age = math.max(t.age, 2)
    for _, res in town.KINDS do
        t.stock[res] = math.max(t.stock[res], 2000)
    end
    local m, first, k = town.middle_of(t.builds[1]), #t.builds + 1, 0
    local x0, z0, x1, z1 = m.x - r, m.z - r, m.x + r, m.z + r
    local sides = { { x0, z0, x1, z0 }, { x1, z0 + 1, x1, z1 }, { x1 - 1, z1, x0, z1 }, { x0, z1 - 1, x0, z0 + 1 } }
    local function go()
        k += 1
        local q = sides[k]
        if q then
            local why = select(2, town.wall(t, { x = q[1], z = q[2] }, { x = q[3], z = q[4] }))
            if why then
                return done(why)
            end
        elseif k == 5 then
            town.gate(t, { x = m.x, y = m.y, z = z1 })
        else
            local b = t.builds[first]
            if not b then
                return done(nil)
            elseif not b.done then
                town.finish(t, b)
            end
            first += 1
        end
        game.after(0.05, go)
    end
    go()
end

-- A second town in the nearest other land, a station in both and a line between them: a little at a time.
-- Returns why not.
local LANDS = { plains = true, forest = true, mountains = true, desert = true, tundra = true, volcano = true }
local function new_line(p)
    local t = town.of(p)
    if not t or not t.builds[1] then
        return "You have no town yet: place a Town center first."
    elseif #town.own(p) > 1 then
        return "You have a second town already."
    end
    local m, here = town.middle_of(t.builds[1]), town.land(t)
    local function say(text)
        if game.entity(p) then
            host.hint(p, text, 6)
        end
    end
    local function lay(o)
        o.builds[1].prog = 1
        game.after(4, function()
            put_up(t, "station")
        end)
        game.after(5, function()
            local b = put_up(o, "station")
            if b and not b.done then -- (nobody is there to see it built)
                town.finish(o, b)
            end
        end)
        game.after(10, function()
            for _, x in { { t, o }, { o, t } } do -- (room for what the train brings)
                x[1].stock[town.own_treat(x[2])] = 0
            end
            local function line(tries)
                if not trains.metres(t, o) and tries > 0 then -- (far away things get done more slowly)
                    game.after(2, function()
                        line(tries - 1)
                    end)
                    return
                end
                local far = trains.metres(t, o) or 0
                for res, n in trains.COST do
                    t.stock[res] = math.max(t.stock[res], math.ceil(n * far * 1.5))
                end
                local why = trains.connect(p, t, o)
                if why then
                    say(why)
                end
            end
            line(30)
        end)
    end
    local function look(i)
        for k = i, i + 71 do
            local r, a = 100 + k // 24 * 60, k % 24 * math.pi / 12
            local x, z = math.floor(m.x + math.cos(a) * r), math.floor(m.z + math.sin(a) * r)
            local b = lands.exact(x, z)
            local y = b ~= here and LANDS[b] and host.ground(x, z)
            if y and y >= 3 and not lands.wet(x, z, y) and not town.found(p, { x = x, y = y, z = z }) then
                for _, o in town.own(p) do
                    if o ~= t then
                        lay(o)
                    end
                end
                return
            end
        end
        if i > 6000 then
            say("No fair place for a second town near this one")
        else
            game.after(0.05, function()
                look(i + 72)
            end)
        end
    end
    look(0)
    return nil
end

-- As much of a thing as asked, a stack at a time. False: the bag is full.
local function give(p, id, n)
    local s = host.st(p)
    while n > 0 do
        local k = math.min(n, I[id].max)
        local copy = {}
        for i, one in s.inv do
            copy[i] = table.clone(one)
        end
        if bag.put(copy, 1, 36, { id = id, n = 1 }) then
            return false
        end
        host.give(p, id, k)
        n -= k
    end
    return true
end

local function give_all(p, list, name)
    for _, one in list do
        if I[one[1]] and not give(p, one[1], one[2]) then
            note(p, "The bag is full: not everything fitted.")
            return
        end
    end
    note(p, name .. " in the bag.")
end

---------------------------------------------------------------- going somewhere

-- A dry place with room to stand, as near to x, z as there is one.
local function landing(x, z)
    local wet
    for r = 0, 12 do
        for a = 0, if r == 0 then 0 else 7 do
            local cx = math.floor(x + math.cos(a * math.pi / 4) * r * 2) + 0.5
            local cz = math.floor(z + math.sin(a * math.pi / 4) * r * 2) + 0.5
            local y = host.ground(cx, cz)
            if y then
                local at = { x = cx, y = y + 0.1, z = cz }
                local under = game.voxel({ x = cx, y = y - 0.3, z = cz })
                if under and combat.room(at) then
                    if under ~= "water" and game.voxel({ x = cx, y = y + 0.4, z = cz }) ~= "water" then
                        return at
                    end
                    wet = wet or at
                end
            end
        end
    end
    return wet
end

local function go(p, to, name, exact)
    local e = game.entity(p)
    if not to or not e then
        note(p, name .. " is not there yet.")
        return
    end
    local at = if exact and combat.room(to) then to else landing(to.x, to.z)
    if not at then
        note(p, "There is no safe ground at " .. name .. ".")
        return
    end
    of(p).back = { x = e.pos.x, y = e.pos.y + 0.05, z = e.pos.z }
    suits.let_go(p)
    combat.soften(p, 4)
    game.move(p, at)
    local s = host.st(p)
    s.last_y, s.fallen = nil, nil
    host.close(p)
    host.hint(p, name .. ".", 3)
end

-- The nearest land of one kind: rings around the player, a little each tick.
local function find_biome(p, name)
    local e = game.entity(p)
    if not e then
        return
    end
    local d = of(p)
    d.search = (d.search or 0) + 1
    local turn, from = d.search, e.pos
    note(p, "Looking for " .. name .. "...")
    local job = coroutine.create(function()
        local function rest()
            if game.time_left() < 38 then
                coroutine.yield()
            end
        end
        return lands.nearest(name, from.x, from.z, rest)
    end)
    local function look()
        if mine[p] ~= d or d.search ~= turn then
            return
        end
        local ok, x, z = coroutine.resume(job)
        if ok and coroutine.status(job) ~= "dead" then
            game.after(0, look)
        elseif ok and x then
            -- a little into it, where it is dry
            local dx, dz = x - from.x, z - from.z
            local l = math.max(1, math.sqrt(dx * dx + dz * dz))
            for k = 0, 40 do
                local px, pz = x + dx / l * k * 25, z + dz / l * k * 25
                local y = game.ground(px, pz)
                if y and y > 0.5 and lands.exact(px, pz) == name and not lands.wet(px, pz) and not city.at(px, pz, 12) then
                    go(p, { x = px, y = y, z = pz }, big(name))
                    return
                end
            end
            note(p, "No dry place in the " .. name .. " there.")
            M.show(p)
        else
            note(p, "No " .. name .. " within 25 km.")
            M.show(p)
        end
    end
    look()
end

---------------------------------------------------------------- creatures

-- n places on the ground in front of a player.
local function in_front(p, n, away)
    local e = game.entity(p)
    local aim = game.aim(p) or { x = 1, y = 0, z = 0 }
    local f = combat.flat(aim)
    local list = {}
    for i = 1, n do
        local side = (i - (n + 1) / 2) * 1.8
        local far = (away or 5.5) + (if away then 0 elseif n == 1 then 1.8 else 3 * game.random()) -- one alone always at the same spot, more not all in one another
        local x, z = e.pos.x + f.x * far - f.z * side, e.pos.z + f.z * far + f.x * side
        local y = host.ground(x, z)
        if not y or math.abs(y - e.pos.y) > 6 then
            -- under a roof or below ground: the floor there, else beside the player
            local hit = game.raycast({ x = x, y = e.pos.y + 1.5, z = z }, { x = 0, y = -1, z = 0 }, 12)
            y = hit and hit.point.y
        end
        local at = { x = x, y = (y or e.pos.y) + 0.05, z = z }
        if not combat.room(at) then
            at = { x = e.pos.x + f.x * 2, y = e.pos.y + 0.1, z = e.pos.z + f.z * 2 }
        end
        table.insert(list, at)
    end
    return list
end

-- A step or two before them: for one animal, within reach.
local function close_by(p)
    local e = game.entity(p)
    local f = combat.flat(game.aim(p) or { x = 1, y = 0, z = 0 })
    local x, z = e.pos.x + f.x * 2.8, e.pos.z + f.z * 2.8
    local y = host.ground(x, z)
    return { x = x, y = if y and math.abs(y - e.pos.y) < 2 then y else e.pos.y, z = z }
end

-- One of the dead. In a dead city it is one of the crowd; elsewhere it walks as the night's creatures do.
local function spawn_zombie(kind, at)
    local c = city.at(at.x, at.z)
    if c and c.ready and zombies.put and zombies.put(c, kind, at) then
        return
    end
    local k = zombies.KINDS[kind]
    game.spawn({
        kind = "zombie", name = k.name, pos = at, rig = k.rig or city.LIST[1].zombie, scale = k.scale, script = "kit/enemy",
        props = { damage = k.damage, max_hp = k.hp, sight = 30, needs_sight = false, hit_every = k.every, reach = k.reach or 1.5, points = 0, stomp = false, run = k.speed > 3 },
    })
end

local FOES = { "gloomling", "rattler", "puffcap", "warden", "zombie" }

local function remove_foes(p)
    local n = 0
    for _, d in bosses.LIST do
        if bosses.fights[d.id] and bosses.stop then
            bosses.stop(d.id)
            n += 1
        end
    end
    for _, kind in FOES do
        for _, id in game.entities(kind) do
            if not zombies.all[id] then
                game.remove(id)
                n += 1
            end
        end
    end
    for _, g in table.clone(void.gates) do
        void.shut(g, "gone")
        n += 1
    end
    -- the dead of a city are counted by it, so they fall instead
    for id in table.clone(zombies.all) do
        game.damage(id, 99999)
        n += 1
    end
    note(p, n .. (if n == 1 then " creature" else " creatures") .. " gone.")
end

local still = false
game.every(0.5, function()
    if not still then
        return
    end
    local till = game.time() + 1
    for _, kind in { "gloomling", "rattler", "puffcap", "warden", "zombie", "animal", "boss" } do
        for _, id in game.entities(kind) do
            if combat.FOES[kind] then
                combat.slow(id, 0, 1) -- so that there is a state to change
                local ill = combat.status(id)
                if ill then
                    ill.stun = math.max(ill.stun, till)
                end
            end
            game.set_prop(id, "busy_until", till)
            game.stop(id)
            pcall(game.movement_effect, id, "dev_still", { stun = true }, 1)
        end
    end
end)

-- A boss by itself: nobody else has to be beaten first.
local function wake(p, d)
    local lair = bosses.lair(d.id)
    if not lair then
        note(p, d.name .. " has no lair here.")
        return
    end
    for _, other in bosses.LIST do
        if bosses.fights[other.id] and bosses.stop then
            bosses.stop(other.id)
        end
    end
    local share = of(p).share
    go(p, { x = lair.pos.x, y = lair.pos.y + 0.1, z = lair.pos.z - 8 }, d.name, true)
    game.after(0.3, function()
        if not game.entity(p) then
            return
        end
        bosses.summon(p, d.id, true)
        local f = bosses.fights[d.id]
        if f and f.boss then
            game.set_prop(f.boss, "hp", f.full * share / 100)
        end
    end)
end

---------------------------------------------------------------- the lists of buttons

-- name, on (picked out), run(p, right, shift); slots have icon and tip instead of a name
local function switch(key, name, about, after)
    return function(p)
        local d = of(p)
        return {
            name = name, on = d[key] == true, about = about,
            run = function()
                d[key] = not d[key]
                note(p, name .. (if d[key] then ": on." else ": off."))
                if after then
                    after(p, d)
                end
            end,
        }
    end
end

local function fly(p, d)
    if d.fly then
        if suits.of(p) then
            host.wear_suit(p, nil)
        end
        game.set_motion(p, { mode = "fly", speed = FLY * d.speed })
    else
        combat.soften(p, 6)
        game.set_motion(p, nil)
    end
end

local SWITCHES = {
    switch("god", "Cannot be hurt", "No blow, fall or drowning"),
    switch("fed", "No hunger", "Food, breath and stamina stay full"),
    switch("fly", "Fly", "Look and walk; Space climbs", fly),
    switch("free", "Free crafting", "Any recipe, for nothing"),
    switch("quick", "Mine at once", "One touch, and it drops"),
    switch("cool", "No cooldowns", "Skills and suits, always ready"),
}

local function clear_bag(p)
    local d = of(p)
    if (d.sure or 0) < game.time() then
        d.sure = game.time() + 4
        note(p, "Click again to empty the bag, armour too.")
        return
    end
    d.sure = nil
    local s = host.st(p)
    for i = 1, 41 do
        s.inv[i] = nil
    end
    s.dirty = true
    host.refresh(p)
    note(p, "The bag is empty.")
end

local BLOCKS = { "planks", "log", "stone", "stone_brick", "brick", "glass", "wool", "dirt", "sand", "slab", "stairs", "door", "lantern", "snow", "leaves" }
local KITS = {
    { "Starter tools", { { "stone_pick", 1 }, { "stone_axe", 1 }, { "stone_shovel", 1 }, { "stone_sword", 1 }, { "workbench", 1 }, { "kiln", 1 }, { "coal", 16 }, { "bread", 8 }, { "lantern", 16 } } },
    { "Iron", { { "iron_pick", 1 }, { "iron_axe", 1 }, { "iron_shovel", 1 }, { "iron_sword", 1 }, { "iron_helmet", 1 }, { "iron_plate", 1 }, { "iron_legs", 1 }, { "iron_boots", 1 }, { "bow", 1 }, { "arrow", 64 }, { "cooked_meat", 16 } } },
    { "Starstone", { { "star_pick", 1 }, { "star_axe", 1 }, { "star_shovel", 1 }, { "star_sword", 1 }, { "star_helmet", 1 }, { "star_plate", 1 }, { "star_legs", 1 }, { "star_boots", 1 }, { "tonic", 16 }, { "maul", 1 }, { "breach_charge", 16 } } },
    { "Builder's blocks", {} },
    { "Town supplies", { { "town_center", 1 }, { "log", 64 }, { "stone", 64 }, { "gold", 64 }, { "gold_bar", 16 }, { "bread", 64 } } },
    { "Class weapons", {} },
    { "Boss trophies", {} },
    { "Stations and materials", { { "workbench", 1 }, { "forge", 1 }, { "loom", 1 }, { "kiln", 1 }, { "coal", 64 }, { "planks", 64 }, { "copper", 32 }, { "ingot", 32 }, { "carbon", 32 }, { "crystal", 32 }, { "cloth", 32 }, { "steel", 16 }, { "hide", 32 }, { "bone", 32 }, { "tar", 16 }, { "amber", 16 }, { "obsidian", 16 }, { "ice_crystal", 16 }, { "flax", 16 } } },
    { "Cloth, leather and metal armour", {} },
    { "Worn things of the lands", { { "grapple", 1 }, { "belt_lantern", 1 }, { "parachute", 1 }, { "silver_necklace", 1 }, { "sand_veil", 1 }, { "smoke_pot", 1 }, { "fire_scarf", 1 } } },
    { "Goods of the plains", { { "marble", 64 }, { "marble_statue", 4 }, { "concrete", 64 }, { "olives", 16 }, { "olive_sapling", 8 }, { "olive_oil", 8 }, { "oil_lamp", 8 } } },
    { "Goods of the forest", { { "amber_lamp", 16 }, { "rope", 32 }, { "vervain_seeds", 8 }, { "healing_draught", 4 }, { "vervain", 16 }, { "amber", 16 } } },
    { "Clothes of the lands", { { "o_roman", 1 }, { "o_celtic", 1 }, { "o_inca", 1 }, { "o_egyptian", 1 }, { "o_norse", 1 }, { "o_chinese", 1 } } },
    { "Goods of the mountains", { { "silver", 16 }, { "qompi", 16 }, { "nuts", 16 }, { "obsidian", 32 } } },
    { "Goods of the desert", { { "salt", 16 }, { "papyrus", 32 }, { "papyrus_map", 4 }, { "sugar_cane", 16 } } },
    { "Goods of the snowfields", { { "barley", 16 }, { "hearth", 4 }, { "sailcloth", 32 }, { "boat", 1 }, { "peat", 32 }, { "beer", 4 } } },
}
for _, set in { "linen", "weave", "hide", "bonehide", "iron", "star" } do
    for _, part in { "helmet", "plate", "legs", "boots" } do
        table.insert(KITS[9][2], { set .. "_" .. part, 1 })
    end
end
for _, id in BLOCKS do
    table.insert(KITS[4][2], { id, 64 })
end
-- Every class weapon: the first of each class, then the better ones (play tests click by number).
local ARMS = {}
for step = 1, 6 do
    for _, c in classes.LIST do
        local id = classes.tiers(c.id)[step]
        if id then
            table.insert(ARMS, { c = c, id = id })
            table.insert(KITS[6][2], { id, 1 })
        end
    end
end
local TROPHY = {}
for _, d in bosses.LIST do
    TROPHY[d.trophy] = true
    table.insert(KITS[7][2], { d.trophy, 1 })
end

local GROUPS = { { "Blocks" }, { "Things" }, { "Food" }, { "Tools" }, { "Armour" }, { "Class weapons" }, { "Trophies" } }
for _, g in GROUPS do
    g.list = {}
end
for _, id in items.ORDER do
    local t = I[id]
    local k = if TROPHY[id] then 7 elseif t.class then 6 elseif t.part then 5 elseif t.tool or t.uses or t.explores then 4 elseif t.food then 3 elseif B[id] then 1 else 2
    table.insert(GROUPS[k].list, id)
end

local function marks(name, ids)
    return function(p)
        local list = {}
        for _, one in ids() do
            local done = data(p, one.key) and true or false
            table.insert(list, {
                name = one.name, on = done,
                run = function()
                    set_data(p, one.key, if done then nil else true)
                    if one.fresh and done then
                        one.fresh()
                    end
                    note(p, one.name .. (if done then ": undone, as new." else ": beaten."))
                end,
            })
        end
        table.insert(list, { name = "All beaten", run = function()
            for _, one in ids() do
                set_data(p, one.key, true)
            end
            note(p, "All " .. name .. " beaten.")
        end })
        table.insert(list, { name = "All as new", run = function()
            for _, one in ids() do
                set_data(p, one.key, nil)
                if one.fresh then
                    one.fresh()
                end
            end
            note(p, "All " .. name .. " as new.")
        end })
        return list
    end
end

local function ruin_marks()
    local list = {}
    for i, r in host.ruins() do
        table.insert(list, { key = r.key, name = "Ruin " .. i, fresh = function()
            r.woken = nil
        end })
    end
    return list
end

local function boss_marks()
    local list = {}
    for _, d in bosses.LIST do
        table.insert(list, { key = "won_" .. d.id, name = d.name })
    end
    return list
end

local function city_marks()
    local list = {}
    for _, c in city.LIST do
        table.insert(list, { key = "city_" .. c.id, name = c.name, fresh = function()
            c.free = nil
            for _, n in c.nests or {} do
                n.dead = nil
            end
        end })
    end
    return list
end

-- The day's pace is the world's, not one player's.
local pace = 1
local function hour(name, h)
    return { name = name, run = function(p)
        game.set_time_of_day(h, if pace == 0 then nil else DAY / pace)
        note(p, name .. ".")
    end }
end

local function set_pace(p, k, name)
    pace = k
    game.set_time_of_day(game.time_of_day() or 12, if k == 0 then nil else DAY / k)
    note(p, name .. ".")
end

-- Three lines at the left of the hud (dev_info_1 to 3 in hud.glass).
local function show_info(p, text)
    local lines = string.split(text or "", "\n")
    for i = 1, 3 do
        game.ui_set(p, "dev_info_" .. i, if text then lines[i] else nil)
    end
end

local LISTS = {
    sw = function(p)
        local list = {}
        for _, make in SWITCHES do
            table.insert(list, make(p))
        end
        return list
    end,
    sp = function(p)
        local d, list = of(p), {}
        for _, k in { 1, 2, 4 } do
            table.insert(list, { name = "Speed x" .. k, on = d.speed == k, run = function()
                d.speed = k
                game.end_movement_effect(p, "dev_speed")
                if k > 1 then
                    game.movement_effect(p, "dev_speed", { speed = k })
                end
                if d.fly then
                    fly(p, d)
                end
                note(p, "Speed x" .. k .. ".")
            end })
        end
        return list
    end,
    act = function(p)
        return {
            { name = "Heal", run = function()
                health.heal(p, 1000)
                combat.on_heal(p)
                note(p, "Full health.")
            end },
            { name = "Full food", run = function()
                host.st(p).food, host.st(p).air = 100, 100
                note(p, "Not hungry.")
            end },
            { name = "+1 tree point", run = function()
                for _, tree in trees.LIST do
                    trees.give(p, tree.id, 1)
                end
                note(p, "A point for every tree (T).")
            end },
            { name = "All suits, lairs", run = function()
                trees.open_all()
                note(p, "Every suit is yours and every altar answers.")
            end },
            { name = "Fall here", run = function()
                host.close(p)
                health.kill(p)
            end },
            { name = "Next achievement", run = function()
                local name = trees.finish_next(p)
                note(p, if name then "Done: " .. name else "This tree has none left.")
            end },
        }
    end,
    bag = function(p)
        return { { name = if (of(p).sure or 0) > game.time() then "Really empty it?" else "Empty the bag", run = clear_bag } }
    end,

    gr = function(p)
        local d, list = of(p), {}
        for i, g in GROUPS do
            table.insert(list, { name = g[1], on = d.group == i, run = function()
                d.group, d.at = i, 1
            end })
        end
        return list
    end,
    kit = function()
        local list = {}
        for _, k in KITS do
            table.insert(list, { name = k[1], run = function(p)
                give_all(p, k[2], k[1])
                local t = town.of(p)
                if k[1] == "Town supplies" and t then
                    for res in t.stock do
                        t.stock[res] += 2000
                    end
                    t.dirty = true
                    note(p, "In the bag, and 2000 of everything in the town's stores.")
                end
            end })
        end
        return list
    end,

    pl = function()
        return {
            { name = "Home", run = function(p)
                go(p, kit.vec(game.prop(p, "checkpoint")) or kit.vec(game.prop(p, "spawn_pos")), "Home", true)
            end },
            { name = "Hall of Oaths", run = function(p)
                local h = host.hall()
                go(p, h and { x = h.pos.x + 2, y = h.pos.y + 0.1, z = h.pos.z + 3 }, "The Hall of Oaths", true)
            end },
            { name = "Your town", run = function(p)
                local t = town.of(p)
                if t and t.builds[1] then
                    go(p, town.door_of(t.builds[1], 3), "Your town")
                else
                    note(p, "You have no town yet: place a Town center first.")
                end
            end },
            { name = "Last place", run = function(p)
                if of(p).back then
                    go(p, of(p).back, "Back again", true)
                else
                    note(p, "You have not gone anywhere yet.")
                end
            end },
            { name = "Great door", run = function(p)
                local D = dungeon.near(game.entity(p).pos)
                local s = D and D.sites[1]
                go(p, s and { x = s.x, y = s.y + 0.1, z = s.z + 24 }, "The way into the deep")
            end },
            { name = "The last chest", run = function(p)
                local D = dungeon.near(game.entity(p).pos)
                local at = D and D.ready and dungeon.hoard(D)
                if at then
                    go(p, { x = at.x + 2.2, y = at.y + 0.1, z = at.z }, "The last chest", true)
                else
                    note(p, "Go to the great door first: the deep is dug when somebody comes near.")
                end
            end },
            { name = "Light the braziers", run = function(p)
                local D = dungeon.at(game.entity(p).pos)
                if D and D.ready then
                    dungeon.light(D, p)
                else
                    note(p, "Only down in the deep.")
                end
            end },
            { name = "The deep: a week on", run = function(p)
                dungeon.skip()
                note(p, "A week is over: the deep falls in and is new.")
            end },
            { name = "The Bull Gate", run = function(p)
                local D = dungeon.near(game.entity(p).pos, "volcano")
                if D then
                    go(p, dungeon.above(D), "The way into the fire caves", true)
                else
                    note(p, "No way into the fire caves has been found yet: go closer to the volcano.")
                end
            end },
        }
    end,
    ru = function()
        local list = {}
        for i, r in host.ruins() do
            table.insert(list, { name = "Ruin " .. i, run = function(p)
                go(p, { x = r.pos.x, y = r.pos.y, z = r.pos.z + 9 }, "Ruin " .. i)
            end })
        end
        return list
    end,
    la = function()
        local list = {}
        for _, d in bosses.LIST do
            table.insert(list, { name = d.name, run = function(p)
                local lair = bosses.lair(d.id)
                go(p, lair and { x = lair.pos.x, y = lair.pos.y + 0.1, z = lair.pos.z - 8 }, d.name .. "'s lair", true)
            end })
        end
        return list
    end,
    ci = function()
        local list = {}
        for _, c in city.LIST do
            table.insert(list, { name = c.name, run = function(p)
                go(p, { x = c.at[1], y = 0, z = c.at[2] + city.S / 2 + 2 }, c.name) -- the first step of its terraces: always dry
            end })
        end
        return list
    end,
    bi = function()
        local list, seen = {}, { heart = true }
        for _, from in { bosses.LIST, city.LIST } do
            for _, d in from do
                if d.biome and not seen[d.biome] then
                    seen[d.biome] = true
                    table.insert(list, { name = big(d.biome), run = function(p)
                        find_biome(p, d.biome)
                    end })
                end
            end
        end
        return list
    end,

    tm = function()
        return { hour("Morning", 7), hour("Noon", 12), hour("Dusk", 18.5), hour("Midnight", 0) }
    end,
    ck = function()
        local list = {}
        for _, k in { { 0, "Time stands still" }, { 1, "Time as usual" }, { 20, "Time x20" } } do
            table.insert(list, { name = k[2], on = pace == k[1], run = function(p)
                set_pace(p, k[1], k[2])
            end })
        end
        return list
    end,
    we = function()
        return {
            { name = "Rain", run = function(p)
                host.rain(300)
                note(p, "Rain for five minutes.")
            end },
            { name = "Clear sky", run = function(p)
                host.rain(0)
                note(p, "The sky is clear.")
            end },
            { name = "Next day", run = function(p)
                local h = game.time_of_day() or 12
                if not (h >= 20 or h < 5) then
                    host.set_day(host.day() + 1) -- from a night, main counts the dawn itself
                end
                game.set_time_of_day(7, if pace == 0 then nil else DAY / pace)
                note(p, "Morning of the next day.")
            end },
            { name = "Raid the town", run = function(p)
                local t = town.of(p)
                if not t or not t.builds[1] then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                -- (never less than the whole siege of this age, so there is something to see)
                local plan = siege.plan(t.age, math.max(town.raiders(t), ({ 10, 20, 30, 45 })[t.age]))
                note(p, raid.raid(t, { plan = plan }) .. " raiders are on their way to the town.")
            end },
            { name = "Next age of the town", run = function(p)
                local t = town.of(p)
                if not t or not t.builds[1] then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                for _, res in town.KINDS do
                    t.stock[res] = math.max(t.stock[res], if town.TREATS[res] or table.find(town.BROUGHT, res) then 0 else 450)
                end
                town.age_up(t)
                note(p, "Your town is a " .. town.AGES[t.age].name .. " now.")
            end },
            { name = "An event in the town", run = function(p)
                local t, kinds = town.of(p), { "cold", "merchant", "sickness" }
                if not t or not t.builds[1] then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                next_event = next_event % #kinds + 1
                note(p, if events.begin(t, kinds[next_event]) then "Decide it at the town center." else "No " .. kinds[next_event] .. " now: press again for another one.")
            end },
            { name = "Trains to a new town", run = function(p)
                note(p, new_line(p) or "A second town and two stations: the rails come in some seconds.")
            end },
            { name = "The wonder of the land", run = function(p)
                local t = town.of(p)
                local kind = t and t.builds[1] and town.wonder(t)
                if not kind then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                local people = town.B[kind].people
                town.B[kind].people = nil
                local b = put_up(t, kind)
                town.B[kind].people = people
                note(p, if b then town.B[kind].name .. " stands." else "There is no place for it, or it stands already.")
            end },
            { name = "Lit walls round the town", run = function(p)
                local t = town.of(p)
                if not t or not t.builds[1] then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                ring(t, 12, function(why)
                    note(p, why or "A ring of walls, with a gate in the south.")
                end)
            end },
            { name = "Camp of the dead", run = function(p)
                local at, c = in_front(p, 1, 26)[1], horde.near(game.entity(p).pos, 60)
                if c then
                    c.size = c.size % horde.BIGGEST + 1
                    horde.redraw(c)
                elseif at then
                    c = horde.put(at, 1)
                end
                note(p, if c then horde.NAMES[c.size] .. ", size " .. c.size .. ". Press again: it grows." else "No room for a camp here.")
            end },
            { name = "Threat of this land +20", run = function(p)
                local here = horde.here(game.entity(p).pos)
                if not here then
                    note(p, "A peaceful world: the dead have no camps here.")
                    return
                end
                horde.set_threat(here.land, if here.threat >= 100 then 5 else here.threat + 20)
                here = horde.here(game.entity(p).pos)
                note(p, "Threat in the " .. here.land .. ": " .. here.threat .. ", " .. string.lower(here.word) .. ".")
            end },
            { name = "The dead come tonight", run = function(p)
                local t = town.of(p)
                if not t or not t.builds[1] then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                for _, c in horde.camps do
                    c.raids = c.size == horde.BIGGEST
                end
                note(p, horde.siege(t, math.max(4, horde.strength(t))) .. " of the dead are on their way to the town.")
            end },
            { name = "Sandstorm", run = function(p)
                host.storm.start(120, true)
                note(p, "A sandstorm in the desert, for two minutes.")
            end },
            { name = "A wandering merchant", run = function(p) -- to the town, when close to one, else beside you
                local t = town.of(p)
                local c = t and t.builds[1] and town.middle_of(t.builds[1])
                if c and kit.dist(c, game.entity(p).pos) < 60 then
                    merchants.visit(t, "dev" .. math.floor(game.time())).always = true
                    note(p, "A merchant is on the way to your town.")
                else
                    note(p, if merchants.beside(p) then "A merchant stands beside you." else "No room for one here.")
                end
            end },
        }
    end,
    mr = marks("ruins", ruin_marks),
    mb = marks("bosses", boss_marks),
    mc = marks("cities", city_marks),

    many = function(p)
        local d, list = of(p), {}
        for _, n in { 1, 5 } do
            table.insert(list, { name = tostring(n) .. " at once", on = d.many == n, run = function()
                d.many = n
            end })
        end
        return list
    end,
    ba = function() -- a band of a land's people, as they stand in the wild
        local list = {}
        for _, b in { { "rome", "The legion", 8 }, { "celt", "The clans", 8 }, { "druids", "The druids", 7 }, { "inca", "The people of the sun", 8 }, { "egypt", "The dead of the desert", 8 }, { "norse", "The crews of the snow", 7 } } do
            table.insert(list, { name = b[2], run = function(p)
                local at = in_front(p, 1, 13)[1]
                if at then
                    warbands.band(b[1], at, { count = b[3] })
                end
                note(p, if at then b[2] .. ": " .. b[3] .. " of them, 13 m in front of you." else "No room for them here.")
            end })
        end
        return list
    end,
    fo = function()
        local list = {}
        for _, kind in { "gloomling", "rattler", "puffcap" } do
            table.insert(list, { name = big(kind), run = function(p)
                for _, at in in_front(p, of(p).many) do
                    host.spawn_foe(kind, at)
                end
                note(p, of(p).many .. " x " .. big(kind) .. " in front of you.")
            end })
        end
        local function raiders(kinds)
            for _, kind in kinds do
                table.insert(list, { name = "Raider, " .. string.sub(kind, 6), run = function(p)
                    local t = town.of(p)
                    for _, at in in_front(p, of(p).many) do
                        if t and t.builds[1] then
                            raid.one(t, kind, at)
                        end
                    end
                    note(p, if t then "Raiders, on their way to your town." else "You have no town for them to raid.")
                end })
            end
        end
        raiders({ "void_thief", "void_fighter", "void_shooter", "void_breaker" })
        table.insert(list, { name = "Void gate", run = function(p)
            local e = game.entity(p)
            local at = in_front(p, 1, 9)[1]
            if at then
                void.wild(at, host.day(), e.pos, 3)
            end
            note(p, if at then "The air tears. The gate opens in 3 seconds." else "No room for a gate here.")
        end })
        table.insert(list, { name = "Old rift", run = function(p)
            local e = game.entity(p)
            local at = in_front(p, 1, 7)[1]
            void.rift(at, math.deg(math.atan2(e.pos.z - at.z, e.pos.x - at.x)))
            note(p, "An old rift, as they stand in deep caves.")
        end })
        raiders({ "void_climber", "void_colossus", "void_hurler" })
        return list
    end,
    zo = function()
        local list = {}
        for _, kind in { "walker", "runner", "spitter", "brute" } do
            if zombies.KINDS[kind] then
                table.insert(list, { name = zombies.KINDS[kind].name, run = function(p)
                    for _, at in in_front(p, of(p).many) do
                        spawn_zombie(kind, at)
                    end
                    note(p, of(p).many .. " x " .. big(kind) .. " in front of you.")
                end })
            end
        end
        return list
    end,
    an = function()
        local list = {}
        for _, kind in { "sheep", "pig", "cow", "chicken", "horse", "camel", "llama", "wolf", "wildcat", "salamander" } do
            table.insert(list, { name = big(kind), run = function(p)
                local places = if of(p).many == 1 then { close_by(p) } else in_front(p, of(p).many)
                for _, at in places do
                    local id = host.spawn_animal(kind, at)
                    game.set_prop(id, "busy_until", game.time() + 8) -- it stands a while, to be looked at
                end
                note(p, of(p).many .. " x " .. big(kind) .. " in front of you.")
            end })
        end
        for _, kind in pets.ORDER do
            table.insert(list, { name = "My " .. (if kind == "salamander" then kind else string.lower(pets.KINDS[kind].name)), run = function(p)
                pets.win(p, kind, close_by(p))
                note(p, "The " .. string.lower(pets.KINDS[kind].name) .. " is yours.")
            end })
        end
        table.insert(list, { name = "Cat: seek", run = function(p)
            note(p, if pets.hunt(p) then "It leads you." else "It smells nothing here.")
        end })
        return list
    end,
    hp = function(p)
        local d, list = of(p), {}
        for _, n in { 100, 10 } do
            table.insert(list, { name = n .. "% health", on = d.share == n, run = function()
                d.share = n
            end })
        end
        return list
    end,
    bo = function()
        local list = {}
        for _, d in bosses.LIST do
            table.insert(list, { name = d.name, run = function(p)
                wake(p, d)
            end })
        end
        return list
    end,
    cx = function()
        return {
            { name = "Creatures stand still", on = still, run = function(p)
                still = not still
                bosses.still = still
                note(p, if still then "Nothing moves but you." else "They move again.")
            end },
            { name = "Remove all foes", run = remove_foes },
        }
    end,

    su = function(p)
        local list = {}
        for _, s in suits.LIST do
            table.insert(list, { icon = "i_su_" .. s.id, on = suits.of(p) == s, tip = s.name .. "\n" .. s.about .. "\n" .. s.f .. "\n" .. s.r, run = function()
                local d = of(p)
                if d.fly then
                    d.fly = false
                    fly(p, d)
                end
                local off = suits.of(p) == s
                host.wear_suit(p, if off then nil else s.id)
                note(p, s.name .. (if off then " taken off." else " on."))
            end })
        end
        return list
    end,
    cl = function(p)
        local list = {}
        for _, arm in ARMS do
            local c, id = arm.c, arm.id
            table.insert(list, { icon = "i_" .. id, on = bag.count(host.st(p).inv, 1, 41, id) > 0, tip = I[id].label .. "\n" .. c.name .. ". " .. c.about, run = function()
                local s = host.st(p)
                if bag.count(s.inv, 1, 41, id) == 0 and not give(p, id, 1) then
                    note(p, "The bag is full.")
                    return
                end
                host.take_out(p, id)
                note(p, I[id].label .. " is in your hand.")
            end })
        end
        return list
    end,
    co = function(p)
        return { SWITCHES[6](p) }
    end,
    inf = function(p)
        return { switch("info", "Numbers on the screen", "", function(_, d)
            if not d.info then
                show_info(p, nil)
            end
        end)(p) }
    end,
}

local PAGES = {
    player = { "sw", "sp", "act", "bag" }, items = { "gr", "kit" }, go = { "pl", "ru", "la", "ci", "bi" }, world = { "tm", "ck", "we", "mr", "mb", "mc" },
    creatures = { "many", "fo", "zo", "ba", "an", "hp", "bo", "cx" }, suits = { "su", "cl", "co" }, info = { "inf" },
}

---------------------------------------------------------------- the numbers

local spent, worst, ticks, budget = 0, 0, 0, 50
local cost, slowest = 0, 0

local function numbers(p)
    local e = game.entity(p)
    if not e then
        return nil
    end
    local biome = lands.of(e.pos.x, e.pos.z) or "?"
    return string.format("%.1f  %.1f  %.1f   %s\nscript %.1f ms a tick, worst %.1f\n%d entities, %d land edits waiting", e.pos.x, e.pos.y, e.pos.z, biome, cost, slowest, #game.entities(), land.waiting() + city.waiting())
end

---------------------------------------------------------------- the screen

-- One list on the screen: a value or two for each button; those left over from before go.
local function put(p, key, list)
    local d = of(p)
    local count = d.count or {}
    d.count = count
    for i = 1, math.max(#list, count[key] or 0) do
        local b, name = list[i], "dev_" .. key .. "_" .. i
        if b and b.icon then
            game.ui_set(p, name, { icon = b.icon, tip = b.tip, on = b.on or nil })
        else
            game.ui_set(p, name, b and b.name)
            game.ui_set(p, name .. "_on", b and b.on or nil)
            game.ui_set(p, name .. "_about", b and b.about)
        end
    end
    count[key] = #list
end

function M.show(p)
    if not M.is_open(p) then
        return
    end
    local d = of(p)
    game.ui_set(p, "dev_page", d.page)
    game.ui_set(p, "dev_note", d.note)
    for _, key in PAGES[d.page] do
        put(p, key, LISTS[key](p))
    end
    if d.page == "items" then
        local list, out = GROUPS[d.group].list, {}
        local pages = math.max(1, math.ceil(#list / EACH))
        d.at = math.clamp(d.at, 1, pages)
        for i = (d.at - 1) * EACH + 1, math.min(#list, d.at * EACH) do
            local v = bag.view(bag.new(list[i], 1))
            table.insert(out, { icon = v.icon, tip = v.tip })
        end
        put(p, "it", out)
        game.ui_set(p, "dev_pages", pages)
        game.ui_set(p, "dev_at", d.at)
    elseif d.page == "info" then
        game.ui_set(p, "dev_numbers", numbers(p))
    end
end

function M.close(p)
    if M.is_open(p) then
        host.close(p)
    end
end

function M.toggle(p)
    if not M.allowed(p) or not host.st then
        return
    end
    local s = host.st(p)
    if s.menu == "dev" then
        host.close(p)
        return
    elseif s.restoring or health.is_dead(p) then
        return
    elseif s.menu then
        host.close(p)
    end
    s.menu = "dev"
    game.block_progress(p, 0)
    s.mining = nil
    of(p).note = ""
    host.refresh(p)
    M.show(p)
    game.ui(p, "dev")
    sound.to(p, "ui_click", 0.25)
end

-- A new world, or gone: everything off again.
function M.forget(p)
    local d = mine[p]
    if d and game.entity(p) then
        game.end_movement_effect(p, "dev_speed")
        if d.fly then
            game.set_motion(p, nil)
        end
        show_info(p, nil)
    end
    mine[p] = nil
end

game.on("control", function(p, name, down)
    if name == "dev" and down then
        M.toggle(p)
    end
end)

game.on("ui_click", function(p, id, _, button, shift)
    if not M.is_open(p) or not M.allowed(p) then
        return
    end
    if id == "close" then
        M.close(p)
        return
    end
    local d = of(p)
    local page = string.match(id, "^tab_(%a+)$")
    local key, n = string.match(id, "^(%a+)_(%d+)$")
    n = tonumber(n)
    if page and PAGES[page] then
        d.page, d.note = page, ""
    elseif id == "it_prev" then
        d.at -= 1
    elseif id == "it_next" then
        d.at += 1
    elseif key == "it" and d.page == "items" then
        local item = GROUPS[d.group].list[(d.at - 1) * EACH + n]
        if item then
            local many = if button == "right" or shift then I[item].max else 1
            note(p, if give(p, item, many) then many .. " " .. I[item].label .. "." else "The bag is full.")
        end
    elseif key and table.find(PAGES[d.page], key) then
        local b = LISTS[key](p)[n]
        if b then
            b.run(p, button == "right", shift)
        end
    else
        return
    end
    sound.to(p, "ui_click", 0.2)
    M.show(p)
end)

-- What is switched on stays on, whatever else the game does.
game.every(0.25, function()
    for p, d in mine do
        local s = host.st and game.entity(p) and host.st(p)
        if s and not s.restoring then
            if d.fed then
                s.food, s.air = 100, 100
                stamina.fill(p)
            end
            if d.fly and s.menu ~= "town" then
                combat.soften(p, 1)
                local m = game.motion(p)
                if m and m.mode ~= "fly" and not combat.of(p).dash then
                    fly(p, d)
                end
            end
            if d.info then
                show_info(p, numbers(p))
            end
            if d.page == "info" and M.is_open(p) then
                game.ui_set(p, "dev_numbers", numbers(p))
            end
        end
    end
end)

game.on("leave", M.forget)

function M.setup(h)
    host = h
    DAY = h.day_minutes or DAY
    host.wear_suit = h.wear_suit or function(p, id)
        suits.wear(p, id)
        set_data(p, "suit", id)
        host.refresh(p)
    end
    -- a timer set in the last tick handler runs after all else: what is left then
    -- tells what the whole tick took
    local function measure()
        local used = math.max(0, budget - game.time_left())
        spent += used
        worst = math.max(worst, used)
        ticks += 1
        if ticks == 30 then
            cost, slowest = spent / ticks, worst
            spent, worst, ticks = 0, 0, 0
        end
    end
    game.on("tick", function()
        if next(mine) then
            game.after(0, measure)
        end
        for p, d in mine do
            if d.cool then
                local b, u = spells.book and spells.book(p), suits.state(p)
                if b then
                    for key in b.ready do
                        b.ready[key] = nil
                    end
                    b.gcd = 0
                    if b.class then
                        b.pools[b.class.id] = 100
                    end
                end
                if u then
                    u.ready = 0
                end
            end
        end
    end)
end

return M
