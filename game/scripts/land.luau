-- The world as whole 1 m blocks: reading, setting and remembering them.
-- world: none
local sound = require("sound")
local items = require("items")
local saves = require("saves")
local bag = require("bag")
local M = {}
local B = items.B
local CROP = items.CROP

function M.key(x, y, z)
    return x .. "," .. y .. "," .. z
end
local key = M.key

---------------------------------------------------------------- edits, a few at a time

-- A block put or broken by a player is in the world the same tick; big jobs
-- (a ruin, a blast, building a save again) share the ticks that follow.
local queue, head = {}, 1
local spent = 0
local busy = nil -- the longest the backlog was, while the bar shows
local PER_TICK = 10

local function run(q)
    if q.model then
        game.stamp(q.model, q.at, q.turn)
    else
        game.box(q.lo, q.hi, q.fill)
    end
    spent += 1
end

local function edit(q)
    if head > #queue and spent < PER_TICK then
        run(q)
    else
        table.insert(queue, q)
    end
end

game.on("tick", function()
    spent = 0
    while spent < PER_TICK and queue[head] do
        local q = queue[head]
        queue[head] = false
        head += 1
        if q.done then
            q.done()
        else
            run(q)
        end
    end
    -- a long backlog (a save being built again) shows players a progress bar
    local left = #queue - head + 1
    if left > 220 or (busy and left > 0) then
        busy = math.max(busy or 0, left)
        game.busy("Building the world", 1 - left / busy)
    elseif busy then
        busy = nil
        game.not_busy("Building the world")
    end
    if head > #queue and head > 1 then
        queue, head = {}, 1
    end
end)

function M.box(lo, hi, fill)
    edit({ lo = lo, hi = hi, fill = fill })
end

function M.stamp(model, at, turn)
    edit({ model = model, at = at, turn = turn })
end

function M.waiting()
    return #queue - head + 1
end

-- Run fn when every edit asked for so far is in the world.
function M.after_edits(fn)
    table.insert(queue, { done = fn })
end

---------------------------------------------------------------- what stands where

-- Blocks that are more than a cube of one material, by each cell they fill.
local things = {}
M.hearths = {} -- fires to warm oneself at
M.lanterns, M.crops, M.plants, M.fair = {}, {}, {}, {} -- (fair: what makes a town a better place)

function M.thing(x, y, z)
    return things[key(x, y, z)]
end

local STEP = { [0] = { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 0 } } -- away from the player, by turn

-- The second cell of things two blocks long.
local function second(name, x, y, z, turn)
    if name == "door" or B[name].tall then
        return x, y + 1, z
    elseif name == "bed" then
        return x + STEP[turn][1], y, z + STEP[turn][2]
    end
    return nil
end
M.second = second

-- The box of cells a little tree reaches out into above its trunk, or nil.
local function crown(name, x, y, z)
    local r = B[name].crown
    if r then
        return x - r, y + 1, z - r, x + r, y + 2, z + r
    end
    return nil
end

local function fill_crown(t, what)
    local x0, y0, z0, x1, y1, z1 = crown(t.name, t.x, t.y, t.z)
    for x = x0 or 1, x1 or 0 do
        for y = y0, y1 do
            for z = z0, z1 do
                things[key(x, y, z)] = what
            end
        end
    end
end

-- Has the crown of a tree room there? (mine: the thing that stands there now)
function M.room(name, x, y, z, mine)
    local x0, y0, z0, x1, y1, z1 = crown(name, x, y, z)
    for cx = x0 or 1, x1 or 0 do
        for cy = y0, y1 do
            for cz = z0, z1 do
                local what, t = M.name(cx, cy, cz)
                if what ~= "air" and (not t or t ~= mine) then
                    return false
                end
            end
        end
    end
    return true
end

local function draw(t)
    local b = B[t.name]
    local at = { x = t.x + 0.5, y = t.y, z = t.z + 0.5 }
    local model, turn = b.model, if b.faces then t.turn * 90 else 0
    if t.name == "door" then
        -- closed across the way the player came, open along it
        local along = t.turn % 2 == 0
        if t.open then
            along = not along
            at[if along then "z" else "x"] -= 0.41
        end
        model = if along then "b_door_a" else "b_door_b"
    elseif t.name == "bed" then
        at.x += STEP[t.turn][1] / 2
        at.z += STEP[t.turn][2] / 2
        turn = ({ [0] = 270, 0, 90, 180 })[t.turn]
    elseif t.name == "wall_lantern" then
        at.x += STEP[t.turn][1] * 0.31
        at.z += STEP[t.turn][2] * 0.31
        at.y += 0.2
    end
    edit({ model = model, at = at, turn = turn })
