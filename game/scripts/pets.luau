-- Animals of one's own: one kind for each land, each with something only it can do.
-- world: none
--
-- A wild one (main.luau, HERDS) is won with its food, a few times over. A player has one of
-- each kind. The horse and the camel carry people, the llama goods, the wolf fights or guards
-- a town, the cat finds what is hidden, the salamander gives light and fire. Walking behind
-- its owner and fighting is companion.luau; what is here is whose they are, riding, and the
-- cat's hunts. Nothing can harm them.

local sound = require("sound")
local kit = require("kit/core")
local lands = require("lands")
local saves = require("saves")
local combat = require("combat")
local walk = require("walk")
local moves = require("moves")
local town = require("town")
local flair = require("flair")
local M = {}

-- food: what wins it. gap: how far behind it walks. ride: seats { ahead, up, right }, walk and
-- run in m/s, sand: what is left of that on sand, turn: degrees a second.
M.KINDS = {
    horse = { name = "Horse", rig = "horse", land = "plains", food = { "wheat" }, gap = 4.2, big = true, voice = "horse",
        ride = { seats = { { -0.15, 0.47, 0 } }, walk = 6.5, run = 12.5, sand = 0.65, turn = 260, jump = 9 },
        about = "The fastest way across the land, for one rider. Sand slows it.",
        how = "E: ride it. Shift gallops, Space jumps, E gets off." },
    camel = { name = "Camel", rig = "camel", land = "desert", food = { "dates", "wheat" }, gap = 4.6, big = true, voice = "camel",
        ride = { seats = { { 0, 0.8, 0 }, { -0.72, 0.82, 0 } }, walk = 5.5, run = 9, sand = 1, turn = 200, jump = 8.4 },
        about = "Carries you and a friend. Slower than a horse, but sand never slows it.",
        how = "E: ride it. A friend presses E on it to sit behind you." },
    llama = { name = "Llama", rig = "llama", land = "mountains", food = { "wheat" }, gap = 3.4, big = true, voice = "llama",
        about = "Carries your goods: 27 more places that walk behind you.",
        how = "E: open its packs." },
    wolf = { name = "Wolf", rig = "wolf", land = "tundra", food = { "bone" }, gap = 2.2, guards = true, voice = "wolf_happy",
        about = "Follows you and fights at your side. Or it stands guard: it goes round the town and fights raiders with the soldiers.",
        how = "E: follow you, or stand guard here.",
        fight = { damage = 9, every = 0.9 } },
    cat = { name = "Cat", rig = "wildcat", land = "forest", food = { "raw_meat", "smoked_fish" }, gap = 1.6, voice = "cat_meow",
        about = "The explorer's companion. It senses what is hidden, and meows for you to follow it there.",
        how = "E: follow you, or wait here." },
    salamander = { name = "Fire salamander", rig = "salamander", land = "volcano", food = { "coal" }, gap = 2.6, voice = "salamander",
        about = "Lights the way in the dark, spits fire at what comes near, and throws your attackers back.",
        how = "E: follow you, or wait here.",
        fight = { damage = 7, every = 1.4, range = 9, shot = "p_fire", fx = "fire_hit" } },
}
M.ORDER = { "horse", "camel", "llama", "wolf", "cat", "salamander" }
local TRUST = 3 -- times it is fed before it is yours
local SPECIES = {} -- the rig of a wild one -> its kind
for kind, k in M.KINDS do
    SPECIES[k.rig] = kind
end
M.SPECIES = SPECIES

-- hint(p, text, s), open(p, screen), packs(p), spot(pos, least, most), under(pos), ground(x, z),
-- spill(id, n, pos), ruins(p): { pos, key } not looted, did(p, pos), busy(p): in a menu or dead,
-- fighting(p): with a boss, avoid(pos): no place to bury things.
local host = {}
function M.setup(h)
    host = h
end

local mine = {} -- player -> { own = { kind -> { mode, post, id } }, pick, hunt, next_hunt, shown }
local riders = {} -- mount -> { p, kind, yaw, speed, vy, at }

---------------------------------------------------------------- whose they are

