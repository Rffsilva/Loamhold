-- Achievements: what to go out and do for more points than doing things gives (trees.CAP).
-- Each is done once in a world by each player, and stays done.
-- world: none
--
-- One line each: { id, name, what to do, points, deed, how many }. `deed` is a counter of that tree
-- (trees.did, trees.count or trees.reach raise it); a list of counters asks for each of them once.
-- `km = true`: the counter is map squares of 8 m, shown as km². Ids are saved: never change or reuse one.
-- The fighter's lines for bosses come from trees.LANDS by themselves. `LANDS` and `CITIES` stand for how
-- many lands and dead cities there are. Only add what can really be done in every kind of world,
-- and at most 15 for a tree: the page (assets/ui/trees.glass) holds no more.

local M = {}
local LANDS, CITIES = "lands", "cities"

M.LIST = {
    fighter = {
        { "free1", "Liberator", "Free a dead city", 1, "cities", 1 },
        { "free5", "No more dead streets", "Free every dead city", 3, "cities", CITIES },
        { "bell", "The bell is still", "Win the trial of the bell", 1, "trial", 1 },
        { "rift5", "Shut from this side", "Be there when 5 old rifts are broken", 2, "rifts", 5 },
        { "foes", "A thousand down", "Be near when 1000 creatures fall", 2, "foes", 1000 },
    },
    crafter = {
        { "heart", "Heart of the forge", "Make the Heart mace or the Heart wand", 3, "m_heart_mace", 1 },
        { "starset", "Dressed in starlight", "Make every piece of starstone armour", 3, { "m_star_helmet", "m_star_plate", "m_star_legs", "m_star_boots" } },
        { "weaveset", "Finest thread", "Make every piece of the better cloth armour", 2, { "m_weave_helmet", "m_weave_plate", "m_weave_legs", "m_weave_boots" } },
        { "first50", "Knows how", "Make 50 different things", 3, "first", 50 },
        { "star25", "Star digger", "Dig 25 starstone ores", 2, "stars", 25 },
        { "ore", "Deep pockets", "Dig 1000 ores", 2, "ore", 1000 },
        { "dug", "Mover of hills", "Dig 5000 blocks", 2, "dug", 5000 },
        { "smelt", "The fire never sleeps", "Smelt 500 things", 2, "smelted", 500 },
        { "mend", "Good as new", "Mend 25 worn things", 1, "mended", 25 },
    },
    builder = {
        { "age2", "More than a camp", "Bring a town to the Village age", 1, "age", 2 },
        { "age3", "Market day", "Bring a town to the Town age", 2, "age", 3 },
        { "age4", "City founder", "Take a town all the way to the City age", 4, "age", 4 },
        { "wonder", "Wonder of the world", "Finish a wonder", 4, "wonder", 1 },
        { "line", "All aboard", "Join two places by rail", 2, "line", 1 },
        { "raid3", "Not one crumb", "Hold off 3 raids that get away with nothing", 2, "raids", 3 },
        { "placed", "Stone upon stone", "Place 5000 blocks", 2, "placed", 5000 },
        { "helped", "One of them", "Do 300 rounds of work by hand", 2, "helped", 300 },
        { "grown", "Bread for all", "Bring in 500 crops", 2, "grown", 500 },
        { "bred", "Full stables", "Breed 30 animals", 1, "bred", 30 },
    },
    explorer = {
        { "map1", "First sheet", "Fill a quarter of a square kilometre of your map", 1, "map", 3907, km = true },
        { "map2", "Mapmaker", "Fill 1 square kilometre of your map", 2, "map", 15625, km = true },
        { "map3", "The known world", "Fill 3 square kilometres of your map", 3, "map", 46875, km = true },
        { "ruin4", "Nothing left behind", "Open the chest of 4 ruins", 2, "ruins", 4 },
        { "lairs", "Where they sleep", "Find every boss's lair", 3, "lairs", LANDS },
        { "lost", "Names on old stones", "Find every dead city", 3, "lost", CITIES },
        { "pages", "The whole story", "Find all ten pages of the diary", 2, "pages", 10 },
        { "chests50", "Lid after lid", "Open 50 chests in ruins and out of the ground", 3, "chests", 50 },
        { "felt100", "It never lies", "Be led to 100 finds by your detector", 2, "felt", 100 },
        { "caches10", "X marks the spot", "Dig up 10 buried treasures", 2, "caches", 10 },
        { "surveys25", "Drawn from a hilltop", "Make 25 surveys of new land", 2, "surveys", 25 },
    },
}

return M