end

local function clear(x, y, z, x2, y2, z2)
    x2, y2, z2 = x2 or x, y2 or y, z2 or z
    edit({
        lo = { x = math.min(x, x2), y = math.min(y, y2), z = math.min(z, z2) },
        hi = { x = math.max(x, x2) + 1, y = math.max(y, y2) + 1, z = math.max(z, z2) + 1 },
    })
end

function M.swing_door(t)
    t.open = not t.open
    clear(t.x, t.y, t.z, t.x, t.y + 1, t.z)
    draw(t)
end

-- The name of the block in a cell.
function M.name(x, y, z)
    local t = things[key(x, y, z)]
    if t then
        return t.name, t
    end
    local m = game.voxel({ x = x + 0.5, y = y + 0.95, z = z + 0.5 })
    return if m then items.GROUND[m] or "stone" else "air"
end

---------------------------------------------------------------- remembering

-- The engine starts every game from the original world, so what a player
-- changes is kept in their saved data, 4 characters a block: 16 x 16 m
-- columns ("regions") in texts of at most 4 + 1000 x 4 characters (74 a text before 0.42).
local books = {}
local MAX_TEXTS, PER_TEXT = 1200, 1000

local function book(p)
    local b = books[p]
    if not b then
        b = { regions = {}, texts = {}, dirty = {}, free = {} }
        for i = MAX_TEXTS, 1, -1 do
            table.insert(b.free, i)
        end
        books[p] = b
    end
    return b
end

M.fleeting = function(_x, _y, _z) -- set by main: here nothing is remembered (the inside of a dungeon)
    return false
end

