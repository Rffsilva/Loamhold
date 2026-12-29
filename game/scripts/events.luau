-- What happens to a town now and then, about once in two days, at midday: a bitterly cold night to come,
-- a merchant, a sickness. Each asks for one decision, on a card in the view from above; nobody answers in
-- time: the second choice. Only towns someone is near have them, and they are not saved.
-- world: none

local sound = require("sound")
local kit = require("kit/core")
local town = require("town")
local E = {}

local NEAR = 120
local ANSWER = 240 -- seconds to decide
local CHANCE = 0.5
local WHAT_IT_COSTS = 300 -- seconds a town works slower, when it chose to bear it

local function villagers(t)
    return math.max(3, town.heads(t, "villager"))
end

-- The treats another land grows, and what this town has most of.
local function offer(t)
    local own = town.own_treat(t)
    local best
    for _, res in { "food", "wood", "stone", "flour", "planks", "bread" } do
        if t.stock[res] >= 150 and (not best or t.stock[res] > t.stock[best]) then
            best = res
        end
    end
    local list = {}
    for _, res in town.KINDS do
        if town.TREATS[res] and res ~= own and town.room(t, res) >= 20 then
            table.insert(list, res)
        end
    end
    if best and #list > 0 then
        return best, list[game.random(1, #list)]
    end
    return nil
end

-- kind -> fn(t): the card, or nil when it does not fit this town now.
-- A card: title, text, cost (of yes), yes, no (what the buttons say), did(t, true or false) returns what is told.
local KINDS = {}

function KINDS.cold(t)
    local n = villagers(t)
    local cost = if t.age >= 3 then { coal = n * 2 } else { wood = n * 6 }
    return {
        title = "A bitterly cold night comes",
        text = "Give them something to burn, or tomorrow all work a third slower for 5 minutes",
        cost = cost, yes = "Keep them warm: " .. town.cost_text(cost), no = "Let them freeze",
        did = function(warm)
            if warm then
                return "Every hearth burns tonight: the cold does your people no harm"
            end
            t.frost = true
            return "Your people go to bed cold. They will be slow tomorrow"
        end,
    }
end

function KINDS.merchant(t)
    local give, get = offer(t)
    if not give then
        return nil
    end
    local cost = { [give] = 120 }
    local treat = town.TREATS[get]
    return {
        title = "A merchant is at the gate",
        text = "20 " .. town.good(get) .. " from a land far away. With it, " .. treat.does,
        cost = cost, yes = "Buy it for " .. town.cost_text(cost), no = "Send them on",
        did = function(buys)
            if not buys then
                return "The merchant moves on"
            end
            t.stock[get] += math.min(20, town.room(t, get))
            return "20 " .. town.good(get) .. " in the warehouse"
        end,
    }
end

function KINDS.sickness(t)
    local n = villagers(t)
    if n < 8 then
        return nil
    end
    -- clean water: where every house has a well close by, it stays away more often than not
    local dry
    for _, b in t.builds do
        dry = dry or (b.kind == "house" and b.done and town.wants(t, { kind = "house", x = b.x, z = b.z, level = 1 }) ~= nil)
    end
    if not dry and game.random() < 0.7 then
        return nil
    end
    local cost = if t.age >= 3 then { bread = n * 2 } else { food = n * 8 }
    return {
        title = "A sickness goes round",
        text = "Good food heals them at once. Without it, all work at half speed for 5 minutes" .. (if dry then ". A house near a well is seldom sick" else ""),
        cost = cost, yes = "Feed them well: " .. town.cost_text(cost), no = "Let it pass",
        did = function(fed)
            if fed then
                return "Your people are well again"
            end
            t.slow = { by = 0.5, till = game.time() + WHAT_IT_COSTS, why = "Sick" }
            return "Half the town is in bed. It will pass in 5 minutes"
        end,
    }
end
local ORDER = { "cold", "merchant", "sickness" }

-- Begin one in a town (kind: nil for any that fits). Returns true if there is one now.
function E.begin(t, kind)
    if t.event or t.raid or t.loading or not t.builds[1].done then
        return false
    end
    local from = game.random(1, #ORDER)
    for i = 0, #ORDER - 1 do
        local k = ORDER[(from + i - 1) % #ORDER + 1]
        local card = if kind == nil or k == kind then KINDS[k](t) else nil
        if card and not (kind == nil and k == t.last_event) then
            card.till = game.time() + ANSWER
            t.event, t.last_event = card, k
            town.tell(t, card.title .. ". Decide at the town center", 8)
            sound.at("horn", town.middle_of(t.builds[1]), 0.15)
            return true
        end
    end
    return false
end

-- The answer. Returns why not, or nil.
function E.answer(t, yes)
    local card = t.event
    if not card then
        return nil
    end
    if yes then
        local why = town.lacks(t, card.cost)
        if why then
            return why
        end
        town.pay(t, card.cost)
    end
    t.event = nil
    t.dirty = true
    town.tell(t, card.did(yes), 7)
    return nil
end

local function someone_near(t)
    for _, q in kit.players() do
        if kit.dist(q.pos, town.middle_of(t.builds[1])) < NEAR then
            return true
        end
    end
    return false
end

-- Called at midday.
function E.midday()
    for _, t in town.towns do
        if t.builds[1] and t.age >= 2 and someone_near(t) and game.random() < CHANCE then
            E.begin(t)
        end
    end
end

-- Called at dawn: whoever froze is slow now.
function E.dawn()
    for _, t in town.towns do
        if t.frost then
            t.frost = nil
            t.slow = { by = 0.67, till = game.time() + WHAT_IT_COSTS, why = "Frozen" }
            town.tell(t, "Your people are stiff with cold and work slowly this morning", 6)
        end
    end
end

game.every(1, function()
    for _, t in town.towns do
        if t.event and game.time() > t.event.till then
            E.answer(t, false)
        end
    end
end)

return E
