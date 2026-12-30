-- The map: what a player has seen of the world, the places they marked, and the
-- maps on a stand ("house maps") where everyone puts together what they found.
-- world: none
--
-- The land is known as squares of 16 m, one character each: which kind of land and
-- how high, looked at once, when someone first comes near. 16 x 16 squares are one
-- text in the save. A house map holds the same, and belongs to whoever put it up.

local lands = require("lands")
local sound = require("sound")
local kit = require("kit/core")
local bag = require("bag")
local saves = require("saves")
local worlds = require("worlds")
local M = {}

local CELL, SIDE = 16, 16 -- metres a square, squares along one text
M.TEXTS = 800 -- at most, for one map: 52 square kilometres, a strip 400 km long
M.MARKS = 12 -- of one player, as many as the screen has room for
M.HOUSES = 3 -- house maps one player can have standing
M.HOUSE_MARKS = 40 -- on one house map
local TEXTS, MARKS, HOUSES, HOUSE_MARKS = M.TEXTS, M.MARKS, M.HOUSES, M.HOUSE_MARKS
local NEAR, FAR = 64, 240 -- how far one sees: on low ground, and from high up

local host = {}
-- open(p): puts the screen up; hint(p, text, seconds); below(pos): under the ground?;
-- sees(p): out in the world, not at a menu or above a town; places(): what stands where,
-- a list of { x, z, i = icon, c = colour, t = name }; home(p); fallen(p): where their things
-- lie, and is it an after-image?; sight(p): how much farther than usual p sees; day()
function M.setup(h)
    host = h
end

---------------------------------------------------------------- squares

local LANDS = { "plains", "forest", "mountains", "desert", "tundra", "volcano" }
local STEPS = { -- metres above the sea: each land has five shades, by how high that kind of land lies
    { 10, 14, 17, 21 }, { 12, 20, 28, 38 }, { 35, 60, 85, 115 }, { 14, 19, 24, 30 }, { 10, 18, 26, 36 }, { 20, 40, 60, 85 },
}
local SHADES = {
    { "#7F9B4B", "#8DAA56", "#9CB764", "#ABC374", "#BBCF88" },
    { "#3F6638", "#4A7340", "#567F49", "#638B54", "#729761" },
    { "#776E62", "#877D70", "#988E80", "#ACA294", "#C5BDB0" },
    { "#CDAA66", "#D7B674", "#E0C283", "#E8CE95", "#F0DAA9" },
    { "#B9CBD1", "#C7D6DB", "#D5E1E4", "#E3ECEE", "#F2F7F8" },
    { "#4E3A38", "#5C4240", "#6C4A44", "#7E5249", "#92604F" },
}
local function first_of(i) -- (26 and 27 are water, and stay so in what is saved)
    return if i <= 5 then (i - 1) * 5 else 27 + (i - 6) * 5
end
local COLOR = {}
for i, list in SHADES do
    for k, c in list do
        COLOR[first_of(i) + k] = c
    end
end
COLOR[26], COLOR[27] = "#5C93AD", "#3F7391" -- water, and deep water
local NUMBER = {}
for i, id in LANDS do
    NUMBER[id] = i
end

local LETTER, CODE = {}, {}
for i = 0, 63 do
    LETTER[i] = bag.num(i, 1)
    CODE[string.byte(LETTER[i])] = i
end

local looked = {} -- square -> what it is, for everyone in this world

local function look(x, z)
    local key = (x + 524288) * 1048576 + z + 524288
    local code = looked[key]
    if not code then
        local wx, wz = (x + 0.5) * CELL, (z + 0.5) * CELL
        local y = game.ground(wx, wz) or 0
        if lands.wet(wx, wz, y) then
            code = if y < -8 then 27 else 26
        else
            local n, k = NUMBER[lands.of(wx, wz) or ""] or 1, 1
            while STEPS[n][k] and y >= STEPS[n][k] do
                k += 1
            end
            code = first_of(n) + k
        end
        looked[key] = code
    end
    return code
