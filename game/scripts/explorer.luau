-- The explorer's tools: the detector, which tingles near what lies hidden, and the
-- field map, which draws more of the land than walking does. They go in the tool
-- slot like a weapon with skills, and their skills are the bar while they are out.
-- What the explorer's tree adds to them is read here (trees.rank); drawing itself is map.luau.
-- world: none

local kit = require("kit/core")
local lands = require("lands")
local aim_at = require("aim")
local sound = require("sound")
local flair = require("flair")
local moves = require("moves")
local trees = require("trees")
local saves = require("saves")
local map = require("map")
local M = {}

local host = {}
-- hint(p, text, s); ground(x, z); day(); spill(item, n, pos); avoid(x, z): nothing may be buried here;
-- chests(p): what stands closed, a list of { key, pos, name }; open_map(p); busy(p): at a menu or gone
function M.setup(h)
    host = h
end

---------------------------------------------------------------- the tools

-- skill: { name, what it says, picture, seconds, the mastery that opens it }. `mode`: what the detector
-- listens for from then on, instead of something done at once.
M.TOOLS = {
    detector = {
        name = "Detector", colour = "#8FD07A",
        skills = {
            { name = "Metals", mode = "metals", icon = "i_raw_iron", tip = "Tingles near copper, iron and gold, also through rock" },
            { name = "Chests", mode = "chests", icon = "i_chest", tip = "Tingles near chests nobody has opened, standing or buried, from much farther" },
            { name = "Deep ore", mode = "rare", icon = "i_starstone", needs = "prospect", tip = "Tingles near starstone and glowshards alone" },
            { name = "Buried treasure", mode = "caches", icon = "i_gold", needs = "hunter", tip = "Tingles near what was buried long ago. Every few days it lies elsewhere" },
            { name = "Ping", cd = 12, icon = "i_glowshard", tip = "Shows for 8 seconds where it lies, to friends too. So does left click" },
        },
    },
    field_map = {
        name = "Field map", colour = "#8FD07A",
        skills = {
            { name = "Survey", cd = 45, icon = "i_field_map", tip = "Draws a long strip of the land you look at" },
            { name = "Mark", cd = 1, icon = "i_feather", tip = "Marks the place you look at on your map, up to 300 m away" },
            { name = "Read the land", cd = 60, icon = "i_glass", needs = "path", tip = "Marks the nearest place that is not on your map yet" },
        },
    },
}

local RANGE = { metals = 14, rare = 14, chests = 60, caches = 40 } -- metres, before the tree
local METALS = { copper_ore = "Copper", iron_ore = "Iron", gold_ore = "Gold" }
local RARE = { starstone = "Starstone", glowshard = "Glowshards" }

local on = {} -- player -> { tool, mode, ready = { skill -> time }, signal, at, next, led }

local function of(p)
    local s = on[p]
    if not s then
        s = { mode = "metals", ready = {}, signal = 0, next = 0, led = {} }
        on[p] = s
    end
    return s
end

-- main.luau says what is in the hand. nil: none of these.
function M.wield(p, item)
    local tool = M.TOOLS[item or ""]
    if on[p] or tool then
        local s = of(p)
        if s.tool ~= tool then
            s.tool, s.signal, s.at = tool, 0, nil
        end
    end
end

function M.tool_of(p)
    return on[p] and on[p].tool
end

local function map_out(p)
    return M.tool_of(p) == M.TOOLS.field_map
end

-- How much farther than others p sees when drawing the land.
function M.sight(p)
    return (if map_out(p) then 1.5 else 1) * (1 + 0.1 * trees.rank(p, "sight"))
end

-- The best luck there is: a chest that holds twice as much.
function M.lucky(p)
    return game.random() < 0.1 * trees.rank(p, "luck")
end

function M.range(p, mode)
    local more = 0.1 * trees.rank(p, "ear")
    if mode == "metals" or mode == "rare" then
        more += 0.15 * trees.rank(p, "prospect")
    else
        more += 0.15 * trees.rank(p, "hunter")
    end
    return RANGE[mode] * (1 + more)
