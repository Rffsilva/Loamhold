-- What the towns' buildings look like: the town center of each age, houses, what
-- every other building gains with its level, and what each age builds with.
-- world: none
--
-- town.luau has a plan for each building as it is at first. M.plan(kind, base,
-- level, age, tiers) turns that into what is drawn: its walls, posts, roofs and
-- floors in the materials of the town's age (STYLE), then what its level adds
-- (MORE). A plan is a list of boxes { x0, y0, z0, x1, y1, z1, material }, metres
-- from the building's corner, the front at +z. Things on the ground stay where
-- they are in every age and level, so that people can always walk there; what is
-- new goes on the roof, at the back or up in the air.

local M = {}

-- What each age builds with. floor: under the building; stone: walls that are stone from the start.
local STYLE = {
    { wall = "city_log", post = "lib_bark", trim = "lib_bark", roof = "straw", stone = "lib_stone", floor = "dirt", glass = "lib_black" },
    { wall = "planks", post = "lib_bark", trim = "lib_wood_dark", stone = "lib_stone", floor = "lib_stone", glass = "glass" }, -- (roofs in their own colours)
    { wall = "city_plaster", post = "city_beam", trim = "city_beam", roof = "city_redtile", stone = "city_cobble", floor = "city_cobble", glass = "glass" },
    { wall = "city_sandstone", post = "city_blocks", trim = "city_beam", roof = "city_slate", stone = "city_sandstone", floor = "city_blocks", glass = "city_pane" },
}
local ROOFS = { su_hood = true, lib_cloth_red = true, straw = true }
local FLOORS = { dirt = true, lib_stone = true, lib_stone_dark = true }
local PLAIN = { farm = true, dates = true, coffee = true, tea = true, firework_shop = true } -- gardens (and the red workshop): they keep what they are made of
local ROCKS = { quarry = true, goldmine = true, coalpit = true, ironmine = true }

---------------------------------------------------------------- pieces

-- A room s x s with corner posts and a way in on the side of +z.
function M.shell(s, h, wall, post, floor, door, inside)
    local m, l = s // 2, {}
    local function box(...)
        table.insert(l, { ... })
    end
    box(0, -1, 0, s, 0, s, floor)
    if s > 7 then
        box(1, -1, 1, s - 1, 0, s - 1, inside or "planks")
    end
    for _, c in { { 0, 0 }, { s - 1, 0 }, { 0, s - 1 }, { s - 1, s - 1 } } do
        box(c[1], 0, c[2], c[1] + 1, h, c[2] + 1, post)
    end
    local w = door // 2
    box(1, 0, 0, s - 1, h, 1, wall)
    box(0, 0, 1, 1, h, s - 1, wall)
    box(s - 1, 0, 1, s, h, s - 1, wall)
    box(1, 0, s - 1, m - w, h, s, wall)
    box(m + w + 1, 0, s - 1, s - 1, h, s, wall)
    if h > 3 then
        box(m - w, 3, s - 1, m + w + 1, h, s, wall)
    end
    return l, box
end

-- A roof with four sides, half a metre a step.
local function hipped(box, x0, z0, x1, z1, y, mat, trim, steps)
    for i = 0, steps - 1 do
        local d = i * 0.5
        box(x0 + d, y + d, z0 + d, x1 - d, y + d + 0.5, z1 - d, if i == 0 then trim else mat)
    end
end

-- A roof with two sides; the ridge goes along x. Its ends are filled with `wall`.
local function gable(box, x0, z0, x1, z1, y, mat, wall)
    local n = math.floor(z1 - z0)
    for i = 0, n - 1 do
        local d = i * 0.5
        if i > 0 then
            box(x0 + 0.5, y + d, z0 + d, x1 - 0.5, y + d + 0.5, z1 - d, wall)
        end
        box(x0, y + d, z0 + d, x1, y + d + 0.5, z0 + d + 0.75, mat)
        box(x0, y + d, z1 - d - 0.75, x1, y + d + 0.5, z1 - d, mat)
    end
    return y + n * 0.5
end

-- One more storey: a solid box with posts, beams and windows, and a roof on it.
-- Returns how high it is.
local function storey(box, S, x0, z0, x1, z1, y, h, roof, open)
    box(x0, y, z0, x1, y + h, z1, S.wall)
    for _, x in { x0 - 0.125, x1 - 0.375 } do
        for _, z in { z0 - 0.125, z1 - 0.375 } do
            box(x, y, z, x + 0.5, y + h, z + 0.5, S.post)
        end
    end
    box(x0 - 0.125, y, z0 - 0.125, x1 + 0.125, y + 0.25, z1 + 0.125, S.trim)
    local n = math.max(1, math.floor((x1 - x0) / 2))
    for i = 1, n do
        local x = x0 + (x1 - x0) * (i - 0.5) / n
        x = math.floor(x * 8 + 0.5) / 8
        box(x - 0.5, y + 0.625, z1, x + 0.5, y + h - 0.375, z1 + 0.0625, S.trim)
        box(x - 0.375, y + 0.75, z1 + 0.0625, x + 0.375, y + h - 0.5, z1 + 0.125, S.glass)
        box(x - 0.5, y + 0.625, z0 - 0.0625, x + 0.5, y + h - 0.375, z0, S.trim)
        box(x - 0.375, y + 0.75, z0 - 0.125, x + 0.375, y + h - 0.5, z0 - 0.0625, S.glass)
    end
    if open then
        return y + h
    end
    return gable(box, x0 - 0.5, z0 - 0.5, x1 + 0.5, z1 + 0.5, y + h, roof, S.wall)