-- mode: "follow", "stay" (for the wolf: on guard) or "rest" (not in the world).
local function write(p)
    local out = {}
    for _, kind in M.ORDER do
        local a = mine[p].own[kind]
        if a then
            table.insert(out, kind .. "=" .. a.mode .. (if a.post then string.format(":%.1f,%.1f,%.1f", a.post.x, a.post.y, a.post.z) else ""))
        end
    end
    saves.set_data(p, "pets", table.concat(out, ";"))
end

function M.has(p, kind)
    return mine[p] ~= nil and mine[p].own[kind] ~= nil
end

function M.id(p, kind)
    local a = mine[p] and mine[p].own[kind]
    return a and a.id and game.entity(a.id) and a.id or nil
end

-- The owner and the kind of an entity.
function M.whose(id)
    for p, m in mine do
        for kind, a in m.own do
            if a.id == id then
                return p, kind
            end
        end
    end
    return nil
end

-- All that walk about, for lines that go past them.
function M.all()
    local out = {}
    for _, m in mine do
        for _, a in m.own do
            if a.id and game.entity(a.id) then
                table.insert(out, a.id)
            end
        end
        if m.hunt and m.hunt.mark then
            table.insert(out, m.hunt.mark)
        end
    end
    return out
end

local function town_near(pos)
    local best, at = 90, nil
    for _, t in town.towns do
        local b = t.builds[1]
        local d = b and kit.dist(town.middle_of(b), pos)
        if d and d < best then
            best, at = d, t
        end
    end
    return at
end

-- Where a guard goes next: round the buildings of the town, or about its post.
function M.beat(post)
    local t = town_near(post)
    for _ = 1, 6 do
        local x, z = post.x + game.random(-10, 10), post.z + game.random(-10, 10)
        if t then
            local b = t.builds[game.random(#t.builds)]
            local c = town.middle_of(b)
            local a, r = game.random() * math.pi * 2, (town.B[b.kind].size or 4) / 2 + 2.5
            x, z = c.x + math.cos(a) * r, c.z + math.sin(a) * r
        end
        local y = walk.height(math.floor(x), math.floor(z))
        if y then
            return { x = x, y = y, z = z }
        end
    end
    return post
end

local function put_away(a)
    if a.id and game.entity(a.id) then
        for _, q in kit.players() do
            local seat = game.seat(q.id)
            if seat and seat.on == a.id then
                M.off(q.id)
            end
        end
        game.remove(a.id)
    end
    riders[a.id or 0] = nil
    a.id = nil
end

local function bring(p, kind, at)
    local a, k, e = mine[p].own[kind], M.KINDS[kind], game.entity(p)
    if not e or a.id and game.entity(a.id) then
        return
    end
    at = at or host.spot(e.pos, 2.5, 5) or e.pos
    local props = { owner = p, pet = kind, mode = a.mode, gap = k.gap, big = k.big, peaceful = k.fight == nil, post = a.post and { a.post.x, a.post.y, a.post.z } or nil }
    for key, v in k.fight or {} do
        props[key] = v
    end
    a.id = game.spawn({ kind = "companion", name = kit.name(p) .. "'s " .. string.lower(k.name), pos = at, rig = k.rig, script = "companion", props = props })
    if kind == "horse" then
        game.attach(a.id, "spine", "pet_saddle", { offset = M.SADDLE })
    elseif kind == "llama" then
        game.attach(a.id, "spine", "pet_packs", { offset = M.PACKS, scale = 0.75 })
    elseif kind == "salamander" then
        game.light(a.id, 11, { color = "#ff9a40", strength = 1.6, flicker = 0.25, seconds = 0, height = 0.7 })
    end
end
M.SADDLE = { x = 0.12, y = 0.25, z = 0 }
M.PACKS = { x = 0, y = 0.12, z = 0 }

-- follow, stay or rest.
function M.tell(p, kind, mode)
    local a, k = mine[p] and mine[p].own[kind], M.KINDS[kind]
    local e = game.entity(p)
    if not a or not e then
        return
    end
    if mine[p].hunt and kind == "cat" then
        M.end_hunt(p)
    end
    local id = M.id(p, kind)
    a.mode = mode
    a.post = nil
    if mode == "rest" then
        if id then
            flair.effect("poof", game.entity(id).pos)
        end
        put_away(a)
        host.hint(p, "Your " .. string.lower(k.name) .. " goes to rest. Call it with H.", 3)
    else
        local far = id and kit.dist(game.entity(id).pos, e.pos) > 25
        if far then
            put_away(a)
            id = nil
        end
        if mode == "stay" then
            local at = id and game.entity(id).pos or host.spot(e.pos, 2, 4) or e.pos
            a.post = { x = at.x, y = at.y, z = at.z }
        end
        if id then
            game.set_prop(id, "post", a.post and { a.post.x, a.post.y, a.post.z } or nil)
            game.set_prop(id, "mode", mode)
        else
            bring(p, kind, a.post)
        end
        local t = mode == "stay" and k.guards and town_near(a.post)
        host.hint(p, "Your " .. string.lower(k.name) .. (if mode == "follow" then " follows you." elseif t then " guards " .. town.title(t) .. "." elseif k.guards then " stands guard here." else " waits here."), 3)
        sound.at(k.voice, e.pos, 0.35)
    end
    write(p)
end

function M.enter(p)
    local m = { own = {}, next_hunt = game.time() + 60, shown = {} }
    mine[p] = m
    for kind, mode, post in string.gmatch(saves.data(p, "pets") or "", "(%a+)=(%a+):?([^;]*)") do
        if M.KINDS[kind] then
            local x, y, z = string.match(post, "^([^,]+),([^,]+),([^,]+)$")
            m.own[kind] = { mode = mode, post = x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) } or nil }
        end
    end
    if saves.data(p, "wolf") and not m.own.wolf then -- (won before there were others)
        m.own.wolf = { mode = "follow" }
    end
    for kind, a in m.own do
        if a.mode ~= "rest" then
            bring(p, kind, a.post)
        end
    end
