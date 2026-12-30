-- How the dead of the mountains fight. They hold the heights: slingers and spear throwers leap up to
-- where nobody reaches them and throw down from there. Whoever climbs up, or builds a way, has them.
-- world: none
--
-- Given to warbands.luau: PEOPLES.inca. A perch is looked for in the world itself (the top of a rock, a
-- wall, a tower, a roof), so what players build near them may be used, too: by both sides.

local combat = require("combat")
local flair = require("flair")
local foes = require("foes")
local kit = require("kit/core")
local sound = require("sound")

local HIGH = 1.6 -- metres above whom they fight: this counts as out of reach
local UP, FAR = 7, 13 -- metres they leap at most, up and across
local LOOKS = 14 -- places looked at in one search
local NEAR = 3 -- somebody this near to one that throws: it leaps away
local REST = 6 -- seconds between two leaps: long enough to be struck
local LEAVES = { leaves = true, leaves_dark = true, leaf_red = true, lib_leaf = true, lib_leaf_dark = true, lib_leaf_light = true } -- not to stand on
local DOWN = { x = 0, y = -1, z = 0 }

return function(W)
    local leaping = {} -- entity id -> { u, from, to, t, long, high }

    game.on("tick", function(dt)
        for id, l in leaping do
            local e = game.entity(id)
            if not e or W.unit_of[id] ~= l.u then
                leaping[id] = nil
                continue
            end
            l.t += dt
            local k = math.min(1, l.t / l.long)
            local at = { x = l.from.x + (l.to.x - l.from.x) * k, y = l.from.y + (l.to.y - l.from.y) * k + l.high * 4 * k * (1 - k), z = l.from.z + (l.to.z - l.from.z) * k }
            l.u.spot, l.u.floor = at, at.y
            game.move(id, at, l.yaw)
            if k >= 1 then
                leaping[id] = nil
                l.u.clip = nil
                W.stand(l.u, nil)
                game.effect("dust", at, { x = 0, y = 1, z = 0 }, "rock")
                sound.at("land", at, 0.35, "stone")
            end
        end
    end)

    local function clear(a, b)
        local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        return d < 0.1 or not game.raycast(a, { x = dx / d, y = dy / d, z = dz / d }, d)
    end

    local function leap(u, e, to, now)
        local dx, dz = to.x - e.pos.x, to.z - e.pos.z
        local d = math.sqrt(dx * dx + dz * dz)
        local high = 0.8 + math.max(0, to.y - e.pos.y) * 0.35 + d * 0.05
        local long = 0.45 + d * 0.045 + math.abs(to.y - e.pos.y) * 0.05
        W.stand(u, nil)
        u.clip, u.goal = nil, nil
        leaping[u.id] = { u = u, from = { x = e.pos.x, y = e.pos.y, z = e.pos.z }, to = to, t = 0, long = long, high = high, yaw = math.deg(math.atan2(dz, dx)) }
        u.facing = leaping[u.id].yaw
        u.stay, u.next, u.hop = now + long + 0.15, math.max(u.next, now + long + 0.4), now + REST * (0.8 + 0.5 * game.random())
        u.perch = to
        require("stride").clip(u, "jump")
        sound.at("whoosh", e.pos, 0.3)
    end

    -- The best place to throw from round here: high above `low`, not too near to `prey`, and in its sight.
    local function perch(band, u, e, prey, low)
        local best, most = nil, (e.pos.y - low) + (if prey and kit.dist(e.pos, prey.pos) < NEAR then -9 else 0.7)
        local roof = if band.floor then 3.2 else UP + 1.2
        for _ = 1, LOOKS do
            local a, r = game.random() * math.pi * 2, 1.5 + game.random() * (if band.floor then 9 else FAR - 2)
            local x, z = math.floor(e.pos.x + math.cos(a) * r) + 0.5, math.floor(e.pos.z + math.sin(a) * r) + 0.5
            local away = math.sqrt((x - band.home.x) ^ 2 + (z - band.home.z) ^ 2)
            local from = { x = x, y = e.pos.y + roof, z = z }
            local hit = away < band.far and game.raycast(from, DOWN, roof + UP)
            if not hit or hit.normal.y < 0.7 or hit.liquid or LEAVES[hit.material or ""] then
                continue
            end
            local at = { x = x, y = hit.point.y + 0.05, z = z }
            local worth = math.min(at.y - low, 6) - away * 0.04
            local d = if prey then kit.dist(at, prey.pos) else 9
            if d < 5 or d > u.sort.shoots then
                worth -= 4
            end
            if worth <= most or not combat.room({ x = x, y = at.y + 0.05, z = z }) then
                continue
            end
            local taken = false
            for _, o in band.units do
                taken = taken or (o ~= u and o.perch and math.abs(o.perch.x - x) < 0.9 and math.abs(o.perch.z - z) < 0.9)
            end
            if taken then
                continue
            end
            local over = math.max(at.y, e.pos.y) + 1.6
            if clear({ x = e.pos.x, y = e.pos.y + 1.2, z = e.pos.z }, { x = e.pos.x, y = over, z = e.pos.z }) and clear({ x = e.pos.x, y = over, z = e.pos.z }, { x = x, y = over, z = z })
                and (not prey or clear({ x = x, y = at.y + 1.6, z = z }, { x = prey.pos.x, y = prey.pos.y + 1.3, z = prey.pos.z })) then
                best, most = at, worth
            end
        end
        return best
    end

    ---------------------------------------------------------------- what they throw

    -- how: clip, how long it is, when it leaves the hand, what flies
    local function throw(clip, long, leaves, how)
        return function(u, e, prey, now)
            if now < u.next or not game.can_see(u.id, prey.id) then
                return false
            end
            W.stand(u, nil)
            W.face(u, e, prey.pos)
            u.next, u.stay, u.clip = now + u.sort.every * (0.85 + 0.4 * game.random()), now + long, nil
            sound.at("whoosh", e.pos, 0.25)
            foes.blow(u.id, clip, long, leaves, function(at)
                local o = game.entity(prey.id)
                if not o then
                    return
                end
                local from = { x = at.pos.x, y = at.pos.y + 1.7, z = at.pos.z }
                local dx, dz = o.pos.x - from.x, o.pos.z - from.z
                local d = math.sqrt(dx * dx + dz * dz)
                local t = d / how.speed
                local c = math.max(d, 0.1)
                from.x, from.z = from.x + dx / c * 0.5, from.z + dz / c * 0.5
                local shot = game.shoot({
                    from = from, dir = { x = dx, y = o.pos.y + 1 - from.y + 0.5 * how.gravity * t * t, z = dz }, speed = how.speed, gravity = how.gravity,
                    owner = u.id, damage = u.sort.damage, model = how.model, effect = "hit", sound = "", life = 4,
                })
                if shot then
                    combat.hostile[shot] = true
                end
                sound.at("throw", from, 0.4)
            end)
            return true
        end
    end

    -- The sun comes down where somebody stands: a ring of light shows it first.
    local function sun(u, e, prey, now)
        if now < u.next or not game.can_see(u.id, prey.id) then
            return false
        end
        W.stand(u, nil)
        W.face(u, e, prey.pos)
        u.next, u.stay, u.clip = now + u.sort.every * (0.9 + 0.4 * game.random()), now + 1.6, nil
        local at = { x = prey.pos.x, y = prey.pos.y, z = prey.pos.z }
        sound.at("sk_paladin_1", e.pos, 0.35)
        flair.effect("holy_aura", { x = e.pos.x, y = e.pos.y + 1.6, z = e.pos.z })
        for i = 0, 7 do
            game.after(i * 0.12, function()
                local a = i * math.pi / 4
                game.effect("hit", { x = at.x + math.cos(a) * 1.5, y = at.y + 0.15, z = at.z + math.sin(a) * 1.5 })
            end)
        end
        foes.blow(u.id, "shoot", 1.5, 1.2, function()
            for h = 0, 5 do
                flair.effect("holy_aura", { x = at.x, y = at.y + 0.3 + h * 0.8, z = at.z })
            end
            flair.effect("fire_burst", { x = at.x, y = at.y + 0.4, z = at.z })
            sound.at("fire_hit", at, 0.5)
            for _, q in kit.players() do
                if W.playing(q) and math.abs(q.pos.y - at.y) < 2 and (q.pos.x - at.x) ^ 2 + (q.pos.z - at.z) ^ 2 < 1.7 ^ 2 then
                    game.damage(q.id, u.sort.damage, u.id)
                end
            end
        end)
        return true
    end

    W.KINDS.slinger.cast = throw("whirl", 1.3, 0.95, { speed = 19, gravity = 9, model = "p_stone" })
    W.KINDS.spearman.cast = throw("hurl", 1.1, 0.58, { speed = 17, gravity = 11, model = "p_javelin" })
    W.KINDS.sunpriest.cast, W.KINDS.sapa.cast = sun, sun

    ---------------------------------------------------------------- how they think

    local Inca = {}

    -- Three that throw to one with a club; a priest with a whole company.
    function Inca.list(n)
        local l = {}
        for i = 1, n do
            l[i] = ({ "slinger", "clubman", "spearman", "slinger" })[(i - 1) % 4 + 1]
        end
        if n >= 7 then
            l[1] = "sunpriest"
        end
        return l
    end

    function Inca.slot(band, i, n, pos)
        local a = (i - 1) / n * math.pi * 2 + band.home.x
        local r = if band.floor then 2.8 else 4
        return { x = pos.x + math.cos(a) * r, y = pos.y, z = pos.z + math.sin(a) * r }
    end

    -- One that throws: up, then throw; somebody next to it: away, and if it can't, with the bare weapon.
    local function thrower(band, u, e, prey, now)
        local d = kit.dist(e.pos, prey.pos)
        local close = d < NEAR
        local high = e.pos.y - prey.pos.y
        if now > (u.hop or 0) and not band.sought and (close or high < HIGH or not game.can_see(u.id, prey.id)) then
            band.sought = true -- one search at a time is enough for a band
            local to = perch(band, u, e, prey, prey.pos.y)
            if to then
                leap(u, e, to, now)
                return
            end
            u.hop = now + 1 + game.random()
        end
        u.look = nil
        if d < u.sort.reach and math.abs(high) < 1.8 then
            if not W.strike(u, e, prey, now) then
                W.stand(u, nil)
                W.face(u, e, prey.pos)
            end
        elseif d > u.sort.shoots or not u.sort.cast(u, e, prey, now) then
            if d > u.sort.shoots * 0.9 and high < HIGH then
                W.go(u, e, prey.pos, 8, u.sort.run * u.slow, "run")
            elseif now >= u.stay then
                W.stand(u, nil)
                W.face(u, e, prey.pos)
            end
        end
    end

    function Inca.think(band, prey, _d, now)
        band.sought = nil
        if not prey then
            for i, u in band.units do
                local e = game.entity(u.id)
                if not e or leaping[u.id] or W.busy(u, now) then
                    continue
                end
                if u.sort.shoots then
                    if not u.perch and not band.sought and now > (u.hop or 0) then
                        band.sought = true
                        local to = perch(band, u, e, nil, band.home.y)
                        if to then
                            leap(u, e, to, now)
                            continue
                        end
                        u.hop = now + 4 + 4 * game.random()
                    end
                    W.stand(u, nil)
                elseif W.go(u, e, band.how.slot(band, i, band.first, band.home), 0.6, u.sort.speed, "walk") == "there" then
                    W.stand(u, "guard")
                end
            end
            if band.state == "fight" and now > (band.lost_at or 0) + 6 then
                band.state = "calm"
            end
            return
        end
        band.lost_at = now
        if band.state ~= "fight" then
            band.state = "fight"
            for _, u in band.units do -- not all in one moment
                u.next = math.max(u.next, now + 0.5 + 2.2 * game.random())
            end
            sound.at("horn", band.pos, 0.5)
            if not band.told then
                band.told = true
                W.say(band, if band.floor then "They leap up where it is high. Climb after them." else "They take to the heights. Climb up to them, or build your way there.", 5)
            end
        end
        local foot = {}
        for _, u in band.units do
            local e = game.entity(u.id)
            if not u.sort.shoots then
                table.insert(foot, u)
            elseif e and not leaping[u.id] and not W.busy(u, now) then
                thrower(band, u, e, prey, now)
            end
        end
        W.each_alone(band, prey, now, foot)
        band.pos = band.home
    end

    W.PEOPLES.inca = Inca
end
