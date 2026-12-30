-- The deep places of the lands: one system of caverns under each, with several ways in. The
-- great door is guarded; the others are small, and only look a little wrong.
-- world: none
--
-- What a land has is one entry in M.LANDS: its ways in, its look, its dead and its words. All
-- lies in a square of 96 x 96 m on two floors, cut into 5 x 5 places 19 m apart (NODE). Each
-- way in is a site (sites.luau) whose stair stands exactly over one of these places.
-- Where it is follows from the world and the week: every ERA weeks it is somewhere else, once
-- nobody is near. Inside, everything is new each week. Who is still in there then has LEAVE
-- seconds. Nothing in here is remembered (land.fleeting), and nothing of it is saved.
--
-- Four tasks light the four braziers round the last chest (M.TASKS). What one can use in
-- here are entities of the kind "relic": use(p, id) is told of a right click on one.

local kit = require("kit/core")
local health = require("kit/health")
local flair = require("flair")
local land = require("land")
local lands = require("lands") :: any
local on_server = require("on_server")
local places = require("places")
local sound = require("sound")
local steps = require("steps")
local warbands = require("warbands")
local M = {}

local ERA = 2 -- weeks the doors stay
local WEEK = 7 -- days: how long what is inside stays. On the always-on server they are real days, in every
-- other game days of the game: scripts have no real clock, and a closed world does not know how long it was.
local LEAVE = 180 -- seconds from the end of the week until the deep falls in on those inside
local CELL = 2000 -- metres: in every square this big each land in it has one great door
local SEEK = 900 -- metres from a square: its doors are looked for
local NEAR, FAR = 150, 260 -- metres from the middle: built, may move away
local WIDE, FIRST, NODE = 96, 10, 19
local DOWN, DEEP = 16, 12 -- the upper floor below the lowest way in, the lower one below that
M.LEAVE = LEAVE