end

function M.leave(p)
    if not mine[p] then
        return
    end
    M.off(p)
    M.end_hunt(p)
    for _, a in mine[p].own do
        put_away(a)
    end
    mine[p] = nil
end

function M.clear()
    table.clear(mine)
    table.clear(riders)
end

-- One more of their own, as if won just now.
function M.win(p, kind, at)
    if not mine[p] or mine[p].own[kind] then
        return
    end
    mine[p].own[kind] = { mode = "follow" }
    write(p)
    bring(p, kind, at)
    game.track("pet_" .. kind, p)
    local k = M.KINDS[kind]
    if at then
        flair.effect("heal_aura", at)
        sound.at(k.voice, at, 0.45)
    end
    if kind == "cat" then
        mine[p].next_hunt = game.time() + 25
    end
    kit.message(p, "The " .. string.lower(k.name) .. " is yours. " .. k.how .. " H: your animals.", 8)
    host.did(p, at or game.entity(p).pos)
end

-- A wild animal is right clicked. True if this answered it. use(): one of what is in the hand is gone.
function M.feed(p, id, e, item, use)
    local kind = SPECIES[e.props.species or ""]
    if not kind or not mine[p] or mine[p].own[kind] then
        return false
    end
    local k = M.KINDS[kind]
    if not item or not table.find(k.food, item) then
        host.hint(p, "A wild " .. string.lower(k.name) .. ". Feed it " .. M.food(kind) .. " to win it.", 3)
        return true
    end
    use()
    moves.swing(p, "use")
    sound.at("eat", e.pos, 0.4)
    local n = (game.prop(id, "trust" .. p) or 0) + 1
    game.stop(id)
    game.set_prop(id, "busy_until", game.time() + 14) -- it stays for more
    game.move(id, e.pos, math.deg(math.atan2(game.entity(p).pos.z - e.pos.z, game.entity(p).pos.x - e.pos.x)))
    if n >= TRUST then
        game.remove(id)
        M.win(p, kind, e.pos)
    else
        game.set_prop(id, "trust" .. p, n)
        flair.effect("heal_aura", e.pos)
        sound.at(k.voice, e.pos, 0.35)
        host.hint(p, if n == TRUST - 1 then "It likes you. Once more." else "It comes closer. Give it more.", 3)
    end
    return true
end

function M.food(kind)
    local list = {}
    for _, id in M.KINDS[kind].food do
        table.insert(list, if id == "bone" then "bones" else (string.gsub(id, "_", " ")))
    end
    return table.concat(list, " or ")
