-- The gifts of the wonders: whoever comes near one that stands has its gift for two hours, whichever
-- town it is in. Each land's gift is another one, so it pays to visit them all before a big fight.
-- They outlast a fall, and are saved as the seconds left.
-- world: none

local sound = require("sound")
local kit = require("kit/core")
local combat = require("combat")
local town = require("town")
local W = {}

local LASTS = 7200
local NEAR = 40 -- metres from its middle
local GIFTS = {
    plains = { label = "Harvest", says = "you heal slowly", regen = 0.5 },
    forest = { label = "World Tree", says = "you run faster", speed = 1.12 },
    mountains = { label = "Sky Stair", says = "you take less harm", cut = 0.12 },
    desert = { label = "Sun", says = "you hit harder", might = 1.12 },
    tundra = { label = "Frost Star", says = "you jump higher", lift = 1.35 },
    volcano = { label = "Jade Pagoda", says = "your skills are ready sooner", sooner = 0.12 },
}
W.GIFTS = GIFTS

local has = {} -- player -> land -> when it ends

local function wear(p, land, seconds)
    combat.buff(p, "gift_" .. land, seconds, table.clone(GIFTS[land]))
end

function W.give(p, land, def)
    has[p] = has[p] or {}
    local now, before = game.time(), has[p][land]
    if before and before - now > LASTS - 60 then
        return
    end
    has[p][land] = now + LASTS
    wear(p, land, LASTS)
    if not before or before <= now then
        kit.message(p, def.name .. ": " .. GIFTS[land].says .. " for 2 hours", 6)
        sound.to(p, "goal", 0.5)
    end
end

function W.text(p)
    local out = {}
    for land, ends in has[p] or {} do
        local left = math.floor(ends - game.time())
        if left > 0 then
            table.insert(out, land .. ":" .. left)
        end
    end
    return if #out > 0 then table.concat(out, ",") else nil
end

function W.read(p, text)
    has[p] = {}
    for land, left in string.gmatch(text or "", "(%a+):(%d+)") do
        if GIFTS[land] then
            has[p][land] = game.time() + (tonumber(left) or 0)
        end
    end
end

function W.forget(p)
    has[p] = nil
end

game.every(1, function()
    local now = game.time()
    for _, q in kit.players() do
        for _, t in town.towns do
            for _, b in t.builds do
                local def = town.B[b.kind]
                if def.wonder and b.done and kit.dist(q.pos, town.middle_of(b)) < NEAR then
                    W.give(q.id, def.wonder, def)
                end
            end
        end
        for land, ends in has[q.id] or {} do -- (falling takes every other help away)
            if ends > now + 1 and not combat.of(q.id).buffs["gift_" .. land] then
                wear(q.id, land, ends - now)
            end
        end
    end
end)

return W