-- ways: site, hole = the corner of its shaft in the site, wide = 3 or 5 (0: a drop into water), node = the place it
-- stands over, big = the great door, guard = { people, how many, x, z in the site, yaw }, life = what lives at it (M.LIFE),
-- front = true: the ground before its low z side must be as high as its own; pits = what is dug out before the site is put there (as in places.luau).
-- lava = true: most rooms are islands and narrow paths in lava. Optional, else the plains': tablet (1 to 4 is put
-- behind it), ferry, coin (models); in words stone, fire, cold, keeper, token, tokens, paid; loot, bumps.
M.LANDS = {
    plains = {
        name = "The Catacombs", door = "The old farmhouse", people = "rome", foe = "legionary", soil = "dirt", top = "meadow",
        wall = "tufa", floor = "travertine", deep_wall = "tufa_dark", deep_floor = "travertine", shaft = "travertine",
        niche = "c_niche", arch = "c_arch", lamp = "c_lamp", ring = "c_ring", pillar = "c_pillar", tomb = "c_sarcophagus", idol = "c_statue", clutter = { "c_urns", "c_debris", "c_urns" },
        brazier = "c_brazier", stair = "c_spiral",
        ways = {
            { site = "r_farm", name = "The old farmhouse", hole = { 21, 17 }, wide = 5, node = { 2, 1 }, big = true, guard = { "rome", 9, 17, 9 } },
            { site = "r_well_dry", name = "The dry well", hole = { 3, 3 }, wide = 0, node = { 0, 3 } },
            { site = "r_villa_cellar", name = "A swept cellar", hole = { 4, 2 }, wide = 3, node = { 4, 3 } },
            { site = "r_broken_tree_open", name = "A stone by a broken tree", hole = { 4, 5 }, wide = 3, node = { 1, 4 } },
        },
        champion = "The Primus and his cohort", champions = { "legionary", "legionary", "centurion", "legionary", "legionary", "sagittarius", "sagittarius", "sagittarius", "sagittarius" },
        words = {
            enter = "Four cold braziers stand round the last chest. Each task down here lights one.",
            guard = "The Primus has fallen for good.",
            names = { "Name stones: a stroke for each year served. Call the longest service first.", "Name stones: a stroke for each year served. Call the youngest first." },
            name = "A name stone. Right click: call the name", wrong = "Out of turn. The dead do not like it.",
            flame = "The undying flame. Right click: take it along, and be quick", bowl = "A cold bowl. It waits for the undying flame",
            coin = "A coin for the ferryman. Right click: take it", ferry = "The ferryman holds out his hand. He wants three coins",
            chest = "The last chest",
        },
    },
    volcano = {
        name = "The Fire Caves", door = "The Bull Gate", people = "court", foe = "monk", soil = "basalt", top = "ash", lava = true, bumps = 4,
        wall = "basalt", floor = "travertine", deep_wall = "basalt", deep_floor = "terracotta", shaft = "basalt",
        niche = "v_niche", arch = "v_arch", lamp = "v_lamp", ring = "v_ring", pillar = "v_pillar", tomb = "v_coffin", idol = "v_idol", clutter = { "v_jars", "v_arms", "v_jars" },
        brazier = "v_brazier", stair = "v_spiral", tablet = "v_tablet", ferry = "v_oxhead", coin = "v_cash",
        ways = {
            { site = "v_gate", name = "The Bull Gate", hole = { 10, 27 }, wide = 5, node = { 2, 1 }, big = true, front = true, guard = { "court", 6, 12.5, 20.5, -90 }, life = "gate", pits = { { 0, -3, 3, 25, 0, 13 } } },
            { site = "v_shrine_door", name = "A shrine with fresh incense", hole = { 3, 7 }, wide = 3, node = { 0, 3 }, life = "incense" },
            { site = "v_teahouse_stair", name = "A tea house nobody keeps", hole = { 10, 8 }, wide = 3, node = { 4, 3 } },
        },
        loot = { { "gold", 8, 14, 1 }, { "gold_bar", 1, 2, 1 }, { "starstone", 5, 9, 1 }, { "ingot", 10, 16, 1 }, { "sulfur", 10, 16, 1 }, { "cinnabar", 5, 9, 1 }, { "fire_cloth", 1, 1, 0.5 }, { "rock_tea", 2, 4, 1 }, { "tonic", 3, 5, 1 } },
        champion = "The Bull King's lieutenant", champions = { "horned", "monk", "monk", "ember", "ember", "monk" },
        words = {
            enter = "The Bull King's own caves. Mind your feet: four cold braziers stand round the last chest, and each task lights one.",
            guard = "The lieutenant lies still for good.",
            names = { "Spirit tablets: a stroke for each life lived. Call the oldest soul first.", "Spirit tablets: a stroke for each life lived. Call the youngest soul first." },
            name = "A spirit tablet. Right click: call the soul", stone = "Spirit tablet", wrong = "Out of turn. The souls hiss like water on lava.",
            flame = "Samadhi fire, which water cannot put out. Right click: take it along, and be quick", fire = "Samadhi fire",
            bowl = "A cold bronze vessel. It waits for the samadhi fire", cold = "Cold vessel",
            coin = "A coin for Ox-Head. Right click: take it", token = "Coin with a square hole", tokens = "coins for Ox-Head",
            ferry = "Ox-Head keeps the gate of the dead. He wants three coins", keeper = "Ox-Head", paid = "Ox-Head bites each coin, and nods.",
            chest = "The last chest",
        },
    },
    forest = {
        name = "The Barrow", door = "The silent grove", people = "celt", foe = "clansman", soil = "dirt", top = "grass", bumps = 6,
        wall = "barrow_earth", floor = "menhir_dark", deep_wall = "menhir_dark", deep_floor = "barrow_earth", shaft = "menhir",
        niche = "k_niche", arch = "k_arch", lamp = "k_lamp", ring = "k_ring", pillar = "k_pillar", tomb = "k_tomb", idol = "k_idol", clutter = { "k_urns", "k_debris", "k_urns" },
        brazier = "k_brazier", stair = "k_spiral", tablet = "k_tablet", ferry = "k_horned", coin = "k_torc",
        ways = {
            { site = "k_grove", name = "The silent grove", hole = { 15, 12 }, wide = 5, node = { 2, 1 }, big = true, guard = { "druids", 9, 17, 7 } },
            { site = "k_spring_dry", name = "A spring without water", hole = { 3, 3 }, wide = 0, node = { 0, 3 } },
            { site = "k_log_open", name = "A hollow oak, swept", hole = { 9, 3 }, wide = 3, node = { 4, 3 } },
            { site = "k_stone_open", name = "A stone that was moved", hole = { 3, 6 }, wide = 3, node = { 1, 4 } },
        },
        champion = "The Archdruid and his circle", champions = { "archdruid", "druid", "druid", "clansman", "clansman", "hunter", "clansman", "wicker" }, circle = "druids",
        words = {
            enter = "Four cold fire bowls stand round the last chest. Each task down here lights one.",
            guard = "The Archdruid is silent for good.",
            names = { "Ogham stones: a stroke for each winter. Wake the oldest first.", "Ogham stones: a stroke for each winter. Wake the youngest first." },
            name = "An ogham stone. Right click: say what it says", stone = "Ogham stone", wrong = "Out of turn. The roots above you creak.",
            flame = "The need-fire. Right click: take it along, and be quick", bowl = "A cold fire bowl. It waits for the need-fire", fire = "Need-fire", cold = "Cold fire bowl",
            coin = "A torc of gold. Right click: take it", token = "Torc", ferry = "The Horned One holds out his hand. He wants three torcs", keeper = "The Horned One",
            tokens = "torcs for the Horned One", paid = "The Horned One nods.",
            chest = "The last chest",
        },
    },
    mountains = {
        name = "The Halls of the Sun", door = "The bridge of the sun", people = "inca", foe = "clubman", soil = "rock", top = "grass", bumps = 9,
        wall = "inca_stone", floor = "travertine", deep_wall = "roman_ochre", deep_floor = "travertine", shaft = "inca_stone",
        niche = "i_niche", arch = "i_arch", lamp = "i_sunlamp", ring = "i_sunring", pillar = "i_sunpillar", tomb = "i_tomb", idol = "i_guardian", clutter = { "i_urns", "i_rubble_debris", "i_urns" },
        dais = "i_dais", brazier = "i_brazier", stair = "i_spiral", tablet = "i_quipu", ferry = "i_condor", coin = "i_corn",
        ways = {
            { site = "i_gate", name = "The bridge of the sun", hole = { 14, 27 }, wide = 5, node = { 2, 1 }, big = true, guard = { "inca", 9, 17, 14 } },
            { site = "i_huaca_open", name = "A holy stone, its lid moved", hole = { 3, 3 }, wide = 0, node = { 0, 3 } },
            { site = "i_fall_open", name = "Cut stone behind a waterfall", hole = { 5, 5 }, wide = 3, node = { 4, 3 } },
            { site = "i_mine_open", name = "A mine somebody opened", hole = { 4, 5 }, wide = 3, node = { 1, 4 } },
        },
        champion = "The Sapa and his guard", champions = { "sapa", "sunpriest", "slinger", "slinger", "clubman", "clubman", "spearman", "spearman" },
        words = {
            enter = "Four cold sun bowls stand round the last chest. Each task down here lights one.",
            guard = "The Sapa is dust for good.",
            names = { "Knotted cords: a golden knot for each harvest. Read the most knots first.", "Knotted cords: a golden knot for each harvest. Read the fewest first." },
            name = "A knotted cord. Right click: read it", stone = "Knotted cord", wrong = "Out of turn. The cords pull tight.",
            flame = "The sun's fire. Right click: take it along, and be quick", bowl = "A cold sun bowl. It waits for the sun's fire", fire = "Sun's fire", cold = "Cold sun bowl",
            coin = "An ear of golden maize. Right click: take it", token = "Golden maize", ferry = "The Condor waits, his wings half open. He wants three ears of golden maize", keeper = "The Condor",
            tokens = "ears of maize for the Condor", paid = "The Condor bows his head.",
            chest = "The last chest",
        },
    },
    desert = {
        name = "The House of Millions of Years", door = "The buried king", people = "egypt", foe = "mummy", soil = "sand", top = "sand", bumps = 7,
        wall = "egypt_stone", floor = "egypt_stone", deep_wall = "egypt_stone", deep_floor = "sand", shaft = "egypt_stone",
        niche = "e_niche", arch = "e_arch", lamp = "e_lamp", ring = "e_sunboat", pillar = "e_hall_pillar", tomb = "e_tomb", idol = "e_anubis", clutter = { "e_jars", "e_debris", "e_jars" },
        brazier = "e_brazier", stair = "e_spiral", tablet = "e_stela", ferry = "e_weigher", coin = "e_scarab",
        ways = {
            { site = "e_face", name = "The buried king", hole = { 14, 15 }, wide = 5, node = { 2, 1 }, big = true, guard = { "egypt", 9, 17, 6 } },
            { site = "e_pillar_open", name = "A slab in a pillar's shadow", hole = { 8, 5 }, wide = 0, node = { 0, 3 } },
            { site = "e_oasis_dry", name = "An oasis without water", hole = { 7, 7 }, wide = 3, node = { 4, 3 } },
            { site = "e_cart_open", name = "A door behind a broken cart", hole = { 6, 5 }, wide = 3, node = { 1, 4 } },
        },
        champion = "The Pharaoh and his priest", champions = { "embalmer", "pharaoh", "tombguard", "tombguard", "mummy", "mummy", "bowman", "mummy" },
        words = {
            enter = "Four cold fire bowls stand round the last chest. Each task down here lights one.",
            guard = "The Pharaoh lies still for good.",
            names = { "Stones of the kings: a stroke for each year on the throne. Read the longest reign first.", "Stones of the kings: a stroke for each year on the throne. Read the shortest reign first." },
            name = "A king's stone. Right click: say his name", stone = "King's stone", wrong = "Out of turn. Sand runs from the ceiling.",
            flame = "The lamp of the sun boat. Right click: take its flame along, and be quick", bowl = "A cold fire bowl. It waits for the flame of the sun boat", fire = "Flame of the sun boat", cold = "Cold fire bowl",
            coin = "A blue scarab. Right click: take it", token = "Scarab", ferry = "The Weigher holds one empty scale. He wants three scarabs in it", keeper = "The Weigher of Hearts",
            tokens = "scarabs for the Weigher", paid = "The scales stand level.",
            chest = "The last chest",
        },
    },
    tundra = {
        name = "The Hall of the Slain", door = "The ship in the ice", people = "norse", foe = "draugr", soil = "snow", top = "snow", bumps = 6,
        wall = "menhir_dark", floor = "city_planks", deep_wall = "glacier", deep_floor = "norse_wood", shaft = "menhir_dark",
        niche = "n_niche", arch = "n_arch", lamp = "n_lamp", ring = "n_wheel", pillar = "n_post", tomb = "n_tomb", idol = "n_god", clutter = { "n_goods", "n_debris", "n_goods" },
        brazier = "n_brazier", stair = "n_spiral", tablet = "n_tablet", ferry = "n_ferry", coin = "n_armring",
        ways = {
            { site = "n_ship", name = "The ship in the ice", hole = { 14, 12 }, wide = 5, node = { 2, 1 }, big = true, guard = { "norse", 9, 17, 4 }, deck = { "norse", { "huntsman", "huntsman", "huntsman" }, 21, 14.5, 4 } },
            { site = "n_house_open", name = "A trapdoor by a cold hearth", hole = { 10, 4 }, wide = 0, node = { 0, 3 } },
            { site = "n_fishing_open", name = "A fishing hole cut too neatly", hole = { 6, 6 }, wide = 3, node = { 4, 3 } },
            { site = "n_melt_open", name = "A stone where no snow lies", hole = { 5, 5 }, wide = 3, node = { 1, 4 } },
        },
        champion = "The Jarl and his crew", champions = { "jarl", "berserker", "berserker", "shieldman", "shieldman", "huntsman", "huntsman", "draugr" },
        words = {
            enter = "Four cold fire bowls stand round the last chest. Each task down here lights one.",
            guard = "The Jarl will not rise again.",
            names = { "Stones of the jarls: a stroke for each winter they ruled. Read the longest reign first.", "Stones of the jarls: a stroke for each winter they ruled. Read the shortest reign first." },
            name = "A jarl's stone. Right click: say his name", stone = "Jarl's stone", wrong = "Out of turn. Ice cracks in the walls.",
            flame = "The fire of the long night. Right click: take its flame along, and be quick", bowl = "A cold fire bowl. It waits for the fire of the long night", fire = "Fire of the long night", cold = "Cold fire bowl",
            coin = "An arm ring of gold. Right click: take it", token = "Arm ring", ferry = "She holds out her hand. Three arm rings for the passage", keeper = "The Ferrywoman",
            tokens = "arm rings for the Ferrywoman", paid = "She nods. The way is paid.",
            chest = "The last chest",
        },
    },
}

