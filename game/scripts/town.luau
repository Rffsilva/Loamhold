-- Your town: buildings, the people in it, what they do, raids and saving.
-- world: none
--
-- Each player can found one town in each kind of land (the Town center item);
-- everybody in the world runs them and takes from their stores. A town's stores,
-- people and buildings are in towns[t.name] (the founder's name, and a number from
-- the second on); t.p is the founder, nil while they are away: the town goes on
-- without them. With nobody near, its work is worked out once a minute (asleep). The view from above, where players give orders, is
-- overview.luau; what lies on the ground to gather is nodes.luau.
--
-- Buildings with `staff` make goods by themselves: villagers with nothing to do
-- take the posts (T.manage), make goods without end and carry them to the stores,
-- until those are full. What a town made while nobody was there is worked out when
-- the world opens again (T.while_away).

local lands = require("lands")
local sound = require("sound")
local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")
local land = require("land")
local roads = require("roads")
local bag = require("bag")
local nodes = require("nodes")
local combat = require("combat")
local danger = require("danger")
local foes_of = require("foes")
local walk = require("walk")
local siege = require("siege")
local trees = require("trees")
local looks = require("looks")
local T = {}

local host = {} -- main.luau's functions, see T.setup
function T.setup(h)
    host = h
end

local towns = {} -- name -> town
T.towns = towns
local used = {} -- "x,z" -> the building standing there

local KINDS = { "food", "wood", "stone", "gold", "coal", "jam", "coffee", "tea", "dates", "fish", "flour", "planks", "bread", "tools", "iron", "starstone", "horses", "fireworks" } -- only add at the end
T.KINDS = KINDS
T.RAW = { "food", "wood", "stone", "gold", "coal" } -- comes from the land
T.MADE = { "flour", "planks", "bread", "tools" } -- made of other goods
T.BROUGHT = { "starstone", "horses" } -- nobody in a town makes these: players dig them and put them in a warehouse, or lead them to a stable (horses.luau)
local HERD, FOAL = 12, 240 -- two horses or more have a foal every so many seconds, up to so many
-- What players read.
local NAMES = { fish = "smoked fish" }
local function good(res)
    return NAMES[res] or res
end
T.good = good

-- Each kind of land grows one treat. A town that has some of it in its warehouses, from its
-- own land or brought from another, uses a little every minute and is better at one thing.
local TREATS = {
    jam = { name = "Jam", does = "villagers carry 4 more each time", carry = 4 },
    coffee = { name = "Coffee", does = "villagers work 20% faster", work = 1.2 },
    tea = { name = "Tea", does = "villagers build and mend half as fast again", build = 1.5 },
    dates = { name = "Dates", does = "soldiers hit 25% harder", hit = 1.25 },
    fish = { name = "Smoked fish", does = "soldiers heal between fights", heal = 2 },
    fireworks = { name = "Fireworks", does = "a quarter fewer raiders dare to come", scare = 0.75 },
}
T.TREATS = TREATS
local LANDS = {
    plains = { name = "Plains town", makes = "kitchen" }, forest = { name = "Forest town", makes = "coffee" }, mountains = { name = "Mountain town", makes = "tea" },
    desert = { name = "Desert town", makes = "dates" }, tundra = { name = "Snow town", makes = "smokehouse" }, volcano = { name = "Volcano town", makes = "firework_shop" },
}
local MOST_TOWNS = 6 -- of one founder: one for each land
local AWAKE = 180 -- with nobody this near, a town is asleep
local TINT = { food = "#ff9a8a", wood = "#e0b070", stone = "#d0d6dc", gold = "#ffd95e", coal = "#8f95a8", iron = "#c9a08a", jam = "#e8607a", coffee = "#b98a62", tea = "#9fce7a", dates = "#d98a4a", fish = "#9fc4d8", fireworks = "#ff7a5a", flour = "#f4ead0", planks = "#d9a860", bread = "#e0944a", tools = "#a8bccc" }
T.TINT = TINT
local MOST = 80 -- villagers in one town: a limit of the computer, not of the rules
local MOST_SOLDIERS = 30
local MOST_BUILDS = 600 -- pieces of wall and buildings: what a save holds (write), not a rule of the game
local SPARE = 50 -- food a town keeps for its villagers when soldiers are replaced
local SAFE = 100 -- of each good, hidden too well for raiders to find
local NIGHT = 840 -- seconds from one night to the next (DAY_MINUTES in main.luau)
-- A town grows through these ages, as in Age of Empires: do the first round, pay, and the next
-- buildings open. `needs`: finished buildings; `any`: one of these is enough; `people`: villagers.
local AGES = {
    { name = "Settlement", brings = "Homes, food, wood and a market" },
    { name = "Village", cost = { food = 300, wood = 250 }, needs = { house = 2, farm = 1, camp = 1 }, people = 8, seconds = 45, brings = "Militia and slingers, wooden walls, level 2 of every building", opens = "mill, sawmill, quarry, gold mine, archery range, barracks, walls, watchtower, and level 2" },
    { name = "Town", cost = { food = 300, flour = 100, planks = 120, stone = 250 }, needs = { mill = 1, sawmill = 1, quarry = 1 }, people = 16, seconds = 60, brings = "Swordsmen, archers and riders, walls half of stone", opens = "swordsmen, archers, a stable for riders, bakery, coal pit, iron mine, walls half of stone and what only this land has" },
    { name = "City", cost = { bread = 150, planks = 250, stone = 500, iron = 120 }, needs = { bakery = 1, coalpit = 1, barracks = 1 }, people = 26, seconds = 90, brings = "Knights, crossbowmen and lancers, stone walls, level 3 of every building", opens = "knights, crossbowmen, lancers, smithy, stone walls, and level 3 of every building" },
}
T.AGES = AGES
-- What a building's levels multiply; what the next one costs (times its price, and more); its age.
local GROWS = { staff = { 1, 2, 3 }, army = { 1, 1.6, 2.4 }, homes = { 1, 1.6, 2.4 }, holds = { 1, 2, 3 }, hp = { 1, 1.5, 2 } }
local LEVELS = { [2] = { times = 1.5, stone = 40, planks = 30, age = 2 }, [3] = { times = 3, stone = 150, tools = 25, age = 4 } }
-- Workers who live close by lose no time: each house this near a workplace makes it faster.
local NEARBY = { gap = 5, each = 0.1, most = 0.3 }
T.NEARBY = NEARBY
-- What a house wants before it grows, and who it likes to live next to (metres between the walls). A house by a market
-- helps the workplaces near it more, one in the dust and noise of the others less.
local WELL, STALLS = 14, 20
local SOOT = { quarry = true, coalpit = true, goldmine = true, ironmine = true, smithy = true }
local MOOD = { bad = 5, good = 10, less = 0.5, more = 1.5 }
-- At level 3 a workplace becomes one of two things: a larger crew (12), or masters: still 8, but faster, and some
-- find a second good in their work, one for every so many.
local MASTERS = { faster = 1.35, every = 5, with_side = 1.15,
    camp = { name = "Sawyers", side = "planks" }, farm = { name = "Threshers", side = "flour" }, quarry = { name = "Seam cutters", side = "coal" } }
T.MASTERS = MASTERS
-- Rich ground: here and there, always in the same places, the land gives more of one good.
local RICH = { cell = 36, radius = 8, faster = 1.25, kinds = { "farm", "camp", "quarry", "coalpit" }, names = { farm = "Deep black soil", camp = "Old straight trees", quarry = "Good clean rock", coalpit = "A thick seam of coal" } }
T.RICH = RICH
local ORE = 60 -- gold for a mine in each block of gold rock (a whole patch has 5): all a town ever finds near it
local PUSH = { food = 40, seconds = 180, faster = 1.5 } -- what "Work harder" costs, how long it lasts, what it does
T.PUSH = PUSH

---------------------------------------------------------------- whose it is

-- The towns someone founded.
function T.own(p)
    local out, name = {}, kit.name(p)
    for _, t in towns do
        if t.founder == name then
            table.insert(out, t)
        end
    end
    return out
end

-- The town a player means: the nearest one.
function T.of(p)
    local e = game.entity(p)
    if not e then
        return T.own(p)[1]
    end
    local best, at
    for _, t in towns do
        local b = t.builds[1]
        local d = b and kit.dist({ x = b.x, y = b.y, z = b.z }, e.pos)
        if d and (not best or d < best) then
            best, at = d, t
        end
    end
    return at
end

-- The kind of land it stands in (nil: none of the six), and what to call it.
function T.land(t)
    local b = t.builds[1]
    t.land = t.land or (b and lands.of(b.x + 5.5, b.z + 5.5)) or nil
    return LANDS[t.land or ""] and t.land
end
function T.title(t)
    local l = LANDS[T.land(t) or ""]
    return if l then l.name else "Town"
end
-- The building only this land has.
function T.special(t)
    local l = LANDS[T.land(t) or ""]
    return l and l.makes
end

-- Is this close to something that is not the town's: a lair, a ruin, the hall?
function T.avoid(x, z, r)
    return host.avoid(x, z, r)
end

-- The wonder only this land has.
function T.wonder(t)
    local land = T.land(t)
    for kind, def in T.B do
        if land and def.wonder == land then
            return kind
        end
    end
    return nil
end

-- What a treat does for the town right now; `or_else` without it.
local function treat(t, res, what, or_else)
    return if t.stock[res] >= 1 then TREATS[res][what] else or_else
end

-- Whoever stands for the town: its founder, else someone who is there.
local function hand(t)
    return t.p or host.inside()[1]
end

-- The treat this land grows by itself (nil: none).
function T.own_treat(t)
    local l = LANDS[T.land(t) or ""]
    return l and T.B[l.makes].makes
end

-- A choice in the builder's tree helps every town: the best anyone here has.
function T.rank(id)
    local n = 0
    for _, p in host.inside() do
        n = math.max(n, trees.rank(p, id))
    end
    return n
end

local NEAR = 150
-- A town came this far: an achievement (feats.luau) for its founder and whoever is there.
-- `n`: as far as this, nil: once more.
function T.credit(t, deed, n)
    local c = t.builds[1]
    for _, p in host.inside() do
        local e = game.entity(p)
        if p == t.p or (c and e and kit.dist(e.pos, { x = c.x, y = c.y, z = c.z }) < NEAR) then
            if n then
                trees.reach(p, "builder", deed, n)
            else
                trees.count(p, "builder", deed)
            end
        end
    end
end

-- Tell the founder, and whoever is near.
function T.tell(t, text, seconds)
    local b = t.builds[1]
    for _, p in host.inside() do
        local e = game.entity(p)
        if p == t.p or (b and e and kit.dist(e.pos, { x = b.x, y = b.y, z = b.z }) < NEAR) then
            host.note(p, text, seconds)
        end
    end
end

---------------------------------------------------------------- buildings

local shell = looks.shell -- a room with a way in; what an age and a level change is in looks.luau

-- A flight of low steps to stand on: { from the edge, what of }, half a metre each and 1 m for the first.
local function steps(box, list)
    for i, q in list do
        box(q[1], (i - 1) * 0.5 + (if i > 1 then 0.5 else 0), q[1], 11 - q[1], i * 0.5 + 0.5, 11 - q[1], q[2])
    end
end
-- A wonder stands in its own land only, once in a town, and only a big city can build it.
local function wonder(name, home, about, draw)
    return {
        one = true, wonder = home, name = name, about = about .. ". Nobody else builds one: only the " .. home .. " have it", icon = "t_wonder", age = 4, people = 40, size = 11, tall = 26, hp = 2500, work = 900,
        cost = { planks = 600, stone = 900, iron = 250, tools = 200, bread = 200 },
        plan = function()
            local l = { { 0, -1, 0, 11, 0, 11, "lib_stone_dark" } }
            draw(function(...)
                table.insert(l, { ... })
            end)
            return l
        end,
    }
end

