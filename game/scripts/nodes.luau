-- What lies on the ground to gather: berry bushes, boulders and trees; and gold, which is rare: one patch by
-- each new town, and veins deep in the rock, most of them in the mountains (`vein`).
-- world: none
--
-- A node is { res, cells, x, y, z, left }: `cells` are its blocks, each worth
-- EACH[res]; a block goes from the world when it is used up. Bushes, boulders
-- and gold are laid over the land as players come near, always in the same
-- places; what was taken stays gone (land.luau remembers the blocks). Trees
-- are part of the land: they become nodes when someone goes to fell them.

local lands = require("lands")
local sound = require("sound")
local kit = require("kit/core")
local land = require("land")
local M = {}

local EACH = { wood = 12, stone = 25, gold = 20, food = 40, flax = 1, amber = 1, obsidian = 1, tar = 1, ice = 1, cinnabar = 1, sulfur = 1, tea = 1, olive = 1, vervain = 1, silver = 1, nuts = 1, salt = 1, cane = 1, peat = 1, barley = 1 }
M.EACH = EACH
local CELL = 28
local PLANTS = { wild_flax = true, amber_stump = true, ice_cluster = true, cinnabar_rock = true, sulfur_rock = true, wild_tea = true, olive1 = true, olive2 = true, olive3 = true, wild_vervain = true, silver_ore = true, wild_nuts = true, cane1 = true, cane2 = true, cane3 = true, wild_barley = true }
local GROUNDS = { grass = true, dirt = true, sand = true, snow = true, stone = true, ash = true, basalt = true }

M.on = false -- true while a world is open
M.list = {} -- every node laid, but not the trees
local trees = {} -- "x,z" -> node
local laid = {}
local free = function()
    return true
end -- may something stand here? (town.luau)

function M.setup(fn)
    free = fn
end

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

-- The ground itself, not the trees on it.
function M.ground(x, z)
    local y = game.ground(x, z)
    if not y then
        return nil
    end
    y = math.round(y)
    local cx, cz = math.floor(x), math.floor(z)
    for _ = 1, 14 do
        local name = land.name(cx, y - 1, cz)
        if name ~= "leaves" and name ~= "log" and name ~= "air" and name ~= "bush" and not PLANTS[name] then
            break
        end
        y -= 1
    end
    return y
end
local ground = M.ground

---------------------------------------------------------------- bushes, boulders, gold

local SHAPES = {
    food = { { 0, 0 }, { 2, 1 }, { -1, 2 }, { 1, -2 } },
    stone = { { 0, 0, 2 }, { 1, 0 }, { 0, 1 }, { 1, 1, 2 }, { -1, 0 }, { 0, -1 } },
    gold = { { 0, 0, 2 }, { 1, 0 }, { 0, 1 }, { -1, 1 } },
}
SHAPES.flax = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 1 }, { 1, 2 }, { -1, -1 }, { 2, 1 } }
SHAPES.amber = { { 0, 0 }, { 2, 1 }, { -1, 2 } }
SHAPES.obsidian = { { 0, 0, 2 }, { 1, 0 }, { 0, 1 }, { 1, 1, 2 } }
SHAPES.tar = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 }, { -1, 0 }, { 0, -1 } }
SHAPES.ice = { { 0, 0 }, { 1, 1 }, { -1, 1 }, { 1, -1 } }
SHAPES.olive = { { 0, 0 } }
SHAPES.cinnabar = { { 0, 0 }, { 1, 0 }, { -1, 1 }, { 0, -1 } }
SHAPES.sulfur = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 } }
SHAPES.vervain = { { 0, 0 }, { 1, 1 }, { -1, 1 } }
SHAPES.silver = { { 0, 0, 2 }, { 1, 0 }, { 0, -1 } }
SHAPES.nuts = { { 0, 0 }, { 1, 1 }, { -1, 1 }, { 1, -1 } }
SHAPES.salt = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 }, { -1, 0 }, { 0, -1 }, { 2, 0 }, { 1, 2 } }
SHAPES.cane = { { 0, 0 }, { 0, -1 }, { 1, 2 }, { -2, 1 }, { 1, 0 }, { 0, 1 }, { -1, 1 }, { 1, -1 }, { 2, 1 }, { -1, -1 }, { -2, 0 }, { 0, 2 } }
SHAPES.peat = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 }, { -1, 0 }, { 0, -1 }, { 2, 1 }, { -1, 1 } }
SHAPES.barley = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { -1, 1 } }
SHAPES.tea = { { 0, 0 }, { 1, 0 }, { 2, 1 }, { 0, 2 }, { -1, 2 } }
local BLOCK = { olive = "olive3", food = "bush", stone = "stone", gold = "gold_ore", flax = "wild_flax", amber = "amber_stump", obsidian = "obsidian", tar = "tar", ice = "ice_cluster", cinnabar = "cinnabar_rock", sulfur = "sulfur_rock", tea = "wild_tea", vervain = "wild_vervain", silver = "silver_ore", nuts = "wild_nuts", salt = "salt", cane = "cane3", peat = "peat", barley = "wild_barley" }
local SUNK = { tar = true, salt = true, peat = true } -- a pool, in the ground and not on it
-- What only one kind of land has. (What each becomes is in items.luau.) A list: several, found more often.
M.OWN = { plains = { "flax", "olive" }, forest = { "amber", "vervain" }, mountains = { "obsidian", "silver", "nuts" }, desert = { "tar", "salt", false }, tundra = { "ice", "peat", "barley" }, volcano = { "sulfur", "tea", "sulfur", "cinnabar" } }