-- What lives at a way in, by its `life`: { wake(p) once it stands, sleep(p) before it goes } (volcano.luau adds its own).
M.LIFE = {}

M.LOOT = { { "gold", 10, 18, 1 }, { "gold_bar", 1, 2, 1 }, { "starstone", 5, 9, 1 }, { "ingot", 12, 20, 1 }, { "glowshard", 8, 14, 1 }, { "crystal", 4, 8, 1 }, { "tonic", 3, 5, 1 }, { "bread", 3, 6, 0.8 } }
places.LOOT.deep = { { "gold", 3, 7, 1 }, { "ingot", 2, 4, 0.8 }, { "tonic", 1, 2, 0.7 }, { "glowshard", 2, 4, 0.6 }, { "starstone", 1, 1, 0.25 } }

-- day(); start(): x, z where this world begins; ground, free: as for places; hint(p, text, s);
-- playing(q); calm(); spill(item, n, pos, k); chest(x, y, z, turn, key, loot, true);
-- reward(p): somebody who was there when the last chest opened; lift(inside, to): what the dead left inside comes up.
local host = {}
function M.setup(h)
    host = h
end

M.on = false
local doors = {} -- land:square -> what stands now
M.doors = doors
local turn = 0 -- goes up when the world is closed: work for the old one stops

local ran, seen = 0, game.time() -- seconds this server has run (kept with the players: see text and read)
game.every(5, function()
    ran, seen = ran + game.time() - seen, game.time()
end)

function M.text()
    return if on_server then tostring(math.floor(ran)) else nil
end

function M.read(text)
    ran = math.max(ran, tonumber(text) or 0)
end

