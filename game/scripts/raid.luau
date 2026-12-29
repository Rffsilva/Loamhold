-- Night raids: creatures that come for a town, its people and its walls.
-- world: none
--
-- A raider is a gloomling or a rattler whose kit behaviour is kept asleep
-- (`busy_until`), so that the class skills work on it as on any other; here
-- it is walked over whole blocks (walk.luau) and fights.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local nodes = require("nodes")
local combat = require("combat")
local town = require("town")
local walk = require("walk")
local foes = require("foes")
local R = {}

local FAR = 120 -- a town further away than this from every player has its raids worked out
local ASLEEP = 1e8

local host = {}
function R.setup(h)
    host = h
end

local all = {} -- id -> raider
local BAG, GRAB = 45, 15 -- what one raider carries off, and takes at a time
local GONE = 44 -- this far from the town center they are away with it

-- The last of a raid is dead or away: how it went.
local function over(w)
    local g = w.group
    if not g then
        return
    end
    g.left -= 1
    if g.left <= 0 and g.t.builds[1] and town.towns[g.t.name] == g.t then
        local t = g.t
        local lost = t.raid and t.raid.lost or 0
        town.tell(t, "The raid is over: " .. g.fell .. " of " .. g.n .. " fell. " .. (if next(g.took) then "They got away with " .. town.cost_text(g.took) else "They got nothing") .. (if lost > 0 then ", and you lost " .. lost .. " people" else ""), 9)
        t.raid = nil
        sound.at("bell", town.middle_of(t.builds[1]), 0.3)
    end
end

-- They fall: what they carried goes back.
kit.on("death", function(id)
    local w = all[id]
    if w then
        all[id] = nil
        walk.halt(w)
        if w.group then
            w.group.fell += 1
        end
        if w.bag then
            town.recover(w.t, w.bag.res, w.bag.n)
            town.tell(w.t, "Taken back: " .. w.bag.n .. " " .. town.good(w.bag.res))
        end
        over(w)
    end
end)

local function away(w, e)
    if w.group and w.bag then
        w.group.took[w.bag.res] = (w.group.took[w.bag.res] or 0) + w.bag.n
    end
    all[w.id] = nil
    walk.halt(w)
    game.effect("poof", e.pos)
    game.remove(w.id)
    over(w)
end

-- The warehouse nearest to a raider.
local function store_near(t, pos)
    local best, at
    for _, b in t.builds do
        if b.done and town.B[b.kind].store then
            local d = kit.dist(town.middle_of(b), pos)
            if not best or d < best then
                best, at = d, b
            end
        end
    end
    return at or t.builds[1]
end

-- A hand in the warehouse: one good into the bag.
local function grab(w, e)
    if w.bag then
        w.bag.n += select(2, town.steal(w.t, GRAB, w.bag.res))
    else
        local res, n = town.steal(w.t, GRAB)
        if n > 0 then
            w.bag = { res = res, n = n }
            game.attach(w.id, if e.kind == "rattler" then "torso" else "body", town.load_model(res), { offset = { x = -0.3, y = 0.3, z = 0 } })
        end
    end
    town.alarm(w.t, "Raiders are in your warehouse!")
    sound.at("dig", e.pos, 0.25, "planks")
    if w.bag and (w.bag.n >= BAG or w.bag.n == w.bag.last) then
        w.flee = game.time() + 30
    end
    if w.bag then
        w.bag.last = w.bag.n
    end
end

local function clip(w, name)
    if w.clip ~= name then
        w.clip = name
        pcall(game.play, w.id, name)
    end
end