local function remember(p, x, y, z, name, turn)
    if not p or M.fleeting(x, y, z) then
        return
    end
    local b = book(p)
    local r = (x // 16) .. "," .. (z // 16)
    local cells = b.regions[r]
    if not cells then
        cells = { rx = x // 16, rz = z // 16, at = {} }
        b.regions[r] = cells
    end
    cells.at[((y + 48) * 16 + x % 16) * 16 + z % 16] = B[name].number * 4 + (turn or 0)
    b.dirty[r] = true
end

-- Something other than a player broke what players built here.
function M.lose(x, y, z)
    for p, b in books do
        local cells = b.regions[(x // 16) .. "," .. (z // 16)]
        if cells and cells.at[((y + 48) * 16 + x % 16) * 16 + z % 16] then
            remember(p, x, y, z, "air")
        end
    end
end

-- Has anyone here changed this cell?
function M.changed(x, y, z)
    for _, b in books do
        local cells = b.regions[(x // 16) .. "," .. (z // 16)]
        if cells and cells.at[((y + 48) * 16 + x % 16) * 16 + z % 16] then
            return true
        end
    end
    return false
end

-- Write what changed into the player's saved data. False: no room left.
function M.save(p)
    local b = books[p]
    if not b or b.loading then
        return true
    end
    local fits = true
    for r in b.dirty do
        local cells = b.regions[r]
        local used, texts = b.texts[r] or {}, {}
        local top = bag.num(cells.rx + 2048, 2) .. bag.num(cells.rz + 2048, 2)
        local row = { top }
        for at, what in cells.at do
            table.insert(row, bag.num(at * 512 + what, 4))
            if #row > PER_TEXT then
                table.insert(texts, table.concat(row))
                row = { top }
            end
        end
        if #row > 1 then
            table.insert(texts, table.concat(row))
        end
        for i, text in texts do
            local slot = used[i] or table.remove(b.free)
            if slot then
                used[i] = slot
                saves.set_data(p, "w" .. slot, text)
            else
                fits = false
            end
        end
        for i = #used, #texts + 1, -1 do
            saves.set_data(p, "w" .. used[i], nil)
            table.insert(b.free, used[i])
            used[i] = nil
        end
        b.texts[r] = used
    end
    b.dirty = {}
    return fits
end

function M.forget_player(p)
    books[p] = nil
end

-- The world is closed: nothing grows or shines there now. What was built
-- stays standing (another world lies elsewhere).
function M.clear()
    table.clear(M.lanterns)
    table.clear(M.hearths)
    table.clear(M.crops)
    table.clear(M.plants)
    table.clear(M.fair)
end

---------------------------------------------------------------- changing blocks

M.on_cell = function(_x, _y, _z, _solid, _p) end -- set by main: the dead cities keep books
M.on_gone = function(_t) end -- a thing (not a cube) was taken away, however it went

-- Take a block (or a whole thing) away without dropping anything.
function M.remove(p, x, y, z, into)
    local t = things[key(x, y, z)]
    if t then
        local x2, y2, z2 = second(t.name, t.x, t.y, t.z, t.turn)
        things[key(t.x, t.y, t.z)] = nil
        if x2 then
            things[key(x2, y2, z2)] = nil
        end
        M.hearths[t], M.lanterns[t], M.crops[t], M.plants[t], M.fair[t] = nil, nil, nil, nil, nil
        t.gone = true
        M.on_gone(t)
        clear(t.x, t.y, t.z, x2, y2, z2)
        if B[t.name].crown then
            fill_crown(t, nil)
            clear(crown(t.name, t.x, t.y, t.z))
        end
        remember(p, t.x, t.y, t.z, "air")
        M.on_cell(t.x, t.y, t.z, false, p)
        if x2 then
            M.on_cell(x2, y2, z2, false, p)
        end
    else
        clear(x, y, z)
        remember(p, x, y, z, "air")
        M.on_cell(x, y, z, false, p)
    end
end

-- Put a block in a cell (what is there goes). turn: 0 to 3, which way it faces.
function M.set(p, name, x, y, z, turn, quiet)
    local b = B[name]
    turn = turn or 0
    if b.fill then
        things[key(x, y, z)] = nil
        edit({ lo = { x = x, y = y, z = z }, hi = { x = x + 1, y = y + 1, z = z + 1 }, fill = b.fill })
        M.on_cell(x, y, z, name ~= "water", p)
    elseif name == "air" then
        M.remove(p, x, y, z)
        return nil
    else
        local x2, y2, z2 = second(name, x, y, z, turn)
        if not quiet then
            clear(x, y, z, x2, y2, z2)
        end
        local t = { name = name, x = x, y = y, z = z, turn = turn }
        things[key(x, y, z)] = t
        if x2 then
            things[key(x2, y2, z2)] = t
        end
        if name == "lantern" or name == "wall_lantern" or name == "amber_lamp" or name == "oil_lamp" then
            M.lanterns[t] = true
        elseif name == "hearth" then
            M.hearths[t] = true
        elseif CROP[name] then
            M.crops[t] = true
        elseif b.plant then
            M.plants[t] = true
            fill_crown(t, t)
        end
        M.fair[t] = b.fair
        draw(t)
        remember(p, x, y, z, name, turn)
        if name ~= "lantern" and name ~= "wall_lantern" and name ~= "oil_lamp" and name ~= "slab" then
            M.on_cell(x, y, z, true, p)
            if x2 then
                M.on_cell(x2, y2, z2, true, p)
            end
        end
        t.owner = p
        return t
    end
    remember(p, x, y, z, name, turn)
    return nil
end

-- After a block went: sand above falls, water beside runs in.
local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local pour

function M.settle(p, x, y, z)
    local n = 0
    while n < 12 do
        local above = M.name(x, y + 1 + n, z)
        if above ~= "sand" and above ~= "snow" then
            break
        end
        n += 1
    end
    if n > 0 then
        local floor = y
        while floor > y - 24 and M.name(x, floor - 1, z) == "air" do
            floor -= 1
        end
        local kind = M.name(x, y + 1, z)
        local fall = y + 1 - floor
        for i = math.max(0, n - fall), n - 1 do
            clear(x, y + 1 + i, z)
            remember(p, x, y + 1 + i, z, "air")
        end
        for i = 0, n - 1 do
            M.set(p, kind, x, floor + i, z)
        end
        sound.at("dig", { x = x + 0.5, y = floor, z = z + 0.5 }, 0.2, "sand")
    end
    if y < 1 then
        pour(p, x, y, z, 0)
    end
end

function pour(p, x, y, z, deep)
    if deep > 8 or y >= 0 or M.name(x, y, z) ~= "air" then
        return
    end
    local wet = M.name(x, y + 1, z) == "water"
    for _, d in SIDES do
        wet = wet or M.name(x + d[1], y, z + d[2]) == "water"
    end
    if not wet then
        return
    end
    M.set(p, "water", x, y, z)
    game.after(0.2, function()
        pour(p, x, y - 1, z, deep + 1)
        for _, d in SIDES do
            pour(p, x + d[1], y, z + d[2], deep + 1)
        end
    end)
end

-- Is there air enough for a cell to take a block?
function M.open(x, y, z)
    local n = M.name(x, y, z)
    return n == "air" or n == "water", n
end

-- Has a player here changed anything in this piece of land?
function M.touched(x0, z0, x1, z1)
    for _, b in books do
        for rx = x0 // 16, (x1 - 1) // 16 do
            for rz = z0 // 16, (z1 - 1) // 16 do
                local cells = b.regions[rx .. "," .. rz]
                for at in if cells then cells.at else {} do
                    local x, z = rx * 16 + at // 16 % 16, rz * 16 + at % 16
                    if x >= x0 and x < x1 and z >= z0 and z < z1 then
                        return true
                    end
                end
            end
        end
    end
    return false
end

-- The things in this box are gone, without a trace (their voxels are somebody else's work).
function M.wipe(x0, y0, z0, x1, y1, z1)
    for k, t in table.clone(things) do
        if t.x >= x0 and t.x < x1 and t.y >= y0 and t.y < y1 and t.z >= z0 and t.z < z1 then
            things[k] = nil
            M.hearths[t], M.lanterns[t], M.crops[t], M.plants[t], M.fair[t] = nil, nil, nil, nil, nil
            t.gone = true
        end
    end
end

-- Something was laid over this land: what players changed here is put back on top.
function M.again(x0, z0, x1, z1)
    for _, b in books do
        for rx = x0 // 16, (x1 - 1) // 16 do
            for rz = z0 // 16, (z1 - 1) // 16 do
                local cells = b.regions[rx .. "," .. rz]
                for at, what in if cells then cells.at else {} do
                    local x, y, z = rx * 16 + at // 16 % 16, at // 256 - 48, rz * 16 + at % 16
                    local block = items.BLOCKS[what // 4]
                    if block and x >= x0 and x < x1 and z >= z0 and z < z1 then
                        local t = things[key(x, y, z)]
                        if t then
                            draw(t)
                        elseif block.name == "air" or block.fill then
                            edit({ lo = { x = x, y = y, z = z }, hi = { x = x + 1, y = y + 1, z = z + 1 }, fill = block.fill })
                        end
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------- building a save again

-- In pieces (steps.luau): it may start again from the top.
function M.restore(p, breathe)
    books[p] = nil
    local b = book(p)
    b.loading = true
    local later = {}
    b.free = {}
    for i = MAX_TEXTS, 1, -1 do
        local text = saves.data(p, "w" .. i)
        if not text then
            table.insert(b.free, i)
        else
            local rx, rz = bag.read(text, 1, 2) - 2048, bag.read(text, 3, 2) - 2048
            local r = rx .. "," .. rz
            local cells = b.regions[r] or { rx = rx, rz = rz, at = {} }
            b.regions[r] = cells
            b.texts[r] = b.texts[r] or {}
            table.insert(b.texts[r], i)
            -- cubes of one material in rows, so a dug cave is a few edits
            local rows = {}
            for k = 5, #text - 3, 4 do
                if k % 400 == 5 then
                    breathe()
                end
                local n = bag.read(text, k, 4)
                local at, what = n // 512, n % 512
                cells.at[at] = what
                local block, turn = items.BLOCKS[what // 4], what % 4
                local x, y, z = rx * 16 + at // 16 % 16, at // 256 - 48, rz * 16 + at % 16
                if block and (block.name == "air" or block.fill) then
                    rows[at] = block
                    if block.fill and block.name ~= "water" then
                        M.on_cell(x, y, z, true, p)
                    end
                elseif block then
                    table.insert(later, { block.name, x, y, z, turn })
                end
            end
            for at, block in rows do
                if at % 16 == 0 or rows[at - 1] ~= block then
                    local long = 1
                    while (at + long) % 16 ~= 0 and rows[at + long] == block do
                        long += 1
                    end
                    local x, y, z = rx * 16 + at // 16 % 16, at // 256 - 48, rz * 16 + at % 16
                    table.insert(queue, { lo = { x = x, y = y, z = z }, hi = { x = x + 1, y = y + 1, z = z + long }, fill = block.fill })
                end
            end
        end
        breathe()
    end
    for _, t in later do
        M.set(p, t[1], t[2], t[3], t[4], t[5], true)
        breathe()
    end
    b.loading, b.dirty = false, {}
    local there = false
    M.after_edits(function()
        there = true
    end)
    while not there do
        breathe(true)
    end
end

return M
