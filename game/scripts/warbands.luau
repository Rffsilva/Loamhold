-- The dead of the lands, and how each people fights. They come as a band that
-- thinks as one: a Roman patrol closes its shields, others hide, call or rise again.
-- world: none
--
-- M.band(people, pos, o) puts a band in the world; see PEOPLES for what each is made of. A
-- member is walked here: straight on while the ground lets it (so that a line stays a line),
-- else by stride.luau. Bands nobody is near are let go, and whoever asked for them may ask again.

local kit = require("kit/core")
local health = require("kit/health")
local combat = require("combat")
local danger = require("danger")
local flair = require("flair")
local flames = require("flames")
local foes = require("foes")
local moves = require("moves")
local nodes = require("nodes")
local sound = require("sound")
local stride = require("stride")
local walk = require("walk")
local M = {}

-- kind -> what one of them is. drops: how many of each on average, worth: what beating it teaches.
M.KINDS = {
    legionary = { name = "Dead legionary", rig = "dead_legionary", hp = 62, damage = 11, speed = 2.5, run = 3.3, reach = 2, clip = "attack", long = 0.75, lands = 0.3, every = 1.9, shield = true, worth = 18, drops = { bone = 1, ingot = 0.25, gold = 0.3 } },
    sagittarius = { name = "Dead archer", rig = "dead_archer", hp = 34, damage = 9, speed = 2.5, run = 3.2, shoots = 17, every = 3.2, bow = "bonebow", worth = 15, drops = { arrow = 4, bone = 1, gold = 0.2 } },
    centurion = { name = "Dead centurion", rig = "dead_centurion", hp = 170, damage = 17, speed = 2.5, run = 3.4, reach = 2.2, clip = "strike", long = 1.2, lands = 0.68, every = 2.1, shield = true, worth = 60, scale = 1.12, drops = { gold = 4, ingot = 2, tonic = 0.5 } },
    -- the Bull Demon King's court (dodges: seconds between two blows he steps out of; throws: seconds the fire is seen coming)
    monk = { name = "Demon monk", rig = "zombie_monk", hp = 78, damage = 14, speed = 2.6, run = 3.6, reach = 2.1, clip = "attack", long = 0.8, lands = 0.42, every = 1.7, dodges = 3.2, worth = 22, drops = { bone = 1, gold = 0.4, tea_leaves = 0.3 } },
    ember = { name = "Fire demon", rig = "zombie_ember", hp = 46, damage = 9, speed = 2.2, run = 3, throws = 1.1, shoots = 12, clip = "attack", every = 4.5, worth = 18, drops = { coal = 1, sulfur = 0.6 } },
    horned = { name = "Horned lieutenant", rig = "zombie_horned", hp = 300, damage = 21, speed = 2.6, run = 3.2, reach = 2.5, clip = "attack", long = 1.1, lands = 0.6, every = 2.2, rushes = 7, worth = 80, scale = 1.5, drops = { gold = 4, ingot = 2, sulfur = 2, tonic = 0.5 } },
    -- the forest: quick and light, deadly from behind
    clansman = { name = "Dead clansman", rig = "dead_clansman", hp = 46, damage = 13, speed = 2.6, run = 4.7, reach = 2, clip = "attack", long = 0.75, lands = 0.3, every = 1.6, worth = 18, drops = { bone = 1, rope = 0.3, gold = 0.3 } },
    hunter = { name = "Dead hunter", rig = "dead_hunter", hp = 34, damage = 9, speed = 2.6, run = 4, shoots = 16, every = 3, bow = "bonebow", worth = 15, drops = { arrow = 4, bone = 1, gold = 0.2 } },
    druid = { name = "Dead druid", rig = "dead_druid", hp = 52, damage = 12, speed = 2, run = 2.8, shoots = 15, every = 4.2, worth = 26, drops = { vervain_seeds = 0.6, vervain = 1, gold = 0.6 } },
    archdruid = { name = "Dead archdruid", rig = "dead_archdruid", hp = 190, damage = 17, speed = 2, run = 2.8, shoots = 17, every = 3, scale = 1.14, worth = 60, drops = { gold = 4, healing_draught = 1.5, amber = 3 } },
    wicker = { name = "Man of willow", rig = "dead_wicker", hp = 210, damage = 22, speed = 1.8, run = 3, reach = 2.7, clip = "strike", long = 1.3, lands = 0.7, every = 2.6, scale = 1.5, worth = 60, drops = { rope = 3, carbon = 1.5, gold = 2 } },
    -- the mountains: they throw from where one can't reach them, and are weak once one can
    slinger = { name = "Dead slinger", rig = "dead_slinger", hp = 32, damage = 8, speed = 2.6, run = 4, shoots = 20, every = 2.6, reach = 1.9, clip = "attack", long = 0.75, lands = 0.3, worth = 17, drops = { bone = 1, nuts = 0.6, gold = 0.2 } },
    spearman = { name = "Dead spear thrower", rig = "dead_spearman", hp = 40, damage = 14, speed = 2.6, run = 4, shoots = 17, every = 3.4, reach = 2.2, clip = "attack", long = 0.75, lands = 0.3, worth = 20, drops = { bone = 1, qompi = 0.4, gold = 0.3 } },
    clubman = { name = "Dead warrior of the sun", rig = "dead_clubman", hp = 62, damage = 14, speed = 2.6, run = 4, reach = 2, clip = "attack", long = 0.75, lands = 0.3, every = 1.8, shield = true, worth = 20, drops = { bone = 1, copper = 0.4, gold = 0.3 } },
    sunpriest = { name = "Dead priest of the sun", rig = "dead_sunpriest", hp = 56, damage = 16, speed = 2, run = 3, shoots = 18, every = 4.4, reach = 1.9, clip = "attack", long = 0.75, lands = 0.3, worth = 28, drops = { silver = 0.8, nuts = 1, gold = 0.6 } },
    sapa = { name = "The Sapa, son of the sun", rig = "dead_sapa", hp = 240, damage = 20, speed = 2.2, run = 3.2, shoots = 20, every = 3, reach = 2.2, clip = "strike", long = 1.2, lands = 0.68, scale = 1.15, worth = 60, drops = { gold = 4, silver = 4, qompi = 3 } },
    -- the desert: slow, and up again as long as their priest stands
    mummy = { name = "Mummy", rig = "dead_mummy", hp = 58, damage = 15, speed = 1.2, run = 2.1, reach = 2, clip = "attack", long = 0.95, lands = 0.42, every = 2.2, worth = 18, drops = { cloth = 0.5, papyrus = 0.3, gold = 0.3 } },
    tombguard = { name = "Guard of the tomb", rig = "dead_tombguard", hp = 74, damage = 16, speed = 1.3, run = 2.3, reach = 2.1, clip = "attack", long = 0.85, lands = 0.36, every = 2, shield = true, worth = 22, drops = { copper = 0.5, bone = 1, gold = 0.4 } },
    bowman = { name = "Dead bowman", rig = "dead_bowman", hp = 34, damage = 9, speed = 1.5, run = 2.4, shoots = 18, every = 3.4, bow = "bonebow", worth = 16, drops = { arrow = 4, bone = 1, gold = 0.2 } },
    embalmer = { name = "Priest of the jackal", rig = "dead_embalmer", hp = 78, damage = 7, speed = 1.4, run = 2.3, shoots = 16, every = 6, reach = 1.7, clip = "attack", long = 0.75, lands = 0.3, raises = true, worth = 40, drops = { papyrus = 3, salt = 2, gold = 1.5 } },
    -- the snowfields: fast, and never alone for long
    draugr = { name = "Draugr", rig = "dead_draugr", hp = 38, damage = 7, speed = 2.8, run = 5.4, reach = 2, clip = "attack", long = 0.7, lands = 0.28, every = 1.4, calls = true, worth = 18, drops = { bone = 1, barley = 0.6, gold = 0.3 } },
    shieldman = { name = "Draugr with a shield", rig = "dead_shieldman", hp = 56, damage = 9, speed = 2.6, run = 4.6, reach = 2, clip = "attack", long = 0.75, lands = 0.3, every = 1.7, shield = true, calls = true, worth = 20, drops = { bone = 1, ingot = 0.3, gold = 0.3 } },
    berserker = { name = "Berserker", rig = "dead_berserker", hp = 64, damage = 9, speed = 2.8, run = 6, reach = 2.1, clip = "attack", long = 0.65, lands = 0.26, every = 1.05, calls = true, worth = 28, drops = { hide = 1.5, beer = 0.4, gold = 0.6 } },
    huntsman = { name = "Dead huntsman", rig = "dead_huntsman", hp = 32, damage = 9, speed = 2.8, run = 5, shoots = 18, every = 2.7, bow = "bonebow", worth = 16, drops = { arrow = 4, bone = 1, gold = 0.2 } },
    jarl = { name = "The Jarl", rig = "dead_jarl", hp = 230, damage = 21, speed = 2.6, run = 5, reach = 2.7, clip = "strike", long = 1.2, lands = 0.68, every = 2, scale = 1.16, breaks = true, worth = 60, drops = { gold = 5, sailcloth = 3, beer = 3 } },
    pharaoh = { name = "The Pharaoh", rig = "dead_pharaoh", hp = 250, damage = 19, speed = 1.5, run = 2.4, shoots = 17, every = 3.4, scale = 1.15, worth = 60, drops = { gold = 5, papyrus = 4, salt = 4 } },
}
for kind in M.KINDS do
    combat.FOES["dead_" .. kind] = true
