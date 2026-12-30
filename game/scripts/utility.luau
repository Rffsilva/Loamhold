-- What a player wears for the place they go to, beside the armour: one thing from each land.
-- The slots, their keys, and what each thing does. Which slots of the bag they are: main.luau.
-- world: none
--
-- None of it is ever used up or wears out (Ricardo: nothing one must keep preparing), and none
-- of it makes blows stronger in general: each helps with one danger or one way to get about.

local kit = require("kit/core")
local health = require("kit/health")
local sound = require("sound")
local C = require("combat")
local suits = require("suits")
local pets = require("pets")
local items = require("items")
local I = items.I

local M = {}

M.SLOTS = 2 -- how many things one can wear; the screens show the first three
M.KEYS = { "X", "Z", "B" } -- the key of each slot
-- On the body: where each kind of thing hangs. Each slot has parts of its own there (`neck_1`, `belt_1` ... in the heroes' rigs).
M.NUMBERS = {
    grapple = { far = 24, near = 2.5, speed = 17, rest = 1.5, longest = 4 },
    parachute = { sink = 3.2, speed = 7.5, room = 3 },
    smoke = { radius = 5, lasts = 8, after = 2.5, shown = 3, rest = 40 }, -- after: unseen once out of it; shown: seen again after a blow
    lantern = { radius = 13, strength = 1.7 },
    silver = { more = 1.25, less = 0.8 }, -- blows at what comes from the void, and theirs
    scarf = { heat = 1 / 3 }, -- what is left of the harm from lava and flames
}
local N = M.NUMBERS

-- What comes from the void: void.luau, shade.luau and what lives in the caves of a rift.
M.VOID = {
    void_thief = true, void_fighter = true, void_shooter = true, void_breaker = true, void_fallen = true, void_gate = true,
    gloomling = true, rattler = true, puffcap = true, afterimage = true,
}

local host = {} -- worn(p) -> { slot -> item id }, note(p, text, seconds), free(p): in the world with no menu open, past(p, eye), aim(p) -> aim, eye, changed(p)
function M.setup(h)
    host = h
end

local mine = {} -- player -> { ready = { item -> when }, hook, open, jump, dark, light, given }
local function of(p)
    local m = mine[p]
    if not m then
        m = { ready = {} }
        mine[p] = m
    end
    return m
end

function M.has(p, id)
    for _, other in host.worn(p) do
        if other == id then
            return true
        end
    end
    return false
end

-- What is left for p of the harm lava and flames do: 1 is all of it.
function M.heat(p)
    return if M.has(p, "fire_scarf") then N.scarf.heat else 1
end

-- What the slot on the screen shows besides its picture: until when the thing rests.
function M.rest(p, id)
    local till = mine[p] and mine[p].ready[id]
    local wait = N[if id == "smoke_pot" then "smoke" else id]
    if till and till > game.time() and wait and wait.rest and wait.rest > 3 then
        return till, wait.rest
    end
    return nil
end

local function add(a, b, k)
    return { x = a.x + b.x * k, y = a.y + b.y * k, z = a.z + b.z * k }
end
local function size(v)
    return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
end

---------------------------------------------------------------- the grappling hook

local function solid(x, y, z)
    local v = game.voxel({ x = x, y = y, z = z })
    return v ~= nil and v ~= "" and v ~= "air" and v ~= "water"
end

-- Where one can stand on top of what was hit from the side: at most `most` metres higher.
local function top_of(at, normal, most)
    local x, z = at.x - normal.x * 0.5, at.z - normal.z * 0.5
    for k = 0, most * 2 do
        local y = math.floor(at.y * 2) / 2 + k / 2
        if solid(x, y - 0.25, z) and not solid(x, y + 0.25, z) and not solid(x, y + 1, z) and not solid(x, y + 1.7, z) then
            return { x = x, y = y + 0.1, z = z }
        end
    end
    return nil
end

local function let_go(p, m, up)
    local h = m.hook
    if not h then
        return
    end
    m.hook = nil
    game.unmark(h.mark)
    if game.entity(p) then
        C.undrive(p)
        C.soften(p, 1)
        if up then
            game.launch(p, up)
        end
    end
end

local function throw(p, m)
    local aim, eye = host.aim(p)
    if not aim then
        return nil
    end
    local hit = game.hit_scan(eye, aim, N.grapple.far, host.past(p, eye))
    if not hit then
        return "Nothing to hold on to there (" .. N.grapple.far .. " m)"
    elseif hit.id then
        return "The hook needs something that stands still"
    elseif kit.dist(hit.point, game.entity(p).pos) < N.grapple.near then
        return "Too close"
    end
    let_go(p, m)
    local out, way = add(hit.point, hit.normal, 0.55), nil
    if hit.normal.y > 0.5 then
        way = { { x = hit.point.x, y = hit.point.y + 0.3, z = hit.point.z } }
    else
        way = { { x = out.x, y = hit.point.y - 1.2, z = out.z } }
        local top = math.abs(hit.normal.y) < 0.5 and top_of(hit.point, hit.normal, 5)
        if top then -- up the side of it, then onto it
            table.insert(way, { x = out.x, y = top.y + 0.4, z = out.z })
            table.insert(way, top)
        end
    end
    local now = game.time()
    m.hook = { way = way, i = 1, since = now, slow = 0, top = #way > 1 or hit.normal.y > 0.5,
        mark = game.beam(p, hit.point, { color = "#c9a86a", size = 4, seconds = 0, height = 1.1 }) }
    m.ready.grapple = now + N.grapple.rest
    C.soften(p, 1)
    sound.at("suit_rope", game.entity(p).pos, 0.24)
    sound.at("arrow_hit", hit.point, 0.4)
    game.track("utility_grapple", p)
    return nil
end

local function pull(p, m, e)
    local h, now = m.hook, game.time()
    local to = h.way[h.i]
    local d = { x = to.x - e.pos.x, y = to.y - e.pos.y, z = to.z - e.pos.z }
    local far = size(d)
    if h.hang then
        C.drive(p, { x = d.x * 4, y = d.y * 4, z = d.z * 4 })
        return
    end
    C.soften(p, 1)
    if far < 0.45 then
        h.i += 1
        h.slow, h.best = 0, nil
        if h.i > #h.way then
            h.i = #h.way
            if h.top then
                let_go(p, m)
                game.launch(p, { x = 0, y = 0, z = 0 })
                sound.at("touch_wood", e.pos, 0.3)
            else
                h.hang = true
                host.note(p, "Space: jump off. Your hook's key: drop.", 3)
            end
        end
        return
    end
    -- caught under an edge: up a little, and at last stay there
    if not h.best or far < h.best - 0.05 then
        h.best, h.slow = far, 0
    else
        h.slow += 1
    end
    if h.slow > 26 or now - h.since > N.grapple.longest then
        if h.i > 1 or h.top then
            let_go(p, m)
        else
            h.hang, h.way[h.i] = true, e.pos
        end
        return
    end
    local s = math.min(N.grapple.speed, far * 9 + 2)
    C.drive(p, { x = d.x / far * s, y = if h.slow > 3 then 6 else d.y / far * s, z = d.z / far * s })
end

---------------------------------------------------------------- the parachute

local function fold(p, m)
    if m.open then
        m.open = nil
        if game.entity(p) then
            game.set_motion(p, nil)
            C.soften(p, 0.6)
            host.changed(p)
        end
    end
end

-- Is the parachute open? (what others see on the back)
function M.gliding(p)
    return mine[p] ~= nil and mine[p].open == true
end

local function unfold(p, m, e)
    m.open = true
    C.undrive(p)
    C.soften(p, 1)
    game.set_motion(p, { mode = "glide", sink = N.parachute.sink, speed = N.parachute.speed })
    sound.at("whoosh", e.pos, 0.3)
    host.changed(p)
    game.track("utility_parachute", p)
end

---------------------------------------------------------------- smoke

local clouds = {} -- { pos, ends, puff }

local function smoke(p, m)
    local e, now = game.entity(p), game.time()
    if now < (m.ready.smoke_pot or 0) then
        return "The pot smoulders again in " .. math.ceil(m.ready.smoke_pot - now) .. " seconds"
    end
    m.ready.smoke_pot = now + N.smoke.rest
    m.given = nil
    table.insert(clouds, { pos = e.pos, ends = now + N.smoke.lasts, puff = 0 })
    sound.at("puff_fuse", e.pos, 0.3)
    sound.at("whoosh", e.pos, 0.2)
    game.track("utility_smoke", p)
    host.changed(p)
    return nil
end

-- Unseen while in a cloud and a little after, until they strike.
game.every(0.25, function()
    if #clouds == 0 then
        return
    end
    local now = game.time()
    for i = #clouds, 1, -1 do
        local c = clouds[i]
        if now >= c.ends then
            table.remove(clouds, i)
            continue
        end
        if now >= c.puff and c.ends - now > 1 then
            c.puff = now + 1
            game.effect("smoke_cloud", add(c.pos, { x = 0, y = 1, z = 0 }, 0.8))
        end
        for _, q in kit.players() do
            local d = (q.pos.x - c.pos.x) ^ 2 + (q.pos.z - c.pos.z) ^ 2
            local m = of(q.id)
            if d < N.smoke.radius ^ 2 and math.abs(q.pos.y - c.pos.y) < 4 and host.free(q.id, true) and now >= (m.given or 0) then
                local b = C.of(q.id).buffs.smoke
                if b then
                    b.ends = now + N.smoke.after
                else
                    C.buff(q.id, "smoke", N.smoke.after, { label = "Unseen in the smoke", hidden = true })
                    C.lose(q.id)
                end
            end
        end
    end
end)
kit.on("damage", function(id, amount, by)
    if by and by ~= id and amount > 0 and mine[by] and C.of(by).buffs.smoke then
        mine[by].given = game.time() + N.smoke.shown
        C.unbuff(by, "smoke")
    end
end)

---------------------------------------------------------------- silver

health.filter(function(id, amount, by)
    if not by or by == id then
        return nil
    end
    local function void(who)
        local e = game.entity(who)
        return e ~= nil and M.VOID[e.kind] == true
    end
    if kit.is_player(by) and M.has(by, "silver_necklace") and void(id) then
        return amount * N.silver.more
    elseif kit.is_player(id) and M.has(id, "silver_necklace") and void(by) then
        return amount * N.silver.less
    end
    return nil
end)

---------------------------------------------------------------- the lantern on the belt

local function lamp(p, m)
    local on = M.has(p, "belt_lantern") and not m.dark and host.free(p, true)
    if on and not m.light then
        m.light = game.light(p, N.lantern.radius, { color = "#ffcf86", strength = N.lantern.strength, flicker = 0.1, height = 0.95, side = 0.3, ahead = 0.35 })
    elseif not on and m.light then
        game.unmark(m.light)
        m.light = nil
    end
end
game.every(0.5, function()
    for _, p in game.players() do
        lamp(p, of(p))
    end
end)

---------------------------------------------------------------- keys

-- The key of a slot. What is worn there does its work, or says how it does it by itself.
local PASSIVE = {
    parachute = "Press Space while you fall to open the parachute",
    silver_necklace = "The silver works by itself, against all that comes from the void",
    sand_veil = "The veil works by itself, in a sandstorm",
    fire_scarf = "The scarf works by itself, against lava and flames",
}
function M.press(p, slot)
    local id = host.worn(p)[slot]
    if not id then
        host.note(p, "Nothing worn there: press E and put on something from one of the lands, beside your armour.", 4)
        return
    end
    local m, why = of(p), nil
    if id == "grapple" then
        if m.hook then
            let_go(p, m)
            return
        elseif suits.of(p) then
            why = "Your suit has its own way to get about"
        elseif pets.riding(p) then
            why = "Get off first: E"
        elseif game.time() < (m.ready.grapple or 0) then
            return
        else
            fold(p, m)
            why = throw(p, m)
        end
    elseif id == "smoke_pot" then
        why = smoke(p, m)
    elseif id == "belt_lantern" then
        m.dark = not m.dark
        lamp(p, m)
        sound.to(p, "touch_glass", 0.2)
        why = if m.dark then "Lantern out" else "Lantern lit"
    else
        why = PASSIVE[id]
    end
    if why then
        host.note(p, why .. ".", 2.5)
    end
end

game.on("tick", function()
    for _, p in game.players() do
        local e, m = game.entity(p), of(p)
        local jump = e ~= nil and game.held(p, "jump")
        local pressed = jump and not m.jump
        m.jump = jump
        if not e or not (m.hook or m.open or pressed) then
            continue
        end
        local able = host.free(p, true) and not health.is_dead(p) and not suits.of(p) and not C.of(p).dash and not pets.riding(p) and not game.in_water(p)
        local v = game.motion(p)
        if not able or not v then
            let_go(p, m)
            fold(p, m)
            continue
        end
        if m.hook then
            if not M.has(p, "grapple") then
                let_go(p, m)
            elseif pressed and m.hook.hang then
                local aim = host.aim(p)
                let_go(p, m, { x = (aim and aim.x or 0) * 5, y = 8.5, z = (aim and aim.z or 0) * 5 })
            else
                pull(p, m, e)
            end
        elseif m.open then
            if pressed or v.on_ground or not M.has(p, "parachute") then
                fold(p, m)
            else
                C.soften(p, 1)
            end
        elseif pressed and not v.on_ground and v.velocity.y < -1.5 and host.free(p) and M.has(p, "parachute")
            and not game.raycast(add(e.pos, { x = 0, y = 1, z = 0 }, 0.1), { x = 0, y = -1, z = 0 }, N.parachute.room) then
            unfold(p, m, e)
        end
    end
end)

-- Something was put on or taken off.
function M.changed(p)
    local m = of(p)
    if m.hook and not M.has(p, "grapple") then
        let_go(p, m)
    end
    if m.open and not M.has(p, "parachute") then
        fold(p, m)
    end
    lamp(p, m)
end

function M.forget(p)
    local m = mine[p]
    if m then
        let_go(p, m)
        fold(p, m)
        if m.light then
            game.unmark(m.light)
        end
    end
    mine[p] = nil
end

function M.clear()
    table.clear(clouds)
end

return M
