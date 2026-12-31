-- The trees: every way to play grows its own, and there is no level. What a player
-- does fills the bar of the tree it belongs to; a full bar is a point, and points are
-- put into that tree's choices. Doing gives M.CAP points of a tree at most; the rest come
-- from its achievements (feats.luau). Also here: what each kind of land asks before its boss
-- can be woken, and which suits a boss opens.
-- world: none
--
-- To add a tree, add one table to M.LIST (and its name to `tree = ` of its tools in
-- items.luau). Screens, saves and lands follow from that. Ids are saved: never change
-- or reuse one. A choice does something where a script asks M.rank(p, id).

local lands = require("lands")
local kit = require("kit/core")
local saves = require("saves")
local feats = require("feats")
local M = {}

local host = {} -- what the trees need from main.luau

---------------------------------------------------------------- what there is

-- deeds: { id, what is counted, steps }: each step reached fills BONUS of the bar.
-- pairs: two ways side by side; a player goes one of them. { id, name, about, ranks, icon }
-- stats: choices beside the pairs, open from the first point and free of each other; `stats_say` is
-- the line over them. The fighter's are for the new class weapons (classes.luau, `new`): C.stat in combat.luau.
-- drawback: what gets harder the more someone puts into this way of playing, in words. What it
-- does is in the script it belongs to; M.spent and M.earned say how far the tree has come.
-- land: what this way of playing does for a land before its boss: { text, how many }.
M.LIST = {
    {
        id = "fighter", name = "Fighter", color = "#E8705A", icon = "sword",
        about = "Beat creatures, or stand by those who do: whoever is near when one falls has a share.",
        deeds = { { "foes", "Creatures beaten near you", { 10, 50, 200, 600 } }, { "bosses", "Bosses beaten", { 1, 3, 6 } }, { "cities", "Dead cities freed", { 1, 3, 5 } } },
        pairs = {
            { { "skin", "Thick skin", "20 more health", 5 }, { "arm", "Heavy hand", "Weapons and skills do 10% more, healing 6%", 5 } },
            { { "blood", "Second wind", "4 health for each creature that falls near you", 3 }, { "steady", "Steady", "Blows do 5% less", 3 } },
        },
        stats_say = "Stats for the new class weapons (maces, wands and knives): take any of them",
        stats = {
            { "str", "Strength", "Clicks hit 8% harder", 10 },
            { "agi", "Agility", "2% more critical blows", 10 },
            { "int", "Intelligence", "Skills and their healing are 6% stronger", 10 },
            { "spi", "Spirit", "Skills are ready 4% sooner", 10 },
        },
        land = { "Beat creatures here", 12 },
    },
    {
        id = "crafter", name = "Crafter", color = "#E0B04A", icon = "pickaxe",
        about = "Shape the land, and turn what it gives into things.",
        deeds = { { "dug", "Blocks dug", { 50, 250, 1000, 3000 } }, { "ore", "Ores dug", { 10, 50, 200, 500 } }, { "made", "Things made", { 10, 50, 200, 500 } }, { "smelted", "Things smelted", { 10, 50, 200, 500 } } },
        pairs = {
            { { "hands", "Quick hands", "Dig 10% faster", 5 }, { "care", "Careful hands", "12% chance that a tool does not wear", 5 } },
            { { "veins", "Rich veins", "12% chance that an ore drops one more", 3 }, { "spare", "Nothing wasted", "8% chance to make two for the price of one", 3 } },
        },
        stats_say = "Skills of the trade: take any of them",
        stats = {
            { "fires", "Hot fires", "Your kilns work 6% faster", 8 },
            { "coals", "Slow coals", "Fuel lasts 8% longer in your kilns", 8 },
            { "timber", "Straight grain", "5% chance that a log drops one more", 8 },
            { "eye", "Sharp eye", "1% chance that stone hides a lump of coal", 8 },
        },
        land = { "Dig blocks here", 60 },
    },
    {
        id = "builder", name = "Builder", color = "#7FB3E8", icon = "house",
        about = "Build, farm, keep animals and raise a town.",
        drawback = "The bigger your town and the fuller its warehouses, the more raiders come.",
        deeds = { { "placed", "Blocks placed", { 50, 250, 1000, 3000 } }, { "raised", "Town buildings raised", { 3, 10, 25, 60 } }, { "grown", "Crops brought in", { 10, 50, 200, 500 } }, { "helped", "Rounds of work done by hand", { 5, 25, 100, 300 } }, { "bred", "Animals bred", { 3, 10, 30 } } },
        pairs = {
            { { "frugal", "Good foundations", "Town buildings cost 6% less", 5 }, { "quiet", "Quiet nights", "12% chance that a night raid stays away", 5 } },
            { { "loads", "Strong backs", "Villagers carry 3 more each time", 3 }, { "walls", "Thick walls", "Raiders do 20% less to your buildings", 3 } },
        },
        stats_say = "Skills of the trade: take any of them",
        stats = {
            { "foreman", "Good foreman", "Workplaces in towns are 2% faster", 8 },
            { "shelves", "Deep shelves", "A town's stores hold 4% more", 8 },
            { "green", "Green fingers", "6% chance that a crop gives one more wheat", 8 },
            { "herd", "Good shepherd", "6% chance that two young are born", 8 },
        },
        land = { "Build here (a town house is 10)", 40 },
    },
    {
        id = "explorer", name = "Explorer", color = "#8FD07A", icon = "compass",
        about = "See new land, find ruins, lairs and lost cities.",
        deeds = { { "seen", "Pieces of land seen", { 5, 20, 60, 150 } }, { "ruins", "Ruins looted", { 1, 2, 4 } }, { "lairs", "Lairs found", { 1, 3, 6 } }, { "lost", "Dead cities found", { 1, 3, 5 } }, { "won", "Kinds of animals won", { 1, 3, 6 } }, { "felt", "Finds by detector", { 5, 25, 100, 300 } }, { "caches", "Buried treasures dug up", { 1, 5, 20, 50 } }, { "surveys", "Surveys of new land", { 3, 15, 50, 150 } } },
        pairs = {
            { { "feet", "Light feet", "Walk and run 4% faster", 5 }, { "belly", "Strong stomach", "Get hungry 10% slower", 5 } },
            { { "soft", "Cat's landing", "Falls hurt 25% less", 3 }, { "lungs", "Deep breath", "Stay under water half as long again", 3 } },
            -- masteries: what the tools (explorer.luau) are best at
            { { "prospect", "Prospector", "Feel ore 15% farther, know which it is, and feel starstone too", 5 },
                { "hunter", "Treasure hunter", "Feel chests 15% farther, and treasure nobody else can feel", 5 } },
            { { "survey", "Surveyor", "A survey with the field map reaches 40 m farther", 5 },
                { "path", "Pathfinder", "The field map marks unfound places, up to 350 m, then 100 m more", 5 } },
        },
        stats_say = "For the explorer's tools: take any of them",
        stats = {
            { "sight", "Far sight", "Draw your map 10% farther around you", 5 },
            { "ear", "Fine ear", "Your detector feels 10% farther", 5 },
            { "quick", "Practised", "Skills of the tools are ready 6% sooner", 5 },
            { "luck", "Lucky hands", "10% chance of twice as much in a chest", 5 },
        },
        land = { "Find ", 1 }, -- (the name of its dead city is added)
    },
}
local OPENS = 3 -- points in a tree before its second pair opens (then 3 more for each pair after)
local BONUS = 25
M.CAP = 20 -- points that doing things gives in one tree; more only come from achievements