end
local MOST = 14 * (1 + 0.5 + 0.75)

---------------------------------------------------------------- ore in the ground

-- Looking at every cell would take too long. A vein is at least a cell and its six neighbours, and the
-- cells where x + 2y + 3z divides by 7 meet each such cross exactly once: a seventh of the looks finds all.
local LOOKS = {}
do
    local r = math.ceil(MOST)
    for x = -r, r do
        for y = -r, r do
            for z = -r, r do
                local d = x * x + y * y + z * z
                if d <= MOST * MOST and (x + 2 * y + 3 * z) % 7 == 0 then
                    table.insert(LOOKS, { x, y, z, math.sqrt(d) })
                end
            end
        end
    end
    table.sort(LOOKS, function(a, b)
        return if a[4] ~= b[4] then a[4] < b[4] elseif a[1] ~= b[1] then a[1] < b[1] elseif a[2] ~= b[2] then a[2] < b[2] else a[3] < b[3]
    end)
end

local seen, n_seen = {}, 0 -- cell -> true once looked at
local ores = {} -- cell -> { x, y, z, material }
local FRESH, KNOWN = 90, 900 -- looks a tick, for everyone together: new cells, and cells looked at before

local function key_of(x, y, z)
    return ((x + 524288) * 1048576 + z + 524288) * 256 + y + 128
end

local function look(x, y, z)
    local m = game.voxel({ x = x + 0.5, y = y + 0.5, z = z + 0.5 })
    if m and (METALS[m] or RARE[m]) then
        ores[key_of(x, y, z)] = { x = x, y = y, z = z, m = m }
        return true
    end
    return false
end

game.on("tick", function()
    local fresh, known = FRESH, KNOWN
    for p, s in on do
        local e = s.tool == M.TOOLS.detector and (s.mode == "metals" or s.mode == "rare") and game.entity(p)
        if e then
            local x, y, z = math.floor(e.pos.x), math.floor(e.pos.y), math.floor(e.pos.z)
            x -= (x + 2 * y + 3 * z) % 7
            if s.x ~= x or s.y ~= y or s.z ~= z then
                s.x, s.y, s.z, s.i = x, y, z, 1
            end
            local far = M.range(p, s.mode)
            while s.i and fresh > 0 and known > 0 do
                local l = LOOKS[s.i]
                if not l or l[4] > far then
                    s.i = nil
                    break
                end
                s.i += 1
                local cx, cy, cz = x + l[1], y + l[2], z + l[3]
                local key = key_of(cx, cy, cz)
                if seen[key] then
                    known -= 1
                elseif cy > -46 then
                    fresh -= 1
                    seen[key] = true
                    n_seen += 1
                    look(cx, cy, cz)
                end
            end
        end
    end
    if n_seen > 300000 then -- (a long walk: begin again)
        table.clear(seen)
        table.clear(ores)
        n_seen = 0
        for _, s in on do
            s.x = nil
        end
    end
end)

---------------------------------------------------------------- what was buried

-- One in most squares of 80 m, for five days: then the ground has other things to give. An old chest is
-- felt by every detector, a treasure only by a treasure hunter's.
local SQUARE, DAYS = 80, 5
local buried, gone = {}, {} -- "cx,cz" -> { x, y, z } or false; those dug up
local era = 0

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

local function new_days()
    local now = (host.day() or 1) // DAYS
    if now ~= era then
        era = now
        table.clear(buried)
        table.clear(gone)
    end
end

