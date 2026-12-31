-- Loamhold's data: items, blocks, tools, armour, recipes.
-- world: none

local M = {}

-- Every item, in the order saves number them: only ever add at the end.
M.ORDER = {
    "dirt", "stone", "sand", "log", "leaves", "planks", "glass", "brick", "stone_brick", "wool", "snow",
    "workbench", "kiln", "chest", "door", "bed", "lantern", "slab", "stairs", "keg", "heartstone",
    "stick", "coal", "raw_iron", "ingot", "glowshard", "starstone", "hide", "feather", "gloom", "bone", "arrow",
    "seeds", "wheat", "berries", "raw_meat", "cooked_meat", "bread", "tonic", "bow", "hoe",
    "wood_pick", "stone_pick", "iron_pick", "star_pick", "wood_axe", "stone_axe", "iron_axe", "star_axe",
    "wood_shovel", "stone_shovel", "iron_shovel", "star_shovel", "wood_sword", "stone_sword", "iron_sword", "star_sword",
    "hide_helmet", "hide_plate", "hide_legs", "hide_boots", "iron_helmet", "iron_plate", "iron_legs", "iron_boots",
    "star_helmet", "star_plate", "star_legs", "star_boots",
    "oathcleaver", "dawnhammer", "farwind", "wood_knives", "vesper", "wood_mace", "wood_wand", "hollow_lantern", "stillwater", "elderbough", "duskfangs", "gravetide", "emberheart",
    "town_center", "gold",
    "harrow_crown", "bramble_mantle", "crag_greaves", "dune_treads", "rimefang", "loamsong",
    "maul", "breach_charge",
    "jam", "coffee", "tea", "dates", "smoked_fish",
    "porridge", "flatbread", "pie",
    "stone_mace", "iron_mace", "glow_mace", "star_mace", "heart_mace", "loam_core",
    "house_map",
    "raw_copper", "copper", "steel", "carbon", "crystal", "cloth", "flax", "amber", "obsidian", "tar", "ice_crystal",
    "forge", "loom", "thatch", "amber_lamp", "obsidian_brick", "tar_planks", "ice_brick",
    "copper_pick", "copper_axe", "copper_shovel",
    "linen_helmet", "linen_plate", "linen_legs", "linen_boots", "weave_helmet", "weave_plate", "weave_legs", "weave_boots",
    "bonehide_helmet", "bonehide_plate", "bonehide_legs", "bonehide_boots",
    "cinnabar", "red_planks", "palm_fan", "fireworks",
    "detector", "field_map",
    "sulfur", "tea_leaves", "tea_seeds", "rock_tea", "fire_cloth",
    "grapple", "belt_lantern", "parachute", "silver_necklace", "sand_veil", "smoke_pot", "fire_scarf",
    "marble", "marble_statue", "concrete", "olives", "olive_sapling", "olive_oil", "oil_lamp",
    "gold_bar",
    "rope", "vervain", "vervain_seeds", "healing_draught",
    "silver", "qompi", "nuts",
    "salt", "papyrus", "papyrus_map", "sugar_cane",
    "stone_wand", "iron_wand", "glow_wand", "star_wand", "heart_wand",
    "o_roman", "o_celtic", "o_inca", "o_egyptian", "o_norse", "o_chinese",
    "peat", "hearth", "sailcloth", "boat", "barley", "beer",
    "stone_knives", "iron_knives", "glow_knives", "star_knives", "heart_knives",
}

local I = {}
M.I = I
local function item(id, label, tip, more)
    local t = more or {}
    t.label, t.tip, t.max = label, tip, t.max or 64
    I[id] = t
end