end

-- Four posts, a floor and a small roof: to look out from.
local function lookout(box, S, x, z, w, y, h, roof)
    for _, c in { { x, z }, { x + w - 0.375, z }, { x, z + w - 0.375 }, { x + w - 0.375, z + w - 0.375 } } do
        box(c[1], y, c[2], c[1] + 0.375, y + h, c[2] + 0.375, S.post)
    end
    box(x - 0.25, y + h - 2, z - 0.25, x + w + 0.25, y + h - 1.75, z + w + 0.25, S.trim)
    box(x - 0.125, y + h - 1.75, z - 0.125, x + w + 0.125, y + h - 1.125, z, S.wall)
    box(x - 0.125, y + h - 1.75, z + w, x + w + 0.125, y + h - 1.125, z + w + 0.125, S.wall)
    hipped(box, x - 0.5, z - 0.5, x + w + 0.5, z + w + 0.5, y + h, roof, S.trim, math.floor(w + 1))
    return y + h + math.floor(w + 1) * 0.5
end

local function banner(box, x, z, y, h, cloth, tip)
    box(x, y, z, x + 0.25, y + h, z + 0.25, "lib_wood_dark")
    box(x + 0.25, y + h - 1.625, z + 0.0625, x + 1.25, y + h - 0.125, z + 0.1875, cloth)
    box(x - 0.125, y + h, z - 0.125, x + 0.375, y + h + 0.375, z + 0.375, tip)
end

local function chimney(box, x, z, y0, y1, mat)
    box(x, y0, z, x + 1, y1, z + 1, mat)
    box(x - 0.125, y1, z - 0.125, x + 1.125, y1 + 0.25, z + 1.125, "lib_stone_dark")
end

-- A wheel to wind things up from below, seen from the front.
local function wheel(box, x, y, z, r)
    box(x - r, y - 0.125, z, x + r, y + 0.125, z + 0.25, "lib_black")
    box(x - 0.125, y - r, z, x + 0.125, y + r, z + 0.25, "lib_black")
    for _, q in { { -r, -r * 0.6, 0.25, r * 1.2 }, { r - 0.25, -r * 0.6, 0.25, r * 1.2 }, { -r * 0.6, -r, r * 1.2, 0.25 }, { -r * 0.6, r - 0.25, r * 1.2, 0.25 } } do
        box(x + q[1], y + q[2], z, x + q[1] + q[3], y + q[2] + q[4], z + 0.25, "lib_stone_dark")
    end
end

-- A frame over a pit: four legs that lean in, and the wheel.
local function headframe(box, S, y, h, r)
    for i = 0, 3 do
        local d, k = i * 0.375, h / 4
        for _, x in { 1.75 + d, 4.875 - d } do
            for _, z in { 0.25 + d * 0.5, 2.25 - d * 0.5 } do
                box(x, y + i * k, z, x + 0.375, y + (i + 1) * k, z + 0.375, S.post)
            end
        end
        box(1.75 + d, y + (i + 1) * k - 0.25, 0.25, 5.25 - d, y + (i + 1) * k, 2.625, S.trim)
    end
    wheel(box, 3.5, y + h + r - 0.25, 1.375, r)
end

---------------------------------------------------------------- the town center, one for each age

local function table_lamp(box, y)
    box(5.375, 3.75, 5.375, 5.625, y, 5.625, "lib_wood_dark")
    box(5, 3, 5, 6, 3.75, 6, "lantern_light")