end

local bands = {}
local unit_of = {} -- entity id -> its unit
M.bands, M.unit_of = bands, unit_of
M.risen = {} -- entity id -> true: it was raised, and leaves nothing

-- playing(q): is this player in the world to be fought? harm(): how hard the world is (1 = as meant)
local host = {
    playing = function(_q)
        return true
    end,
}
function M.setup(h)
    host = h
end

local function up(pos, y)
    return { x = pos.x, y = pos.y + y, z = pos.z }
end

local function say(band, text, seconds)
    for _, q in kit.players() do
        if host.playing(q) and kit.dist(q.pos, band.pos) < 40 then
            host.hint(q.id, text, seconds or 4)
        end
    end
end

---------------------------------------------------------------- getting about

local function drop(u)
    u.goal = nil
end

-- On to a place, straight if the ground lets it. clip: what it plays on the way.
local function go(u, e, pos, near, speed, clip)
    local dx, dz = pos.x - e.pos.x, pos.z - e.pos.z
    local d = math.sqrt(dx * dx + dz * dz)
    if d <= near then
        drop(u)
        if u.astray then
            stride.halt(u)
            u.astray = nil
        end
        return "there"
    end
    if u.astray and game.time() < u.astray then
        return stride.go(u, e, pos, near, speed, nil, clip)
    elseif u.astray then
        stride.halt(u)
        u.astray = nil
    end
    u.goal, u.pace, u.within = pos, speed, near
    stride.clip(u, clip)
    return "walking"