end

-- One map: texts by place, in the order they came (their number in the save).
local function sheet()
    return { by = {}, n = 0, cells = 0, dirty = {} }
end

local function at(s, x, z)
    local t = s.by[(x // SIDE) .. "," .. (z // SIDE)]
    return t and t[(z % SIDE) * SIDE + x % SIDE + 1]
end

local function put(s, x, z, code)
    local bx, bz = x // SIDE, z // SIDE
    local key = bx .. "," .. bz
    local t = s.by[key]
    if not t then
        if s.n >= TEXTS then
            s.full = true
            return false
        end
        s.n += 1
        t = { bx = bx, bz = bz, no = s.n }
        s.by[key] = t
    end
    local i = (z % SIDE) * SIDE + x % SIDE + 1
    if t[i] then
        return false
    end
    t[i], t.small = code, nil
    s.cells += 1
    s.dirty[t] = true
    return true
end

local function write(t)
    local out = { bag.num(t.bx + 2048, 2) .. bag.num(t.bz + 2048, 2) }
    for i = 1, SIDE * SIDE do
        out[i + 1] = LETTER[t[i] or 0]
    end
    return table.concat(out)
end

-- Read a text of a save into a map. Returns the piece it became.
local function read(s, text)
    local bx, bz = bag.read(text, 1, 2) - 2048, bag.read(text, 3, 2) - 2048
    for i = 1, SIDE * SIDE do
        local code = CODE[string.byte(text, i + 4) or 48] or 0
        if code > 0 then
            put(s, bx * SIDE + (i - 1) % SIDE, bz * SIDE + (i - 1) // SIDE, code)
        end
    end
    return s.by[bx .. "," .. bz]
end

local function area(cells)
    return string.format(if cells < 39000 then "%.2f km²" else "%.0f km²", cells * CELL * CELL / 1e6)
end

---------------------------------------------------------------- marks

local function clean(text)
    return string.sub(string.gsub(string.match(text or "", "^%s*(.-)%s*$") or "", "[|%c<>{}]", ""), 1, 24)
end

local function mark_text(m)
    return m.x .. "," .. m.z .. "," .. (m.who or "") .. "|" .. m.t
end

local function read_mark(text)
    local x, z, who, t = string.match(text or "", "^(%-?%d+),(%-?%d+),([^|]*)|(.*)$")
    return x and { x = tonumber(x), z = tonumber(z), who = if who ~= "" then who else nil, t = t }
end

---------------------------------------------------------------- each player's own map

local own = {} -- player -> their map, with `marks`

local function keep_marks(p, s)
    for i = 1, MARKS do
        local m = s.marks[i]
        saves.set_data(p, "mk" .. i, m and mark_text(m))
    end
end

---------------------------------------------------------------- house maps

-- For each world that was open while the game runs: at (place -> map), by (owner/slot -> map). They stay
-- when the world shuts, since what a friend added while the owner was away is saved when the owner is back.
local kept = {}

local function houses()
    local key = worlds.key() or ""
    kept[key] = kept[key] or { at = {}, by = {} }
    return kept[key]
end

local function spot(x, y, z)
    return x .. "," .. y .. "," .. z
end

-- A free slot for one more, or one that was taken down (what was on it is still there).
local function slot_for(p)
    local w, name, free = houses(), kit.name(p), nil
    for slot = 1, HOUSES do
        local h = w.by[name .. "/" .. slot]
        if h and not h.at then
            return slot, h
        elseif not h and not free then
            free = slot
        end
    end
    return free, nil
end

function M.room(p)
    return slot_for(p) ~= nil
end

-- One was put up.
function M.placed(p, x, y, z)
    local slot, h = slot_for(p)
    if not slot then
        return nil
    end
    local w, name = houses(), kit.name(p)
    if not h then
        h = { sheet = sheet(), owner = name, slot = slot, who = {}, marks = {}, whole = true }
        w.by[name .. "/" .. slot] = h
    end
    h.at, h.changed = spot(x, y, z), true
    w.at[h.at] = h
    return h
end

-- One was taken down or blown up: the next one its owner puts up shows the same.
function M.taken(x, y, z)
    local w = houses()
    local h = w.at[spot(x, y, z)]
    if h then
        w.at[h.at] = nil
        h.at, h.changed = nil, true
    end
end

local function save_house(p, h)
    local key = "hm" .. h.slot
    for t in h.sheet.dirty do
        saves.set_data(p, key .. "_" .. t.no, write(t))
    end
    h.sheet.dirty = {}
    if h.changed then
        h.changed = nil
        saves.set_data(p, key, string.sub((h.at or "off") .. "|" .. (h.day or 0) .. "|" .. table.concat(h.who, ","), 1, 300))
        for i = 1, HOUSE_MARKS do
            local m = h.marks[i]
            saves.set_data(p, "hq" .. h.slot .. "_" .. i, m and mark_text(m))
        end
    end
end

local function load_house(p, slot, breathe)
    local text = saves.data(p, "hm" .. slot)
    if not text then
        return
    end
    local w, name = houses(), kit.name(p)
    local place, drawn, names = string.match(text, "^([^|]*)|(%d+)|(.*)$")
    if not place then -- from before 0.41, with no day on it
        place, names = string.match(text, "^([^|]*)|(.*)$")
    end
    local h = w.by[name .. "/" .. slot]
    local known = h ~= nil and h.whole
    if not known then -- (from its top again if the work was cut off)
        h = { sheet = sheet(), owner = name, slot = slot, who = {}, marks = {}, day = tonumber(drawn) }
        w.by[name .. "/" .. slot] = h
        for who in string.gmatch(names or "", "[^,]+") do
            table.insert(h.who, who)
        end
        for i = 1, HOUSE_MARKS do
            local m = read_mark(saves.data(p, "hq" .. slot .. "_" .. i))
            if m then
                table.insert(h.marks, m)
            end
        end
        for i = 1, TEXTS do
            local cells = saves.data(p, "hm" .. slot .. "_" .. i)
            if not cells then
                break
            end
            read(h.sheet, cells)
            breathe()
        end
        h.sheet.dirty = {}
        h.whole = true
    end
    if h.at then
        w.at[h.at] = nil
    end
    h.at = if place ~= "off" then place else nil
    if h.at then
        w.at[h.at] = h
    end
end

local function add_name(h, name)
    if not table.find(h.who, name) then
        table.insert(h.who, (string.gsub(name, "[|,]", "")))
    end
end

-- All that p knows goes on it. Returns how many squares and marks were new to it.
local function add(p, h)
    local mine, name, n = own[p], kit.name(p), 0
    for _, t in mine.by do
        for i = 1, SIDE * SIDE do
            if t[i] and put(h.sheet, t.bx * SIDE + (i - 1) % SIDE, t.bz * SIDE + (i - 1) // SIDE, t[i]) then
                n += 1
            end
        end
    end
    -- their marks as they are now
    local before, marks = {}, {}
    for _, m in h.marks do
        if m.who == name then
            before[mark_text(m)] = true
        else
            table.insert(marks, m)
        end
    end
    local new = 0
    for _, m in mine.marks do
        if #marks < HOUSE_MARKS then
            local copy = { x = m.x, z = m.z, t = m.t, who = name }
            table.insert(marks, copy)
            new += if before[mark_text(copy)] then 0 else 1
        end
    end
    h.marks, h.changed = marks, true
    if n > 0 or new > 0 then
        h.day = host.day()
        add_name(h, name)
    end
    return n, new
end

---------------------------------------------------------------- the screen

local WIDE, TALL = 1008, 720 -- of the map on the screen
local ZOOMS = { { 16, 1 }, { 8, 1 }, { 8, 2 }, { 8, 4 }, { 8, 8 }, { 8, 16 } } -- units a square is wide, squares in one
local LISTS, EACH = 8, 200 -- the screen shows at most 200 things of a list
local view = {} -- player -> { x, z, zoom, h (a house map), name (typed) }

local function shown_sheet(p)
    local v = view[p]
    return if v.h then v.h.sheet else own[p]
end

-- A piece with `by` x `by` squares as one: what most of them are, among those known.
local function small(t, by)
    t.small = t.small or {}
    local out = t.small[by]
    if not out then
        out = {}
        local n = SIDE // by
        for k = 0, n - 1 do
            for i = 0, n - 1 do
                local many, most = {}, 0
                for dz = 0, by - 1 do
                    for dx = 0, by - 1 do
                        local c = t[(k * by + dz) * SIDE + i * by + dx + 1]
                        if c then
                            many[c] = (many[c] or 0) + 1
                            if many[c] > most then
                                most, out[k * n + i + 1] = many[c], c
                            end
                        end
                    end
                end
            end
        end
        t.small[by] = out
    end
    return out
end

-- The squares in view as few boxes of one colour, with five heights, two or none (`rough` 1 to 3).
local ROUGH = { { 1, 2, 3, 4, 5 }, { 2, 2, 2, 4, 4 }, { 3, 3, 3, 3, 3 } }
local function boxes(s, v, rough)
    local px, by = ZOOMS[v.zoom][1], ZOOMS[v.zoom][2]
    local nx, nz = WIDE // px, TALL // px
    local x0 = math.floor(v.x / CELL / by) - nx // 2
    local z0 = math.floor(v.z / CELL / by) - nz // 2
    local grid, n = {}, SIDE // by
    for k = 0, nz - 1 do
        for i = 0, nx - 1 do
            local x, z = x0 + i, z0 + k
            local t = s.by[(x // n) .. "," .. (z // n)]
            local code = t and small(t, by)[(z % n) * n + x % n + 1]
            if code and rough > 1 then
                if code == 26 or code == 27 then
                    code = 26
                else
                    local over = if code > 27 then 27 else 0
                    code = over + (code - over - 1) // 5 * 5 + ROUGH[rough][(code - over - 1) % 5 + 1]
                end
            end
            grid[k * nx + i + 1] = code or 0
        end
    end
    local out = {}
    for k = 0, nz - 1 do
        for i = 0, nx - 1 do
            local c = grid[k * nx + i + 1]
            if c > 0 then
                local w = 1
                while i + w < nx and grid[k * nx + i + w + 1] == c do
                    w += 1
                end
                local h = 1
                while k + h < nz do
                    local same = true
                    for j = i, i + w - 1 do
                        if grid[(k + h) * nx + j + 1] ~= c then
                            same = false
                            break
                        end
                    end
                    if not same then
                        break
                    end
                    h += 1
                end
                for m = k, k + h - 1 do
                    for j = i, i + w - 1 do
                        grid[m * nx + j + 1] = 0
                    end
                end
                -- (a little too large: the next ones lie over it, and no seams show)
                table.insert(out, { x = (i + w / 2) * px - WIDE / 2 + 0.5, y = (k + h / 2) * px - TALL / 2 + 0.5, w = w * px + 1, h = h * px + 1, c = COLOR[c] })
            end
        end
    end
    return out, x0 * by * CELL, z0 * by * CELL, px / (by * CELL)
end

local function draw_land(p)
    local v, s = view[p], shown_sheet(p)
    local list, x, z, scale
    for rough = 1, #ROUGH do
        list, x, z, scale = boxes(s, v, rough)
        if #list <= LISTS * EACH then
            break
        end
    end
    v.left, v.top, v.scale, v.cells = x, z, scale, s.cells
    for i = 1, LISTS do
        local part = {}
        table.move(list, (i - 1) * EACH + 1, i * EACH, 1, part)
        game.ui_set(p, "mp_land" .. i, if #part > 0 then part else nil)
    end
end

local ARROWS = { [0] = "arrow-right", "arrow-down-right", "arrow-down", "arrow-down-left", "arrow-left", "arrow-up-left", "arrow-up", "arrow-up-right" }

local function draw_marks(p)
    local v, s, e = view[p], shown_sheet(p), game.entity(p)
    if not e then
        return
    end
    local list = {}
    -- `always`: at the edge when it lies outside
    local function show(x, z, icon, color, text, always)
        local sx, sy = (x - v.left) * v.scale - WIDE / 2, (z - v.top) * v.scale - TALL / 2
        local a, b = WIDE / 2 - 22, TALL / 2 - 22
        if always then
            sx, sy = math.clamp(sx, -a, a), math.clamp(sy, -b, b)
        elseif math.abs(sx) > a or math.abs(sy) > b then
            return
        end
        table.insert(list, { x = math.floor(sx), y = math.floor(sy), i = icon, c = color, t = text or "" })
    end
    local home = host.home(p)
    if home then
        show(home.x, home.z, "house", "#F0DDB8", "Home")
    end
    for _, o in host.places() do
        if at(s, o.x // CELL, o.z // CELL) then
            show(o.x, o.z, o.i, o.c, o.t)
        end
    end
    for _, m in if v.h then v.h.marks else own[p].marks do
        show(m.x, m.z, "map-pin", "#FFD9A0", m.t)
    end
    local lost, ghost = host.fallen(p)
    if lost then
        show(lost.x, lost.z, if ghost then "ghost" else "tote", "#D9A6FF", if ghost then "Your after-image" else "Your things", true)
    end
    show(e.pos.x, e.pos.z, ARROWS[math.floor((e.yaw or 0) / 45 + 0.5) % 8], "#FFFFFF", nil)
    -- a name that would lie over another is left out: the later in the list, the more it counts
    for i = #list, 1, -1 do
        local a = list[i]
        for k = i + 1, #list do
            local b = list[k]
            if b.t ~= "" and math.abs(a.y - b.y) < 24 and math.abs(a.x - b.x) < 5 * (#a.t + #b.t) then
                a.t = ""
                break
            end
        end
    end
    game.ui_set(p, "mp_marks", list)
end

local WAYS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local function far_text(d)
    return if d < 1000 then math.floor(d) .. " m" else string.format("%.1f km", d / 1000)
end

local function draw_side(p)
    local v, e = view[p], game.entity(p)
    local h = v.h
    local list = {}
    for i, m in if h then h.marks else own[p].marks do
        local dx, dz = m.x - e.pos.x, m.z - e.pos.z
        local way = WAYS[math.floor(math.deg(math.atan2(dx, -dz)) / 45 + 0.5) % 8 + 1]
        if i <= MARKS then
            local far = far_text(math.sqrt(dx * dx + dz * dz)) .. " " .. way
            table.insert(list, { t = m.t, d = if m.who then far .. "  " .. string.sub(m.who, 1, 8) else far })
        end
    end
    local more = if h then #h.marks - MARKS else 0
    game.ui_set(p, "mp_more", if more > 0 then "And " .. more .. " more on the map." else nil)
    game.ui_set(p, "mp_list", list)
    game.ui_set(p, "mp_none", if #list == 0 then true else nil)
    game.ui_set(p, "mp_house", if h then true else nil)
    game.ui_set(p, "mp_title", if h then "House map" else "Your map")
    game.ui_set(p, "mp_size", area(shown_sheet(p).cells) .. " seen")
    game.ui_set(p, "mp_who", if h then (if #h.who > 0 then "Drawn by " .. table.concat(h.who, ", ") .. (if (h.day or 0) > 0 then ". Last on day " .. h.day .. ": the land may have changed since" else "") else "Nobody has drawn on it yet") else nil)
    game.ui_set(p, "mp_note", v.note)
    game.ui_set(p, "mp_name", v.name)
    game.ui_set(p, "mp_full", if not h and #own[p].marks >= MARKS then true else nil)
end

local function draw(p)
    draw_land(p)
    draw_marks(p)
    draw_side(p)
end

local function show(p, h)
    local e = game.entity(p)
    if not own[p] or not e then
        return false
    end
    local before = view[p]
    view[p] = { x = e.pos.x, z = e.pos.z, zoom = before and before.zoom or 2, h = h, name = "" }
    draw(p)
    host.open(p)
    sound.to(p, "bag_open", 0.3)
    return true
end

function M.open(p)
    return show(p, nil)
end

-- The one standing here. (One without a book, left by an older save, gets one.)
function M.open_house(p, x, y, z)
    local h = houses().at[spot(x, y, z)] or M.placed(p, x, y, z)
    return h ~= nil and show(p, h)
end

function M.close(p)
    local v = view[p]
    if v then
        view[p] = { zoom = v.zoom }
        for i = 1, LISTS do
            game.ui_set(p, "mp_land" .. i, nil)
        end
        game.ui_set(p, "mp_marks", nil)
    end
end

local MOVE = { mp_n = { 0, -1 }, mp_s = { 0, 1 }, mp_w = { -1, 0 }, mp_e = { 1, 0 } }

function M.click(p, id)
    local v, e = view[p], game.entity(p)
    if not v or not v.x or not e then
        return
    end
    local name, n = string.match(id, "^(.-)%.?(%d*)$")
    v.note = nil
    local good = false
    if MOVE[id] then
        local step = 240 / v.scale -- a third of what is in view
        v.x += MOVE[id][1] * step
        v.z += MOVE[id][2] * step
    elseif id == "mp_in" then
        v.zoom = math.max(1, v.zoom - 1)
    elseif id == "mp_out" then
        v.zoom = math.min(#ZOOMS, v.zoom + 1)
    elseif id == "mp_me" then
        v.x, v.z = e.pos.x, e.pos.z
    elseif id == "mp_mark" and not v.h then
        local marks = own[p].marks
        if #marks < MARKS then
            local text = clean(v.name)
            table.insert(marks, { x = math.floor(e.pos.x), z = math.floor(e.pos.z), t = if text ~= "" then text else "Mark " .. #marks + 1 })
            keep_marks(p, own[p])
            v.note, v.name, good = "Marked: " .. marks[#marks].t .. ".", "", true
        end
    elseif name == "mp_del" and not v.h and own[p].marks[tonumber(n)] then
        table.remove(own[p].marks, tonumber(n))
        keep_marks(p, own[p])
    elseif name == "mp_go" then
        local m = (if v.h then v.h.marks else own[p].marks)[tonumber(n)]
        if m then
            v.x, v.z = m.x, m.z
        end
    elseif id == "mp_add" and v.h then
        local cells, marks = add(p, v.h)
        good = cells > 0 or marks > 0
        if good then
            local what = {}
            if cells > 0 then
                table.insert(what, area(math.max(cells, 80)) .. " of new land") -- (never "0.00")
            end
            if marks > 0 then
                table.insert(what, marks .. (if marks == 1 then " mark" else " marks"))
            end
            v.note = "Added: " .. table.concat(what, " and ") .. "."
            for _, q in kit.players() do
                if q.id ~= p and worlds.inside(q.id) then
                    host.hint(q.id, kit.name(p) .. " drew on the house map what they found.", 6)
                end
            end
        else
            v.note = "All you know is on it already."
        end
        if v.h.sheet.full then
            v.note ..= " The map is full."
        end
    end
    sound.to(p, if good then "equip" else "ui_click", 0.25)
    draw(p)
end

game.on("ui_input", function(p, id, text, screen)
    local v = view[p]
    if screen == "map" and id == "mp_name" and v and v.x then
        v.name = clean(text)
        game.ui_set(p, "mp_name", v.name)
    end
end)

---------------------------------------------------------------- seeing the land

local RING = {} -- squares around a place, the nearest first
do
    local r = math.ceil(FAR * 2.3) // CELL + 1 -- (the farthest sight there is, explorer.luau)
    for x = -r, r do
        for z = -r, r do
            table.insert(RING, { x, z, math.sqrt(x * x + z * z) * CELL })
        end
    end
    table.sort(RING, function(a, b)
        return if a[3] ~= b[3] then a[3] < b[3] elseif a[1] ~= b[1] then a[1] < b[1] else a[2] < b[2]
    end)
end

local todo = {} -- player -> { x, z, far, i }: the ring they look over now
local strips = {} -- player -> { cells, i, new, done }: a survey being drawn

game.every(0.5, function()
    for p, s in own do
        local e = s.ready and game.entity(p)
        if e and host.sees(p) then
            local x, z, up = e.pos.x // CELL, e.pos.z // CELL, e.pos.y // 6
            local wide = host.sight(p)
            if (s.x ~= x or s.z ~= z or s.up ~= up or s.wide ~= wide) and not host.below(e.pos) then
                s.x, s.z, s.up, s.wide = x, z, up, wide
                todo[p] = { x = x, z = z, far = math.clamp(NEAR + (e.pos.y - 20) * 2, NEAR, FAR) * wide, i = 1 }
            end
        end
        local v = view[p]
        if v and v.x then
            if shown_sheet(p).cells ~= v.cells then
                draw_land(p)
            end
            draw_marks(p)
        end
    end
end)

-- A few looks each tick: one costs the engine about a fifth of a millisecond.
game.on("tick", function()
    local looks = 6
    for p, t in strips do
        local s = own[p]
        while s and t.cells[t.i] and looks > 0 do
            local c = t.cells[t.i]
            t.i += 1
            if not at(s, c[1], c[2]) then
                looks -= 1
                t.new += if put(s, c[1], c[2], look(c[1], c[2])) then 1 else 0
            end
        end
        if not s or not t.cells[t.i] then
            strips[p] = nil
            if s then
                t.done(t.new)
            end
        end
    end
    for p, t in todo do
        local s = own[p]
        for _ = 1, 120 do
            local r = RING[t.i]
            if not s or not r or r[3] > t.far then
                todo[p] = nil
                break
            elseif looks <= 0 then
                break
            end
            t.i += 1
            local x, z = t.x + r[1], t.z + r[2]
            if not at(s, x, z) then
                if not looked[(x + 524288) * 1048576 + z + 524288] then
                    looks -= 1
                end
                put(s, x, z, look(x, z))
            end
        end
        if s and s.full and not s.told then
            s.told = true
            host.hint(p, "Your map is full: there is no room for more land on it.", 7)
        end
    end
end)

---------------------------------------------------------------- for the explorer's tools (explorer.luau)

function M.can_see(p)
    local e = game.entity(p)
    return e ~= nil and own[p] ~= nil and host.sees(p) and not host.below(e.pos)
end

M.area = area
function M.size(p)
    return if own[p] then area(own[p].cells) else ""
end

-- Draws a strip `long` metres the way p looks, wider the farther it is. done(n): how many squares were new.
function M.survey(p, pos, dir, long, done)
    local flat = math.max(0.01, math.sqrt(dir.x * dir.x + dir.z * dir.z))
    local ax, az = dir.x / flat, dir.z / flat
    local cx, cz, r = pos.x // CELL, pos.z // CELL, long // CELL + 1
    local cells = {}
    for x = -r, r do
        for z = -r, r do
            local ahead, aside = (x * ax + z * az) * CELL, math.abs(x * az - z * ax) * CELL
            if ahead > 0 and ahead <= long and aside <= 16 + 0.3 * ahead then
                table.insert(cells, { cx + x, cz + z, ahead })
            end
        end
    end
    table.sort(cells, function(a, b)
        return if a[3] ~= b[3] then a[3] < b[3] elseif a[1] ~= b[1] then a[1] < b[1] else a[2] < b[2]
    end)
    strips[p] = { cells = cells, i = 1, new = 0, done = done }
end

-- Draws all land within `far` metres. done(n): how many squares were new.
function M.chart(p, pos, far, done)
    local cx, cz, r = pos.x // CELL, pos.z // CELL, far // CELL
    local cells = {}
    for x = -r, r do
        for z = -r, r do
            if x * x + z * z <= r * r then
                table.insert(cells, { cx + x, cz + z, x * x + z * z })
            end
        end
    end
    table.sort(cells, function(a, b)
        return if a[3] ~= b[3] then a[3] < b[3] elseif a[1] ~= b[1] then a[1] < b[1] else a[2] < b[2]
    end)
    strips[p] = { cells = cells, i = 1, new = 0, done = done }
end

-- A mark on p's own map. False when there is no room for one more.
function M.mark(p, x, z, name)
    local s = own[p]
    if not s or #s.marks >= MARKS then
        return false
    end
    table.insert(s.marks, { x = math.floor(x), z = math.floor(z), t = if name then clean(name) else "Mark " .. #s.marks + 1 })
    keep_marks(p, s)
    return true
end

-- What stands on land that is not on p's map, and has no mark there yet.
function M.unknown(p)
    local s, out = own[p], {}
    for _, o in if s then host.places() else {} do
        local new = not at(s, o.x // CELL, o.z // CELL)
        for _, m in s.marks do
            new = new and (m.x - o.x) ^ 2 + (m.z - o.z) ^ 2 > 100
        end
        if new then
            table.insert(out, o)
        end
    end
    return out
end

-- The nearest land that nobody here has drawn, on any map: its place and how far (in tens of metres).
function M.nearest_new(p, pos)
    local sheets = {}
    for _, s in own do
        table.insert(sheets, s)
    end
    for _, h in houses().by do
        table.insert(sheets, h.sheet)
    end
    local best, bx, bz = 2000, nil, nil
    for k = 0, 15 do
        local a = k / 8 * math.pi
        local ax, az = math.cos(a), math.sin(a)
        for d = 60, best - 10, 32 do
            local x, z = pos.x + ax * d, pos.z + az * d
            local known = false
            for _, s in sheets do
                known = known or at(s, x // CELL, z // CELL) ~= nil
            end
            if not known then
                best, bx, bz = d, x, z
                break
            end
        end
    end
    return bx, bz, math.floor(best / 10 + 0.5) * 10
end

---------------------------------------------------------------- saves

-- p comes into the world. In pieces (steps.luau): it may start again from the top.
function M.enter(p, breathe)
    local s = sheet()
    s.marks = {}
    for i = 1, MARKS do
        local m = read_mark(saves.data(p, "mk" .. i))
        if m then
            table.insert(s.marks, m)
        end
    end
    for i = 1, TEXTS do
        local text = saves.data(p, "mp" .. i)
        if not text then
            break
        end
        read(s, text)
        breathe()
    end
    s.dirty = {}
    for slot = 1, HOUSES do
        load_house(p, slot, breathe)
    end
    s.ready = true
    own[p] = s
end

function M.save(p)
    local s = own[p]
    if not s or not s.ready then
        return
    end
    for t in s.dirty do
        saves.set_data(p, "mp" .. t.no, write(t))
    end
    s.dirty = {}
    local name = kit.name(p)
    for slot = 1, HOUSES do
        local h = houses().by[name .. "/" .. slot]
        if h then
            save_house(p, h)
        end
    end
end

function M.leave(p)
    own[p], view[p], todo[p], strips[p] = nil, nil, nil, nil
end

-- How many squares of 16 m p's own map has.
function M.squares(p)
    return own[p] and own[p].ready and own[p].cells or 0
end

-- The world is shut.
function M.clear()
    table.clear(looked)
    table.clear(own)
    table.clear(todo)
    table.clear(strips)
end

return M