local function cache_in(cx, cz)
    local key = cx .. "," .. cz
    if buried[key] == nil then
        buried[key] = false
        if hash(cx, cz, 50 + era) < 0.7 then
            local chest = hash(cx, cz, 55 + era) < 0.45
            for k = 1, 4 do
                local x = math.floor((cx + 0.1 + 0.8 * hash(cx, cz, 60 + era + 10 * k)) * SQUARE)
                local z = math.floor((cz + 0.1 + 0.8 * hash(cx, cz, 65 + era + 10 * k)) * SQUARE)
                local y = host.ground(x + 0.5, z + 0.5)
                if y and y >= 2 and not host.avoid(x, z) and not lands.wet(x + 0.5, z + 0.5, y) then
                    buried[key] = { x = x, y = math.round(y) - 2, z = z, key = key, chest = chest }
                    break
                end
            end
        end
    end
    return not gone[key] and buried[key] or nil
end

local LOOT = {
    { { "gold", 4 }, { "tonic", 1 } }, { { "ingot", 4 }, { "gold", 2 } }, { { "starstone", 1 }, { "gold", 2 } },
    { { "glowshard", 4 }, { "tonic", 2 } }, { { "steel", 2 }, { "gold", 3 } }, { { "starstone", 2 }, { "bread", 2 } },
}

local OLD = {
    { { "bread", 3 }, { "coal", 6 }, { "copper", 2 } }, { { "copper", 3 }, { "arrow", 10 } }, { { "ingot", 2 }, { "lantern", 2 } },
    { { "cloth", 3 }, { "gold", 1 } }, { { "tonic", 1 }, { "gold", 1 } },
}