end

-- E on an animal of theirs, or of a friend. True if this answered it.
function M.use(p, id)
    local owner, kind = M.whose(id)
    if not owner then
        return false
    end
    local k = M.KINDS[kind]
    if k.ride then
        M.mount(p, id, owner, kind)
    elseif owner ~= p then
        host.hint(p, "This is " .. kit.name(owner) .. "'s " .. string.lower(k.name) .. ".", 2)
    elseif kind == "llama" then
        sound.at(k.voice, game.entity(id).pos, 0.25)
        host.packs(p)
    else
        M.turn(p, id)
    end
    return true
end

-- Follow, or stay.
function M.turn(p, id)
    local owner, kind = M.whose(id)
    if owner == p then
        M.tell(p, kind, if mine[p].own[kind].mode == "follow" then "stay" else "follow")
    end
    return owner ~= nil
end

---------------------------------------------------------------- riding

local SOFT = { water = true, leaves = true }
local function solid(x, y, z)
    local m = game.voxel({ x = x, y = y, z = z })
    return m ~= nil and not SOFT[m] and not string.find(m, "leaf") and not string.find(m, "leaves")
end

-- The floor below a place, from a step above it: its height, or nil (a wall), and whether it is water.
local function floor_at(x, y, z)
    if solid(x, y + 1.2, z) then
        return nil
    end
    local hit = game.raycast({ x = x, y = y + 1.2, z = z }, { x = 0, y = -1, z = 0 }, 12)
    if not hit then
        return y - 10, false
    end
    return hit.point.y, hit.material == "water"
end

local function open_at(x, y, z)
    local f = floor_at(x, y, z)
    if not f or f - y > 1.08 then
        return false
    end
    local up = math.max(f, y)
    return not solid(x, up + 1.7, z) and not solid(x, up + 2.3, z)
end

-- May it stand here, facing dx, dz?
local function fits(x, y, z, dx, dz)
    return open_at(x + dx * 0.75, y, z + dz * 0.75) and open_at(x + dx * 0.3 - dz * 0.35, y, z + dz * 0.3 + dx * 0.35) and open_at(x + dx * 0.3 + dz * 0.35, y, z + dz * 0.3 - dx * 0.35)
end

function M.riding(p)
    local seat = game.seat(p)
    return seat and riders[seat.on] and seat.on or nil
end

function M.mount(p, id, owner, kind)
    local ride = M.KINDS[kind].ride
    local e = game.entity(id)
    local rig = game.entity(p).rig or "player"
    if not require("people").is_person(rig) then
        host.hint(p, "Not in this suit or shape: take it off first.", 3)
        return
    elseif host.fighting(p) then
        host.hint(p, "It is too afraid of what stands here.", 3)
        return
    elseif owner ~= p and #ride.seats < 2 then
        host.hint(p, "This is " .. kit.name(owner) .. "'s " .. string.lower(M.KINDS[kind].name) .. ".", 2)
        return
    end
    local n = if owner == p then 1 else 2
    local r = riders[id]
    if r and r.seats[n] and game.entity(r.seats[n]) then
        host.hint(p, "Someone sits there already.", 2)
        return
    end
    if not r then
        if not pcall(game.set_body, id, { fixed = true, gravity = 0, mass = 300 }) then
            -- something made it walk by itself (a blow, a rift): then the engine lets nobody sit on it
            put_away(mine[owner].own[kind])
            bring(owner, kind, e.pos)
            id = mine[owner].own[kind].id
            game.set_body(id, { fixed = true, gravity = 0, mass = 300 })
        end
        game.set_prop(id, "busy", true)
        r = { kind = kind, seats = {}, yaw = e.yaw or 0, speed = 0, vy = 0, at = { x = e.pos.x, y = e.pos.y, z = e.pos.z } }
        riders[id] = r
    end
    r.seats[n] = p
    game.sit(p, id, { at = ride.seats[n], drive = false, toward = true, eye = 1.6 })
    moves.sat(p, "ride_idle")
    sound.at(M.KINDS[kind].voice, e.pos, 0.3)
    host.hint(p, if n == 1 then "Shift: faster     Space: jump     E: get off" else "E: get off", 4)
