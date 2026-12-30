-- How the dead of the desert fight: slowly, and without end. A priest with a jar walks behind them and
-- raises whoever falls. While he stands nothing is won; when he falls, all he raised are dust.
-- world: none
--
-- Given to warbands.luau: PEOPLES.egypt. Sand drags at the feet of whoever fights them, so nobody
-- simply runs round them to the priest.

local combat = require("combat")
local flair = require("flair")
local foes = require("foes")
local kit = require("kit/core")
local land = require("land")
local sound = require("sound")

local LIES = 2.5 -- seconds a body lies before he turns to it
local REACH = 24 -- metres from which he raises one
local EVERY = 4.5 -- seconds between two
local KEEPS = 13 -- metres he likes between himself and whoever fights them
local DRAG, VEILED = 0.62, 0.82 -- what is left of one's speed on sand; with a sand veil
local HALF = 0.65 -- how much of its life one has that was raised

return function(W)
    local Egypt = {}

    -- One priest to three or more; a guard with a shield and a bow among many.
    function Egypt.list(n)
        local l = {}
        for i = 1, n do
            l[i] = if i % 5 == 0 then "bowman" elseif i % 4 == 0 then "tombguard" else "mummy"
        end
        if n >= 3 then
            l[1] = "embalmer"
        end
        return l
    end

    function Egypt.slot(band, i, n, pos)
        if i == 1 then
            return pos
        end
        local a = (i - 1) / math.max(1, n - 1) * math.pi * 2 + band.home.x
        local r = if band.floor then 2.8 else 4
        return { x = pos.x + math.cos(a) * r, y = pos.y, z = pos.z + math.sin(a) * r }
    end

    local function priest_of(band)
        for _, u in band.units do
            if u.sort.raises then
                return u
            end
        end
        return nil
    end

    local function dust(pos)
        game.effect("dust", { x = pos.x, y = pos.y + 0.5, z = pos.z }, { x = 0, y = 1, z = 0 }, "sand")
        flair.effect("poof", pos)
    end

    -- The bodies that wait for him go.
    local function sweep(band)
        for _, b in band.lying or {} do
            if game.entity(b.body) then
                dust(b.at)
                game.remove(b.body)
            end
        end
        band.lying = nil
    end
    Egypt.over = sweep

    function Egypt.fell(band, u, e, _by)
        if u.sort.raises and not priest_of(band) then
            sweep(band)
            local some = false
            for i = #band.units, 1, -1 do
                local o = band.units[i]
                local at = o.risen and game.entity(o.id)
                if at then
                    some = true
                    dust(at.pos)
                    W.unit_of[o.id] = nil
                    table.remove(band.units, i)
                    game.remove(o.id)
                end
            end
            sound.at("shade_die", e.pos, 0.6)
            W.say(band, if some then "The priest is gone, and all he raised are dust." else "The priest is gone. Now they stay down.", 5)
            return false
        elseif not priest_of(band) then
            return false
        end
        band.lying = band.lying or {}
        table.insert(band.lying, { body = u.body, kind = u.kind, at = { x = e.pos.x, y = e.pos.y, z = e.pos.z }, yaw = e.yaw, since = game.time() })
        return true
    end

    local function rise(band, b)
        if band.over or not band.lying or not table.find(band.lying, b) then
            return
        end
        table.remove(band.lying, table.find(band.lying, b))
        if game.entity(b.body) then
            game.remove(b.body)
        end
        local u = W.join(band, b.kind, b.at, { floor = true })
        if not u then
            return
        end
        u.risen, u.facing = true, b.yaw
        W.risen[u.id] = true -- (it leaves nothing behind a second time)
        game.track("raised", nil, 1)
        game.set_prop(u.id, "hp", u.sort.hp * HALF)
        game.move(u.id, u.spot, b.yaw)
        u.stay = game.time() + 1.3
        foes.blow(u.id, "rise", 1.2, 1.1, function() end)
        game.effect("dust", b.at, { x = 0, y = 1, z = 0 }, "sand")
        flair.effect("holy_aura", { x = b.at.x, y = b.at.y + 0.6, z = b.at.z })
        sound.at("burrow_up", b.at, 0.45)
    end

    -- The jar goes up, and a thread of gold runs from it to the one that lies there. Stun him, and it breaks.
    local function raise(band, u, e, now)
        local best, most = nil, REACH
        for _, b in band.lying or {} do
            local d = kit.dist(b.at, e.pos)
            if now > b.since + LIES and d < most then
                best, most = b, d
            end
        end
        if not best then
            return false
        end
        W.stand(u, nil)
        W.face(u, e, best.at)
        u.raise_at, u.stay, u.clip = now + EVERY, now + 2.4, nil
        sound.at("sk_paladin_1", e.pos, 0.4)
        for i = 1, 5 do
            game.after(i * 0.36, function()
                local me = game.entity(u.id)
                if me and not foes.stunned(u.id) then
                    local k = i / 5
                    game.effect("hit", { x = me.pos.x + (best.at.x - me.pos.x) * k, y = me.pos.y + 2.2 * (1 - k) + best.at.y * k - me.pos.y * k + 0.3 * k, z = me.pos.z + (best.at.z - me.pos.z) * k })
                end
            end)
        end
        foes.blow(u.id, "raise", 2.4, 2, function()
            rise(band, best)
        end)
        if not band.told then
            band.told = true
            W.say(band, "The priest raises the fallen. Get to him: without him they are dust.", 6)
        end
        return true
    end

    -- A curse: whoever it meets strikes more weakly for a while.
    local function curse(u, e, prey, now)
        if now < u.next or not game.can_see(u.id, prey.id) then
            return false
        end
        W.stand(u, nil)
        W.face(u, e, prey.pos)
        u.next, u.stay, u.clip = now + u.sort.every * (0.9 + 0.4 * game.random()), now + 1.5, nil
        sound.at("sk_druid_1", e.pos, 0.35)
        foes.blow(u.id, "shoot", 1.4, 0.95, function(at)
            local o = game.entity(prey.id)
            if not o or not game.can_see(u.id, prey.id) or kit.dist(at.pos, o.pos) > u.sort.shoots + 3 then
                return
            end
            game.damage(prey.id, u.sort.damage, u.id)
            game.effect("dust", { x = o.pos.x, y = o.pos.y + 1, z = o.pos.z }, { x = 0, y = 1, z = 0 }, "sand")
            if kit.is_player(prey.id) then
                combat.buff(prey.id, "sand_curse", 7, { label = "Curse of dust", might = 0.7 })
            end
        end)
        return true
    end

    -- The king calls the sand up where somebody stands: it stirs first.
    local function geyser(u, e, prey, now)
        if now < u.next or not game.can_see(u.id, prey.id) then
            return false
        end
        W.stand(u, nil)
        W.face(u, e, prey.pos)
        u.next, u.stay, u.clip = now + u.sort.every * (0.9 + 0.4 * game.random()), now + 1.6, nil
        local at = { x = prey.pos.x, y = prey.pos.y, z = prey.pos.z }
        sound.at("burrow_up", at, 0.35)
        for i = 0, 9 do
            game.after(i * 0.11, function()
                local a = i * 1.9
                game.effect("dust", { x = at.x + math.cos(a) * 1.4, y = at.y + 0.1, z = at.z + math.sin(a) * 1.4 }, { x = 0, y = 1, z = 0 }, "sand")
            end)
        end
        foes.blow(u.id, "raise", 1.6, 1.2, function()
            for h = 0, 4 do
                game.effect("dust", { x = at.x, y = at.y + 0.3 + h * 0.6, z = at.z }, { x = 0, y = 1, z = 0 }, "sand")
            end
            sound.at("boss_slam", at, 0.45)
            for _, q in kit.players() do
                if W.playing(q) and math.abs(q.pos.y - at.y) < 2.2 and (q.pos.x - at.x) ^ 2 + (q.pos.z - at.z) ^ 2 < 1.9 ^ 2 then
                    game.damage(q.id, u.sort.damage, u.id)
                    pcall(game.movement_effect, q.id, "roots", { speed = 0.3, jump = 0 }, 1.2)
                end
            end
        end)
        return true
    end
    W.KINDS.embalmer.cast, W.KINDS.pharaoh.cast = curse, geyser

    -- He keeps the others between himself and whoever comes.
    local function lead(band, u, e, prey, now)
        if now >= (u.raise_at or 0) and raise(band, u, e, now) then
            return
        end
        local d = kit.dist(e.pos, prey.pos)
        if d < u.sort.reach and W.strike(u, e, prey, now) then
            return
        end
        u.look = prey.pos
        if d < KEEPS - 3 and now > (u.stuck or 0) then
            local a = math.atan2(e.pos.z - prey.pos.z, e.pos.x - prey.pos.x)
            local to = { x = e.pos.x + math.cos(a) * 4, y = e.pos.y, z = e.pos.z + math.sin(a) * 4 }
            if kit.dist(to, band.home) < band.far * 0.7 then
                W.go(u, e, to, 0.4, u.sort.run * u.slow, "walk")
                if u.astray then -- his back is to a wall
                    u.stuck = now + 3
                end
                return
            end
        end
        if d <= u.sort.shoots and curse(u, e, prey, now) then
            return
        elseif d > KEEPS + 3 then
            W.go(u, e, prey.pos, KEEPS, u.sort.speed * u.slow, "walk")
        else
            W.stand(u, nil)
            W.face(u, e, prey.pos)
        end
    end

    function Egypt.think(band, prey, _d, now)
        if not prey then
            for i, u in band.units do
                local e = game.entity(u.id)
                if not e or W.busy(u, now) then
                    continue
                elseif u.sort.raises and band.lying and now >= (u.raise_at or 0) and raise(band, u, e, now) then
                    continue
                end
                u.look = nil
                if W.go(u, e, Egypt.slot(band, if u.sort.raises then 1 else i, math.max(band.first, #band.units), band.home), 0.6, u.sort.speed, "walk") == "there" then
                    W.stand(u, if u.sort.shield then "guard" else nil)
                end
            end
            if band.state == "fight" and now > (band.lost_at or 0) + 6 then
                band.state, band.pos = "calm", band.home
            end
            return
        end
        band.lost_at = now
        if band.state ~= "fight" then
            band.state = "fight"
            sound.at("zombie_groan", band.pos, 0.5)
            if not band.warned and not band.floor then
                band.warned = true
                local sandy = land.name(math.floor(prey.pos.x), math.floor(prey.pos.y - 0.4), math.floor(prey.pos.z)) == "sand"
                W.say(band, if sandy then "The sand drags at your feet. They are slow, too." else "They are slow. But they do not stay down.", 4)
            end
        end
        local rest = {}
        for _, u in band.units do
            local e = game.entity(u.id)
            if not u.sort.raises then
                table.insert(rest, u)
            elseif e and not W.busy(u, now) then
                lead(band, u, e, prey, now)
            end
        end
        W.each_alone(band, prey, now, rest)
    end

    ---------------------------------------------------------------- the sand

    game.every(0.4, function()
        for _, band in W.bands do
            if band.people ~= "egypt" or band.state ~= "fight" then
                continue
            end
            for _, q in kit.players() do
                if W.playing(q) and kit.dist(q.pos, band.pos) < 24 and not game.seat(q.id) and not combat.of(q.id).driven then
                    if land.name(math.floor(q.pos.x), math.floor(q.pos.y - 0.4), math.floor(q.pos.z)) == "sand" then
                        local veil = require("utility").has(q.id, "sand_veil")
                        pcall(game.movement_effect, q.id, "sand", { speed = if veil then VEILED else DRAG }, 0.7)
                    end
                end
            end
        end
    end)

    W.PEOPLES.egypt = Egypt
end
