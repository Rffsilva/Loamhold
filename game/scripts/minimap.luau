-- The mini map at the top right: the land around a player, as far as their own map knows it, and
-- where the others in this world are. Who is too far for it is an arrow at its edge; the lines under
-- it say how far and which way. North is up, one unit on the screen is one metre.
-- world: none
--
-- Nothing is kept but what is painted now: one number a cell, for each player in the world.

local kit = require("kit/core")
local M = {}

local CELL, ACROSS = 8, 27 -- metres (and units) a cell, cells along a side: 108 m each way
local HALF = CELL * ACROSS / 2
local EDGE = HALF - 15 -- how far from the middle a mark can be
local LINES = 4 -- friends named under the map; the map itself shows all
local PAPER = "#2B2019"
local COLORS = { "#5CD0FF", "#FF9F4A", "#FF86C8", "#A6E36A", "#FFE066", "#C7A0FF", "#FF7A6B", "#5FE0C0" }

local host = {}
-- shows(p): is the mini map up?; color(p): a function (x, z) for the colour of a square of 16 m, and a number
-- that changes when p learns of new land; inside(p): in the world?; places(), home(p), fallen(p): as in map.luau
function M.setup(h)
    host = h
end

-- A friend has the same colour for everyone, as long as the game runs.
local given, count = {}, 0
function M.color(name)
    if not given[name] then
        given[name] = COLORS[count % #COLORS + 1]
        count += 1
    end
    return given[name]
end

local ARROWS = { [0] = "arrow-right", "arrow-down-right", "arrow-down", "arrow-down-left", "arrow-left", "arrow-up-left", "arrow-up", "arrow-up-right" }
local WAYS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

-- degrees: 0 is east, 90 is south
function M.arrow(degrees)
    return ARROWS[math.floor(degrees / 45 + 0.5) % 8]
end

-- "340 m NE"
function M.way(dx, dz)
    local d = math.sqrt(dx * dx + dz * dz)
    return (if d < 1000 then math.floor(d) .. " m " else string.format("%.1f km ", d / 1000)) .. WAYS[math.floor(math.deg(math.atan2(dx, -dz)) / 45 + 0.5) % 8 + 1]
end

-- The others in the world, the nearest first: { name, c, x, z, d, dy }.
function M.friends(p, pos)
    local list = {}
    for _, q in kit.players() do
        local e = q.id ~= p and host.inside(q.id) and game.entity(q.id)
        if e then
            local dx, dz = e.pos.x - pos.x, e.pos.z - pos.z
            local name = kit.name(q.id)
            table.insert(list, { name = name, c = M.color(name), x = e.pos.x, z = e.pos.z, d = math.sqrt(dx * dx + dz * dz), dy = e.pos.y - pos.y })
        end
    end
    table.sort(list, function(a, b)
        return if a.d ~= b.d then a.d < b.d else a.name < b.name
    end)
    return list
end

local view = {} -- player -> { cells, x, z, seen, near, marks, said (what its lines say) }

-- Only the cells that changed are painted.
local function draw_land(p, v, cx, cz, color)
    local dots, n = {}, 0
    for k = 0, ACROSS - 1 do
        local z = (cz + k) // 2
        local last, c = nil, PAPER
        for i = 0, ACROSS - 1 do
            local x = (cx + i) // 2
            if x ~= last then
                last, c = x, color(x, z) or PAPER
            end
            local at = k * ACROSS + i + 1
            if v.cells[at] ~= c then
                v.cells[at] = c
                dots[n + 1], dots[n + 2], dots[n + 3] = i, k, c
                n += 3
            end
        end
    end
    if n > 0 then
        game.paint(p, "mini", dots)
    end
end

local function say(p, v, key, text)
    if v.said[key] ~= text then
        v.said[key] = text
        game.ui_set(p, key, text)
    end
end

local function draw(p, v, e)
    local color, seen = host.color(p)
    if not color then
        return
    end
    local cx, cz = e.pos.x // CELL - ACROSS // 2, e.pos.z // CELL - ACROSS // 2
    if v.x ~= cx or v.z ~= cz or v.seen ~= seen then
        v.x, v.z, v.seen = cx, cz, seen
        draw_land(p, v, cx, cz, color)
    end

    local mx, mz = cx * CELL + HALF, cz * CELL + HALF -- the middle of what is painted
    local list, said = {}, {}
    local function mark(x, z, icon, c, always)
        local sx, sy = x - mx, z - mz
        local out = math.max(math.abs(sx), math.abs(sy)) / EDGE
        if out > 1 then
            if not always then
                return
            end
            sx, sy = sx / out, sy / out
            icon = if always == "arrow" then M.arrow(math.deg(math.atan2(sy, sx))) else icon
        end
        sx, sy = math.floor(sx), math.floor(sy)
        table.insert(list, { x = sx, y = sy, i = icon, c = c })
        table.insert(said, sx .. "," .. sy .. icon .. c)
    end
    for _, o in v.near do
        mark(o.x, o.z, o.i, o.c)
    end
    local home = host.home(p)
    if home then
        mark(home.x, home.z, "house", "#F0DDB8")
    end
    local lost, ghost = host.fallen(p)
    if lost then
        mark(lost.x, lost.z, if ghost then "ghost" else "tote", "#D9A6FF", true)
    end
    local friends = M.friends(p, e.pos)
    for i = #friends, 1, -1 do -- (the nearest on top)
        mark(friends[i].x, friends[i].z, "user", friends[i].c, "arrow")
    end
    mark(e.pos.x, e.pos.z, M.arrow(e.yaw or 0), "#FFFFFF")
    local marks = table.concat(said, " ")
    if marks ~= v.marks then
        v.marks = marks
        game.ui_set(p, "mi_marks", list)
    end

    for i = 1, LINES do
        local f = friends[i]
        local far = f and (if f.d < 5 then "here" else M.way(f.x - e.pos.x, f.z - e.pos.z))
        if f and f.d < 200 and math.abs(f.dy) >= 8 then -- (in a cave under one's feet, or up on a tower)
            far ..= if f.dy < 0 then ", below" else ", above"
        end
        say(p, v, "mi_far" .. i, far)
        say(p, v, "mi_who" .. i, f and f.name)
        say(p, v, "mi_col" .. i, f and f.c)
    end
    say(p, v, "mi_more", if #friends > LINES then "and " .. #friends - LINES .. " more" else nil)
end

local function hide(p)
    if view[p] then
        for key in view[p].said do
            game.ui_set(p, key, nil)
        end
        view[p] = nil
        game.canvas(p, "mini", nil)
        game.ui_set(p, "mi_marks", nil)
    end
end
M.leave = hide

-- What stands near is looked up now and then only: the list of all places is long.
local function look_round(list)
    for p, v in view do
        local e = game.entity(p)
        local color = host.color(p)
        v.near = {}
        for _, o in if e and color then list else {} do
            if math.abs(o.x - e.pos.x) < HALF + 30 and math.abs(o.z - e.pos.z) < HALF + 30 and color(o.x // 16, o.z // 16) then
                table.insert(v.near, { x = o.x, z = o.z, i = o.i, c = o.c })
            end
        end
    end
end

game.every(3, function()
    if next(view) then
        look_round(host.places())
    end
end)

game.every(0.25, function()
    for _, q in kit.players() do
        local p = q.id
        local up = host.shows(p) -- nil: another screen is over it, leave it as it is
        if up == false then
            hide(p)
        elseif up then
            local e = game.entity(p)
            if e and not view[p] then
                view[p] = { cells = table.create(ACROSS * ACROSS, PAPER), near = {}, said = {} }
                game.canvas(p, "mini", { w = ACROSS, h = ACROSS, fill = PAPER })
                say(p, view[p], "mini", true)
            end
            if e then
                draw(p, view[p], e)
            end
        end
    end
end)

function M.clear()
    for p in table.clone(view) do
        hide(p)
    end
end

return M