end

-- Out of the saddle. True if they sat in one.
function M.off(p)
    local id = M.riding(p)
    if not id then
        return false
    end
    local r = riders[id]
    for n, q in r.seats do
        if q == p then
            r.seats[n] = nil
        end
    end
    game.stand(p)
    moves.sat(p, nil)
    if not next(r.seats) then
        riders[id] = nil
        if game.entity(id) then
            game.set_body(id, nil)
            game.move(id, r.at, r.yaw)
            game.set_prop(id, "busy", nil)
            local owner, kind = M.whose(id)
            local a = owner and mine[owner].own[kind]
            if a and a.mode == "stay" then -- it waits where it was left
                a.post = { x = r.at.x, y = r.at.y, z = r.at.z }
                game.set_prop(id, "post", { r.at.x, r.at.y, r.at.z })
                write(owner)
            end
        end
    end
    return true
end

local function sandy(at)
    local m = game.voxel({ x = at.x, y = at.y - 0.3, z = at.z })
    return m ~= nil and string.find(m, "sand") ~= nil
end

local function ride_on(id, r, dt)
    local how = M.KINDS[r.kind].ride
    local at = r.at
    local p = r.seats[1]
    local m = p and game.entity(p) and not host.busy(p) and game.motion(p)
    local wx, wz = 0, 0
    if m and m.walking then
        wx, wz = m.walking.x or 0, m.walking.z or 0
    end
    local want = math.sqrt(wx * wx + wz * wz)
    local here, water = floor_at(at.x, at.y, at.z)
    here = here or at.y
    local swims = game.voxel({ x = at.x, y = at.y + 0.7, z = at.z }) == "water" or (water and at.y - here < 0.1)
    local top = 0
    if want > 0.1 then
        top = if game.held(p, "run") then how.run else how.walk
        top *= if swims then 0.45 elseif sandy(at) then how.sand else 1
        local to = math.deg(math.atan2(wz, wx))
        local by = (to - r.yaw + 540) % 360 - 180
        r.yaw += math.clamp(by, -how.turn * dt, how.turn * dt)
        if math.abs(by) > 100 then
            top *= 0.25 -- it slows down to turn round
        end
    end
    r.speed += math.clamp(top - r.speed, -22 * dt, 9 * dt)
    local dx, dz = math.cos(math.rad(r.yaw)), math.sin(math.rad(r.yaw))
    if r.speed > 0.05 then
        local x, z = at.x + dx * r.speed * dt, at.z + dz * r.speed * dt
        if fits(x, at.y, z, dx, dz) then
            at.x, at.z = x, z
        elseif math.abs(dx) > 0.2 and fits(x, at.y, at.z, if dx > 0 then 1 else -1, 0) then
            at.x = x
            r.speed = math.min(r.speed, how.walk * 0.7)
        elseif math.abs(dz) > 0.2 and fits(at.x, at.y, z, 0, if dz > 0 then 1 else -1) then
            at.z = z
            r.speed = math.min(r.speed, how.walk * 0.7)
        else
            r.speed = 0
        end
    end
    -- up and down: over a step the front feet lead
    local f1 = floor_at(at.x, at.y, at.z)
    local f2 = if r.speed > 0.5 then floor_at(at.x + dx * 0.5, at.y, at.z + dz * 0.5) else nil
    local floor = math.max(f1 or at.y, if f2 and f2 - at.y < 1.08 then f2 else -1e9)
    if swims then
        local _, wet = floor_at(at.x, at.y, at.z)
        local deep = game.voxel({ x = at.x, y = at.y + 0.9, z = at.z }) == "water"
        r.vy = if deep then 2.5 elseif wet then -0.6 else 0
        at.y += r.vy * dt
        if not wet and floor > at.y then
            at.y = math.min(floor, at.y + 7 * dt)
        end
    elseif at.y > floor + 0.02 or r.vy > 0 then
        r.vy -= 24 * dt
        at.y = math.max(floor, at.y + math.max(r.vy, -40) * dt)
        if solid(at.x, at.y + 2.4, at.z) then
            r.vy = math.min(r.vy, 0)
        end
        if at.y <= floor then
            r.vy = 0
        end
    else
        r.vy = 0
        at.y = math.min(floor, at.y + 7.5 * dt)
        if p and m and game.held(p, "jump") and floor - at.y < 0.1 then
            r.vy = how.jump
            at.y += 0.05
        end
    end
    game.move(id, at, r.yaw)