local function dig_up(p, c)
    gone[c.key] = true
    local at = { x = c.x + 0.5, y = c.y + 0.6, z = c.z + 0.5 }
    for _ = 1, if M.lucky(p) then 2 else 1 do
        local list = if c.chest then OLD else LOOT
        for _, it in list[game.random(#list)] do
            host.spill(it[1], it[2], at)
        end
    end
    flair.effect("holy_aura", { x = at.x, y = at.y + 0.5, z = at.z })
    sound.at("level_up_chime", at, 0.4)
    kit.message(p, if c.chest then "An old chest!" else "Buried treasure!", 3)
    if c.chest then
        M.opened(p, at)
    else
        trees.did(p, "explorer", "caches", 1, 25, at)
    end
    -- everyone in the world remembers that it is gone
    local list = {}
    for key in gone do
        table.insert(list, key)
    end
    table.sort(list)
    for _, q in kit.players() do
        saves.set_data(q.id, "xc", string.sub(era .. ":" .. table.concat(list, ";"), 1, 8000))
    end
end

---------------------------------------------------------------- what the detector can feel

-- Things that stand closed or lie hidden. Another script adds a kind of place with one more function:
-- it returns a list of { key, pos, name }, without those p has opened already.
M.FINDS = {
    function(p)
        return host.chests(p)
    end,
}

-- All it can feel now, for p: { x, y, z, name, key }.
local function targets(p, mode, pos)
    local far, out = M.range(p, mode), {}
    local function add(x, y, z, name, key)
        local dx, dy, dz = x - pos.x, y - pos.y - 1, z - pos.z
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        if d <= far then
            table.insert(out, { x = x, y = y, z = z, d = d, near = 1 - d / far, name = name, key = key })
        end
    end
    if mode == "metals" or mode == "rare" then
        local names = if mode == "rare" then RARE else METALS
        for key, o in ores do
            if names[o.m] and math.abs(o.x - pos.x) <= far and math.abs(o.z - pos.z) <= far then
                add(o.x + 0.5, o.y + 0.5, o.z + 0.5, names[o.m], key)
            end
        end
    else
        for _, find in if mode == "chests" then M.FINDS else {} do
            for _, o in find(p) do
                add(o.pos.x, o.pos.y, o.pos.z, o.name, o.key)
            end
        end
        new_days()
        local cx, cz = pos.x // SQUARE, pos.z // SQUARE
        for dx = -2, 2 do
            for dz = -2, 2 do
                local c = cache_in(cx + dx, cz + dz)
                if c and c.chest == (mode == "chests") then
                    add(c.x + 0.5, c.y + 0.5, c.z + 0.5, if c.chest then "An old chest" else "Something buried", c.key)
                end
            end
        end
    end
    return out
end

local function open(p, skill)
    return not skill.needs or trees.rank(p, skill.needs) > 0
end

-- Stronger the closer it is, and stronger still when it is held toward it.
local function feel(p, s, e)
    local look = aim_at.of(p)
    local best, at = 0, nil
    for _, t in targets(p, s.mode, e.pos) do
        local dx, dy, dz = t.x - e.pos.x, t.y - e.pos.y - 1, t.z - e.pos.z
        local toward = if look and t.d > 1.5 then math.max(0, (dx * look.x + dy * look.y + dz * look.z) / t.d) else 1
        local v = t.near * (0.45 + 0.55 * toward)
        if v > best then
            best, at = v, t
        end
    end
    s.signal, s.at = best, at
    if at and at.d < 4 then -- it led here: what is found here now is its doing
        s.led[at.key] = { x = at.x, y = at.y, z = at.z, till = game.time() + 120 }
    end
    if at and buried[at.key] and at.d < 5 and s.told ~= at.key then
        s.told = at.key
        host.hint(p, "It lies right here, two blocks down. Dig!", 5)
    end
end

game.every(0.1, function()
    local now = game.time()
    for p, s in on do
        local e = s.tool == M.TOOLS.detector and not host.busy(p) and game.entity(p)
        if not e then
            s.signal, s.at = 0, nil
            continue
        end
        feel(p, s, e)
        if s.signal > 0.03 and now >= s.next then
            -- from one tick in a while to a rattle
            s.next = now + 0.1 + 1.3 * (1 - s.signal) ^ 1.6
            sound.to(p, "detector_tick", 0.2 + 0.5 * s.signal)
            if s.signal > 0.7 then
                game.shake(p, 0.05 + 0.12 * (s.signal - 0.7), 0.08)
            end
        end
    end
end)

-- Did the detector bring p to this place? Counts once.
local function led_to(p, x, y, z, near)
    local s = on[p]
    for key, l in s and s.led or {} do
        if l.till < game.time() then
            s.led[key] = nil
        elseif (l.x - x) ^ 2 + (l.y - y) ^ 2 + (l.z - z) ^ 2 <= near * near then
            s.led[key] = nil
            return true
        end
    end
    return false
end

-- Another way of finding: a chest was opened for the first time.
function M.opened(p, pos)
    trees.count(p, "explorer", "chests")
    if led_to(p, pos.x, pos.y, pos.z, 4) then
        trees.did(p, "explorer", "felt", 1, 10, pos)
    end
end

-- The rest of a vein is felt by another of its cells.
local function rest_of_vein(x, y, z)
    for dx = -1, 1 do
        for dy = -1, 1 do
            for dz = -1, 1 do
                if (dx ~= 0 or dy ~= 0 or dz ~= 0) and look(x + dx, y + dy, z + dz) then
                    return
                end
            end
        end
    end
end

local again, n_again = {}, 0 -- cells that were filled: looked at a moment later, when the edit is in the world
game.every(1, function()
    if n_again > 0 then
        local now = game.time()
        for i = n_again, math.max(1, n_again - 40), -1 do
            local c = again[i]
            if c[4] < now then
                look(c[1], c[2], c[3])
                again[i] = again[n_again]
                again[n_again] = nil
                n_again -= 1
            end
        end
    end
end)

-- A cell was filled.
function M.laid(x, y, z)
    if n_seen > 0 and n_again < 4000 then
        n_again += 1
        again[n_again] = { x, y, z, game.time() + 1 }
    end
end

-- A block is gone. p: who dug it, or nil.
function M.dug(p, x, y, z)
    local key = key_of(x, y, z)
    local o = ores[key]
    if o then
        ores[key] = nil
        rest_of_vein(x, y, z)
    end
    if not p then
        return
    end
    for _, c in buried do
        if c and not gone[c.key] and c.x == x and c.y == y and c.z == z then
            dig_up(p, c)
            return
        end
    end
end

-- p dug an ore with their own hands.
function M.mined(p, x, y, z)
    if led_to(p, x + 0.5, y + 0.5, z + 0.5, 3) then
        trees.did(p, "explorer", "felt", 1, 6, { x = x + 0.5, y = y + 0.5, z = z + 0.5 })
    end
end

---------------------------------------------------------------- the skills

local function ping(p, s, e)
    local list = targets(p, s.mode, e.pos)
    if #list == 0 then
        return "Nothing to feel here"
    end
    table.sort(list, function(a, b)
        return a.d < b.d
    end)
    local shown = {}
    for _, t in list do
        local apart = true
        for _, o in shown do
            apart = apart and (o.x - t.x) ^ 2 + (o.y - t.y) ^ 2 + (o.z - t.z) ^ 2 > 9
        end
        if apart then
            table.insert(shown, t)
            local color = if s.mode == "metals" then "#ffb36b" elseif s.mode == "rare" then "#c99bff" else "#ffe27a"
            game.beam(p, { x = t.x, y = t.y, z = t.z }, { color = color .. "90", size = 3, seconds = 0.7, from_hand = true })
            game.ring({ x = t.x, y = t.y, z = t.z }, 0.7, { color = color, size = 5, seconds = 8 })
            game.float_text({ x = t.x, y = t.y + 0.4, z = t.z }, t.name .. "  " .. math.ceil(t.d) .. " m", { color = color, size = 26, seconds = 4, rise = 0.08 })
        end
        if #shown >= 5 then
            break
        end
    end
    game.ring(e.pos, 0.5, { to_radius = 7, color = "#8fd07a", size = 4, seconds = 0.6 })
    return nil
end

local function survey(p, e, aim)
    local long = 240 + 40 * trees.rank(p, "survey")
    map.survey(p, e.pos, aim, long, function(n)
        if game.entity(p) then
            host.hint(p, if n > 0 then "Drawn: " .. map.area(n) .. " of new land." else "All of that is on your map already.", 4)
            if n >= 20 then
                trees.did(p, "explorer", "surveys", 1, math.min(20, n // 12))
            end
        end
    end)
end

local WAYS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
local function way(from, x, z)
    return WAYS[math.floor(math.deg(math.atan2(x - from.x, -(z - from.z))) / 45 + 0.5) % 8 + 1]
end

local function read_land(p, e)
    local best, at = 250 + 100 * trees.rank(p, "path"), nil
    for _, o in map.unknown(p) do
        local d = math.sqrt((o.x - e.pos.x) ^ 2 + (o.z - e.pos.z) ^ 2)
        if d < best then
            best, at = d, o
        end
    end
    if not at then
        return "Nothing within " .. math.floor(best) .. " m that is not on your map"
    elseif not map.mark(p, at.x, at.z, at.t .. "?") then
        return "No room for another mark on your map"
    end
    host.hint(p, at.t .. ", " .. math.floor(best / 10 + 0.5) * 10 .. " m " .. way(e.pos, at.x, at.z) .. ". It is marked on your map.", 6)
    return nil
end

-- A key from 1 to 5, or a click. True when it was this script's.
function M.use(p, k, aim, eye)
    local s = on[p]
    local tool, e = s and s.tool, game.entity(p)
    local skill = tool and tool.skills[k]
    if not skill or not e then
        return tool ~= nil
    end
    local now = game.time()
    local why
    if not open(p, skill) then
        why = skill.name .. " opens with " .. trees.CHOICE[skill.needs].name .. " in the explorer's tree (T)"
    elseif (s.ready[skill.name] or 0) > now then
        why = skill.name .. ": ready in " .. math.ceil(s.ready[skill.name] - now) .. " s"
    elseif skill.mode then
        s.mode, s.signal, s.at, s.x = skill.mode, 0, nil, nil
        sound.to(p, "ui_click", 0.3)
        M.show(p)
        return true
    elseif skill.name == "Ping" then
        why = ping(p, s, e)
    elseif skill.name == "Survey" then
        if not map.can_see(p) then
            why = "Not from down here"
        else
            survey(p, e, aim)
        end
    elseif skill.name == "Mark" then
        local hit = game.raycast(eye, aim, 300)
        if not hit then
            why = "Look at the ground you want to mark"
        elseif not map.mark(p, hit.point.x, hit.point.z) then
            why = "No room for another mark on your map"
        else
            host.hint(p, "Marked on your map.", 2)
        end
    else
        why = read_land(p, e)
    end
    if why then
        host.hint(p, why .. ".", 2.5)
        sound.to(p, "ui_error", 0.12)
        return true
    end
    local cd = skill.cd * (1 - 0.06 * trees.rank(p, "quick"))
    s.ready[skill.name], s.full = now + cd, s.full or {}
    s.full[skill.name] = cd
    sound.at(if skill.name == "Ping" then "detector_ping" else "equip", e.pos, 0.4)
    moves.swing(p, if skill.name == "Mark" then "use" else "cast")
    M.show(p)
    return true
end

function M.click(p, aim, eye)
    if map_out(p) then
        host.open_map(p)
    elseif M.tool_of(p) then
        M.use(p, 5, aim, eye)
    end
end

---------------------------------------------------------------- the bar

-- Draws the tool's skills. `more`: a line of what else is on the player. False: no such tool is out.
function M.show(p, more)
    local s = on[p]
    local tool, e = s and s.tool, game.entity(p)
    if not tool or not e then
        return false
    end
    local now = game.time()
    for k = 1, 5 do
        local skill = tool.skills[k]
        if skill then
            local left, can = math.max(0, (s.ready[skill.name] or 0) - now), open(p, skill)
            left = if skill.cd and skill.cd > 2 then left else 0
            local tip = skill.name .. "\n" .. skill.tip .. (if can then "" else "\nOpens with " .. trees.CHOICE[skill.needs].name .. " in the explorer's tree (T)")
            game.ui_set(p, "k" .. k, {
                icon = skill.icon, on = skill.mode ~= nil and skill.mode == s.mode, tip = tip,
                count = if left > 0.2 then math.ceil(left) else nil, left = if left > 0.2 then 1 - left / s.full[skill.name] else nil, dim = left > 0.2 or not can,
            })
        else
            game.ui_set(p, "k" .. k, nil)
        end
        game.ui_set(p, "k" .. k .. "_c", "#3A3A44B0")
    end
    game.ui_set(p, "elements", nil)
    game.ui_set(p, "cls", tool.name)
    game.ui_set(p, "pow_c", tool.colour)
    local line
    if tool == M.TOOLS.detector then
        local n = math.floor(100 * s.signal)
        game.ui_set(p, "pow", n)
        game.ui_set(p, "pow_t", "Signal " .. n .. "%")
        -- a prospector knows by the sound what it is
        line = if s.at and s.signal > 0.25 and (s.mode == "chests" or trees.rank(p, "prospect") > 0) then s.at.name else nil
    else
        local now_at = now // 2
        if s.asked ~= now_at then
            s.asked = now_at
            local x, z, d = map.nearest_new(p, e.pos)
            s.new = if x then "New land: " .. d .. " m " .. way(e.pos, x, z) else nil
        end
        game.ui_set(p, "pow", 100)
        game.ui_set(p, "pow_t", map.size(p))
        line = s.new
    end
    game.ui_set(p, "buffs", if line and more then line .. "    " .. more else line or more)
    return true
end

---------------------------------------------------------------- coming and going

function M.enter(p)
    new_days()
    local of_era, list = string.match(saves.data(p, "xc") or "", "^(%d+):(.*)$")
    if tonumber(of_era) == era then
        for key in string.gmatch(list, "%-?%d+,%-?%d+") do
            gone[key] = true
        end
    end
end

function M.forget(p)
    on[p] = nil
end

function M.clear()
    for _, t in { seen, ores, buried, gone } do
        table.clear(t)
    end
    table.clear(again)
    n_seen, n_again, era = 0, 0, 0
end

return M