-- The kinds of land: the boss, the dead city, and the suits the boss opens.
M.LANDS = {
    { id = "plains", name = "The plains", boss = "harrow", city = "harrowgate", suits = { "harebell", "kitewright" } },
    { id = "forest", name = "The forest", boss = "bramble", city = "rootholm", suits = { "morel", "marshleap" } },
    { id = "mountains", name = "The mountains", boss = "crag", city = "cinderforge", suits = { "anvilgale", "linesman" } },
    { id = "desert", name = "The desert", boss = "dune", city = "sunspire", suits = { "moldwarp", "jackspring" } },
    { id = "tundra", name = "The snowfields", boss = "rime", city = "frostport", suits = { "rimewalker", "lamplighter" } },
    { id = "volcano", name = "The volcano", boss = "bull", city = "lanternfall", suits = { "cloudstride", "emberpaw" } },
    { id = "heart", name = "The Loam Heart", boss = "heart", suits = { "cinderwing", "threadneedle" } },
}
-- Every way of playing is needed to wake a boss: friends share the tasks out, and
-- whoever plays alone does a little of each. A tree without `land` is not asked.
M.ASKS = 0

M.BY, M.CHOICE, M.BY_LAND, M.BY_BOSS = {}, {}, {}, {}
local OF_SUIT = {}
for _, tree in M.LIST do
    M.BY[tree.id] = tree
    M.ASKS += if tree.land then 1 else 0
    for row, pair in tree.pairs do
        for k, c in pair do
            local t = { id = c[1], name = c[2], about = c[3], most = c[4], tree = tree, row = row, other = pair[3 - k] and pair[3 - k][1] }
            pair[k] = t
            assert(not M.CHOICE[t.id], t.id)
            M.CHOICE[t.id] = t
        end
    end
    for k, c in tree.stats or {} do
        local t = { id = c[1], name = c[2], about = c[3], most = c[4], tree = tree, row = 1 }
        tree.stats[k] = t
        assert(not M.CHOICE[t.id], t.id)
        M.CHOICE[t.id] = t
    end