end

game.on("tick", function(dt)
    for id, r in riders do
        if not game.entity(id) then
            riders[id] = nil
            for _, q in r.seats do
                moves.sat(q, nil)
            end
            continue
        end
        ride_on(id, r, dt)
        for _, q in r.seats do
            moves.sat(q, if r.speed > 1 then "ride" else "ride_idle")
        end
    end
end)

game.every(0.3, function()
    for id, r in riders do
        for n, q in table.clone(r.seats) do
            local e, seat = game.entity(q), game.seat(q)
            if not e or not seat or seat.on ~= id then -- thrown off, or gone
                r.seats[n] = nil
                moves.sat(q, nil)
                if not next(r.seats) and game.entity(id) then
                    riders[id] = nil
                    game.set_body(id, nil)
                    game.move(id, r.at, r.yaw)
                    game.set_prop(id, "busy", nil)
                end
            elseif game.prop(q, "dead") or host.fighting(q) or not require("people").is_person(e.rig or "player") then
                M.off(q)
            end
        end
        if r.speed > 2 and game.entity(id) and r.vy == 0 then
            game.effect("dust", r.at)
            sound.at("hoof", r.at, 0.22)
        end
    end
end)

---------------------------------------------------------------- the salamander's ring of fire

local next_ring = {}
kit.on("damage", function(p, amount, by)
    if not mine[p] or not by or by == p or kit.is_player(by) or game.time() < (next_ring[p] or 0) then
        return
    end
    local id = M.id(p, "salamander")
    local e, s = game.entity(p), id and game.entity(id)
    if not s or mine[p].own.salamander.mode ~= "follow" or kit.dist(e.pos, s.pos) > 12 then
        return
    end
    next_ring[p] = game.time() + 12
    flair.effect("fire_burst", { x = e.pos.x, y = e.pos.y + 0.6, z = e.pos.z })
    game.ring(e.pos, 1, { color = "#ff7a28", to_radius = 4.5, seconds = 0.5 })
    game.light(p, 9, { color = "#ff8a30", strength = 4, seconds = 0.8 })
    sound.at("salamander", s.pos, 0.5)
    local from = { x = e.pos.x, y = e.pos.y, z = e.pos.z }
    game.after(0.1, function()
        for foe in combat.foes_near(from, 4.5) do
            combat.throw(foe, from, 7, 5)
            game.damage(foe, 10, p)
        end
    end)
end)

---------------------------------------------------------------- the cat's nose

-- What it can find: each says where the nearest is, if any: { pos, say, key }. A dungeon's
-- doors come from scripts/dungeon.luau, once there is one: M.entrances() = { { pos, name, big } }.
local SMELL = 120 -- metres
local function nearest(p, pos, list, say)
    local best, at = SMELL, nil
    for _, o in list do
        local d = kit.dist(o.pos, pos)
        local key = o.key or string.format("%d,%d", o.pos.x, o.pos.z)
        if d < best and d > 8 and not mine[p].shown[key] then
            best, at = d, { pos = o.pos, say = say(o), key = key }
        end
    end
    return at
end

local LOOT = {
    { { "bread", 3 }, { "coal", 6 }, { "arrow", 10 } }, { { "ingot", 3 }, { "lantern", 2 } }, { { "bone", 3 }, { "gold", 3 } },
    { { "hide", 4 }, { "ingot", 2 } }, { { "tonic", 1 }, { "gold", 2 } }, { { "starstone", 1 }, { "bread", 2 } },
}