item("dirt", "Dirt")
item("stone", "Stone")
item("sand", "Sand", "Falls when nothing holds it. Melts into glass in a kiln")
item("log", "Log", "Four planks. Burns in a kiln, or becomes coal")
item("leaves", "Leaves")
item("planks", "Planks")
item("glass", "Glass")
item("brick", "Brick")
item("stone_brick", "Cut stone")
item("wool", "Wool")
item("snow", "Snow")
item("workbench", "Workbench", "Right click it to make things from wood and stone")
item("kiln", "Kiln", "Right click it to smelt and cook")
item("chest", "Chest", "Right click it to store things")
item("door", "Door", "Right click to open and close", { max = 16 })
item("bed", "Bed", "Right click it at night to sleep; it becomes your home", { max = 1 })
item("lantern", "Lantern", "Keeps creatures of the night away")
item("slab", "Plank slab", "Half a block: no need to jump")
item("stairs", "Plank stairs")
item("house_map", "House map", "Put it up in a house. Right click it: everyone can draw on it what\nthey found, and see what the others did", { max = 1 })
item("keg", "Blast keg", "Packed with sulfur. Right click it to light it, then run", { max = 16 })
item("heartstone", "Heartstone", "Wakes the Warden. Be ready", { max = 1 })
-- What each land has of its own, and what it becomes: a few things that every recipe can use.
item("raw_copper", "Raw copper", "Smelt it in a kiln")
item("copper", "Copper bar", "The first metal: tools, and a forge")
item("steel", "Steel bar", "Iron hardened with carbon. For the best tools and armour")
item("carbon", "Carbon", "Hardens iron into steel at a forge.\nFrom tar or amber in a kiln, or from coal at a forge")
item("crystal", "Cut crystal", "Woven into the best cloth.\nFrom ice crystals, obsidian, cinnabar or glowshards in a kiln")
item("cloth", "Cloth", "Woven at a loom, from flax or wool. For cloth armour and beds")
item("flax", "Flax", "Grows on the plains. A loom makes cloth of it")
item("amber", "Amber", "From old stumps in the forest. Glows in a lamp, or becomes carbon in a kiln")
item("obsidian", "Obsidian", "Black glass from the mountains. Takes a stone pick.\nKegs don't break it. Becomes crystal in a kiln")
item("tar", "Tar", "From black pools in the desert. Darkens planks, or becomes carbon in a kiln")
item("ice_crystal", "Ice crystal", "From the snowfields. Bricks of ice, or crystal in a kiln")
item("cinnabar", "Cinnabar", "Red stone from the volcano. Paints planks, or becomes crystal in a kiln")
item("sulfur", "Sulfur", "Yellow crust from the volcano. Every explosive needs it:\nblast kegs, breach charges and fireworks")
item("tea_leaves", "Rock tea leaves", "From the bushes on the volcano's slopes. Roast them in a kiln for rock tea")
item("tea_seeds", "Tea seeds", "Plant them on tilled soil. The bush stays when you pick it")
item("rock_tea", "Rock tea", "Three minutes of a clear head and light feet: skills ready 15% sooner,\n10% faster, and stamina comes back twice as fast. Hold right click to drink", { food = 5, max = 16, brew = true })
item("fire_cloth", "Fire-washed cloth", "From the shrines of the volcano. Fire does not burn it: it only makes it clean")
item("forge", "Forge", "Right click it to work metal: tools, metal armour, the better weapons")
item("loom", "Loom", "Right click it to weave cloth, and to make cloth and leather armour")
-- The three goods of each land: one to mine, one to take from its people, one to farm.
-- They are for use, not for better gear.
item("marble", "Marble", "From the quarries of the plains, or a broken statue. Put up in a town\nit makes the place fair, and people work faster")
item("marble_statue", "Marble statue", "Makes a town as fair as twelve blocks of marble", { max = 16 })
item("concrete", "Roman concrete", "From the great buildings of the plains. Kegs don't break it.\nRight click a town's wall, gate or tower: half as strong again. A road: faster still")
item("olives", "Olives", "Pick them from the olive trees of the plains. Four press into oil.\nHold right click to eat", { food = 10 })
item("olive_sapling", "Olive sapling", "Plant it on grass or dirt with room above. It bears olives again and again")
item("olive_oil", "Olive oil", "Burns in lamps. Hold right click to pour it on your food:\nyou don't get hungry for 4 minutes", { food = 6, keeps = 240 })
item("oil_lamp", "Oil lamp", "Shines twice as far as a lantern, in the hand too.\nKeeps creatures of the night away over twice the distance")
item("rope", "Rope", "Hemp, twisted by the clans of the forest. Cut it from their tents and nets")
item("vervain", "Vervain", "The druids' herb. It heals: brew it with berries")
item("vervain_seeds", "Vervain seeds", "Plant them on tilled soil. Two or three herbs from each")
item("silver", "Silver", "From the veins of the mountains. Whatever comes from the void fears it.\nTakes a stone pick")
item("qompi", "Qompi", "The finest cloth there is, light as air. Cut it from the tents of the\nmountains, or from the bales beside them")
item("nuts", "Nuts", "Food for a long way: they never go bad, and you don't get hungry\nfor 3 minutes. Hold right click to eat, or plant them on tilled soil", { food = 14, keeps = 180 })
item("salt", "Salt", "From the dried-up lakes of the desert. Right click: the next\n4 things you eat fill you half as much again", { salts = 4 })
item("papyrus", "Papyrus", "Rolled up and tied by the scribes of the desert. Cut it from the\nblocks of rolls in temples and tents")
item("papyrus_map", "Papyrus map", "Right click it under the open sky: all land for half a kilometre\naround you is drawn on your map. Used up", { max = 16 })
item("sugar_cane", "Sugar cane", "Grows by the water, and quickly. Hold right click to eat. Put it\ninto the ground within 4 metres of water: cut only its top, and it grows again", { food = 9 })
item("peat", "Peat", "Cut from the bogs of the snowfields. Burns four times as long as coal\nin a kiln, and one piece makes twelve lanterns")
item("hearth", "Peat hearth", "A fire that never goes out. Rest by it: you heal, and leave it warm:\nfor 4 minutes stamina comes back half as fast again")
item("sailcloth", "Sailcloth", "Wool, woven tight for the ships of the snowfields. Cut it from their\nsails and tents, or from the bales beside them. For boats")
item("boat", "Boat", "Right click water: it carries you and a friend, faster than a horse with\nthe sail up (Shift). E: get out, and it is folded up again", { max = 1 })
item("barley", "Barley", "Stands the cold. Plant it on tilled soil, snow too. Three make bread,\nand a kiln brews beer of it")
item("beer", "Beer", "Warms from within. For 3 minutes stamina comes back twice as fast, and\nyou are a little quicker. Hold right click to drink", { food = 8, max = 16, brew = "beer" })
item("healing_draught", "Healing draught", "Vervain and berries. Hold right click to drink: heals you", { heals = 60, food = 0, max = 16 })
item("thatch", "Thatch", "Roofs of the plains")
item("amber_lamp", "Amber lamp", "A block of still light that never burns down. Keeps creatures of\nthe night away, and makes a town as fair as six blocks of marble")
item("obsidian_brick", "Obsidian brick", "Kegs don't break it")
item("tar_planks", "Tarred planks")
item("ice_brick", "Ice brick", "It never melts")
item("red_planks", "Red lacquered planks")
item("stick", "Stick")
item("coal", "Coal", "Smelts eight things in a kiln")
item("raw_iron", "Raw iron", "Smelt it in a kiln")
item("ingot", "Iron ingot")
item("glowshard", "Glowshard")
item("starstone", "Starstone", "The strongest tools and armour")
item("hide", "Hide")
item("feather", "Feather")
item("gloom", "Gloom dust")
item("bone", "Bone", "Wolves like these")
item("arrow", "Arrow", "For a bow")
item("seeds", "Seeds", "Plant them on tilled soil")
item("wheat", "Wheat", "Three make bread. Sheep, cows and pigs like it")
item("berries", "Berries", "Hold right click to eat", { food = 12 })
item("raw_meat", "Raw meat", "Better cooked in a kiln", { food = 10 })
item("cooked_meat", "Cooked meat", "Hold right click to eat", { food = 45 })
item("bread", "Bread", "Hold right click to eat", { food = 35 })
item("porridge", "Porridge", "From a town's market. Hold right click to eat", { food = 25 })
item("flatbread", "Flat bread", "From a village's market. Hold right click to eat", { food = 40 })
item("pie", "Harvest pie", "From a city's market: a whole meal. Hold right click to eat", { food = 90, heals = 30, max = 16 })
item("tonic", "Glow tonic", "Hold right click to drink: heals you", { heals = 80, food = 0, max = 16 })
item("bow", "Bow", "Hold left click to draw, let go to shoot", { max = 1, uses = 240, damage = 5 })
item("town_center", "Town center", "Right click on open ground to found a town, one in each kind of land.\nInside, press E at the map table to run it from above", { max = 1 })
item("gold", "Gold nugget", "What wandering merchants take for their goods.\nThe dead and the creatures of the void carry them")
item("gold_bar", "Gold", "Rare: from deep veins, most of them in the mountains, and from dungeons.\nBreaks into five nuggets by hand", { max = 16 })
item("jam", "Jam", "From the plains. In a town's warehouse: villagers carry more.\nHold right click to eat", { food = 15 })
item("coffee", "Coffee", "From the forest. In a town's warehouse: villagers work faster.\nHold right click to drink", { food = 5 })
item("tea", "Tea", "From the mountains. In a town's warehouse: villagers build faster.\nHold right click to drink", { food = 5 })
item("dates", "Dates", "From the desert. In a town's warehouse: soldiers hit harder.\nHold right click to eat", { food = 15 })
item("smoked_fish", "Smoked fish", "From the snow. In a town's warehouse: soldiers heal.\nHold right click to eat", { food = 25 })
item("hoe", "Hoe", "Left click on grass, dirt, ash or snow to till it", { max = 1, uses = 130, damage = 5 })

