-- Which world is being played: opening one from the list, making a new one,
-- and going back to the main menu. One world is open at a time; whoever joins
-- while it is comes into it.
-- world: none
local saves = require("saves")
local lands = require("lands")
local on_server = require("on_server")
local M = {}

-- The one world of the always-on server: the same for whoever comes first.
local SHARED = { slot = 0, uid = "shared", name = "The shared world", land = "overland", hard = "normal", seed = "" }

local main = {} -- build(at), clear(), enter(p, first), leave(p), back(p), ground, note: set by main.luau
local cur = nil -- { uid, slot, name, hard, at, owner }
local inside = {} -- who is in it
local known = {} -- uid -> where things are, with the heights found when it was first built
local busy = {} -- who waits for a new land to be found

function M.setup(h)
    main = h
    game.set_limits({ saved_values = 16384, saved_bytes = 16 * 1024 * 1024, world_bytes = 64 * 1024 * 1024 })
end

function M.current()
    return cur
end

-- A name for the world being played that no other world has while the game runs.
function M.key()
    return cur and cur.key
end

function M.inside(p)
    return inside[p] == true
end

-- How hard this world is: { harm, hunger, calm }.
function M.hard()
    return cur and cur.hard or lands.HARD.normal
end

-- The worlds p can play: their own, or only the one others play already.
function M.list(p)
    if cur and next(inside) then
        return { { slot = cur.slot, uid = cur.uid, name = cur.name, land = cur.land, hard = cur.hard.id, hero = M.hero(p), seed = cur.seed, day = main.day(), new = false, joined = true } }
    end
    if on_server then
        local w = table.clone(SHARED)
        w.hero, w.day, w.new, w.joined = M.hero(p), main.day(), false, true
        return { w }
    end
    return saves.worlds(p)
end

-- How they look: a text of people.luau, kept with the person and with each world.
function M.hero(p)
    return game.data(p, "me_hero") or ""
end

-- The look (people.luau) for new worlds, and for the one "Continue" goes on with.
function M.set_hero(p, id)
    game.set_data(p, "me_hero", id)
    local w = saves.world(p, game.data(p, "me_last") or 0)
    if w then
        w.hero = id
        saves.write_world(p, w)
    end
end

local function go_in(p, hero, first)
    inside[p] = true
    main.enter(p, hero, first)
end

local opening = false -- the simulator, for a tick

function M.play(p, slot)
    if inside[p] or busy[p] or opening then
        return false
    elseif cur and next(inside) then
        go_in(p, M.hero(p), false)
        return true
    end
    local w = if on_server then M.list(p)[1] else saves.world(p, slot)
    if not w then
        return false
    end
    local text = game.data(p, "me_place" .. slot)
    -- Opened again, a world keeps the places found the first time: what was
    -- built since would make the ground look higher.
    local at = known[w.uid]
    if not at then
        at = table.clone(text and lands.read(text) or lands.FIRST)
        at.found = {}
        known[w.uid] = at
    end
    cur = { uid = w.uid, slot = slot, name = w.name, land = w.land, seed = w.seed, hard = lands.HARD[w.hard] or lands.HARD.normal, at = at, owner = p, key = if on_server then w.uid else game.entity(p).name .. "/" .. w.uid }
    game.set_data(p, "me_last", slot)
    game.set_data(p, "me_hero", w.hero)
    saves.use(w.uid)
    main.build(at)
    go_in(p, w.hero, true) -- (all of it a little each tick: steps.luau)
    return true
end

-- The fighting simulator (arena.luau): a place of its own, never saved and not in the list.
-- One world is open at a time, so not while others play in one.
function M.can_practise()
    return not on_server and not opening and (cur == nil or cur.arena == true or not next(inside))
end

function M.practise(p, at)
    if inside[p] or busy[p] or not M.can_practise() then
        return false
    elseif cur and next(inside) then
        go_in(p, M.hero(p), false)
        return true
    end
    cur = {
        uid = "arena", slot = 0, name = "Fighting simulator", land = "overland", seed = "", arena = true, at = at, owner = p, key = "arena",
        hard = { id = "normal", harm = 1, hunger = 0, calm = true },
    }
    saves.practise()
    busy[p], opening = true, true
    main.build(at)
    game.after(0, function()
        busy[p], opening = nil, false
        if game.entity(p) then
            go_in(p, M.hero(p), true)
        else
            cur = nil
            saves.use(nil)
            main.clear()
        end
    end)
    return true
end

-- spec: name, land, hard, seed_text, hero. Returns false when the list is full.
function M.create(p, spec)
    if inside[p] or busy[p] then
        return false
    elseif on_server or cur and next(inside) then
        return M.play(p, 0)
    end
    local land = if lands.BY[spec.land] then spec.land else "overland"
    local seed = string.sub(string.gsub(spec.seed_text or "", "[|%c]", ""), 1, 24)
    -- the very first world lies where every world before 0.15 did: a place looked over by hand
    local first = seed == "" and land == "overland" and game.data(p, "me_count") == nil
    if seed == "" then
        -- (the same every time for a given game, or play tests could not be repeated)
        seed = tostring(100000 + (((game.data(p, "me_count") or 0) + 1) * 7919 + math.floor(game.time() * 30)) % 900000)
    end
    local name = string.sub(string.gsub(spec.name or "", "[|%c]", ""), 1, 24)
    local w = saves.add_world(p, {
        land = land, hard = if lands.HARD[spec.hard] then spec.hard else "normal", hero = spec.hero or M.hero(p), seed = seed,
        name = if string.match(name, "%S") then name else lands.BY[land].name,
    })
    if not w then
        main.note(p, "All six places are taken: delete a world first.")
        return false
    end
    busy[p] = true
    -- worlds in the list never share a piece of land
    local starts = { lands.FIRST.start }
    for _, o in saves.worlds(p) do
        local at = o.slot ~= w.slot and lands.read(game.data(p, "me_place" .. o.slot) or "")
        if at then
            table.insert(starts, at.start)
        end
    end
    local function search()
        local at = if first then lands.FIRST else lands.find(land, seed, main.ground, function()
            if game.time_left() < 38 then
                coroutine.yield()
            end
        end, starts)
        game.set_data(p, "me_place" .. w.slot, lands.write(at))
    end
    local job, again = coroutine.create(search), 3
    local function go()
        local ok, err = coroutine.resume(job)
        if ok and coroutine.status(job) ~= "dead" then
            game.busy("Looking for your land", nil)
            game.after(0, go)
            return
        elseif not ok and again > 0 and game.entity(p) then
            -- a look at land nobody has asked about can alone take longer than a tick may on a slow
            -- computer; the second time the engine knows it
            again -= 1
            job = coroutine.create(search)
            game.after(0, go)
            return
        end
        -- (going in takes a tick of its own: after a search in the same one it could be cut short,
        -- and the player would look at the waiting screen for ever)
        game.after(0, function()
            game.not_busy("Looking for your land")
            busy[p] = nil
            if not game.entity(p) then
                return -- left meanwhile: the world stays in the list, in the first land
            elseif not ok then
                saves.delete_world(p, w.slot)
                main.back(p)
                error(err)
            elseif not M.play(p, w.slot) then
                main.back(p)
            end
        end)
    end
    go()
    return true
end

function M.delete(p, slot)
    if not inside[p] then
        saves.delete_world(p, slot)
    end
end

-- p goes out of the world, to the menu or out of the game. The last one
-- closes it.
function M.leave(p)
    if not inside[p] then
        return
    end
    inside[p] = nil
    main.leave(p)
    if not next(inside) then
        cur = nil
        saves.use(nil)
        main.clear()
    end
end

return M
