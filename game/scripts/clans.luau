-- How the dead of the forest fight. The clans kneel among the trees, and strike once you stand
-- in the middle of them; the druids pray, and call roots out of the ground.
-- world: none
--
-- Given to warbands.luau: PEOPLES.celt and PEOPLES.druids. While a band hides (state "low"), a leaf
-- stirs now and then: who looks and listens finds them first, and a blow at one who kneels counts
-- three times (warbands.luau: `low`).

local combat = require("combat")
local flair = require("flair")
local foes = require("foes")
local kit = require("kit/core")
local sound = require("sound")

local RING, TIGHT = 7.5, 3.1 -- metres from the middle that they kneel, in the open and in a room
local TRAP, TOUCH = 4.6, 2.4 -- they rise when somebody is this near to their middle, or to one of them
local STIR = 24 -- metres from which one hears them
local BACK = 7 -- seconds without anyone to fight: they hide again

return function(W)
    local function slot(band, i, n, pos)
        local a = (i - 1) / n * math.pi * 2 + band.home.x
        local r = if band.floor then TIGHT else RING + (i % 3 - 1) * 1.4
        return { x = pos.x + math.cos(a) * r, y = pos.y, z = pos.z + math.sin(a) * r }
    end

    -- Everyone up, from all sides at once.
    local function rise(band, now)
        band.state, band.lost_at = "up", now
        band.angry = now + 10
        sound.at("horn", band.pos, 0.45)
        for _, u in band.units do
            u.low, u.clip = nil, nil
            u.next = now + 0.5 + game.random() * 0.5
            local e = game.entity(u.id)
            if e then
                game.effect("nature_hit", { x = e.pos.x, y = e.pos.y + 0.6, z = e.pos.z })
                sound.at("dig", e.pos, 0.4, "leaves")
            end
        end
        W.say(band, if band.caught then "They were all round you!" else "The clans rise!", 3)
    end

    -- On their way to their places, and down on one knee.
    local function hide(band, now, clip)
        for i, u in band.units do
            local e = game.entity(u.id)
            if e and not W.busy(u, now) then
                local to = band.how.slot(band, i, band.first, band.home, band.yaw)
                if u.low then
                    continue
                elseif W.go(u, e, to, 0.7, u.sort.speed, "walk") == "there" or now > (band.settle or 0) then
                    W.stand(u, clip)
                    W.face(u, e, band.home)
                    u.low = true
                end
            end
        end
    end

    local Celt = { slot = slot }

    -- Three with axes and one with a bow; many have a man of willow with them.
    function Celt.list(n)
        local l = {}
        for i = 1, n do
            l[i] = if i % 4 == 0 then "hunter" else "clansman"
        end
        if n >= 8 then
            l[1] = "wicker"
        end
        return l
    end

    function Celt.made(band)
        band.state, band.settle, band.stir = "low", game.time() + 6, game.time() + 2
    end

    function Celt.think(band, prey, _d, now)
        if band.state == "calm" then
            Celt.made(band)
        end
        if band.state == "low" then
            hide(band, now, "kneel")
            local q, near = W.nearest(band.home)
            if not q then
                return
            end
            if (band.angry or 0) > now then
                rise(band, now)
                return
            end
            if near < TRAP and math.abs(q.pos.y - band.home.y) < 5 then
                band.caught = true
                rise(band, now)
                return
            end
            for _, u in band.units do
                if kit.dist(u.spot, q.pos) < TOUCH then
                    rise(band, now)
                    return
                end
            end
            if near < STIR and now > band.stir and #band.units > 0 then
                band.stir = now + 2.5 + game.random() * 2.5
                local u = band.units[game.random(1, #band.units)]
                game.effect("nature_hit", { x = u.spot.x, y = u.spot.y + 0.5, z = u.spot.z })
                sound.at("dig", u.spot, 0.22, "leaves")
                if not band.warned then
                    band.warned = true
                    W.say(band, if band.floor then "Something breathes in the dark." else "The birds are silent. Leaves stir, but there is no wind.", 5)
                end
            end
            return
        end
        if prey then
            band.lost_at = now
            W.each_alone(band, prey, now)
        elseif now > (band.lost_at or 0) + BACK then
            band.pos, band.caught, band.warned = band.home, nil, nil
            band.state, band.settle, band.stir = "low", now + 9, now + 3
        else
            for _, u in band.units do
                W.stand(u, nil)
            end
        end
    end

    ---------------------------------------------------------------- the druids

    -- Roots come up where somebody stands: they show first, and hold and hurt who is still there.
    local function roots(u, e, prey, now)
        if now < u.next or not game.can_see(u.id, prey.id) then
            return false
        end
        W.stand(u, nil)
        W.face(u, e, prey.pos)
        u.next, u.stay, u.clip = now + u.sort.every * (0.9 + 0.4 * game.random()), now + 1.5, nil
        local at = { x = prey.pos.x, y = prey.pos.y, z = prey.pos.z }
        sound.at("sk_druid_1", e.pos, 0.4)
        flair.effect("holy_aura", { x = e.pos.x, y = e.pos.y + 1.6, z = e.pos.z })
        for i = 0, 3 do
            game.after(i * 0.3, function()
                local a = i * 1.7
                game.effect("nature_hit", { x = at.x + math.cos(a) * 0.8, y = at.y + 0.1, z = at.z + math.sin(a) * 0.8 })
            end)
        end
        foes.blow(u.id, "strike", 1.4, 1.15, function()
            game.effect("dust", at, { x = 0, y = 1, z = 0 }, "bark")
            game.effect("nature_hit", { x = at.x, y = at.y + 0.6, z = at.z })
            sound.at("burrow_up", at, 0.6)
            for _, q in kit.players() do
                if W.playing(q) and math.abs(q.pos.y - at.y) < 1.4 and (q.pos.x - at.x) ^ 2 + (q.pos.z - at.z) ^ 2 < 1.5 ^ 2 then
                    game.damage(q.id, u.sort.damage, u.id)
                    pcall(game.movement_effect, q.id, "roots", { speed = 0.05, jump = 0 }, 1.4)
                end
            end
        end)
        return true
    end
    W.KINDS.druid.cast, W.KINDS.archdruid.cast = roots, roots

    local Druids = {}

    -- They stand in a ring and pray; half of those with them kneel outside it.
    function Druids.list(n)
        local l = { "druid", "druid", "druid" }
        if n > 5 then
            l[1] = "archdruid"
        end
        for i = 4, n do
            l[i] = if i % 4 == 0 then "hunter" else "clansman"
        end
        return l
    end

    function Druids.slot(band, i, n, pos)
        if i > 3 then
            return slot(band, i - 3, math.max(1, n - 3), pos)
        end
        local a = i / 3 * math.pi * 2 + 0.5
        return { x = pos.x + math.cos(a) * 2, y = pos.y, z = pos.z + math.sin(a) * 2 }
    end

    function Druids.made(band)
        Celt.made(band)
        band.priests = 3
    end

    function Druids.think(band, prey, d, now)
        if band.state == "low" then
            for i, u in band.units do
                if u.sort.cast and not u.low then
                    local e = game.entity(u.id)
                    local to = Druids.slot(band, i, band.first, band.home)
                    if e and (W.go(u, e, to, 0.5, u.sort.speed, "walk") == "there" or now > (band.settle or 0)) then
                        W.stand(u, "pray")
                        W.face(u, e, band.home)
                        u.low = true
                    end
                end
            end
            if prey and d < 13 then
                W.say(band, "The druids break off their prayer.", 3)
                rise(band, now)
                return
            end
        end
        Celt.think(band, prey, d, now)
    end

    W.PEOPLES.celt, W.PEOPLES.druids = Celt, Druids
end