end
local CENTER = {
    -- a hall of logs under thatch
    function()
        local l, box = M.shell(11, 3, "city_log", "lib_bark", "dirt", 3, "dirt")
        for _, x in { 0.25, 10.25 } do -- crossed poles at both ends
            box(x, 3, 5, x + 0.5, 9, 6, "lib_bark")
        end
        hipped(box, -1, -1, 12, 12, 3, "straw", "lib_bark", 5)
        gable(box, 0.5, 1.5, 10.5, 9.5, 5.5, "straw", "city_log")
        table_lamp(box, 5)
        for _, x in { 2.5, 8 } do -- by the door: skins on poles and torches
            box(x, 0, 11, x + 0.5, 3, 11.5, "lib_bark")
            box(x + 0.0625, 3, 11.0625, x + 0.4375, 3.5, 11.4375, "lantern_light")
        end
        box(3.5, 2.875, 11, 7.5, 3.375, 11.25, "su_leather")
        return l
    end,
    -- planks and a blue roof
    function()
        local l, box = M.shell(11, 5, "planks", "lib_bark", "lib_stone", 3)
        for _, w in { { 3, 0 }, { 7, 0 } } do
            box(w[1], 2, 0, w[1] + 1, 4, 1, "glass")
            box(0, 2, w[1], 1, 4, w[1] + 1, "glass")
            box(10, 2, w[1], 11, 4, w[1] + 1, "glass")
        end
        table_lamp(box, 5)
        hipped(box, -1, -1, 12, 12, 5, "su_blue", "lib_wood_dark", 11)
        box(5, 10, 5, 6, 11.5, 6, "lib_wood_dark")
        box(3.5, 3.25, 11, 7.5, 3.75, 12, "lib_wood_dark") -- a porch
        for _, x in { 3.5, 7 } do
            box(x, 0, 11.5, x + 0.5, 3.25, 12, "lib_bark")
        end
        return l
    end,
    -- stone below, plaster and beams above, red tiles, a tower with a clock
    function()
        local l, box = M.shell(11, 5, "city_cobble", "city_blocks", "city_cobble", 3)
        for _, w in { { 3, 0 }, { 7, 0 } } do
            box(w[1], 1.5, 0, w[1] + 1, 3.5, 1, "glass")
            box(0, 1.5, w[1], 1, 3.5, w[1] + 1, "glass")
            box(10, 1.5, w[1], 11, 3.5, w[1] + 1, "glass")
        end
        table_lamp(box, 5)
        box(-0.5, 5, -0.5, 11.5, 5.5, 11.5, "city_beam")
        box(-0.25, 5.5, -0.25, 11.25, 8.5, 11.25, "city_plaster")
        for k = 0, 4 do -- beams on all four sides, a window between each two
            local a = -0.375 + k * 2.75
            for _, q in { { a, -0.375, 0.5, 0.25 }, { a, 11.125, 0.5, 0.25 }, { -0.375, a, 0.25, 0.5 }, { 11.125, a, 0.25, 0.5 } } do
                box(q[1], 5.5, q[2], q[1] + q[3], 8.5, q[2] + q[4], "city_beam")
            end
            if k < 4 then
                local w = a + 1.125
                for _, q in { { w, -0.3125, 1, 0.125 }, { w, 11.1875, 1, 0.125 }, { -0.3125, w, 0.125, 1 }, { 11.1875, w, 0.125, 1 } } do
                    box(q[1], 6.25, q[2], q[1] + q[3], 7.75, q[2] + q[4], "glass")
                end
            end
        end
        hipped(box, -1, -1, 12, 12, 8.5, "city_redtile", "city_beam", 8)
        chimney(box, 1.5, 3, 9, 13.5, "city_brick")
        box(3.75, 9, 3.75, 7.25, 17, 7.25, "city_plaster") -- the tower
        for _, c in { { 3.625, 3.625 }, { 6.875, 3.625 }, { 3.625, 6.875 }, { 6.875, 6.875 } } do
            box(c[1], 9, c[2], c[1] + 0.5, 17, c[2] + 0.5, "city_beam")
        end
        for _, z in { 3.625, 7.25 } do -- the clock, front and back
            box(4.5, 14, z, 6.5, 16, z + 0.125, "lib_white")
            local h = if z > 5 then z + 0.125 else z - 0.0625
            box(5.4375, 15, h, 5.5625, 15.875, h + 0.0625, "lib_black")
            box(5.4375, 14.9375, h, 6.125, 15.0625, h + 0.0625, "lib_black")
        end
        hipped(box, 3, 3, 8, 8, 17, "su_blue", "city_beam", 5)
        box(5, 19.5, 5, 6, 21, 6, "su_blue")
        box(5.25, 21, 5.25, 5.75, 22, 5.75, "lib_gold")
        return l
    end,
    -- a keep of pale stone with four corner towers, blue caps and gold
    function()
        local l, box = M.shell(11, 9, "city_sandstone", "city_blocks", "city_blocks", 3, "city_sandstone")
        box(1, 5, 1, 10, 9, 10, "city_sandstone")
        table_lamp(box, 5)
        for _, a in { 2.5, 7.5 } do -- tall windows
            for _, q in { { a, -0.0625, 1, 0.125 }, { -0.0625, a, 0.125, 1 }, { 10.9375, a, 0.125, 1 } } do
                box(q[1], 2, q[2], q[1] + q[3], 7.5, q[2] + q[4], "city_pane")
            end
        end
        for _, z in { -0.25, 11 } do
            box(0, 8.5, z, 11, 9, z + 0.25, "lib_gold")
        end
        for _, x in { -0.25, 11 } do
            box(x, 8.5, 0, x + 0.25, 9, 11, "lib_gold")
        end
        for k = 2, 8, 2 do
            for _, q in { { k, 0 }, { k, 10 }, { 0, k }, { 10, k } } do
                box(q[1], 9, q[2], q[1] + 1, 10, q[2] + 1, "city_blocks")
            end
        end
        for _, x in { -0.75, 9.25 } do -- the corner towers
            for _, z in { -0.75, 9.25 } do
                box(x, 0, z, x + 2.5, 13, z + 2.5, "city_sandstone")
                box(x - 0.25, 11.5, z - 0.25, x + 2.75, 12, z + 2.75, "lib_gold")
                box(x + 0.875, 9.5, z - 0.0625, x + 1.625, 11, z + 2.5625, "lantern_light")
                hipped(box, x - 0.5, z - 0.5, x + 3, z + 3, 13, "su_blue", "city_beam", 4)
                box(x + 0.75, 15, z + 0.75, x + 1.75, 16.5, z + 1.75, "su_blue")
                box(x + 1, 16.5, z + 1, x + 1.5, 17.5, z + 1.5, "lib_gold")
            end
        end
        box(2.5, 9, 2.5, 8.5, 15, 8.5, "city_sandstone") -- the keep in the middle
        for _, z in { 2.4375, 8.5 } do
            for _, x in { 3.25, 5, 6.75 } do
                box(x, 10.5, z, x + 1, 13.5, z + 0.0625, "city_pane")
            end
        end
        box(2.25, 14.5, 2.25, 8.75, 15, 8.75, "lib_gold")
        hipped(box, 2, 2, 9, 9, 15, "su_blue", "city_beam", 6)
        box(4.5, 18, 4.5, 6.5, 20.5, 6.5, "city_sandstone")
        box(4.25, 18.75, 4.75, 6.75, 20, 6.25, "lantern_light")
        hipped(box, 4, 4, 7, 7, 20.5, "su_blue", "lib_gold", 3)
        box(5.25, 22, 5.25, 5.75, 24, 5.75, "lib_gold")
        for _, x in { 2.25, 7.25 } do -- long banners by the gate
            box(x, 3, 11.0625, x + 1.5, 8.25, 11.1875, "su_blue")
            box(x + 0.5, 5.5, 11.1875, x + 1, 6.5, 11.25, "lib_gold")
        end
        return l
    end,
}