-- A building next to a raider, the one towards `to` first.
local function beside(e, to)
    local d = combat.flat({ x = to.x - e.pos.x, y = 0, z = to.z - e.pos.z })
    for _, s in { { d.x, d.z }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
        for _, r in { 0.8, 1.5 } do
            local b = town.building_at(e.pos.x + s[1] * r, e.pos.z + s[2] * r)
            if b and b.prog > 0 and b.kind ~= "farm" and e.pos.y < b.y + 5 then
                return b
            end
        end
    end
    return nil
end

local function think(w, now)
    local e = game.entity(w.id)
    if not e then -- let go in the morning, or far from everyone
        if w.group and w.bag then
            w.group.took[w.bag.res] = (w.group.took[w.bag.res] or 0) + w.bag.n
        end
        all[w.id] = nil
        walk.halt(w)
        over(w)
        return
    end
    local busy = game.prop(w.id, "busy_until") or 0
    if busy < ASLEEP then
        if busy > now then
            walk.halt(w) -- stunned, frozen or scared
            return
        end
        game.set_prop(w.id, "busy_until", ASLEEP * 2)
        game.stop(w.id)
    end
    local t = w.t
    if not t.builds[1] or now < (w.stay or 0) then -- in the middle of a blow
        return
    end
    if w.flee then
        local m = town.middle_of(t.builds[1])
        local d = combat.flat({ x = e.pos.x - m.x, y = 0, z = e.pos.z - m.z })
        if now > w.flee or kit.dist(e.pos, m) > GONE then
            away(w, e)
            return
        end
        local x, z = e.pos.x + d.x * 10, e.pos.z + d.z * 10
        local how = walk.go(w, e, { x = x, y = nodes.ground(x, z) or e.pos.y, z = z }, 3, 3.8, 700)
        clip(w, if how == "walking" then "walk" else nil)
        if how == "stuck" then
            w.flee = math.min(w.flee, now + 8)
        end
        return
    end
    local far = e.kind == "rattler"
    -- the nearest of the people, else the town center
    local best, prey = 13, nil
    for _, u in t.units do
        local o = game.entity(u.id)
        local d = o and kit.dist(o.pos, e.pos)
        if d and d < best then
            best, prey = d, o
        end
    end
    for _, q in kit.players() do
        local d = kit.dist(q.pos, e.pos)
        if d < best and not health.is_dead(q.id) and not game.prop(q.id, "hidden") then
            best, prey = d, game.entity(q.id)
        end
    end
    local goal = if prey then prey.pos else town.middle_of(store_near(t, e.pos))
    if prey and best < (if far then 11 else 1.7) and (not far or game.can_see(w.id, prey.id)) then
        walk.halt(w)
        if now >= w.next then
            w.next = now + (if far then 2.6 else 1.3)
            walk.face(w, prey.pos)
            w.clip = nil
            if far then
                w.stay = now + foes.SHOT
                foes.draw(w.id, prey.id, { speed = 22, gravity = 4, damage = 6 * w.might, sound = "bow_shot" })
            else
                w.stay = now + 0.6
                foes.blow(w.id, "attack", 0.6, 0.35, function(at)
                    local o = foes.still(at, prey.id, 2.1)
                    if o then
                        game.damage(prey.id, 6 * w.might, w.id)
                        sound.at("tool_hit", o.pos, 0.3)
                        game.effect("hit", { x = o.pos.x, y = o.pos.y + 1, z = o.pos.z })
                    end
                end)
            end
        end
        return
    end
    local how = walk.go(w, e, goal, if prey then (if far then 8 else 1.2) else 1, 3.4, 1300)
    clip(w, if how == "walking" then "walk" else nil)
    if how == "stuck" or not prey then
        local b = beside(e, goal)
        if b and (how == "stuck" or b.kind ~= "wall" or not w.way) then
            walk.halt(w)
            w.to = { x = goal.x, y = goal.y, z = goal.z }
            w.short, w.again = true, now + 2
            if now >= w.next then
                w.next = now + 1.2
                walk.face(w, town.middle_of(b))
                w.clip = nil
                w.stay = now + 0.6
                foes.blow(w.id, "attack", 0.6, 0.35, function(at)
                    if town.B[b.kind].store and b.done and not b.gone and town.rich(t) then
                        grab(w, at)
                    else
                        town.hurt(b, 9 * w.might, at.pos)
                    end
                end)
            end
        end
    end
end

local tick = 0
game.on("tick", function()
    tick += 1
    local now = game.time()
    for id, w in all do
        if (id + tick) % 7 == 0 then
            think(w, now)
        end
    end
end)

-- Which side raiders could come from: over land.
local function open_side(t)
    local m = town.middle_of(t.builds[1])
    local side = game.random(0, 7)
    for k = 0, 7 do
        local a = (side + k) * math.pi / 4
        local y = nodes.ground(m.x + math.cos(a) * 38, m.z + math.sin(a) * 38)
        if y and y >= 1 then
            return (side + k) % 8
        end
    end
    return side
end

local COMPASS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }

-- A raid comes out of the dark towards the town.
-- `side`: 0 to 7, from the east round to the south; nil: any.
function R.raid(t, n, side)
    local home = t.builds[1]
    local m = town.middle_of(home)
    side = side or open_side(t)
    local made, might = 0, town.might(t)
    local group = { t = t, took = {}, left = 0, fell = 0, n = 0 }
    for try = 1, n * 8 do
        if made >= n then
            break
        elseif made == 0 and try % 6 == 0 then
            side = (side + 1) % 8 -- water on this side
        end
        local a = side * math.pi / 4 + (game.random() - 0.5) * 0.7
        local r = 34 + game.random() * 12
        local x, z = m.x + math.cos(a) * r, m.z + math.sin(a) * r
        local y = nodes.ground(x, z)
        if y and y >= 1 and not town.building_at(x, z) and walk.height(math.floor(x), math.floor(z)) then
            local roll = game.random()
            local id = host.spawn_foe(if roll < 0.7 then "gloomling" else "rattler", { x = x, y = y + 0.05, z = z }, false, might, { raid = true, busy_until = ASLEEP * 2 })
            if id then
                all[id] = { id = id, t = t, next = 0, group = group, might = might }
                made += 1
                group.left, group.n = made, made
            end
        end
    end
    if made > 0 then
        t.alarmed = game.time() + 8
        t.raid = { side = side, from = COMPASS[side + 1], n = made, group = group, lost = 0 }
        town.tell(t, "Raiders from the " .. COMPASS[side + 1] .. ": " .. made .. " of them", 6)
        sound.at("horn", m, 0.6)
    end
    return made
