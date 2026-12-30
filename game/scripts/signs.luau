-- What there is to look for in a land, told on the way in: a land is far too wide to find it by chance.
-- world: none

local lands = require("lands")
local saves = require("saves")
local bosses = require("bosses")
local city = require("city")
local trees = require("trees")
local M = {}

-- One line on the dead city and the boss of a land, and which way they lie from player q; nil: nothing left there.
function M.told(land, q)
    local l, list = trees.BY_LAND[land], {}
    if not l then
        return nil
    end
    local c = city.BY[l.city or ""]
    if c and c.ready and not saves.data(q.id, "city_" .. c.id) then
        table.insert(list, "The dead hold " .. c.name .. ", " .. lands.way(q.pos.x, q.pos.z, c.at[1], c.at[2]))
    end
    local lair = bosses.lair(l.boss)
    if lair and not trees.beaten(q.id, l.boss) then
        table.insert(list, bosses.BY[l.boss].name .. " waits " .. lands.way(q.pos.x, q.pos.z, lair.pos.x, lair.pos.z))
    end
    return if #list > 0 then table.concat(list, ". ") .. "." else nil
end

return M