local skipped = 0 -- weeks the developer menu went on
function M.week()
    return 1 + skipped + (if on_server then ran // (WEEK * 86400) else (host.day() - 1) // WEEK)
end

-- How long until all of it is new.
local function left()
    local days = if on_server then math.ceil(WEEK - ran / 86400 % WEEK) else WEEK - (host.day() - 1) % WEEK
    return if days <= 1 then "It falls in within a day" else "It falls in after " .. days .. " days"
end

local function rng(seed)
    local s = seed % 2147483647
    return function(a, b)
        s = (s * 48271 + 11) % 2147483647
        local v = s / 2147483647
        if a then
            return a + math.floor(v * ((b or a) - a + 1))
        end
        return v
    end
end

local function centre(D, i, k)
    return D.x + FIRST + NODE * i, D.z + FIRST + NODE * k
end

-- Is this place inside the deep (or in one of its shafts)?
local function within(D, pos, more)
    more = more or 0
    return pos.x >= D.x - more and pos.x < D.x + WIDE + more and pos.z >= D.z - more and pos.z < D.z + WIDE + more and pos.y >= D.y2 - 2 and pos.y < D.y1 + 8
end

function M.at(pos)
    for _, D in doors do
        if D.built and within(D, pos) then
            return D
        end
    end
    return nil
end

---------------------------------------------------------------- where the doors are

local function site_of(way, x, y, z)
    local s = places.SITES[way.site]
    local cx, cz = x + FIRST + NODE * way.node[1], z + FIRST + NODE * way.node[2]
    local half = math.max(way.wide, 1) // 2
    local ox, oz = cx - half - way.hole[1], cz - half - way.hole[2]
    return places.site(way.site, ox + s[1] / 2, y, oz + s[2] / 2, 0)
end

local of = lands.of

-- A square whose ways in all find level ground, or nil.
local function look(L, id, x, z, breathe)
    local mid = { x + WIDE / 2, z + WIDE / 2 }
    if of(mid[1], mid[2]) ~= id or not host.free(mid[1], mid[2]) then
        return nil
    end
    local sites, low = {}, 1e9
    for i, way in L.ways do
        local p = site_of(way, x, 0, z)
        local x0, z0, x1, z1 = places.bounds(p, 3)
        for _, c in { { x0, z0 }, { x1, z0 }, { x0, z1 }, { x1, z1 }, { p.x, p.z } } do
            if (way.big and of(c[1], c[2]) ~= id) or not host.free(c[1], c[2]) then
                return nil
            end
        end
        breathe()
        local y, bumps, least = places.level(p.x, p.z, p.w, p.d, breathe)
        if not y or least < 2 or bumps > (L.bumps or 3) or land.touched(x0, z0, x1, z1) then
            return nil
        end
        for _, out in if way.front then { 2.5, 5, 8 } else {} do
            local h = host.ground(p.x, z0 + 3 - out)
            if not h or h > y + 1 or h < y - 2 then
                return nil
            end
        end
        p.y, p.way = y, way
        p.kind = if way.pits then { pits = way.pits } else nil
        sites[i] = p
        low = math.min(low, y)
    end
    for i = 0, 8 do -- no river's bed, lake or pit comes down to the rooms
        for k = 0, 8 do
            local y = host.ground(math.floor(x + WIDE * i / 8) + 0.5, math.floor(z + WIDE * k / 8) + 0.5)
            if not y or y < low - 6 then
                return nil
            end
        end
        breathe()
    end
    return sites, low
end

-- The squares are counted from where the world begins. In the first one the door is near the start.
local function find(id, cx, cz, era, breathe)
    local L = M.LANDS[id]
    local sx, sz = host.start()
    local r = rng(math.floor(sx) * 131 + math.floor(sz) * 17 + era * 7919 + #id * 101 + cx * 9176 + cz * 6121)
    local first = cx == 0 and cz == 0
    for try = 1, 1500 do -- (the later ones only count where the land is this one: some lands are a small part of a square)
        local a, d = r() * math.pi * 2, 110 + r() * (if try < 130 then 260 elseif try <= 260 then 520 else 890)
        local x, z = math.floor(sx + math.cos(a) * d - WIDE / 2), math.floor(sz + math.sin(a) * d - WIDE / 2)
        if not first then
            x = math.floor(sx + (cx + (a / math.pi / 2 - 0.5) * 0.9) * CELL - WIDE / 2)
            z = math.floor(sz + (cz + (r() - 0.5) * 0.9) * CELL - WIDE / 2)
        end
        local far = math.sqrt((x + WIDE / 2 - sx) ^ 2 + (z + WIDE / 2 - sz) ^ 2)
        if far > 95 and (try <= 260 or of(x + WIDE / 2, z + WIDE / 2) == id) then
            local sites, low = look(L, id, x, z, breathe)
            if sites then
                return { id = id, key = id .. ":" .. cx .. ":" .. cz, L = L, era = era, x = x, z = z, sites = sites, y1 = low - DOWN, y2 = low - DOWN - DEEP, try = try }
            end
        end
        breathe()
    end
    return nil
end

---------------------------------------------------------------- the plan of a day

local WAYS4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- rooms by "i,k", and what joins them. keep: the places that must be there.
local function maze(r, keep, share)
    local rooms, joins, edge = {}, {}, {}
    local function add(i, k)
        rooms[i .. "," .. k] = { i = i, k = k, half = r(3, 5), ways = {} }
        for _, w in WAYS4 do
            local a, b = i + w[1], k + w[2]
            if a >= 0 and a <= 4 and b >= 0 and b <= 4 then
                table.insert(edge, { i, k, a, b })
            end
        end
    end
    add(2, 2)
    local spare = {}
    while #edge > 0 do
        local e = table.remove(edge, r(1, #edge))
        if not rooms[e[3] .. "," .. e[4]] then
            table.insert(joins, e)
            add(e[3], e[4])
        else
            table.insert(spare, e)
        end
    end
    -- some of the blind ends are never dug
    for _ = 1, 3 do
        for key, room in table.clone(rooms) do
            local n, only = 0, nil
            for at, j in joins do
                if j[1] .. "," .. j[2] == key or j[3] .. "," .. j[4] == key then
                    n, only = n + 1, at
                end
            end
            if n == 1 and not keep[key] and r() < share then
                rooms[key] = nil
                table.remove(joins, only)
            end
            room.n = n
        end
    end
    local extra = 0
    for _, e in spare do -- and some ways go round
        if extra < 4 and rooms[e[1] .. "," .. e[2]] and rooms[e[3] .. "," .. e[4]] and r() < 0.14 then
            table.insert(joins, e)
            extra += 1
        end
    end
    return rooms, joins
end

-- Everything of a day: rooms of both floors with what is in them.
local function plan(D, day)
    local r = rng(D.x * 31 + D.z * 7 + day * 6007 + 5)
    for _ = 1, 4 do -- the first ones of neighbouring seeds are alike
        r()
    end
    local keep1, keep2 = { ["2,2"] = true }, { ["2,2"] = true }
    for _, p in D.sites do
        keep1[p.way.node[1] .. "," .. p.way.node[2]] = true
    end
    local corners = { "0,0", "4,0", "0,4", "4,4" }
    local odd = day % 2 * 2 -- never the same corner and hall two weeks running
    local last = corners[r(1, 2) + odd]
    local hall = ({ "2,0", "0,2", "4,2", "2,4" })[r(1, 2) + odd]
    keep2[last], keep2[hall] = true, true
    local floors = {}
    for f, keep in { keep1, keep2 } do
        local rooms, joins = maze(r, keep, if f == 1 then 0.55 else 0.7)
        local list = {}
        for key, room in rooms do
            room.key, room.f = key, f
            room.x, room.z = centre(D, room.i, room.k)
            room.y = if f == 1 then D.y1 else D.y2
            table.insert(list, room)
        end
        table.sort(list, function(a, b)
            return a.key < b.key
        end)
        floors[f] = { rooms = rooms, joins = joins, list = list }
    end
    for _, p in D.sites do
        local room = floors[1].rooms[p.way.node[1] .. "," .. p.way.node[2]]
        room.role, room.way, room.half = "way", p, 4
    end
    for f = 1, 2 do
        floors[f].rooms["2,2"].role, floors[f].rooms["2,2"].half = "stair", 5
    end
    local chest, guard = floors[2].rooms[last], floors[2].rooms[hall]
    chest.role, chest.half, guard.role, guard.half = "chest", 6, "guard", 7
    -- the rest of the tasks, each in rooms that are still free
    local free = { {}, {} }
    for f = 1, 2 do
        for _, room in floors[f].list do
            if not room.role then
                table.insert(free[f], room)
            end
        end
    end
    local function take(f)
        local from = if #free[f] > 0 then free[f] else free[3 - f]
        return if #from > 0 then table.remove(from, r(1, #from)) else nil
    end
    -- the flame, and the bowl it must be carried to: far apart, on one floor
    local best, a, b = -1, nil, nil
    for _, u in free[1] do
        for _, v in free[1] do
            local d = math.abs(u.i - v.i) + math.abs(u.k - v.k)
            if d > best and d <= 5 then
                best, a, b = d, u, v
            end
        end
    end
    if a and b and a ~= b then
        a.role, b.role = "flame", "bowl"
        for _, x in { a, b } do
            table.remove(free[1], table.find(free[1], x))
        end
    end
    local names = take(2)
    if names then
        names.role, names.half = "names", 5
    end
    local ferry = take(1)
    if ferry then
        ferry.role = "ferry"
    end
    for n = 1, 3 do
        local room = take(if n == 3 then 2 else 1) or floors[1].list[n]
        room.coin = true
        room.role = room.role or "tomb"
    end
    for f = 1, 2 do
        for n, room in free[f] do
            room.role = "tomb"
            room.hoard = n <= 2
        end
        for _, room in floors[f].list do
            if room.role == "tomb" or room.role == "names" or room.role == "ferry" then
                if r() < 0.72 then
                    room.dead = if f == 1 then r(2, 3) else r(3, 4)
                end
            end
        end
    end
    return { floors = floors, r = r, guard = guard, chest = chest, order = r(1, 2) }
end

---------------------------------------------------------------- digging

local function box(list, x0, y0, z0, x1, y1, z1, material)
    table.insert(list, { min = { x = x0, y = y0, z = z0 }, max = { x = x1, y = y1, z = z1 }, material = material })
end

local function volume(D, material)
    local list = {}
    for i = 0, 1 do
        for k = 0, 1 do
            box(list, D.x + i * WIDE / 2, D.y2 - 3, D.z + k * WIDE / 2, D.x + (i + 1) * WIDE / 2, D.y1 + 7, D.z + (k + 1) * WIDE / 2, material)
        end
    end
    return list
end

-- The stones and the air of one floor: { shells and floors }, { what is dug out }
local function dig(D, P, f)
    local L, floor = D.L, P.floors[f]
    local solid, air = {}, {}
    local wall, ground = if f == 1 then L.wall else L.deep_wall, if f == 1 then L.floor else L.deep_floor
    for _, m in floor.list do
        local h, tall = m.half, if m.half > 5 then 6 else 5
        box(solid, m.x - h - 1, m.y - 1, m.z - h - 1, m.x + h + 2, m.y + tall + 1, m.z + h + 2, wall)
        box(air, m.x - h, m.y, m.z - h, m.x + h + 1, m.y + tall, m.z + h + 1, nil)
        box(air, m.x - h, m.y - 1, m.z - h, m.x + h + 1, m.y, m.z + h + 1, ground)
    end
    for _, j in floor.joins do
        local a, b = floor.rooms[j[1] .. "," .. j[2]], floor.rooms[j[3] .. "," .. j[4]]
        if a.i + a.k > b.i + b.k then
            a, b = b, a
        end
        local x0, z0, x1, z1
        if a.k == b.k then
            x0, z0, x1, z1 = a.x + a.half + 1, a.z - 1, b.x - b.half, a.z + 2
            table.insert(a.ways, 1)
            table.insert(b.ways, 3)
            box(solid, x0, a.y - 1, z0 - 1, x1, a.y + 5, z1 + 1, wall)
        else
            x0, z0, x1, z1 = a.x - 1, a.z + a.half + 1, a.x + 2, b.z - b.half
            table.insert(a.ways, 2)
            table.insert(b.ways, 4)
            box(solid, x0 - 1, a.y - 1, z0, x1 + 1, a.y + 5, z1, wall)
        end
        box(air, x0, a.y, z0, x1, a.y + 4, z1, nil)
        box(air, x0, a.y - 1, z0, x1, a.y, z1, ground)
    end
    return solid, air
end

-- Lava a step below the floor. In the small rooms a cross of paths and the middle stay; in the great ones the
-- middle is an island with four bridges; along some passages the floor is two metres wide.
local function flood(P, f)
    local floor, list = P.floors[f], {}
    local function pit(x0, z0, x1, z1, y)
        box(list, x0, y - 3, z0, x1, y - 2, z1, "basalt")
        box(list, x0, y - 2, z0, x1, y - 1, z1, "lava")
        box(list, x0, y - 1, z0, x1, y, z1, nil)
    end
    for _, m in floor.list do
        local h, great = m.half, m.role == "guard" or m.role == "chest" or m.role == "names"
        if m.role == "way" or m.role == "stair" or h < 4 then
            continue
        end
        m.lava = if great then "moat" else "cross"
        local a, b = if great then (if h > 6 then h - 2 else h - 1) else 2, if great then h - 1 else h
        for dx = -b, b do
            local from = nil
            for dz = -b, b + 1 do
                local u, v = math.abs(dx), math.abs(dz)
                local far, near = math.max(u, v), math.min(u, v)
                local on = dz <= b and near >= 2 and (if great then far >= a and not (u == h - 2 and v == h - 2) else far >= 3)
                if on and not from then
                    from = dz
                elseif from and not on then
                    pit(m.x + dx, m.z + from, m.x + dx + 1, m.z + dz, m.y)
                    from = nil
                end
            end
        end
    end
    for n, j in floor.joins do
        local a, b = floor.rooms[j[1] .. "," .. j[2]], floor.rooms[j[3] .. "," .. j[4]]
        if a.i + a.k > b.i + b.k then
            a, b = b, a
        end
        local s = if (n + a.i) % 2 == 0 then -1 else 1
        if (n + a.k) % 3 == 0 then
            continue
        elseif a.k == b.k then
            pit(a.x + a.half + 2, a.z + s, b.x - b.half - 1, a.z + s + 1, a.y)
        else
            pit(a.x + s, a.z + a.half + 2, a.x + s + 1, b.z - b.half - 1, a.y)
        end
    end
    return list
end

-- A piece of `w` x `d` metres with its corner at x, z, turned by quarters.
local function put(list, model, x, y, z, w, d, quarter)
    quarter = (quarter or 0) % 4
    if quarter % 2 == 1 then
        w, d = d, w
    end
    table.insert(list, { model, { x = x + w / 2, y = y, z = z + d / 2 }, quarter * 90 })
end

-- One side of a room: 1 +x, 2 +z, 3 -x, 4 -z. along: metres from the middle, out: 0 in the wall, 1 the first metre before it.
-- Returns the corner of a piece `wide` along the wall and one metre deep, and the turn that has it look into the room.
local function side(m, s, along, out, wide)
    local h = m.half
    if s == 1 then
        return m.x + h + 1 - out, m.z + along, 1
    elseif s == 3 then
        return m.x - h - 1 + out, m.z + along, 3
    elseif s == 2 then
        return m.x + along, m.z + h + 1 - out, 2
    end
    return m.x + along, m.z - h - 1 + out, 0
end

local function relic(D, what, model, pos, o)
    o = o or {}
    local id = game.spawn({ kind = "relic", name = o.name, pos = pos, model = model, yaw = o.yaw, hover = o.hover, scale = o.scale, size = o.size or { x = 1, y = 1.8, z = 1 }, props = { what = what, n = o.n, land = D.key } })
    if id then
        D.relics[id] = { what = what, n = o.n, about = o.about, pos = pos, room = o.room }
    end
    return id
end

-- What stands in a room. Stamps go into `list`, holes for niches into `holes`.
local function furnish(D, P, m, list, holes)
    local L, r = D.L, P.r
    local open = {}
    for _, s in m.ways do
        open[s] = true
    end
    local h = m.half
    for s = 1, 4 do
        if open[s] then
            -- the way out of the room has its arch in the wall
            local x, z, t = side(m, s, -2, 0)
            put(list, L.arch, x, m.y, z, 5, 1, t)
        end
        -- niches with their dead, left and right of the middle
        for _, along in if h >= 4 then { -h, h - 2 } else {} do
            if r() < 0.75 and (h >= 5 or not open[s] or math.abs(along) >= 4 or along >= 2) and not (open[s] and h < 5) then
                local x, z, t = side(m, s, along, 0)
                local w, d = 3, 1
                if t % 2 == 1 then
                    w, d = 1, 3
                end
                box(holes, x, m.y, z, x + w, m.y + 3, z + d, nil)
                put(list, L.niche, x, m.y, z, 3, 1, t)
            end
        end
        if not open[s] or h >= 5 then
            local x, z, t = side(m, s, if open[s] then -3 else 0, 1)
            put(list, L.lamp, x, m.y + 2, z, 1, 1, t)
        elseif r() < 0.6 then
            local x, z, t = side(m, s, 2, 1)
            put(list, L.lamp, x, m.y + 2, z, 1, 1, t)
        end
    end
    -- where its people throw from: a high place in two corners, a step before it
    local dais = L.dais and h >= 4 and m.role ~= "stair" and m.role ~= "tomb"
    if dais then
        put(list, L.dais, m.x + h - 2, m.y, m.z - h, 3, 3, 0)
        put(list, L.dais, m.x - h, m.y, m.z + h - 2, 3, 3, 2)
    end
    if h >= 5 and m.role ~= "stair" then
        for _, c in if dais then { { -1, -1 }, { 1, 1 } } else { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
            put(list, L.pillar, m.x + c[1] * (h - 2), m.y, m.z + c[2] * (h - 2), 1, 1, 0)
        end
    end
    if h >= 5 and m.role ~= "stair" then
        put(list, L.ring, m.x - 1, m.y + (if h > 5 then 4 else 3), m.z - 1, 3, 3, 0)
    end
    -- the corners are not empty
    for _, c in { { -1, -1, 0 }, { 1, 1, 2 } } do
        if r() < 0.6 and not (L.lava and m.lava == "cross") then
            local model = L.clutter[r(1, #L.clutter)]
            local big = string.find(model, "_debris$") ~= nil
            local x, z = if c[1] < 0 then m.x - h else m.x + h - 1, if c[2] < 0 then m.z - h else m.z + h
            put(list, model, x, m.y, if c[2] < 0 then z else z - (if big then 1 else 0), 2, if big then 2 else 1, c[3])
        end
    end
    local mid = { x = m.x + 0.5, y = m.y, z = m.z + 0.5 }
    if m.role == "tomb" then
        if not m.coin and not m.hoard then
            put(list, L.tomb, m.x - 2, m.y, m.z - 1, 2, 3, 0)
            put(list, L.tomb, m.x + 1, m.y, m.z - 1, 2, 3, 2)
        else
            put(list, L.tomb, m.x - 1, m.y, m.z - 2, 2, 3, 1)
        end
    elseif m.role == "guard" then
        for _, a in { -4, 4 } do
            put(list, L.idol, m.x + a, m.y, m.z - h, 1, 1, 0)
            put(list, L.idol, m.x + a, m.y, m.z + h, 1, 1, 2)
        end
    end
    if m.hoard then
        m.box = { m.x, m.y, m.z + 1 }
    end
    return mid
end

-- The things one can use, once the stones stand.
local function relics(D, P)
    local L, W = D.L, D.L.words
    local coins = 0
    for f = 1, 2 do
        for _, m in P.floors[f].list do
            local mid = { x = m.x + 0.5, y = m.y + 0.02, z = m.z + 0.5 }
            if m.role == "names" then
                local n = { 1, 2, 3, 4 }
                for i = 4, 2, -1 do
                    local k = P.r(1, i)
                    n[i], n[k] = n[k], n[i]
                end
                for i, k in n do
                    relic(D, "name", (L.tablet or "c_tablet") .. k, { x = mid.x + (i - 2.5) * 1.6, y = mid.y, z = mid.z }, { n = k, about = W.name, name = W.stone or "Name stone", yaw = 0, room = m })
                end
                D.names = { next = if P.order == 1 then 4 else 1, by = if P.order == 1 then -1 else 1, room = m }
            elseif m.role == "flame" then
                relic(D, "flame", L.brazier .. "_on", mid, { about = W.flame, name = W.fire or "Undying flame", room = m })
            elseif m.role == "bowl" then
                D.bowl = relic(D, "bowl", L.brazier, mid, { about = W.bowl, name = W.cold or "Cold bowl", room = m })
            elseif m.role == "ferry" then
                relic(D, "ferry", L.ferry or "c_ferryman", mid, { about = W.ferry, name = W.keeper or "The ferryman", size = { x = 1.6, y = 2.8, z = 1.6 }, room = m })
            elseif m.role == "chest" then
                D.chest = relic(D, "chest", "i_chest", mid, { about = W.chest, name = W.chest, size = { x = 1.2, y = 1.1, z = 1.2 }, scale = 1.25, room = m })
            end
            if m.coin then
                coins += 1
                relic(D, "coin", L.coin or "c_coin", { x = m.x + 0.5 + (if m.role == "tomb" then 2 else 0), y = m.y + 0.5, z = m.z + 2.5 }, { about = W.coin, name = W.token or "Coin", hover = true, size = { x = 0.8, y = 0.8, z = 0.8 }, room = m })
            end
            if m.box then
                host.chest(m.box[1], m.box[2], m.box[3], 0, "d" .. D.key .. D.day .. m.key .. f, "deep", true)
            end
        end
    end
    D.coins = 0
end

local BRAZIERS = { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } }

-- Those who live at the ways in: up when all stands, gone before it goes.
local function lives(D, up)
    for _, p in D.sites do
        local life = p.way and M.LIFE[p.way.life]
        if life and (p.awake or false) ~= up then
            p.awake = up
            if up then
                life.wake(p)
            else
                life.sleep(p)
            end
        end
    end
end

local function let_go(D)
    for id in D.relics or {} do
        if game.entity(id) then
            game.remove(id)
        end
    end
    D.relics = {}
    for _, b in D.bands or {} do
        warbands.remove(b)
    end
    D.bands = {}
    D.carry, D.names, D.bowl, D.chest = nil, nil, nil, nil
end

-- Lay the whole of a week (`day` in here is the number of the week). The doors are there already (or not: first).
local function build(D, day, first)
    D.busy, D.ready = true, false
    D.day, D.lit, D.opened, D.doom, D.met = day, {}, nil, nil, {}
    let_go(D)
    local mine = turn
    local P = plan(D, day)
    D.P = P
    local stamps, holes = {}, {}
    local L = D.L
    local pieces = {}
    local function drip(list)
        return function(breathe)
            while #list > 0 do
                for _ = 1, 24 do
                    local s = table.remove(list)
                    if not s then
                        break
                    end
                    game.stamp(s[1], s[2], s[3])
                end
                breathe(true)
            end
        end
    end
    table.insert(pieces, function()
        land.wipe(D.x - 1, D.y2 - 3, D.z - 1, D.x + WIDE + 1, D.y1 + 8, D.z + WIDE + 1)
        game.edits(volume(D, "rock"))
    end)
    if first then
        for _, p in D.sites do
            table.insert(pieces, function()
                places.lay(p)
            end)
        end
        table.insert(pieces, function(breathe)
            while land.waiting() > 0 do
                breathe(true)
            end
        end)
    end
    for f = 1, 2 do
        local solid, air
        table.insert(pieces, function()
            for _, m in P.floors[f].list do
                m.ways = {}
            end
            solid, air = dig(D, P, f)
            game.edits(solid)
        end)
        table.insert(pieces, function()
            game.edits(air)
        end)
        table.insert(pieces, function()
            local list = if L.lava then flood(P, f) else {}
            for i = 1, #list, 900 do -- (1000 at a time is what the engine takes)
                game.edits(table.move(list, i, math.min(i + 899, #list), 1, {}))
            end
        end)
    end
    table.insert(pieces, function()
        table.clear(stamps)
        table.clear(holes)
        for f = 1, 2 do
            for _, m in P.floors[f].list do
                furnish(D, P, m, stamps, holes)
            end
        end
        -- the shafts: from each way in down to the upper floor, and from there to the lower
        local list = {}
        local mx, mz = centre(D, 2, 2)
        local shafts = { { mx - 2, mz - 2, 5, D.y2, D.y1 } }
        for _, p in D.sites do
            local w = math.max(p.way.wide, 1)
            local x, z = places.out(p, p.way.hole[1], p.way.hole[2])
            table.insert(shafts, { math.floor(x), math.floor(z), w, D.y1, p.y, p.way.wide == 0 })
        end
        for _, s in shafts do
            local x, z, w, y0, y1, drop = table.unpack(s)
            local from = y0 + 5
            box(list, x - 1, from, z - 1, x + w + 1, y1 - 1, z + w + 1, L.shaft)
            box(list, x, y0, z, x + w, y1 + (if drop then 1 else 0), z + w, nil)
            if drop then -- into water
                box(list, x - 1, y0 - 3, z - 1, x + 2, y0, z + 2, L.shaft)
                box(list, x - 1, y0 - 2, z - 1, x + 2, y0, z + 2, "water")
            else
                for k = 0, y1 - y0 - 1 do
                    put(stamps, L.stair .. w .. "_" .. (k + 400 - (y1 - y0)) % 4, x, y0 + k, z, w, w, 0)
                end
            end
        end
        for _, h in holes do
            table.insert(list, h)
        end
        game.edits(list)
        local c = P.chest
        for _, b in BRAZIERS do
            put(stamps, L.brazier, c.x + b[1], c.y, c.z + b[2], 1, 1, 0)
        end
    end)
    table.insert(pieces, drip(stamps))
    table.insert(pieces, function()
        relics(D, P)
        D.built, D.busy, D.ready = true, nil, true
        lives(D, true)
    end)
    steps.run(function()
        return turn == mine and not D.gone
    end, pieces)
end

local function erase(D)
    let_go(D)
    lives(D, false)
    if D.built or D.busy then
        land.wipe(D.x - 1, D.y2 - 3, D.z - 1, D.x + WIDE + 1, D.y1 + 8, D.z + WIDE + 1)
        game.edits(volume(D, "rock"))
        for _, p in D.sites do
            local w = math.max(p.way.wide, 1)
            local x, z = places.out(p, p.way.hole[1], p.way.hole[2])
            land.box({ x = math.floor(x) - 1, y = D.y1, z = math.floor(z) - 1 }, { x = math.floor(x) + w + 1, y = p.y, z = math.floor(z) + w + 1 }, "rock")
            local x0, z0, x1, z1 = places.bounds(p, 0)
            land.wipe(x0, p.y - 3, z0, x1, p.y + 20, z1)
            places.erase(p, D.L.top, D.L.soil)
        end
    end
    D.gone = true
end

---------------------------------------------------------------- the tasks

M.TASKS = { "guard", "names", "flame", "coins" }

local function all_inside(D, fn)
    for _, q in kit.players() do
        if within(D, q.pos, 4) then
            fn(q)
        end
    end
end

local function task_done(D, what, p)
    if D.lit[what] or not D.P then
        return
    end
    D.lit[what] = true
    local n = 0
    for _ in D.lit do
        n += 1
    end
    local c = D.P.chest
    local b = BRAZIERS[table.find(M.TASKS, what)]
    local list = {}
    put(list, D.L.brazier .. "_on", c.x + b[1], c.y, c.z + b[2], 1, 1, 0)
    land.stamp(list[1][1], list[1][2], 0)
    flair.effect("fire_burst", { x = c.x + b[1] + 0.5, y = c.y + 1.4, z = c.z + b[2] + 0.5 })
    all_inside(D, function(q)
        kit.message(q.id, ({ "The first brazier burns.", "The second brazier burns.", "The third brazier burns.", "All four braziers burn. The last chest is open." })[n], 5)
        sound.to(q.id, "goal", 0.4)
    end)
    if what == "names" or what == "coins" then
        flair.effect("holy_aura", game.entity(p).pos)
    end
end

local function count_lit(D)
    local n = 0
    for _ in D.lit do
        n += 1
    end
    return n
end

local function raise_at(D, m, n)
    table.insert(D.bands, warbands.band(D.L.people, { x = m.x + 0.5, y = m.y + 0.1, z = m.z + 0.5 }, { count = n, guard = true, floor = true, sees = 16, far = 30 }))
end

-- A right click on something of the deep. Returns whether it was one.
function M.use(p, id)
    local e = game.entity(id)
    if not e or e.kind ~= "relic" then
        return false
    end
    local D = doors[e.props.land]
    local it = D and D.relics[id]
    if not it or not D.ready then
        return true
    end
    local W = D.L.words
    if it.what == "name" and not D.lit.names then
        local s = D.names
        if it.n == s.next then
            sound.at("bell", e.pos, 0.2 + 0.05 * it.n)
            flair.effect("holy_hit", { x = e.pos.x, y = e.pos.y + 1.2, z = e.pos.z })
            s.next += s.by
            if s.next == 0 or s.next == 5 then
                task_done(D, "names", p)
            end
        else
            s.next = if s.by < 0 then 4 else 1
            host.hint(p, W.wrong, 4)
            sound.at("shade_rise", e.pos, 0.5)
            if (s.woken or 0) < 3 then
                s.woken = (s.woken or 0) + 1
                raise_at(D, { x = s.room.x, y = s.room.y, z = s.room.z + 3 }, 2)
            end
        end
    elseif it.what == "flame" and not D.lit.flame then
        D.carry = { p = p, ends = game.time() + 50 }
        sound.at("fire_cast", e.pos, 0.5)
        kit.message(p, "Find " .. (if W.cold then "the " .. string.lower(W.cold) else "the cold bowl") .. " before the flame dies.", 4)
    elseif it.what == "bowl" and not D.lit.flame then
        if D.carry and D.carry.p == p then
            D.carry = nil
            local pos, room = it.pos, it.room
            game.remove(id)
            D.relics[id] = nil
            relic(D, "bowl", D.L.brazier .. "_on", pos, { name = "The bowl burns", room = room })
            flair.effect("fire_burst", { x = pos.x, y = pos.y + 1.4, z = pos.z })
            task_done(D, "flame", p)
        else
            host.hint(p, W.bowl .. ".", 4)
        end
    elseif it.what == "coin" then
        D.coins += 1
        sound.at("coin", e.pos, 0.5)
        game.remove(id)
        D.relics[id] = nil
        all_inside(D, function(q)
            host.hint(q.id, D.coins .. " of 3 " .. (W.tokens or "coins for the ferryman") .. ".", 4)
        end)
    elseif it.what == "ferry" and not D.lit.coins then
        if D.coins >= 3 then
            sound.at("coin", e.pos, 0.6)
            host.hint(p, W.paid or "The ferryman closes his hand.", 4)
            task_done(D, "coins", p)
        else
            host.hint(p, W.ferry .. " (" .. D.coins .. " found).", 5)
        end
    elseif it.what == "chest" then
        local n = count_lit(D)
        if D.opened then
            host.hint(p, "Empty. " .. left() .. ", and is full again.", 4)
        elseif n < 4 then
            host.hint(p, "It does not move. " .. n .. " of 4 braziers burn.", 5)
            sound.at("door_shut", e.pos, 0.3)
        else
            D.opened = true
            sound.at("chest_open", e.pos, 0.6)
            flair.effect("holy_burst", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
            for i, l in D.L.loot or M.LOOT do
                if game.random() < l[4] then
                    host.spill(l[1], game.random(l[2], l[3]), { x = e.pos.x, y = e.pos.y + 1.2, z = e.pos.z }, i)
                end
            end
            all_inside(D, function(q)
                host.reward(q.id, D)
            end)
        end
    end
    return true
end

-- The words for what somebody looks at, or nil.
function M.about(id)
    local e = game.entity(id)
    local D = e and e.kind == "relic" and doors[e.props.land]
    local it = D and D.relics[id]
    if not it then
        return nil
    elseif it.what == "chest" then
        return it.about .. ". " .. count_lit(D) .. " of 4 braziers burn"
    end
    return it.about
end

---------------------------------------------------------------- those below

local function meet(D, now)
    local P = D.P
    for _, q in kit.players() do
        if not host.playing(q) or health.is_dead(q.id) or not within(D, q.pos) then
            continue
        end
        if not D.met[q.id] then
            D.met[q.id] = true
            kit.message(q.id, D.L.name, 4)
            host.hint(q.id, D.L.words.enter .. " " .. left() .. ", and is new again.", 9)
            host.found(q.id, D)
        end
        for f = 1, 2 do
            for _, m in P.floors[f].list do
                local d = math.sqrt((q.pos.x - m.x) ^ 2 + (q.pos.z - m.z) ^ 2)
                if math.abs(q.pos.y - m.y) < 7 and d < 26 and not host.calm() then
                    if m.role == "guard" and not D.lit.guard and not m.band then
                        m.band = warbands.band(D.L.people, { x = m.x + 0.5, y = m.y + 0.1, z = m.z + 0.5 }, {
                            list = D.L.champions, guard = true, floor = true, sees = 13, far = 34, yaw = P.r(0, 3) * 90,
                            gone = function()
                                m.band = nil
                            end,
                            beaten = function(by)
                                if D.P == P then
                                    task_done(D, "guard", by)
                                end
                            end,
                        })
                        table.insert(D.bands, m.band)
                    elseif m.dead and not m.band then
                        m.band = warbands.band(D.L.people, { x = m.x + 0.5, y = m.y + 0.1, z = m.z - 1.5 }, {
                            count = m.dead, guard = true, floor = true, sees = 14, far = 26,
                            gone = function()
                                m.band = nil
                            end,
                        })
                        table.insert(D.bands, m.band)
                    end
                end
                if d < m.half + 0.5 and math.abs(q.pos.y - m.y) < 4 and m.role == "names" and not D.lit.names and now > (m.told or 0) then
                    m.told = now + 60
                    host.hint(q.id, D.L.words.names[P.order], 8)
                end
            end
        end
    end
    if host.calm() and P.guard and not D.lit.guard then -- a peaceful world has no guards
        for _, q in kit.players() do
            if within(D, q.pos) and math.abs(q.pos.y - P.guard.y) < 4 and math.abs(q.pos.x - P.guard.x) < P.guard.half and math.abs(q.pos.z - P.guard.z) < P.guard.half then
                task_done(D, "guard", q.id)
            end
        end
    end
    local c = D.carry
    if c then
        local e = game.entity(c.p)
        if not e or health.is_dead(c.p) or now > c.ends or not within(D, e.pos, 6) then
            D.carry = nil
            if e then
                host.hint(c.p, "The flame is out. Its bowl still burns where you took it.", 5)
                sound.at("puff_fuse", e.pos, 0.3)
            end
        else
            flair.effect("fire_hit", { x = e.pos.x, y = e.pos.y + 1.9, z = e.pos.z })
            host.hint(c.p, "The flame lasts " .. math.ceil(c.ends - now) .. " seconds.", 1.2)
        end
    end
end

-- The guards of the great door.
local function watch(D)
    for _, p in D.sites do
        local g = p.way.guard
        if g and not p.band and p.rest ~= host.day() and not host.calm() then
            local x, z = places.out(p, g[3], g[4])
            for _, q in kit.players() do
                local d = math.sqrt((q.pos.x - x) ^ 2 + (q.pos.z - z) ^ 2)
                if d < 66 and d > 14 and q.pos.y > D.y1 + 8 then
                    p.band = warbands.band(g[1], { x = x, y = p.y, z = z }, {
                        count = g[2], guard = true, yaw = g[5] or -90, sees = 22, far = 38,
                        gone = function()
                            p.band = nil
                        end,
                        beaten = function()
                            p.band, p.rest = nil, host.day()
                        end,
                    })
                    local deck = p.way.deck -- those who stand high up on it
                    if deck then
                        local dx, dz = places.out(p, deck[3], deck[4])
                        local b = warbands.band(deck[1], { x = dx, y = p.y + deck[5], z = dz }, { list = deck[2], guard = true, floor = true, yaw = -90, sees = 22, far = 34 })
                        b.quiet = true
                    end
                    break
                end
            end
        end
    end
end

---------------------------------------------------------------- days

local function anyone(D)
    local n = 0
    all_inside(D, function(q)
        if host.playing(q) then
            n += 1
        end
    end)
    return n > 0
end

local function rumble(D, text)
    all_inside(D, function(q)
        kit.message(q.id, text, 5)
        sound.to(q.id, "quake", 0.6)
        game.shake(q.id, 0.5, 1.2)
    end)
end

-- Up to where one came in: by the great door.
function M.above(D)
    local p = D.sites[1]
    return { x = p.x, y = p.y + 0.1, z = select(2, places.bounds(p, 0)) - 2.5 }
end

local function fall_in(D)
    local up = M.above(D)
    D.falling = true
    all_inside(D, function(q)
        if host.playing(q) and not health.is_dead(q.id) then
            game.damage(q.id, 100000)
        end
    end)
    D.falling = nil
    host.lift(function(pos)
        return within(D, pos, 2)
    end, up)
end

-- Where the after-image of one who dies here gets up: nil if here is no deep, else the place.
function M.grave(pos)
    local D = M.at(pos)
    if D and D.falling then
        return M.above(D)
    end
    return if D then pos else nil
end

local looking = nil -- the door that is being looked for: one at a time

local function seek(key, id, cx, cz, era)
    looking = key
    local mine, got = turn, nil
    steps.run(function()
        return turn == mine
    end, {
        function(breathe)
            got = find(id, cx, cz, era, breathe)
        end,
        function()
            looking = nil
            if got then
                doors[key] = got
                got.relics, got.bands, got.lit, got.met = {}, {}, {}, {}
                for _, p in got.sites do
                    local x0, z0, x1, z1 = places.bounds(p, 4)
                    table.insert(places.blocked, { x0, z0, x1, z1, sites = { p }, of = key })
                end
            else
                doors[key] = { key = key, none = true, era = era, sites = {}, relics = {}, x = 1e9, z = 1e9, y1 = 0, y2 = 0, met = {}, lit = {}, bands = {} }
            end
        end,
    })
end

local function forget(key)
    doors[key] = nil
    for i = #places.blocked, 1, -1 do
        if places.blocked[i].of == key then
            table.remove(places.blocked, i)
        end
    end
end

-- Doors that nobody has looked for yet, in the squares people are in or close to. The nearest square first.
game.every(1, function()
    if not M.on or looking then
        return
    end
    local sx, sz = host.start()
    local best, want = 1e9, nil
    for _, q in kit.players() do
        if host.playing(q) then
            local x, z = (q.pos.x - sx) / CELL, (q.pos.z - sz) / CELL
            for cx = math.floor(x + 0.5) - 1, math.floor(x + 0.5) + 1 do
                for cz = math.floor(z + 0.5) - 1, math.floor(z + 0.5) + 1 do
                    local off = math.max(math.abs(x - cx), math.abs(z - cz)) - 0.5
                    if off < best and off * CELL < SEEK then
                        for id in M.LANDS do
                            local key = id .. ":" .. cx .. ":" .. cz
                            if not doors[key] then
                                best, want = off, { key, id, cx, cz }
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    if want then
        seek(want[1], want[2], want[3], want[4], M.week() // ERA)
    end
end)

local function nearest(D)
    local best = 1e9
    for _, q in kit.players() do
        best = math.min(best, math.sqrt((q.pos.x - D.x - WIDE / 2) ^ 2 + (q.pos.z - D.z - WIDE / 2) ^ 2))
    end
    return best
end

game.every(0.5, function()
    if not M.on then
        return
    end
    local now, day = game.time(), M.week()
    for key, D in table.clone(doors) do
        local d = nearest(D)
        if D.era ~= day // ERA and (d > FAR or D.none) and not D.busy then
            erase(D)
            forget(key)
            continue
        elseif D.none then
            continue
        end
        if not D.built and not D.busy then
            if d < NEAR then
                build(D, day, true)
            end
        elseif D.ready then
            if D.day ~= day and not D.doom then
                if anyone(D) then
                    D.doom, D.told = now + LEAVE, 0
                else
                    host.lift(function(pos)
                        return within(D, pos, 2)
                    end, M.above(D))
                    build(D, day)
                    continue
                end
            end
            if D.doom then
                local left = D.doom - now
                if left <= 0 then
                    fall_in(D)
                    build(D, day)
                    continue
                elseif not anyone(D) then
                    D.doom = nil -- the last one is out: it falls in at once (next time round)
                    continue
                end
                for i, at in { LEAVE, 90, 30, 10 } do
                    if left <= at and D.told < i then
                        D.told = i
                        rumble(D, if i == 1 then "The deep trembles. In three minutes it falls in: get out!" else "The deep falls in in " .. at .. " seconds!")
                    end
                end
            end
            if d < NEAR then
                meet(D, now)
                watch(D)
            end
        end
    end
end)

-- The braziers that burn, for flair.near.
function M.fires(want, players)
    for _, D in doors do
        local c = D.P and D.P.chest
        for i, what in M.TASKS do
            if c and D.lit and D.lit[what] then
                local b = BRAZIERS[i]
                flair.near(want, players, `brazier {D.x} {D.z} {i}`, "lh_hearth", c.x + b[1] + 0.5, c.y + 1.05, c.z + b[2] + 0.5)
            end
        end
    end
end

-- For the developer menu: the nearest one, its last chest, all four braziers lit, and a week gone by.
function M.near(pos, id)
    local best, got = 1e9, nil
    for _, D in doors do
        local d = (D.x + WIDE / 2 - pos.x) ^ 2 + (D.z + WIDE / 2 - pos.z) ^ 2
        if not D.none and d < best and (not id or D.id == id) then
            best, got = d, D
        end
    end
    return got
end
function M.hoard(D)
    for id, it in D.relics do
        local e = it.what == "chest" and game.entity(id)
        if e then
            return e.pos
        end
    end
    return nil
end
function M.light(D, p)
    for _, what in M.TASKS do
        if not D.lit[what] then
            task_done(D, what, p)
        end
    end
end
function M.skip()
    skipped += 1
end

-- Has this land's door near here been looked for, and is none being built right now? (Until then nobody else
-- should dig up its ground, or keep it waiting for its stones.)
function M.settled(id, x, z)
    if not M.on or not M.LANDS[id] then
        return true
    end
    local sx, sz = host.start()
    local cx, cz = (x - sx) / CELL, (z - sz) / CELL
    for _, D in doors do
        if D.busy and D.id == id then
            return false
        end
    end
    return doors[id .. ":" .. math.floor(cx + 0.5) .. ":" .. math.floor(cz + 0.5)] ~= nil
end

-- Every way in there is now, the hidden ones too: for the noses of cats, and for maps.
function M.entrances()
    local list = {}
    for _, D in doors do
        for _, p in D.sites do
            local x, z = places.out(p, p.way.hole[1] + math.max(p.way.wide, 1) / 2, p.way.hole[2] + math.max(p.way.wide, 1) / 2)
            table.insert(list, { pos = { x = x, y = p.y, z = z }, name = p.way.name, big = p.way.big == true, land = D.id })
        end
    end
    return list
end

function M.clear()
    M.on = false
    turn += 1
    for _, D in doors do
        let_go(D)
        lives(D, false)
    end
    table.clear(doors)
    looking = nil
end

return M