end

-- One raider at a place (the developer menu).
function R.one(t, kind, pos)
    local id = host.spawn_foe(kind, pos, false, 1, { raid = true, busy_until = ASLEEP * 2 })
    if id then
        all[id] = { id = id, t = t, next = 0, might = 1 }
    end
    return id
end

-- Called at dusk, `seconds` before night: who will come tonight, and from where, is known now.
function R.dusk(seconds)
    for _, t in town.towns do
        if not t.loading and t.builds[1].done and not t.raid then
            if (t.nights or 0) >= 1 and game.random() >= 0.12 * town.rank("quiet") then
                local side = open_side(t)
                t.raid = { side = side, from = COMPASS[side + 1], n = town.raiders(t), at = game.time() + seconds, lost = 0 }
                town.tell(t, "Raiders gather in the " .. COMPASS[side + 1] .. ": " .. t.raid.n .. " of them. They come at nightfall", 9)
                sound.at("horn", town.middle_of(t.builds[1]), 0.35)
            else
                t.calm = true
            end
        end
    end
end

-- Where the raiders of a town are now, all together: a place, and how many; or nil.
function R.where(t)
    local x, z, n = 0, 0, 0
    for id, w in all do
        local e = w.t == t and w.group and game.entity(id)
        if e then
            x, z, n = x + e.pos.x, z + e.pos.z, n + 1
        end
    end
    return if n > 0 then { x = x / n, z = z / n } else nil, n
end

-- How the raid on a town stands, in a line (nil: none), and its colour.
function R.news(t)
    local r = t.raid
    if not r then
        return nil
    elseif r.at then
        return "Raiders gather in the " .. r.from .. ": " .. r.n .. " come in " .. math.max(1, math.ceil(r.at - game.time())) .. " s", "#FFC23D"
    end
    local g, now = r.group, game.time()
    local m, near, robbed, runs = town.middle_of(t.builds[1]), math.huge, false, 0
    for id, w in all do
        local e = w.group == g and game.entity(id)
        if e then
            near = math.min(near, kit.dist(e.pos, m))
            robbed = robbed or (w.bag ~= nil and not w.flee)
            runs += if w.flee and w.bag then 1 else 0
        end
    end
    local what
    if robbed then
        what = "they are in your warehouse"
    elseif runs > 0 then
        what = runs .. " run off with your goods"
    else
        for _, b in t.builds do
            if b.hit and now - b.hit < 4 then
                what = "they break your " .. string.lower(town.B[b.kind].name)
                break
            end
        end
    end
    what = what or (if near < 1e6 then math.floor(near) .. " m from the hall" else "far off")
    return "Raid from the " .. r.from .. ": " .. g.left .. " left, " .. what, "#FF6A5A"
end

-- Whoever is near a town that is raided, or founded it, sees it at the top of the screen.
game.every(0.5, function()
    for _, q in kit.players() do
        local text, color
        for _, t in town.towns do
            if t.raid and t.builds[1] and (t.p == q.id or kit.dist(q.pos, town.middle_of(t.builds[1])) < FAR) then
                text, color = R.news(t)
            end
        end
        game.ui_set(q.id, "t_raid", text)
        game.ui_set(q.id, "t_raidc", color)
    end
end)

-- Called when night falls.
function R.nightfall()
    for _, t in town.towns do
        local near = false
        for _, q in kit.players() do
            near = near or (t.builds[1] ~= nil and kit.dist(q.pos, town.middle_of(t.builds[1])) < FAR)
        end
        if not t.loading and t.builds[1].done then
            t.nights = (t.nights or 0) + 1
            local plan, calm = t.raid, t.calm
            t.raid, t.calm = nil, nil
            if plan and not plan.at then
                t.raid = plan -- the last one is still here
            elseif plan or (not calm and t.nights > 1 and game.random() >= 0.12 * town.rank("quiet")) then -- the first night is quiet
                local n = if plan then plan.n else town.raiders(t)
                if near then
                    R.raid(t, n, plan and plan.side)
                else -- nobody is there to see it
                    local text = town.raid_news(town.raid_unseen(t, n))
                    for _, q in kit.players() do
                        host.note(q.id, "Word from the " .. string.lower(town.title(t)) .. ": " .. text, 9)
                    end
                end
            end
            t.dirty = true
        end
    end
end

function R.clear()
    table.clear(all)
    game.ui_set(nil, "t_raid", nil)
end

return R