---------------------------------------------------------------- houses

local function house(level, age)
    local S = STYLE[age]
    local roof = S.roof or "lib_cloth_red"
    local l, box = M.shell(5, 3, if age > 2 then S.stone else S.wall, S.post, S.floor, 1)
    box(-0.0625, 1, 2, 0.5, 2, 3, S.glass)
    box(4.5, 1, 2, 5.0625, 2, 3, S.glass)
    local out, y = if age > 2 then 0.25 else 0, 3
    for k = 2, level do -- a storey for each level, from the third age a little wider than the one below
        box(-out, y, -out, 5 + out, y + 3, 5 + out, S.wall)
        for _, c in { { -out, -out }, { 4.5 + out, -out }, { -out, 4.5 + out }, { 4.5 + out, 4.5 + out }, { 2.25, 4.625 + out } } do
            box(c[1] - 0.0625, y, c[2] - 0.0625, c[1] + 0.5625, y + 3, c[2] + 0.5625, S.post)
        end
        box(-out - 0.125, y, -out - 0.125, 5.125 + out, y + 0.375, 5.125 + out, S.trim)
        for _, x in { 0.75, 3.25 } do
            box(x, y + 1, 5 + out, x + 1, y + 2.25, 5.0625 + out, S.glass)
            box(x - 0.125, y + 0.75, 5 + out, x + 1.125, y + 1, 5.375 + out, S.trim)
            if age > 2 then
                box(x, y + 1, 5.0625 + out, x + 1, y + 1.25, 5.3125 + out, if (k + x) % 2 < 1 then "lib_flower_yellow" else "lib_red")
            end
            box(x, y + 1, -0.0625 - out, x + 1, y + 2.25, -out, S.glass)
        end
        for _, x in { -0.0625 - out, 5 + out } do
            box(x, y + 1, 2, x + 0.0625, y + 2.25, 3, S.glass)
        end
        y += 3
    end
    local top
    if age == 1 then
        hipped(box, -0.75, -0.75, 5.75, 5.75, y, roof, S.trim, 6)
        top = y + 3
    else
        top = gable(box, -0.75, -0.75, 5.75, 5.75, y, roof, S.wall)
        chimney(box, 0.75, 1, y, top + 0.75, if age > 2 then "city_brick" else "lib_stone")
    end
    if level == 3 then -- a window in the roof
        box(1.75, y + 0.5, 3.5, 3.25, y + 2, 5.25, S.wall)
        box(2.125, y + 0.75, 5.25, 2.875, y + 1.75, 5.3125, S.glass)
        box(1.5, y + 2, 3.25, 3.5, y + 2.25, 5.5, roof)
        box(2, y + 2.25, 3, 3, y + 2.5, 5.5, roof)
    end
    if age == 4 then
        box(-0.75, top, 2.25, 5.75, top + 0.1875, 2.75, "lib_gold")
    end
    return l
