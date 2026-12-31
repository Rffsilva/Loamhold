-- How dangerous the world is: all the numbers in one place. What a land's threat level (horde.luau)
-- makes of the dead there: how much they stand, how hard they hit, how many go about, how many keep a
-- place, and how far they hear each other.
-- world: none
--
-- Anyone who puts a foe in the world asks here. D.body gives its health as entity props: `tough` is how many
-- times harder soldiers and towers of a town strike it (D.smite): the extra health is meant for players, whose
-- skills hit whole crowds. The worse the land, the less it makes up for: half of it where it is deadly.

local D = {}

D.TOUGH = 2.2 -- every foe but bosses stands so many times its kind's `hp`: no single skill of a wooden weapon ends a crowd

-- For each threat level (calm, uneasy, dangerous, deadly), see horde.luau.
D.LEVELS = {
    -- health, harm: times what they stand and do
    -- packs: chance that a pack goes about in a piece of land (PIECE metres), size: how many are in one, from and to
    -- guards: times as many at a place that is kept
    -- call: metres from which others come when one of them sees somebody
    -- leash: metres they follow from their place
    -- camps: at most so many around a place (horde.luau: AROUND)
    { health = 1, harm = 1, packs = 0.2, size = { 2, 3 }, guards = 1, call = 8, leash = 34, camps = 1 },
    { health = 1.15, harm = 1.25, packs = 0.42, size = { 3, 4 }, guards = 1.3, call = 14, leash = 42, camps = 3 },
    { health = 1.35, harm = 1.6, packs = 0.65, size = { 4, 6 }, guards = 1.8, call = 24, leash = 55, camps = 6 },
    { health = 1.6, harm = 1.8, packs = 0.9, size = { 6, 9 }, guards = 2.5, call = 36, leash = 75, camps = 9 },
}
D.PIECE = 46
D.NIGHT = 1.35 -- times as many packs at night
D.MOST, D.EACH = 80, 20 -- of the dead under the sky at once, and more for each further player

-- What lives on the land: whose dead keep its places (warbands.luau: PEOPLES).
D.PEOPLE = { plains = "rome", forest = "celt", mountains = "inca", desert = "egypt", tundra = "norse", volcano = "court" }

-- Set by horde.luau.
D.level = function(_pos) -- 1 to 4
    return 1
end
D.won = function(_pos, _heads) end -- those who kept a place are beaten
D.call = function(_pos, _prey, _far) end -- one of them has seen somebody
D.count = function() -- how many go about under the sky
    return 0
end
-- Set by main.luau: soldiers of a town who are out in the wild, a list of entities.
D.troops = function()
    return {}
end

function D.at(pos)
    return D.LEVELS[D.level(pos)]
end

-- The props of a foe whose kind has `hp`, `health` times as strong.
function D.body(hp, health)
    local k, h = D.TOUGH, health or 1
    return { hp = math.round(hp * k * h), max_hp = math.round(hp * k * h), tough = k * math.max(0.5, 1 - (h - 1) * 0.83) }
end

-- A blow by a town's soldier or tower.
function D.smite(id, amount, by)
    return game.damage(id, amount * (game.prop(id, "tough") or 1), by)
end

return D