-- What a tool can dig is its tier; copper digs what stone does, but faster and for longer.
M.TIERS = { wood = 1, stone = 2, iron = 3, star = 4 }
local TIER_NAME = { wood = "Wooden", stone = "Stone", iron = "Iron", star = "Starstone", hide = "Hide" }
local USES = { 60, 132, 251, 1200 }
M.SPEED = { 2, 4, 6, 9 }
local HIT = { pick = { 10, 14, 18, 24 }, axe = { 14, 18, 24, 30 }, shovel = { 8, 10, 12, 15 }, sword = { 18, 24, 32, 46 } }
local DOES = { pick = "Mines stone and ores", axe = "Chops wood", shovel = "Digs dirt and sand", sword = "Hits for " }
for name, tier in M.TIERS do
    for _, tool in { "pick", "axe", "shovel", "sword" } do
        local does = DOES[tool] .. (if tool == "sword" then HIT.sword[tier] .. " damage" else "")
        item(name .. "_" .. tool, TIER_NAME[name] .. " " .. tool, does, { max = 1, uses = USES[tier], tool = tool, tier = tier, damage = HIT[tool][tier] })
    end
end
for _, t in { { "pick", 16 }, { "axe", 21 }, { "shovel", 11 } } do
    item("copper_" .. t[1], "Copper " .. t[1], DOES[t[1]] .. ". Faster than stone", { max = 1, uses = 190, tool = t[1], tier = 2, speed = 5, damage = t[2] })
end
-- Armour: which slot, and the share of a blow it takes. Three kinds, for three ways to fight, and
-- anyone may wear any of them, or mix them: each piece gives its share of what the whole set does.
-- cloth: skills are ready sooner. leather: more critical blows. metal: only defence, and foes are
-- drawn to who hurts them in it (`threat`, combat.luau).
M.KINDS = {
    cloth = { "Cloth", "Least defence" }, leather = { "Leather", "Medium defence" }, metal = { "Metal", "Most defence" },
}
M.PARTS = { "helmet", "plate", "legs", "boots" }
local SHARE = { helmet = 0.17, plate = 0.38, legs = 0.30, boots = 0.15 }
local SETS = {
    -- name = { kind, what it is called, share of a blow it takes, uses, what the whole set gives }
    linen = { "cloth", "Linen", 0.14, 90, { sooner = 0.1 } },
    weave = { "cloth", "Crystalweave", 0.24, 300, { sooner = 0.2 } },
    hide = { "leather", "Leather", 0.3, 90, { crit = 0.05 } },
    bonehide = { "leather", "Bonehide", 0.45, 300, { crit = 0.1 } },
    iron = { "metal", "Iron", 0.6, 240, { threat = 2 } },
    star = { "metal", "Starstone", 0.8, 600, { threat = 2 } },
}
M.SETS = SETS
local WORDS = { helmet = "helmet", plate = "chestplate", legs = "leggings", boots = "boots" }
local SOFT = { helmet = "hood", plate = "robe", legs = "trousers", boots = "shoes" }
local LEATHER = { helmet = "cap", plate = "jerkin", legs = "leggings", boots = "boots" }
local function percent(n)
    local v = math.round(n * 1000) / 10
    return (if v % 1 == 0 then string.format("%d", v) else tostring(v)) .. "%"
end
M.percent = percent
for name, set in SETS do
    local kind = M.KINDS[set[1]]
    for i, part in M.PARTS do
        local cut, gives = set[3] * SHARE[part], set[5]
        local tip = kind[1] .. " armour. " .. kind[2] .. "\nTurns away " .. percent(cut) .. " of every blow"
        local more = { max = 1, uses = set[4], part = i, cut = cut, kind = set[1], set = name }
        for what, n in gives do
            more[what] = n * SHARE[part]
        end
        if more.sooner then
            tip ..= "\nSkills are ready " .. percent(more.sooner) .. " sooner"
        elseif more.crit then
            tip ..= "\n" .. percent(more.crit) .. " more critical blows (maces, wands and knives)"
        else
            tip ..= "\nFoes you hurt come for you: " .. percent(more.threat) .. " more threat"
        end
        item(name .. "_" .. part, set[2] .. " " .. (if set[1] == "cloth" then SOFT elseif set[1] == "leather" then LEATHER else WORDS)[part], tip, more)
    end
end

-- Trophies: what the biome bosses leave behind.
item("harrow_crown", "Harrow Crown", "The laurels of the last legate, gone to rust.\nTurns away 15% of every blow", { max = 1, uses = 4000, part = 1, cut = 0.15 })
item("bramble_mantle", "Bramble Mantle", "Mother Bramblehart's living bark.\nTurns away 33% of every blow", { max = 1, uses = 4000, part = 2, cut = 0.33 })
item("crag_greaves", "Crag Greaves", "Stone from Cragmaw's knees.\nTurns away 26% of every blow", { max = 1, uses = 4000, part = 3, cut = 0.26 })
item("dune_treads", "Dune Treads", "The Sand Tyrant's shell, made into boots.\nTurns away 13% of every blow", { max = 1, uses = 4000, part = 4, cut = 0.13 })
item("rimefang", "Rimefang", "A tooth of Rimewarden's ice. Hits for 52 damage", { max = 1, uses = 4000, tool = "sword", tier = 4, damage = 52 })
item("palm_fan", "Palm-leaf Fan", "It puts out any fire: in your hand, you walk on lava unharmed.\nHits for 44 damage and blows back whoever stands before you", { max = 1, uses = 4000, tool = "sword", tier = 4, damage = 44 })
-- (no longer dropped: the Loam Heart leaves its core, for the last mace, wand or knives)
item("loamsong", "Loamsong", "Grown from the Loam Heart itself. Hits for 64 damage", { max = 1, uses = 6000, tool = "sword", tier = 4, damage = 64 })

item("loam_core", "Core of the Loam", "The Loam Heart's own heart, still beating.\nA crafter can set it in a starstone mace, wand or pair of knives", { max = 4 })

