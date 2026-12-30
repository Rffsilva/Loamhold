-- How the dead of the snowfields fight: fast, and never alone for long. A few seconds into a fight one of
-- them throws back his head and howls, and more come up out of the snow. Strike the one who howls, and nobody
-- comes; beat them all quickly, and nobody is left to howl.
-- world: none
--
-- Given to warbands.luau: PEOPLES.norse. They run round whoever they hunt and come from all sides.

local flair = require("flair")
local foes = require("foes")
local health = require("kit/health")
local kit = require("kit/core")
local lands = require("lands")
local nodes = require("nodes")
local sound = require("sound")

local FIRST, EVERY = 6, 11 -- seconds of fighting before the first howl, and from one to the next
local WAVES, BELOW = 3, 2 -- how many waves at most: under the sky, in the halls
local MOST = 12 -- in one band at a time
local HOWL, HEARD = 2.2, 1.85 -- how long a howl is, and when it was heard

return function(W)
    local Norse = {}

    function Norse.list(n)
        local l = {}
        for i = 1, n do
            l[i] = if i == 1 then "shieldman" elseif i % 5 == 0 then "berserker" elseif i % 4 == 0 then "huntsman" else "draugr"
        end
        return l
    end

    function Norse.slot(band, i, n, pos)
        if i == 1 then
            return pos
        end
        local a = (i - 1) / math.max(1, n - 1) * math.pi * 2 + band.home.x
        local r = if band.floor then 2.4 else 3.2
        return { x = pos.x + math.cos(a) * r, y = pos.y, z = pos.z + math.sin(a) * r }
    end

    ---------------------------------------------------------------- the howl

    local howling = {} -- entity id -> until when

    -- Where one of those who come may rise: open ground about 12 m from the prey.
    local function place(band, at, i)
        if band.floor then
            local a = i * 2.4 + game.random()
            return { x = band.home.x + math.cos(a) * 2, y = band.home.y, z = band.home.z + math.sin(a) * 2 }
        end
        for _ = 1, 8 do
            local a, r = game.random() * math.pi * 2, 10 + 5 * game.random()
            local x, z = at.x + math.cos(a) * r, at.z + math.sin(a) * r
            local y = nodes.ground(x, z)
            if y and math.abs(y - at.y) < 6 and not lands.wet(x, z, y) then
                return { x = x, y = y, z = z }
            end
        end
        return nil
    end

    local function come(band, e, prey)
        local n = 0
        for _, q in kit.players() do
            if W.playing(q) and kit.dist(q.pos, e.pos) < 40 then
                n += 1
            end
        end
        band.waves = (band.waves or 0) + 1
        for i = 1, math.min(MOST - #band.units, 1 + band.waves // 2 + math.clamp(n, 1, 3)) do
            local at = place(band, prey, i)
            local kind = if i == 1 and band.waves == WAVES then "berserker" elseif i == 3 then "huntsman" else "draugr"
            local u = at and W.join(band, kind, at, { floor = true })
            if u then
                u.stay = game.time() + 1.25
                foes.blow(u.id, "rise", 1.2, 1.1, function() end)
                for h = 0, 2 do
                    game.effect("dust", { x = at.x, y = at.y + h * 0.4, z = at.z }, { x = 0, y = 1, z = 0 }, "snow")
                end
                sound.at("burrow_up", at, 0.4)
            end
        end
        game.track("howled", nil, 1)
        sound.at("wolf_howl", { x = e.pos.x + 25, y = e.pos.y, z = e.pos.z + 25 }, 0.35) -- an answer, far off
        W.say(band, if band.waves >= (if band.floor then BELOW else WAVES) then "The last of them come!" else "They were heard. More come!", 3)
    end

    local function howl(band, u, e, prey, now)
        W.stand(u, nil)
        u.stay, u.next, u.clip = now + HOWL, now + HOWL + 0.3, nil
        howling[u.id] = now + HEARD
        band.howl = now + HOWL + EVERY
        sound.at("wolf_howl", e.pos, 0.7)
        game.ring({ x = e.pos.x, y = e.pos.y + 0.1, z = e.pos.z }, 0.6, { color = "#8fdcff", to_radius = 3.2, seconds = HEARD })
        foes.blow(u.id, "howl", HOWL, HEARD, function(at)
            if howling[u.id] and not band.over then
                howling[u.id] = nil
                local now_at = game.entity(prey.id)
                come(band, at, if now_at then now_at.pos else at.pos)
            end
        end)
        if not band.told then
            band.told = true
            W.say(band, "One of them howls for more. Strike him before he is heard!", 5)
        end
    end

    -- Struck while he howls, he is silent.
    health.filter(function(id, amount, by)
        if howling[id] and amount > 0 and not (by and W.unit_of[by]) then
            local u = W.unit_of[id]
            local early = game.time() < howling[id]
            howling[id] = nil
            if u and early then
                u.stay = game.time() + 0.5
                foes.blow(id, "hurt", 0.5, 0.4, function() end)
                game.track("silenced", nil, 1)
                W.say(u.band, "Silenced. Nobody heard him.", 2.5)
            end
        end
        return nil
    end)

    ---------------------------------------------------------------- the jarl

    -- His axe splits the ice in a line before him: it shows first.
    local function split(u, e, prey, now)
        W.stand(u, nil)
        W.face(u, e, prey.pos)
        u.stay, u.quake, u.clip = now + 1.5, now + 6 + 2 * game.random(), nil
        local dx, dz = prey.pos.x - e.pos.x, prey.pos.z - e.pos.z
        local d = math.max(0.1, math.sqrt(dx * dx + dz * dz))
        local line = {}
        for i = 1, 6 do
            local at = { x = e.pos.x + dx / d * i * 1.6, y = e.pos.y + 0.1, z = e.pos.z + dz / d * i * 1.6 }
            line[i] = at
            game.after(i * 0.06, function()
                game.ring(at, 1.1, { color = "#8fdcff", to_radius = 1.2, seconds = 0.8 })
            end)
        end
        sound.at("ice_cast", e.pos, 0.5)
        foes.blow(u.id, "strike", 1.4, 0.95, function()
            sound.at("boss_slam", line[2], 0.5)
            for _, at in line do
                flair.effect("frost_burst", at)
            end
            for _, q in kit.players() do
                if W.playing(q) then
                    for _, at in line do
                        if math.abs(q.pos.y - at.y) < 1.6 and (q.pos.x - at.x) ^ 2 + (q.pos.z - at.z) ^ 2 < 1.4 ^ 2 then
                            game.damage(q.id, u.sort.damage, u.id)
                            pcall(game.movement_effect, q.id, "frost", { speed = 0.55 }, 2)
                            break
                        end
                    end
                end
            end
        end)
    end

    ---------------------------------------------------------------- the fight

    -- Under the sky they never stand still: from one post to the next at a trot.
    local function roam(band, now)
        if not band.guard and not band.floor then
            if not band.way or kit.dist(band.pos, band.way) < 1.5 or now > band.tired then
                band.leg = ((band.leg or 0) + 2) % 5
                local a = band.leg * math.pi * 0.4 + band.home.x
                band.way = { x = band.home.x + math.cos(a) * 15, y = band.home.y, z = band.home.z + math.sin(a) * 15 }
                band.tired = now + 14
            end
            local dx, dz = band.way.x - band.pos.x, band.way.z - band.pos.z
            local d = math.max(0.1, math.sqrt(dx * dx + dz * dz))
            local step = math.min(d, 2.4 * W.EVERY)
            band.pos = { x = band.pos.x + dx / d * step, y = band.pos.y, z = band.pos.z + dz / d * step }
        else
            band.pos = band.home
        end
        for i, u in band.units do
            local e = game.entity(u.id)
            if e and not W.busy(u, now) then
                u.look = nil
                if i == 1 and not band.floor then
                    band.pos.y = e.pos.y
                end
                if W.go(u, e, Norse.slot(band, i, math.max(#band.units, 2), band.pos), 0.5, u.sort.speed, "walk") == "there" then
                    W.stand(u, nil)
                end
            end
        end
    end

    function Norse.think(band, prey, _d, now)
        if not prey then
            if band.state ~= "calm" and now > (band.lost_at or 0) + 5 then
                band.state, band.way = "calm", nil
            end
            roam(band, now)
            return
        end
        band.lost_at = now
        if band.state ~= "fight" then
            band.state = "fight"
            band.howl = math.max(band.howl or 0, now + FIRST)
            sound.at("zombie_groan", band.pos, 0.5)
            if not band.warned and not band.floor then
                band.warned = true
                W.say(band, "They are fast. Be faster: a long fight brings more.", 4)
            end
        end
        if now >= band.howl and not band.quiet and (band.waves or 0) < (if band.floor then BELOW else WAVES) and #band.units < MOST then
            -- the one farthest from the fight
            local most, who, at = -1, nil, nil
            for _, u in band.units do
                local e = game.entity(u.id)
                if e and u.sort.calls and not W.busy(u, now) then
                    local d = kit.dist(e.pos, prey.pos)
                    if d > most then
                        most, who, at = d, u, e
                    end
                end
            end
            if who then -- first a few steps back, so that everybody sees him
                local dx, dz = at.pos.x - prey.pos.x, at.pos.z - prey.pos.z
                local far = math.max(0.1, math.sqrt(dx * dx + dz * dz))
                band.howl = now + HOWL + EVERY
                band.caller = { u = who, by = now + 1.6, to = { x = at.pos.x + dx / far * 6, y = at.pos.y, z = at.pos.z + dz / far * 6 } }
            end
        end
        local c = band.caller
        if c then
            local e = game.entity(c.u.id)
            if not e then
                band.caller = nil
            elseif now >= c.by or W.go(c.u, e, c.to, 0.8, c.u.sort.run, "run") == "there" then
                band.caller = nil
                W.face(c.u, e, prey.pos)
                howl(band, c.u, e, prey, now)
            end
        end
        local rest = {}
        for i, u in band.units do
            local e = game.entity(u.id)
            if not e or W.busy(u, now) or (band.caller and band.caller.u == u) then
                continue
            end
            local d = kit.dist(e.pos, prey.pos)
            if u.sort.breaks and now >= (u.quake or 0) and d < 9 and d > 2 then
                split(u, e, prey, now)
            elseif not u.sort.shoots and d > 4.5 and not band.floor then
                -- each to a side of its own
                local a = (i / #band.units) * math.pi * 2 + band.home.z
                u.look = nil
                W.go(u, e, { x = prey.pos.x + math.cos(a) * 2.4, y = prey.pos.y, z = prey.pos.z + math.sin(a) * 2.4 }, 0.6, u.sort.run * u.slow, "run")
            else
                table.insert(rest, u)
            end
        end
        W.each_alone(band, prey, now, rest)
    end

    W.PEOPLES.norse = Norse
end
