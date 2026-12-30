-- Fire left on the ground for a few seconds: what the volcano's demons, its
-- lions and the Bull Demon King leave behind. It hurts players who stand in it.
-- world: none

local kit = require("kit/core")
local health = require("kit/health")
local M = {}

local MOST = 24 -- places that burn at once; the oldest goes out first
local EVERY = 0.5
local list = {} -- { x, y, z, r, ends, harm }

M.heat = function(_p) -- what is left of the harm for them, 0 to 1 (main.luau)
    return 1
end

-- harm: for each half second in it.
function M.put(at, r, seconds, harm)
    if #list >= MOST then
        table.remove(list, 1)
    end
    table.insert(list, { x = at.x, y = at.y, z = at.z, r = r, ends = game.time() + seconds, harm = harm or 5 })
    game.ring({ x = at.x, y = at.y + 0.05, z = at.z }, r, { color = "#FF8A3A", seconds = seconds, size = 4 })
end

game.every(EVERY, function()
    if #list == 0 then
        return
    end
    local now = game.time()
    for i = #list, 1, -1 do
        local f = list[i]
        if now >= f.ends then
            table.remove(list, i)
        else
            require("flair").effect("floor_fire", { x = f.x, y = f.y + 0.1, z = f.z })
        end
    end
    for _, q in kit.players() do
        for _, f in list do
            if (q.pos.x - f.x) ^ 2 + (q.pos.z - f.z) ^ 2 < f.r * f.r and math.abs(q.pos.y - f.y) < 1.2 and not health.is_dead(q.id) and M.heat(q.id) > 0 then
                game.damage(q.id, f.harm * M.heat(q.id))
                break -- (standing in two fires is no worse than in one)
            end
        end
    end
end)

function M.clear()
    table.clear(list)
end

return M