-- What is worn for the place one goes to (utility.luau): one or two from each land, in slots of their own.
item("grapple", "Grappling hook", "Worn on the belt. Its key throws it where you look, up to 24 m,\nand pulls you there: into a tree, up a cliff, onto a wall", { max = 1, utility = true })
item("belt_lantern", "Oil lantern", "Worn on the belt. Light around you with both hands free.\nIts key puts it out and lights it again", { max = 1, utility = true })
item("parachute", "Qompi parachute", "Worn on the back. Press Space while you fall: it opens, and you glide down.\nSpace again folds it", { max = 1, utility = true })
item("silver_necklace", "Silver necklace", "Worn round the neck. Your blows hurt all that comes from the void\n25% more, and theirs hurt you 20% less", { max = 1, utility = true })
item("sand_veil", "Sand veil", "Worn over the face. You see through sandstorms", { max = 1, utility = true })
item("smoke_pot", "Peat smoke pot", "Worn on the belt. Its key fills the place with smoke for 8 seconds:\nfoes lose track of whoever stands in it, until they strike.\nNever used up; it rests 40 seconds", { max = 1, utility = true })
item("fire_scarf", "Fire-washed scarf", "Worn round the neck. Lava and flames on the ground\ndo you only a third of their harm", { max = 1, utility = true })

-- Clothes in the manner of each land (people.luau): only for looks, in a slot of their own, and never worn out.
item("o_roman", "Roman clothes", "A white tunic with a red cloak, the leather tanned with olive oil.\nShows wherever no armor does", { max = 1, outfit = "roman" })
item("o_celtic", "Celtic clothes", "Green wool in checks, held by a clasp of amber.\nShows wherever no armor does", { max = 1, outfit = "celtic" })
item("o_inca", "Inca clothes", "A tunic of woven squares and a mantle of qompi.\nShows wherever no armor does", { max = 1, outfit = "inca" })
item("o_egyptian", "Egyptian clothes", "White linen and papyrus under a wide collar.\nShows wherever no armor does", { max = 1, outfit = "egyptian" })
item("o_norse", "Viking clothes", "A blue tunic of sailcloth with fur on the shoulders.\nShows wherever no armor does", { max = 1, outfit = "norse" })
item("o_chinese", "Chinese clothes", "A crimson robe of cloth that was washed in fire.\nShows wherever no armor does", { max = 1, outfit = "chinese" })

-- For the dead cities: what brings a wall down.
item("fireworks", "Fireworks", "Right click: a rocket opens in the sky. In a dead city it draws the dead there.\nIn a town's warehouse: fewer raiders dare to come", { max = 32 })
item("maul", "Wrecker's maul", "Breaks the walls of the dead cities, three blocks at a time.\nHits for 34 damage", { max = 1, uses = 900, tool = "pick", tier = 3, damage = 34 })
item("breach_charge", "Breach charge", "Right click to throw it. It sticks, and takes a wall with it", { max = 16 })

-- The class weapons (classes.luau): they never wear out, and bring five skills.
-- Those of the new classes are made, and made better: one item for each step.
local classes = require("classes")
for id, t in classes.TIER do
    item(id, t.label, t.class.name .. ". " .. t.class.about .. "\nClicks and skills: " .. math.round(100 * t.strength) .. "%\n1 to 5: skills   Right click: " .. t.class.right .. "   V: choose what each skill does", {
        max = 1, class = t.class.id, strength = t.strength, crafter = if t.crafter > 0 then t.crafter else nil })
end
for _, c in classes.LIST do
    if c.new then
        continue
    end
    item(c.weapon, c.label, c.name .. ". " .. c.about .. "\nIn the hand, the bar at the bottom is its skills: 1 to 5", { max = 1, class = c.id })
end

-- The explorer's tools: their skills are in explorer.luau.
item("detector", "Detector", "Explorer. Tingles near metals and chests, faster the closer you are\nand when you hold it toward them\n1 to 5: what it listens for   Left click: show where it is", { max = 1, explores = true })
item("field_map", "Field map", "Explorer. In the hand, you draw half as far again on your map\n1 to 3: survey, mark, read the land   Left click: open the map", { max = 1, explores = true })

-- What goes in the tool slot, and works only from there: whatever has skills of its own.
-- Picks, axes, swords, bows and hoes work from the bar.
for _, d in I do
    d.equip = d.class ~= nil or d.explores
end

-- The tree each tool belongs to (trees.luau): every tool has one.
local TREE = { pick = "crafter", axe = "crafter", shovel = "crafter", sword = "fighter" }
for _, d in I do
    d.tree = if d.class then "fighter" elseif d.explores then "explorer" else TREE[d.tool]
end
I.bow.tree, I.hoe.tree, I.maul.tree = "fighter", "builder", "explorer"
for id, d in I do
    assert(d.tree or not (d.equip or d.tool), id)
end

M.NUMBER = {}
for i, id in M.ORDER do
    M.NUMBER[id] = i
    assert(I[id], id)
end

---------------------------------------------------------------- blocks