end
for _, l in M.LANDS do
    M.BY_LAND[l.id], M.BY_BOSS[l.boss] = l, l
    for _, s in l.suits do
        OF_SUIT[s] = l
    end
end

---------------------------------------------------------------- achievements

M.FEATS = {} -- tree -> { { id, name, about, points, deeds, n, km } }
local ASKING = {} -- "tree.deed" -> the achievements that wait for it
do
    local lands, cities, bosses = 0, 0, {}
    for _, l in M.LANDS do
        lands += 1
        cities += if l.city then 1 else 0
        table.insert(bosses, { "b_" .. l.boss, nil, nil, if l.city then 2 else 4, "b_" .. l.boss, 1, boss = l.boss })
    end
    local many = { lands = lands, cities = cities }
    for _, tree in M.LIST do
        local out = {}
        local function add(f)
            local each = type(f[5]) == "table"
            local t = { id = f[1], name = f[2], about = f[3], points = f[4], deeds = if each then f[5] else { f[5] }, n = if each then #f[5] else many[f[6]] or f[6], each = each, km = f.km, boss = f.boss, tree = tree }
            table.insert(out, t)
            for _, d in t.deeds do
                local key = tree.id .. "." .. d
                ASKING[key] = ASKING[key] or {}
                table.insert(ASKING[key], t)
            end
        end
        if tree.id == "fighter" then
            for _, f in bosses do
                add(f)
            end
        end
        for _, f in feats.LIST[tree.id] or {} do
            add(f)
        end
        M.FEATS[tree.id] = out
    end
end

local function name_of(f)
    return if f.boss then host.boss(f.boss) .. " falls" else f.name
end

---------------------------------------------------------------- what a player has

-- mine[p] = { trees = { [id] = { bar, earned, extra, ranks = {}, deeds = {} } }, lands = { [land] = { [tree] = n } }, suits = {}, seen = {}, dirty }
local mine = {}

-- "a=1,b=2" and back.
local function write(t)
    local out = {}
    for k, n in t do
        if n ~= 0 then
            table.insert(out, k .. "=" .. n)
        end
    end
    table.sort(out)
    return table.concat(out, ",")
end
local function read(text)
    local t = {}
    for k, n in string.gmatch(text or "", "([%w_]+)=(%d+)") do
        t[k] = tonumber(n)
    end
    return t
end

-- One saved value holds 300 letters; what is longer goes on in the next key ("tr_explorer", "tr_explorer_2" ...).
local HOLDS = 290
local function put(p, key, text)
    local i = 1
    repeat
        saves.set_data(p, if i == 1 then key else key .. "_" .. i, string.sub(text, 1, HOLDS))
        text = string.sub(text, HOLDS + 1)
        i += 1
    until text == ""
    if saves.data(p, key .. "_" .. i) then -- it was longer before
        saves.set_data(p, key .. "_" .. i, nil)
    end
end
local function get(p, key)
    local out, i = saves.data(p, key) or "", 2
    while #out == HOLDS * (i - 1) and saves.data(p, key .. "_" .. i) do
        out ..= saves.data(p, key .. "_" .. i)
        i += 1
    end
    return out
end

-- What the next point takes: a little more each time, never more than 300.
function M.price(earned)
    return math.min(300, 50 + 25 * earned)
end

function M.spent(p, id)
    local m, n = mine[p], 0
    if m then
        for _, k in m.trees[id].ranks do
            n += k
        end
    end
    return n
end

-- Points that can be put into this tree now.
function M.points(p, id)
    return math.max(0, M.earned(p, id) - M.spent(p, id))
end

-- All points of a tree: from doing things (`earned`) and from achievements (`extra`).
function M.earned(p, id)
    return if mine[p] then mine[p].trees[id].earned + mine[p].trees[id].extra else 0
end

-- How full the bar is, 0 to 1. It stays full once doing things gives no more points.
function M.full(t)
    return if t.earned >= M.CAP then 1 else math.min(1, t.bar / M.price(t.earned))
end

-- How far a choice was taken: 0 when not at all.
function M.rank(p, id)
    local m = mine[p]
    return m and m.trees[M.CHOICE[id].tree.id].ranks[id] or 0
end

-- Health and strength of a player.
function M.health(p)
    return 100 + 20 * M.rank(p, "skin")
end
function M.power(p)
    return 1 + 0.1 * M.rank(p, "arm")
end

-- Why one more point cannot go into a choice, or nil.
function M.shut(p, id)
    local c = M.CHOICE[id]
    local need = OPENS * (c.row - 1)
    if M.rank(p, id) >= c.most then
        return "Complete"
    elseif c.other and M.rank(p, c.other) > 0 then
        return "You went the other way"
    elseif M.spent(p, c.tree.id) < need then
        return "Opens with " .. need .. " points in this tree"
    elseif M.points(p, c.tree.id) < 1 then
        return "No point to spend"
    end
    return nil
end

function M.take(p, id)
    local why = M.shut(p, id)
    if why then
        return why
    end
    local m = mine[p]
    local ranks = m.trees[M.CHOICE[id].tree.id].ranks
    ranks[id] = (ranks[id] or 0) + 1
    m.dirty = true
    game.track("tree_choice", p)
    host.changed(p)
    return nil
end

-- All points of a tree back in the hand, always and for nothing: nobody is stuck with a choice.
function M.undo(p, id)
    table.clear(mine[p].trees[id].ranks)
    mine[p].dirty = true
    host.changed(p)
end

function M.give(p, id, n)
    mine[p].trees[id].earned += n
    mine[p].dirty = true
    host.changed(p)
end

---------------------------------------------------------------- coming in, saving, leaving

-- A world from before the trees starts over: its levels, beaten bosses and suit are cleared,
-- what was built and carried stays. True the one time that this happens.
local function start_over(p)
    if saves.data(p, "tr_start") then
        return false
    end
    saves.set_data(p, "tr_start", 1)
    local old = saves.data(p, "xp") ~= nil or saves.data(p, "suit") ~= nil
    saves.set_data(p, "xp", nil)
    saves.set_data(p, "suit", nil)
    for _, l in M.LANDS do
        old = old or M.beaten(p, l.boss)
        saves.set_data(p, "won_" .. l.boss, nil)
    end
    return old
end

function M.enter(p)
    local old = start_over(p)
    local m = { trees = {}, lands = {}, suits = {}, seen = {} }
    for _, tree in M.LIST do
        local bar, earned, ranks, deeds = string.match(get(p, "tr_" .. tree.id), "^(%d+);(%d+);([^;]*);([^;]*)$")
        m.trees[tree.id] = { bar = tonumber(bar) or 0, earned = tonumber(earned) or 0, extra = 0, ranks = read(ranks), deeds = read(deeds) }
    end
    for _, l in M.LANDS do
        m.lands[l.id] = read(saves.data(p, "tl_" .. l.id))
    end
    for id in string.gmatch(saves.data(p, "tr_suits") or "", "%w+") do
        m.suits[id] = true
    end
    for i = 1, #(saves.data(p, "tr_seen") or "") do
        m.seen[i] = string.byte(saves.data(p, "tr_seen"), i) - 48
    end
    mine[p] = m
    M.look_back(p)
    -- a land is worked on together: whoever comes in has what the others did, and they what they bring
    for q, o in mine do
        for _, l in M.LANDS do
            for _, tree in M.LIST do
                local n = math.max(m.lands[l.id][tree.id] or 0, o.lands[l.id][tree.id] or 0)
                if n > 0 then
                    m.lands[l.id][tree.id], o.lands[l.id][tree.id] = n, n
                end
            end
        end
        o.dirty = o.dirty or q ~= p
    end
    return old
end

function M.save(p)
    local m = mine[p]
    if not m or not m.dirty then
        return
    end
    m.dirty = nil
    for id, t in m.trees do
        put(p, "tr_" .. id, math.floor(t.bar) .. ";" .. t.earned .. ";" .. write(t.ranks) .. ";" .. write(t.deeds))
    end
    for id, t in m.lands do
        if next(t) then
            saves.set_data(p, "tl_" .. id, write(t))
        end
    end
    local suits = {}
    for id in m.suits do
        table.insert(suits, id)
    end
    table.sort(suits)
    saves.set_data(p, "tr_suits", table.concat(suits, ","))
    if next(m.seen) then
        local out = {}
        for i = 1, M.SEEN do
            out[i] = string.char(48 + (m.seen[i] or 0))
        end
        saves.set_data(p, "tr_seen", table.concat(out))
    end
end

function M.forget(p)
    mine[p] = nil
end

---------------------------------------------------------------- growing

local function fill(p, id, n)
    local t = mine[p].trees[id]
    t.bar += if t.earned < M.CAP then n else 0
    while t.earned < M.CAP and t.bar >= M.price(t.earned) do
        t.bar -= M.price(t.earned)
        t.earned += 1
        game.track("tree_point", p)
        host.point(p, M.BY[id])
        if t.earned >= M.CAP then
            t.bar = 0
            host.later(p, "Those were the " .. M.CAP .. " points that doing things gives a " .. string.lower(M.BY[id].name) .. ". Achievements give more (T).")
        end
    end
    mine[p].last, mine[p].last_at = id, game.time()
end

local function work_on(who, land, id, n)
    local m = mine[who]
    local tree, l = M.BY[id], m.lands[land.id]
    local before = l[id] or 0
    if not land.city or not tree.land or before >= tree.land[2] then
        return
    end
    l[id] = math.min(tree.land[2], before + n)
    m.dirty = true
    if l[id] < tree.land[2] then
        return
    end
    local done = M.done(who, land.id)
    local boss = host.boss(land.boss)
    if done == M.ASKS then
        host.told(who, "The altar of " .. boss .. " answers now: wake the boss when you are ready.", 8)
        game.track("land_open", who)
    elseif done < M.ASKS then
        host.told(who, land.name .. ": a task is done. " .. (M.ASKS - done) .. " more and " .. boss .. " can be woken.", 6)
    end
end

local function progress(t, f)
    if not f.each then
        return math.min(f.n, t.deeds[f.deeds[1]] or 0)
    end
    local n = 0
    for _, d in f.deeds do
        n += if (t.deeds[d] or 0) > 0 then 1 else 0
    end
    return n
end

-- An achievement is kept as "f_<id>" with its points, so a later change of its line takes nothing away.
local function earn(t, f)
    if t.deeds["f_" .. f.id] or progress(t, f) < f.n then
        return false
    end
    t.deeds["f_" .. f.id] = f.points
    t.extra += f.points
    return true
end

-- Set a counter, and see what it finishes.
local function set(p, tree, deed, n)
    local t = mine[p].trees[tree]
    t.deeds[deed] = n
    mine[p].dirty = true
    for _, f in ASKING[tree .. "." .. deed] or {} do
        if earn(t, f) then
            game.track("feat_" .. f.id, p)
            host.feat(p, name_of(f), f.points, f.tree)
            host.show(p)
        end
    end
end

-- Counters that fill no bar: `n` more of something, or as far as `n`.
function M.count(p, tree, deed, n)
    if mine[p] then
        set(p, tree, deed, (mine[p].trees[tree].deeds[deed] or 0) + (n or 1))
    end
end
function M.reach(p, tree, deed, n)
    if mine[p] and n > (mine[p].trees[tree].deeds[deed] or 0) then
        set(p, tree, deed, n)
    end
end
-- A thing was made: remembered only when an achievement asks for it.
function M.made(p, id)
    id = if id == "heart_wand" or id == "heart_knives" then "heart_mace" else id -- (one achievement for the best weapon of any class)
    if ASKING["crafter.m_" .. id] then
        M.reach(p, "crafter", "m_" .. id, 1)
    end
end

-- Coming in: the points of what was done, and what was done before there was an achievement for it.
function M.look_back(p)
    local m, new = mine[p], 0
    for _, l in M.LANDS do
        if M.beaten(p, l.boss) then
            m.trees.fighter.deeds["b_" .. l.boss] = 1
        end
    end
    for id, t in m.trees do
        t.extra = 0
        for k, n in t.deeds do
            t.extra += if string.sub(k, 1, 2) == "f_" then n else 0
        end
        for _, f in M.FEATS[id] do
            new += if earn(t, f) then 1 else 0
        end
    end
    if new > 0 then
        m.dirty = true
        host.later(p, "What you did before counts: " .. new .. (if new == 1 then " achievement" else " achievements") .. " done (T).")
    end
end

-- p did something: `n` of a deed, worth `worth` in the bar, at pos. land: how much it counts
-- for the task of the land there (nil: not at all); those tasks are everyone's together.
function M.did(p, tree, deed, n, worth, pos, land)
    local m = mine[p]
    if not m then
        return
    end
    local t = m.trees[tree]
    local before = t.deeds[deed] or 0
    set(p, tree, deed, before + n)
    for _, d in M.BY[tree].deeds do
        if d[1] == deed then
            for _, step in d[3] do
                if before < step and before + n >= step then
                    worth += BONUS
                    host.told(p, d[2] .. ": " .. step, 4)
                end
            end
        end
    end
    if t.earned < M.CAP then
        host.grown(p, M.BY[tree], worth, pos)
    end
    fill(p, tree, worth)
    host.show(p)
    if pos and land then
        M.worked(tree, pos, land)
    end
end

function M.worked(tree, pos, n)
    local land = M.BY_LAND[lands.of(pos.x, pos.z) or ""]
    if land then
        for q in mine do
            work_on(q, land, tree, n)
        end
    end
end

-- A creature fell at pos: everyone near had a part in it, whoever struck last.
M.SHARE = 30
function M.fell(pos, worth, by)
    local counted = false
    for _, q in kit.players() do
        if mine[q.id] and (q.id == by or kit.dist(q.pos, pos) <= M.SHARE) and game.prop(q.id, "dead") ~= true then
            M.did(q.id, "fighter", "foes", 1, worth, pos)
            local blood = M.rank(q.id, "blood")
            if blood > 0 then
                host.heal(q.id, 4 * blood)
            end
            counted = true
        end
    end
    if counted then
        M.worked("fighter", pos, 1)
    end
end

-- The tree the bar shows: the one that grew a moment ago, else the tool's, else the last.
function M.shown(p)
    local m = mine[p]
    if not m then
        return nil
    end
    local id = if m.last and game.time() - m.last_at < 5 then m.last else host.hand(p) or m.last or M.LIST[1].id
    return M.BY[id], m.trees[id]
end

---------------------------------------------------------------- new land

-- The land around the start as squares of 400 m, 40 each way, six to a character.
local EDGE, SQUARE = 40, 400
M.SEEN = math.ceil(EDGE * EDGE / 6)

function M.see(p, pos, start)
    local m = mine[p]
    if not m then
        return
    end
    local x = math.floor((pos.x - start[1]) / SQUARE) + EDGE / 2
    local z = math.floor((pos.z - start[2]) / SQUARE) + EDGE / 2
    if x < 0 or z < 0 or x >= EDGE or z >= EDGE then
        return
    end
    local n = z * EDGE + x
    local i, bit = n // 6 + 1, bit32.lshift(1, n % 6)
    local have = m.seen[i] or 0
    if bit32.band(have, bit) == 0 then
        m.seen[i] = bit32.bor(have, bit)
        M.did(p, "explorer", "seen", 1, 25)
    end
end

-- Found once in each world: a lair, a dead city. True the first time.
function M.found(p, deed, key, worth)
    local m = mine[p]
    if not m or m.trees.explorer.deeds["at_" .. key] then
        return false
    end
    m.trees.explorer.deeds["at_" .. key] = 1
    M.did(p, "explorer", deed, 1, worth)
    return true
end

function M.found_city(p, id)
    if not M.found(p, "lost", id, 30) then
        return false
    end
    for _, l in M.LANDS do
        if l.city == id then
            for q in mine do
                work_on(q, l, "explorer", 1)
            end
        end
    end
    return true
end

---------------------------------------------------------------- bosses and suits

-- How many of a land's tasks are done.
function M.done(p, land)
    local n = 0
    for _, tree in M.LIST do
        if tree.land and (mine[p].lands[land][tree.id] or 0) >= tree.land[2] then
            n += 1
        end
    end
    return n
end

function M.beaten(p, boss)
    return saves.data(p, "won_" .. boss) == true
end

-- Can this boss be woken? One of those playing having opened the way is enough.
function M.can_wake(boss)
    local land = M.BY_BOSS[boss]
    if not land or not land.city then
        return true -- the Loam Heart asks for the other six (bosses.luau)
    end
    for q in mine do
        if M.done(q, land.id) >= M.ASKS or M.beaten(q, boss) then
            return true
        end
    end
    return false
end

-- What is still to do, in words.
function M.asks(p, boss)
    local land, list = M.BY_BOSS[boss], {}
    for _, tree in M.LIST do
        local have = mine[p].lands[land.id][tree.id] or 0
        if tree.land and have < tree.land[2] then
            table.insert(list, M.task(land, tree) .. (if tree.land[2] > 1 then " (" .. have .. " of " .. tree.land[2] .. ")" else ""))
        end
    end
    return "The altar is silent. Left to do in " .. string.gsub(land.name, "^The", "the") .. ": " .. table.concat(list, ", ") .. "."
end

function M.task(land, tree)
    return if tree.id == "explorer" then tree.land[1] .. host.city(land.city) else tree.land[1]
end

-- The boss is beaten: its suits are open to all who are in the world, at the fight or not.
function M.won(boss, party)
    local land = M.BY_BOSS[boss]
    for q, m in mine do
        for _, s in land.suits do
            m.suits[s] = true
        end
        m.dirty = true
        if not party[q] then
            host.told(q, host.boss(boss) .. " is beaten: new suits are yours (E).", 8)
        end
    end
    for q in party do
        M.did(q, "fighter", "bosses", 1, 150)
        M.reach(q, "fighter", "b_" .. boss, 1)
    end
end

function M.suit_open(p, suit)
    local m, land = mine[p], OF_SUIT[suit]
    return m ~= nil and (m.suits[suit] == true or land == nil or M.beaten(p, land.boss))
end

function M.suit_from(suit)
    return host.boss(OF_SUIT[suit].boss)
end

-- For the developer menu: the next achievement of the tree that the screen shows. Returns its name.
function M.finish_next(p)
    local at = M.BY[mine[p].page or ""] or M.LIST[1]
    for _, f in M.FEATS[at.id] do
        if not mine[p].trees[at.id].deeds["f_" .. f.id] then
            for _, d in f.deeds do
                M.reach(p, at.id, d, if f.each then 1 else f.n)
            end
            return name_of(f)
        end
    end
    return nil
end

-- For the developer menu: every suit and every altar, for all who are in the world.
function M.open_all()
    for p, m in mine do
        for s in OF_SUIT do
            m.suits[s] = true
        end
        for _, l in M.LANDS do
            for _, tree in M.LIST do
                m.lands[l.id][tree.id] = tree.land and tree.land[2]
            end
        end
        m.dirty = true
        host.changed(p)
    end
end

---------------------------------------------------------------- the screen (assets/ui/trees.glass)

function M.draw(p)
    local m = mine[p]
    if not m then
        return
    end
    local at = M.BY[m.page or ""] or M.shown(p)
    m.page = at.id
    local cards = {}
    for i, tree in M.LIST do
        local t, n = m.trees[tree.id], M.points(p, tree.id)
        local done = 0
        for _, f in M.FEATS[tree.id] do
            done += if t.deeds["f_" .. f.id] then 1 else 0
        end
        cards[i] = {
            name = tree.name, color = tree.color, on = tree == at, bar = math.floor(100 * M.full(t)), full = 100,
            note = if n > 0 then n .. " to spend" elseif t.earned >= M.CAP then "Full" else math.floor(t.bar) .. " / " .. M.price(t.earned),
            from = "Doing " .. math.min(t.earned, M.CAP) .. " of " .. M.CAP .. "   Achievements " .. done .. " of " .. #M.FEATS[tree.id],
        }
    end
    game.ui_set(p, "tr_cards", cards)
    game.ui_set(p, "tr_name", at.name)
    game.ui_set(p, "tr_about", at.about .. (if at.drawback then " " .. at.drawback else ""))
    game.ui_set(p, "tr_color", at.color)
    local all = M.points(p, at.id)
    game.ui_set(p, "tr_points", (if all == 1 then "1 point" else all .. " points") .. " to spend")
    game.ui_set(p, "tr_spent", M.spent(p, at.id))
    local function card(c)
        local why, rank = M.shut(p, c.id), M.rank(p, c.id)
        return { name = c.name, about = c.about, rank = rank .. " / " .. c.most, on = rank > 0, off = why ~= nil and rank == 0, why = why or "Put a point here" }
    end
    local picks, stats = {}, {}
    for _, pair in at.pairs do
        for _, c in pair do
            table.insert(picks, card(c))
        end
    end
    for _, c in at.stats or {} do
        table.insert(stats, card(c))
    end
    game.ui_set(p, "tr_picks", picks)
    game.ui_set(p, "tr_stats", if #stats > 0 then stats else nil)
    game.ui_set(p, "tr_stats_say", at.stats_say)
    -- what is left to do first, the nearest to done before the others; then what is done
    local list, t = {}, m.trees[at.id]
    for i, f in M.FEATS[at.id] do
        local done, n = t.deeds["f_" .. f.id] ~= nil, progress(t, f)
        local function say(k)
            return if f.km then string.format("%.2f km²", k * 256 / 1e6) else tostring(k)
        end
        table.insert(list, {
            i = i, part = if done then -1 else n / f.n, name = name_of(f), about = (if f.boss then "Be there when " .. string.gsub(host.boss(f.boss), "^The", "the") .. " is beaten" else f.about) .. (if done then " (done)" elseif f.n > 1 and n > 0 then " (" .. say(n) .. " so far)" else ""), on = done,
            points = "+" .. (t.deeds["f_" .. f.id] or f.points), n = if done then f.n else n, full = f.n,
        })
    end
    table.sort(list, function(a, b)
        return if a.part ~= b.part then a.part > b.part else a.i < b.i
    end)
    for _, c in list do
        c.i, c.part = nil, nil
    end
    game.ui_set(p, "tr_feats", list)
    local deeds = {}
    for _, d in at.deeds do
        local n, next_step = m.trees[at.id].deeds[d[1]] or 0, nil
        for _, step in d[3] do
            next_step = next_step or (if n < step then step else nil)
        end
        table.insert(deeds, { name = d[2], n = n, text = if next_step then n .. " / " .. next_step else tostring(n), full = next_step or math.max(1, n) })
    end
    game.ui_set(p, "tr_deeds", deeds)
    local lands = {}
    for _, l in M.LANDS do
        local card = { name = l.name, boss = host.boss(l.boss), won = M.beaten(p, l.boss), tasks = "" }
        if l.city then
            local lines = {}
            for _, tree in M.LIST do
                if not tree.land then
                    continue
                end
                local n = math.min(tree.land[2], m.lands[l.id][tree.id] or 0)
                table.insert(lines, (if n >= tree.land[2] then "<good>Done:</> " else "") .. M.task(l, tree) .. (if tree.land[2] > 1 then "  " .. n .. " / " .. tree.land[2] else ""))
            end
            card.tasks = table.concat(lines, "\n")
            local left = M.ASKS - M.done(p, l.id)
            card.state = if card.won then "Beaten" elseif left <= 0 then "The altar answers" else left .. (if left == 1 then " task left" else " tasks left")
        else
            card.tasks = "Beat the other six first."
            card.state = if card.won then "Beaten" else "Asleep"
        end
        local way = not card.won and host.way(p, l.boss)
        if way then
            card.state ..= ", " .. way
        end
        for i, s in l.suits do
            local open = M.suit_open(p, s)
            card["suit" .. i] = { icon = "i_su_" .. s, dim = not open, tip = host.suit(s) .. (if open then "\nYours: wear it from the inventory" else "\nBeat " .. card.boss .. " to wear it") }
        end
        table.insert(lands, card)
    end
    game.ui_set(p, "tr_lands", lands)
end

-- A click on the screen. Returns a word on what went wrong, if something did.
function M.click(p, id)
    local kind, n = string.match(id, "^(%a+)%.?(%d*)$")
    n = tonumber(n)
    local m = mine[p]
    if kind == "tree" and M.LIST[n] then
        m.page = M.LIST[n].id
    elseif kind == "pick" and n then
        for _, pair in M.BY[m.page].pairs do
            if n > #pair then
                n -= #pair
            else
                return M.take(p, pair[n].id), true
            end
        end
    elseif kind == "stat" and n and M.BY[m.page].stats then
        local c = M.BY[m.page].stats[n]
        if c then
            return M.take(p, c.id), true
        end
    elseif kind == "undo" then
        M.undo(p, m.page)
        return nil, true
    end
    return nil
end

function M.setup(h)
    host = h
end

return M