M.FINDS = {
    function(p, pos)
        local ok, dungeon = pcall(require, "dungeon")
        if ok and type(dungeon) == "table" and dungeon.entrances then
            return nearest(p, pos, dungeon.entrances(), function(o)
                return "Your cat scratches at the way into " .. (o.name or "somewhere dark") .. "."
            end)
        end
        return nil
    end,
    function(p, pos)
        return nearest(p, pos, host.ruins(p), function()
            return "An old ruin. There is a chest nobody has opened."
        end)
    end,
    function(_, pos)
        for _ = 1, 8 do
            local at = host.spot(pos, 25, 50)
            if at and not host.avoid(at) then
                local x, z = math.floor(at.x), math.floor(at.z)
                local y = host.ground(x + 0.5, z + 0.5)
                if y and not lands.wet(x + 0.5, z + 0.5, y) then
                    return { pos = { x = x + 0.5, y = y, z = z + 0.5 }, say = "Something is buried here. Dig under the mark!", dig = true, cell = { x, y - 1, z } }
                end
            end
        end
        return nil
    end,
}

function M.end_hunt(p)
    local m = mine[p]
    local h = m and m.hunt
    if not h then
        return
    end
    m.hunt = nil
    m.next_hunt = game.time() + 240 + 180 * game.random()
    if h.mark and game.entity(h.mark) then
        game.remove(h.mark)
    end
    walk.halt(h.w)
    local id = M.id(p, "cat")
    if id then
        pcall(game.play, id, nil)
        game.set_prop(id, "busy", nil)
    end
end

-- Begin one now. False when it smells nothing.
function M.hunt(p)
    local m, id = mine[p], M.id(p, "cat")
    local e = game.entity(p)
    if not m or not id or m.hunt or m.own.cat.mode ~= "follow" or host.under(e.pos) then
        return false
    end
    for _, find in M.FINDS do
        local at = find(p, e.pos)
        if at then
            at.w, at.since, at.meow = { id = id }, game.time(), 0
            m.hunt = at
            game.stop(id)
            game.set_prop(id, "busy", true)
            host.hint(p, "Your cat smells something. Follow it!", 5)
            return true
        end
    end
    m.next_hunt = game.time() + 60
    return false
end

local function clip(h, name)
    if h.clip ~= name then
        h.clip = name
        pcall(game.play, h.w.id, name)
    end
end

local function lead(p, m, h)
    local id = M.id(p, "cat")
    local e, o = id and game.entity(id), game.entity(p)
    if not e or not o or game.time() - h.since > 240 or kit.dist(e.pos, o.pos) > 70 then
        M.end_hunt(p)
        return
    end
    local now = game.time()
    local function meow(every)
        if now >= h.meow then
            h.meow = now + every
            sound.at("cat_meow", e.pos, 0.5)
            game.float_text({ x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z }, "Meow!", { color = "#ffe9a8" })
        end
    end
    local dx, dz = h.pos.x - e.pos.x, h.pos.z - e.pos.z
    local near = kit.dist(e.pos, o.pos)
    if dx * dx + dz * dz < (if h.dig then 2.2 else 6) ^ 2 then
        if not h.there then
            h.there = now
            walk.halt(h.w)
            walk.face(h.w, h.pos)
            if h.dig then
                h.mark = game.spawn({ kind = "dig_mark", pos = h.pos, model = "dig_spot" })
            end
        end
        clip(h, if h.dig then "dig" else "sit")
        meow(4)
        if near < 9 and not h.told then
            h.told = now
            host.hint(p, h.say, 5)
            if h.key then
                m.shown[h.key] = true
            end
        end
        if h.told and not h.dig and now - h.told > 7 then
            M.end_hunt(p)
        end
    elseif near > 12 then
        walk.halt(h.w)
        clip(h, "sit")
        walk.face(h.w, o.pos)
        meow(3.5)
    else
        clip(h, nil)
        meow(7)
        if walk.go(h.w, e, h.pos, 1.6, 5.4, 2400) == "stuck" then
            h.stuck = (h.stuck or 0) + 1
            if h.stuck > 12 then
                if h.dig and kit.dist(e.pos, h.pos) < 40 then -- it is buried here, then
                    local x, z = math.floor(e.pos.x) + 1, math.floor(e.pos.z)
                    local y = host.ground(x + 0.5, z + 0.5)
                    if y then
                        h.pos, h.cell, h.stuck = { x = x + 0.5, y = y, z = z + 0.5 }, { x, y - 1, z }, 0
                        return
                    end
                end
                M.end_hunt(p)
            end
        end
    end
end