-- What can stand in a cell of the world, in the order saves number them
-- (only ever add at the end). fill: a cube of that material; model: a prefab.
-- hard: seconds by hand; tool: what speeds it up; tier: the least that keeps the drop.
M.BLOCKS = {
    { "air" }, { "water", fill = "water" },
    { "dirt", fill = "dirt", hard = 0.75, tool = "shovel" },
    { "grass", hard = 0.9, tool = "shovel", drop = "dirt" },
    { "stone", fill = "rock", hard = 2.2, tool = "pick", tier = 1 },
    { "sand", fill = "sand", hard = 0.75, tool = "shovel" },
    { "snow", fill = "snow", hard = 0.4, tool = "shovel" },
    { "log", model = "i_log", hard = 2.4, tool = "axe" },
    { "leaves", fill = "lib_leaf", hard = 0.3 },
    { "planks", model = "i_planks", hard = 2.2, tool = "axe" },
    { "glass", model = "i_glass", hard = 0.4 },
    { "brick", model = "i_brick", hard = 2.8, tool = "pick", tier = 1 },
    { "stone_brick", model = "i_stone_brick", hard = 2.2, tool = "pick", tier = 1 },
    { "wool", fill = "cloth_white", hard = 0.9 },
    { "coal_ore", fill = "coal_ore", hard = 3.6, tool = "pick", tier = 1, drop = "coal", xp = 6 },
    { "iron_ore", fill = "iron_ore", hard = 4, tool = "pick", tier = 2, drop = "raw_iron", xp = 6 },
    { "glow_ore", fill = "glowshard", hard = 3, tool = "pick", tier = 1, drop = "glowshard", xp = 6 },
    { "star_ore", fill = "starstone", hard = 6, tool = "pick", tier = 3, drop = "starstone", xp = 25 },
    { "bedrock", fill = "lib_black" },
    { "workbench", model = "i_workbench", hard = 2.4, tool = "axe", use = true },
    { "kiln", model = "i_kiln", hard = 3.4, tool = "pick", tier = 1, use = true, faces = true },
    { "chest", model = "i_chest", hard = 2.4, tool = "axe", use = true, faces = true },
    { "door", hard = 2.2, tool = "axe", use = true, size = 2 },
    { "bed", model = "i_bed", hard = 0.6, use = true, size = 2 },
    { "lantern", model = "i_lantern", hard = 0.2 },
    { "wall_lantern", model = "i_lantern", hard = 0.2, drop = "lantern" },
    { "slab", model = "i_slab", hard = 1.6, tool = "axe" },
    { "stairs", model = "i_stairs", hard = 1.8, tool = "axe", faces = true },
    { "keg", model = "i_keg", hard = 0.6, use = true },
    { "heartstone", model = "i_heartstone", hard = 6, tool = "pick", tier = 1 },
    { "tilled", model = "b_tilled", hard = 0.75, tool = "shovel", drop = "dirt" },
    { "crop1", model = "b_crop1", hard = 0.05 }, { "crop2", model = "b_crop2", hard = 0.05 },
    { "crop3", model = "b_crop3", hard = 0.05 }, { "crop4", model = "b_crop4", hard = 0.05 },
    { "bush", model = "b_bush", hard = 0.5 },
    { "gold_ore", fill = "gold_ore", hard = 3.4, tool = "pick", tier = 1, drop = "gold_bar", xp = 15 },
    { "house_map", model = "b_house_map", hard = 1.6, tool = "axe", use = true, faces = true },
    { "copper_ore", fill = "copper_ore", hard = 3.4, tool = "pick", tier = 1, drop = "raw_copper", xp = 6 },
    -- what only one kind of land has (nodes.luau)
    { "wild_flax", model = "b_flax", hard = 0.15, drop = "flax", xp = 3 },
    { "amber_stump", model = "b_amber", hard = 2.4, tool = "axe", drop = "amber", xp = 4 },
    { "obsidian", fill = "obsidian", hard = 6, tool = "pick", tier = 2, xp = 5, proof = true },
    { "tar", fill = "tar", hard = 1.2, tool = "shovel", xp = 4 },
    { "ice_cluster", model = "b_ice", hard = 2.4, tool = "pick", tier = 1, drop = "ice_crystal", xp = 4 },
    { "forge", model = "i_forge", hard = 3.4, tool = "pick", tier = 1, use = true, faces = true },
    { "loom", model = "i_loom", hard = 2.4, tool = "axe", use = true, faces = true },
    { "thatch", fill = "thatch", hard = 0.8, tool = "axe" },
    { "amber_lamp", model = "i_amber_lamp", hard = 0.8, fair = 6 },
    { "obsidian_brick", model = "i_obsidian_brick", hard = 5, tool = "pick", tier = 2, proof = true },
    { "tar_planks", model = "i_tar_planks", hard = 2.4, tool = "axe" },
    { "ice_brick", model = "i_ice_brick", hard = 1.8, tool = "pick", tier = 1 },
    -- the volcano (only add at the end)
    { "ash", hard = 0.75, tool = "shovel", drop = "dirt" },
    { "basalt", hard = 2.4, tool = "pick", tier = 1, drop = "stone" },
    { "lava", hard = 3, tool = "shovel" },
    { "cinnabar_rock", model = "b_cinnabar", hard = 2.6, tool = "pick", tier = 1, drop = "cinnabar", xp = 4 },
    { "red_planks", model = "i_red_planks", hard = 2.2, tool = "axe" },
    { "sulfur_rock", model = "b_sulfur", hard = 2.2, tool = "pick", tier = 1, drop = "sulfur", xp = 4 },
    { "wild_tea", model = "b_tea", hard = 0.4, drop = "tea_leaves", also = "tea_seeds", xp = 3 },
    { "tea1", model = "b_tea1", hard = 0.05 }, { "tea2", model = "b_tea2", hard = 1.5 },
    { "tea3", model = "b_tea3", hard = 1.5 }, { "tea4", model = "b_tea4", hard = 0.2 },
    { "hung_cloth", model = "b_hung_cloth", hard = 0.3, use = true, drop = "fire_cloth", xp = 6 },
    -- the goods of the lands. tall: two blocks high; crown: how far it reaches out above its trunk, two
    -- blocks high; plant: which of M.PLANTS it is
    { "marble", model = "i_marble", hard = 2.6, tool = "pick", tier = 1, fair = 1 },
    { "marble_statue", model = "i_marble_statue", hard = 2.6, tool = "pick", tier = 1, tall = true, faces = true, fair = 12 },
    { "concrete", model = "i_concrete", hard = 5, tool = "pick", tier = 2, proof = true },
    { "olive1", model = "b_olive1", hard = 0.2, plant = "olive", drop = "olive_sapling" },
    { "olive2", model = "b_olive2", hard = 1.6, tool = "axe", plant = "olive", crown = 1, drop = "olive_sapling" },
    { "olive3", model = "b_olive3", hard = 0.4, plant = "olive", crown = 1, use = true },
    { "oil_lamp", model = "i_oil_lamp", hard = 0.2 },
    { "rope", model = "i_rope", hard = 0.2 },
    { "wild_vervain", model = "b_wild_vervain", hard = 0.15, drop = "vervain", also = "vervain_seeds", xp = 3 },
    { "vervain1", model = "b_vervain1", hard = 0.05 }, { "vervain2", model = "b_vervain2", hard = 0.05 },
    { "vervain3", model = "b_vervain3", hard = 0.05 }, { "vervain4", model = "b_vervain4", hard = 0.05 },
    { "silver_ore", model = "b_silver_ore", hard = 3, tool = "pick", tier = 2, drop = "silver", xp = 6 },
    { "qompi", model = "i_qompi", hard = 0.3 },
    { "wild_nuts", model = "b_wild_nuts", hard = 0.15, drop = "nuts", also = "nuts", xp = 3 },
    { "nuts1", model = "b_nuts1", hard = 0.05 }, { "nuts2", model = "b_nuts2", hard = 0.05 },
    { "nuts3", model = "b_nuts3", hard = 0.05 }, { "nuts4", model = "b_nuts4", hard = 0.05 },
    { "salt", fill = "salt", hard = 1.1, tool = "pick", xp = 2 },
    { "papyrus", model = "i_papyrus", hard = 0.3 },
    { "cane1", model = "b_cane1", hard = 0.1, plant = "cane", drop = "sugar_cane" },
    { "cane2", model = "b_cane2", hard = 0.2, plant = "cane", drop = "sugar_cane" },
    { "cane3", model = "b_cane3", hard = 0.2, plant = "cane", crown = 0, use = true, drop = "sugar_cane" },
    { "peat", fill = "peat", hard = 0.9, tool = "shovel", xp = 2 },
    { "hearth", model = "i_hearth", hard = 1, tool = "pick" },
    { "sailcloth", model = "i_sailcloth", hard = 0.4 },
    { "wild_barley", model = "b_wild_barley", hard = 0.15, drop = "barley", also = "barley", xp = 3 },
    { "barley1", model = "b_barley1", hard = 0.05 }, { "barley2", model = "b_barley2", hard = 0.05 },
    { "barley3", model = "b_barley3", hard = 0.05 }, { "barley4", model = "b_barley4", hard = 0.05 },
}
M.B = {}
for i, b in M.BLOCKS do
    b.name, b.number = b[1], i
    b.drop = b.drop or (I[b.name] and b.name)
    M.B[b.name] = b
