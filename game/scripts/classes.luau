-- The thirteen class weapons: what each is called, what it runs on, how it
-- strikes, and the five skills on keys 1 to 5. What the skills do is in
-- spells.luau, in the same order.
-- world: none

local M = {}

local RAGE = { name = "Rage", kind = "rage", colour = "#D8432F" }
local FURY = { name = "Fury", kind = "rage", colour = "#B04CE0" }
local RUNES = { name = "Runes", kind = "rage", colour = "#3FC4E8" }
local ENERGY = { name = "Energy", kind = "energy", colour = "#F0D040" }
local FOCUS = { name = "Focus", kind = "energy", colour = "#E08A3C" }
local CHI = { name = "Breath", kind = "energy", colour = "#3FD8A0" }
local MANA = { name = "Mana", kind = "mana", colour = "#3D7DF0" }
-- (no power to spend: the bar is the glow, how likely the next blow is a critical one)
local GLOW = { name = "Crit", kind = "glow", colour = "#FFD45A" }
local ESSENCE = { name = "Essence", kind = "mana", colour = "#35C8B0" }

-- strike: what left click does. melee: damage, every (seconds), reach, fx;
-- bolt: damage, every, speed, model, fx, gravity.
-- skill: name, cost, cd (seconds), tip.
M.LIST = {
    {
        id = "warrior", name = "Warrior", weapon = "oathcleaver", label = "Oathcleaver", about = "A greatsword that hits harder the angrier you get",
        power = RAGE, colour = "#D9A66C", strike = { damage = 19, every = 0.55, reach = 3.9, fx = "steel" },
        skills = {
            { "Rending Blow", 20, 4, "A heavy cut: 34 damage, and the wound bleeds" },
            { "Charge", 0, 9, "Rush at what you look at, stun it and gain 25 rage" },
            { "Steel Cyclone", 30, 8, "Spin: three cuts at everything around you" },
            { "Iron Stance", 10, 20, "Take 60% less damage for 6 seconds" },
            { "Last Word", 30, 6, "A finishing blow: up to three times the damage on a badly hurt foe" },
        },
    },
    {
        id = "paladin", name = "Paladin", weapon = "dawnhammer", label = "Dawnhammer", about = "A hammer of morning light: it judges and it mends",
        power = MANA, colour = "#F58CBA", strike = { damage = 17, every = 0.55, reach = 3.6, fx = "holy" },
        skills = {
            { "Sunstrike", 12, 4, "A blow of light: 32 damage, and a third of it heals you" },
            { "Verdict", 15, 12, "Throw a hammer of light: stuns for 3 seconds" },
            { "Hallowed Ground", 25, 14, "The ground around you burns foes and mends you for 8 seconds" },
            { "Mending Light", 30, 10, "Heal yourself and friends close by for 45" },
            { "Dawnward", 20, 40, "Nothing can hurt you for 5 seconds" },
        },
    },
    {
        id = "hunter", name = "Hunter", weapon = "farwind", label = "Farwind", about = "A longbow that never runs out of arrows, and a friend with teeth",
        power = FOCUS, colour = "#A8D46F", strike = { damage = 15, every = 0.6, speed = 42, model = "p_arrow", fx = "steel", gravity = 3 },
        skills = {
            { "Deadeye Shot", 30, 6, "A long, hard shot: 55 damage" },
            { "Fan of Arrows", 25, 6, "Five arrows at once" },
            { "Frost Snare", 15, 14, "Lay a trap: it freezes whatever walks in" },
            { "Leap Away", 10, 10, "Spring backwards and slow what is close. Takes stamina", 20 },
            { "Call of the Wild", 30, 35, "A great wolf hunts at your side for 25 seconds" },
        },
    },
    {
        id = "priest", name = "Priest", weapon = "vesper", label = "Vesper", about = "A staff with a star in it: light for friends, whispers for foes",
        power = MANA, colour = "#FFFFFF", strike = { damage = 14, every = 0.6, speed = 30, model = "p_holy", fx = "holy" },
        skills = {
            { "Whispered Pain", 12, 3, "A curse: 40 damage over 8 seconds, half of it heals you" },
            { "Renewal", 20, 8, "Heals you and friends close by: 20 at once, 40 over 8 seconds" },
            { "Word of Warding", 20, 12, "A shield that takes the next 50 damage" },
            { "Night Terror", 20, 20, "Foes within 9 m run from you for 4 seconds" },
            { "Starfire Lance", 25, 7, "A lance of light: 50 damage to everything in its path" },
        },
    },
    {
        -- The first of the new classes: its skills have four versions each, one
        -- for each element, and live in shaman.luau.
        id = "shaman", name = "Shaman", new = true, weapon = "wood_mace", label = "Wooden mace", about = "Stand your ground: call the elements to where you fight",
        -- One weapon that is made better, six times: { item, name, how hard clicks and skills
        -- hit, what its maker needs to have earned in the crafter's tree }.
        tiers = {
            { "wood_mace", "Wooden mace", 1, 0 }, { "stone_mace", "Stone mace", 1.2, 0 }, { "iron_mace", "Iron mace", 1.4, 0 },
            { "glow_mace", "Glowshard mace", 1.7, 3 }, { "star_mace", "Starstone mace", 2, 6 }, { "heart_mace", "Heart mace", 2.4, 9 },
        },
        held = "a mace", right = "a slam", -- (in what the player is told)
        power = GLOW, colour = "#3F8CFF", strike = { damage = 12, every = 0.5, reach = 3.6, fx = "steel" },
        skills = {
            { "Hurl Element", 0, 6, "Throw an element at what you look at" },
            { "Call Element", 0, 14, "An element fills the ground around you" },
            { "Summon Totem", 0, 22, "A totem that stands for 15 seconds" },
            { "Imbue Weapon", 0, 30, "An element in your mace changes your right click" },
            { "Avatar of the Elements", 0, 120, "Become an element: all your skills turn to it" },
        },
    },
    {
        -- The second new class. Its skills have a version for each force, and live in wizard.luau.
        id = "wizard", name = "Wizard", new = true, weapon = "wood_wand", label = "Wooden wand", about = "Reality bends for whoever understands it: gravity, space, time and matter",
        tiers = {
            { "wood_wand", "Wooden wand", 1, 0 }, { "stone_wand", "Stone wand", 1.2, 0 }, { "iron_wand", "Iron wand", 1.4, 0 },
            { "glow_wand", "Glowshard wand", 1.7, 3 }, { "star_wand", "Starstone wand", 2, 6 }, { "heart_wand", "Heart wand", 2.4, 9 },
        },
        held = "a wand", right = "a wand blast",
        power = GLOW, colour = "#A07CFF", strike = { damage = 8, every = 0.5, reach = 3.2, fx = "steel" },
        skills = {
            { "Lance", 0, 5, "Throw a force at what you look at" },
            { "Reality Augment", 0, 14, "Change what is real in the place you look at" },
            { "Reality Denial", 0, 15, "One force no longer holds you" },
            { "Aura", 0, 30, "A force stands around you for 12 seconds" },
            { "Singularity", 0, 120, "A black hole; the force decides how it ends" },
        },
    },
    {
        -- The third new class. Its skills have four versions each, all their own, and live in assassin.luau.
        id = "assassin", name = "Assassin", new = true, weapon = "wood_knives", label = "Wooden knives", about = "Everything at once, then knives until the next moment. What you mark makes you stronger",
        tiers = {
            { "wood_knives", "Wooden knives", 1, 0 }, { "stone_knives", "Stone knives", 1.2, 0 }, { "iron_knives", "Iron knives", 1.4, 0 },
            { "glow_knives", "Glowshard knives", 1.7, 3 }, { "star_knives", "Starstone knives", 2, 6 }, { "heart_knives", "Heart knives", 2.4, 9 },
        },
        held = "a pair of knives", right = "a throwing knife",
        power = GLOW, colour = "#C64A78", strike = { damage = 7, every = 0.3, reach = 3.2, fx = "steel" },
        skills = {
            { "Throws", 0, 7, "Throw something at what you look at" },
            { "Shadows", 0, 20, "Foes lose you, or strike at the wrong one" },
            { "Movement", 0, 12, "Every way to get there is an attack" },
            { "Marks", 0, 18, "Mark a foe: your hits steal from it, and it pops at the end" },
            { "Surge", 0, 120, "For some seconds one of the other four is far more than it was" },
        },
    },
    {
        id = "warlock", name = "Warlock", weapon = "hollow_lantern", label = "Hollow Lantern", about = "A skull on a stick with a green fire in it. It whispers back",
        power = MANA, colour = "#9A8CF0", strike = { damage = 13, every = 0.6, speed = 28, model = "p_fel", fx = "fel" },
        skills = {
            { "Creeping Blight", 15, 4, "A curse: 48 damage over 8 seconds. It spreads when its victim dies" },
            { "Ruin Bolt", 25, 7, "A slow, heavy bolt: 60 damage" },
            { "Drink Life", 20, 10, "Drain what you look at for 3 seconds; it all heals you" },
            { "Bind Imp", 30, 35, "An imp throws fire at your foes for 25 seconds" },
            { "Night Gate", 15, 12, "Leave a gate; press again within a minute to be back at it" },
        },
    },
    {
        id = "monk", name = "Monk", weapon = "stillwater", label = "Stillwater", about = "A jade-capped staff. The rest is in the feet",
        power = CHI, colour = "#2FE8A0", strike = { damage = 12, every = 0.36, reach = 3.7, fx = "jade" },
        skills = {
            { "Hundred Palms", 25, 5, "Five quick blows at what is in front of you" },
            { "Tumble", 10, 5, "Roll the way you walk; nothing hits you as you do. Takes stamina", 20 },
            { "Low Sweep", 20, 12, "Knock everything around you off its feet for 3 seconds" },
            { "Mountain Tea", 25, 16, "Heal 45 over 6 seconds and take 30% less damage" },
            { "Skyward Kick", 30, 9, "Kick a foe into the air: 42 damage, and the landing hurts too" },
        },
    },
    {
        id = "druid", name = "Druid", weapon = "elderbough", label = "Elderbough", about = "A living branch. Holding it, you are only mostly a person",
        power = MANA, colour = "#FF9A3C", strike = { damage = 14, every = 0.6, speed = 30, model = "p_nature", fx = "nature" },
        skills = {
            { "Moonfall", 14, 4, "Moonlight strikes: 20 damage, and 24 more over 6 seconds" },
            { "Grasping Roots", 18, 14, "Roots hold foes where you look for 5 seconds" },
            { "Regrowth", 22, 9, "Heal 25 at once and 30 over 6 seconds" },
            { "Bear Shape", 20, 16, "15 seconds as a bear: half damage taken, heavy claws" },
            { "Cat Shape", 20, 16, "Pounce, then 12 seconds as a cat: fast, with bleeding claws" },
        },
    },
    {
        id = "demonhunter", name = "Demon Hunter", weapon = "duskfangs", label = "Duskfangs", about = "Two crescent blades, for those who ate the dark to fight it",
        power = FURY, colour = "#B04CE0", strike = { damage = 14, every = 0.4, reach = 3.6, fx = "fel" },
        skills = {
            { "Glaive Toss", 10, 4, "A blade that jumps between up to three foes" },
            { "Ember Rush", 0, 6, "Dash through foes, burning them; gives 20 fury" },
            { "Searing Gaze", 35, 12, "Two seconds of green fire from your eyes" },
            { "Torn Wings", 0, 12, "Leap high, then glide down softly" },
            { "Inner Demon", 40, 35, "12 seconds: 40% more damage, faster, and hits heal you" },
        },
    },
    {
        id = "deathknight", name = "Death Knight", weapon = "gravetide", label = "Gravetide", about = "A cold sword with runes that should not be read aloud",
        power = RUNES, colour = "#E0384F", strike = { damage = 18, every = 0.55, reach = 3.8, fx = "frost" },
        skills = {
            { "Grave Strike", 20, 5, "30 damage; heals you, more the worse you are hurt" },
            { "Cold Grasp", 0, 12, "Drag a foe to you from up to 20 m, and hold it a moment" },
            { "Defiled Ground", 25, 14, "Foul ground: foes in it rot and slow for 8 seconds" },
            { "Raise the Fallen", 30, 35, "A skeleton fights for you for 25 seconds" },
            { "Bone Ward", 15, 20, "Four bones circle you; each takes most of one blow" },
        },
    },
    {
        id = "evoker", name = "Evoker", weapon = "emberheart", label = "Emberheart", about = "A dragon's claw around its own heart. It still beats",
        power = ESSENCE, colour = "#33C0A0", strike = { damage = 14, every = 0.6, speed = 30, model = "p_fire", fx = "fire" },
        skills = {
            { "Living Flame", 14, 3, "Burns a foe for 34, or heals you for 20 if there is none" },
            { "Dragonbreath", 25, 10, "Fire in a wide cone; everything in it burns" },
            { "Deep Flight", 25, 18, "Take off and fly on, setting fire to what is below" },
            { "Verdant Bloom", 25, 12, "A flower opens after a second: heals everyone near for 45" },
            { "Wing Buffet", 12, 12, "Beat your wings: foes in front are thrown back" },
        },
    },
}

-- The picture of each skill of a new class where nobody has chosen a version yet.
local FACES = {
    shaman = { "i_sh_", { "fire", "water", "earth", "air", "fire" } }, wizard = { "i_wz_", { "gravity", "gravity", "gravity", "gravity", "gravity" } },
    assassin = { "i_as_", { "kunai", "vanish", "cuts", "death", "storms" } },
}

M.BY_WEAPON, M.BY_ID = {}, {}
M.TIER = {} -- weapon of a new class -> { n, label, strength, crafter, class }
for i, c in M.LIST do
    c.number = i
    M.BY_WEAPON[c.weapon], M.BY_ID[c.id] = c, c
    for n, t in c.tiers or {} do
        M.BY_WEAPON[t[1]] = c
        M.TIER[t[1]] = { n = n, label = t[2], strength = t[3], crafter = t[4], class = c }
    end
    for k, s in c.skills do
        c.skills[k] = { name = s[1], cost = s[2], cd = s[3], tip = s[4], tires = s[5], icon = if FACES[c.id] then FACES[c.id][1] .. k .. "_" .. FACES[c.id][2][k] else "i_k_" .. c.id .. "_" .. k }
    end
end

-- The weapons of a class, from the weakest to the strongest.
function M.tiers(id)
    local list = {}
    for _, t in M.BY_ID[id].tiers or { { M.BY_ID[id].weapon } } do
        table.insert(list, t[1])
    end
    return list
end

return M
