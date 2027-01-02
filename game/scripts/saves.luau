-- What the game remembers for a player, kept apart for each world: world 3
-- keeps its values under "3/...". What belongs to the person and not to a
-- world (settings, the list of worlds) uses game.data with "me_" keys.
-- world: none
local M = {}

M.SLOTS = 6 -- worlds a player can keep
local scratch = nil -- the fighting simulator: player's name and key -> value, gone with the game
local uid = nil -- the number of the world being played, nil: none

-- The quest log reads its goals straight from the player's data, so these
-- are written there too, and put in place when a world is opened.
local QUEST = {
    "got_log", "made_planks", "placed_workbench", "made_pick", "got_stone", "placed_kiln", "placed_lantern", "slept", "harvested", "smelted",
    "iron_pick", "looted", "got_starstone", "champion", "founded", "ran_town", "oath", "trial_won",
}
local MIRROR = {}
for _, k in QUEST do
    MIRROR[k] = true
end
local LOG = { "quest_journey", "quest_journey_done", "quest_journey_step", "quest_journey_count" }
for _, id in { "logs", "planks", "bench", "pick", "stone", "kiln", "light", "bed", "crop", "smelt", "ironpick", "ruin", "star", "warden" } do
    table.insert(LOG, "quest_journey_" .. id)
end

-- What the town and the oath quest wait for: kept together in one value for
-- each world ("steps"), since a player can only have so many.
local STEPS = {
    "town_wood", "town_house", "town_people", "town_farm", "town_guard", "town_soldiers", "oath_skills", "oath_foes", "oath_boss", "oath_city",
}
local NEW_LOG = {
    town = { "found", "table", "wood", "house", "people", "farm", "guard", "soldiers" },
    oath = { "take", "skills", "foes", "trial", "boss", "city" },
}

function M.has_step(p, key)
    return uid ~= nil and string.find("," .. (game.data(p, uid .. "/steps") or "") .. ",", "," .. key .. ",", 1, true) ~= nil
end

function M.add_step(p, key)
    if not uid or scratch or M.has_step(p, key) then
        return false
    end
    local before = game.data(p, uid .. "/steps")
    game.set_data(p, uid .. "/steps", if before then before .. "," .. key else key)
    game.set_data(p, key, true)
    return true
end

local function mine(p)
    local name = (game.entity(p) or { name = "" }).name
    scratch[name] = scratch[name] or {}
    return scratch[name]
end

function M.data(p, key)
    if scratch then
        return mine(p)[key]
    end
    return if uid then game.data(p, uid .. "/" .. key) else nil
end

function M.set_data(p, key, value)
    if scratch then
        mine(p)[key] = value
        return
    elseif not uid then
        return
    end
    game.set_data(p, uid .. "/" .. key, value)
    if MIRROR[key] then
        game.set_data(p, key, value)
    end
end

function M.current()
    return uid
end

-- The quest log's own lines, into the world's save.
function M.keep_log(p)
    if uid and not scratch then
        for _, k in LOG do
            local v = game.data(p, k)
            if v ~= game.data(p, uid .. "/" .. k) then
                game.set_data(p, uid .. "/" .. k, v)
            end
        end
    end
end

-- Play world number n from now on (nil: none).
function M.use(n)
    uid, scratch = n, nil
end

-- The fighting simulator: nothing reaches a save. What was put here stays until the game is shut.
local practice = {}
function M.practise()
    uid, scratch = "arena", practice
end

-- Put the quest log of the world being played in front of the engine.
function M.show_log(p)
    for _, list in { QUEST, LOG } do
        for _, k in list do
            local v = game.data(p, uid .. "/" .. k)
            if game.data(p, k) ~= v then
                game.set_data(p, k, v)
            end
        end
    end
    -- The town and the oath start over in the log and pass what is done already.
    for name, ids in NEW_LOG do
        for _, k in { "", "_done", "_step", "_count" } do
            game.set_data(p, "quest_" .. name .. k, nil)
        end
        for _, id in ids do
            game.set_data(p, "quest_" .. name .. "_" .. id, nil)
        end
    end
    for _, k in STEPS do
        game.set_data(p, k, if M.has_step(p, k) then true else nil)
    end
end

---------------------------------------------------------------- the list of worlds