end

-- What grows on tilled soil: the seed, the blocks it is one after the other (name1 to name4), what the
-- last one gives (least and most), and `stays`: picked, it goes back to that stage and grows again.
M.CROPS = {
    seeds = { name = "crop", gives = "wheat", least = 1, most = 2 },
    tea_seeds = { name = "tea", gives = "tea_leaves", least = 2, most = 3, stays = 2 },
    vervain_seeds = { name = "vervain", gives = "vervain", least = 2, most = 3 },
    nuts = { name = "nuts", gives = "nuts", least = 2, most = 4 },
    barley = { name = "barley", gives = "barley", least = 2, most = 4 },
}
M.CROP = {} -- block -> { seed, stage, ripe, of }
for seed, c in M.CROPS do
    for stage = 1, 4 do
        M.CROP[c.name .. stage] = { seed = seed, stage = stage, ripe = stage == 4, of = c }
    end
end

-- Trees that bear again after they are picked, planted without a hoe: its blocks are name1 (young), name2 (nothing on it) and name3
-- (ripe). seed: what plants it; on: what it grows on; ripens: seconds from one to the next, about.
M.PLANTS = {
    olive = { seed = "olive_sapling", on = { grass = true, dirt = true, tilled = true }, needs = "Plant it on grass or dirt.", gives = "olives", least = 2, most = 4, again = 0.4, ripens = 240 },
    cane = { seed = "sugar_cane", on = { sand = true, grass = true, dirt = true, tilled = true }, needs = "Plant it within 4 metres of water.", water = 4, gives = "sugar_cane", least = 2, most = 3, again = 0, ripens = 45 },
}
M.SEEDS = {}
for name, plant in M.PLANTS do
    plant.name = name
    M.SEEDS[plant.seed] = plant
end

-- The world's own ground, told by its material.
M.GROUND = {
    moss_ground = "grass", fern = "air", fern_tip = "air", meadow = "grass", wheat_ground = "grass", grass_ground = "grass", wheat_stem = "air", wheat_ear = "air", tall_blade = "air", tall_tip = "air", poppy = "air", grass = "grass", undergrowth = "grass", dirt = "dirt", sand = "sand", snow = "snow", water = "water",
    rock = "stone", moss_rock = "stone", lib_stone = "stone", lib_stone_dark = "stone", ruin_stone = "stone",
    bark = "log", lib_bark = "log", ash = "ash", basalt = "basalt", lava = "lava", leaf_red = "leaves", leaves = "leaves", leaves_dark = "leaves", lib_leaf = "leaves", lib_leaf_dark = "leaves", lib_leaf_light = "leaves",
    coal_ore = "coal_ore", iron_ore = "iron_ore", glowshard = "glow_ore", starstone = "star_ore", gold_ore = "gold_ore", copper_ore = "copper_ore", obsidian = "obsidian", tar = "tar", thatch = "thatch", lib_black = "bedrock", cloth_white = "wool",
}

-- What the lands' own places are built of (sources/lands).
for block, list in {
    stone = { "travertine", "tufa", "tufa_dark", "basalt", "menhir", "menhir_dark", "spiral_glow", "inca_stone", "inca_dark", "egypt_stone", "egypt_dark" }, peat = { "peat" }, sailcloth = { "sailcloth" }, planks = { "norse_wood" }, snow = { "glacier", "su_ice" }, salt = { "salt" }, papyrus = { "papyrus" }, silver_ore = { "silver" }, qompi = { "qompi_red", "qompi_gold" }, dirt = { "barrow_earth" }, log = { "bone_wood", "bone_wood_dark" }, rope = { "hemp_rope" }, marble = { "marble" }, concrete = { "roman_concrete" }, stone_brick = { "stucco", "roman_red", "roman_ochre", "bronze", "sun_gold" }, brick = { "terracotta" },
    leaves = { "cypress", "olive_leaf", "oak_moss" }, wool = { "cloth_red", "woad", "su_leather" },
} do
    for _, material in list do
        M.GROUND[material] = block
    end
end

for material, block in require("city").GROUND do
    M.GROUND[material] = M.GROUND[material] or block
end

---------------------------------------------------------------- recipes

-- What is made, how many, and the pattern on the grid (letters below). What fits 2 x 2 is made by
-- hand, the rest at a workbench. `at` is for the other stations: no pattern, only what it takes,
-- and what its maker needs to have earned in the crafter's tree.
local L = { p = "planks", s = "stone", o = "log", t = "stick", c = "coal", i = "ingot", m = "starstone", h = "hide", w = "wool", g = "glowshard",
    f = "feather", d = "gloom", a = "sand", e = "wheat", b = "berries",
    v = "wood_mace", W = "wood_wand", K = "wood_knives", k = "copper", l = "flax", r = "amber", n = "obsidian", q = "tar", j = "ice_crystal", u = "cinnabar", x = "brick", y = "sulfur", M = "marble", z = "olives", O = "olive_oil", G = "gold_bar", V = "vervain", P = "papyrus", E = "peat", S = "sailcloth", B = "barley" }