end

---------------------------------------------------------------- what a level adds to the others

-- { box, S (the age's materials), roof (its roof's), level, base (the boxes so far) }
local MORE = {
    store = function(box, S, roof, level)
        local y = 3.5
        for k = 2, level do
            storey(box, S, 0.25, 0.25, 4.75, 4.75, y, 2.25, roof, true)
            y += 2.25
        end
        local top = gable(box, -0.5, -0.5, 5.5, 5.5, y, roof, S.wall)
        box(2.25, top - 1.5, 5, 2.75, top - 1.25, 6.25, S.trim) -- a hoist with a crate on its rope
        box(2.4375, 3.25, 6, 2.5, top - 1.5, 6.0625, "straw")
        box(2, 2.375, 5.625, 3, 3.25, 6.5, "planks")
        if level == 3 then
            lookout(box, S, 1.5, 1.5, 2, top - 1, 3, roof)
        end
    end,
    farm = function(box, S, _, level)
        box(0, 0.625, 0.125, 7, 0.8125, 0.25, "lib_wood_dark") -- a fence on three sides
        for _, x in { 0.125, 6.75 } do
            box(x, 0.625, 0.125, x + 0.125, 0.8125, 7, "lib_wood_dark")
        end
        box(3.4375, 0, 3.4375, 3.5625, 2.5, 3.5625, "lib_wood_dark") -- a scarecrow
        box(2.5, 1.75, 3.4375, 4.5, 1.875, 3.5625, "lib_wood_dark")
        box(3.125, 1.125, 3.25, 3.875, 2, 3.75, "su_blue")
        box(3.25, 2, 3.25, 3.75, 2.5, 3.75, "straw")
        box(3, 2.5, 3, 4, 2.625, 4, "lib_wood_dark")
        if level == 3 then
            box(0, 0, 0, 2.25, 4, 2.25, S.wall) -- a silo
            box(-0.125, 1.25, -0.125, 2.375, 1.5, 2.375, S.trim)
            box(-0.125, 2.75, -0.125, 2.375, 3, 2.375, S.trim)
            hipped(box, -0.25, -0.25, 2.5, 2.5, 4, "lib_cloth_red", S.trim, 3)
            box(5.625, 0, 0.625, 5.875, 5, 0.875, S.post) -- a windpump
            box(5, 4.75, 0.875, 6.5, 5, 1, "lib_white")
            box(5.625, 4.125, 0.875, 5.875, 5.625, 1, "lib_white")
        end
    end,
    camp = function(box, S, roof, level)
        for k = 0, 4 do -- trunks drying on the roof
            box(0.75 + k * 1.125, 3.5, 0.5, 1.75 + k * 1.125, 4.375, 3.25, "lib_bark")
            box(0.875 + k * 1.125, 3.625, 3.25, 1.625 + k * 1.125, 4.25, 3.3125, "planks")
        end
        for k = 0, 3 do
            box(1.3125 + k * 1.125, 4.375, 0.5, 2.3125 + k * 1.125, 5.25, 3.25, "lib_bark")
            box(1.4375 + k * 1.125, 4.5, 3.25, 2.1875 + k * 1.125, 5.125, 3.3125, "planks")
        end
        if level == 3 then
            lookout(box, S, 0.25, 0.5, 2.25, 3.5, 5, roof)
            box(5.5, 3.5, 1.5, 6, 8, 2, S.post) -- a crane that lifts them
            box(5.5, 7.5, 1.5, 6, 8, 6, S.trim)
            box(5.6875, 4, 5.4375, 5.75, 7.5, 5.5, "straw")
            box(4.25, 3.25, 5, 7.25, 4, 5.75, "lib_bark")
        end
    end,
    quarry = function(box, S, _, level)
        for _, x in { 0.25, 3 } do -- scaffolding against the rock
            box(x, 2, 1.25, x + 0.25, 5.5, 1.5, S.post)
        end
        box(0, 3.75, 0, 3.5, 4, 1.75, S.trim)
        box(0, 5.25, 0, 3.5, 5.5, 1.75, S.trim)
        box(0.5, 4, 0.25, 1.5, 4.875, 1.25, "lib_stone")
        box(5.25, 4.5, 3.25, 6.25, 5, 4.25, S.trim)
        if level == 3 then
            box(5.375, 0, 3.375, 6.125, 8, 4.125, S.post) -- a great crane with its wheel
            box(0.5, 7.5, 3.5, 7, 8, 4, S.trim)
            box(0.9375, 5.5, 3.6875, 1, 7.5, 3.75, "straw")
            box(0.25, 4.5, 3.125, 1.75, 5.5, 4.375, "lib_stone")
            wheel(box, 5.75, 6, 4.125, 1.25)
            box(0.5, 5.5, 0.25, 2.75, 6.5, 1.5, "lib_stone_dark")
        end
    end,
    goldmine = function(box, S, _, level)
        if level == 2 then
            headframe(box, S, 3.25, 3, 0.75)
        else
            headframe(box, S, 3.25, 5, 1.25)
            storey(box, S, 0.25, 0.25, 1.75, 1.75, 2, 2, S.roof or "su_hood")
            box(5, 2, 0.25, 6.75, 3.75, 1.75, "lib_wood_dark")
            box(5.125, 3.75, 0.375, 6.625, 4.25, 1.625, "gold_ore")
        end
    end,
    ironmine = function(box, S, _, level)
        if level == 2 then
            headframe(box, S, 4.5, 3, 0.75)
        else
            headframe(box, S, 4.5, 5, 1.25)
            box(5.375, 3, 0.375, 6.75, 7.5, 1.75, "brick") -- a furnace beside it, never cold
            box(5.25, 7.5, 0.25, 6.875, 8, 1.875, "lib_stone_dark")
            box(5.6875, 3.25, 1.75, 6.4375, 4.25, 1.8125, "lib_flame")
        end
    end,
    coalpit = function(box, S, _, level)
        if level == 2 then
            headframe(box, S, 3, 3, 0.75)
        else
            headframe(box, S, 3, 5, 1.25)
            box(5.375, 2, 0.375, 6.625, 8, 1.625, "brick") -- the pumping engine's stack
            box(5.25, 8, 0.25, 6.75, 8.375, 1.75, "lib_stone_dark")
            storey(box, S, 0.25, 0.25, 1.75, 1.75, 2, 2, S.roof or "su_hood")
        end
    end,
    barracks = function(box, S, _, level)
        local corners = if level == 2 then { { 0, 7 }, { 7, 7 } } else { { 0, 0 }, { 7, 0 }, { 0, 7 }, { 7, 7 } }
        for _, c in corners do
            local x, z = c[1], c[2]
            box(x - 0.25, 4.5, z - 0.25, x + 2.25, 7.5, z + 2.25, S.stone)
            box(x + 0.75, 5.5, z - 0.3125, x + 1.25, 6.5, z + 2.3125, "lib_black")
            if level == 2 then
                box(x - 0.5, 7.5, z - 0.5, x + 2.5, 8, z + 2.5, "lib_wood_dark")
            else
                hipped(box, x - 0.5, z - 0.5, x + 2.5, z + 2.5, 7.5, "su_tab", "lib_wood_dark", 3)
                box(x + 0.75, 9, z + 0.75, x + 1.25, 10, z + 1.25, "lib_gold")
            end
        end
        if level == 3 then
            box(3, 5, 3, 6, 8.5, 6, S.stone)
            box(2.75, 8.5, 2.75, 6.25, 9, 6.25, "lib_wood_dark")
            banner(box, 4.375, 4.375, 9, 4, "su_tab", "lib_gold")
        else
            banner(box, 4.375, 4.375, 5, 4, "su_tab", "lib_stone")
        end
    end,
    stable = function(box, S, roof, level)
        storey(box, S, 2.5, 1, 6.5, 4.5, 5, 1.75, roof)
        box(3.875, 5.25, 4.5, 5.125, 6.5, 4.625, "lib_wood_dark")
        box(4, 5.375, 4.625, 5, 6, 4.75, "straw")
        if level == 3 then
            local top = lookout(box, S, 0.25, 1.5, 1.75, 5, 4, roof)
            box(1, top, 2.25, 1.125, top + 1, 2.375, "lib_black") -- a horse on the wind vane
            box(0.5, top + 1, 2.25, 1.625, top + 1.375, 2.375, "lib_gold")
            box(1.5, top + 1.25, 2.25, 1.75, top + 1.875, 2.375, "lib_gold")
            banner(box, 7.75, 2.5, 5, 4.5, "su_tab", "lib_gold")
        end
    end,
    range = function(box, S, roof, level)
        lookout(box, S, 0.5, 1, 2.5, 4.5, 3.25, roof)
        if level == 3 then
            lookout(box, S, 6, 1, 2.5, 4.5, 3.25, roof)
            box(3, 6, 1.75, 6, 6.25, 3, S.trim) -- a bridge between them
            box(3, 6.75, 2.875, 6, 7, 3, S.trim)
        end
        banner(box, 4.375, 2.5, 5, 4, "crop_green", if level == 3 then "lib_gold" else "lib_stone")
    end,
    kitchen = function(box, S, roof, level)
        storey(box, S, 2.75, 0.5, 6.5, 3.5, 3.75, 2, roof)
        chimney(box, 1.25, 0.75, 5, 6.5, "brick")
        if level == 3 then
            box(0.5, 3.75, 2, 2.25, 4, 3.75, S.trim) -- a great jar of jam on the roof
            box(0.625, 4, 2.125, 2.125, 5.75, 3.625, "lib_red")
            box(0.5, 5.75, 2, 2.25, 6.125, 3.75, "lib_white")
            banner(box, 4.5, 1.875, 7.5, 2.5, "lib_red", "lib_gold")
        end
    end,
    coffee = function(box, S, roof, level)
        for _, c in { { 0.25, 4.75 }, { 3.5, 4.75 }, { 0.25, 6.5 }, { 3.5, 6.5 } } do -- a roof over the racks
            box(c[1], 0, c[2], c[1] + 0.25, 2.75, c[2] + 0.25, S.post)
        end
        gable(box, 0, 4.5, 4, 7, 2.75, roof, S.wall)
        if level == 3 then
            for _, c in { { 4.25, 4.75 }, { 6.5, 4.75 }, { 4.25, 6.5 }, { 6.5, 6.5 } } do
                box(c[1], 0, c[2], c[1] + 0.25, 3, c[2] + 0.25, S.post)
            end
            storey(box, S, 4.25, 4.75, 6.75, 6.75, 3, 1.75, roof)
            box(-0.125, 0, -0.125, 7.125, 0.5, 0.125, S.trim)
        end
    end,
    tea = function(box, S, roof, level)
        local top = lookout(box, S, 0.25, 0.25, 2, 3, 3.5, roof)
        if level == 3 then
            hipped(box, 0, 0, 2.5, 2.5, top - 0.25, roof, "lib_gold", 3) -- a second roof, like a pagoda
            lookout(box, S, 4.75, 0.25, 2, 3, 3, roof)
            box(2.5, 5, 0.75, 4.75, 5.25, 1.75, S.trim)
        end
        for _, x in { 0.25, 6.375 } do
            box(x, 1.75, 3.25, x + 0.375, 2.5, 3.625, "lantern_light")
        end
    end,
    dates = function(box, S, _, level)
        for _, c in { { 3.5, 3.5 }, { 6.25, 3.5 }, { 3.5, 6.25 }, { 6.25, 6.25 } } do -- shade over the water
            box(c[1], 0.375, c[2], c[1] + 0.25, 3, c[2] + 0.25, S.post)
        end
        for k = 0, 5 do
            box(3.25 + k * 0.5625, 3, 3.25, 3.25 + (k + 1) * 0.5625, 3.125, 6.75, if k % 2 == 0 then "city_awning" else "lib_white")
        end
        if level == 3 then
            box(4, 3.125, 4, 6, 4.75, 6, "city_sandstone")
            hipped(box, 3.75, 3.75, 6.25, 6.25, 4.75, "city_gold", "city_sandstone", 4)
            box(4.875, 6.75, 4.875, 5.125, 7.75, 5.125, "lib_gold")
        end
    end,
    smokehouse = function(box, S, roof, level)
        storey(box, S, 0.75, 0.25, 4.75, 3.25, 4.5, 1.75, roof)
        box(5.5, 1, 0.5, 6.75, 2, 3, "lib_bark")
        if level == 3 then
            chimney(box, 5.25, 0.75, 0, 8.5, "lib_stone")
            chimney(box, 5.25, 2.25, 0, 7, "lib_stone")
            box(0.25, 2.25, 6, 6.75, 2.5, 6.25, "lib_wood_dark")
            for x = 0.75, 5.75, 1 do
                box(x, 1.125, 6.0625, x + 0.5, 2.125, 6.1875, "lib_stone")
            end
        end
    end,
    firework_shop = function(box, S, _, level)
        box(1.75, 4.375, 1, 5.25, 6, 3, "city_plaster")
        for _, x in { 1.625, 4.875 } do
            box(x, 4.375, 2.75, x + 0.5, 6, 3.125, "red_lacquer")
        end
        box(1, 6, 0.25, 6, 6.375, 3.75, "jade_tile")
        box(2, 6.375, 1, 5, 6.875, 3, "jade_tile")
        if level == 3 then
            box(3.25, 6.875, 1.75, 3.75, 8.5, 2.25, "lib_gold")
            for _, x in { 0.5, 6 } do
                box(x, 0, 6, x + 0.375, 3.5, 6.375, "red_lacquer")
                box(x - 0.125, 3.5, 5.875, x + 0.5, 4.25, 6.5, "paper_lamp")
            end
        end
    end,
    mill = function(box, S, roof, level)
        -- a ring to walk on, and a store beside the tower
        box(0.5, 4, 0, 6.5, 4.25, 5.25, S.trim)
        box(0.5, 4.75, 0, 0.625, 4.875, 5.25, S.trim)
        box(6.375, 4.75, 0, 6.5, 4.875, 5.25, S.trim)
        box(3, 8.25, 2.25, 4, 9, 3.25, "lib_wood_dark")
        if level == 3 then
            box(2.25, 8.25, 1.5, 4.75, 9.25, 4, "lib_gold")
            box(3, 9.25, 2.25, 4, 10, 3.25, "lib_gold")
            box(3.375, 10, 2.625, 3.625, 11.25, 2.875, "lib_gold")
            for _, x in { 1.25, 5 } do
                box(x, 4.25, 0.5, x + 0.75, 5, 1.25, "straw")
            end
            for _, q in { { 1.25, 7 }, { 5.25, 7 }, { 1.25, 2.5 }, { 5.25, 2.5 } } do -- four sails more
                box(q[1], q[2] - 0.5, 5.3125, q[1] + 0.75, q[2] + 0.5, 5.4375, "lib_cloth_red")
            end
        end
    end,
    sawmill = function(box, S, roof, level)
        storey(box, S, 1, 0.5, 6, 3.75, 4, 1.75, roof)
        if level == 3 then
            wheel(box, 3.5, 2, -0.375, 2) -- driven by a great wheel behind it
            chimney(box, 6, 0.25, 3.5, 9, "brick")
            box(0.25, 4, 0.5, 0.75, 6.5, 1, S.post)
            box(0.25, 6.5, 0.5, 0.75, 7, 4.75, S.trim)
            box(-0.75, 4.25, 4.25, 1.75, 5, 5, "lib_bark")
        end
    end,
    bakery = function(box, S, roof, level)
        storey(box, S, 3.25, 0.5, 6.5, 3.75, 3.75, 2, roof)
        chimney(box, 1.625, 0.875, 5.5, 7.5, "brick")
        if level == 3 then
            box(0.25, 3.25, 2, 2.75, 5, 3.75, "brick") -- a second oven upstairs
            box(0.875, 3.75, 3.75, 2.125, 4.5, 3.8125, "lantern_light")
            box(4.125, 7.75, 1.625, 5.625, 8, 2.75, S.trim) -- a golden loaf
            box(4, 8, 1.75, 5.75, 8.75, 2.625, "lib_gold")
        end
    end,
    smithy = function(box, S, roof, level)
        storey(box, S, 3.5, 0.5, 6.5, 3.75, 3.75, 2, roof)
        chimney(box, 1.5, 0.625, 5.5, 8, "brick")
        if level == 3 then
            chimney(box, 0.375, 0.625, 3.5, 7, "brick")
            box(4.75, 7.625, 1.75, 5.25, 8.5, 2.5, "lib_stone_dark") -- an anvil up there
            box(4, 8.5, 1.75, 6.125, 9.125, 2.5, "lib_black")
        end
    end,
}