local function lay(res, x, z)
    local base = ground(x + 0.5, z + 0.5)
    if not base then
        return nil
    end
    for _, o in M.list do
        if not o.gone and o.res == res and math.abs(o.x - x - 0.5) < 4 and math.abs(o.z - z - 0.5) < 4 then
            return o -- laid already
        end
    end
    local node = { res = res, x = x + 0.5, y = base, z = z + 0.5, cells = {}, left = EACH[res] }
    for _, c in SHAPES[res] do
        local cx, cz = x + c[1], z + c[2]
        local y = ground(cx + 0.5, cz + 0.5)
        if y and math.abs(y - base) <= 1 and free(cx, cz) then
            y -= if SUNK[res] then 1 else 0
            for up = 0, (c[3] or 1) - 1 do
                if land.name(cx, y + up, cz) == BLOCK[res] then
                    table.insert(node.cells, { cx, y + up, cz }) -- (there already: put back by M.heap)
                elseif (if SUNK[res] then GROUNDS[land.name(cx, y, cz)] else land.name(cx, y + up, cz) == "air") and not land.changed(cx, y + up, cz) and land.room(BLOCK[res], cx, y + up, cz) then
                    land.set(nil, BLOCK[res], cx, y + up, cz, 0, true)
                    table.insert(node.cells, { cx, y + up, cz })
                end
            end
        end
    end
    if #node.cells == 0 then
        return nil
    end
    table.insert(M.list, node)
    return node
end

-- Is this a fair place for one: dry, level, open, nothing in the way?
local function fair(x, z, least)
    local low, high = math.huge, -math.huge
    for dx = -1, 2 do
        for dz = -1, 2 do
            if (dx + dz) % 2 == 0 then
                local y = game.ground(x + dx + 0.5, z + dz + 0.5)
                if not y or not free(x + dx, z + dz) then
                    return false
                end
                low, high = math.min(low, y), math.max(high, y)
            end
        end
    end
    return low >= (least or 1) and high - low <= 1.1 and not lands.wet(x + 0.5, z + 0.5, low) and GROUNDS[land.name(x, math.round(low) - 1, z)] == true
end

-- Rocks of n blocks at a place, whatever was there before (p: who changes the land).
function M.heap(p, res, x, y, z, n)
    local node = { res = res, x = x + 0.5, y = y, z = z + 0.5, cells = {}, left = EACH[res] }
    for _, c in SHAPES[res] do
        for up = 0, (c[3] or 1) - 1 do
            if #node.cells < n then
                land.set(p, BLOCK[res], x + c[1], y + up, z + c[2], 0, true)
                table.insert(node.cells, { x + c[1], y + up, z + c[2] })
            end
        end
    end
    table.insert(M.list, node)
    return node