end

local function face(u, e, pos)
    local yaw = math.deg(math.atan2(pos.z - e.pos.z, pos.x - e.pos.x))
    if not u.facing or math.abs((yaw - u.facing + 180) % 360 - 180) > 4 then
        u.facing = yaw
        game.move(u.id, e.pos, yaw)
    end
end

local function stand(u, clip)
    drop(u)
    if u.astray then
        stride.halt(u)
        u.astray = nil
    end
    stride.clip(u, clip)
end

local tick = 0
game.on("tick", function(dt)
    tick += 1
    for id, u in unit_of do
        local goal = u.goal
        if not goal then
            continue
        end
        local at = u.spot
        local dx, dz = goal.x - at.x, goal.z - at.z
        local d = math.sqrt(dx * dx + dz * dz)
        if d <= u.within then
            u.goal = nil
            continue
        end
        local step = math.min(d, u.pace * dt)
        at.x += dx / d * step
        at.z += dz / d * step
        if (tick + id) % 3 == 0 then
            local ahead = game.raycast({ x = at.x, y = at.y + 1.25, z = at.z }, { x = dx / d, y = 0, z = dz / d }, 0.45)
            local floor = not ahead and game.raycast({ x = at.x, y = at.y + 1.3, z = at.z }, { x = 0, y = -1, z = 0 }, 2.6)
            if floor and u.band.how.wary and game.voxel({ x = at.x, y = floor.point.y - 0.1, z = at.z }) == "lava" then
                floor = nil
            end
            if floor then
                u.floor = floor.point.y
            elseif u.band.how.wary then -- (finds its own way round: see Court)
                u.goal, u.blocked = nil, true
                at.x -= dx / d * 0.4
                at.z -= dz / d * 0.4
            else -- a wall or a hole: by the long way for a while
                u.goal, u.astray = nil, game.time() + 2.5
                at.x -= dx / d * 0.3
                at.z -= dz / d * 0.3
            end
        end
        if u.floor then
            at.y += math.clamp(u.floor + 0.02 - at.y, -9 * dt, 7 * dt)
        end
        local wish = if u.look then math.deg(math.atan2(u.look.z - at.z, u.look.x - at.x)) else math.deg(math.atan2(dz, dx))
        local turn = (wish - (u.facing or wish) + 180) % 360 - 180
        u.facing = (u.facing or wish) + math.clamp(turn, -240 * dt, 240 * dt)
        if (tick + id) % 2 == 0 then
            game.move(id, at, u.facing)
        end
    end
end)

---------------------------------------------------------------- a band