-- (hero: the look of the player, a text of people.luau; before 0.40 the name of one of eight characters)
-- "me_world3" = "uid|land|hard|hero|x,z|name"; what is where on the land is
-- in "me_place3" and "me_place3b" (lands.luau).
function M.worlds(p)
    local out = {}
    for slot = 1, M.SLOTS do
        local text = game.data(p, "me_world" .. slot)
        local n, land, hard, hero, seed, name = string.match(text or "", "^(%d+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
        if n then
            table.insert(out, {
                slot = slot, uid = tonumber(n), land = land, hard = hard, hero = hero, seed = seed, name = name,
                day = game.data(p, n .. "/day") or 1, new = game.data(p, n .. "/started") == nil,
            })
        end
    end
    return out
end

function M.world(p, slot)
    for _, w in M.worlds(p) do
        if w.slot == slot then
            return w
        end
    end
    return nil
end

function M.write_world(p, w)
    game.set_data(p, "me_world" .. w.slot, table.concat({ w.uid, w.land, w.hard, w.hero, w.seed, w.name }, "|"))
end

-- A free place in the list, with a number no world had before.
function M.add_world(p, w)
    for slot = 1, M.SLOTS do
        if not game.data(p, "me_world" .. slot) then
            w.slot, w.uid = slot, (game.data(p, "me_count") or 0) + 1
            game.set_data(p, "me_count", w.uid)
            M.write_world(p, w)
            return w
        end
    end
    return nil
end

-- Under what the world keeps a town (game.world_data): world is worlds.key(), town the town's name; with ""
-- it is how all keys of that world begin. A key has 64 characters at most, a player's name may be longer.
local function short(text, most)
    if #text <= most then
        return text
    end
    local n = 0
    for i = 1, #text do
        n = (n * 131 + string.byte(text, i)) % 2 ^ 40
    end
    return string.format("#%.0f", n)
end
function M.town_key(world, town)
    return "town/" .. short(world, 24) .. "/" .. short(town, 32)
end
-- The same for what players changed in 16 x 16 m of its land (land.luau).
function M.land_key(world, region)
    return "land/" .. short(world, 24) .. "/" .. region
end

-- Every key a world may have (as many parts as town.luau's write saves), but for chests and kilns (their number is not
-- used again, so what is left of them does no harm).
local function keys(fn)
    for _, k in {
        "started", "bag1", "bag2", "worn", "outfit", "hide", "food", "day", "hour", "at", "home", "satchel", "satchel_at", "satchel_look", "mouths", "opened_map", "rifts", "pages", "page_last", "cr_found", "cr_made", "xp", "suit", "wolf", "pets", "llama", "oath", "founded", "town", "ts", "ta", "town_kit", "moved",
        "town_keys", "wore_suit", "trial_won", "ran_town", "opened_bag", "ate", "planted", "loot1", "loot2", "loot3", "loot4", "loot5", "loot6", "hoards", "deep", "met_king",
        "won_harrow", "won_bramble", "won_crag", "won_dune", "won_rime", "won_heart", "won_bull",
        "sh_pick", "tr_start", "tr_suits", "tr_seen", "tr_fighter", "tr_crafter", "tr_builder", "tr_explorer",
        "tr_fighter_2", "tr_crafter_2", "tr_builder_2", "tr_explorer_2", "tr_fighter_3", "tr_crafter_3", "tr_builder_3", "tr_explorer_3", "xc", "mb", "been",
        "tl_plains", "tl_forest", "tl_mountains", "tl_desert", "tl_tundra", "tl_heart", "tl_volcano",
        "gifts", "afloat", "tg", "horde", "city_harrowgate", "city_rootholm", "city_cinderforge", "city_sunspire", "city_frostport", "city_lanternfall",
    } do
        fn(k)
    end
    for _, list in { QUEST, LOG } do
        for _, k in list do
            fn(k)
        end
    end
    for name, n in { w = 1200, tv = 11, tb = 28, tu = 4, tf = 6, tx = 1, tr = 16, tk = 4 } do
        for i = 1, n do
            fn(name .. i)
        end
    end
    for name, n in { mp = 800, mk = 12 } do -- the map (map.luau)
        for i = 1, n do
            fn(name .. i)
        end
    end
    for slot = 1, 3 do -- the house maps
        fn("hm" .. slot)
        for i = 1, 800 do
            fn("hm" .. slot .. "_" .. i)
        end
        for i = 1, 40 do
            fn("hq" .. slot .. "_" .. i)
        end
    end
    for slot = 2, 6 do -- the second to sixth town
        for name, n in { tv = 11, tb = 28, tu = 4, tf = 6, tx = 1, tr = 16, tk = 4 } do
            for i = 1, n do
                fn("c" .. slot .. "_" .. name .. i)
            end
        end
        fn("c" .. slot .. "_town")
        fn("c" .. slot .. "_ts")
        fn("c" .. slot .. "_ta")
        fn("c" .. slot .. "_tg")
    end
end

function M.delete_world(p, slot)
    local w = M.world(p, slot)
    if not w then
        return
    end
    keys(function(k)
        if game.data(p, w.uid .. "/" .. k) ~= nil then
            game.set_data(p, w.uid .. "/" .. k, nil)
        end
    end)
    local world = game.entity(p).name .. "/" .. w.uid
    for _, top in { M.town_key(world, ""), M.land_key(world, "") } do
        for _, place in game.world_data_keys(top) do
            game.set_world_data(place, nil)
        end
    end
    for _, k in { "me_world", "me_place" } do
        game.set_data(p, k .. slot, nil)
    end
    if game.data(p, "me_last") == slot then
        game.set_data(p, "me_last", nil)
    end
end

-- The one world of version 0.14 and older becomes the first in the list.
-- Its old values stay too, so the older game still finds them.
function M.bring_old(p)
    if game.data(p, "me_count") or game.data(p, "started") ~= 3 then
        return
    end
    local w = M.add_world(p, { land = "overland", hard = "normal", hero = "", seed = "", name = "My first world" })
    keys(function(k)
        local v = game.data(p, k)
        if v ~= nil then
            game.set_data(p, w.uid .. "/" .. k, v)
        end
    end)
    game.set_data(p, "me_last", w.slot)
    return w
end

return M