M.RECIPES = {}
local function recipe(out, n, ...)
    local rows, cost, cells, wide = { ... }, {}, {}, 0
    for y, row in rows do
        wide = math.max(wide, #row)
        for x = 1, #row do
            local id = L[string.sub(row, x, x)]
            if id then
                cost[id] = (cost[id] or 0) + 1
                cells[(y - 1) * 3 + x] = id
            end
        end
    end
    table.insert(M.RECIPES, { out = out, n = n, wide = wide, tall = #rows, cells = cells, cost = cost, hand = wide <= 2 and #rows <= 2, at = if wide <= 2 and #rows <= 2 then "hand" else "workbench" })
end
local function at(station, out, n, cost, crafter)
    table.insert(M.RECIPES, { out = out, n = n, cost = cost, at = station, crafter = crafter })
end
recipe("planks", 4, "o")
recipe("stick", 4, "p", "p")
recipe("workbench", 1, "pp", "pp")
recipe("lantern", 4, "c", "t")
recipe("stone_brick", 4, "ss", "ss")
recipe("tonic", 1, "gb")
recipe("gold", 5, "G")
for _, set in { { "wood", "p" }, { "stone", "s" } } do
    local n, x = set[1], set[2]
    recipe(n .. "_pick", 1, x .. x .. x, " t ", " t ")
    recipe(n .. "_axe", 1, x .. x, x .. "t", " t")
    recipe(n .. "_shovel", 1, x, "t", "t")
    recipe(n .. "_sword", 1, x, x, "t")
end
recipe("kiln", 1, "sss", "s s", "sss")
recipe("chest", 1, "ppp", "p p", "ppp")
recipe("door", 3, "pp", "pp", "pp")
recipe("bed", 1, "www", "ppp")
recipe("house_map", 1, "tht", "tht", "ppp")
recipe("field_map", 1, "tht", "hch", "tht")
recipe("detector", 1, "kck", " t ", " t ")
recipe("slab", 6, "ppp")
recipe("stairs", 4, "p  ", "pp ", "ppp")
recipe("bread", 1, "eee")
recipe("hoe", 1, "ss", " t", " t")
recipe("bow", 1, " th", "t h", " th")
recipe("arrow", 4, "s", "t", "f")
recipe("keg", 1, "yay", "aca", "yay")
recipe("breach_charge", 2, "cyc", "ydy", "cic")
recipe("heartstone", 1, "dmd", "mim", "dmd")
recipe("town_center", 1, "ppp", "pop", "sss")
recipe("forge", 1, "kkk", "sss", "s s")
recipe("loom", 1, "ptp", "t t", "ptp")
-- each land's own blocks
recipe("thatch", 4, "ll", "ll")
recipe("amber_lamp", 2, " r ", "rcr", " r ")
recipe("obsidian_brick", 4, "nn", "nn")
recipe("tar_planks", 8, "ppp", "pqp", "ppp")
recipe("ice_brick", 4, "jj", "jj")
recipe("red_planks", 8, "ppp", "pup", "ppp")
recipe("fireworks", 3, "u", "y", "t")
recipe("marble_statue", 1, "MM", "MM", "MM")
recipe("olive_oil", 2, "zz", "zz")
recipe("healing_draught", 1, "VV", "b")
recipe("papyrus_map", 1, "PPP", "PcP")
recipe("lantern", 12, "E", "t")
recipe("hearth", 1, "sEs", "sss")
recipe("boat", 1, " S ", "StS", "ppp")
recipe("bread", 1, "BBB")
recipe("oil_lamp", 2, "O", "x")
-- the same mace, made better and better
recipe("wood_mace", 1, "ppp", "ppp", " t ")
recipe("stone_mace", 1, "sss", "svs", "sss")
-- and the wand
recipe("wood_wand", 1, "  p", " t ", "t  ")
recipe("stone_wand", 1, " ss", " Ws", "s  ")
-- and the knives
recipe("wood_knives", 1, "p p", "t t")
recipe("stone_knives", 1, "s s", "sKs")

at("forge", "carbon", 1, { coal = 2 })
at("forge", "steel", 1, { ingot = 1, carbon = 1 }, 3)
for _, t in { { "pick", 3, 2 }, { "axe", 3, 2 }, { "shovel", 1, 2 }, { "sword", 2, 1 } } do
    if t[1] ~= "sword" then
        at("forge", "copper_" .. t[1], 1, { copper = t[2], stick = t[3] })
    end
end
for _, t in { { "pick", 3, 2 }, { "axe", 3, 2 }, { "shovel", 1, 2 }, { "sword", 2, 1 } } do
    at("forge", "iron_" .. t[1], 1, { ingot = t[2], stick = t[3] })
end
for _, t in { { "pick", 3, 2 }, { "axe", 3, 2 }, { "shovel", 1, 2 }, { "sword", 2, 1 } } do
    at("forge", "star_" .. t[1], 1, { starstone = t[2], steel = t[3] }, 6)
end
at("forge", "maul", 1, { ingot = 5, stick = 2 })
at("forge", "iron_mace", 1, { stone_mace = 1, ingot = 4 })
at("forge", "glow_mace", 1, { iron_mace = 1, glowshard = 8 })
at("forge", "star_mace", 1, { glow_mace = 1, starstone = 4 })
at("forge", "heart_mace", 1, { star_mace = 1, loam_core = 1, starstone = 3 })
at("forge", "iron_wand", 1, { stone_wand = 1, ingot = 4 })
at("forge", "glow_wand", 1, { iron_wand = 1, glowshard = 8 })
at("forge", "star_wand", 1, { glow_wand = 1, starstone = 4 })
at("forge", "heart_wand", 1, { star_wand = 1, loam_core = 1, starstone = 3 })
at("forge", "iron_knives", 1, { stone_knives = 1, ingot = 4 })
at("forge", "glow_knives", 1, { iron_knives = 1, glowshard = 8 })
at("forge", "star_knives", 1, { glow_knives = 1, starstone = 4 })
at("forge", "heart_knives", 1, { star_knives = 1, loam_core = 1, starstone = 3 })
-- Armour: the first of each kind is made, the better one is the same piece made better.
for i, part in M.PARTS do
    at("forge", "iron_" .. part, 1, { ingot = ({ 5, 8, 7, 4 })[i] })
end
for i, part in M.PARTS do
    at("forge", "star_" .. part, 1, { ["iron_" .. part] = 1, starstone = ({ 3, 5, 4, 2 })[i], steel = 1 }, 6)
end
at("loom", "cloth", 2, { flax = 3 })
at("loom", "cloth", 1, { wool = 1 })
at("loom", "bed", 1, { cloth = 3, planks = 3 })
for i, part in M.PARTS do
    at("loom", "linen_" .. part, 1, { cloth = ({ 3, 5, 4, 2 })[i] })
end
for i, part in M.PARTS do
    at("loom", "hide_" .. part, 1, { hide = ({ 5, 8, 7, 4 })[i] })
end
for i, part in M.PARTS do
    at("loom", "weave_" .. part, 1, { ["linen_" .. part] = 1, cloth = 1, crystal = ({ 2, 4, 3, 2 })[i] }, 3)
end
for i, part in M.PARTS do
    at("loom", "bonehide_" .. part, 1, { ["hide_" .. part] = 1, bone = ({ 3, 5, 4, 2 })[i], gloom = ({ 1, 2, 2, 1 })[i] }, 3)
end

-- What is worn in the utility slots, and the clothes of the lands, each from the material of its land. A land's materials come with
-- the land: until an item of that name is there, nothing can be made of it.
local OF_LAND = {}
for _, t in {
    { "forge", "grapple", "rope", { rope = 4, ingot = 2 } },
    { "forge", "belt_lantern", "olive_oil", { olive_oil = 2, copper = 2, glass = 1 } },
    { "loom", "parachute", "qompi", { qompi = 6, hide = 2 } },
    { "forge", "silver_necklace", "silver", { silver = 5 } },
    { "loom", "sand_veil", "papyrus", { papyrus = 3, cloth = 3 } },
    { "forge", "smoke_pot", "peat", { peat = 4, barley = 4, copper = 1 } },
    { "loom", "fire_scarf", "fire_cloth", { fire_cloth = 2 } },
    { "loom", "o_roman", "olive_oil", { cloth = 4, olive_oil = 2 } },
    { "loom", "o_celtic", "amber", { cloth = 4, amber = 3 } },
    { "loom", "o_inca", "qompi", { cloth = 2, qompi = 4 } },
    { "loom", "o_egyptian", "papyrus", { cloth = 3, papyrus = 4 } },
    { "loom", "o_norse", "sailcloth", { cloth = 2, sailcloth = 4 } },
    { "loom", "o_chinese", "fire_cloth", { cloth = 4, fire_cloth = 2 } },
} do
    local there = true
    for id in t[4] do
        there = there and I[id] ~= nil
    end
    if there then
        at(t[1], t[2], 1, t[4])
        OF_LAND[t[2]] = { t[3] }
    end
end

---------------------------------------------------------------- the recipe book

-- A recipe is in the book once the rarest thing it takes was found. From common to rare; what is
-- not here (a piece made better) never counts. Finding raw copper shows what the bar makes too.
local RARE = { "planks", "stick", "log", "sand", "stone", "wheat", "berries", "barley", "peat", "coal", "wool", "feather", "flax", "cloth", "hide", "brick", "marble", "olives", "olive_oil", "carbon",
    "raw_copper", "copper", "raw_iron", "ingot", "bone", "amber", "tar", "ice_crystal", "obsidian", "cinnabar", "crystal", "glowshard", "gloom", "sulfur", "gold_bar", "steel", "starstone", "loam_core" }
M.LEADS = {
    log = { "planks", "stick" }, planks = { "stick" }, flax = { "cloth" }, olives = { "olive_oil" }, wool = { "cloth" }, raw_copper = { "copper" }, raw_iron = { "ingot" },
    tar = { "carbon" }, amber = { "carbon" }, ice_crystal = { "crystal" }, obsidian = { "crystal" }, cinnabar = { "crystal" }, glowshard = { "crystal" },
}
local TAUGHT = { forge = { "raw_copper", "raw_iron", "copper", "ingot" }, loom = { "flax", "wool", "hide", "cloth" }, papyrus_map = { "papyrus" }, healing_draught = { "vervain" }, hearth = { "peat" }, boat = { "sailcloth" } } -- by any of these
for id, by in OF_LAND do
    TAUGHT[id] = by
end
for i, r in M.RECIPES do
    local rank = 0
    for id in r.cost do
        rank = math.max(rank, table.find(RARE, id) or 0)
    end
    assert(rank > 0 or OF_LAND[r.out], r.out)
    r.i, r.page = i, RARE[rank] or OF_LAND[r.out][1]
    r.taught = TAUGHT[r.out] or { r.page }
    r.crafter = r.crafter or I[r.out].crafter
end
M.PAGES = RARE

-- What mends a thing: a third of a tool for each, or one piece's worth of armour.
local MENDS = { wood = "planks", stone = "stone", copper = "copper", iron = "ingot", star = "starstone", hide = "hide", bonehide = "hide", linen = "cloth", weave = "cloth" }
for id, d in I do
    local by = MENDS[string.match(id, "^(%a+)_") or ""]
    if d.uses and by then
        d.mend = by
    end
end
I.bow.mend, I.hoe.mend, I.maul.mend = "stick", "stone", "ingot"
M.MENDS_AT = { planks = "workbench", stick = "workbench", stone = "workbench", copper = "forge", ingot = "forge", starstone = "forge", hide = "loom", cloth = "loom" }

-- The recipe laid out on a grid (3 wide, cells 1 to 9), or nil. Patterns may
-- sit anywhere on it, and be mirrored.
function M.match(grid)
    local x0, x1, y0, y1 = 4, 0, 4, 0
    for i = 1, 9 do
        if grid[i] then
            local x, y = (i - 1) % 3 + 1, (i - 1) // 3 + 1
            x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
        end
    end
    if x1 == 0 then
        return nil
    end
    for _, r in M.RECIPES do
        if r.cells and r.wide == x1 - x0 + 1 and r.tall == y1 - y0 + 1 then
            local same, mirrored = true, true
            for y = 1, r.tall do
                for x = 1, r.wide do
                    local at = grid[(y0 + y - 2) * 3 + x0 + x - 1]
                    local id = at and at.id
                    same = same and id == r.cells[(y - 1) * 3 + x]
                    mirrored = mirrored and id == r.cells[(y - 1) * 3 + r.wide + 1 - x]
                end
            end
            if same or mirrored then
                return r
            end
        end
    end
    return nil
end

M.SMELT = { raw_copper = "copper", tar = "carbon", amber = "carbon", ice_crystal = "crystal", obsidian = "crystal", cinnabar = "crystal", glowshard = "crystal", raw_iron = "ingot", raw_meat = "cooked_meat", tea_leaves = "rock_tea", barley = "beer", sand = "glass", stone = "brick", log = "coal" }
M.YIELD = { tar = 3, amber = 2, ice_crystal = 2, obsidian = 2, cinnabar = 2 } -- more than one from each
M.FUEL = { peat = 160, coal = 40, log = 10, planks = 8, stick = 3, slab = 4, stairs = 8, workbench = 10, chest = 10 }
M.SMELT_TIME = 5

return M