game.every(0.4, function()
    for p, m in mine do
        if m.hunt then
            lead(p, m, m.hunt)
        elseif game.time() > m.next_hunt and m.own.cat and not host.busy(p) and not host.fighting(p) then
            if not M.hunt(p) then
                m.next_hunt = game.time() + 30
            end
        end
    end
end)

-- A block was dug out: was something under a cat's mark?
function M.dug(p, x, y, z)
    for q, m in mine do
        local h = m.hunt
        if h and h.mark and h.cell[1] == x and h.cell[2] == y and h.cell[3] == z then
            for _, it in LOOT[game.random(#LOOT)] do
                host.spill(it[1], it[2], { x = x + 0.5, y = y + 0.6, z = z + 0.5 })
            end
            flair.effect("stars", { x = x + 0.5, y = y + 1, z = z + 0.5 })
            kit.message(p, "Buried treasure!", 3)
            sound.to(p, "level_up_chime", 0.35)
            local cat = M.id(q, "cat")
            if cat then
                sound.at("cat_purr", game.entity(cat).pos, 0.5)
            end
            host.found(p, h.pos)
            M.end_hunt(q)
            return
        end
    end
end

---------------------------------------------------------------- the wild ones

-- A wild cat runs from who runs at it.
local was = {}
game.every(0.5, function()
    for _, q in kit.players() do
        local before = was[q.id]
        was[q.id] = q.pos
        if before and kit.dist(before, q.pos) > 2.5 then
            for _, id in game.near(q.pos, 8, "animal") do
                local e = game.entity(id)
                if e and e.props.species == "wildcat" and (game.prop(id, "busy_until") or 0) < game.time() + 1 then
                    local dx, dz = e.pos.x - q.pos.x, e.pos.z - q.pos.z
                    local l = math.max(0.1, math.sqrt(dx * dx + dz * dz))
                    local x, z = e.pos.x + dx / l * 9, e.pos.z + dz / l * 9
                    game.set_prop(id, "busy_until", game.time() + 2.5)
                    pcall(game.walk_to, id, { x = x, y = host.ground(x, z) or e.pos.y, z = z }, { run = true, later = true })
                    host.hint(q.id, "The cat is shy. Walk up to it slowly.", 3)
                end
            end
        end
    end
end)

---------------------------------------------------------------- the screen

function M.draw(p)
    local m = mine[p]
    if not m then
        return
    end
    local list = {}
    m.pick = m.pick or 1
    for i, kind in M.ORDER do
        local a = m.own[kind]
        local k = M.KINDS[kind]
        table.insert(list, { t = k.name, on = i == m.pick,
            s = if not a then "Lives wild: " .. k.land elseif a.mode == "follow" then "With you" elseif a.mode == "rest" then "At rest" elseif k.guards then "On guard" else "Waiting" })
    end
    local kind = M.ORDER[m.pick]
    local a, k = m.own[kind], M.KINDS[kind]
    game.ui_set(p, "an_list", list)
    game.ui_set(p, "an_name", k.name)
    game.ui_set(p, "an_about", k.about)
    game.ui_set(p, "an_how", if a then k.how else "Find one in the " .. k.land .. " and right click it with " .. M.food(kind) .. ", " .. TRUST .. " times.")
    game.ui_set(p, "an_follow", a ~= nil)
    game.ui_set(p, "an_stay", a ~= nil)
    game.ui_set(p, "an_rest", a ~= nil and a.mode ~= "rest")
    game.ui_set(p, "an_stay_t", if k.guards then "Stand guard here" else "Wait here")
end

-- Returns true when the screen should close.
function M.click(p, id)
    local m = mine[p]
    if not m then
        return true
    end
    local n = tonumber(string.match(id, "^kind(%d+)$"))
    local mode = ({ a_follow = "follow", a_stay = "stay", a_rest = "rest" })[id]
    sound.to(p, "ui_click", 0.25)
    if n and M.ORDER[n] then
        m.pick = n
    elseif mode and m.own[M.ORDER[m.pick]] then
        M.tell(p, M.ORDER[m.pick], mode)
    end
    M.draw(p)
    return false
end

game.on("leave", function(p)
    was[p], next_ring[p] = nil, nil
end)

return M