-- size: of the square it stands on; tall: how much air it needs; work:
-- seconds for one villager; plan: its boxes, the lowest first; holds: room for
-- this much of every good. Buildings that make something: `staff` posts, each
-- making one `makes` every `every` seconds; `act` is the work's clip, `who` does it.
-- army: how many soldiers of the kind it trains live there; the town keeps it at that.
local B = {
    center = {
        name = "Town center", about = "Villagers are hired here and bring here what they gather", icon = "town_center", size = 11, tall = 14, hp = 900, work = 14, homes = 8, cost = {}, store = true, holds = 500,
        trains = { "villager" },
        plan = function()
            return {} -- one for each age, in looks.luau
        end,
    },
    house = {
        name = "House", about = "Room for 5 more people. Workplaces close to it work 10% faster", icon = "t_house", age = 1, grows = "homes", size = 5, tall = 14, hp = 250, work = 22, homes = 5, cost = { wood = 40 },
        plan = function()
            return {} -- in looks.luau
        end,
    },
    store = {
        name = "Warehouse", about = "Room for 500 more of everything. Near the work, villagers walk less; press E inside to put in what you carry", icon = "t_store", age = 1, grows = "holds", size = 5, tall = 5, hp = 250, work = 22, cost = { wood = 100 }, store = true, holds = 500,
        plan = function()
            local l = { { 0, -1, 0, 5, 0, 5, "lib_stone" } }
            for _, c in { { 0, 0 }, { 4, 0 }, { 0, 4 }, { 4, 4 } } do
                table.insert(l, { c[1], 0, c[2], c[1] + 1, 3, c[2] + 1, "lib_bark" })
            end
            table.insert(l, { 1, 0, 0, 4, 2, 1, "planks" })
            table.insert(l, { 1, 0, 1, 2, 1, 2, "lib_wood_dark" })
            table.insert(l, { 3, 0, 1, 4, 1, 2, "lib_stone_dark" })
            table.insert(l, { -0.5, 3, -0.5, 5.5, 3.5, 5.5, "lib_wood_dark" })
            table.insert(l, { 0.5, 3.5, 0.5, 4.5, 4, 4.5, "planks" })
            return l
        end,
    },
    farm = {
        one = true, name = "Farm", about = "Grows food for new villagers and soldiers. A market turns it into meat, wheat and meals", icon = "t_farm", age = 1, grows = "staff", size = 7, tall = 3, hp = 120, work = 18, cost = { wood = 60 }, flat = true, staff = 4, makes = "food", every = 2.5, act = "hoe", who = "farmers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "tilled" } }
            for x = 1, 5, 2 do
                for z = 1, 5 do
                    table.insert(l, { x + 0.25, 0, z + 0.1, x + 0.75, 0.75, z + 0.9, if (x + z) % 3 == 0 then "crop_green" else "crop_gold" })
                end
            end
            for _, c in { { 0, 0 }, { 6, 0 }, { 0, 6 }, { 6, 6 } } do
                table.insert(l, { c[1] + 0.375, 0, c[2] + 0.375, c[1] + 0.625, 1, c[2] + 0.625, "lib_wood_dark" })
            end
            return l
        end,
    },
    camp = {
        one = true, name = "Woodcutter camp", about = "Cuts wood by itself: for building, and for planks", icon = "t_camp", age = 1, grows = "staff", size = 7, tall = 5, hp = 180, work = 22, cost = { wood = 60 }, staff = 4, makes = "wood", every = 2.7, act = "chop", who = "woodcutters",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "dirt" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for _, c in { { 0, 0 }, { 6, 0 }, { 0, 3 }, { 6, 3 } } do
                box(c[1] + 0.25, 0, c[2] + 0.25, c[1] + 0.75, 3, c[2] + 0.75, "lib_wood_dark")
            end
            -- logs under a roof, the ends showing
            for i, row in { { 1, 0 }, { 1.5, 1 }, { 2, 2 } } do
                for k = 0, 4 - i do
                    box(row[1] + k * 1.125, row[2] * 0.875, 0.75, row[1] + k * 1.125 + 1, row[2] * 0.875 + 0.875, 3, "lib_bark")
                    box(row[1] + k * 1.125 + 0.125, row[2] * 0.875 + 0.125, 3, row[1] + k * 1.125 + 0.875, row[2] * 0.875 + 0.75, 3.0625, "planks")
                end
            end
            box(-0.25, 3, -0.25, 7.25, 3.25, 4, "lib_wood_dark")
            box(0.25, 3.25, 0.25, 6.75, 3.5, 3.5, "su_hood")
            -- a chopping block, sawn planks, and young trees for later
            box(3, 0, 4.75, 4, 0.75, 5.75, "lib_bark")
            box(3.0625, 0.75, 4.8125, 3.9375, 0.8125, 5.6875, "planks")
            box(5, 0, 4.5, 6.75, 0.5, 6.5, "planks")
            box(5.25, 0.5, 4.75, 6.5, 0.875, 6.25, "planks")
            for _, z in { 4.5, 6 } do
                box(0.75, 0, z, 1, 0.75, z + 0.25, "lib_bark")
                box(0.375, 0.625, z - 0.375, 1.375, 1.375, z + 0.625, "crop_green")
                box(0.625, 1.375, z - 0.125, 1.125, 1.875, z + 0.375, "crop_green")
            end
            return l
        end,
    },
    quarry = {
        one = true, name = "Quarry", about = "Cuts stone: for walls, upgrades and roads", icon = "t_quarry", age = 2, grows = "staff", size = 7, tall = 6, hp = 260, work = 30, cost = { wood = 100 }, staff = 4, makes = "stone", every = 3.4, act = "mine", who = "stonecutters",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            -- the rock, cut away in steps
            box(0, 0, 0, 7, 2, 1.5, "lib_stone")
            box(0, 2, 0, 5, 3, 1, "lib_stone_dark")
            box(0, 0, 1.5, 3, 1, 3, "lib_stone")
            box(0, 1, 1.5, 1.5, 2, 2.5, "lib_stone_dark")
            -- cut blocks
            box(0.5, 0, 4.5, 1.75, 0.875, 6.25, "lib_stone")
            box(0.625, 0.875, 4.75, 1.625, 1.625, 5.75, "lib_stone")
            box(2.25, 0, 5, 3.25, 0.75, 6, "lib_stone")
            -- a crane with a block on its rope
            box(5.5, 0, 3.5, 6, 4.5, 4, "lib_bark")
            box(3, 4.25, 3.5, 6.5, 4.5, 4, "lib_wood_dark")
            box(3.1875, 2, 3.6875, 3.25, 4.25, 3.75, "straw")
            box(2.75, 1.25, 3.25, 3.75, 2, 4.25, "lib_stone")
            return l
        end,
    },
    goldmine = {
        one = true, name = "Gold mine", about = "Stands on gold rocks and slowly digs until they are empty. The market makes nuggets of its gold, which merchants take", icon = "t_goldmine", age = 2, grows = "staff", size = 7, tall = 7, hp = 260, work = 30, cost = { wood = 120 }, staff = 4, makes = "gold", every = 16, act = "mine", who = "gold miners", on = "gold",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            -- the rocks, with gold showing
            box(0, 0, 0, 7, 2, 2.5, "lib_stone")
            box(0.75, 2, 0, 6, 3.25, 2, "lib_stone_dark")
            box(2, 3.25, 0.25, 4.75, 4, 1.5, "lib_stone")
            box(0.25, 0.5, 2.5, 1.25, 1.5, 2.75, "gold_ore")
            box(5.5, 1, 2.5, 6.5, 1.75, 2.75, "gold_ore")
            box(1.25, 2.25, 2, 2.25, 3, 2.25, "gold_ore")
            box(4.25, 2.5, 2, 5.5, 3.25, 2.25, "gold_ore")
            box(3, 3.5, 1.5, 3.75, 4.25, 1.75, "gold_ore")
            -- the way in, held up with beams
            box(2.5, 0, 2.25, 4.5, 2, 2.5625, "lib_black")
            box(2, 0, 2.5, 2.5, 2.25, 3, "lib_bark")
            box(4.5, 0, 2.5, 5, 2.25, 3, "lib_bark")
            box(1.75, 2, 2.5, 5.25, 2.5, 3, "lib_wood_dark")
            -- a cart full of it, and a heap
            box(2.75, 0, 2.5625, 2.875, 0.125, 7, "lib_stone")
            box(4.125, 0, 2.5625, 4.25, 0.125, 7, "lib_stone")
            box(2.625, 0.25, 4.25, 4.375, 1.125, 5.75, "lib_wood_dark")
            box(2.875, 1.125, 4.5, 4.125, 1.5, 5.5, "gold_ore")
            box(0.25, 0, 4.5, 1.5, 0.625, 6, "gold_ore")
            box(0.5, 0.625, 4.875, 1.125, 1, 5.5, "gold_ore")
            return l
        end,
    },
    ironmine = {
        one = true, name = "Iron mine", about = "Digs iron, for the later ages and for players' weapons and armour", icon = "t_ironmine", age = 3, grows = "staff", size = 7, tall = 7, hp = 280, work = 40, cost = { planks = 80, stone = 80 }, staff = 4, makes = "iron", every = 10, act = "mine", who = "iron miners",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            -- a red-veined rock with two ways in it, and a beam over each
            box(0, 0, 0, 7, 3, 2.5, "rock")
            box(0.5, 3, 0, 5, 4, 2, "rock")
            box(1.5, 4, 0.25, 3.5, 4.75, 1.5, "lib_stone_dark")
            for _, o in { { 0.5, 1.25, 1.25 }, { 3, 2, 0.75 }, { 5.75, 1.5, 1 }, { 3.25, 0.5, 0.5 } } do
                box(o[1], o[2], 2.5, o[1] + o[3], o[2] + 0.5, 2.625, "iron_ore")
            end
            box(1.5, 3.25, 2, 2.75, 3.75, 2.125, "iron_ore")
            for _, x in { 1, 4.25 } do
                box(x, 0, 2, x + 1.75, 2, 2.5625, "lib_black")
                box(x - 0.375, 0, 2.5, x, 2.25, 3, "lib_bark")
                box(x + 1.75, 0, 2.5, x + 2.125, 2.25, 3, "lib_bark")
                box(x - 0.5, 2.25, 2.5, x + 2.25, 2.625, 3, "lib_wood_dark")
            end
            -- ore in a trough, bars on a pallet
            box(0.25, 0, 4.25, 2.5, 0.75, 6, "lib_wood_dark")
            box(0.5, 0.75, 4.5, 2.25, 1.125, 5.75, "iron_ore")
            box(4.25, 0, 4.5, 6.5, 0.25, 6.25, "lib_wood_dark")
            for k = 0, 2 do
                box(4.5 + k * 0.625, 0.25, 4.625, 5 + k * 0.625, 0.625, 6.125, "city_steel")
            end
            box(4.8125, 0.625, 4.875, 5.9375, 1, 5.875, "city_steel")
            return l
        end,
    },
    coalpit = {
        one = true, name = "Coal pit", about = "Digs coal: the smithy makes tools with it", icon = "t_coalpit", age = 3, grows = "staff", size = 7, tall = 6, hp = 260, work = 34, cost = { planks = 60, stone = 60 }, staff = 4, makes = "coal", every = 4.2, act = "mine", who = "coal miners",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            -- a mound with the way down in it
            box(0, 0, 0, 7, 2, 3, "lib_stone_dark")
            box(0.75, 2, 0, 6.25, 3, 2.5, "dirt")
            box(1.75, 3, 0.25, 5.25, 3.5, 2, "dirt")
            box(2.5, 0, 2.5, 4.5, 2.25, 3.0625, "lib_black")
            box(2, 0, 3, 2.5, 2.75, 3.5, "lib_bark")
            box(4.5, 0, 3, 5, 2.75, 3.5, "lib_bark")
            box(1.75, 2.25, 3, 5.25, 2.75, 3.5, "lib_wood_dark")
            -- a cart on its rails, and heaps of coal
            box(2.75, 0, 3.0625, 2.875, 0.125, 7, "lib_stone")
            box(4.125, 0, 3.0625, 4.25, 0.125, 7, "lib_stone")
            box(2.625, 0.25, 4.5, 4.375, 1.125, 6, "lib_wood_dark")
            box(2.875, 1.125, 4.75, 4.125, 1.375, 5.75, "lib_black")
            box(0.25, 0, 4.25, 1.75, 0.5, 6.25, "lib_black")
            box(0.5, 0.5, 4.625, 1.375, 0.875, 5.75, "lib_black")
            box(5.375, 0, 4.5, 6.75, 0.625, 6, "lib_black")
            return l
        end,
    },
    barracks = {
        name = "Barracks", about = "Keeps 5 soldiers who fight hand to hand: militia, later swordsmen and knights. Who falls is replaced from the warehouses", icon = "t_barracks", age = 2, grows = "army", size = 9, tall = 8, hp = 500, work = 45, cost = { wood = 120, stone = 80 }, line = "foot", army = 5,
        plan = function()
            local l, box = shell(9, 4, "lib_stone", "lib_stone_dark", "lib_stone_dark", 3)
            box(-0.5, 4, -0.5, 9.5, 4.5, 9.5, "lib_wood_dark")
            for k = 0, 8, 2 do
                box(k, 4.5, 0, k + 1, 5.5, 1, "lib_stone")
                box(k, 4.5, 8, k + 1, 5.5, 9, "lib_stone")
                box(0, 4.5, k, 1, 5.5, k + 1, "lib_stone")
                box(8, 4.5, k, 9, 5.5, k + 1, "lib_stone")
            end
            box(1, 1, 9, 2.5, 4, 9.25, "su_tab")
            box(6.5, 1, 9, 8, 4, 9.25, "su_tab")
            box(3, 4.5, 3, 6, 5, 6, "su_tab")
            return l
        end,
    },
    -- no building at all (T.road, roads.luau): it is here for the panel
    road = { name = "Road", about = "Pull it like a wall. Your people walk 75% faster on it: lay it from the workplaces to the warehouse. Pull with Shift to take it away", icon = "t_road", size = 2, tall = 1, hp = 1, work = 0, cost = { stone = 1 } },
    stable = {
        name = "Stable", about = "Keeps 4 riders, quick to be where a raid comes in. Each needs a horse: lead a second wild one here with wheat, the first is your own. Two horses here have foals", icon = "t_stable", age = 3, grows = "army", size = 9, tall = 7, hp = 400, work = 50, cost = { planks = 120, stone = 60 }, line = "horse", army = 4,
        plan = function()
            local l = { { 0, -1, 0, 9, 0, 9, "dirt" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(0, 0, 0, 9, 4, 1, "planks")
            box(0, 0, 1, 1, 4, 5, "planks")
            box(8, 0, 1, 9, 4, 5, "planks")
            for _, x in { 0, 2.75, 5.5, 8.25 } do -- three boxes, open to the yard
                box(x, 0, 4.25, x + 0.75, 4, 5, "lib_bark")
            end
            for _, x in { 2.75, 5.5 } do
                box(x + 0.25, 0, 1, x + 0.5, 2, 4.25, "lib_wood_dark")
            end
            for _, x in { 0.75, 3.5, 6.25 } do
                box(x + 0.25, 0, 1.25, x + 1.75, 0.5, 2.25, "straw")
            end
            box(-0.5, 4, -0.5, 9.5, 4.5, 5.75, "lib_wood_dark")
            box(0, 4.5, 0, 9, 5.25, 5.25, "straw")
            box(0, 5.25, 0.75, 9, 6, 4.5, "straw")
            box(0, 6, 1.75, 9, 6.5, 3.5, "straw")
            for _, z in { 5, 8.5 } do -- the yard's fence, open in front
                box(0, 0, z, 0.25, 1.25, z + 0.25, "lib_bark")
                box(8.75, 0, z, 9, 1.25, z + 0.25, "lib_bark")
            end
            box(0, 0.75, 5.25, 0.25, 1, 8.5, "planks")
            box(8.75, 0.75, 5.25, 9, 1, 8.5, "planks")
            box(0.25, 0.75, 8.5, 2.5, 1, 8.75, "planks")
            box(6.5, 0.75, 8.5, 8.75, 1, 8.75, "planks")
            box(6.5, 0, 6, 8, 0.75, 7, "lib_wood_dark")
            box(6.75, 0.5, 6.25, 7.75, 0.8, 6.75, "glass")
            return l
        end,
    },
    range = {
        name = "Archery range", about = "Keeps 5 soldiers who shoot: slingers, later archers and crossbowmen. Who falls is replaced from the warehouses", icon = "t_range", age = 2, grows = "army", size = 9, tall = 7, hp = 350, work = 36, cost = { wood = 160 }, line = "far", army = 5,
        plan = function()
            local l = { { 0, -1, 0, 9, 0, 9, "dirt" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for _, c in { { 0, 0 }, { 8, 0 }, { 0, 4 }, { 8, 4 } } do
                box(c[1], 0, c[2], c[1] + 1, 4, c[2] + 1, "lib_bark")
            end
            box(1, 0, 0, 8, 4, 1, "planks")
            box(0, 0, 1, 1, 2, 4, "planks")
            box(8, 0, 1, 9, 2, 4, "planks")
            box(-0.5, 4, -0.5, 9.5, 4.5, 5.5, "lib_wood_dark")
            box(0.5, 4.5, 0.5, 8.5, 5, 4.5, "su_hood")
            for _, x in { 1, 6 } do
                box(x, 0, 7.5, x + 2, 2, 8, "straw")
                box(x + 0.5, 0.5, 7.25, x + 1.5, 1.5, 7.5, "lib_white")
                box(x + 0.75, 0.75, 7, x + 1.25, 1.25, 7.25, "lib_red")
            end
            return l
        end,
    },
    tower = {
        name = "Watchtower", about = "Shoots at raiders by itself, further and harder when it is better built", icon = "t_tower", age = 2, size = 3, tall = 11, work = 40, tiers = {
            { name = "Wooden tower", cost = { wood = 90 }, hp = 300 }, { name = "Reinforced tower", cost = { planks = 30, stone = 60 }, hp = 550 }, { name = "Stone tower", cost = { planks = 30, stone = 160 }, hp = 1000 },
        },
        plan = function(level)
            local l = { { 0, -1, 0, 3, 0, 3, "lib_stone_dark" } }
            for y = 0, 6 do
                local wood = level == 1 or (level == 2 and y > 2)
                table.insert(l, { 0, y, 0, 3, y + 1, 3, if wood then (if y % 3 == 2 then "lib_bark" else "planks") elseif y % 3 == 2 then "lib_stone_dark" else "lib_stone" })
            end
            table.insert(l, { -0.5, 7, -0.5, 3.5, 7.5, 3.5, "lib_wood_dark" })
            for _, c in { { -0.5, -0.5 }, { 2.5, -0.5 }, { -0.5, 2.5 }, { 2.5, 2.5 } } do
                table.insert(l, { c[1], 7.5, c[2], c[1] + 1, 8.5, c[2] + 1, if level < 3 then "lib_bark" else "lib_stone" })
            end
            table.insert(l, { 1.25, 7.5, 1.25, 1.75, 8.5, 1.75, "lantern_light" })
            return l
        end,
    },
    -- one for each kind of land: what grows nowhere else
    kitchen = {
        one = true, name = "Jam kitchen", land = "plains", about = "Makes jam, only in the plains", icon = "jam", age = 3, grows = "staff", size = 7, tall = 6, hp = 220, work = 30, cost = { planks = 60, iron = 15 }, staff = 4, makes = "jam", every = 14, act = "gather", who = "jam makers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone" } }
            local function box(...)
                table.insert(l, { ... })
            end
            -- a kitchen, open to the front, with a chimney
            box(0, 0, 0, 7, 3, 0.5, "planks")
            box(0, 0, 0.5, 0.5, 3, 3.5, "planks")
            box(6.5, 0, 0.5, 7, 3, 3.5, "planks")
            box(0, 0, 3.5, 0.5, 3, 4, "lib_bark")
            box(6.5, 0, 3.5, 7, 3, 4, "lib_bark")
            box(0.75, 0, 0.5, 2.5, 1.25, 2, "brick")
            box(1, 1.25, 0.75, 2.25, 1.75, 1.75, "lib_black")
            box(1.125, 1.75, 0.875, 2.125, 1.8125, 1.625, "lib_red")
            box(3, 0, 0.5, 6.25, 1, 1.5, "lib_wood_dark")
            for x = 3.25, 5.75, 0.625 do
                box(x, 1, 0.75, x + 0.375, 1.5, 1.25, "lib_red")
                box(x, 1.5, 0.75, x + 0.375, 1.625, 1.25, "lib_white")
            end
            box(-0.25, 3, -0.25, 7.25, 3.25, 4.25, "lib_wood_dark")
            box(0.25, 3.25, 0.25, 6.75, 3.75, 3.75, "lib_cloth_red")
            box(1.25, 3.75, 0.75, 2.25, 5, 1.75, "brick")
            -- berry rows before it
            for x = 0.5, 5, 2.25 do
                box(x, 0, 4.75, x + 1.5, 0.875, 6.5, "crop_green")
                box(x + 0.25, 0.875, 5, x + 0.5, 1, 5.25, "lib_red")
                box(x + 0.875, 0.875, 5.625, x + 1.125, 1, 5.875, "lib_red")
                box(x + 0.375, 0.875, 6.125, x + 0.625, 1, 6.375, "lib_red")
            end
            return l
        end,
    },
    coffee = {
        one = true, name = "Coffee garden", land = "forest", about = "Grows coffee, only in the forest", icon = "coffee", age = 3, grows = "staff", size = 7, tall = 5, hp = 160, work = 30, cost = { planks = 60, iron = 15 }, staff = 4, makes = "coffee", every = 14, act = "gather", who = "coffee growers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "tilled" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for x = 0.5, 5, 2.25 do
                for z = 0.5, 2.75, 2.25 do
                    box(x + 0.625, 0, z + 0.625, x + 0.875, 0.75, z + 0.875, "lib_bark")
                    box(x, 0.75, z, x + 1.5, 1.75, z + 1.5, "crop_green")
                    box(x + 0.25, 1.75, z + 0.25, x + 1.25, 2.25, z + 1.25, "crop_green")
                    box(x + 0.25, 1, z + 1.5, x + 0.5, 1.25, z + 1.5625, "lib_red")
                    box(x + 1, 1.375, z + 1.5, x + 1.25, 1.625, z + 1.5625, "lib_red")
                end
            end
            -- beans drying on racks, and sacks of them
            box(0.5, 0, 5, 3.5, 0.5, 6.5, "lib_wood_dark")
            box(0.625, 0.5, 5.125, 3.375, 0.5625, 6.375, "lib_bark")
            box(4.25, 0, 5, 5.25, 1, 6, "straw")
            box(5.5, 0, 5.25, 6.5, 0.875, 6.25, "straw")
            box(4.5, 1, 5.25, 5, 1.125, 5.75, "lib_bark")
            return l
        end,
    },
    tea = {
        one = true, name = "Tea terraces", land = "mountains", about = "Grow tea, only in the mountains", icon = "tea", age = 3, grows = "staff", size = 7, tall = 6, hp = 240, work = 30, cost = { planks = 40, stone = 40, iron = 15 }, staff = 4, makes = "tea", every = 14, act = "gather", who = "tea pickers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for i = 0, 2 do -- the highest at the back
                local z, h = i * 1.75, 3 - i
                box(0, 0, z, 7, h - 0.25, z + 1.75, "lib_stone")
                box(0.25, h - 0.25, z + 0.25, 6.75, h, z + 1.75, "dirt")
                for x = 0.5, 5.5, 1.25 do
                    box(x, h, z + 0.5, x + 1, h + 0.625, z + 1.375, "crop_green")
                end
            end
            box(5.25, 0, 5.5, 6.5, 0.75, 6.75, "straw")
            box(5.375, 0.75, 5.625, 6.375, 0.875, 6.625, "crop_green")
            return l
        end,
    },
    dates = {
        one = true, name = "Date grove", land = "desert", about = "Grows dates, only in the desert", icon = "dates", age = 3, grows = "staff", size = 7, tall = 7, hp = 160, work = 30, cost = { planks = 50, stone = 20, iron = 15 }, staff = 4, makes = "dates", every = 14, act = "gather", who = "date pickers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "sand" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for _, c in { { 1.5, 1.5, 5 }, { 5.25, 1.75, 4.25 }, { 1.75, 5.25, 4 } } do
                local x, z, h = c[1], c[2], c[3]
                box(x - 0.25, 0, z - 0.25, x + 0.25, h, z + 0.25, "lib_bark")
                box(x - 1.5, h, z - 0.375, x + 1.5, h + 0.25, z + 0.375, "crop_green")
                box(x - 0.375, h, z - 1.5, x + 0.375, h + 0.25, z + 1.5, "crop_green")
                box(x - 0.5, h + 0.25, z - 0.5, x + 0.5, h + 0.5, z + 0.5, "crop_green")
                box(x + 0.25, h - 0.625, z - 0.25, x + 0.625, h, z + 0.25, "su_hood")
                box(x - 0.625, h - 0.625, z - 0.25, x - 0.25, h, z + 0.25, "su_hood")
            end
            -- water between them
            box(3.5, 0, 3.5, 6.5, 0.375, 6.5, "lib_stone")
            box(3.875, 0.375, 3.875, 6.125, 0.4375, 6.125, "su_blue")
            return l
        end,
    },
    smokehouse = {
        one = true, name = "Smokehouse", land = "tundra", about = "Smokes fish, only in the snow", icon = "fish", age = 3, grows = "staff", size = 7, tall = 7, hp = 220, work = 30, cost = { planks = 60, iron = 15 }, staff = 4, makes = "fish", every = 14, act = "chop", who = "fish smokers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(0.5, 0, 0, 5, 3.5, 3.5, "lib_bark")
            box(2, 0, 3.5, 3.5, 2.25, 3.5625, "lib_black")
            box(0, 3.5, -0.25, 5.5, 4, 4, "lib_wood_dark")
            box(0.75, 4, 0.25, 4.75, 4.5, 3.25, "lib_white")
            box(2, 4.5, 1, 3.25, 5.5, 2.25, "lib_stone")
            -- fish on a rack
            box(0.5, 0, 5.25, 0.75, 2, 5.5, "lib_bark")
            box(6.25, 0, 5.25, 6.5, 2, 5.5, "lib_bark")
            box(0.25, 2, 5.25, 6.75, 2.25, 5.5, "lib_wood_dark")
            for x = 1.25, 5.25, 1 do
                box(x, 0.875, 5.3125, x + 0.5, 1.875, 5.4375, "lib_stone")
                box(x + 0.0625, 0.625, 5.3125, x + 0.4375, 0.875, 5.4375, "lib_stone_dark")
            end
            box(5.5, 0, 0.5, 6.75, 1, 3, "lib_bark")
            return l
        end,
    },
    -- what makes one good out of others: `uses` for each, never below KEEP of it
    firework_shop = {
        one = true, name = "Firework workshop", land = "volcano", about = "Makes fireworks, only by the volcano", icon = "fireworks", age = 3, grows = "staff", size = 7, tall = 7, hp = 200, work = 30, cost = { planks = 60, iron = 15 }, staff = 4, makes = "fireworks", every = 14, act = "hammer", who = "firework makers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(0.5, 0, 0.5, 6.5, 3, 3.5, "city_plaster")
            for _, x in { 0.25, 2.25, 4.25, 6.25 } do
                box(x, 0, 3.375, x + 0.5, 3, 3.75, "red_lacquer")
            end
            box(2.75, 0, 3.5, 4.25, 2.25, 3.5625, "lib_black")
            -- a tiled roof with its corners turned up
            box(-0.25, 3, -0.25, 7.25, 3.375, 4.5, "jade_tile")
            for _, x in { -0.25, 6.75 } do
                box(x, 3.375, -0.25, x + 0.5, 3.75, 0.25, "jade_tile")
                box(x, 3.375, 4, x + 0.5, 3.75, 4.5, "jade_tile")
            end
            box(0.75, 3.375, 0.5, 6.25, 3.875, 3.5, "jade_tile")
            box(1.75, 3.875, 1.25, 5.25, 4.375, 2.75, "jade_tile")
            for _, x in { 0.875, 5.625 } do
                box(x, 2.25, 4, x + 0.5, 2.875, 4.5, "paper_lamp")
            end
            -- rockets in their rack
            box(1, 0, 5.25, 1.25, 1.25, 5.75, "lib_bark")
            box(5.75, 0, 5.25, 6, 1.25, 5.75, "lib_bark")
            box(1, 0.75, 5.25, 6, 1, 5.75, "lib_wood_dark")
            for x = 1.5, 5, 0.875 do
                box(x, 0.25, 5.375, x + 0.375, 1.75, 5.625, "lib_cloth_red")
                box(x + 0.0625, 1.75, 5.4375, x + 0.3125, 2, 5.5625, "lib_gold")
            end
            return l
        end,
    },
    mill = {
        one = true, name = "Mill", about = "Grinds 2 food into 1 flour: the bakery makes bread of it", icon = "t_mill", age = 2, grows = "staff", size = 7, tall = 12, hp = 220, work = 30, cost = { wood = 120, stone = 40 }, staff = 3, makes = "flour", uses = { food = 2 }, every = 8, act = "gather", who = "millers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(1, 0, 0.5, 6, 1, 5, "lib_stone_dark")
            box(1.25, 1, 0.75, 5.75, 5, 4.75, "lib_white")
            box(1.5, 5, 1, 5.5, 6, 4.5, "planks")
            box(0.75, 6, 0.25, 6.25, 6.5, 5.25, "lib_wood_dark")
            box(1.5, 6.5, 1, 5.5, 7.5, 4.5, "lib_cloth_red")
            box(2.5, 7.5, 1.75, 4.5, 8.25, 3.75, "lib_cloth_red")
            box(3, 0, 4.75, 4, 2.25, 5.0625, "lib_black")
            box(2.75, 0, 4.75, 3, 2.5, 5.125, "lib_bark")
            box(4, 0, 4.75, 4.25, 2.5, 5.125, "lib_bark")
            -- the sails
            box(3.25, 4.75, 4.5, 3.75, 5.25, 5.75, "lib_bark")
            box(3.375, 1.5, 5.5, 3.625, 8.5, 5.75, "lib_wood_dark")
            box(0, 4.875, 5.5, 7, 5.125, 5.75, "lib_wood_dark")
            box(3.625, 5.75, 5.5, 4.75, 8.25, 5.625, "lib_white")
            box(2.25, 1.75, 5.5, 3.375, 4.25, 5.625, "lib_white")
            box(0.25, 5.125, 5.5, 2.75, 6.25, 5.625, "lib_white")
            box(4.25, 3.75, 5.5, 6.75, 4.875, 5.625, "lib_white")
            -- sacks
            box(0.25, 0, 5.25, 1.25, 1, 6.25, "straw")
            box(5.5, 0, 5.75, 6.5, 0.875, 6.75, "lib_white")
            return l
        end,
    },
    sawmill = {
        one = true, name = "Sawmill", about = "Saws 2 wood into 1 plank, and always leaves some wood for your buildings. A market turns planks back", icon = "t_sawmill", age = 2, grows = "staff", size = 7, tall = 6, hp = 220, work = 28, cost = { wood = 120 }, staff = 3, makes = "planks", uses = { wood = 2 }, every = 7, act = "chop", who = "sawyers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "dirt" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for _, c in { { 0, 0 }, { 6.5, 0 }, { 0, 4 }, { 6.5, 4 } } do
                box(c[1], 0, c[2], c[1] + 0.5, 3.25, c[2] + 0.5, "lib_bark")
            end
            box(-0.25, 3.25, -0.25, 7.25, 3.5, 4.75, "lib_wood_dark")
            box(0.25, 3.5, 0.25, 6.75, 4, 4.25, "su_hood")
            box(1, 4, 1, 6, 4.5, 3.5, "su_hood")
            -- the bench, a log on it, the blade
            box(0.75, 0, 1.75, 6.25, 0.875, 3, "lib_wood_dark")
            box(0.5, 0.875, 2, 3.75, 1.625, 2.75, "lib_bark")
            box(3.75, 0.875, 2, 6.25, 1.25, 2.75, "planks")
            box(3.25, 0.875, 2.3125, 4.25, 2.125, 2.4375, "lib_stone")
            box(3.5, 2.125, 2.3125, 4, 2.375, 2.4375, "lib_stone")
            -- planks to take away, logs to come
            box(4.25, 0, 5, 6.75, 0.375, 6.5, "planks")
            box(4.5, 0.375, 5.25, 6.5, 0.75, 6.25, "planks")
            box(0.5, 0, 5, 3, 0.75, 5.75, "lib_bark")
            box(0.5, 0, 5.875, 3, 0.75, 6.625, "lib_bark")
            box(0.625, 0.75, 5.375, 2.875, 1.5, 6.125, "lib_bark")
            return l
        end,
    },
    bakery = {
        one = true, name = "Bakery", about = "Bakes 1 flour into 1 bread: better soldiers and the City age need it", icon = "t_bakery", age = 3, grows = "staff", size = 7, tall = 7, hp = 260, work = 34, cost = { planks = 70, stone = 80 }, staff = 3, makes = "bread", uses = { flour = 1 }, every = 8, act = "gather", who = "bakers",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(0, 0, 0, 7, 3, 0.5, "lib_white")
            box(0, 0, 0.5, 0.5, 3, 3.75, "lib_white")
            box(6.5, 0, 0.5, 7, 3, 3.75, "lib_white")
            box(0, 0, 3.75, 0.5, 3, 4.25, "lib_bark")
            box(6.5, 0, 3.75, 7, 3, 4.25, "lib_bark")
            -- the oven, its fire and its chimney
            box(0.75, 0, 0.5, 3.75, 2.25, 2.5, "brick")
            box(1.5, 0.75, 2.5, 3, 1.75, 2.5625, "lib_black")
            box(1.625, 0.75, 2.5625, 2.875, 0.9375, 2.625, "lantern_light")
            box(-0.25, 3, -0.25, 7.25, 3.25, 4.5, "lib_wood_dark")
            box(0.25, 3.25, 0.25, 6.75, 3.75, 4, "lib_cloth_red")
            box(1.5, 3.25, 0.75, 2.75, 5.5, 2, "brick")
            -- a table with loaves, and more on the counter
            box(4.25, 0, 0.75, 6.25, 1, 2, "lib_wood_dark")
            box(4.5, 1, 1, 5.25, 1.375, 1.625, "straw")
            box(5.375, 1, 1, 6, 1.375, 1.625, "straw")
            box(1, 0, 5, 6, 0.875, 6, "planks")
            for x = 1.25, 5, 1.25 do
                box(x, 0.875, 5.125, x + 0.875, 1.25, 5.75, "straw")
            end
            return l
        end,
    },
    smithy = {
        one = true, name = "Smithy", about = "Makes 1 tools of 2 coal and 1 plank: for level 3, and iron at the market", icon = "t_smithy", age = 4, grows = "staff", size = 7, tall = 7, hp = 320, work = 40, cost = { planks = 100, stone = 150 }, staff = 3, makes = "tools", uses = { coal = 2, planks = 1 }, every = 11, act = "hammer", who = "smiths",
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(0, 0, 0, 7, 3, 0.5, "lib_stone")
            box(0, 0, 0.5, 0.5, 3, 3.75, "lib_stone")
            box(6.5, 0, 3.75, 7, 3, 4.25, "lib_bark")
            box(0, 0, 3.75, 0.5, 3, 4.25, "lib_bark")
            box(-0.25, 3, -0.25, 7.25, 3.25, 4.5, "lib_wood_dark")
            box(0.25, 3.25, 0.25, 6.75, 3.75, 4, "lib_stone_dark")
            -- the forge
            box(0.75, 0, 0.5, 3.25, 1, 2.25, "brick")
            box(1, 1, 0.75, 3, 1.125, 2, "lantern_light")
            box(1, 2.25, 0.5, 3, 5.5, 1.75, "brick")
            -- the anvil on its block, a trough
            box(4.25, 0, 2, 5.25, 0.625, 3, "lib_bark")
            box(4, 0.625, 2.25, 5.75, 1.125, 2.75, "lib_black")
            box(4.75, 0, 0.625, 6.25, 0.75, 1.5, "lib_wood_dark")
            box(4.875, 0.75, 0.75, 6.125, 0.8125, 1.375, "su_blue")
            box(0.5, 0, 5, 2, 0.625, 6.5, "lib_black")
            box(4.75, 0, 5.25, 6.5, 0.75, 6.25, "planks")
            return l
        end,
    },
    market = {
        one = true, name = "Market", about = "Trades the town's goods for things you can use: meat, wheat, logs, stone. Turns planks back into wood. Better things with every age. Press E at the stall", icon = "t_market", age = 1, size = 7, tall = 5, hp = 180, work = 20, cost = { wood = 80 },
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for i, z in { 0, 4 } do
                local x1 = if i == 1 then 7 else 2.5
                for _, x in { 0.25, x1 - 0.5 } do
                    box(x, 0, z + 0.25, x + 0.25, 3, z + 0.5, "lib_bark")
                    box(x, 0, z + 2, x + 0.25, 2.5, z + 2.25, "lib_bark")
                end
                box(0.5, 0, z + 1.25, x1 - 0.5, 1, z + 2, "planks")
                for x = 0, x1 - 0.5, 0.5 do
                    local c = if x % 1 == 0 then "lib_cloth_red" else "lib_white"
                    box(x, 3, z, x + 0.5, 3.25, z + 1.25, c)
                    box(x, 2.75, z + 1.25, x + 0.5, 3, z + 2.5, c)
                end
            end
            box(0.75, 1, 1.375, 1.75, 1.375, 1.875, "lib_red")
            box(2, 1, 1.375, 3, 1.375, 1.875, "straw")
            box(3.25, 1, 1.375, 4.25, 1.375, 1.875, "crop_green")
            box(4.5, 1, 1.375, 5.5, 1.5, 1.875, "lib_wood_dark")
            return l
        end,
    },
    well = {
        name = "Well", about = "Houses within 14 m can grow to level 2 and 3", icon = "t_well", age = 2, size = 3, tall = 4, hp = 150, work = 14, cost = { wood = 20, stone = 40 },
        plan = function()
            local l = { { 0, -1, 0, 3, 0, 3, "lib_stone_dark" } }
            local function box(...)
                table.insert(l, { ... })
            end
            box(0.5, 0, 0.5, 2.5, 0.875, 2.5, "lib_stone")
            box(0.875, 0.25, 0.875, 2.125, 0.875, 2.125, "lib_water_blue")
            for _, x in { 0.5, 2.25 } do
                box(x, 0.875, 1.375, x + 0.25, 2.75, 1.625, "lib_bark")
            end
            box(0.75, 2.25, 1.375, 2.25, 2.375, 1.625, "lib_wood_dark")
            box(1.375, 1.5, 1.375, 1.625, 2.25, 1.625, "straw")
            box(1.25, 1.125, 1.25, 1.75, 1.5, 1.75, "planks")
            box(0.25, 2.75, 0.375, 2.75, 3, 2.625, "lib_cloth_red")
            box(0.25, 3, 0.75, 2.75, 3.25, 2.25, "lib_cloth_red")
            box(0.25, 3.25, 1.125, 2.75, 3.5, 1.875, "lib_cloth_red")
            return l
        end,
    },
    station = {
        one = true, name = "Station", about = "Trains go from here to the stations of other towns, with the goods you let them take and with you", icon = "t_station", age = 3, size = 7, tall = 7, hp = 400, work = 60, cost = { planks = 120, stone = 120 },
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "lib_stone" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for _, c in { { 0, 0 }, { 6, 0 }, { 0, 6 }, { 6, 6 } } do
                box(c[1], 0, c[2], c[1] + 1, 0.5, c[2] + 1, "lib_stone_dark")
                box(c[1] + 0.25, 0.5, c[2] + 0.25, c[1] + 0.75, 4, c[2] + 0.75, "lib_bark")
                box(c[1], 2.5, c[2], c[1] + 1, 3, c[2] + 1, "lantern_light")
            end
            box(-0.5, 4, -0.5, 7.5, 4.25, 7.5, "lib_wood_dark")
            box(0, 4.25, 0, 7, 4.75, 7, "su_blue")
            box(1, 4.75, 1, 6, 5.25, 6, "su_blue")
            box(2, 5.25, 2, 5, 5.75, 5, "su_blue")
            box(3, 5.75, 3, 4, 6.75, 4, "lib_white")
            return l
        end,
    },
    -- the wonders: one for each land, for a great city (what they give is in wonders.luau)
    crown = wonder("Harvest Crown", "plains", "Whoever comes by heals slowly for 2 hours", function(box)
        steps(box, { { 0, "lib_stone" }, { 1.5, "crop_green" }, { 3, "lib_stone" } })
        for _, c in { { 1.75, 1.75 }, { 8.25, 1.75 }, { 1.75, 8.25 }, { 8.25, 8.25 } } do
            box(c[1], 1, c[2], c[1] + 1, 9, c[2] + 1, "lib_wood_dark")
            box(c[1] - 0.5, 9, c[2] - 0.5, c[1] + 1.5, 11, c[2] + 1.5, "straw")
            box(c[1], 11, c[2], c[1] + 1, 12, c[2] + 1, "lib_gold")
        end
        box(3.5, 1, 3.5, 7.5, 8, 7.5, "straw")
        box(3, 5, 3, 8, 5.5, 8, "lib_cloth_red")
        box(2.5, 8, 2.5, 8.5, 9, 8.5, "lib_wood_dark")
        box(3, 9, 3, 8, 11, 8, "straw")
        box(2.5, 11, 2.5, 8.5, 12, 8.5, "lib_gold")
        box(3.5, 12, 3.5, 7.5, 12.5, 7.5, "straw")
        for k = 0, 2 do
            local a = 2.5 + k * 2.5
            for _, q in { { a, 2.5 }, { a, 7.5 }, { 2.5, a }, { 7.5, a } } do
                box(q[1], 12, q[2], q[1] + 1, if k == 1 then 15 else 14, q[2] + 1, "lib_gold")
            end
        end
        box(5, 12.5, 5, 6, 16, 6, "lib_wood_dark")
        box(4.5, 16, 4.5, 6.5, 18, 6.5, "lantern_light")
    end),
    worldtree = wonder("World Tree", "forest", "Whoever comes by runs faster for 2 hours", function(box)
        steps(box, { { 0, "lib_stone" }, { 1.5, "lib_leaf_dark" } })
        for _, q in { { 2, 5, 9, 6 }, { 5, 2, 6, 9 }, { 3, 3, 8, 8 } } do
            box(q[1], 1, q[2], q[3], 4, q[4], "lib_bark")
        end
        box(4, 4, 4, 7, 17, 7, "lib_bark")
        for _, q in { { 0.5, 9, 4.5, 4, 1 }, { 7, 11, 5, 3.5, 1 }, { 4.5, 10, 0.5, 1, 3.5 }, { 5.5, 12, 7, 1, 3.5 } } do
            box(q[1], q[2], q[3], q[1] + q[4], q[2] + 1, q[3] + q[5], "lib_bark")
        end
        box(-1, 10, 3, 3, 13, 7, "lib_leaf")
        box(8, 12, 3.5, 12, 15, 7.5, "lib_leaf_light")
        box(3, 11, -1, 7, 14, 3, "lib_leaf_dark")
        box(4, 13, 8, 8, 16, 12, "lib_leaf")
        box(1.5, 15, 1.5, 9.5, 18, 9.5, "lib_leaf")
        box(2.5, 18, 2.5, 8.5, 20, 8.5, "lib_leaf_light")
        box(4, 20, 4, 7, 21.5, 7, "lib_leaf")
        for _, q in { { 0, 9, 4 }, { 10, 11, 5 }, { 4.5, 10, 0 }, { 6, 12, 10 }, { 2, 14, 2 }, { 8, 14, 8 }, { 8, 14, 2 }, { 2, 14, 8 } } do
            box(q[1], q[2], q[3], q[1] + 0.75, q[2] + 1, q[3] + 0.75, "lantern_light")
        end
    end),
    skystair = wonder("Sky Stair", "mountains", "Whoever comes by takes less harm for 2 hours", function(box)
        steps(box, { { 0, "lib_stone_dark" }, { 1, "lib_stone" } })
        box(2.5, 1, 2.5, 8.5, 18, 8.5, "lib_stone")
        for y = 5, 17, 4 do
            box(2.25, y, 2.25, 8.75, y + 0.5, 8.75, "lib_stone_dark")
        end
        for k = 0, 27 do -- a stair around the tower, half a metre at a time
            local side, at = k // 7, k % 7 * 1.0
            local x, z = 0, 0
            if side == 0 then
                x, z = 1.5 + at, 1.5
            elseif side == 1 then
                x, z = 8.5, 1.5 + at
            elseif side == 2 then
                x, z = 8.5 - at, 8.5
            else
                x, z = 1.5, 8.5 - at
            end
            box(x, 1.5 + k * 0.5, z, x + 1, 2 + k * 0.5, z + 1, "lib_stone_dark")
        end
        box(1.5, 18, 1.5, 9.5, 19, 9.5, "lib_stone_dark")
        for _, c in { { 1.5, 1.5 }, { 8.5, 1.5 }, { 1.5, 8.5 }, { 8.5, 8.5 } } do
            box(c[1], 19, c[2], c[1] + 1, 21, c[2] + 1, "lib_stone")
        end
        box(4.5, 19, 4.5, 6.5, 23, 6.5, "lib_crystal")
        box(5, 23, 5, 6, 24.5, 6, "lib_crystal")
    end),
    sunstep = wonder("Sun Pyramid", "desert", "Whoever comes by hits harder for 2 hours", function(box)
        for k = 0, 4 do
            box(k, k * 2, k, 11 - k, k * 2 + 1.75, 11 - k, "lib_bone")
            box(k + 0.25, k * 2 + 1.75, k + 0.25, 10.75 - k, k * 2 + 2, 10.75 - k, "lib_gold")
            box(4.5, k * 2, 11 - k, 6.5, k * 2 + 1, 11.5 - k, "lib_stone")
        end
        box(4.5, 10, 4.5, 6.5, 12, 6.5, "lib_bone")
        box(4, 12, 4, 7, 12.5, 7, "lib_gold")
        box(4.5, 12.5, 4.5, 6.5, 14.5, 6.5, "lantern_light")
        for _, c in { { 0, 0 }, { 10, 0 }, { 0, 10 }, { 10, 10 } } do
            box(c[1] + 0.25, 1.75, c[2] + 0.25, c[1] + 0.75, 7, c[2] + 0.75, "lib_bone")
            box(c[1], 7, c[2], c[1] + 1, 8, c[2] + 1, "lib_gold")
        end
    end),
    froststar = wonder("Frost Star", "tundra", "Whoever comes by jumps higher for 2 hours", function(box)
        steps(box, { { 0, "lib_stone" }, { 1.5, "lib_white" } })
        for _, c in { { 0.5, 5 }, { 9.5, 5 }, { 5, 0.5 }, { 5, 9.5 } } do
            box(c[1], 1, c[2], c[1] + 1, 8, c[2] + 1, "lib_white")
            box(c[1] + 0.25, 8, c[2] + 0.25, c[1] + 0.75, 10, c[2] + 0.75, "lib_crystal")
        end
        box(3.5, 1, 3.5, 7.5, 10, 7.5, "lib_white")
        box(4, 10, 4, 7, 15, 7, "lib_crystal")
        box(1.5, 16, 5, 9.5, 17, 6, "lib_crystal")
        box(5, 16, 1.5, 6, 17, 9.5, "lib_crystal")
        box(5, 12.5, 5, 6, 21, 6, "lib_crystal")
        box(4.25, 15.25, 4.25, 6.75, 17.75, 6.75, "lantern_light")
    end),
    jadepagoda = wonder("Jade Pagoda", "volcano", "Whoever comes by has skills ready sooner for 2 hours", function(box)
        steps(box, { { 0, "basalt" }, { 1, "city_blocks" } })
        for k = 0, 4 do -- five storeys, each smaller than the one below
            local d, y = 2 + k * 0.5, 1 + k * 3.5
            box(d, y, d, 11 - d, y + 2.75, 11 - d, "city_plaster")
            for _, a in { d, 10.5 - d } do
                for _, b in { d, 10.5 - d } do
                    box(a - 0.0625, y, b - 0.0625, a + 0.5625, y + 2.75, b + 0.5625, "red_lacquer")
                end
            end
            box(4.75, y, d - 0.0625, 6.25, y + 1.75, 11.0625 - d, "lib_black")
            box(d - 0.0625, y + 0.5, 4.75, 11.0625 - d, y + 1.75, 6.25, "lib_black")
            box(d - 1, y + 2.75, d - 1, 12 - d, y + 3.125, 12 - d, "jade_tile")
            box(d - 0.5, y + 3.125, d - 0.5, 11.5 - d, y + 3.5, 11.5 - d, "jade_tile")
            for _, a in { d - 1, 11.5 - d } do
                for _, b in { d - 1, 11.5 - d } do
                    box(a, y + 3.125, b, a + 0.5, y + 3.625, b + 0.5, "lib_gold")
                    box(a, y + 2, b, a + 0.5, y + 2.75, b + 0.5, "paper_lamp")
                end
            end
        end
        box(4.25, 18.5, 4.25, 6.75, 19.25, 6.75, "jade_tile")
        box(5, 19.25, 5, 6, 23, 6, "lib_gold")
        box(4.75, 20.5, 4.75, 6.25, 21.5, 6.25, "paper_lamp")
    end),
    -- walls and gates stand along a line, not on a square
    wall = { name = "Wall", about = "Click where it starts, then where it ends. Its lamps keep the dead away: close a ring of walls, with a gate, and all inside is safe", icon = "t_wall", work = 1, age = 2, line = true, tiers = {
        { name = "Wooden wall", cost = { wood = 2 }, hp = 60 }, { name = "Reinforced wall", cost = { wood = 1, stone = 2 }, hp = 110 }, { name = "Stone wall", cost = { stone = 4 }, hp = 200 },
    } },
    gate = { name = "Gate", about = "Opens for your people, shuts when raiders are near", icon = "t_gate", work = 20, age = 2, line = true, tiers = {
        { name = "Wooden gate", cost = { wood = 40 }, hp = 300 }, { name = "Reinforced gate", cost = { wood = 20, stone = 30 }, hp = 500 }, { name = "Stone gate", cost = { stone = 70 }, hp = 900 },
    } },
}
T.B = B
-- What a building is for, the columns of the build menu. It follows from what the building does, so a new one finds its place by itself.
T.PURPOSES = { "economy", "town", "army", "defence" }
function T.purpose(kind)
    local def = B[kind]
    return if def.staff then "economy" elseif def.army then "army" elseif def.tiers then "defence" else "town"
end
T.BUILD = { "house", "farm", "camp", "store", "market", "mill", "sawmill", "quarry", "goldmine", "range", "barracks", "wall", "gate", "tower", "bakery", "coalpit", "ironmine", "stable", "smithy", "road", "well", "station" } -- by age
local NUMBERED = { "center", "house", "store", "farm", "barracks", "range", "tower", "wall", "gate", "camp", "quarry", "coalpit", "kitchen", "coffee", "tea", "dates", "smokehouse", "goldmine", "mill", "sawmill", "bakery", "smithy", "market", "stable", "well", "crown", "worldtree", "skystair", "sunstep", "froststar", "station", "firework_shop", "jadepagoda", "ironmine" } -- only add at the end
local NUMBER = {}
for i, k in NUMBERED do
    NUMBER[k] = i
end

-- People. every: seconds between blows.
local U = {
    villager = { name = "Villager", plural = "villagers", icon = "t_villager", cost = { food = 50 }, hp = 35, time = 18, damage = 4, range = 1.9, every = 1.2 },
    -- Soldiers. line: who they are the better or lesser kind of; age: the one that opens them; power: what
    -- one counts for in a raid nobody sees; tool, shield: what they hold. Each has a body of its own, the rig town_<kind>.
    militia = { line = "foot", age = 2, power = 1, name = "Militia", plural = "militia", icon = "iron_axe", cost = { food = 40, wood = 20 }, hp = 60, time = 14, damage = 8, range = 2.1, every = 1, sight = 13, tool = "tl_axe", shield = "tl_buckler" },
    warrior = { line = "foot", age = 3, power = 1.7, name = "Swordsman", plural = "swordsmen", icon = "t_warrior", cost = { bread = 15, iron = 2 }, hp = 100, time = 20, damage = 13, range = 2.1, every = 0.9, sight = 13, tool = "tl_sword" },
    knight = { line = "foot", age = 4, power = 3, name = "Knight", plural = "knights", icon = "iron_helmet", cost = { bread = 25, iron = 4, starstone = 1 }, hp = 190, time = 28, damage = 22, range = 2.2, every = 0.9, sight = 14, tool = "tl_sword", shield = "tl_shield" },
    slinger = { line = "far", age = 2, power = 0.8, name = "Slinger", plural = "slingers", icon = "t_sling", cost = { food = 30, stone = 10 }, hp = 35, time = 12, damage = 6, range = 11, every = 1.5, sight = 14, tool = "tl_sling", shot = "p_stone" },
    archer = { line = "far", age = 3, power = 1.3, name = "Archer", plural = "archers", icon = "t_archer", cost = { bread = 10, planks = 15 }, hp = 50, time = 16, damage = 10, range = 14, every = 1.4, sight = 16, tool = "tl_bow" },
    crossbow = { line = "far", age = 4, power = 2.1, name = "Crossbowman", plural = "crossbowmen", icon = "t_crossbow", cost = { bread = 20, planks = 20, iron = 3 }, hp = 75, time = 22, damage = 26, range = 17, every = 2.4, sight = 19, tool = "tl_crossbow" },
    horseman = { line = "horse", age = 3, power = 2, name = "Horseman", plural = "horsemen", icon = "horses", cost = { bread = 15, planks = 10, horses = 1 }, hp = 120, time = 20, damage = 16, range = 2.8, every = 1.1, sight = 22, body = "horse", rider = "tl_horseman", pace = 1.45 },
    lancer = { line = "horse", age = 4, power = 3.6, name = "Lancer", plural = "lancers", icon = "t_lancer", cost = { bread = 25, iron = 4, horses = 1 }, hp = 210, time = 28, damage = 30, range = 2.9, every = 1.2, sight = 24, body = "horse", rider = "tl_lancer", pace = 1.45 },
}
for _, u in U do
    u.soldier = u.line ~= nil
end
T.U = U
local ROLES = { "villager", "warrior", "archer", "militia", "knight", "slinger", "crossbow", "horseman", "lancer" } -- only add at the end
T.LINES = { foot = { "militia", "warrior", "knight" }, far = { "slinger", "archer", "crossbow" }, horse = { "horseman", "lancer" } } -- from the weakest

local FIRMER = 1.5 -- a wall, gate or tower with Roman concrete in it

-- What a building has of something (posts, beds, rooms, room for goods) at its level.
local function amount(b, what)
    local tiers = B[b.kind].tiers
    if tiers and what == "hp" then
        return tiers[b.level or 1].hp * (if b.kind == "wall" then b.len else 1) * (if b.firm then FIRMER else 1)
    end
    local n = B[b.kind][what]
    local level = if what == "staff" and b.way == 2 then 2 else b.level or 1
    return n and math.floor(n * (GROWS[what] and GROWS[what][level] or 1) + 0.001)
end
T.amount = amount

-- A plan turned so that its front (+z) looks another way: 0 +z, 1 -x, 2 -z, 3 +x.
local function turned(b, s, turn)
    local x0, z0, x1, z1 = b[1], b[3], b[4], b[6]
    for _ = 1, turn do
        x0, z0, x1, z1 = s - z1, x0, s - z0, x1
    end
    return x0, z0, x1, z1
end

local FRONT = { [0] = { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 0 } }

local function cost_text(cost, times)
    local out = {}
    for _, k in KINDS do
        if cost[k] then
            table.insert(out, math.ceil(cost[k] * (times or 1)) .. " " .. good(k))
        end
    end
    return if #out > 0 then table.concat(out, ", ") else "Free"
end
T.cost_text = cost_text

-- What a building costs this town (the builder's tree makes them cheaper).
-- (level: of a wall, gate or tower, which are better built in each age; nil: as built now)
local function price(t, kind, level)
    local out, share = {}, 1 - 0.06 * T.rank("frugal")
    for k, n in B[kind].cost or B[kind].tiers[level or T.tier(t)].cost do
        out[k] = n * share
    end
    return out
end
T.price = price
-- Walls, gates and towers: 1 wood, 2 half stone, 3 stone. What the town's age can build.
function T.tier(t)
    return math.clamp(t.age - 1, 1, 3)
end
-- What to call a building.
function T.called(t, kind, level)
    local def = B[kind]
    return if def.tiers then def.tiers[level or T.tier(t)].name else def.name
end

local function can_pay(t, cost, times)
    for k, n in cost do
        if t.stock[k] < math.ceil(n * (times or 1)) then
            return false
        end
    end
    return true
end
T.can_pay = can_pay

local function pay(t, cost, times)
    if not can_pay(t, cost, times) then
        return false
    end
    for k, n in cost do
        t.stock[k] -= math.ceil(n * (times or 1))
    end
    t.dirty = true
    return true
end

local function lacks(t, cost, times)
    for _, k in KINDS do
        if cost[k] and t.stock[k] < math.ceil(cost[k] * (times or 1)) then
            local most = math.ceil(cost[k] * (times or 1)) -- (planks would do, sawn for it or not)
            return "Not enough " .. good(k) .. ": " .. cost_text(cost, times)
                .. (if k == "wood" and t.stock.wood + T.BACK * math.max(0, t.stock.planks - (cost.planks or 0) * (times or 1)) >= most then ". A market turns planks into wood" else "")
        end
    end
    return nil
end
T.lacks, T.pay = lacks, pay

-- What must be done first for a building of this kind (nil: nothing).
function T.locked(t, kind)
    local age = B[kind].age or 1
    local people = B[kind].people
    return if t.age < age then "Opens in the " .. AGES[age].name .. " age"
        elseif people and T.heads(t, "villager") < people then "Needs a city of " .. people .. " villagers: you have " .. T.heads(t, "villager")
        else nil
end

-- The one building of a kind that a town has room for: standing or being built already.
function T.standing(t, kind)
    for _, b in t.builds do
        if B[kind].one and b.kind == kind then
            return b
        end
    end
    return nil
end

-- What a building works with is short: which good (nil: enough). Food and wood are needed for
-- people and houses as well, so the last KEEP of them are left.
-- Sawyers leave more wood: as much as the dearest new building takes, and with more room in the stores a
-- share of it (Ricardo, 2027-01-01: planks ate all the wood). Not while planks are what the player pushes.
local SPUR = { faster = 1.5, seconds = 60 } -- after a player lent a hand there
T.SPUR = SPUR
local KEEP = { food = 60, wood = 60 }
local SPARED = { share = 0.3, most = 400 }
T.BACK = 2 -- wood for a plank turned back at the market: all that went into it, so planks are wood kept in a second place
function T.leaves(t, kind, k)
    if kind ~= "sawmill" or T.pushed(t, "planks") then
        return KEEP[k] or 0
    end
    local dear = 0
    for _, other in T.BUILD do
        if (B[other].age or 1) <= t.age then
            dear = math.max(dear, B[other].cost and B[other].cost.wood or 0)
        end
    end
    return math.max(dear, math.min(SPARED.most, math.floor(T.cap(t) * SPARED.share)))
end
function T.starved(t, kind)
    for k, n in B[kind].uses or {} do
        if t.stock[k] < n + T.leaves(t, kind, k) then
            return k
        end
    end
    return nil
end

-- Makes n of a building's good out of what it takes, as far as there is enough. Returns how many.
function T.craft(t, kind, n)
    for k, each in B[kind].uses or {} do
        n = math.min(n, (t.stock[k] - T.leaves(t, kind, k)) / each)
    end
    n = math.max(0, n)
    for k, each in B[kind].uses or {} do
        t.stock[k] -= n * each
    end
    return n
end

-- What the next age asks for: { age, name, opens, rows = { { text, ok } }, ready }, or nil at the last.
function T.next_age(t)
    local a = AGES[t.age + 1]
    if not a then
        return nil
    end
    local out = { name = a.name, opens = a.opens, rows = {}, ready = true }
    local function row(text, ok)
        table.insert(out.rows, { text, ok })
        out.ready = out.ready and ok
    end
    local have, people = {}, 0
    for _, b in t.builds do
        have[b.kind] = (have[b.kind] or 0) + (if b.done then 1 else 0)
    end
    for _, u in t.units do
        people += if u.def.soldier then 0 else 1
    end
    for _, kind in T.BUILD do
        local n = a.needs[kind]
        if n then
            row(B[kind].name .. " " .. math.min(n, have[kind] or 0) .. "/" .. n, (have[kind] or 0) >= n)
        end
    end
    row("Villagers " .. math.min(people, a.people) .. "/" .. a.people, people >= a.people)
    for _, k in KINDS do
        if a.cost[k] then
            row(string.upper(string.sub(good(k), 1, 1)) .. string.sub(good(k), 2) .. " " .. math.floor(math.min(t.stock[k], a.cost[k])) .. "/" .. a.cost[k], t.stock[k] >= a.cost[k])
        end
    end
    return out
end

-- Begin the next age. Returns why not, or nil.
function T.advance(t)
    local a = T.next_age(t)
    if not a then
        return "This is the last age"
    elseif t.aging then
        return "Already on the way: " .. math.ceil(t.aging) .. " s"
    end
    for _, r in a.rows do
        if not r[2] then
            return "Still needed: " .. r[1]
        end
    end
    pay(t, AGES[t.age + 1].cost)
    t.aging = AGES[t.age + 1].seconds
    return nil
end

-- `t.aging` seconds are over.
local function age_up(t)
    t.age, t.aging, t.dirty = math.min(#AGES, t.age + 1), nil, true
    local m = T.middle_of(t.builds[1])
    T.restyle(t)
    sound.at("horn", m, 0.5)
    for k = 0, 5 do
        local a = k * math.pi / 3
        require("flair").effect("poof", { x = m.x + math.cos(a) * 6, y = m.y + 7, z = m.z + math.sin(a) * 6 })
    end
    T.tell(t, "Your town is a " .. AGES[t.age].name .. " now. New: " .. AGES[t.age].opens, 10)
    game.track("town_age_" .. t.age, hand(t))
    T.credit(t, "age", t.age)
end

T.age_up = age_up

-- The next level of a building: what it costs (nil: there is none), what it brings, why not now.
function T.up_cost(t, b)
    if B[b.kind].tiers then
        return if b.level < 3 then price(t, b.kind, math.max(b.level + 1, T.tier(t))) else nil
    end
    local l = B[b.kind].grows and LEVELS[b.level + 1]
    if not l then
        return nil
    end
    local out = {}
    for k, n in price(t, b.kind) do
        out[k] = math.ceil(n * l.times)
    end
    for _, k in { "stone", "planks", "tools" } do
        if l[k] then
            out[k] = (out[k] or 0) + l[k]
        end
    end
    if b.kind == "house" and b.level == 2 then
        out.bread = 25
    end
    return out
end
-- Metres between the walls of two buildings.
local function gap(b, o)
    local bs, os = B[b.kind].size, B[o.kind].size
    return math.max(math.abs(o.x + os / 2 - b.x - bs / 2), math.abs(o.z + os / 2 - b.z - bs / 2)) - (bs + os) / 2
end
local function has_near(t, b, kind, reach)
    for _, o in t.builds do
        if o.kind == kind and o.done and gap(b, o) <= reach then
            return true
        end
    end
    return false
end
-- What a house (a building, or { kind, x, z, level }) still wants before its next level; nil: nothing.
function T.wants(t, b)
    if b.kind ~= "house" then
        return nil
    elseif not has_near(t, b, "well", WELL) then
        return "Wants a well within " .. WELL .. " m"
    elseif (b.level or 1) < 2 then
        return nil
    elseif not has_near(t, b, "market", STALLS) then
        return "Wants the market within " .. STALLS .. " m"
    end
    for k in TREATS do
        if t.stock[k] >= 1 then
            return nil
        end
    end
    return "Wants a treat in the warehouses, like jam or coffee: made in this land's own building"
end
-- How a house likes its place: what it makes a workplace faster is times this, and why (nil: nothing special).
function T.mood(t, b)
    local bad, good
    for _, o in t.builds do
        if o.done and SOOT[o.kind] and gap(b, o) <= MOOD.bad then
            bad = o.kind
        elseif o.done and o.kind == "market" and gap(b, o) <= MOOD.good then
            good = o.kind
        end
    end
    return (if bad then MOOD.less else 1) * (if good then MOOD.more else 1), bad, good
end
-- What a building means to a house near it, for the lines from above: "good", "bad" or nil.
function T.neighbour(b, o)
    local d = gap(b, o)
    return if SOOT[o.kind] then (if d <= MOOD.bad then "bad" else nil)
        elseif (o.kind == "well" and d <= WELL) or (o.kind == "market" and d <= MOOD.good) then "good"
        else nil
end
-- way: 2 for masters at level 3
function T.up_brings(b, way)
    if way == 2 then
        local m = MASTERS[b.kind]
        return "Stays at " .. amount(b, "staff") .. " villagers, but they work " .. math.floor(((if m then MASTERS.with_side else MASTERS.faster) - 1) * 100 + 0.5) .. "% faster" .. (if m then " and bring 1 " .. good(m.side) .. " for every " .. MASTERS.every .. " " .. good(B[b.kind].makes) else "") .. ". You cannot change it later"
    end
    if B[b.kind].tiers then
        return "Stands much longer" .. (if b.kind == "tower" then ", shoots further and harder" else "")
    end
    local what = B[b.kind].grows
    local to = { kind = b.kind, level = b.level + 1 }
    local n = amount(to, if what == "hp" then "hp" else what)
    return if what == "staff" then "work for " .. n .. " villagers instead of " .. amount(b, what)
        elseif what == "homes" then "room for " .. n .. " people instead of " .. amount(b, what) .. ", and workplaces close by work faster still"
        elseif what == "holds" then "room for " .. n .. " of everything instead of " .. amount(b, what)
        elseif what == "army" then n .. " soldiers instead of " .. amount(b, what)
        else "shoots further and harder"
end
function T.up_short(t, b)
    if B[b.kind].tiers then
        return if T.tier(t) <= b.level then T.called(t, b.kind, b.level + 1) .. ": in the " .. AGES[b.level + 2].name .. " age" else lacks(t, T.up_cost(t, b), if b.kind == "wall" then b.len else 1)
    end
    local l = LEVELS[b.level + 1]
    if t.age < l.age then
        return "Level " .. b.level + 1 .. " opens in the " .. AGES[l.age].name .. " age"
    end
    local want = T.wants(t, b)
    if want then
        return want
    end
    return lacks(t, T.up_cost(t, b))
end
-- Is there something to upgrade here in this age? "ready": now, "short": something is missing (and what); nil: no.
-- (Not for pieces of wall: there are too many of them.)
function T.up_state(t, b)
    if b.kind == "center" then
        local a = not t.aging and T.next_age(t)
        return if a and a.ready then "ready" else nil
    elseif not b.done or b.grow or b.kind == "wall" or not T.up_cost(t, b) then
        return nil
    elseif if B[b.kind].tiers then T.tier(t) <= b.level else t.age < LEVELS[b.level + 1].age then
        return nil
    end
    local why = T.up_short(t, b)
    return if why then "short" else "ready", why
end
function T.upgrade(t, b, way)
    if not b.done or b.grow or not T.up_cost(t, b) then
        return "Not now"
    end
    local why = T.up_short(t, b)
    if why then
        return why
    end
    pay(t, T.up_cost(t, b), if b.kind == "wall" then b.len else 1)
    b.way_to = if way == 2 and b.level == 2 and B[b.kind].staff then 2 else nil
    b.grow, b.to = 0, if B[b.kind].tiers then T.tier(t) else nil
    T.send_builders(t, b)
    return nil
end

-- Every wall, gate and tower that this age builds better, as far as the goods go. Returns how many
-- were begun, how many there are, and what stopped it.
function T.up_all(t)
    local n, all, why = 0, 0, nil
    for _, b in t.builds do
        if B[b.kind].tiers and b.done and not b.grow and b.level < T.tier(t) then
            all += 1
            local no = T.upgrade(t, b)
            n += if no then 0 else 1
            why = why or no
        end
    end
    return n, all, why
end

-- Houses close to a workplace make it faster: 0 to NEARBY.most. A place is { x, z, size }.
function T.nearby(t, x, z, size)
    local n = 0
    for _, o in t.builds do
        if o.kind == "house" and o.done then
            local gap = math.max(math.abs(o.x + 2.5 - x - size / 2), math.abs(o.z + 2.5 - z - size / 2)) - 2.5 - size / 2
            n += if gap <= NEARBY.gap then NEARBY.each * o.level * T.mood(t, o) else 0
        end
    end
    return math.min(NEARBY.most, n)
end

-- Rich ground for a kind of workplace around a place: a list of { x, z }.
function T.rich_spots(kind, x, z, reach)
    local out, c = {}, RICH.cell
    for cx = (x - reach) // c, (x + reach) // c do
        for cz = (z - reach) // c, (z + reach) // c do
            local h = bit32.bxor(cx * 73856093, cz * 19349663)
            h = bit32.bxor(h, bit32.rshift(h, 13)) % 65536
            local k = RICH.kinds[h % (#RICH.kinds + 2) + 1] -- (two in six have none)
            if k == kind then
                table.insert(out, { x = cx * c + 8 + h // 6 % (c - 16), z = cz * c + 8 + h // 131 % (c - 16) })
            end
        end
    end
    return out
end
function T.is_rich(kind, x, z)
    local mx, mz = x + (B[kind].size or 0) / 2, z + (B[kind].size or 0) / 2
    for _, s in T.rich_spots(kind, mx, mz, RICH.radius) do
        if (s.x - mx) ^ 2 + (s.z - mz) ^ 2 <= RICH.radius ^ 2 then
            return true
        end
    end
    return false
end
-- How much faster a workplace is than a plain one: houses near it, the ground, masters.
function T.faster(t, b)
    if b.rich == nil then
        b.rich = T.is_rich(b.kind, b.x, b.z)
    end
    return (1 + T.nearby(t, b.x, b.z, B[b.kind].size)) * (1 + (t.fair or 0)) * (if b.rich then RICH.faster else 1) * (if b.way ~= 2 then 1 elseif MASTERS[b.kind] then MASTERS.with_side else MASTERS.faster) * (1 + 0.02 * T.rank("foreman"))
end

-- How much of each good the stores hold, and what still fits of one.
-- (Asked for every good, by every workplace, many times a tick: so counted once in each.)
function T.cap(t)
    local now = game.time()
    if t.cap_at == now and t.cap_of == #t.builds then
        return t.cap_n
    end
    local n = 0
    for _, b in t.builds do
        n += if b.done then amount(b, "holds") or 0 else 0
    end
    t.cap_at, t.cap_of, t.cap_n = now, #t.builds, math.floor(n * (1 + 0.04 * T.rank("shelves")))
    return t.cap_n
end
function T.room(t, res)
    return math.max(0, T.cap(t) - t.stock[res])
end

-- Villagers at work in a building that makes something.
function T.staff(t, b)
    local out = {}
    for _, u in t.units do
        if u.job.type == "staff" and u.job.b == b then
            table.insert(out, u)
        end
    end
    return out
end

function T.homes(t)
    local n = 0
    for _, b in t.builds do
        if b.done then
            n += amount(b, "homes") or 0
        end
    end
    return math.min(n, MOST)
end

-- People of one kind (or of one line of soldiers) there are, and on the way. (Soldiers live in their barracks, not in houses.)
function T.heads(t, kind)
    local n = 0
    for _, u in t.units do
        n += if u.kind == kind or u.def.line == kind then 1 else 0
    end
    for _, b in t.builds do
        for _, q in b.queue do
            n += if q == kind or U[q].line == kind then 1 else 0
        end
    end
    return n
end

-- How many soldiers of a line have a bed, and how many of them the players want.
function T.army(t, line)
    local beds, want = 0, 0
    for _, b in t.builds do
        local def = B[b.kind]
        if b.done and def.line == line then
            beds += amount(b, "army")
            want += b.army
        end
    end
    return beds, want
end

function T.soldiers(t)
    return T.heads(t, "foot") + T.heads(t, "far") + T.heads(t, "horse")
end

-- Every cell a building stands on.
local function cells_of(b)
    local out = {}
    if b.len then
        for k = 0, b.len - 1 do
            table.insert(out, { b.x + (if b.turn == 0 then k else 0), b.z + (if b.turn == 0 then 0 else k) })
        end
    else
        local s = B[b.kind].size
        for dx = 0, s - 1 do
            for dz = 0, s - 1 do
                table.insert(out, { b.x + dx, b.z + dz })
            end
        end
    end
    return out
end

local function claim(b, on)
    for _, c in cells_of(b) do
        used[c[1] .. "," .. c[2]] = if on then b else nil
    end
end

function T.building_at(x, z)
    return used[math.floor(x) .. "," .. math.floor(z)]
end

-- The building whose block this is (nil: not a town's, or something the player put there).
function T.owns(x, y, z)
    local b = used[x .. "," .. z]
    if b and y >= b.y - 1 and y < b.y + math.max(B[b.kind].tall or 6, b.top or 0) and not land.thing(x, y, z) and not land.changed(x, y, z) then
        return b
    end
    return nil
end

---------------------------------------------------------------- what lit walls enclose

-- Walls and gates carry lamps. Where they close a ring (houses, towers and water may be part of
-- it), all inside is lit land, and the dead (horde.luau) never set foot on it. There is no other
-- light that keeps them out: no torches to plant. A ring is looked for again whenever something
-- stands or falls: flooded from outside, what stays dry is inside.
local OUT, SOLID, WET = 1, 2, 3
local LEAST = 40 -- metres of ground inside, else it is no ring
local WIDEST = 400 -- metres: a longer line of walls is no town

-- Looks at the ring of a town: `rest` is called now and then, and may wait.
function T.look_light(t, rest)
    t.relight = nil
    local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
    for _, b in t.builds do
        if b.len and b.done then
            x0, z0 = math.min(x0, b.x - 1), math.min(z0, b.z - 1)
            x1, z1 = math.max(x1, b.x + (if b.turn == 0 then b.len else 1)), math.max(z1, b.z + (if b.turn == 0 then 1 else b.len))
        end
    end
    local w, h = x1 - x0 + 1, z1 - z0 + 1
    if x0 == math.huge or w > WIDEST or h > WIDEST then
        t.light = nil
        return
    end
    local cells = buffer.create(w * h)
    for _, o in towns do
        for _, b in o.builds do
            if b.done and b.kind ~= "farm" and not (b.len and T.overrun(b)) and b.x <= x1 and b.z <= z1 and b.x > x0 - 16 and b.z > z0 - 16 then
                for _, c in cells_of(b) do
                    local x, z = c[1] - x0, c[2] - z0
                    if x >= 0 and z >= 0 and x < w and z < h then
                        buffer.writeu8(cells, z * w + x, SOLID)
                    end
                end
            end
        end
    end
    if rest then
        rest()
    end
    local list, n = {}, 0
    local function reach(x, z)
        local at = z * w + x
        if x >= 0 and z >= 0 and x < w and z < h and buffer.readu8(cells, at) == 0 then
            if game.voxel({ x = x0 + x + 0.5, y = -0.5, z = z0 + z + 0.5 }) == "water" then
                buffer.writeu8(cells, at, WET) -- they don't swim
            else
                buffer.writeu8(cells, at, OUT)
                n += 1
                list[n] = at
            end
        end
    end
    for x = 0, w - 1 do
        reach(x, 0)
        reach(x, h - 1)
    end
    for z = 0, h - 1 do
        reach(0, z)
        reach(w - 1, z)
    end
    local i = 0
    while i < n do
        i += 1
        local at = list[i]
        local x, z = at % w, at // w
        reach(x + 1, z)
        reach(x - 1, z)
        reach(x, z + 1)
        reach(x, z - 1)
        if rest and i % 300 == 0 then
            rest()
        end
    end
    local inside = 0
    for at = 0, w * h - 1 do
        inside += if buffer.readu8(cells, at) == 0 then 1 else 0
    end
    t.light = if inside >= LEAST then { x0 = x0, z0 = z0, w = w, h = h, cells = cells, inside = inside } else nil
end

local function in_light(l, x, z)
    x, z = math.floor(x) - l.x0, math.floor(z) - l.z0
    if x < 0 or z < 0 or x >= l.w or z >= l.h then
        return false
    end
    local v = buffer.readu8(l.cells, z * l.w + x)
    return v == 0 or v == SOLID
end

-- Is this place inside lit walls?
function T.lit(x, z)
    for _, t in towns do
        if t.light and in_light(t.light, x, z) then
            return true
        end
    end
    return false
end

-- Does a building stand in the light, all round it?
function T.sheltered(b)
    local s = B[b.kind].size
    for k = 0, s, math.max(1, s // 2) do
        if not (T.lit(b.x + k, b.z - 1) and T.lit(b.x + k, b.z + s) and T.lit(b.x - 1, b.z + k) and T.lit(b.x + s, b.z + k)) then
            return false
        end
    end
    return true
end

-- What the dead can get at: finished buildings outside the light. (Not walls, and not the town center.)
function T.exposed(t)
    local list = {}
    for _, b in t.builds do
        if b.done and not b.len and b.kind ~= "center" and not b.gone and not T.sheltered(b) then
            table.insert(list, b)
        end
    end
    return list
end

-- Whoever wore a wall down or mended it: worn below T.overrun its lamps are out, and that is a gap.
game.every(1, function()
    for _, t in towns do
        local out = 0
        for _, b in t.builds do
            if b.len and b.done then
                local worn = T.overrun(b)
                out += if worn then 1 else 0
                if worn ~= (b.dark or false) then
                    T.darken(b, worn)
                end
            end
        end
        if out ~= (t.lamps_out or 0) then
            t.lamps_out = out
            t.relight = game.time()
        end
    end
end)

-- Once in a while: rings that may have closed or opened.
local looking
game.on("tick", function()
    if looking then
        local ok, err = coroutine.resume(looking.job)
        if not ok or coroutine.status(looking.job) == "dead" then
            local t, was = looking.t, looking.was
            looking = nil
            if not ok then
                error(err)
            elseif towns[t.name] == t and t.told_light and (t.light ~= nil) ~= was then
                if t.light then
                    local out = #T.exposed(t)
                    game.track("town_lit", hand(t))
                    T.tell(t, "The ring of walls is closed and its lamps burn: the dead will not come in" .. (if out > 0 then ". " .. out .. (if out == 1 then " building stands" else " buildings stand") .. " outside" else ""), 9)
                    sound.at("bell", T.middle_of(t.builds[1]), 0.3)
                else
                    T.tell(t, "There is a gap in the walls: the dead can come in", 8)
                end
            end
            t.told_light = true
        end
        return
    end
    local now = game.time()
    for _, t in towns do
        if t.relight and now >= t.relight and not t.loading then
            local ms = game.clock
            looking = { t = t, was = t.light ~= nil }
            local from
            looking.job = coroutine.create(function()
                from = ms()
                T.look_light(t, function()
                    if ms() - from > 2 then
                        coroutine.yield()
                        from = ms()
                    end
                end)
            end)
            return
        end
    end
end)

local function middle_of(b)
    if b.len then
        local k = b.len / 2
        return { x = b.x + (if b.turn == 0 then k else 0.5), y = b.y, z = b.z + (if b.turn == 0 then 0.5 else k) }
    end
    local s = B[b.kind].size / 2
    return { x = b.x + s, y = b.y, z = b.z + s }
end
T.middle_of = middle_of

-- The ground before the door.
local edge_of -- below

local function door_of(b, out)
    local m = middle_of(b)
    if b.len then
        return m
    end
    local s, f = B[b.kind].size / 2 + (out or 1.6), FRONT[b.turn]
    local x, z = m.x + f[1] * s, m.z + f[2] * s
    if not walk.height(math.floor(x), math.floor(z)) then
        return edge_of(b, { x = x, y = b.y, z = z }) -- built up: round the side
    end
    return { x = x, y = nodes.ground(x, z) or b.y, z = z }
end
T.door_of = door_of

---------------------------------------------------------------- drawing buildings

-- A lamp on top of a wall: what keeps the dead away (see T.lit).
local LAMPS = 5 -- one every so many metres
local function lamp(l, x, y, z)
    table.insert(l, { x - 0.125, y, z - 0.125, x + 0.125, y + 1, z + 0.125, "lib_bark" })
    table.insert(l, { x - 0.3125, y + 1, z - 0.3125, x + 0.3125, y + 1.625, z + 0.3125, "lantern_light" })
    table.insert(l, { x - 0.375, y + 1.625, z - 0.375, x + 0.375, y + 1.75, z + 0.375, "lib_bark" })
end

-- After dark the lamps near somebody light the ground too: every second one, and few, because
-- a player sees at most 16 lights at once.
local GLOWS = 10
local glows = {} -- "x,z" -> mark
game.every(1.5, function()
    local h = game.time_of_day() or 12
    local want, n = {}, 0
    if h > 18.5 or h < 6 then
        local list = {}
        for _, q in kit.players() do
            for _, t in towns do
                for _, b in t.builds do
                    if b.len and b.done and not T.overrun(b) and kit.dist(q.pos, middle_of(b)) < 50 then
                        for k, c in cells_of(b) do
                            if (c[1] + c[2]) % (LAMPS * 2) == 0 then
                                local y = (b.ys and b.ys[k] or b.y) + 4.4
                                table.insert(list, { kit.dist(q.pos, { x = c[1], y = y, z = c[2] }), c[1] + 0.5, y, c[2] + 0.5 })
                            end
                        end
                    end
                end
            end
        end
        table.sort(list, function(a, b)
            return a[1] < b[1]
        end)
        for _, l in list do
            local key = l[2] .. "," .. l[4]
            if n < GLOWS * #kit.players() and not want[key] then
                want[key] = l
                n += 1
            end
        end
    end
    for key, id in table.clone(glows) do
        if not want[key] then
            game.stop(id)
            glows[key] = nil
        end
    end
    for key, l in want do
        glows[key] = glows[key] or game.light({ x = l[2], y = l[3], z = l[4] }, 11, { color = "#ffc36a", strength = 2, flicker = 0.12 })
    end
end)

local function wall_boxes(b)
    local l = {}
    for k, c in cells_of(b) do
        local x, z = c[1], c[2]
        local y = b.ys[k]
        local foot = math.min(y, b.ys[k - 1] or y, b.ys[k + 1] or y) - 2 -- (down to its neighbour, where the land falls away)
        table.insert(l, { x, foot, z, x + 1, y + 3, z + 1, if b.level == 1 then (if (x + z) % 2 == 0 then "lib_bark" else "planks") elseif (x + z) % 4 == 0 then "lib_stone_dark" else "lib_stone" })
        if b.level == 2 then
            table.insert(l, { x, y + 1, z, x + 1, y + 3, z + 1, if (x + z) % 2 == 0 then "lib_bark" else "planks" })
        end
        if (x + z) % 2 == 0 then
            table.insert(l, { x, y + 3, z, x + 1, y + 3.5, z + 1, if b.level < 3 then "lib_bark" else "lib_stone" })
        end
        if (x + z) % LAMPS == 0 then
            lamp(l, x + 0.5, y + 3, z + 0.5)
        end
    end
    return l
end

local function gate_boxes(b)
    local l, y = {}, b.y
    local function put(k0, y0, k1, y1, mat, thin)
        local d0, d1 = if thin then 0.375 else 0, if thin then 0.625 else 1
        if b.turn == 0 then
            table.insert(l, { b.x + k0, y + y0, b.z + d0, b.x + k1, y + y1, b.z + d1, mat })
        else
            table.insert(l, { b.x + d0, y + y0, b.z + k0, b.x + d1, y + y1, b.z + k1, mat })
        end
    end
    local foot, post, beam = if b.level > 1 then "lib_stone_dark" else "lib_bark", if b.level > 2 then "lib_stone_dark" else "lib_bark", if b.level > 2 then "lib_stone" else "planks"
    put(0, -2, 5, 0, "lib_stone_dark")
    put(0, 0, 1, 4, post)
    put(4, 0, 5, 4, post)
    put(0, 0, 1, 2, foot)
    put(4, 0, 5, 2, foot)
    put(0, 4, 5, 5, beam)
    for k = 0, 4, 2 do
        put(k, 5, k + 1, 5.5, beam)
    end
    put(0, 5, 1, 5.75, "su_blue")
    put(4, 5, 5, 5.75, "su_blue")
    for _, k in { 0.5, 4.5 } do
        lamp(l, b.x + (if b.turn == 0 then k else 0.5), y + 5.25, b.z + (if b.turn == 0 then 0.5 else k))
    end
    return l
end

local function boxes_of(b)
    if b.boxes then
        return b.boxes
    end
    if b.kind == "wall" then
        b.boxes = wall_boxes(b)
    elseif b.kind == "gate" then
        b.boxes = gate_boxes(b)
    else
        local def, l = B[b.kind], {}
        local plan = def.plan(b.level)
        if not (def.tiers or def.wonder) then
            plan = looks.plan(b.kind, plan, b.level, b.look, def.size)
        end
        b.top = 0 -- how high it is
        for _, q in plan do
            local x0, z0, x1, z1 = turned(q, def.size, b.turn)
            table.insert(l, { b.x + x0, b.y + q[2], b.z + z0, b.x + x1, b.y + q[5], b.z + z1, q[7] })
            b.top = math.max(b.top, q[5])
        end
        b.boxes = l
    end
    return b.boxes
end

local function put_box(q, fill)
    land.box({ x = q[1], y = q[2], z = q[3] }, { x = q[4], y = q[5], z = q[6] }, fill)
end

-- The ground a piece of wall stands on: beside a building that is under the edge of its roof, not on top of it.
local function wall_ground(x, z)
    local y = nodes.ground(x + 0.5, z + 0.5)
    for _, d in if y then { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } else {} do
        local by = used[x + d[1] .. "," .. z + d[2]]
        if by and not by.len and y > by.y + 2 then
            y = by.y
        end
    end
    return y
end

-- Something cleared this box of land (a felled tree, a building taken down beside it): what stands
-- of other buildings in it is put back, else walls have holes.
function T.patch(x0, z0, x1, z1)
    local seen = {}
    for x = x0 - 1, x1 do
        for z = z0 - 1, z1 do -- (a roof reaches a metre further)
            local b = used[x .. "," .. z]
            if b and not seen[b] and b.up > 0 and b.kind ~= "farm" then
                seen[b] = true
                for i = 1, b.up do
                    local q = boxes_of(b)[i]
                    local ax, az, bx, bz = math.max(q[1], x0), math.max(q[3], z0), math.min(q[4], x1), math.min(q[6], z1)
                    if ax < bx and az < bz then
                        put_box({ ax, q[2], az, bx, q[5], bz }, if b.dark and q[7] == "lantern_light" then "lib_black" else q[7])
                    end
                end
            end
        end
    end
end
nodes.cleared = T.patch

-- The lamps of a wall or gate go out, or burn again.
function T.darken(b, dark)
    b.dark = dark
    for i = 1, b.up do
        local q = boxes_of(b)[i]
        if q[7] == "lantern_light" then
            put_box(q, if dark then "lib_black" else q[7])
        end
    end
end

-- As much of it stands as work was done.
local function raise(b)
    local l = boxes_of(b)
    local n = if b.done then #l else math.floor(b.prog * #l)
    while b.up < n do
        b.up += 1
        put_box(l[b.up], l[b.up][7])
    end
end

local function bars(b, shut)
    if b.shut == shut then
        return
    end
    b.shut = shut
    for k = 1, 3 do
        local lo = if b.turn == 0 then { x = b.x + k + 0.25, y = b.y, z = b.z + 0.25 } else { x = b.x + 0.25, y = b.y, z = b.z + k + 0.25 }
        land.box(lo, { x = lo.x + 0.5, y = b.y + 4, z = lo.z + 0.5 }, if shut then "lib_wood_dark" else nil)
    end
    sound.at(if shut then "door_shut" else "door_creak", middle_of(b), 0.25)
end

-- What stands for itself in a finished building.
local function furnish(t, b)
    if b.kind == "center" then
        local m = middle_of(b)
        if b.table_id and game.entity(b.table_id) then
            game.remove(b.table_id)
        end
        b.table_id = game.spawn({ kind = "war_table", name = "Map table", pos = m, yaw = if b.turn % 2 == 0 then 0 else 90, model = "war_table", size = { x = 2, y = 1.1, z = 2 } })
        b.flag = game.spawn({ kind = "flag", pos = { x = m.x, y = b.y + b.top, z = m.z }, yaw = 45, model = "town_flag" })
    elseif b.kind == "store" then
        if b.table_id and game.entity(b.table_id) then
            game.remove(b.table_id)
        end
        b.table_id = game.spawn({ kind = "stores", name = "Warehouse", pos = middle_of(b), yaw = -90 * b.turn, model = "town_stores", size = { x = 1.2, y = 1.2, z = 1.2 } })
    elseif B[b.kind].staff or b.kind == "market" then
        -- where a player lends a hand (tasks.luau), or trades
        if b.table_id and game.entity(b.table_id) then
            game.remove(b.table_id)
        end
        local f, m, s = FRONT[b.turn], middle_of(b), B[b.kind].size / 2 - 0.4
        local side = { f[2], -f[1] }
        b.table_id = game.spawn({
            kind = if b.kind == "market" then "market" else "work_post", name = if b.kind == "market" then "Market" else "Lend a hand: " .. string.lower(B[b.kind].name),
            pos = { x = m.x + f[1] * s + side[1] * (s - 0.2), y = b.y, z = m.z + f[2] * s + side[2] * (s - 0.2) }, yaw = -90 * b.turn - 90, model = "work_post", size = { x = 0.8, y = 1.5, z = 0.8 },
        })
    end
end

local function site(b)
    local s = B[b.kind].size
    -- fell whole trees, then make it level: earth below, air above
    for dx = -1, s, 2 do
        for dz = -1, s, 2 do
            local x, z = b.x + dx + 0.5, b.z + dz + 0.5
            local hit = game.raycast({ x = x, y = b.y + 22, z = z }, { x = 0, y = -1, z = 0 }, 30)
            if hit and string.find(hit.material, "lea") then
                local tree = nodes.tree(x, b.y, z)
                if tree and tree.x > b.x - 2 and tree.x < b.x + s + 2 and tree.z > b.z - 2 and tree.z < b.z + s + 2 then
                    nodes.forget_tree(tree)
                    nodes.clear_tree(math.floor(tree.x), tree.y, math.floor(tree.z), tree.top, tree.wide)
                end
            end
        end
    end
    land.box({ x = b.x - 1, y = b.y, z = b.z - 1 }, { x = b.x + s + 1, y = b.y + B[b.kind].tall, z = b.z + s + 1 }, nil)
    land.box({ x = b.x, y = b.y - 6, z = b.z }, { x = b.x + s, y = b.y - 1, z = b.z + s }, "dirt")
    land.box({ x = b.x, y = b.y - 1, z = b.z }, { x = b.x + s, y = b.y, z = b.z + s }, "dirt")
    T.patch(b.x - 1, b.z - 1, b.x + s + 1, b.z + s + 1)
    walk.changed(b.x - 2, b.z - 2, b.x + s + 1, b.z + s + 1)
end

-- Draws a building again: at its new level, in the look of the town's age (looks.luau).
local function redraw(t, b)
    local s = if b.len then 0 else B[b.kind].size
    for _, q in boxes_of(b) do -- (what stands over its edge; the rest goes at once below)
        if q[5] > b.y and (b.len or q[1] < b.x or q[3] < b.z or q[4] > b.x + s or q[6] > b.z + s) then
            land.box({ x = q[1], y = math.max(q[2], b.y), z = q[3] }, { x = q[4], y = q[5], z = q[6] }, nil)
        end
    end
    local top = b.top or 0
    b.look, b.boxes, b.up = t.age, nil, 0
    boxes_of(b)
    if not b.len then
        land.box({ x = b.x, y = b.y, z = b.z }, { x = b.x + s, y = b.y + math.max(top, b.top), z = b.z + s }, nil)
        walk.changed(b.x - 2, b.z - 2, b.x + s + 1, b.z + s + 1)
    end
    raise(b)
    if b.flag and game.entity(b.flag) then
        local m = middle_of(b)
        game.move(b.flag, { x = m.x, y = b.y + b.top, z = m.z })
    end
end

-- The town came into a new age: its buildings change one after another, the nearest to the
-- town center first. (Walls, gates and towers are built better one by one, by the player.)
local function restyle(t)
    local list, m = {}, middle_of(t.builds[1])
    for _, b in t.builds do
        local def = B[b.kind]
        if b.look ~= t.age and not def.tiers and not def.wonder and not b.gone then
            local at = middle_of(b)
            table.insert(list, { b = b, far = (at.x - m.x) ^ 2 + (at.z - m.z) ^ 2 })
        end
    end
    table.sort(list, function(a, b)
        return a.far > b.far
    end)
    t.restyle, t.restyle_at = list, 0
end

-- One of them. Those still being built change when they are done.
local function restyle_next(t, quiet)
    local q = table.remove(t.restyle)
    local b = q and q.b
    if #t.restyle == 0 then
        t.restyle = nil
    end
    if not b or b.gone or not b.done or b.look == t.age then
        return
    end
    redraw(t, b)
    if not quiet then
        local at = middle_of(b)
        require("flair").effect("poof", { x = at.x, y = b.y + math.min(b.top, 6), z = at.z })
        sound.at("build", at, 0.35)
    end
end

T.restyle = restyle

local function finish(t, b)
    b.done, b.prog = true, 1
    raise(b)
    if b.look ~= t.age and not B[b.kind].tiers and not B[b.kind].wonder then
        redraw(t, b)
    end
    furnish(t, b)
    t.relight = game.time() + 1
    t.dirty, t.cap_at = true, nil
    if B[b.kind].wonder and not t.loading then
        T.credit(t, "wonder", 1)
    end
end

T.finish = finish

-- The builders are done with the next level.
local function level_up(t, b)
    local full = b.want and b.want >= amount(b, "staff")
    local army = b.army and b.army >= amount(b, "army")
    b.level, b.grow, b.to = b.to or b.level + 1, nil, nil
    t.cap_at = nil
    b.way, b.way_to = b.way_to, nil
    b.max = amount(b, "hp")
    b.hp = b.max
    b.want = if full then amount(b, "staff") else b.want
    b.army = if army then amount(b, "army") else b.army
    redraw(t, b)
    t.dirty = true
end

local heights = {} -- "x,z" -> { y, till }, see level_at
local function wreck(t, b)
    claim(b, false)
    t.relight = game.time() + 1
    local cs = cells_of(b)
    walk.changed(cs[1][1] - 2, cs[1][2] - 2, cs[#cs][1] + 2, cs[#cs][2] + 2)
    for _, c in cs do
        heights[c[1] .. "," .. c[2]] = nil
    end
    local i = table.find(t.builds, b)
    if i then
        table.remove(t.builds, i)
    end
    b.gone = true
    if b.len then
        for k, c in cells_of(b) do
            local y = b.ys and b.ys[k] or b.y
            land.box({ x = c[1], y = y, z = c[2] }, { x = c[1] + 1, y = y + 7, z = c[2] + 1 }, nil)
        end
        T.patch(cs[1][1], cs[1][2], cs[#cs][1] + 1, cs[#cs][2] + 1)
    else
        local s = B[b.kind].size
        land.box({ x = b.x - 1, y = b.y, z = b.z - 1 }, { x = b.x + s + 1, y = b.y + math.max(B[b.kind].tall, b.top or 0), z = b.z + s + 1 }, nil)
        land.box({ x = b.x, y = b.y - 1, z = b.z }, { x = b.x + s, y = b.y, z = b.z + s }, "dirt")
        T.patch(b.x - 1, b.z - 1, b.x + s + 1, b.z + s + 1)
    end
    for _, id in { b.table_id or 0, b.flag or 0 } do
        if id ~= 0 and game.entity(id) then
            game.remove(id)
        end
    end
    t.dirty = true
end

---------------------------------------------------------------- putting buildings down

local function new_build(t, kind, x, y, z, turn, len)
    local b = { kind = kind, x = x, y = y, z = z, turn = turn, len = len, level = if B[kind].tiers then T.tier(t) else 1, prog = 0, up = 0, queue = {}, left = 0, t = t, look = t.age, want = B[kind].staff, army = B[kind].army }
    b.max = amount(b, "hp")
    b.hp = b.max
    if kind == "wall" then
        b.ys = {}
        for k, c in cells_of(b) do
            b.ys[k] = wall_ground(c[1], c[2]) or y
        end
    end
    table.insert(t.builds, b)
    claim(b, true)
    for _, c in cells_of(b) do
        roads.lift(c[1], c[2], true)
    end
    t.dirty = true
    return b
end

-- The height of the land in a cell, remembered for a while: a look costs about 0.2 ms.
-- false: water or nothing; nil: not looked at yet (only `must` looks more often than `looks` allows).
local looks = 0
local function level_at(x, z, must)
    local key = x .. "," .. z
    local h = heights[key]
    if h and game.time() < h.till then
        return h.y
    elseif not must then
        if looks <= 0 then
            return h and h.y
        end
        looks -= 1
    end
    local y = nodes.ground(x + 0.5, z + 0.5)
    y = if y and y >= 1 and not lands.wet(x + 0.5, z + 0.5, y) then math.round(y) else false
    heights[key] = { y = y, till = game.time() + 30 }
    return y
end

-- The ground may be this much higher or lower than the building stands.
local function slack(kind)
    return if kind == "center" then 2.5 elseif B[kind].on then 2 elseif B[kind].size > 7 then 1.5 else 1
end

-- Room for a building with its corner here? Returns the height it stands at, or nil, why not,
-- and the cells in the way: { x0, z0, x1, z1, y }.
local function fits(kind, x0, z0, rocks, must)
    local def = B[kind]
    local s = def.size
    for dx = -1, s do
        for dz = -1, s do
            local o = used[(x0 + dx) .. "," .. (z0 + dz)]
            if o then
                return nil, "Too close to the " .. string.lower(B[o.kind].name), { x0 + dx, z0 + dz, x0 + dx + 1, z0 + dz + 1, o.y }
            end
        end
    end
    if host.avoid(x0 + s / 2, z0 + s / 2, s / 2) then
        return nil, "Old stones stand here: choose another place"
    end
    for _, node in rocks do
        for _, c in if node.res == "gold" and def.on ~= "gold" then node.cells else {} do
            if c[1] >= x0 - 1 and c[1] <= x0 + s and c[3] >= z0 - 1 and c[3] <= z0 + s then
                return nil, "Gold rocks: only a gold mine goes here", { c[1], c[3], c[1] + 1, c[3] + 1, c[2] }
            end
        end
    end
    local low, high, sum = math.huge, -math.huge, 0
    local low_at, high_at
    for dx = 0, s - 1 do
        for dz = 0, s - 1 do
            local y = level_at(x0 + dx, z0 + dz, must)
            if y == nil then
                return nil, nil
            elseif not y then
                return nil, "Not on water", { x0 + dx, z0 + dz, x0 + dx + 1, z0 + dz + 1, 1 }
            end
            sum += y
            if y < low then
                low, low_at = y, { x0 + dx, z0 + dz, x0 + dx + 1, z0 + dz + 1, y }
            end
            if y > high then
                high, high_at = y, { x0 + dx, z0 + dz, x0 + dx + 1, z0 + dz + 1, y }
            end
        end
    end
    local mean = sum / (s * s)
    if high - low > 2 * slack(kind) then
        return nil, "Too steep: the ground goes " .. high - low .. " m up and down here", if high - mean > mean - low then high_at else low_at
    end
    local a, b = math.ceil(high - slack(kind)), math.floor(low + slack(kind))
    local y = math.clamp(math.round(mean), math.min(a, b), math.max(a, b))
    for dx = 0, s - 1 do
        for dz = 0, s - 1 do
            for dy = -1, 4 do
                local thing = land.thing(x0 + dx, y + dy, z0 + dz)
                if thing and thing.owner then
                    return nil, "Something you built is in the way", { x0 + dx, z0 + dz, x0 + dx + 1, z0 + dz + 1, y + dy }
                end
            end
        end
    end
    return y
end

-- Places tried when a building does not fit where the pointer is, the nearest first.
local AROUND = {}
for dx = -4, 4 do
    for dz = -4, 4 do
        if dx * dx + dz * dz <= 17 then
            table.insert(AROUND, { dx, dz })
        end
    end
end
table.sort(AROUND, function(a, b)
    local da, db = a[1] ^ 2 + a[2] ^ 2, b[1] ^ 2 + b[2] ^ 2
    return da < db or (da == db and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])))
end)

-- Room for a square building with its middle about here? Trees, bushes and boulders are cleared
-- for it, and it moves up to 4 m aside to fit. Returns the corner { x, y, z, rocks, node }, or
-- nil, why not, and the cells in the way.
local function room_for(kind, x, z)
    local def = B[kind]
    local s = def.size
    local x0, z0 = math.floor(x - s / 2 + 0.5), math.floor(z - s / 2 + 0.5)
    local rocks, on, near = {}, nil, 9
    for _, node in nodes.list do
        local d = if node.gone or node.tree then 99 else math.max(math.abs(node.x - x), math.abs(node.z - z))
        if d < s / 2 + 16 then
            table.insert(rocks, node)
            if node.res == def.on and d < near then
                on, near = node, d
            end
        end
    end
    if def.on then
        if not on then
            return nil, "Put it on " .. def.on .. " rocks"
        end
        x0, z0 = math.floor(on.x) - s // 2, math.floor(on.z) - s // 2
    end
    looks = 40
    local why, bad
    for i, o in AROUND do
        if on and math.max(math.abs(o[1]), math.abs(o[2])) > s // 2 then
            continue
        end
        local y, no, cells = fits(kind, x0 + o[1], z0 + o[2], rocks, i == 1)
        if y then
            local at = { x = x0 + o[1], y = y, z = z0 + o[2], node = on, rocks = {} }
            for _, node in rocks do
                for _, c in node.cells do
                    if c[1] >= at.x - 1 and c[1] <= at.x + s and c[3] >= at.z - 1 and c[3] <= at.z + s then
                        table.insert(at.rocks, node)
                        break
                    end
                end
            end
            return at
        elseif i == 1 then
            why, bad = no, cells
        end
    end
    return nil, why, bad
end

-- Bushes and boulders where a building goes are cleared away.
local function clear_rocks(t, at)
    for _, node in at.rocks do
        for _, c in node.cells do
            land.remove(hand(t), c[1], c[2], c[3])
        end
        node.gone = true
    end
end

local function turn_to(from, to)
    local dx, dz = to.x - from.x, to.z - from.z
    if math.abs(dx) > math.abs(dz) then
        return if dx > 0 then 3 else 1
    end
    return if dz > 0 then 0 else 2
end

-- Which villagers come to build when nobody was told to.
local function send_builders(t, b, who)
    local n = 0
    for _, u in who or {} do
        if u.kind == "villager" then
            T.order(t, u, { type = "build", b = b })
            n += 1
        end
    end
    if n == 0 then
        local best, at
        for _, u in t.units do
            local e = u.kind == "villager" and game.entity(u.id)
            if e and u.job.type ~= "build" then
                local d = kit.dist(e.pos, middle_of(b)) + (if u.job.type == "idle" then 0 else 60)
                if not best or d < best then
                    best, at = d, u
                end
            end
        end
        if at then
            T.order(t, at, { type = "build", b = b })
            n = 1
        end
    end
    return n
end

T.send_builders = send_builders

-- Lay a building down at a point on the ground. Returns it, or nil and why not.
function T.build(t, kind, pos, who, by)
    local def = B[kind]
    local why = T.locked(t, kind) or (T.standing(t, kind) and "A town has one " .. string.lower(def.name) .. ": upgrade it, or lend a hand there") or lacks(t, price(t, kind)) or (#t.builds >= MOST_BUILDS and "The town is as big as it can be")
    if why then
        return nil, why
    end
    if kind == "gate" then
        return T.gate(t, pos, who, by)
    elseif (def.land and kind ~= T.special(t)) or (def.wonder and kind ~= T.wonder(t)) then
        return nil, "This does not grow here"
    end
    local at, no, bad = room_for(kind, pos.x, pos.z)
    if not at then
        return nil, no, bad
    end
    pay(t, price(t, kind))
    local ore_blocks = if at.node then #at.node.cells else 0
    clear_rocks(t, at)
    local home = t.builds[1]
    local turn = turn_to({ x = at.x + def.size / 2, z = at.z + def.size / 2 }, if home then middle_of(home) else pos)
    local b = new_build(t, kind, at.x, at.y, at.z, turn)
    b.by = by
    if at.node then
        b.ore = ORE * ore_blocks
    end
    site(b)
    sound.at("build", middle_of(b), 0.3, "planks")
    send_builders(t, b, who)
    return b
end

-- Is a cell free for a wall or road? Else what is there: a building, or "stones" of a ruin.
local function clear_for_line(x, z)
    local b = used[x .. "," .. z]
    if b then
        return false, b
    end
    return not host.avoid(x + 0.5, z + 0.5, 0), "stones"
end

-- The straight runs of cells from a to b: first along the longer way. And the cells left out: { x, z, what is there }.
local function runs(a, b)
    local ax, az, bx, bz = math.floor(a.x), math.floor(a.z), math.floor(b.x), math.floor(b.z)
    local list, missed = {}, {}
    local function add(x, z)
        local free, what = clear_for_line(x, z)
        if free then
            table.insert(list, { x, z })
        else
            table.insert(missed, { x, z, what })
        end
    end
    local sx, sz = if bx >= ax then 1 else -1, if bz >= az then 1 else -1
    if math.abs(bx - ax) >= math.abs(bz - az) then
        for x = ax, bx, sx do
            add(x, az)
        end
        for z = az + sz, bz, sz do
            if bz ~= az then
                add(bx, z)
            end
        end
    else
        for z = az, bz, sz do
            add(ax, z)
        end
        for x = ax + sx, bx, sx do
            if bx ~= ax then
                add(x, bz)
            end
        end
    end
    return list, missed
end

-- The cells of a wall from a to b: { x, z, y }, and those where none can stand: { x, z, what is there }.
local function wall_cells(a, b)
    local line, missed = runs(a, b)
    local list, out = {}, {}
    for _, c in line do
        local y = wall_ground(c[1], c[2])
        if y and y >= 0 then
            table.insert(list, { c[1], c[2], y })
        else
            table.insert(out, { c[1], c[2], "water" })
        end
    end
    for _, c in missed do
        if type(c[3]) == "string" or not c[3].len then -- (a wall or a gate there already is no gap)
            table.insert(out, c)
        end
    end
    return list, out
end

-- In words: where a wall leaves cells out, and why. Second: how many of them are a real gap. (What stands on
-- its own, and water, keep the dead out as a wall does: T.look_light.)
local function gaps(missed)
    local n, open, what, most = {}, 0, nil, 0
    for _, c in missed do
        local name = if c[3] == "stones" then "old stones" elseif c[3] == "water" then "water" else "the " .. string.lower(B[c[3].kind].name)
        n[name] = (n[name] or 0) + 1
        if n[name] > most then
            what, most = name, n[name]
        end
        open += if c[3] == "stones" or (type(c[3]) == "table" and (c[3].kind == "farm" or not c[3].done)) then 1 else 0
    end
    if not what then
        return nil, 0
    end
    local where = #missed .. " m left out: " .. what .. (if what == "old stones" then " stand there" else " is in the way")
    return where .. (if open == 0 then ", and closes the ring just as well" else ". That leaves a gap: build round it"), open
end

-- A wall from one place to another, in pieces of at most 6 m. Returns its first piece, or nil and why not;
-- third: what was left out (gaps).
function T.wall(t, a, b, who, by)
    local list, missed = wall_cells(a, b)
    if #t.builds + #list // 4 > MOST_BUILDS then
        return nil, "The town has all the walls it can hold"
    elseif #list == 0 then
        return nil, "No room for a wall there"
    elseif #list > 60 then
        return nil, "Too long: at most 60 m at once"
    end
    local why = lacks(t, price(t, "wall"), #list)
    if why then
        return nil, why
    end
    pay(t, price(t, "wall"), #list)
    local first
    local i = 1
    while i <= #list do
        local c, n = list[i], 1
        local nxt = list[i + 1]
        local dx, dz = if nxt then nxt[1] - c[1] else 1, if nxt then nxt[2] - c[2] else 0
        if math.abs(dx) + math.abs(dz) ~= 1 then
            dx, dz = 1, 0
        end
        while n < 6 and list[i + n] and list[i + n][1] == c[1] + dx * n and list[i + n][2] == c[2] + dz * n do
            n += 1
        end
        local last = list[i + n - 1]
        local x, z = math.min(c[1], last[1]), math.min(c[2], last[2])
        for k = 0, n - 1 do -- (finding a tree is slow, so only where a trunk is in the way, or beside the first cell)
            local q = list[i + k]
            local tree = (k == 0 or land.name(q[1], q[3], q[2]) == "log") and nodes.tree(q[1] + 0.5, q[3], q[2] + 0.5)
            if tree and math.abs(tree.x - q[1] - 0.5) < 1.5 and math.abs(tree.z - q[2] - 0.5) < 1.5 then
                nodes.forget_tree(tree)
                nodes.clear_tree(math.floor(tree.x), tree.y, math.floor(tree.z), tree.top, tree.wide)
            end
        end
        local piece = new_build(t, "wall", x, c[3], z, if dx ~= 0 then 0 else 1, n)
        piece.by = by
        first = first or piece
        i += n
    end
    send_builders(t, first, who)
    return first, nil, gaps(missed)
end

-- The cells of a road from a to b, two wide: { x, z, y, there already }.
local function road_cells(a, b)
    local list, seen = {}, {}
    local function add(x, z)
        local k = x .. "," .. z
        if not seen[k] and clear_for_line(x, z) then
            seen[k] = true
            local old = roads.at(x, z)
            local y = old and old.y or nodes.ground(x + 0.5, z + 0.5)
            if y and y >= 0 then
                table.insert(list, { x, z, y, old ~= nil })
            end
        end
    end
    if math.floor(b.x) < math.floor(a.x) or (math.floor(b.x) == math.floor(a.x) and b.z < a.z) then
        a, b = b, a -- the same way back, so that what was laid is what gets lifted
    end
    local path = runs(a, b)
    for i, c in path do
        local p, n = path[i - 1], path[i + 1]
        local across = (p and p[1] ~= c[1]) or (n and n[1] ~= c[1]) or not (p or n)
        local down = (p and p[2] ~= c[2]) or (n and n[2] ~= c[2])
        add(c[1], c[2])
        if across then
            add(c[1], c[2] + 1)
        end
        if down then
            add(c[1] + 1, c[2])
        end
        if across and down then
            add(c[1] + 1, c[2] + 1)
        end
    end
    return list, path
end

local LONGEST = 60

-- What a road from a to b takes: boxes to draw (as T.wall_outline), its metres, and why not.
-- (list, path: from road_cells, when they are known.)
function T.road_outline(t, a, b, list, path)
    if not list then
        list, path = road_cells(a, b)
    end
    local out, fresh, last = {}, 0, nil
    for _, c in list do
        fresh += if c[4] then 0 else 1
    end
    local ax, az, bx, bz = math.floor(a.x), math.floor(a.z), math.floor(b.x), math.floor(b.z)
    local far = math.abs(bx - ax) + math.abs(bz - az) + 1
    local flat = {}
    for _, c in list do
        flat[c[1] .. "," .. c[2]] = c
    end
    for _, c in path do -- pieces two wide along the middle, broken where the land steps
        local q = flat[c[1] .. "," .. c[2]]
        if q then
            if last and q[3] == last[5] and (c[1] == last[7] or c[2] == last[8]) then
                last[1], last[2] = math.min(last[1], c[1]), math.min(last[2], c[2])
                last[3], last[4] = math.max(last[3], c[1] + 2), math.max(last[4], c[2] + 2)
            else
                last = { c[1], c[2], c[1] + 2, c[2] + 2, q[3], 0.2, c[1], c[2] }
                table.insert(out, last)
            end
        end
    end
    local metres = math.ceil(fresh / 2)
    return out, metres, if #list == 0 then "No room for a road there" elseif far > LONGEST then "Too long: at most " .. LONGEST .. " m at once" elseif (t.roads or 0) + fresh > roads.MOST then "The town has all the roads it can hold" else lacks(t, price(t, "road"), metres)
end

-- A road from one place to another, there at once; `off`: taken away. Returns true, or nil and why not.
function T.road(t, a, b, off)
    local list, path = road_cells(a, b)
    if off then
        local n = 0
        for _, c in list do
            local old = roads.at(c[1], c[2])
            n += if old and old.t == t and roads.lift(c[1], c[2]) then 1 else 0
        end
        return if n > 0 then true else nil, "There is no road here"
    end
    local _, metres, why = T.road_outline(t, a, b, list, path)
    if why then
        return nil, why
    end
    pay(t, price(t, "road"), metres)
    for _, c in list do
        if not c[4] then
            -- (slow, and a trunk is found from the next cell too)
            local tree = c[1] % 2 == 0 and c[2] % 2 == 0 and nodes.tree(c[1] + 0.5, c[3], c[2] + 0.5)
            if tree and math.abs(tree.x - c[1] - 0.5) < 1.5 and math.abs(tree.z - c[2] - 0.5) < 1.5 then
                nodes.forget_tree(tree)
                nodes.clear_tree(math.floor(tree.x), tree.y, math.floor(tree.z), tree.top, tree.wide)
            end
            roads.lay(t, c[1], c[2], c[3])
        end
    end
    t.dirty = true
    return true
end

-- Where a gate for this point goes: { x, z, y, turn, olds }, or nil and why not.
local function gate_spot(t, pos)
    local over = T.building_at(pos.x, pos.z)
    if not over then
        -- close to a wall: in it
        local near
        for dx = -3, 3 do
            for dz = -3, 3 do
                local b, d = T.building_at(pos.x + dx, pos.z + dz), dx * dx + dz * dz
                if b and b.kind == "wall" and (not near or d < near) then
                    near, over = d, b
                end
            end
        end
        if over then
            -- slide along it to where it has room
            pos = { x = if over.turn == 0 then pos.x else over.x + 0.5, y = pos.y, z = if over.turn == 0 then over.z + 0.5 else pos.z }
        end
    end
    if over and over.kind ~= "wall" then
        return nil, "Too close to another building"
    end
    local turn = over and over.turn
    if not turn then
        turn = 0
        local home = t.builds[1]
        if home then
            local m = middle_of(home)
            turn = if math.abs(m.x - pos.x) > math.abs(m.z - pos.z) then 1 else 0
        end
    end
    local x, z = math.floor(pos.x), math.floor(pos.z)
    if turn == 0 then
        x -= 2
        if over then
            z = over.z
        end
    else
        z -= 2
        if over then
            x = over.x
        end
    end
    local low, high = math.huge, -math.huge
    local olds = {}
    for k = 0, 4 do
        local cx, cz = x + (if turn == 0 then k else 0), z + (if turn == 0 then 0 else k)
        local b = used[cx .. "," .. cz]
        local y = nil
        if b and b.kind ~= "wall" then
            return nil, "Too close to another building"
        elseif b then
            olds[b] = true
            y = b.ys[(if b.turn == 0 then cx - b.x else cz - b.z) + 1]
        elseif host.avoid(cx, cz, 0) then
            return nil, "Old stones stand here: choose another place"
        else
            y = nodes.ground(cx + 0.5, cz + 0.5)
            y = if y and not lands.wet(cx + 0.5, cz + 0.5, y) then y else nil
        end
        if not y or y < 1 then
            return nil, "Not on water"
        end
        low, high = math.min(low, y), math.max(high, y)
    end
    if high - low > 2 then
        return nil, "The ground is too steep here"
    end
    return { x = x, z = z, y = low, turn = turn, olds = olds }
end

-- Take the cells of a wall that are `inside(x, z)` out of it: what is left stands on as shorter pieces.
local function split(t, old, inside)
    local rest = {}
    for k, c in cells_of(old) do
        if not inside(c[1], c[2]) then
            local last = rest[#rest]
            if last and last.k + last.n == k then
                last.n += 1
            else
                table.insert(rest, { k = k, n = 1, x = c[1], z = c[2], y = old.ys[k] })
            end
        end
    end
    local done, ys, hurt = old.done, old.ys, old.hp / old.max
    wreck(t, old)
    for _, r in rest do
        local piece = new_build(t, "wall", r.x, r.y, r.z, old.turn, r.n)
        piece.ys = table.move(ys, r.k, r.k + r.n - 1, 1, {})
        piece.level, piece.by, piece.firm = old.level, old.by, old.firm
        piece.max = amount(piece, "hp")
        piece.hp = piece.max * hurt
        if done then
            finish(t, piece)
        end
    end
end

-- A gate where a wall is (it takes the wall's place), or on open ground.
function T.gate(t, pos, who, by)
    local at, no = gate_spot(t, pos)
    if not at then
        return nil, no
    end
    local x, z, low, turn, olds = at.x, at.z, at.y, at.turn, at.olds
    pay(t, price(t, "gate"))
    for old in olds do
        split(t, old, function(cx, cz)
            return if turn == 0 then cx >= x and cx <= x + 4 and cz == z else cz >= z and cz <= z + 4 and cx == x
        end)
    end
    local b = new_build(t, "gate", x, low, z, turn, 5)
    b.by = by
    for k = 0, 4 do
        local cx, cz = x + (if turn == 0 then k else 0), z + (if turn == 0 then 0 else k)
        land.box({ x = cx, y = low, z = cz }, { x = cx + 1, y = low + 7, z = cz + 1 }, nil)
        -- the way through, level on both sides
        for _, d in { -1, 1 } do
            local sx, sz = cx + (if turn == 0 then 0 else d), cz + (if turn == 0 then d else 0)
            if k > 0 and k < 4 and not used[sx .. "," .. sz] then
                land.box({ x = sx, y = low, z = sz }, { x = sx + 1, y = low + 4, z = sz + 1 }, nil)
            end
        end
    end
    send_builders(t, b, who)
    return b
end

-- The nearest rocks of a kind (gold) that a mine can stand on, the nearest to the town center first.
function T.rocks_near(t, res)
    local m, out = middle_of(t.builds[1]), {}
    for _, node in nodes.list do
        if node.res == res and not node.gone and (node.x - m.x) ^ 2 + (node.z - m.z) ^ 2 < 120 ^ 2 then
            table.insert(out, node)
        end
    end
    table.sort(out, function(a, b)
        return (a.x - m.x) ^ 2 + (a.z - m.z) ^ 2 < (b.x - m.x) ^ 2 + (b.z - m.z) ^ 2
    end)
    return table.move(out, 1, 6, 1, {})
end

-- What a building would take up if it were put here: { x0, z0, x1, z1, y, tall },
-- why it may not stand there (nil: it may), the cells in the way, and the bushes and boulders
-- that go. For the outline under the mouse.
function T.outline(t, kind, pos)
    local why = lacks(t, price(t, kind))
    if kind == "gate" then
        local at, no = gate_spot(t, pos)
        if at then
            return { at.x, at.z, at.x + (if at.turn == 0 then 5 else 1), at.z + (if at.turn == 0 then 1 else 5), at.y, 5 }, why
        end
        local x, z = math.floor(pos.x), math.floor(pos.z)
        return { x - 2, z, x + 3, z + 1, pos.y, 5 }, no
    end
    local s = B[kind].size
    local at, no, bad = room_for(kind, pos.x, pos.z)
    local x, z = if at then at.x else math.floor(pos.x - s / 2 + 0.5), if at then at.z else math.floor(pos.z - s / 2 + 0.5)
    local tall = if B[kind].flat then 1 elseif kind == "house" then 6 else B[kind].tall - 2
    return { x, z, x + s, z + s, if at then at.y else pos.y, tall }, no or why or (if not at then "Looking at the ground" else nil), bad, at and at.rocks
end

-- The same for a wall between two points: its straight runs, how long it is, why not, the cells left
-- out, what to say about those, and how many of them are a gap.
function T.wall_outline(t, a, b)
    local list, missed = wall_cells(a, b)
    local out, last = {}, nil
    for _, c in list do
        local y = c[3]
        if last and y == last[5] and ((c[2] == last[2] and last[4] - last[2] == 1 and (c[1] == last[3] or c[1] == last[1] - 1)) or (c[1] == last[1] and last[3] - last[1] == 1 and (c[2] == last[4] or c[2] == last[2] - 1))) then
            last[1], last[2] = math.min(last[1], c[1]), math.min(last[2], c[2])
            last[3], last[4] = math.max(last[3], c[1] + 1), math.max(last[4], c[2] + 1)
        else
            last = { c[1], c[2], c[1] + 1, c[2] + 1, y, 3 }
            table.insert(out, last)
        end
    end
    local why = if #list == 0 then (if #missed == 0 then nil else "No room for a wall there") elseif #list > 60 then "Too long: at most 60 m at once" else lacks(t, price(t, "wall"), #list)
    return out, #list, why, missed, gaps(missed)
end

-- What was ordered and not begun is paid back. `len`: for so many metres of a wall.
local function refund(t, b, len)
    len = if b.kind == "wall" then len or b.len else 1
    if b.prog == 0 then
        for k, n in price(t, b.kind, b.level) do
            t.stock[k] += math.ceil(n * len)
        end
    end
    if b.grow == 0 then
        for k, n in T.up_cost(t, b) do
            t.stock[k] += math.ceil(n * (if b.kind == "wall" then b.len else 1)) -- (what is left of it stays as it is)
        end
    end
end

-- The walls and gates in a box pulled over the land from a to b (and a metre round it): a list of { the building, its
-- cells in there }, the metres of wall, and the gates. `off`: they are taken down. A gate goes as a whole.
function T.walls_in(t, a, b, off)
    local x0, z0 = math.floor(math.min(a.x, b.x)) - 1, math.floor(math.min(a.z, b.z)) - 1
    local x1, z1 = math.floor(math.max(a.x, b.x)) + 1, math.floor(math.max(a.z, b.z)) + 1
    local function inside(x, z)
        return x >= x0 and x <= x1 and z >= z0 and z <= z1
    end
    local list, metres, gates = {}, 0, 0
    for _, o in t.builds do
        if o.len then
            local cells = {}
            for k, c in cells_of(o) do
                if inside(c[1], c[2]) then
                    table.insert(cells, { c[1], c[2], o.ys and o.ys[k] or o.y })
                end
            end
            if #cells > 0 then
                table.insert(list, { o, cells })
                metres += if o.kind == "wall" then #cells else 0
                gates += if o.kind == "gate" then 1 else 0
            end
        end
    end
    for i, q in if off then list else {} do
        local o, n = q[1], #q[2]
        if i <= 6 then
            require("flair").effect("poof", middle_of(o))
        end
        if i == 1 then
            sound.at("rock_break", middle_of(o), 0.25)
        end
        refund(t, o, n)
        if o.kind == "wall" and n < o.len then
            split(t, o, inside)
        else
            wreck(t, o)
        end
    end
    return list, metres, gates
end

-- Take a building down. What was not begun is paid back.
function T.raze(t, b)
    if b.kind == "center" then
        return "The town center stays"
    end
    refund(t, b)
    for _, kind in b.queue do
        for k, n in U[kind].cost do
            t.stock[k] += n
        end
    end
    sound.at("rock_break", middle_of(b), 0.2)
    require("flair").effect("poof", middle_of(b))
    wreck(t, b)
    if (b.ore or 0) > 0 then -- what gold is left shows again
        local m = middle_of(b)
        nodes.heap(hand(t), "gold", math.floor(m.x), b.y, math.floor(m.z), math.ceil(b.ore / ORE))
        table.insert(t.extra, { table.find(KINDS, "gold"), math.floor(m.x), math.floor(m.z) })
    end
    return nil
end

---------------------------------------------------------------- where people can walk

walk.setup(function(x, z)
    local b = used[x .. "," .. z]
    if not b then
        return nil
    elseif b.kind == "farm" then
        return b.y
    elseif b.kind == "gate" then
        local k = if b.turn == 0 then x - b.x else z - b.z
        return if k > 0 and k < 4 and not b.shut then b.y else false
    elseif b.len and b.prog == 0 then
        return nil
    end
    return false
end, function(x, z)
    return roads.speed(x, z)
end)

---------------------------------------------------------------- people

-- What a soldier holds.
local HOLD = { tl_axe = { 0.079, -0.038 }, tl_sling = { 0.05, -0.02 }, tl_crossbow = { 0.05, -0.02 } }
local function dress(id, def)
    if def.rider then
        game.attach(id, "spine", def.rider, { offset = { x = 0.12, y = 0.2, z = 0 } })
        return
    end
    local h = HOLD[def.tool]
    if h then
        game.attach(id, "hand_r", def.tool, { offset = { x = h[1], y = h[2], z = 0 }, turn = if def.tool == "tl_sling" then nil else { 180, -75, -180 } })
    else
        foes_of.arm(id, string.sub(def.tool, 4))
    end
    if def.shield then
        game.attach(id, "elbow_l", def.shield, { offset = { x = 0.02, y = -0.12, z = -0.09 }, turn = { 0, 180, 0 } })
    end
end

local add_unit
function T.add_unit(...)
    return add_unit(...)
end
function add_unit(t, kind, pos, hp)
    local def = U[kind]
    local id = game.spawn({ kind = "town", name = def.name, pos = { x = pos.x, y = pos.y + 0.05, z = pos.z }, rig = def.body or "town_" .. kind, script = "townsman", props = { role = kind, owner = hand(t), max_hp = def.hp, hp = hp or def.hp } })
    t.count = (t.count or 0) + 1
    local u = { id = id, n = t.count, kind = kind, def = def, t = t, job = { type = "idle" }, carry = nil, wait = 0, next_hit = 0, lost = 0 }
    table.insert(t.units, u)
    t.by_id[id] = u
    if def.soldier then
        dress(id, def)
    end
    return u
end

-- (move with `now`: soldiers go without stopping to fight; with `rest`: they stay
-- that many seconds before they look for work; `hold`: they wait there until told
-- otherwise; `by`: a player said so. staff with `told`: a player sent them, so they are not moved to other work)
-- order: { type = "move" | "gather" | "staff" | "build" | "attack" | "follow" | "idle", ... }
function T.order(t, u, job, by)
    if u.job.type == "gather" or u.job.type == "staff" then
        u.before = u.job
    end
    u.hold = job.hold
    u.job, u.seek, u.back, u.lost = job, nil, nil, 0
    u.told = if by then game.time() else u.told
    if job.type == "move" then
        u.post = job.pos
    elseif job.type == "idle" then
        local e = game.entity(u.id)
        u.post = e and e.pos
    end
    walk.halt(u)
    t.dirty = true
end

-- Each kind of work has its own clip in assets/rigs/town_villager.toml (from
-- assets/motions/town_villager/*.kata) and its own tool: how long one swing
-- lasts, when it lands, and how the tool sits in the hand. Change these when
-- a clip changes.
local TURN = { 180, -75, -180 }
local WORK = {
    chop = { swing = 1.2, blow = 0.66, tool = "tl_axe", offset = { x = 0.079, y = -0.038, z = -0.004 } },
    mine = { swing = 1.3, blow = 0.7, tool = "tl_pick", offset = { x = 0.069, y = -0.036, z = -0.004 } },
    hoe = { swing = 1.6, blow = 0.7, tool = "tl_hoe", offset = { x = 0.084, y = -0.039, z = -0.004 } },
    hammer = { swing = 0.8, blow = 0.42, tool = "tl_hammer", offset = { x = 0.089, y = -0.041, z = -0.004 } },
    gather = { swing = 1.5, blow = 0.55, tool = "tl_basket", part = "hand_l" },
}
local DUST = { chop = "bark", mine = "stone", hoe = "dirt", hammer = "planks" }
local DOES = { wood = "chop", stone = "mine", gold = "mine", food = "gather" }

-- The clip for what a villager is set to do.
local function doing(u)
    local job = u.job
    return if job.type == "gather" then DOES[job.res] elseif job.type == "staff" then B[job.b.kind].act elseif job.type == "build" then "hammer" else nil
end

local LOADS = { flour = "coffee", planks = "wood", bread = "food", tools = "stone", iron = "stone", starstone = "stone", fireworks = "wood" } -- (looks like)
function T.load_model(res)
    return "ld_" .. (LOADS[res] or res)
end
-- The tool in the hand and the load on the back: put on only when they change.
local function carry_gear(u)
    if u.def.soldier or not game.entity(u.id) then
        return
    end
    local w = WORK[doing(u) or ""]
    local tool = w and w.tool
    if u.tool ~= tool then
        if u.tool then
            game.detach(u.id, u.tool_part)
        end
        u.tool, u.tool_part = tool, w and (w.part or "hand_r")
        if tool then
            game.attach(u.id, u.tool_part, tool, { offset = w.offset, turn = if w.offset then TURN else nil })
        end
    end
    local load = u.carry and u.carry.n >= 3 and u.carry.res or nil
    if u.load ~= load then
        u.load = load
        if load then
            game.attach(u.id, "chest", T.load_model(load), { offset = { x = -0.27, y = 0.14, z = 0 } })
        else
            game.detach(u.id, "chest")
        end
    end
end
-- Players see others move this much late (the engine smooths them), but hear a
-- sound at once: the sound of a blow waits as long.
local SEEN_LATE = 0.1

local function clip(u, name)
    if u.clip ~= name then
        u.clip = name
        u.beat = if WORK[name] then game.time() + WORK[name].blow else nil
        pcall(game.play, u.id, name)
    end
end

local function face(u, e, to)
    walk.face(u, to)
end

-- Walk to within `near` metres of a place. True once there.
local function go(u, e, pos, near, run)
    local how = walk.go(u, e, pos, near, (if run then 5.6 else 4.2) * (u.def.pace or 1))
    if how == "there" then
        u.lost = 0
        return true
    elseif how == "walking" then
        clip(u, if run then "run" else "walk")
        u.lost = 0
    else
        clip(u, nil)
        -- No way there for a while: help them over whatever is in between.
        u.lost += 1
        if u.lost > 35 and kit.dist(e.pos, pos) < 70 then
            u.lost = 0
            for k = 0, 11 do
                local a, d = k * 0.785, if k < 8 then near * 0.8 else near + 1.5
                local x, z = pos.x + math.cos(a) * d, pos.z + math.sin(a) * d
                local y = walk.height(math.floor(x), math.floor(z))
                if y and math.abs(y - pos.y) < 3 then
                    require("flair").effect("poof", e.pos)
                    walk.place(u, { x = x, y = y + 0.02, z = z })
                    break
                end
            end
        end
    end
    return false
end

-- The i-th place round a point, so that a group does not stand in one spot.
function T.spread(pos, i)
    local r, a = 1.1 * math.sqrt(i - 0.5), i * 2.39996
    local x, z = math.floor(pos.x + math.cos(a) * r) + 0.5, math.floor(pos.z + math.sin(a) * r) + 0.5
    local y = walk.height(math.floor(x), math.floor(z))
    return if y and math.abs(y - pos.y) < 3 then { x = x, y = y, z = z } else pos
end

-- Places for a group of n sent to a point: rows across the way they come
-- (dx, dz: that way, length 1), the front row first.
function T.formation(pos, n, dx, dz)
    local wide, out = math.ceil(math.sqrt(n * 1.7)), {}
    for i = 1, n do
        local row = (i - 1) // wide
        local in_row = math.min(wide, n - row * wide)
        local side, back = ((i - 1) % wide - (in_row - 1) / 2) * 1.5, row * 1.5
        local x, z = pos.x - dz * side - dx * back, pos.z + dx * side - dz * back
        local y = walk.height(math.floor(x), math.floor(z))
        out[i] = if y and math.abs(y - pos.y) < 3 then { x = x, y = y, z = z } else T.spread(pos, i)
    end
    return out
end

-- A place to stand beside a node, each one another.
local function beside(u, node)
    if u.spot and u.spot_of == node then
        return u.spot
    end
    u.spot_of = node
    for k = 0, 9 do
        local a = u.n * 2.4 + k * 0.63
        local r = if node.tree then 1.3 else 2
        local x, z = node.x + math.cos(a) * r, node.z + math.sin(a) * r
        local y = walk.height(math.floor(x), math.floor(z))
        if y and math.abs(y - node.y) <= 1.1 then
            u.spot = { x = x, y = y, z = z }
            return u.spot
        end
    end
    u.spot = { x = node.x + 1.3, y = node.y, z = node.z }
    return u.spot
end

local function nearest_store(t, pos)
    local best, at
    for _, b in t.builds do
        if b.done and B[b.kind].store then
            local d = kit.dist(door_of(b), pos)
            if not best or d < best then
                best, at = d, b
            end
        end
    end
    return at
end

-- Where to stand beside a building: the open cell round it nearest to someone.
function edge_of(b, pos, n)
    local x0, z0, x1, z1 = b.x, b.z, b.x, b.z
    if b.len then
        x1, z1 = x0 + (if b.turn == 0 then b.len - 1 else 0), z0 + (if b.turn == 0 then 0 else b.len - 1)
    else
        x1, z1 = x0 + B[b.kind].size - 1, z0 + B[b.kind].size - 1
    end
    if n then
        -- builders spread along the sides
        local a = n * 2.4
        pos = { x = pos.x + math.cos(a) * 2.5, y = pos.y, z = pos.z + math.sin(a) * 2.5 }
    end
    local best, at
    for x = x0 - 1, x1 + 1 do
        for z = z0 - 1, z1 + 1 do
            if x < x0 or x > x1 or z < z0 or z > z1 then
                local y = walk.height(x, z)
                if y and math.abs(y - b.y) <= 4 then
                    local d = (x + 0.5 - pos.x) ^ 2 + (z + 0.5 - pos.z) ^ 2
                    if not best or d < best then
                        best, at = d, { x = x + 0.5, y = y, z = z + 0.5 }
                    end
                end
            end
        end
    end
    return at or { x = x0 - 0.5, y = b.y, z = z0 - 0.5 }
end
T.edge_of = edge_of

-- What a tool sounds like when it lands: sound, material, volume.
local SOUND = {
    wood = { "dig", "bark", 0.13 }, stone = { "dig", "rock", 0.11 }, gold = { "dig", "rock", 0.11 }, food = { "dig", "grass", 0.12 },
    farm = { "dig", "dirt", 0.1 }, build = { "build", "planks", 0.15 },
}

-- Bring what is carried to the nearest store. True when the hands are empty.
local function deliver(t, u, e)
    if not u.carry or u.carry.n <= 0 then
        u.carry = nil
        return true
    end
    local store = nearest_store(t, e.pos)
    if not store or T.room(t, u.carry.res) < 1 then
        clip(u, nil)
        return false
    end
    if u.back ~= store then
        u.back = store
        local d, f = door_of(store, 1.4), FRONT[store.turn]
        local side = (u.n % 5 - 2) * 0.6
        u.drop = { x = d.x + f[2] * side, y = d.y, z = d.z + f[1] * side }
    end
    if go(u, e, u.drop, 1.3) then
        local c = u.carry
        c.n = math.min(c.n, T.room(t, c.res)) -- (what does not fit is lost)
        t.stock[c.res] += c.n
        t.got[c.res] = (t.got[c.res] or 0) + c.n
        table.insert(t.log, { game.time(), c.res, c.n })
        game.float_text({ x = e.pos.x, y = e.pos.y + 2, z = e.pos.z }, "+" .. c.n .. " " .. c.res, { color = TINT[c.res], height = 0, size = 24 })
        u.carry, u.back = nil, nil
        t.dirty = true
        return true
    end
    return false
end

-- What came in of each good in the last minute.
function T.income(t)
    local out, now = {}, game.time()
    while t.log[1] and t.log[1][1] < now - 60 do
        table.remove(t.log, 1)
    end
    for _, l in t.log do
        out[l[2]] = (out[l[2]] or 0) + l[3]
    end
    return out
end

local LOAD = 10
local function load_of(t)
    return LOAD + 3 * T.rank("loads") + treat(t, "jam", "carry", 0)
end
-- Everyone who makes this good is told to work harder.
function T.pushed(t, res)
    return t.push ~= nil and t.push.res == res and game.time() < t.push.till
end
-- How fast they work on a good now. (t.slow: after a cold night or in a sickness, events.luau)
function T.slowed(t)
    if t.slow and game.time() >= t.slow.till then
        t.slow = nil
    end
    return if t.slow then t.slow.by else 1
end
local function pace(t, res)
    return T.slowed(t) * (if T.pushed(t, res) then PUSH.faster else 1) * treat(t, "coffee", "work", 1)
end
-- Working on `res`: is it time to carry? Another good still in the hands goes to the stores
-- first, or is dropped when those are full of it.
local function loaded(t, u, res)
    if u.carry and u.carry.res ~= res and T.room(t, u.carry.res) < 1 then
        u.carry, u.full = nil, nil
    elseif u.carry and (u.carry.res ~= res or u.carry.n >= load_of(t)) then
        u.full = true
    end
    return u.full
end
local BETWEEN = { wood = 1.6, stone = 2, gold = 6, food = 1.4 } -- (by hand: about what a post gives, gold far less)

local work = {}

function work.idle(t, u, e)
    if u.carry and u.carry.n > 0 then
        deliver(t, u, e)
        return
    end
    clip(u, nil)
    for _, o in t.units do
        if o.n < u.n and o.job.type == "idle" then
            local q = game.entity(o.id)
            if q and math.abs(q.pos.x - e.pos.x) < 0.6 and math.abs(q.pos.z - e.pos.z) < 0.6 then
                -- not in one another's place
                T.order(t, u, { type = "move", pos = T.spread(e.pos, u.n % 9 + 2), hold = u.hold })
                return
            end
        end
    end
end

function work.move(t, u, e)
    if go(u, e, u.job.pos, 0.9, true) then
        u.rest = game.time() + (u.job.rest or 0)
        T.order(t, u, { type = "idle", hold = u.job.hold })
    end
end

function work.gather(t, u, e, now)
    local job = u.job
    if T.room(t, job.res) < 1 then
        T.tell(t, "The warehouses are full of " .. job.res)
        T.order(t, u, { type = "idle" })
        return
    elseif loaded(t, u, job.res) then
        if deliver(t, u, e) then
            u.full = nil
        end
        return
    end
    local node = job.node
    if not node or node.gone then
        -- the next one like it, near where the last one was
        local from = job.at or e.pos
        if job.res == "wood" then
            u.seek = u.seek or {}
            job.node = nodes.seek(u.seek, from.x, from.y, from.z)
        else
            job.node = nodes.nearest(job.res, from.x, from.z, 55)
        end
        if job.node then
            u.seek = nil
        elseif job.res ~= "wood" or u.seek.over then
            u.seek = nil
            if not deliver(t, u, e) then
                return
            end
            T.tell(t, "No more " .. job.res .. " near here: a villager looks for other work")
            T.order(t, u, { type = "idle" })
        end
        return
    end
    job.at = { x = node.x, y = node.y, z = node.z }
    if go(u, e, beside(u, node), 1) then
        if u.clip ~= doing(u) then
            face(u, e, node)
            clip(u, doing(u))
            u.wait = now + BETWEEN[job.res]
        elseif now >= u.wait then
            u.wait = now + BETWEEN[job.res] / pace(t, job.res)
            local n, last = nodes.take(hand(t), node, 1)
            u.carry = u.carry or { res = job.res, n = 0 }
            u.carry.n += n
            if last and node.tree then
                t.felled[math.floor(node.x) .. "," .. math.floor(node.z)] = { math.floor(node.x), math.floor(node.z), node.y, node.top - node.y, node.wide }
                table.insert(t.fell_order, math.floor(node.x) .. "," .. math.floor(node.z))
            end
        end
    end
end

-- At a post in a building that makes something.
function work.staff(t, u, e, now)
    local b = u.job.b
    local def = B[b.kind]
    if b.ore == 0 and u.carry then
        u.full = true -- the last of it
    end
    if b.gone or T.room(t, def.makes) < 1 or (b.ore == 0 and not u.carry) then
        T.order(t, u, { type = "idle" })
        return
    elseif loaded(t, u, def.makes) then
        if deliver(t, u, e) then
            u.full = nil
        end
        return
    end
    if not u.job.at then
        if def.flat then
            local k = u.n % 4
            u.job.at = { x = b.x + (if k % 2 == 0 then 2.5 else 4.5), y = b.y, z = b.z + (if k < 2 then 2 else 5) }
        else
            local d = door_of(b, 1)
            u.job.at = edge_of(b, d, u.n)
        end
    end
    if go(u, e, u.job.at, 0.9) then
        local short = not u.carry and T.starved(t, b.kind)
        if short then -- (they stand by for a while, then look for other work)
            clip(u, nil)
            u.starved = u.starved or now + 6
            if now > u.starved then
                u.starved = nil
                T.order(t, u, { type = "idle" })
            end
            return
        end
        u.starved = nil
        local every = def.every / pace(t, def.makes) / (if (b.spur or 0) > now then SPUR.faster else 1) / T.faster(t, b)
        if u.clip ~= doing(u) then
            face(u, e, middle_of(b))
            clip(u, doing(u))
            u.wait = now + every
        elseif now >= u.wait then
            u.wait = now + every
            if b.ore then
                if b.ore <= 0 then
                    return
                end
                b.ore -= 1
                if b.ore <= 0 then
                    b.ore = 0
                    T.tell(t, "The gold mine is empty: there is no more gold near here. Tear it down for its place", 8)
                end
            end
            if def.uses and T.craft(t, b.kind, 1) < 1 then
                u.full = u.carry ~= nil or nil -- (away with what there is)
                return
            end
            u.carry = u.carry or { res = def.makes, n = 0 }
            u.carry.n += 1
            local side = b.way == 2 and MASTERS[b.kind] and MASTERS[b.kind].side
            if side then
                b.more = (b.more or 0) + 1
                if b.more >= MASTERS.every then
                    b.more = 0
                    t.stock[side] += math.min(1, T.room(t, side))
                end
            end
        end
    end
end

local function has_posts(t)
    for _, b in t.builds do
        if b.want then
            return true
        end
    end
    return false
end

-- After building: the next thing to build, then work that fits, then the old job.
local function next_job(t, u, b)
    local e = game.entity(u.id)
    local best, at
    for _, o in t.builds do
        if not o.done or o.grow then
            local d = kit.dist(middle_of(o), e.pos)
            if d < 45 and (not best or d < best) then
                best, at = d, o
            end
        end
    end
    if at then
        T.order(t, u, { type = "build", b = at })
    elseif b.want and #T.staff(t, b) < b.want then
        T.order(t, u, { type = "staff", b = b })
    elseif u.before and not (u.before.b and (u.before.b.gone or #T.staff(t, u.before.b) >= u.before.b.want)) then
        T.order(t, u, u.before)
    elseif b.kind == "store" and not has_posts(t) then
        T.order(t, u, { type = "gather", res = "wood", at = middle_of(b) })
    else
        T.order(t, u, { type = "idle" })
    end
end

function work.build(t, u, e, now)
    local b = u.job.b
    if b.gone or (b.done and b.hp >= b.max and not b.grow) then
        next_job(t, u, b)
        return
    end
    if not u.job.at or u.job.of ~= b then
        u.job.at, u.job.of = edge_of(b, e.pos, u.n), b
    end
    if go(u, e, u.job.at, 1.6) then
        if u.clip ~= doing(u) then
            face(u, e, middle_of(b))
            clip(u, doing(u))
            u.wait = now
        end
        local dt = math.min(0.5, now - (u.worked or now)) * treat(t, "tea", "build", 1)
        local def = B[b.kind]
        local all = def.work * (if b.kind == "wall" then b.len else 1)
        if not b.done then
            b.prog = math.min(1, b.prog + dt / all)
            raise(b)
            if b.prog >= 1 then
                finish(t, b)
                host.raised(if b.by and game.entity(b.by) then b.by else hand(t), b, middle_of(b))
                sound.at("build", middle_of(b), 0.4, "planks")
                if b.kind ~= "wall" then
                    T.tell(t, T.called(t, b.kind, b.level) .. " is ready")
                    game.track("built_" .. b.kind, hand(t))
                end
            end
        elseif b.grow then
            b.grow = math.min(1, b.grow + dt / (all * b.level * 1.5))
            if b.grow >= 1 then
                level_up(t, b)
                sound.at("build", middle_of(b), 0.4, "planks")
                if b.kind ~= "wall" then
                    T.tell(t, if def.tiers then T.called(t, b.kind, b.level) .. " is ready" else def.name .. " is at level " .. b.level)
                end
            end
        else
            b.hp = math.min(b.max, b.hp + dt * b.max / math.max(all, 10))
        end
        u.worked = now
    else
        u.worked = now
    end
end

function work.follow(t, u, e)
    local o = game.entity(u.job.who)
    if not o then
        T.order(t, u, { type = "idle" })
        return
    end
    if T.above and T.above(u.job.who) then
        clip(u, nil)
        return -- they are at the table: wait where they left
    end
    if kit.dist(o.pos, e.pos) > 45 then
        walk.place(u, { x = o.pos.x + (u.n % 3 - 1), y = o.pos.y + 0.1, z = o.pos.z + 1 })
        return
    end
    local a = u.n * 2.4
    go(u, e, { x = o.pos.x + math.cos(a) * 2.4, y = o.pos.y, z = o.pos.z + math.sin(a) * 2.4 }, 2.2, true)
end

function work.attack(t, u, e)
    -- (fighting comes first, below; nothing left to fight)
    T.order(t, u, { type = "idle" })
end

---------------------------------------------------------------- who does what

-- How full the stores are of a good: 0 to 1.
local function full(t, res)
    return t.stock[res] / math.max(1, T.cap(t))
end

-- Villagers with nothing to do find it themselves: first what is being built, then the
-- posts, beginning with the good the town has least of, then what is broken. A few
-- change places when one good runs out while another is plenty.
-- So broken that nobody can work there.
function T.overrun(b)
    return b.done and b.hp < b.max * 0.3
end

function T.manage(t, now)
    T.recruit(t)
    local free, posts, counts, sites = {}, {}, {}, {}
    for _, u in t.units do
        local job = u.job
        if job.type == "staff" then
            counts[job.b] = (counts[job.b] or 0) + 1
            if counts[job.b] > job.b.want or T.overrun(job.b) then
                T.order(t, u, { type = "idle" }) -- the players want fewer here, or it has to be mended first
            end
        elseif job.type == "build" then
            sites[job.b] = (sites[job.b] or 0) + 1
        end
        if u.kind == "villager" and u.job.type == "idle" and not u.hold and not u.held and now >= (u.rest or 0) and now >= (u.scared or 0) and game.entity(u.id) then
            table.insert(free, u)
        end
    end
    local function send(b, job)
        local best, at
        for i, u in free do
            local d = kit.dist(game.entity(u.id).pos, middle_of(b))
            if not best or d < best then
                best, at = d, i
            end
        end
        if at then
            T.order(t, table.remove(free, at), job)
        end
    end
    local broken, sent = {}, next(sites) ~= nil
    for _, b in t.builds do
        local def = B[b.kind]
        if not b.done then
            if b.kind ~= "center" then
                for _ = (sites[b] or 0) + 1, if b.len then 1 else 3 do
                    send(b, { type = "build", b = b })
                end
            end
        elseif b.grow and (sites[b] or 0) < 2 then
            send(b, { type = "build", b = b })
        end
        if (b.grow or not b.done) and b.kind ~= "center" and not sites[b] and #free == 0 and not sent then
            sent = true -- everybody is busy: somebody leaves their work for it
            T.send_builders(t, b)
        end
        if b.done and def.staff and b.ore ~= 0 and T.room(t, def.makes) > T.cap(t) * 0.05 and not T.starved(t, b.kind) and not T.overrun(b) then
            for _ = (counts[b] or 0) + 1, b.want do
                table.insert(posts, b)
            end
        end
        if b.done and b.hp < b.max * 0.95 and not sites[b] then
            table.insert(broken, b)
        end
    end
    local function need(b)
        return full(t, B[b.kind].makes) - (if T.pushed(t, B[b.kind].makes) then 1 else 0)
    end
    -- (one post of each kind at a time: two friends short of hands get a bit of everything)
    local given = {}
    while #free > 0 and #posts > 0 do
        local best, at
        for i, b in posts do
            local n = need(b) + (given[b.kind] or 0)
            if not best or n < best then
                best, at = n, i
            end
        end
        local b = table.remove(posts, at)
        given[b.kind] = (given[b.kind] or 0) + 0.25
        send(b, { type = "staff", b = b })
    end
    for _, b in broken do
        if #free > 0 then
            send(b, { type = "build", b = b })
        end
    end
    if #posts > 0 then
        table.sort(posts, function(a, b)
            return need(a) < need(b)
        end)
        local most, who
        for _, u in t.units do
            if u.job.type == "staff" and not u.job.told and not u.carry then
                local n = need(u.job.b)
                if not most or n > most then
                    most, who = n, u
                end
            end
        end
        if who and most - need(posts[1]) > 0.4 then
            T.order(t, who, { type = "staff", b = posts[1] })
        end
    end
end

-- A little of every treat goes each minute, more with more people.
local function use_treats(t, seconds)
    for res in TREATS do
        t.stock[res] = math.max(0, t.stock[res] - math.ceil(#t.units / 10) * seconds / 60)
    end
end

-- With nobody near, a town does not walk about: what it does is worked out each minute,
-- and once more when someone comes.
local function doze(t, now)
    local near = false
    for _, p in host.inside() do
        local e = game.entity(p)
        near = near or (e ~= nil and kit.dist(e.pos, middle_of(t.builds[1])) < AWAKE)
    end
    if not near and not t.asleep then
        t.asleep = now
        for _, u in t.units do
            walk.halt(u)
            clip(u, nil)
            u.beat = nil
        end
    elseif t.asleep and (near or now - t.asleep >= 60) then
        T.produce(t, now - t.asleep, {})
        T.recruit(t, true)
        t.asleep = if near then nil else now
    end
end

game.every(1.5, function()
    for _, t in towns do
        if not t.loading and t.builds[1].done then
            local now = game.time()
            doze(t, now)
            if not t.asleep then
                T.manage(t, now)
                if now >= (t.eat or 0) then
                    t.eat = now + 60
                    use_treats(t, 60)
                end
                if treat(t, "fish", "heal") then
                    for _, u in t.units do
                        if u.def.soldier and u.clip ~= "fight" and game.entity(u.id) then
                            health.heal(u.id, TREATS.fish.heal)
                        end
                    end
                end
            end
        end
    end
end)

-- More or fewer hands in a building (or soldiers in a barracks). Returns why not, or nil.
function T.set_staff(t, b, more)
    local key, what = if b.want then "want" else "army", if b.want then "staff" else "army"
    local n = b[key] + more
    if n < 0 then
        return "Nobody is wanted here already"
    elseif n > amount(b, what) then
        return "There is no room for more: upgrade it"
    end
    b[key] = n
    t.dirty = true
    return nil
end

-- Whoever is there can have one good made faster for a while. It costs a meal.
function T.push(t, res)
    if T.pushed(t, res) then
        return "They work as hard as they can already"
    elseif t.stock.food < PUSH.food then
        return "Not enough food: " .. PUSH.food .. " food"
    end
    t.stock.food -= PUSH.food
    t.push = { res = res, till = game.time() + PUSH.seconds }
    t.dirty = true
    game.track("town_push", hand(t))
    return nil
end

-- Someone leaves for good.
local function dismiss(t, u)
    t.stock.horses += u.def.cost.horses or 0 -- (it carries the next rider)
    T.lost(u.id)
    if game.entity(u.id) then
        game.remove(u.id)
    end
end

-- What stands between the town and its next soldier of a kind; nil: nothing.
function T.short(t, kind)
    if (U[kind].age or 1) > t.age then
        return "the " .. AGES[U[kind].age].name .. " age"
    end
    local cost = table.clone(U[kind].cost)
    cost.food = (cost.food or 0) + SPARE
    for _, k in KINDS do
        if cost[k] and t.stock[k] < cost[k] then
            return cost[k] .. " " .. good(k)
        end
    end
    return nil
end

-- The best soldier of a line the town can pay for now (nil: none), and the best its age knows.
function T.best(t, line)
    local best, known
    for _, kind in T.LINES[line] do
        if U[kind].age <= t.age then
            known = kind
            best = if T.short(t, kind) then best else kind
        end
    end
    return best, known
end

-- The weakest soldier of a line, if the town can pay for a better kind, and that kind.
local function to_raise(t, line)
    local best = T.best(t, line)
    local weak
    for _, u in t.units do
        if best and u.def.line == line and u.def.age < U[best].age and (not weak or u.def.age < weak.def.age) then
            weak = u
        end
    end
    return weak, best
end

-- A soldier short: the barracks trains the next one by itself, the best the town can pay for. None
-- short: the weakest goes back in and comes out as a better one. at_once: they are there already
-- (while nobody was looking).
function T.recruit(t, at_once)
    for _, b in t.builds do
        local line = b.army and b.done and B[b.kind].line
        while line and #b.queue == 0 do
            local _, want = T.army(t, line)
            local have, weak = T.heads(t, line), nil
            local kind = T.best(t, line)
            if have > want then
                break
            elseif have == want or T.soldiers(t) >= MOST_SOLDIERS then
                weak, kind = to_raise(t, line)
                if not weak or (t.raid and t.raid.group) then
                    break
                end
            elseif not kind then
                break
            end
            pay(t, U[kind].cost)
            if at_once then
                if weak then
                    dismiss(t, weak)
                end
                local u = add_unit(t, kind, T.spread(door_of(b, 4), (t.count or 0) % 12 + 1))
                u.post = game.entity(u.id).pos
            else
                table.insert(b.queue, kind)
                b.left, b.swap = U[kind].time, weak and weak.id
            end
        end
    end
end

---------------------------------------------------------------- raids nobody sees

-- The void comes for what is worth taking: a town with goods in its stores. For a small one it rarely takes the
-- trouble (EAGER: the share of nights by age), and what comes then is small too; the other nights belong to
-- the dead (horde.luau). Too big, and the void comes; too small, and the dead take the land.
local WORTHWHILE, EAGER = 1000, { 0.35, 0.6, 1, 1 }
function T.envied(t)
    local goods = 0
    for _, k in KINDS do
        goods += t.stock[k]
    end
    return t.age >= 3 or goods >= WORTHWHILE
end
-- Does it come tonight?
function T.tempts(t)
    return T.envied(t) and game.random() < (EAGER[t.age] or 1) * (1 - 0.12 * T.rank("quiet"))
end

-- What there is to climb over (walls) and to break (forts): what the raiders bring depends on it.
function T.forts(t)
    local has = {}
    for _, b in t.builds do
        if b.done and B[b.kind].tiers then
            has.forts = true
            has.walls = has.walls or b.kind == "wall"
        end
    end
    return has
end

-- The raid a town draws (siege.luau: gates, steps, n): bigger for every night it stood, for its people,
-- its buildings, its walls, and above all for what lies in its warehouses; and for every friend there to help.
function T.raid_plan(t)
    local goods, builds, friends, stores, walls = 0, 0, 0, 0, 0
    for _, k in KINDS do
        goods += math.floor(t.stock[k])
    end
    for _, b in t.builds do
        builds += if b.done and not b.len then 1 else 0
        stores += if b.done and b.kind == "store" then 1 else 0
        walls += if b.done and b.kind == "wall" then b.len else 0
    end
    for _, p in host.inside() do
        local e = game.entity(p)
        friends += if e and kit.dist(e.pos, middle_of(t.builds[1])) < NEAR then 1 else 0
    end
    local n = 2 + math.min(4, (t.nights or 0) // 2) + #t.units // 7 + builds // 6 + goods // 900 + math.min(4, stores) + math.min(3, walls // 40)
    return siege.plan(t.age, n * (1 + 0.25 * math.max(0, friends - 1)) * treat(t, "fireworks", "scare", 1)) -- (rounded to whole squads)
end
function T.raiders(t)
    return T.raid_plan(t).n
end

-- How strong each of them is, against the usual 1: whoever envies a city is no longer a poor neighbour.
function T.might(t)
    return siege.might(t.age)
end

-- Up to n of the good the town has most of, gone from a warehouse. Returns which, and how much.
-- (res: more of the same)
function T.steal(t, n, res)
    if not res then
        res = KINDS[1]
        for _, k in KINDS do
            res = if t.stock[k] > t.stock[res] and k ~= "horses" then k else res
        end
    end
    n = math.max(0, math.min(n, math.floor(t.stock[res]) - SAFE))
    t.stock[res] -= n
    t.dirty = true
    return res, n
end

-- Is there anything raiders would find?
function T.rich(t)
    for _, k in KINDS do
        if t.stock[k] >= SAFE + 1 and k ~= "horses" then
            return true
        end
    end
    return false
end

-- Goods taken from a raider who fell.
function T.recover(t, res, n)
    t.stock[res] += math.min(n, T.room(t, res))
    t.dirty = true
end

-- A raid on a town that nobody is near: who wins is worked out. Returns
-- { n, held, took = { [good] = n }, soldiers, villagers }: the last two were killed.
function T.raid_unseen(t, n)
    local out = { n = n, took = {}, soldiers = 0, villagers = 0 }
    local army, folk, power, wall = {}, {}, 0, 0
    for _, u in t.units do
        table.insert(if u.def.soldier then army else folk, u)
        power += u.def.power or 0
    end
    for _, b in t.builds do
        if b.done then
            power += if b.kind == "tower" then 1 + b.level else 0
            wall += if b.kind == "wall" then b.len * (0.5 + 0.5 * b.level) else 0
        end
    end
    power *= 1 + math.min(0.4, wall / 200) * (if t.age >= 3 then 0.6 else 1) -- (those who come then know how to break them)
    local through = math.ceil(n - power / T.might(t))
    out.held = through <= 0
    out.soldiers = math.min(#army, math.floor(#army * math.min(0.8, 0.4 * n * T.might(t) / math.max(power, 1)) + game.random()))
    for i = 1, out.soldiers do
        dismiss(t, army[#army + 1 - i])
    end
    if not out.held then
        for _ = 1, through do
            local res, took = T.steal(t, 45)
            if took > 0 then
                out.took[res] = (out.took[res] or 0) + took
            end
        end
        out.villagers = math.clamp(through // 4, 0, math.min(6, math.max(0, #folk - 3)))
        for i = 1, out.villagers do
            dismiss(t, folk[#folk + 1 - i])
        end
        for _ = 1, math.min(through, 5) do -- (nothing falls while nobody can mend it)
            local b = t.builds[game.random(1, #t.builds)]
            if b.done then
                b.hp = math.max(b.max * 0.15, b.hp - b.max * 0.35 * (1 - 0.2 * T.rank("walls")))
            end
        end
    end
    t.dirty = true
    return out
end

-- A night with n of the dead about a town that nobody is near. What stands inside lit walls is
-- never touched; outside it buildings are overrun and people may die, but nothing falls, no goods
-- go and three villagers always live. Returns { n, shut, held, hurt, villagers }.
function T.dead_unseen(t, n)
    local out = { n = n, hurt = 0, villagers = 0 }
    local list, power, folk = T.exposed(t), 0, {}
    out.shut = t.light ~= nil and #list == 0
    if out.shut then
        return out
    end
    for _, u in t.units do
        power += u.def.power or 0
        if not u.def.soldier then
            table.insert(folk, u)
        end
    end
    for _, b in t.builds do
        power += if b.done and b.kind == "tower" then 1 + b.level else 0
    end
    local through = math.ceil(n - power * 1.5)
    out.held = through <= 0
    for _ = 1, math.min(through, 5) do
        local b = #list > 0 and table.remove(list, game.random(1, #list))
        if b then
            b.hp = math.max(b.max * 0.2, b.hp - b.max * 0.45 * (1 - 0.2 * T.rank("walls")))
            out.hurt += 1
        end
    end
    if not t.light then -- (else they sleep inside)
        out.villagers = math.clamp(through // 6, 0, math.max(0, #folk - 3))
        for i = 1, out.villagers do
            dismiss(t, folk[#folk + 1 - i])
        end
    end
    t.dirty = true
    return out
end

function T.dead_news(r)
    if r.shut then
        return "The dead stood around your walls at night and went away again"
    elseif r.held then
        return r.n .. " of the dead came at night and were beaten"
    end
    return r.n .. " of the dead came at night: " .. r.hurt .. (if r.hurt == 1 then " building" else " buildings") .. " outside lit walls damaged" .. (if r.villagers > 0 then ", " .. r.villagers .. (if r.villagers == 1 then " villager" else " villagers") .. " killed" else "")
end

-- What such a raid did, in words.
function T.raid_news(r)
    local lost = {}
    if next(r.took) then
        table.insert(lost, "they took " .. cost_text(r.took))
    end
    if r.villagers > 0 then
        table.insert(lost, "carried off " .. r.villagers .. (if r.villagers == 1 then " villager" else " villagers"))
    end
    if r.soldiers > 0 then
        table.insert(lost, r.soldiers .. (if r.soldiers == 1 then " soldier fell" else " soldiers fell"))
    end
    return r.n .. " raiders came and " .. (if r.held then "were beaten" elseif next(r.took) then "broke in" else "broke in but found nothing") .. (if #lost > 0 then ": " .. table.concat(lost, ", ") else "")
end

-- What the town did in `seconds` with nobody there: its work, and now and then a raid.
-- Returns what came in, and the raids. However long it was, no more than AWAY raids came.
local AWAY = 3
function T.while_away(t, seconds)
    local got, raids = {}, {}
    if seconds < 30 then
        return got, raids
    end
    local nights = seconds // NIGHT
    local parts = math.min(AWAY, nights)
    for _ = 1, parts do
        T.produce(t, seconds / (parts + 1), got)
        T.recruit(t, true)
        t.nights = (t.nights or 0) + nights // parts
        if t.nights > 1 and T.tempts(t) then
            table.insert(raids, T.raid_unseen(t, T.raiders(t)))
        end
    end
    T.produce(t, seconds / (parts + 1), got)
    T.recruit(t, true)
    for _, res in KINDS do
        got[res] = got[res] and got[res] >= 1 and math.floor(got[res] + 0.001) or nil
    end
    return got, raids
end

-- Buildings are finished, and the posts make what they would have made, until the stores
-- are full. Adds what came in to `got`.
function T.produce(t, seconds, got)
    local people = 0
    for _, u in t.units do
        people += if u.kind == "villager" and not u.hold then 1 else 0
    end
    if people == 0 or seconds <= 0 then
        return
    end
    local hours = seconds * people
    for _, b in t.builds do
        if not b.done and hours > 0 then
            local all = B[b.kind].work * (if b.kind == "wall" then b.len else 1)
            local n = math.min(hours, all * (1 - b.prog))
            hours -= n
            b.prog += n / all
            if b.prog > 0.999 then
                finish(t, b)
            else
                raise(b)
            end
        elseif b.grow and hours > 0 then
            local all = B[b.kind].work * b.level * 1.5
            local n = math.min(hours, all * (1 - b.grow))
            hours -= n
            b.grow += n / all
            if b.grow > 0.999 then
                level_up(t, b)
            end
        end
    end
    if t.aging then
        t.aging -= seconds
        if t.aging <= 0 then
            age_up(t)
        end
    end
    for _, b in t.builds do
        local n = t.stock.horses
        if b.kind == "stable" and b.done and n >= 2 and n < HERD then
            t.stock.horses = math.min(HERD, n + seconds / FOAL)
            break
        end
    end
    local load, crew = load_of(t), {}
    for _, b in t.builds do
        local def = B[b.kind]
        local store = b.done and def.staff and nearest_store(t, middle_of(b))
        if store then
            local trip = 2 * kit.dist(door_of(store), middle_of(b)) / 4.2 * (1 - (1 - 1 / roads.FASTER) * roads.share(door_of(store), middle_of(b))) + 2
            table.insert(crew, { b = b, res = def.makes, rate = load / (load * def.every / treat(t, "coffee", "work", 1) / T.faster(t, b) + trip) })
        end
    end
    local step = math.max(60, seconds / 200)
    for _ = 1, math.ceil(seconds / step) do
        table.sort(crew, function(a, b)
            return full(t, a.res) < full(t, b.res)
        end)
        local left = people
        for _, c in crew do
            local n = math.min(c.b.want, left)
            local made = math.min(n * c.rate * math.min(step, seconds), T.room(t, c.res), c.b.ore or math.huge)
            made = if B[c.b.kind].uses and made > 0 then T.craft(t, c.b.kind, made) else made
            if made > 0 then
                c.b.ore = c.b.ore and math.max(0, math.floor(c.b.ore - made))
                left -= n
                t.stock[c.res] += made
                got[c.res] = (got[c.res] or 0) + made
                local side = c.b.way == 2 and MASTERS[c.b.kind] and MASTERS[c.b.kind].side
                if side then
                    local more = math.min(made / MASTERS.every, T.room(t, side))
                    t.stock[side] += more
                    got[side] = (got[side] or 0) + more
                end
            end
        end
    end
    use_treats(t, seconds)
    t.dirty = true
end

---------------------------------------------------------------- fighting

local foes = {} -- everyone to fight, looked up a few times a second

-- While the void is in a town (from the first one out of the gate to the last) every soldier of it
-- defends all of it: they go for whoever is within GUARD of one of its buildings, wherever they
-- stood, and walk from building to building, in troops, while there is nobody. Then they go back to
-- their places. Not those who follow a player, nor those told something since the alarm. They leave
-- the gate alone unless it is near them: before it they would fall one by one, and rise for the void.
-- When there are far too few of them (t.few) they stay where they are: the barracks sends more.
local GUARD, TROOP = 13, 5
function T.besieged(t)
    return t.raid ~= nil and t.raid.group ~= nil
end
function T.defends(t, u)
    return T.besieged(t) and u.def.soldier and u.job.type == "idle" and (u.told or -1) < t.raid.since and not t.few
end

-- Who is in the town now (looked up with `foes`).
local function look_out(t)
    t.inside = {}
    local n, all = 0, 0
    for _, u in t.units do
        n += if u.def.soldier then 1 else 0
    end
    for id, f in foes do
        for _, b in t.builds do
            local m = middle_of(b)
            if (m.x - f.pos.x) ^ 2 + (m.z - f.pos.z) ^ 2 < GUARD * GUARD then
                t.inside[id] = f
                all += 1
                break
            end
        end
    end
    t.few = n * 3 < all
end

-- Whom a soldier who defends the town goes for: the nearest, but not all for the same one.
local function intruder(t, u, e)
    local on = {}
    for _, o in t.units do
        if o ~= u and o.mark then
            on[o.mark] = (on[o.mark] or 0) + 1
        end
    end
    local best, at
    for id, f in foes do
        local d = kit.dist(f.pos, e.pos)
        local far = f.kind == "void_hurler" and u.def.line == "horse" -- (riders go out to the engines)
        if d < u.def.range + 2 or far or (t.inside and t.inside[id]) then
            d += 4 * math.max(0, (on[id] or 0) - 1) + (if f.kind == "void_gate" then 60 else 0) - (if u.mark == id then 5 else 0)
            if not best or d < best then
                best, at = d, f
            end
        end
    end
    return at
end

-- From building to building, each troop on a way of its own.
local function patrol(t, u, e, now)
    local i = 0
    for _, o in t.units do
        if o == u then
            break
        end
        i += if o.def.soldier then 1 else 0
    end
    t.rounds = t.rounds or {}
    local r = t.rounds[i // TROOP]
    if not r or now > r.till or r.b.gone then
        r = { b = t.builds[game.random(1, #t.builds)], till = now + 14 }
        t.rounds[i // TROOP] = r
    end
    if u.round ~= r then
        u.round, u.beside = r, edge_of(r.b, e.pos, u.n)
    end
    if go(u, e, u.beside, 1.5) then
        clip(u, nil)
        r.till = math.min(r.till, now + 3)
    end
end

local function fight(t, u, e, now)
    local def = u.def
    local target
    u.post = u.post or e.pos
    if u.job.type == "attack" then
        target = foes[u.job.id]
        if not target then
            return false
        end
    elseif T.defends(t, u) then
        target = intruder(t, u, e)
        u.mark = target and target.id
        if not target then
            return false
        end
    else
        u.mark = nil
        local post = if u.job.type == "idle" and u.post then u.post else e.pos
        local best
        for id, f in foes do
            local d = kit.dist(f.pos, e.pos)
            -- (from inside lit walls nobody runs out to the dead: those who shoot do that from there)
            if f.kind == "zombie" and d > def.range and not T.lit(f.pos.x, f.pos.z) and T.lit(post.x, post.z) then
                continue
            end
            if d < def.sight and kit.dist(f.pos, post) < def.sight + 6 and (not best or d < best) then
                best, target = d, f
            end
        end
        if not target then
            return false
        end
    end
    target = game.entity(target.id)
    if not target then
        return false
    end
    local d = kit.dist(target.pos, e.pos)
    if d <= def.range and (def.range < 4 or game.can_see(u.id, target.id)) then
        if u.way then
            walk.halt(u)
        end
        if now >= u.next_hit then
            u.next_hit = now + def.every
            face(u, e, target.pos)
            u.clip = "fight"
            pcall(game.play, u.id, if def.range > 4 then "shoot" else "attack", { once = true, fade = 0.08 })
            if def.range > 4 then
                local from = { x = e.pos.x, y = e.pos.y + 1.4, z = e.pos.z }
                game.shoot({ from = from, dir = { x = target.pos.x - from.x, y = target.pos.y + 0.8 - from.y + d * 0.04, z = target.pos.z - from.z }, speed = 28, gravity = 5, owner = u.id, damage = 0, model = def.shot or "p_arrow", sound = "" })
                sound.at("bow_shot", e.pos, 0.18)
                local id = target.id
                game.after(d / 28, function()
                    if game.entity(id) then
                        danger.smite(id, def.damage * treat(t, "dates", "hit", 1), u.id)
                    end
                end)
            else
                local id = target.id
                game.after(0.2, function() -- when the blade gets there
                    local o = game.entity(id)
                    if o and game.entity(u.id) then
                        game.effect("hit", { x = o.pos.x, y = o.pos.y + 0.9, z = o.pos.z })
                        sound.at("sword_hit", o.pos, 0.16)
                        danger.smite(id, def.damage * treat(t, "dates", "hit", 1), u.id)
                    end
                end)
            end
        end
    else
        -- (something in the way of a shot: closer, until it is not)
        go(u, e, target.pos, if d <= def.range then 1.5 else math.max(1.2, def.range - 1), true)
    end
    return true
end

-- A villager with a foe at their heels runs home.
local function flee(t, u, e, now)
    if (u.cower or 0) > now then -- (a thief has them by the arm)
        walk.halt(u)
        clip(u, nil)
        return true
    end
    if (u.scared or 0) < now then
        local near
        for _, f in foes do
            if kit.dist(f.pos, e.pos) < 6 then
                near = true
                break
            end
        end
        if not near then
            return false
        end
        u.scared = now + 5
    end
    local home = t.builds[1]
    local d = door_of(home, 1.2)
    if not go(u, e, d, 1.5, true) then
        return true
    end
    clip(u, nil)
    return true
end

-- Someone is carried off (by: the raider), let go again, or gone through a gate for good.
function T.seize(u, by)
    walk.halt(u)
    u.held, u.carry, u.scared, u.beat = by, nil, 0, nil
    if u.job.type ~= "idle" then
        T.order(u.t, u, { type = "idle" })
    end
    clip(u, "run") -- (their legs kick in the air)
end
function T.free(u)
    u.held, u.scared = nil, game.time() + 6 -- straight home
    clip(u, nil)
end
function T.gone(t, u)
    T.lost(u.id)
    game.remove(u.id)
end

local function think(t, u, now)
    local e = game.entity(u.id)
    if not e then
        return
    end
    if u.held then
        if not game.entity(u.held) then
            T.free(u)
        end
        return
    end
    if u.def.soldier then
        if not (u.job.type == "move" and u.job.now) and fight(t, u, e, now) then
            return
        end
        if T.defends(t, u) then
            patrol(t, u, e, now)
            carry_gear(u)
            return
        end
        u.round = nil
        if u.job.type == "idle" and u.post and kit.dist(u.post, e.pos) > 4 then
            go(u, e, u.post, 1.5) -- back to where they stood
            return
        end
    elseif flee(t, u, e, now) then
        return
    end
    if u.clip == "fight" then
        clip(u, nil)
    end
    work[u.job.type](t, u, e, now)
    carry_gear(u)
end

-- Can the player hear this (a town works on when they are far off)?
function T.heard(t, pos)
    for _, p in host.inside() do
        local e = game.entity(p)
        if e and kit.dist(e.pos, pos) < 45 then
            return true
        end
    end
    return false
end

-- The tool of `u` lands: its sound. With many at work each is heard only every
-- few swings, and never two at the same moment: a murmur, not a machine.
local function strike(t, u, now)
    local w = WORK[u.clip]
    if not w then
        u.beat = nil
        return
    end
    u.beat += w.swing
    if u.clip ~= "gather" and game.entity(u.id) and T.heard(t, game.entity(u.id).pos) then
        -- chips fly where the tool lands
        local at, way = game.entity(u.id).pos, math.rad(game.entity(u.id).yaw)
        local low = u.clip == "hoe"
        game.effect("dust", { x = at.x + math.cos(way) * 0.95, y = at.y + (if low then 0.1 else 0.9), z = at.z + math.sin(way) * 0.95 }, { x = -math.cos(way), y = 0.6, z = -math.sin(way) }, DUST[u.clip])
    end
    u.swings = (u.swings or u.n) + 1
    local s = SOUND[if u.job.type == "gather" then u.job.res else u.job.type]
    if not s or u.swings % math.ceil((t.busy or 1) / 4) ~= 0 then
        return
    elseif now - (t.struck or 0) < 0.08 then
        u.swings -= 1 -- somebody else is heard right now: the next swing then
        return
    end
    local e = game.entity(u.id)
    if e and T.heard(t, e.pos) then
        t.struck = now
        -- (sent on its way now, so the last blow before walking off is heard too)
        game.after(SEEN_LATE, function()
            sound.at(s[1], e.pos, s[3] * (0.75 + math.random() * 0.4), s[2])
        end)
    end
end

-- Those who go with a player, however far from a town that sleeps.
local function followers(t)
    local list = {}
    for _, u in t.units do
        if u.job.type == "follow" or u.job.type == "attack" then
            table.insert(list, u)
        end
    end
    return list
end

-- The dead out there see the soldiers somebody brought along (danger.luau).
local OUT = 60 -- metres from the town center: out in the wild
local abroad, abroad_at = {}, -1
danger.troops = function()
    local now = game.time()
    if now >= abroad_at + 0.5 or now < abroad_at then
        abroad, abroad_at = {}, now
        for _, t in towns do
            local m = t.builds[1] and middle_of(t.builds[1])
            for _, u in if m and not t.loading then t.units else {} do
                local e = u.def.soldier and game.entity(u.id)
                if e and kit.dist(e.pos, m) > OUT and not T.lit(e.pos.x, e.pos.z) then
                    table.insert(abroad, e)
                end
            end
        end
    end
    return abroad
end

local tick = 0
game.on("tick", function(dt)
    tick += 1
    local now = game.time()
    if tick % 8 == 0 and next(towns) then
        foes = {}
        for kind in combat.FOES do
            if kind ~= "dummy" and kind ~= "void_ladder" then
                for _, id in game.entities(kind) do
                    foes[id] = game.entity(id)
                end
            end
        end
        for _, t in towns do
            if T.besieged(t) and not t.asleep then
                look_out(t)
            end
        end
    end
    for _, t in towns do
        if not t.loading then
            local busy = 0
            for i, u in if t.asleep then followers(t) else t.units do
                if (i + tick) % 6 == 0 then
                    think(t, u, now)
                end
                if u.beat then
                    busy += 1
                    if now + dt / 2 >= u.beat then
                        strike(t, u, now)
                    end
                end
            end
            t.busy = busy
            if t.aging and not t.asleep then
                t.aging -= dt
                if t.aging <= 0 then
                    age_up(t)
                end
            end
            if t.restyle and now >= t.restyle_at and land.waiting() < 20 then
                t.restyle_at = now + 0.2
                restyle_next(t)
            end
            for _, b in t.builds do
                if b.kind == "center" and not b.done then
                    -- the first building goes up by itself, with everybody helping
                    b.prog = math.min(1, b.prog + dt / B.center.work)
                    raise(b)
                    if b.prog >= 1 then
                        finish(t, b)
                        sound.at("bell", middle_of(b), 0.3)
                        T.settled(t)
                    end
                elseif b.queue[1] then
                    b.left -= dt
                    if b.left <= 0 then
                        local kind = table.remove(b.queue, 1)
                        local old = b.swap and t.by_id[b.swap]
                        b.swap = nil
                        if old then
                            dismiss(t, old)
                        end
                        local u = add_unit(t, kind, door_of(b))
                        if b.queue[1] then
                            b.left = U[b.queue[1]].time
                        end
                        sound.at("door_creak", middle_of(b), 0.2)
                        game.track("hired_" .. kind, hand(t))
                        local r = b.rally
                        if r then
                            T.order(t, u, if r.node and kind == "villager" and not r.node.gone then { type = "gather", res = r.node.res, node = r.node } else { type = "move", pos = r.pos })
                        else
                            T.order(t, u, { type = "move", pos = T.spread(door_of(b, 4), u.n % 12 + 1) })
                        end
                        t.dirty = true
                    end
                end
            end
        end
    end
end)

-- Hire or train. Returns why not, or nil.
function T.train(t, b, kind)
    if not b.done then
        return "It is not built yet"
    elseif #b.queue >= 5 then
        return "Five are waiting already"
    elseif U[kind].soldier then
        if T.soldiers(t) >= MOST_SOLDIERS then
            return "A town can keep " .. MOST_SOLDIERS .. " soldiers"
        elseif t.age < U[kind].age then
            return U[kind].name .. ": opens in the " .. AGES[U[kind].age].name .. " age"
        elseif T.heads(t, U[kind].line) >= T.army(t, U[kind].line) then
            return "Every bed is taken: upgrade it, or build another " .. string.lower(B[b.kind].name)
        end
    elseif T.heads(t, kind) >= T.homes(t) then
        return if T.homes(t) >= MOST then "The town is full" else "No room: build a house"
    end
    local why = lacks(t, U[kind].cost)
    if why then
        return why
    end
    pay(t, U[kind].cost)
    table.insert(b.queue, kind)
    if #b.queue == 1 then
        b.left = U[kind].time
    end
    return nil
end

-- Someone was lost (from townsman.luau).
function T.lost(id)
    for _, t in towns do
        local u = t.by_id[id]
        if u then
            t.by_id[id] = nil
            table.remove(t.units, table.find(t.units, u))
            t.dirty = true
            return t, u
        end
    end
    return nil
end

kit.on("death", function(id)
    local t, u = T.lost(id)
    if t then
        local e = game.entity(id)
        if e and not (T.fallen and T.fallen(t, u, e)) then -- (raid.luau: some rise again)
            require("flair").effect("poof", e.pos)
        end
        if t.raid and t.raid.lost then
            t.raid.lost += 1
        end
        T.tell(t, "You lost a " .. string.lower(u.def.name))
    end
end)

---------------------------------------------------------------- towers, gates, raiders at the walls

game.every(0.4, function()
    local now = game.time()
    for _, t in towns do
        for _, b in table.clone(t.builds) do
            if b.kind == "tower" and b.done and now >= (b.next or 0) then
                local m = middle_of(b)
                local from = { x = m.x, y = b.y + 8.2, z = m.z }
                local best, target
                for _, f in foes do
                    local d = kit.dist(f.pos, m)
                    if d < 19 + 3 * b.level and (not best or d < best) then
                        best, target = d, f
                    end
                end
                if target and game.entity(target.id) then
                    b.next = now + 1.2
                    game.shoot({ from = { x = from.x, y = from.y + 0.6, z = from.z }, dir = { x = target.pos.x - from.x, y = target.pos.y + 0.6 - from.y, z = target.pos.z - from.z }, speed = 32, gravity = 2, damage = 0, model = "p_arrow", sound = "" })
                    sound.at("bow_shot", from, 0.25)
                    game.after(best / 32, function()
                        if game.entity(target.id) then
                            danger.smite(target.id, 6 + 4 * b.level)
                        end
                    end)
                end
            elseif b.kind == "gate" and b.done then
                local m = middle_of(b)
                local danger = false
                for _, f in foes do
                    danger = danger or kit.dist(f.pos, m) < 10
                end
                if danger and not b.shut then
                    -- not on somebody's head
                    for _, u in t.units do
                        local e = game.entity(u.id)
                        if e and kit.dist(e.pos, m) < 2.5 then
                            danger = false
                        end
                    end
                    for _, q in kit.players() do
                        danger = danger and kit.dist(q.pos, m) > 2.5
                    end
                end
                bars(b, danger)
            end
        end
    end
end)

-- Roman concrete for the wall, gate, tower or road at a place, from someone who has `have` blocks of it.
-- Returns how many it takes and what to say, or nil and why not.
function T.firm(x, z, have)
    local b = T.building_at(x, z)
    if not b then
        local n = roads.pour(math.floor(x), math.floor(z))
        return if n > 0 then 1 else nil, if n > 0 then "Concrete: people run on this road." else "This road is all concrete already."
    end
    local name = string.lower(B[b.kind].name)
    if b.kind ~= "wall" and b.kind ~= "gate" and b.kind ~= "tower" then
        return nil, "Concrete is for walls, gates, towers and roads."
    elseif b.firm then
        return nil, "This " .. name .. " has its concrete already."
    elseif not b.done then
        return nil, "Wait until it is built."
    end
    local need = if b.kind == "wall" then math.ceil(b.len / 2) else 4
    if have < need then
        return nil, "This " .. name .. " takes " .. need .. " concrete."
    end
    local share = b.hp / b.max
    b.firm = true
    b.max = amount(b, "hp")
    b.hp = b.max * share
    b.t.dirty = true
    return need, "Reinforced: this " .. name .. " holds half as much again."
end

-- Marble in and around a town makes it fair: up to a quarter faster work, with a hundred blocks.
local FAIR = { far = 45, most = 0.25, each = 0.0025 }
game.every(5, function()
    local sum = {}
    for thing, worth in land.fair do
        for _, t in towns do
            local hall = t.builds[1]
            if hall and (hall.x + 5.5 - thing.x) ^ 2 + (hall.z + 5.5 - thing.z) ^ 2 < FAIR.far ^ 2 then
                sum[t] = (sum[t] or 0) + worth
            end
        end
    end
    for _, t in towns do
        t.fair = math.min(FAIR.most, (sum[t] or 0) * FAIR.each)
    end
end)

-- Raiders break a building down.
function T.hurt(b, n, pos)
    local t = b.t
    b.hp -= n * (1 - 0.2 * T.rank("walls"))
    b.hit = game.time()
    sound.at("dig", pos, 0.25, "rock")
    game.effect("earth_hit", { x = pos.x, y = pos.y + 1, z = pos.z })
    T.alarm(t, "Raiders are breaking your " .. string.lower(B[b.kind].name) .. "!")
    if b.hp <= 0 then
        if b.kind == "center" then
            b.hp = 1 -- it holds, whatever happens
        else
            require("flair").effect("explosion", middle_of(b))
            sound.at("rock_break", middle_of(b), 0.35)
            T.tell(t, "Your " .. string.lower(B[b.kind].name) .. " fell")
            wreck(t, b)
        end
    end
end

-- The dead at a building: they wreck what is in it, but it stays standing (T.overrun). False: nothing is left to break.
function T.gnaw(b, n, pos)
    if b.gone or b.hp <= b.max * 0.2 then
        return false
    end
    b.hp = math.max(b.max * 0.2, b.hp - n * (1 - 0.2 * T.rank("walls")))
    b.hit = game.time()
    sound.at("dig", pos, 0.25, "planks")
    game.effect("dust", { x = pos.x, y = pos.y + 1, z = pos.z }, { x = 0, y = 1, z = 0 }, "planks")
    b.t.dirty = true
    if T.overrun(b) and not b.told_overrun then
        b.told_overrun = true
        if not b.len then -- (a wall this worn has its lamps out: a gap in the ring, see below T.exposed)
            T.tell(b.t, "The dead have overrun your " .. string.lower(B[b.kind].name) .. ": no work there until it is mended")
        end
    elseif not T.overrun(b) then
        b.told_overrun = nil
        T.alarm(b.t, "The dead are at your " .. string.lower(B[b.kind].name) .. (if b.len then "!" else ", outside the walls!"))
    end
    return true
end

function T.alarm(t, text)
    local now = game.time()
    if now > (t.alarmed or 0) then
        t.alarmed = now + 12
        T.tell(t, text)
        for _, p in host.inside() do
            sound.to(p, "bell", 0.25)
        end
    end
end

---------------------------------------------------------------- founding

local function name_of(founder, slot)
    return if slot == 1 then founder else founder .. "|" .. slot
end

local function new_town(founder, slot, p)
    local name = name_of(founder, slot)
    local stock = { food = 200, wood = 200, stone = 100, gold = 60, coal = 40 }
    for _, k in KINDS do
        stock[k] = stock[k] or 0
    end
    local t = { p = p, name = name, founder = founder, slot = slot, stock = stock, age = 1, log = {}, got = {}, builds = {}, units = {}, by_id = {}, felled = {}, fell_order = {}, extra = {}, dirty = true }
    towns[name] = t
    return t
end

-- Right click with the Town center in the hand. Returns why not, or nil.
function T.found(p, pos)
    local slot, founder, here = 1, kit.name(p), lands.of(pos.x, pos.z)
    for _, t in T.own(p) do
        if T.land(t) == here or #T.own(p) >= MOST_TOWNS then
            return "You have a town in this land already: found the next one in another"
        end
    end
    while towns[name_of(founder, slot)] do
        slot += 1
    end
    local at, no = room_for("center", pos.x, pos.z)
    if not at then
        return no
    end
    local t = new_town(founder, slot, p)
    clear_rocks(t, at)
    local e = game.entity(p)
    local b = new_build(t, "center", at.x, at.y, at.z, turn_to({ x = at.x + 5.5, z = at.z + 5.5 }, e.pos))
    site(b)
    -- nobody is left standing in a wall
    if e.pos.x > at.x - 1 and e.pos.x < at.x + 12 and e.pos.z > at.z - 1 and e.pos.z < at.z + 12 then
        local d = door_of(b, 3)
        game.move(p, { x = d.x, y = d.y + 0.1, z = d.z })
    end
    for k = -1, 1 do
        local d, f = door_of(b, 2.5), FRONT[b.turn]
        local x, z = d.x + f[2] * k * 2, d.z + f[1] * k * 2
        add_unit(t, "villager", { x = x, y = nodes.ground(x, z) or d.y, z = z })
    end
    return nil
end

-- The town center stands: make sure there is something to gather close by.
function T.settled(t)
    local m = middle_of(t.builds[1])
    for i, want in { { "food", 14 }, { "stone", 17 }, { "gold", 20 }, { "food", 22 } } do
        local x, z = nodes.place_near(m.x, m.z, want[2], i)
        if x and nodes.put(want[1], x, z) then
            table.insert(t.extra, { table.find(KINDS, want[1]), x, z })
        end
    end
    t.dirty = true
    host.founded(hand(t))
end

---------------------------------------------------------------- what the player carries, and the stores

T.WORTH = {
    log = { "wood", 5 }, planks = { "wood", 1 }, stone = { "stone", 5 }, gold = { "gold", 10 }, gold_bar = { "gold", 50 }, berries = { "food", 4 }, wheat = { "food", 4 }, bread = { "bread", 3 }, porridge = { "food", 8 }, flatbread = { "flour", 4 }, pie = { "bread", 5 },
    raw_meat = { "food", 8 }, cooked_meat = { "food", 12 }, coal = { "coal", 5 }, raw_iron = { "iron", 1 }, ingot = { "iron", 1 }, starstone = { "starstone", 1 },
    jam = { "jam", 1 }, coffee = { "coffee", 1 }, tea = { "tea", 1 }, dates = { "dates", 1 }, smoked_fish = { "fish", 1 }, fireworks = { "fireworks", 1 },
}
-- What the market gives a player for the town's goods, by the column it stands in: { age it opens in, item, how many, price }.
-- The further the town, the more each thing is worth. What a thing can be made into counts for WORTH too (raw meat is cooked).
T.SHELVES = { "food", "wood", "rock", "treat" }
T.TRADES = {
    food = {
        { 1, "porridge", 2, { food = 20 } }, { 1, "wheat", 4, { food = 20 } }, { 1, "raw_meat", 2, { food = 25 } }, { 1, "berries", 4, { food = 20 } }, { 1, "seeds", 4, { food = 10 } },
        { 2, "flatbread", 2, { flour = 10 } }, { 2, "cooked_meat", 2, { food = 35 } }, { 3, "bread", 4, { bread = 12 } }, { 4, "pie", 2, { bread = 12, flour = 8 } },
    },
    wood = { { 1, "log", 8, { wood = 40 } }, { 1, "arrow", 12, { wood = 20, stone = 5 } }, { 2, "planks", 24, { planks = 12 } } },
    rock = {
        { 1, "stone", 8, { stone = 40 } }, { 2, "brick", 12, { stone = 30, wood = 10 } }, { 2, "gold", 4, { gold = 40 } }, { 3, "coal", 8, { coal = 40 } },
        { 3, "glass", 12, { stone = 20, coal = 10 } }, { 3, "raw_iron", 4, { iron = 16 } }, { 4, "ingot", 4, { iron = 16, coal = 10 } },
    },
    treat = {
        { 4, "tonic", 2, { bread = 15, coal = 20 } },
        { 1, "jam", 20, { jam = 20 } }, { 1, "coffee", 20, { coffee = 20 } }, { 1, "tea", 20, { tea = 20 } }, { 1, "dates", 20, { dates = 20 } }, { 1, "smoked_fish", 20, { fish = 20 } }, { 1, "fireworks", 20, { fireworks = 20 } },
    },
}

-- Everything of use a player carries goes into the stores, as far as it fits.
function T.deposit(t, p)
    local got, over = {}, false
    for id, w in T.WORTH do
        local have = host.count(p, id)
        local n = math.min(have, T.room(t, w[1]) // w[2])
        over = over or n < have
        if n > 0 and host.take(p, id, n) then
            got[w[1]] = (got[w[1]] or 0) + n * w[2]
            t.stock[w[1]] += n * w[2]
        end
    end
    t.dirty = true
    return if next(got) then "Stored " .. cost_text(got) elseif over then "The warehouses are full" else "You carry nothing the town can use"
end

-- Why a trade can't be made now (nil: it can).
function T.no_trade(t, o)
    return if t.age < o[1] then "Opens in the " .. AGES[o[1]].name .. " age" else lacks(t, o[4])
end
function T.trade(t, o, p)
    local why = T.no_trade(t, o)
    if why then
        return why
    end
    pay(t, o[4])
    host.give(p, o[2], o[3])
    game.track("town_took", p)
    return nil
end

-- Planks back into wood, in the stores: as many as n, as the town has and as there is room for. Returns what to tell, and if it worked.
T.UNSAW = { saw10 = 10, saw50 = 50, saw_all = math.huge } -- the market's buttons for it
function T.unsaw(t, n)
    n = math.floor(math.min(n, t.stock.planks, T.room(t, "wood") / T.BACK))
    if n < 1 then
        return if t.stock.planks < 1 then "The town has no planks" else "The warehouses are full of wood", false
    end
    t.stock.planks -= n
    t.stock.wood += n * T.BACK
    t.dirty = true
    return n .. " planks are " .. n * T.BACK .. " wood again", true
end

-- A player did a round of work in a building by hand (tasks.luau): n goods come in at once, and
-- whoever works there is spurred on for a while. Returns how many came in.
function T.lend(t, b, n)
    local def = B[b.kind]
    n = math.floor(math.min(n, T.room(t, def.makes), b.ore or math.huge))
    if b.ore then
        b.ore -= n
    end
    t.stock[def.makes] += n
    table.insert(t.log, { game.time(), def.makes, n })
    b.spur = game.time() + SPUR.seconds
    t.dirty = true
    return n
end

---------------------------------------------------------------- saving

local num = bag.num
local JOBS = { "food", "wood", "stone", "gold", "hold" } -- (who has a post finds it again by themselves)

local function save_list(set, key, list, per, most)
    for i = 1, most do
        local part = {}
        for k = (i - 1) * per + 1, math.min(#list, i * per) do
            table.insert(part, list[k])
        end
        set(key .. i, if #part > 0 then table.concat(part) else nil)
    end
end

-- Everything about a town as texts: set(key, text).
local function write(t, set)
    local s = table.clone(t.stock)
    for _, b in t.builds do
        for _, kind in b.queue do -- who was hired but has not come: the price is given back
            for k, n in U[kind].cost do
                s[k] += n
            end
        end
    end
    local text = {}
    for i, k in KINDS do
        if i == 5 then
            table.insert(text, t.nights or 0)
        end
        table.insert(text, math.floor(s[k]))
    end
    set("town", table.concat(text, ","))
    set("ta", t.age .. "," .. math.ceil(t.aging or 0))
    set("ts", nil) -- (until 0.24)
    local list = {}
    for _, b in t.builds do
        table.insert(list, num(b.want or b.army or 0, 1) .. num((if b.way == 2 then 4 elseif b.way_to == 2 then 5 else b.level) + (if b.firm then 8 else 0), 1) .. num(b.ore or 0, 2) .. num(if b.grow then 1 + math.floor(60 * b.grow) else 0, 1))
    end
    save_list(set, "tv", list, 60, 11)
    list = {}
    for _, b in t.builds do
        table.insert(list, num(NUMBER[b.kind], 1) .. num(b.x + 100000, 3) .. num(b.z + 100000, 3) .. num(b.y + 64, 2) .. num(b.turn, 1) .. num(b.len or 0, 1) .. num(math.ceil(60 * math.max(0, b.hp) / b.max), 1) .. num(math.floor(60 * b.prog), 1))
    end
    save_list(set, "tb", list, 23, 28)
    roads.write(t, set)
    T.trains.write(t, set)
    list = {}
    for _, u in t.units do
        local e = game.entity(u.id)
        if e then
            local j = u.job.type == "build" and u.before or u.job
            local job = if j.type == "gather" then table.find(JOBS, j.res) elseif u.hold then 5 else 0
            table.insert(list, num(table.find(ROLES, u.kind), 1) .. num(math.floor(e.pos.x) + 100000, 3) .. num(math.floor(e.pos.z) + 100000, 3) .. num(job or 0, 1))
        end
    end
    save_list(set, "tu", list, 30, 4)
    list = {}
    for k = math.max(1, #t.fell_order - 179), #t.fell_order do
        local f = t.felled[t.fell_order[k]]
        table.insert(list, num(f[1] + 100000, 3) .. num(f[2] + 100000, 3) .. num(f[3] + 64, 2) .. num(math.min(63, f[4]), 1) .. num(f[5], 1))
    end
    save_list(set, "tf", list, 30, 6)
    list = {}
    for _, x in t.extra do
        table.insert(list, num(x[1], 1) .. num(x[2] + 100000, 3) .. num(x[3] + 100000, 3))
    end
    save_list(set, "tx", list, 30, 1)
end

-- The first town of a founder is saved as it always was, the others with their number in front.
local function key_of(slot, key)
    return if slot == 1 then key else "c" .. slot .. "_" .. key
end

-- A town belongs to the world: its copy there (game.world_data) is the one that counts, and brings it
-- back whoever comes first. Under what: saves.town_key.
local place_of = saves.town_key

-- also(key, text), if given, gets every text too.
local function write_world(t, also)
    local data = {}
    write(t, function(key, text)
        data[key] = text
        if also then
            also(key, text)
        end
    end)
    game.set_world_data(place_of(host.world(), t.name), { founder = t.founder, slot = t.slot, data = data })
    t.dirty, t.saved = false, game.time()
end

local function due(t)
    return not t.loading and (t.dirty or game.time() >= (t.saved or 0) + 20)
end

-- The towns whose founder is away, one at a time.
function T.save_others()
    for _, t in towns do
        if not t.p and due(t) then
            write_world(t)
            return
        end
    end
end

-- The towns of a player. They keep a copy of their own, as before 0.44 (towns from then have only that).
function T.save(p)
    for _, t in T.own(p) do
        if t.p == p and due(t) then
            -- (what the town became while its founder was away, or before there were achievements)
            trees.reach(p, "builder", "age", t.age)
            trees.reach(p, "builder", "line", if t.lines and #t.lines > 0 then 1 else 0)
            for _, b in t.builds do
                if b.done and B[b.kind].wonder then
                    trees.reach(p, "builder", "wonder", 1)
                end
            end
            write_world(t, function(key, text)
                saves.set_data(p, key_of(t.slot, key), text)
            end)
        end
    end
end

-- When the towns of a world that is closed now were shut, for as long as the game runs: [place_of] = time.
local shut = {}

local function read_list(get, key, per, most)
    local out = {}
    for i = 1, most do
        local text = get(key .. i)
        for at = 1, #(text or "") - per + 1, per do
            table.insert(out, string.sub(text, at, at + per - 1))
        end
    end
    return out
end

-- Before land.restore: the buildings and felled trees are queued first, so
-- that what the player changed afterwards goes on top.
-- p: whose coming brings it; they wake it too. A big town takes longer than one tick may: the first
-- buildings come at once, the rest in `t.steps` (T.build_on).
local function restore(founder, slot, p, get, away)
    local text, old = get("town"), towns[name_of(founder, slot)]
    if not text then
        return
    elseif old and (old.steps or old.loading ~= p) then
        return if old.loading == p then old else nil -- (cut short after it began: goes on)
    end
    local read = bag.read
    local here -- the founder, who may have come before their town did
    for _, q in host.inside() do
        here = if kit.name(q) == founder then q else here
    end
    local t = new_town(founder, slot, here)
    t.loading, t.get, t.away = p, get, away
    local n = {}
    for d in string.gmatch(text, "%d+") do
        table.insert(n, tonumber(d))
    end
    t.stock = { food = n[1] or 0, wood = n[2] or 0, stone = n[3] or 0, gold = n[4] or 0, coal = n[6] or 0 }
    for i = 6, #KINDS do
        t.stock[KINDS[i]] = n[i + 1] or 0
    end
    t.nights = n[5] or 0
    local age, aging = string.match(get("ta") or "", "^(%d+),(%d+)$") -- (first: buildings look like their age)
    t.age = tonumber(age) or 1
    t.aging = if tonumber(aging or 0) > 0 then tonumber(aging) else nil
    local more = read_list(get, "tv", 5, 11)
    local all = {}
    -- fn(item, i) for a list, so many in one step. Cut short, a step goes on where it was.
    local function by(many, list, fn)
        for from = 1, #list, many do
            local i = from
            table.insert(all, function()
                while i <= math.min(#list, from + many - 1) do
                    i += 1
                    fn(list[i - 1], i - 1)
                end
            end)
        end
    end
    local function building(q, i)
        local kind = NUMBERED[read(q, 1, 1)]
        local len = read(q, 11, 1)
        local b = new_build(t, kind, read(q, 2, 3) - 100000, read(q, 8, 2) - 64, read(q, 5, 3) - 100000, read(q, 10, 1), if len > 0 then len else nil)
        b.hp = math.max(1, b.max * read(q, 12, 1) / 60)
        b.prog = read(q, 13, 1) / 60
        local v = more[i]
        if v then
            b.firm = read(v, 2, 1) >= 8 or nil
            local l = math.max(1, read(v, 2, 1) % 8) -- 4: level 3 with masters; 5: on the way to that
            b.level = if l == 4 then 3 elseif l == 5 then 2 else l
            b.way, b.way_to = if l == 4 then 2 else nil, if l == 5 then 2 else nil
            b.to = if B[kind].tiers and b.level < 3 then b.level + 1 else nil
            b.max = amount(b, "hp")
            b.hp = math.max(1, b.max * read(q, 12, 1) / 60)
            b.want = b.want and math.min(amount(b, "staff"), read(v, 1, 1))
            b.army = b.army and math.min(amount(b, "army"), read(v, 1, 1))
            b.ore = if B[kind].on then read(v, 3, 2) else nil
            b.grow = if read(v, 5, 1) > 0 then (read(v, 5, 1) - 1) / 60 else nil
        end
        if not b.len then
            site(b)
        elseif kind == "gate" then
            for k = 0, 4 do
                for d = -1, 1 do
                    if d == 0 or (k > 0 and k < 4) then
                        local x, z = b.x + (if b.turn == 0 then k else d), b.z + (if b.turn == 0 then d else k)
                        land.box({ x = x, y = b.y, z = z }, { x = x + 1, y = b.y + 5, z = z + 1 }, nil)
                    end
                end
            end
        end
        if b.prog >= 1 then
            finish(t, b)
        else
            raise(b)
        end
    end
    by(8, read_list(get, "tb", 13, 28), building)
    by(12, read_list(get, "tf", 10, 6), function(q)
        local x, z, y, h, wide = read(q, 1, 3) - 100000, read(q, 4, 3) - 100000, read(q, 7, 2) - 64, read(q, 9, 1), read(q, 10, 1)
        t.felled[x .. "," .. z] = { x, z, y, h, wide }
        table.insert(t.fell_order, x .. "," .. z)
        nodes.clear_tree(x, y, z, y + h, wide)
    end)
    by(4, roads.pieces(get), function(q)
        roads.read(t, q)
    end)
    if not age then -- a town from before the ages: as far as what it has
        table.insert(all, function()
            for _, b in t.builds do
                t.age = math.max(t.age, B[b.kind].age or 1)
            end
            restyle(t)
        end)
    end
    table.insert(all, function()
        T.trains.read(t, get)
    end)
    t.steps = all
    return t
end

-- The next steps of a town that comes back, as many as fit in this tick. False: it is all there.
function T.build_on(t)
    while t.steps[1] do
        t.steps[1]()
        table.remove(t.steps, 1)
        if game.time_left() < 25 then
            break
        end
    end
    return #t.steps > 0
end

-- Someone comes into the world, and with them every town that is not there yet: whoever came first may
-- leave before all are. A town is a lot of work: they are lined up here, and T.enter_next brings one at a time.
local coming = {} -- player -> functions
function T.enter(p)
    local list = {}
    coming[p] = list
    local there = {}
    for _, place in game.world_data_keys(place_of(host.world(), "")) do
        there[place] = true
        table.insert(list, function()
            local w = game.world_data(place)
            return restore(w.founder, w.slot, p, function(key)
                return w.data[key]
            end, if shut[place] then game.time() - shut[place] else 0)
        end)
    end
    for _, t in T.own(p) do
        t.p, t.dirty = p, true
        for _, u in t.units do
            game.set_prop(u.id, "owner", p)
        end
    end
    local name = kit.name(p)
    for slot = 1, MOST_TOWNS do
        -- a town from before 0.44
        if not there[place_of(host.world(), name_of(name, slot))] and saves.data(p, key_of(slot, "town")) then
            table.insert(list, function()
                return restore(name, slot, p, function(key)
                    return saves.data(p, key_of(slot, key))
                end, 0)
            end)
        end
    end
end

-- The next town of those lined up. True: there are more, for the next tick.
function T.enter_next(p)
    local list = coming[p]
    if not list then
        return false
    end
    if list.now then
        list.now = if T.build_on(list.now) then list.now else nil
    elseif list[1] then
        list.now = list[1]()
        table.remove(list, 1)
    end
    if not list.now and not list[1] then
        coming[p] = nil
        return false
    end
    return true
end

-- After land.restore: the people, and what they were doing. It may start again from the top.
local function wake(t, breathe)
    for _, u in t.units do
        if game.entity(u.id) then
            game.remove(u.id)
        end
    end
    table.clear(t.units)
    table.clear(t.by_id)
    table.clear(t.extra)
    local read, get = bag.read, t.get
    for _, q in read_list(get, "tx", 7, 1) do
        local x = { read(q, 1, 1), read(q, 2, 3) - 100000, read(q, 5, 3) - 100000 }
        table.insert(t.extra, x)
        nodes.put(KINDS[x[1]], x[2], x[3])
    end
    for _, q in read_list(get, "tu", 8, 4) do
        local x, z, job = read(q, 2, 3) - 99999.5, read(q, 5, 3) - 99999.5, JOBS[read(q, 8, 1)]
        local y = nodes.ground(x, z)
        if not y or not combat.room({ x = x, y = y, z = z }) then
            local d = door_of(t.builds[1], 3)
            x, y, z = d.x, d.y, d.z
        end
        local u = add_unit(t, ROLES[read(q, 1, 1)], { x = x, y = y, z = z })
        u.post = { x = x, y = y, z = z }
        if job == "hold" then
            u.hold = true
        elseif job then
            T.order(t, u, { type = "gather", res = job, at = { x = x, y = y, z = z } })
        end
        if breathe then
            breathe()
        end
    end
    T.look_light(t, breathe)
    t.told_light = true
    t.loading, t.get = nil, nil
    shut[place_of(host.world(), t.name)] = nil
    local got, raids = T.while_away(t, t.away)
    local news = {}
    if next(got) then
        table.insert(news, "While you were away your people brought in " .. cost_text(got))
    end
    for _, r in raids do
        table.insert(news, T.raid_news(r))
    end
    t.news = if #news > 0 then table.concat(news, ". ") else nil
end

function T.wake(p, breathe)
    local wait = 0
    for _, t in table.clone(towns) do
        if t.loading == p and towns[t.name] == t then
            wake(t, breathe)
        end
        if t.news then
            local news = T.title(t) .. ". " .. t.news
            t.news = nil
            wait += 9
            game.after(wait - 5, function()
                if game.entity(p) then
                    kit.message(p, news, 8 + #news // 30)
                end
            end)
        end
    end
end

local function drop(t)
    roads.clear(t)
    T.trains.drop(t)
    for _, u in t.units do
        if game.entity(u.id) then
            game.remove(u.id)
        end
    end
    for _, b in t.builds do
        claim(b, false)
        for _, id in { b.table_id or 0, b.flag or 0 } do
            if id ~= 0 and game.entity(id) then
                game.remove(id)
            end
        end
    end
    towns[t.name] = nil
end

-- Someone goes. The towns go on as long as anybody is in the world; the last one out shuts
-- them, until someone opens the world again.
function T.leave(p)
    coming[p] = nil
    local heir
    for _, q in host.inside() do
        heir = if q ~= p then q else heir
    end
    for _, t in table.clone(towns) do
        if heir then
            if t.p == p then
                t.p = nil
                for _, u in t.units do
                    game.set_prop(u.id, "owner", heir)
                end
            end
            if t.loading == p then
                t.loading = heir
                local function go_on()
                    if t.loading ~= heir or towns[t.name] ~= t then
                        return
                    elseif T.build_on(t) then
                        game.after(0.05, go_on)
                    else
                        land.after_edits(function()
                            if t.loading == heir then
                                wake(t)
                            end
                        end)
                    end
                end
                go_on()
            end
        else
            if not t.loading then -- (left before it was all there: it stays as it was)
                write_world(t)
                shut[place_of(host.world(), t.name)] = game.time()
            end
            drop(t)
        end
    end
end

return T