-- o: list (kinds, else what the people's `count` gives), yaw, guard (stays by its place),
-- far (metres it follows anyone, 34), gone (called when nobody was near for long),
-- beaten (called with who did it when the last one falls), floor (true below ground).
function M.band(people, pos, o)
    o = o or {}
    local how = M.PEOPLES[people]
    local lv = if o.floor then danger.LEVELS[1] else danger.at(pos) -- (the deep is as strong as it is: no threat level there)
    local band = {
        lv = lv, people = people, how = how, home = pos, pos = pos, yaw = math.rad(o.yaw or game.random(360)), units = {}, state = "calm", next = 0,
        guard = o.guard, floor = o.floor, far = (o.far or 34) * (lv.leash / danger.LEVELS[1].leash), gone = o.gone, beaten = o.beaten, seen = game.time(), sees = o.sees or 20, name = o.name,
    }
    local list = o.list or how.list(o.count or 4)
    band.first = #list
    for i, kind in list do
        M.join(band, kind, how.slot(band, i, #list, band.pos, band.yaw), o)
    end
    table.insert(bands, band)
    if how.made then
        how.made(band)
    end
    return band
end

function M.join(band, kind, pos, o)
    local k = M.KINDS[kind]
    local y = pos.y
    if not (o and o.floor) then
        local top = game.raycast({ x = pos.x, y = pos.y + (if o and o.guard then 2.3 else 5), z = pos.z }, { x = 0, y = -1, z = 0 }, 12)
        y = if top then top.point.y else y
        if not k.shoots then -- those with a bow may sit up in a tree, the others stand under it
            for i = 0, 4 do
                local x, z = pos.x + (band.home.x - pos.x) * i * 0.12, pos.z + (band.home.z - pos.z) * i * 0.12
                local low = nodes.ground(x, z)
                if low and combat.room({ x = x, y = low + 0.1, z = z }) then
                    pos, y = { x = x, y = low, z = z }, low
                    break
                end
            end
        end
    end
    pos = { x = pos.x, y = y + 0.05, z = pos.z }
    local id = game.spawn({ kind = "dead_" .. kind, name = k.name, pos = pos, yaw = math.deg(band.yaw), rig = k.rig, scale = k.scale, props = danger.body(k.hp, band.lv.health) })
    if not id then
        return nil
    end
    game.set_movement({ walk = k.speed, run = k.run, jump = 1.235 }, id)
    if k.bow then
        foes.arm(id, k.bow)
    end
    if band.lv.harm ~= 1 then -- its kind, but it hits harder
        band.sorts = band.sorts or {}
        band.sorts[kind] = band.sorts[kind] or setmetatable({ damage = k.damage * band.lv.harm }, { __index = k })
        k = band.sorts[kind]
    end
    local u = { id = id, kind = kind, sort = k, band = band, spot = { x = pos.x, y = pos.y, z = pos.z }, facing = math.deg(band.yaw), next = game.time() + 1 + game.random(), stay = 0, i = #band.units + 1 }
    table.insert(band.units, u)
    unit_of[id] = u
    return u
end

function M.remove(band)
    if band.how.over then
        band.how.over(band)
    end
    band.over = true
    for _, u in band.units do
        unit_of[u.id] = nil
        walk.halt(u)
        if game.entity(u.id) then
            game.remove(u.id)
        end
    end
    local i = table.find(bands, band)
    if i then
        table.remove(bands, i)
    end
end

function M.clear()
    for _, band in table.clone(bands) do
        M.remove(band)
    end
end

local function busy(u, now)
    local ill = combat.status(u.id)
    if foes.stunned(u.id) or (ill and ill.root > now) then
        stand(u, nil)
        return true
    end
    u.slow = if ill and ill.slow > now then ill.by else 1
    return now < u.stay
end

-- One blow at someone in reach. Returns whether it was begun.
local function strike(u, e, prey, now)
    local k = u.sort
    if now < u.next or not k.reach then
        return false
    end
    stand(u, nil)
    face(u, e, prey.pos)
    u.next, u.stay = now + k.every * (0.9 + 0.3 * game.random()), now + k.long
    u.open = now + k.long + 0.35 -- the shield is aside for the blow, and a moment more
    u.clip = nil
    sound.at("whoosh", e.pos, 0.25)
    foes.blow(u.id, k.clip, k.long, k.lands, function(at)
        if foes.still(at, prey.id, k.reach + 0.4) then
            game.damage(prey.id, k.damage, u.id)
        end
    end)
    return true
end

local function shoot(u, e, prey, now)
    if now < u.next or not game.can_see(u.id, prey.id) then
        return false
    end
    stand(u, nil)
    face(u, e, prey.pos)
    u.next, u.stay, u.clip = now + u.sort.every * (0.9 + 0.4 * game.random()), now + foes.SHOT, nil
    foes.draw(u.id, prey.id, { speed = 15, gravity = 12, high = 2, damage = u.sort.damage, bow = u.sort.bow, arrow = u.sort.arrow })
    return true
end
M.busy, M.strike, M.shoot, M.go, M.stand, M.face, M.say = busy, strike, shoot, go, stand, face, say

-- Who the band is after: the nearest one it can see, for as long as they stay near its place.
local function prey_of(band, now)
    local best, prey, near = nil, nil, 1e9
    for _, u in band.units do -- called out by somebody (an assassin's decoy, an avatar of earth)
        local to = combat.taunted(u.id)
        local q = to and game.entity(to)
        if q and kit.dist(q.pos, band.home) < band.far then
            best = kit.dist(q.pos, band.pos)
            return q, best, best
        end
    end
    for _, q in kit.players() do
        if host.playing(q) and not health.is_dead(q.id) then
            local d = kit.dist(q.pos, band.pos)
            near = math.min(near, d)
            local far = if band.angry and band.angry > now then band.sees * 1.8 elseif game.prop(q.id, "hidden") then 0 elseif q.crouching then band.sees * 0.4 else band.sees
            if d < far and (not best or d < best) and kit.dist(q.pos, band.home) < band.far and math.abs(q.pos.y - band.pos.y) < 9 then
                local sees = band.prey == q.id and now < (band.lost or 0)
                if not sees then
                    for _, u in band.units do
                        if game.can_see(u.id, q.id) then
                            sees = true
                            band.lost = now + 4
                            break
                        end
                    end
                end
                if sees then
                    best, prey = d, q
                end
            end
        end
    end
    for _, u in danger.troops() do -- (soldiers somebody brought along)
        local o = game.entity(u.id)
        local d = if o then kit.dist(o.pos, band.pos) else math.huge
        near = math.min(near, d)
        if d < band.sees and (not best or d < best) and kit.dist(o.pos, band.home) < band.far and math.abs(o.pos.y - band.pos.y) < 9 then
            best, prey = d, o
        end
    end
    return prey, best, near
end

-- Those near a place who stand about hear that somebody is there (not those who hide: they wait).
function M.rouse(pos, far)
    local now = game.time()
    for _, band in bands do
        if not band.floor and band.state ~= "low" and kit.dist(band.pos, pos) < far then
            band.angry = math.max(band.angry or 0, now + 12)
        end
    end
end

---------------------------------------------------------------- Rome: patrols, and the wall of shields

local ACROSS, BEHIND = 1.02, 5.5

local function count(band)
    local front, back = {}, {}
    for _, u in band.units do
        table.insert(if u.sort.shoots then back else front, u)
    end
    return front, back
end

-- A place in the ranks: x metres to the left of the middle, z metres ahead of it.
local function rank(pos, yaw, left, ahead)
    local c, s = math.cos(yaw), math.sin(yaw)
    return { x = pos.x + c * ahead + s * left, y = pos.y, z = pos.z + s * ahead - c * left }
end

local Rome = {}

-- Four: three shields and a bow. Eight: four in front, four bows behind them. More: an officer, too.
function Rome.list(n)
    local l = {}
    for i = 1, math.min(n, 8) do
        l[i] = if i == 4 and n <= 4 or i > 4 then "sagittarius" else "legionary"
    end
    if n > 8 then
        table.insert(l, 3, "centurion")
    end
    return l
end

function Rome.slot(_band, i, n, pos, yaw)
    local wide = if n > 4 then 4 else 2
    return rank(pos, yaw, ((i - 1) % wide - (wide - 1) / 2) * 1.3, -((i - 1) // wide) * 1.5)
end

local function march(band, now)
    -- two by two round their post
    if band.guard then
        for i, u in band.units do
            local e = game.entity(u.id)
            if e and not busy(u, now) then
                local to = band.how.slot(band, i, #band.units, band.home, band.yaw)
                if go(u, e, to, 0.4, u.sort.speed, "walk") == "there" then
                    stand(u, if u.sort.shield then "guard" else nil)
                    face(u, e, rank(to, band.yaw, 0, 5))
                end
            end
        end
        band.pos = band.home
        return
    end
    if not band.way or kit.dist(band.pos, band.way) < 1.5 or now > band.tired then
        band.leg = ((band.leg or 0) + 1) % 5
        local a = band.leg * math.pi * 0.4 + band.home.x
        band.way = { x = band.home.x + math.cos(a) * 13, y = band.home.y, z = band.home.z + math.sin(a) * 13 }
        band.tired = now + 22
    end
    local dx, dz = band.way.x - band.pos.x, band.way.z - band.pos.z
    local d = math.sqrt(dx * dx + dz * dz)
    band.yaw = math.atan2(dz, dx)
    local step = math.min(d, 1.5 * M.EVERY)
    band.pos = { x = band.pos.x + dx / math.max(d, 0.1) * step, y = band.pos.y, z = band.pos.z + dz / math.max(d, 0.1) * step }
    for i, u in band.units do
        local e = game.entity(u.id)
        if e and not busy(u, now) then
            u.look = nil
            if i == 1 then
                band.pos.y = e.pos.y
            end
            if go(u, e, band.how.slot(band, i, #band.units, band.pos, band.yaw), 0.3, 1.9, "walk") == "there" then
                stand(u, nil)
            end
        end
    end
end

function Rome.think(band, prey, d, now)
    if not prey then
        if band.state ~= "calm" then
            band.state, band.way = "calm", nil
            band.pos = band.units[1] and game.entity(band.units[1].id) and table.clone(game.entity(band.units[1].id).pos) or band.pos
        end
        march(band, now)
        return
    end
    local front, back = count(band)
    if band.state == "calm" then
        band.state, band.form = "wall", now + 0.4
        sound.at("zombie_groan", band.pos, 0.5)
        if #front > 1 then
            say(band, "The dead close their shields. Get behind them, or strike as they do.", 5)
        end
        local mid = { x = 0, z = 0 }
        for _, u in band.units do
            local e = game.entity(u.id)
            mid.x += e.pos.x / #band.units
            mid.z += e.pos.z / #band.units
        end
        band.pos = { x = mid.x, y = band.pos.y, z = mid.z }
    end
    if band.state == "wall" and (#front < 2 or #band.units * 2 < band.first) then
        band.state = "broken"
        say(band, "Their line is broken!", 3)
    end
    if band.state == "wall" then
        -- the line turns slowly: that is the way round it
        local want = math.atan2(prey.pos.z - band.pos.z, prey.pos.x - band.pos.x)
        local turn = (want - band.yaw + math.pi) % (2 * math.pi) - math.pi
        band.yaw += math.clamp(turn, -0.75 * M.EVERY, 0.75 * M.EVERY)
        local near = math.sqrt((prey.pos.x - band.pos.x) ^ 2 + (prey.pos.z - band.pos.z) ^ 2)
        if near > 1.7 and math.abs(turn) < 0.9 and now > band.form then
            local step = math.min(near - 1.6, 1.55 * M.EVERY)
            band.pos = { x = band.pos.x + math.cos(band.yaw) * step, y = prey.pos.y, z = band.pos.z + math.sin(band.yaw) * step }
        end
        band.pos.y = game.entity(front[1].id).pos.y
        for i, u in front do
            local e = game.entity(u.id)
            if busy(u, now) then
                continue
            end
            local close = kit.dist(e.pos, prey.pos)
            if close < u.sort.reach and strike(u, e, prey, now) then
                continue
            end
            u.look = rank(e.pos, band.yaw, 0, 6)
            if go(u, e, rank(band.pos, band.yaw, (i - (#front + 1) / 2) * ACROSS, 0), 0.14, 2.6 * u.slow, "guard") == "there" then
                stand(u, "guard")
                face(u, e, u.look)
            end
        end
        for i, u in back do
            local e = game.entity(u.id)
            if not busy(u, now) then
                u.look = prey.pos
                if d < u.sort.shoots and shoot(u, e, prey, now) then
                    continue
                end
                if go(u, e, rank(band.pos, band.yaw, (i - (#back + 1) / 2) * 1.7, -BEHIND), 0.5, 2.8 * u.slow, "walk") == "there" then
                    stand(u, nil)
                    face(u, e, prey.pos)
                end
            end
        end
        return
    end
    M.each_alone(band, prey, now)
end

-- Every one for itself (`some`: only these of them).
function M.each_alone(band, prey, now, some)
    for _, u in some or band.units do
        local e = game.entity(u.id)
        if not e or busy(u, now) then
            continue
        end
        u.look = nil
        local d = kit.dist(e.pos, prey.pos)
        if u.sort.shoots then
            local fire = u.sort.cast or shoot
            if d < 6 and not u.cornered then
                local a = math.atan2(e.pos.z - prey.pos.z, e.pos.x - prey.pos.x)
                u.look = prey.pos
                go(u, e, { x = e.pos.x + math.cos(a) * 4, y = e.pos.y, z = e.pos.z + math.sin(a) * 4 }, 0.4, u.sort.speed * u.slow, "walk")
                u.cornered = u.astray ~= nil
            elseif d > u.sort.shoots or not fire(u, e, prey, now) then
                if d > u.sort.shoots * 0.8 or not game.can_see(u.id, prey.id) then
                    go(u, e, prey.pos, 5, u.sort.run * u.slow, "run")
                else
                    stand(u, nil)
                    face(u, e, prey.pos)
                end
            end
        elseif d < u.sort.reach and math.abs(e.pos.y - prey.pos.y) < 1.8 then
            if not strike(u, e, prey, now) then
                stand(u, if u.sort.shield then "guard" else nil)
                face(u, e, prey.pos)
            end
        else
            go(u, e, prey.pos, u.sort.reach * 0.75, u.sort.run * u.slow, "run")
        end
    end
    local e = band.units[1] and game.entity(band.units[1].id)
    if e then
        band.pos = { x = e.pos.x, y = e.pos.y, z = e.pos.z }
    end
end

---------------------------------------------------------------- the Bull King's court: duels, fire on the floor, horns

local Court = { wary = true } -- (they know where the lava is)

-- Round lava and corners, metre by metre: the cells from one place to within a metre of another, or nil.
local MOST = 420 -- cells looked at
local AROUND = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function open(x, y, z)
    local under = game.voxel({ x = x + 0.5, y = y - 0.5, z = z + 0.5 })
    return under ~= nil and under ~= "lava" and not game.voxel({ x = x + 0.5, y = y + 0.4, z = z + 0.5 }) and not game.voxel({ x = x + 0.5, y = y + 1.4, z = z + 0.5 })
end
local function round(from, to, band)
    local x, y, z = math.floor(from.x), math.floor(from.y + 0.3), math.floor(from.z)
    local tx, tz = math.floor(to.x), math.floor(to.z)
    local list, seen, at = { { x = x, y = y, z = z } }, {}, 1
    for _, u in band.units do -- (not where another of them stands)
        seen[math.floor(u.spot.x) .. "," .. math.floor(u.spot.z)] = true
    end
    seen[x .. "," .. z] = true
    while at <= #list and at <= MOST do
        local c = list[at]
        if math.abs(c.x - tx) + math.abs(c.z - tz) <= 1 then
            local way = {}
            while c.from do
                table.insert(way, 1, { x = c.x + 0.5, y = c.y, z = c.z + 0.5 })
                c = c.from
            end
            return way
        end
        for _, w in AROUND do
            local nx, nz = c.x + w[1], c.z + w[2]
            if not seen[nx .. "," .. nz] then
                seen[nx .. "," .. nz] = true
                for _, dy in { 0, 1, -1 } do
                    if open(nx, c.y + dy, nz) then
                        table.insert(list, { x = nx, y = c.y + dy, z = nz, from = c })
                        break
                    end
                end
            end
        end
        at += 1
    end
    return nil
end

local searched = 0 -- when somebody last looked for a way: one at a time
local function step(u, e, pos, near, speed, clip)
    local now = game.time()
    if u.blocked then
        u.blocked = nil
        if now > searched + 0.25 and now > (u.lost or 0) then
            searched = now
            u.way, u.till = round(e.pos, pos, u.band), now + 2.5
            u.lost = if u.way then nil else now + 2
        end
        if not u.way then
            stand(u, nil)
            face(u, e, pos)
            u.blocked = now < (u.lost or 0) or nil
            return
        end
    end
    local way = u.way
    if way then
        while way[1] and (way[1].x - e.pos.x) ^ 2 + (way[1].z - e.pos.z) ^ 2 < 0.3 do
            table.remove(way, 1)
        end
        if way[1] and now < u.till then
            go(u, e, way[1], 0.1, speed, clip)
            return
        end
        u.way = nil
    end
    go(u, e, pos, near, speed, clip)
end

function Court.list(n)
    local l = {}
    for i = 1, n do
        l[i] = if i % 3 == 0 then "ember" else "monk"
    end
    if n > 5 then
        l[1] = "horned"
    end
    return l
end

-- In a ring round the middle, close enough that all stand on the island of a room.
function Court.slot(_band, i, n, pos, yaw)
    local a = yaw + (i - 1) / n * math.pi * 2
    local r = if n > 3 then 2.4 else 1.2
    return { x = pos.x + math.cos(a) * r, y = pos.y, z = pos.z + math.sin(a) * r }
end

local RUN = { wait = 1, speed = 14, far = 13, throw = 16 }

-- The horns go down, a line on the ground shows where to, and then nothing holds it.
local function rush(u, e, prey, now)
    local dx, dz = prey.pos.x - e.pos.x, prey.pos.z - e.pos.z
    local d = math.max(0.1, math.sqrt(dx * dx + dz * dz))
    dx, dz = dx / d, dz / d
    stand(u, nil)
    face(u, e, prey.pos)
    u.rested, u.stay, u.open = now + u.sort.rushes, now + RUN.wait, nil
    for s = 1, RUN.far, 2.6 do
        game.ring({ x = e.pos.x + dx * s, y = e.pos.y + 0.05, z = e.pos.z + dz * s }, 1.3, { color = "#FF5A24", seconds = RUN.wait, size = 4 })
    end
    sound.at("roar_bull", up(e.pos, 1.8), 0.22)
    u.run = { x = dx, z = dz, from = now + RUN.wait, ends = now + RUN.wait + RUN.far / RUN.speed, hit = {} }
end

-- While it runs. Returns whether it still does.
local function running(u, e, now)
    local r = u.run
    if not r then
        return false
    elseif foes.stunned(u.id) then
        u.run = nil
        stand(u, nil)
        return false
    elseif now < r.from then
        return true
    elseif now > r.ends or (r.off and not u.goal) then -- run out, or a wall or the lava stopped it: out of breath
        u.run, u.blocked, u.way = nil, nil, nil
        stand(u, nil)
        u.stay, u.next = now + 1.4, now + 1.6
        return true
    end
    if not r.off then
        r.off, u.look = true, nil
        go(u, e, { x = e.pos.x + r.x * RUN.far, y = e.pos.y, z = e.pos.z + r.z * RUN.far }, 0.5, RUN.speed, "run")
    end
    for _, q in kit.players() do
        if not r.hit[q.id] and host.playing(q) and not health.is_dead(q.id) and (q.pos.x - u.spot.x) ^ 2 + (q.pos.z - u.spot.z) ^ 2 < 4 and math.abs(q.pos.y - u.spot.y) < 2 then
            r.hit[q.id] = true
            game.damage(q.id, u.sort.damage, u.id)
            game.launch(q.id, { x = r.x * RUN.throw, y = 6.5, z = r.z * RUN.throw })
            sound.at("thump", q.pos, 0.4)
        end
    end
    return true
end

-- Fire where the prey stands, seen a moment before it falls: the floor gets smaller.
local function throw(u, e, prey, now)
    if now < u.next or not game.can_see(u.id, prey.id) then
        return false
    end
    stand(u, nil)
    face(u, e, prey.pos)
    local at, k = { x = prey.pos.x, y = prey.pos.y, z = prey.pos.z }, u.sort
    u.next, u.stay, u.clip = now + k.every * (0.85 + 0.4 * game.random()), now + 0.9, nil
    game.ring(up(at, 0.05), 1.5, { color = "#FF5A24", seconds = k.throws, size = 4 })
    sound.at("fire_cast", e.pos, 0.3)
    foes.blow(u.id, k.clip, 0.9, 0.5, function() end)
    game.after(k.throws, function()
        if game.entity(u.id) and not health.is_dead(u.id) then
            game.effect("fire_burst", up(at, 0.3))
            sound.at("fire_hit", at, 0.35)
            flames.put(at, 1.6, 5, k.damage * 0.5)
        end
    end)
    return true
end

function Court.think(band, prey, d, now)
    if not prey then
        band.state, band.duel = "calm", nil
        march(band, now)
        return
    end
    if band.state == "calm" then
        band.state = "duel"
        sound.at("zombie_groan", band.pos, 0.5)
        say(band, if #band.units > 1 then "They bow, and step up one at a time. Mind where you stand." else "It bows to you.", 5)
    end
    -- whose turn it is: the nearest, until it has fallen or had its time
    local duel = nil
    for _, u in band.units do
        duel = if u.id == band.duel and now < band.until_ then u else duel
    end
    if not duel then
        local best = 1e9
        for _, u in band.units do
            local e = game.entity(u.id)
            local far = e and kit.dist(e.pos, prey.pos) + (if u.id == band.duel then 6 else 0) + (if u.sort.throws then 100 else 0)
            if far and far < best then
                best, duel = far, u
            end
        end
        band.duel, band.until_ = duel and duel.id, now + 7
    end
    for _, u in band.units do
        local e = game.entity(u.id)
        if not e or running(u, e, now) or busy(u, now) then
            continue
        end
        local far = kit.dist(e.pos, prey.pos)
        u.look = prey.pos
        if u.sort.rushes and now > (u.rested or 0) and far > 3 and far < 11 and math.abs(e.pos.y - prey.pos.y) < 1.5 and game.can_see(u.id, prey.id) then
            rush(u, e, prey, now)
        elseif u.sort.throws then
            if far > u.sort.shoots or not throw(u, e, prey, now) then
                if far > u.sort.shoots * 0.8 or not game.can_see(u.id, prey.id) then
                    u.look = nil
                    step(u, e, prey.pos, 6, u.sort.run * u.slow, "run")
                else
                    stand(u, nil)
                    face(u, e, prey.pos)
                end
            end
        elseif far < u.sort.reach and math.abs(e.pos.y - prey.pos.y) < 1.8 then
            -- (whoever comes too close to one that waits is struck as well)
            if not strike(u, e, prey, now) then
                stand(u, nil)
                face(u, e, prey.pos)
            end
        elseif u == duel then
            u.look = nil
            step(u, e, prey.pos, u.sort.reach * 0.75, u.sort.run * u.slow, "run")
        elseif far > 6.5 then
            step(u, e, prey.pos, 5.5, u.sort.speed * u.slow, "walk")
        else
            stand(u, nil)
            face(u, e, prey.pos)
        end
    end
    local e = band.units[1] and game.entity(band.units[1].id)
    if e then
        band.pos = { x = e.pos.x, y = e.pos.y, z = e.pos.z }
    end
end

function M.playing(q)
    return host.playing(q)
end

-- Who plays nearest to a place, and how far off, seen or not.
function M.nearest(pos)
    local best, who = 1e9, nil
    for _, q in kit.players() do
        if host.playing(q) and not health.is_dead(q.id) then
            local d = math.sqrt((q.pos.x - pos.x) ^ 2 + (q.pos.z - pos.z) ^ 2)
            if d < best then
                best, who = d, q
            end
        end
    end
    return who, best
end

M.PEOPLES = { rome = Rome, court = Court }
require("clans")(M)
require("incas")(M)
require("egypt")(M)
require("norse")(M)

---------------------------------------------------------------- struck

-- A great shield stops what comes from in front, until its bearer strikes or is stunned.
local told = {}
health.filter(function(id, amount, by)
    local u = unit_of[id]
    if not u then
        return nil
    elseif by and unit_of[by] then
        return 0 -- their own arrows do them no harm
    end
    u.band.angry = game.time() + 8
    if u.low then -- found while it hid
        u.low = nil
        return amount * 3
    end
    local e, o = game.entity(id), by and game.entity(by)
    if u.sort.dodges and e and o and amount > 0 and kit.is_player(by) then
        -- a monk is not where the blow lands, unless he is striking himself or has only just stepped aside
        local now, ill = game.time(), combat.status(id)
        if now < (u.tired or 0) or now < (u.open or 0) or foes.stunned(id) or ill and ill.root > now then
            return nil
        end
        u.tired = now + u.sort.dodges
        local dx, dz = o.pos.x - e.pos.x, o.pos.z - e.pos.z
        local d = math.max(0.1, math.sqrt(dx * dx + dz * dz))
        local s = if (id + math.floor(now)) % 2 == 0 then 1.8 else -1.8
        stand(u, nil)
        u.look = o.pos
        go(u, e, { x = e.pos.x - dz / d * s + dx / d * 0.4, y = e.pos.y, z = e.pos.z + dx / d * s + dz / d * 0.4 }, 0.1, 8, nil)
        u.next, u.stay = now + 0.4, now + 0.35 -- and he strikes back
        flair.effect("holy_hit", up(e.pos, 1.2))
        sound.at("whoosh", e.pos, 0.25)
        if not told[by] then
            told[by] = true
            host.hint(by, "He steps aside and strikes back. Dodge that, then hit him while he is open.", 5)
        end
        return 0
    end
    if not u.sort.shield or not o or not e or amount <= 0 or foes.stunned(id) or (u.open or 0) > game.time() then
        return nil
    end
    local a = math.deg(math.atan2(o.pos.z - e.pos.z, o.pos.x - e.pos.x))
    if math.abs((a - e.yaw + 180) % 360 - 180) > 65 then
        return nil
    end
    local c, s = math.cos(math.rad(e.yaw)), math.sin(math.rad(e.yaw))
    flair.spark({ x = e.pos.x + c * 0.5, y = e.pos.y + 1.1, z = e.pos.z + s * 0.5 }, { x = c, y = 0.3, z = s })
    sound.at("arrow_hit", e.pos, 0.5)
    return amount * 0.12
end)

kit.on("death", function(id, by)
    local u = unit_of[id]
    local e = u and game.entity(id)
    if not e then
        return
    end
    unit_of[id] = nil
    local band = u.band
    local i = table.find(band.units, u)
    if i then
        table.remove(band.units, i)
    end
    local body = game.spawn({ kind = "corpse", pos = e.pos, yaw = e.yaw, rig = e.rig, scale = e.scale })
    if body then
        pcall(game.play, body, "die")
        u.body = body
        if not (band.how.fell and band.how.fell(band, u, e, by)) then
            game.after(3, function()
                if game.entity(body) then
                    flair.effect("poof", e.pos)
                    game.remove(body)
                end
            end)
        end
    end
    if #band.units == 0 and not band.over then
        band.over = true
        local at = table.find(bands, band)
        if at then
            table.remove(bands, at)
        end
        if band.beaten then
            band.beaten(by, e.pos)
        end
    end
end)

---------------------------------------------------------------- thinking

M.EVERY = 0.15
M.AWAY = 95 -- metres from everybody: the band is let go
local AWAY_FOR = 6
local turn = 0
game.every(M.EVERY / 3, function()
    turn += 1
    local now = game.time()
    for i, band in table.clone(bands) do
        if (i + turn) % 3 ~= 0 or band.over then
            continue
        end
        for k = #band.units, 1, -1 do
            local u = band.units[k]
            local e = game.entity(u.id)
            if not e then
                unit_of[u.id] = nil
                table.remove(band.units, k)
            elseif not u.goal then
                u.spot = { x = e.pos.x, y = e.pos.y, z = e.pos.z }
                u.floor = e.pos.y
            end
        end
        if #band.units == 0 then
            M.remove(band)
            continue
        end
        local prey, d, near = prey_of(band, now)
        if prey and not band.prey and not band.floor then
            danger.call(band.pos, prey, band.lv.call)
            game.track("guards_saw")
        end
        band.prey = prey and prey.id
        if near < M.AWAY then
            band.seen = now
        elseif now > band.seen + AWAY_FOR then
            M.remove(band)
            if band.gone then
                band.gone()
            end
            continue
        end
        if near < 70 then
            band.how.think(band, prey, d, now)
        else
            for _, u in band.units do
                stand(u, nil)
            end
        end
    end
end)

return M