end

function M.put(res, x, z)
    return lay(res, x, z)
end

-- A fair place about `far` from a point, or nil.
function M.place_near(x, z, far, salt)
    for k = 0, 23 do
        local a = (hash(x, z, salt) + k / 24) * math.pi * 2
        local r = far + (k % 3) * 3
        local nx, nz = math.floor(x + math.cos(a) * r), math.floor(z + math.sin(a) * r)
        if fair(nx, nz) then
            return nx, nz
        end
    end
    return nil
end

local function cell(cx, cz)
    local h = hash(cx, cz, 3)
    if h > 0.46 then
        return
    end
    local res = if h < 0.24 then "food" else "stone"
    for k = 1, 3 do
        local x = math.floor((cx + 0.15 + 0.7 * hash(cx, cz, 10 + k)) * CELL)
        local z = math.floor((cz + 0.15 + 0.7 * hash(cx, cz, 20 + k)) * CELL)
        if fair(x, z) then
            lay(res, x, z)
            return
        end
    end
end

-- What the land has of its own, about every second piece of it.
local function own(cx, cz)
    local h = hash(cx, cz, 7)
    if h > 0.85 then
        return
    end
    for k = 1, 8 do
        local x = math.floor((cx + 0.15 + 0.7 * hash(cx, cz, 30 + k)) * CELL)
        local z = math.floor((cz + 0.15 + 0.7 * hash(cx, cz, 40 + k)) * CELL)
        local res = M.OWN[lands.of(x, z) or ""]
        if type(res) == "table" then
            res = res[1 + math.floor(hash(cx, cz, 8) * #res)]
        elseif h > 0.5 or k > 3 then
            return
        end
        if res and fair(x, z) then
            local node = lay(res, x, z)
            if node then
                node.own = true -- for players: no villager is sent there
            end
            return
        end
    end
end

-- By the water of the desert sugar cane grows: along rivers, round lakes.
local function shore(cx, cz)
    local mx, mz = (cx + 0.5) * CELL, (cz + 0.5) * CELL
    if lands.of(mx, mz) ~= "desert" then
        return
    end
    local done, palm = 0, false
    for k = 1, 26 do
        local x, z = math.floor((cx + hash(cx, cz, 110 + k)) * CELL), math.floor((cz + hash(cx, cz, 140 + k)) * CELL)
        if lands.water(x + 0.5, z + 0.5) and lands.exact(x, z) == "desert" then
            for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
                for far = 1, 16 do
                    local nx, nz = x + d[1] * far, z + d[2] * far
                    if not lands.wet(nx + 0.5, nz + 0.5) then
                        local ax, az = nx + d[1] * 2, nz + d[2] * 2
                        if done < 3 and fair(ax, az, 0) and lay("cane", ax, az) then
                            done += 1
                        end
                        local px, pz = nx + d[1] * 6 + d[2] * 5, nz + d[2] * 6 + d[1] * 5
                        if not palm and done > 0 and hash(cx, cz, 170) < 0.6 and fair(px, pz, 0) then -- palms behind it
                            palm = true
                            local places = require("places")
                            places.lay(places.site("e_palm", px, ground(px + 0.5, pz + 0.5), pz, math.floor(hash(cx, cz, 171) * 4)), true)
                        end
                        break
                    end
                end
            end
        end
        if done >= 3 and palm then
            return
        end
    end
end

-- Gold lies deep: in some squares of land one vein, always in the same place, 14 to 30 m under the ground there,
-- with a single glint of it in the grass or stone right above. What was dug stays gone.
local WIDE = 320
local VEINS = { mountains = 0.5, volcano = 0.12, forest = 0.05, plains = 0.05, desert = 0.05, tundra = 0.08 } -- how many squares have one
M.VEINS = VEINS
local LUMP = { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 0, 1 }, { 0, 1, 0 }, { 1, 1, 0 }, { 0, -1, 0 }, { -1, 0, 0 }, { 0, 0, -1 } }
local ROCK = { stone = true, basalt = true, dirt = true }

-- Where a square's vein is: x, z, how deep; nil: none.
function M.vein(cx, cz)
    local x = math.floor((cx + 0.1 + 0.8 * hash(cx, cz, 91)) * WIDE)
    local z = math.floor((cz + 0.1 + 0.8 * hash(cx, cz, 92)) * WIDE)
    if hash(cx, cz, 90) < (VEINS[lands.of(x, z) or ""] or 0) then
        return x, z, 14 + math.floor(16 * hash(cx, cz, 93))
    end
    return nil
end

local function lay_vein(x, z, deep)
    local top = ground(x + 0.5, z + 0.5)
    if not top or top < 1 or lands.wet(x + 0.5, z + 0.5, top) then
        return
    end
    for _, c in LUMP do
        local vx, vy, vz = x + c[1], top - deep + c[2], z + c[3]
        if ROCK[land.name(vx, vy, vz)] and not land.changed(vx, vy, vz) then
            land.set(nil, "gold_ore", vx, vy, vz, 0, true)
        end
    end
    if free(x, z) and GROUNDS[land.name(x, top - 1, z)] and not land.changed(x, top - 1, z) then
        land.set(nil, "gold_ore", x, top - 1, z, 0, true)
    end
end

game.every(1, function()
    if not M.on or land.waiting() > 0 then
        return
    end
    for _, p in kit.players() do
        local px, pz = p.pos.x // WIDE, p.pos.z // WIDE
        for dx = -1, 1 do
            for dz = -1, 1 do
                local key = (px + dx) .. "," .. (pz + dz) .. "v"
                if not laid[key] then
                    local x, z, deep = M.vein(px + dx, pz + dz)
                    if not x then
                        laid[key] = true
                    elseif (x - p.pos.x) ^ 2 + (z - p.pos.z) ^ 2 < 72 * 72 then
                        laid[key] = true
                        lay_vein(x, z, deep)
                        return
                    end
                end
            end
        end
    end
end)

-- One piece of land at a time, the nearest first.
game.every(0.2, function()
    if not M.on or land.waiting() > 0 then
        return
    end
    for _, p in kit.players() do
        local px, pz = math.floor(p.pos.x / CELL), math.floor(p.pos.z / CELL)
        for r = 0, 3 do
            for dx = -r, r do
                for dz = -r, r do
                    if math.max(math.abs(dx), math.abs(dz)) == r then
                        local key = (px + dx) .. "," .. (pz + dz)
                        if not laid[key] then
                            laid[key] = true
                            cell(px + dx, pz + dz)
                            return
                        elseif not laid[key .. "o"] then
                            laid[key .. "o"] = true
                            own(px + dx, pz + dz)
                            return
                        elseif not laid[key .. "w"] then
                            laid[key .. "w"] = true
                            shore(px + dx, pz + dz)
                            return
                        end
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------- trees

-- The tree whose trunk is nearest to a point, as a node, or nil.
function M.tree(x, y, z)
    local cx, cz = math.floor(x), math.floor(z)
    local best, at
    for dx = -3, 3 do
        for dz = -3, 3 do
            local d = dx * dx + dz * dz
            if d <= 13 and (not best or d < best) then
                local g = ground(cx + dx + 0.5, cz + dz + 0.5)
                if g and math.abs(g - y) < 12 then
                    for up = 0, 2 do
                        if land.name(cx + dx, g + up, cz + dz) == "log" and not land.thing(cx + dx, g + up, cz + dz) then
                            best, at = d, { cx + dx, g + up, cz + dz }
                            break
                        end
                    end
                end
            end
        end
    end
    if not at then
        return nil
    end
    local key = at[1] .. "," .. at[3]
    if trees[key] then
        return trees[key]
    end
    local top, n = at[2], 0
    while n < 14 and land.name(at[1], top, at[3]) == "log" do
        top += 1
        n += 1
    end
    local wide = 2
    for dy = 0, -3, -1 do
        for _, s in { { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } } do
            if land.name(at[1] + s[1], top + dy, at[3] + s[2]) == "leaves" and land.name(at[1] + s[1] * 2, top + dy, at[3] + s[2] * 2) ~= "leaves" then
                wide = 3
            end
        end
    end
    local node = { res = "wood", tree = true, x = at[1] + 0.5, y = at[2], z = at[3] + 0.5, top = top, wide = wide, amount = math.max(2, n) * EACH.wood, key = key }
    trees[key] = node
    return node
end

-- Take a tree away, leaves and all. Also used to build a save again.
function M.clear_tree(x, y, z, top, wide)
    local low = math.max(y + 2, top - 5)
    land.box({ x = x, y = y, z = z }, { x = x + 1, y = top + 1, z = z + 1 }, nil)
    land.box({ x = x - wide, y = low, z = z - wide }, { x = x + wide + 1, y = top + 4, z = z + wide + 1 }, nil)
    if M.cleared then -- (town.luau: a wall beside it stays whole)
        M.cleared(x - wide, z - wide, x + wide + 1, z + wide + 1)
    end
end

function M.forget_tree(node)
    trees[node.key] = nil
end

---------------------------------------------------------------- gathering

-- Take up to n from a node for player p. Returns how much came, and whether
-- it was the last of it (for a tree: it falls).
function M.take(p, node, n)
    if node.gone then
        return 0, false
    end
    if node.tree then
        local k = math.min(n, node.amount)
        node.amount -= k
        if node.amount <= 0 then
            node.gone = true
            M.forget_tree(node)
            M.clear_tree(math.floor(node.x), node.y, math.floor(node.z), node.top, node.wide)
            require("flair").effect("poof", { x = node.x, y = node.top, z = node.z })
            sound.at("break", { x = node.x, y = node.y + 1, z = node.z }, 0.3, "bark")
            return k, true
        end
        return k, false
    end
    -- blocks someone mined by hand are gone already
    while #node.cells > 0 do
        local c = node.cells[#node.cells]
        if land.name(c[1], c[2], c[3]) == BLOCK[node.res] then
            break
        end
        table.remove(node.cells)
        node.left = EACH[node.res]
    end
    local c = node.cells[#node.cells]
    if not c then
        node.gone = true
        return 0, true
    end
    local k = math.min(n, node.left)
    node.left -= k
    if node.left <= 0 then
        table.remove(node.cells)
        node.left = EACH[node.res]
        land.remove(p, c[1], c[2], c[3])
        game.effect(if node.res == "food" then "nature_hit" else "earth_hit", { x = c[1] + 0.5, y = c[2] + 0.5, z = c[3] + 0.5 })
        node.gone = #node.cells == 0
    end
    return k, node.gone == true
end

-- The node at a place on the ground (within 1.6 m), or nil.
function M.at(x, y, z)
    for _, node in M.list do
        if not node.gone and not node.own and math.abs(node.x - x) < 5 and math.abs(node.z - z) < 5 then
            for _, c in node.cells do
                if math.abs(c[1] + 0.5 - x) < 1.1 and math.abs(c[3] + 0.5 - z) < 1.1 and math.abs(c[2] + 0.5 - y) < 2 then
                    return node
                end
            end
        end
    end
    return nil
end

-- The nearest bush, boulder or gold. For trees see M.seek.
function M.nearest(res, x, z, far)
    local best, at = far * far, nil
    for _, node in M.list do
        if node.res == res and not node.gone then
            local d = (node.x - x) ^ 2 + (node.z - z) ^ 2
            if d < best then
                best, at = d, node
            end
        end
    end
    return at
end

-- Look for a tree outwards from a point, some looks at a time: keep `s` (start
-- with {}) between calls. Returns the tree; s.over when there is none.
function M.seek(s, x, y, z)
    for _ = 1, 24 do
        s.k = (s.k or 0) + 1
        if s.k > 620 then
            s.over = true
            return nil
        end
        local r, a = 1.7 * math.sqrt(s.k), s.k * 2.39996
        local hx, hz = x + math.cos(a) * r, z + math.sin(a) * r
        local hit = game.raycast({ x = hx, y = y + 24, z = hz }, { x = 0, y = -1, z = 0 }, 40)
        if hit and (string.find(hit.material, "leaf") or string.find(hit.material, "leaves")) then
            local node = M.tree(hx, hit.point.y - 4, hz)
            if node and not node.gone then
                return node
            end
        end
    end
    return nil
end

return M