---------------------------------------------------------------- together

-- Lamps in front from the third age on, gold on them in the fourth.
local function lamps(box, s, age)
    for _, x in { -0.25, s } do
        box(x, 0, s, x + 0.25, 2.25, s + 0.25, if age == 4 then "city_blocks" else "city_beam")
        box(x - 0.125, 2.25, s - 0.125, x + 0.375, 2.75, s + 0.375, "lantern_light")
        box(x - 0.1875, 2.75, s - 0.1875, x + 0.4375, 2.875, s + 0.4375, if age == 4 then "lib_gold" else "city_beam")
    end
end

function M.plan(kind, base, level, age, size)
    if kind == "center" then
        local l = CENTER[age]()
        for _, q in l do -- (drawn tall, then lowered: from above it must not hide what is behind it)
            for _, i in { 2, 5 } do
                if age == 3 and q[i] >= 14 then
                    q[i] -= 1.5
                elseif age == 4 and q[i] > 5 then
                    q[i] = 5 + math.floor((q[i] - 5) * 0.62 * 8 + 0.5) / 8
                end
            end
        end
        return l
    elseif kind == "house" then
        return house(level, age)
    end
    local S, l, roof = STYLE[age], base, nil
    local function box(...)
        table.insert(l, { ... })
    end
    if not PLAIN[kind] then
        for _, q in l do
            local mat, high = q[7], q[5] > 2.2
            if q[2] < 0 then
                q[7] = if FLOORS[mat] and not ROCKS[kind] then S.floor else mat
            elseif high and ROOFS[mat] and q[2] >= 2.5 and kind ~= "market" then
                roof = roof or mat
                q[7] = S.roof or mat
            elseif high and (mat == "planks" or (mat == "lib_white" and (kind == "bakery" or (kind == "mill" and q[3] < 5)))) then
                q[7] = if mat == "lib_white" and age < 3 then mat else S.wall
            elseif high and mat == "lib_bark" then
                q[7] = S.post
            elseif high and mat == "lib_wood_dark" then
                q[7] = S.trim
            elseif high and mat == "lib_stone" and not ROCKS[kind] then
                q[7] = S.stone
            end
        end
    end
    if level > 1 and MORE[kind] then
        MORE[kind](box, S, S.roof or roof or "su_hood", level)
    end
    if age > 2 and size >= 7 then
        lamps(box, size, age)
    end
    return l
end

return M
