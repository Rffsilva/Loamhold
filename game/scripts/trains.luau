-- Trains between the towns: a station in each, one line of rails between two of them, and one train that
-- goes back and forth. It carries what the players let each town send, down to what it keeps, and takes riders (E).
-- world: none
--
-- A line belongs to the town that laid it (`t.lines`): { x, z of the other station, corners, heights every
-- KNOT metres }. The way is looked for a few steps a tick (`searches`). Where the train is comes from sums alone
-- (`s`, metres along the way), so it runs with nobody near; rails and wagons are put there when a player is.

local sound = require("sound")
local kit = require("kit/core")
local lands = require("lands")
local bag = require("bag")
local land = require("land")
local roads = require("roads")
local walk = require("walk")
local town = require("town")
local M = {}

local KNOT = 4 -- metres between two heights; one step up or down at most
local COST = { planks = 0.1, stone = 0.1 } -- a metre
local LONGEST = 16000 -- a land is about 7.5 km across, and the towns at the ends of a line lie in two of them
local MOST = 4 -- lines of one station: one on each side
local SPEED, REST = 25, 16 -- metres a second (twice a horse), seconds at a station
local LOAD, MORE = 120, 40 -- of all goods together, one way, and so many more for each kilometre
local SEEN = 220 -- rails and wagons are there for players this near
local DRY = 2 -- rails are never lower than this: the sea is
local COARSE, CLOSE = 32, 200 -- on a long way only every so many metres are looked at first, but all of it this near its ends
local LOOKS = 36 -- at the ground in a tick: each takes the engine a third of a millisecond
local SIDES = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
local KEEPS = { 400, 250, 100, 50 } -- what a click goes through, then "nothing goes"
local FIRST = 11 -- the nose stops so far from the first station, with the train beside it
local TRAIN = { { model = "tn_loco", back = 0 }, { model = "tn_car", back = 3.6, seats = true, up = 1.22 }, { model = "tn_wagon", back = 6.9 } }
M.COST, M.LOAD = COST, LOAD

local num, read = bag.num, bag.read

local host = {}
function M.setup(h)
    host = h
end

local function station(t)
    for _, b in t.builds do
        if b.kind == "station" and b.done then
            return b
        end
    end
    return nil
end
M.station = station

-- The town whose station stands at a corner.
local function town_at(x, z)
    for _, t in town.towns do
        local b = station(t)
        if b and b.x == x and b.z == z then
            return t, b
        end
    end
    return nil
end

---------------------------------------------------------------- the way

-- Where a line begins on a side of a station: in the middle of the edge.
local function mouth(b, side)
    local d = SIDES[side]
    return b.x + 3 + d[1] * 4, b.z + 3 + d[2] * 4
end

-- The surveyors work in pieces: `look` goes on with them each tick.
local looks = 0
local function ground(x, z)
    looks += 1
    if looks > LOOKS then
        coroutine.yield()
        looks = 1
    end
    return game.ground(x + 0.5, z + 0.5)
end

-- The lowest a rail may lie at a place: over the water, if there is some.
local function dry(x, z, g)
    if lands.wet(x + 0.5, z + 0.5, g) then
        local y = math.max(DRY, math.floor(g) + 1)
        while game.voxel({ x = x + 0.5, y = y - 0.5, z = z + 0.5 }) == "water" and y < g + 12 do
            y += 1
        end
        return y + 1
    end
    return DRY
end

-- What it costs to pass a place, in metres; nil: no way through. Heights are remembered while a way is looked for.
local function toll(q, x, z)
    local k = x .. "," .. z
    local c = q.seen[k]
    if c == nil then
        local g = ground(x, z)
        c = false
        if g and not town.avoid(x + 0.5, z + 0.5, 3) then
            c = { g = g, more = if lands.wet(x + 0.5, z + 0.5, g) then 1.5 else 0 }
            for dx = -2, 2, 2 do
                for dz = -2, 2, 2 do
                    local b = town.building_at(x + dx, z + dz)
                    if b and ((b ~= q.s and b ~= q.e) or (dx == 0 and dz == 0)) then
                        c = false
                        break
                    end
                end
                if not c then
                    break
                end
            end
            if c and (land.changed(x, math.floor(g), z) or land.changed(x, math.floor(g) - 1, z)) then
                c = false -- a player built or dug here
            end
        end
        q.seen[k] = c
    end
    return c
end

local function length(way)
    local n = 0
    for i = 2, #way do
        n += math.abs(way[i][1] - way[i - 1][1]) + math.abs(way[i][2] - way[i - 1][2])
    end
    return n
end

-- The cost of a way through corners, or nil and where it is shut (which piece, how far
-- along it). Gives up beyond `best`. closely: at every knot, also in the middle.
local function price_of(q, way, best, closely)
    local sum, last = 0, nil
    local done, all = 0, length(way)
    for i = 2, #way do
        local a, b = way[i - 1], way[i]
        local long = math.abs(b[1] - a[1]) + math.abs(b[2] - a[2])
        local dx, dz = math.sign(b[1] - a[1]), math.sign(b[2] - a[2])
        local s = 0
        while s <= long do
            local far = math.min(done + s, all - done - s)
            local step = if closely or far < CLOSE then KNOT else math.min(COARSE, far - CLOSE + KNOT) // KNOT * KNOT
            local c = toll(q, a[1] + dx * s, a[2] + dz * s)
            if not c then
                return nil, i, s
            end
            local g = math.max(c.g, DRY)
            sum += step + c.more * step + (if last then math.abs(g - last) * 1.5 else 0)
            last = g
            if sum > best then
                return nil
            end
            s += step
        end
        done += long
        sum += 6 -- a corner
    end
    return sum
end

-- No turning on the spot, no empty pieces.
local function tidy(way)
    local out = { way[1] }
    for i = 2, #way do
        local a, b = out[#out], way[i]
        if a[1] ~= b[1] or a[2] ~= b[2] then
            local p = out[#out - 1]
            if p then
                local dx, dz = math.sign(a[1] - p[1]), math.sign(a[2] - p[2])
                local ex, ez = math.sign(b[1] - a[1]), math.sign(b[2] - a[2])
                if dx == -ex and dz == -ez then
                    return nil
                elseif dx == ex and dz == ez then
                    table.remove(out)
                end
            end
            table.insert(out, b)
        end
    end
    return out
end

local function side_free(b, side)
    for _, t in town.towns do
        for _, l in t.lines or {} do
            if (l.from == b and l.sa == side) or (l.to == b and l.sb == side) then
                return false
            end
        end
    end
    return true
end

-- Every way worth a look between two stations, the shortest first.
local OUT = 12
local function ways(a, b)
    local list, had = {}, {}
    for sa = 1, 4 do
        for sb = 1, 4 do
            if side_free(a, sa) and side_free(b, sb) then
                local ax, az = mouth(a, sa)
                local bx, bz = mouth(b, sb)
                local px, pz = ax + SIDES[sa][1] * OUT, az + SIDES[sa][2] * OUT
                local qx, qz = bx + SIDES[sb][1] * OUT, bz + SIDES[sb][2] * OUT
                local function add(...)
                    local way = tidy({ { ax, az }, { px, pz }, ... })
                    local name = ""
                    for _, c in way or {} do
                        name ..= c[1] .. "," .. c[2] .. " "
                    end
                    if way and not had[name] then
                        had[name] = true
                        table.insert(list, { way = way, long = length(way), sa = sa, sb = sb })
                    end
                end
                add({ px, qz }, { qx, qz }, { bx, bz })
                add({ qx, pz }, { qx, qz }, { bx, bz })
                for k = -2, 8 do
                    local mx, mz = math.floor(px + (qx - px) * k / 6), math.floor(pz + (qz - pz) * k / 6)
                    add({ mx, pz }, { mx, qz }, { qx, qz }, { bx, bz })
                    add({ px, mz }, { qx, mz }, { qx, qz }, { bx, bz })
                end
                if math.abs(qx - px) + math.abs(qz - pz) > 1500 then -- a long one may go round a hill or a bay
                    for _, o in { -900, -400, -120, 120, 400, 900 } do
                        add({ px + o, pz }, { px + o, qz }, { qx, qz }, { bx, bz })
                        add({ px, pz + o }, { qx, pz + o }, { qx, qz }, { bx, bz })
                    end
                end
            end
        end
    end
    table.sort(list, function(x, y)
        return x.long < y.long
    end)
    return list
end

-- The heights along a way: like the land, never steeper than a step a knot, from floor to floor.
local function heights(way, ya, yb)
    local long = length(way)
    local n = math.ceil(long / KNOT)
    local raw, least, i, done = {}, {}, 2, 0
    for k = 0, n do
        local s = math.min(k * KNOT, long)
        while i < #way and s > done + math.abs(way[i][1] - way[i - 1][1]) + math.abs(way[i][2] - way[i - 1][2]) do
            done += math.abs(way[i][1] - way[i - 1][1]) + math.abs(way[i][2] - way[i - 1][2])
            i += 1
        end
        local a, b = way[i - 1], way[i]
        local x, z = a[1] + math.sign(b[1] - a[1]) * (s - done), a[2] + math.sign(b[2] - a[2]) * (s - done)
        local g = ground(x, z) or DRY
        least[k] = dry(x, z, g)
        raw[k] = math.max(least[k], math.round(g))
    end
    -- up to a bridge in time, and down from it
    for k = 1, n do
        least[k] = math.max(least[k], least[k - 1] - 1)
    end
    for k = n - 1, 0, -1 do
        least[k] = math.max(least[k], least[k + 1] - 1)
    end
    local h = {}
    for k = 0, n do
        local sum, m = 0, 0
        for d = -3, 3 do
            local r = raw[k + d]
            if r then
                sum, m = sum + r, m + 1
            end
        end
        h[k] = math.max(least[k], math.round(sum / m))
    end
    if math.abs(ya - yb) > n then
        return nil
    end
    h[0], h[n] = ya, yb
    for k = 1, n - 1 do
        h[k] = math.clamp(h[k], math.max(h[k - 1] - 1, yb - (n - k)), math.min(h[k - 1] + 1, yb + (n - k)))
    end
    return h, n
end

-- Fill in what follows from the corners and heights.
local function survey(l)
    l.long = length(l.way)
    l.cum = { 0 }
    for i = 2, #l.way do
        l.cum[i] = l.cum[i - 1] + math.abs(l.way[i][1] - l.way[i - 1][1]) + math.abs(l.way[i][2] - l.way[i - 1][2])
    end
    l.n = math.ceil(l.long / KNOT)
    l.laid = {}
end

-- A place on the rails, s metres from the start: position (the middle of the track), and the way it goes.
local function on_line(l, s)
    s = math.clamp(s, 0, l.long)
    local i = 2
    while i < #l.way and s > l.cum[i] do
        i += 1
    end
    local a, b = l.way[i - 1], l.way[i]
    local dx, dz = math.sign(b[1] - a[1]), math.sign(b[2] - a[2])
    local d = s - l.cum[i - 1]
    local k = math.min(l.n - 1, s // KNOT)
    local h0, h1 = l.h[k], l.h[k + 1]
    local part = (s - k * KNOT) / math.max(0.01, math.min(KNOT, l.long - k * KNOT))
    return { x = a[1] + dx * d + 0.5, y = h0 + (h1 - h0) * math.min(1, part), z = a[2] + dz * d + 0.5 }, dx, dz
end

---------------------------------------------------------------- rails

-- The piece from knot k to the next: earth away, a bed, two rails, sleepers, and something to stand on.
-- Metres in a row at one height are one box each: a line through two lands has thousands of pieces, and
-- the world has room for 200,000 changes.
local function lay(l, k)
    if l.laid[k] then
        return
    end
    l.laid[k] = true
    local list = {}
    local function box(x0, y0, z0, x1, y1, z1, fill)
        table.insert(list, { min = { math.min(x0, x1), y0, math.min(z0, z1) }, max = { math.max(x0, x1), y1, math.max(z0, z1) }, material = fill })
    end
    local last = math.min(l.long, (k + 1) * KNOT)
    local runs = {}
    for s = k * KNOT, last - 1 do
        local p, dx, dz = on_line(l, s + 0.5)
        local x, z = math.floor(p.x), math.floor(p.z)
        local y = math.floor(p.y * 4 + 0.5) / 4
        local g = game.ground(x + 0.5, z + 0.5) or y
        roads.lift(x, z, true)
        walk.changed(x - 2, z - 2, x + 2, z + 2)
        local r = runs[#runs]
        if r and r.y == y and r.dx == dx and r.dz == dz then
            r.x0, r.z0, r.x1, r.z1 = math.min(r.x0, x), math.min(r.z0, z), math.max(r.x1, x), math.max(r.z1, z)
            r.low, r.high = math.min(r.low, g), math.max(r.high, g)
        else
            r = { x0 = x, z0 = z, x1 = x, z1 = z, y = y, dx = dx, dz = dz, low = g, high = g, at = {} }
            table.insert(runs, r)
        end
        table.insert(r.at, { x, z, s, g })
    end
    for _, r in runs do
        local y, ax, az = r.y, math.abs(r.dz), math.abs(r.dx) -- (across)
        local up = if r.high - y > 7 then 4 else math.max(4, math.ceil(r.high - y) + 12)
        box(r.x0 - ax * 2, y, r.z0 - az * 2, r.x1 + 1 + ax * 2, y + up, r.z1 + 1 + az * 2, nil)
        box(r.x0 - ax, y - 0.5, r.z0 - az, r.x1 + 1 + ax, y, r.z1 + 1 + az, "lib_stone_dark")
        if r.low < y - 0.5 and y - r.low <= 3 then
            box(r.x0 - ax, r.low - 1, r.z0 - az, r.x1 + 1 + ax, y - 0.5, r.z1 + 1 + az, "dirt")
        end
    end
    for _, r in runs do -- (after the earth is moved, so nothing cuts them off again)
        local y, ax, az = r.y, math.abs(r.dz), math.abs(r.dx)
        for _, c in r.at do
            local x, z, s, g = c[1], c[2], c[3], c[4]
            if y - r.low > 3 and s % 8 == 0 then
                box(x - ax, g - 2, z - az, x + 1 + ax, y - 0.5, z + 1 + az, "lib_stone")
            end
            box(x - ax * 0.75 + (1 - ax) * 0.25, y, z - az * 0.75 + (1 - az) * 0.25, x + 1 + ax * 0.75 - (1 - ax) * 0.25, y + 0.125, z + 1 + az * 0.75 - (1 - az) * 0.25, "lib_wood_dark")
        end
        for _, side in { -0.5, 1.375 } do
            box(r.x0 + ax * side, y + 0.125, r.z0 + az * side, (if ax == 1 then r.x0 + side + 0.125 else r.x1 + 1), y + 0.25, (if az == 1 then r.z0 + side + 0.125 else r.z1 + 1), "lib_iron")
        end
    end
    game.edits(list)
end

-- The rails go, the bed stays.
local function unlay(l)
    for k in l.laid do
        local list = {}
        for s = k * KNOT, math.min(l.long, (k + 1) * KNOT) - 1 do
            local p, dx, dz = on_line(l, s + 0.5)
            local x, z, y = math.floor(p.x), math.floor(p.z), math.floor(p.y * 4 + 0.5) / 4
            local ax, az = math.abs(dz), math.abs(dx)
            table.insert(list, { min = { x - ax, y, z - az }, max = { x + 1 + ax, y + 0.25, z + 1 + az } })
        end
        game.edits(list)
    end
    l.laid = {}
end

---------------------------------------------------------------- trade

-- What a town lets go: down to t.send[res] stays. Its own treat goes from the start: that is what the others want.
local function sends(t)
    if not t.send then
        t.send = {}
        local own = town.own_treat(t)
        if own then
            t.send[own] = 100
        end
    end
    return t.send
end
M.sends = sends

function M.goods()
    local out = {}
    for _, res in town.KINDS do
        if res ~= "horses" then
            table.insert(out, res)
        end
    end
    return out
end

-- The next choice for a good: keep 400, 250, 100, 50, nothing goes.
function M.next_choice(t, res)
    local s = sends(t)
    local i = s[res] and table.find(KEEPS, s[res]) or 0
    s[res] = KEEPS[i + 1]
    t.dirty = true
end

-- What goes on the train in a town for the other one: the greatest surplus first, no more than fits there.
local function load_up(t, other, long)
    local out, left = {}, LOAD + math.floor(MORE * long / 1000)
    local list = {}
    for res, keep in sends(t) do
        local n = math.floor(math.min((t.stock[res] or 0) - keep, town.room(other, res)))
        if n >= 1 then
            table.insert(list, { res, n })
        end
    end
    table.sort(list, function(a, b)
        return if a[2] ~= b[2] then a[2] > b[2] else a[1] < b[1]
    end)
    for i, q in list do
        local n = math.min(q[2], math.ceil(left / math.min(3, #list - i + 1)))
        if n >= 1 then
            out[q[1]] = n
            left -= n
            t.stock[q[1]] -= n
        end
    end
    t.dirty = true
    return out
end

local function unload(l, t)
    local some = {}
    for res, n in l.cargo do
        local fits = math.min(n, town.room(t, res))
        t.stock[res] += fits
        if fits >= 1 then
            some[res] = math.floor(fits)
        end
    end
    l.cargo = {}
    t.dirty = true
    return some
end

local function told(goods)
    return if next(goods) then town.cost_text(goods) else "nothing"
end

---------------------------------------------------------------- laying a line

local searches = {} -- { a, b, list, best, seen, p, won, job }

function M.linked(a, b)
    for _, l in a.lines or {} do
        if l.b == b then
            return l
        end
    end
    for _, l in b.lines or {} do
        if l.b == a then
            return l
        end
    end
    return nil
end

function M.metres(a, b)
    local s, e = station(a), station(b)
    return s and e and math.abs(s.x - e.x) + math.abs(s.z - e.z)
end

-- Look for a way from a town's station to another's, pay and lay it. Returns why not, or nil: the answer comes soon.
function M.connect(p, a, b)
    local s, e = station(a), station(b)
    if not s or not e then
        return "Both towns need a station"
    elseif M.linked(a, b) then
        return "There is a line already"
    elseif #searches > 0 then
        return "The surveyors are still out: a moment"
    end
    local far = M.metres(a, b)
    if far > LONGEST then
        return "Too far: a line is at most " .. LONGEST // 1000 .. " km"
    end
    local why = town.lacks(a, COST, far)
    if why then
        return why
    end
    table.insert(searches, { a = a, b = b, s = s, e = e, list = ways(s, e), best = math.huge, seen = {}, p = p })
    return nil
end

local function note(p, text)
    if game.entity(p) then
        host.note(p, text, 7)
    end
end

local function found_way(q)
    if not station(q.a) or not station(q.b) then
        return
    elseif not q.won then
        note(q.p, "No way for rails: something stands before every side of a station")
        return
    end
    local l = { way = q.won.way, sa = q.won.sa, sb = q.won.sb, bx = q.e.x, bz = q.e.z, from = q.s, to = q.e, b = q.b, a = q.a, cargo = {}, s = FIRST, dir = 1, rest = game.time() + REST }
    survey(l)
    l.h = heights(l.way, q.s.y, q.e.y)
    if not l.h or l.long > LONGEST then
        note(q.p, if l.h then "Too far: a line is at most " .. LONGEST // 1000 .. " km" else "Too steep: the towns lie too far above each other")
        return
    end
    local why = town.lacks(q.a, COST, l.long)
    if why then
        note(q.p, "The way is " .. l.long .. " m. " .. why)
        return
    end
    town.pay(q.a, COST, l.long)
    q.a.lines = q.a.lines or {}
    table.insert(q.a.lines, l)
    q.a.dirty = true
    town.credit(q.a, "line", 1)
    l.cargo = load_up(q.a, q.b, l.long)
    note(q.p, l.long .. " m of rails to the " .. string.lower(town.title(q.b)) .. ". The first train leaves soon")
    sound.at("jingle_win", town.middle_of(q.s), 0.3)
end

-- Something stands on the way between the places looked at: a ruin, a town, a camp. A little round each,
-- or nil when that does not help.
local function round(q, c)
    local way = c.way
    for _ = 1, 16 do
        local sum, i, s = price_of(q, way, math.huge, true)
        if sum then
            return { way = way, long = length(way), sa = c.sa, sb = c.sb }
        end
        local a, b = way[i - 1], way[i]
        local dx, dz = math.sign(b[1] - a[1]), math.sign(b[2] - a[2])
        local all = math.abs(b[1] - a[1]) + math.abs(b[2] - a[2])
        local best, least = nil, math.huge
        for _, before in { 12, 40 } do
            for _, on in { 28, 64, 140 } do
                for _, side in { 16, -16, 36, -36, 80, -80 } do
                    local from, to = s - before, s + on
                    if from >= 0 and to <= all then
                        local ox, oz = dz * side, dx * side
                        local p1, p2 = { a[1] + dx * from, a[2] + dz * from }, { a[1] + dx * to, a[2] + dz * to }
                        local jog = { p1, { p1[1] + ox, p1[2] + oz }, { p2[1] + ox, p2[2] + oz }, p2 }
                        local cost = price_of(q, jog, least, true)
                        if cost and cost < least then
                            best, least = jog, cost
                        end
                    end
                end
            end
        end
        if not best then
            return nil
        end
        local list = {}
        for k, p in way do
            if k == i then
                for _, o in best do
                    table.insert(list, o)
                end
            end
            table.insert(list, p)
        end
        way = tidy(list)
        if not way then
            return nil
        end
    end
    return nil
end

-- The cheapest way there is; the ones that are longer than the best one costs are not looked at.
local TRIES = 120 -- ways of a long line that are looked at, at most
local function survey_all(q)
    local good = {}
    for i, c in q.list do
        if c.long >= q.best or (c.long > 1500 and i > TRIES and good[1]) then
            break
        end
        local sum = price_of(q, c.way, q.best * 1.1, false)
        if sum then
            q.best = math.min(q.best, sum)
            table.insert(good, { sum, c })
        end
    end
    table.sort(good, function(a, b)
        return a[1] < b[1]
    end)
    for n = 1, math.min(6, #good) do
        q.won = round(q, good[n][2])
        if q.won then
            break
        end
    end
    found_way(q)
end

local function look(q)
    q.job = q.job or coroutine.create(survey_all)
    looks = 0
    local ok, err = coroutine.resume(q.job, q)
    if not ok or coroutine.status(q.job) == "dead" then
        table.remove(searches, table.find(searches, q))
    end
    if not ok then
        error(err)
    end
end

---------------------------------------------------------------- the train

local function hide_train(l)
    for _, id in l.cars or {} do
        for _, p in kit.players() do
            local seat = game.seat(p.id)
            if seat and seat.on == id then
                game.stand(p.id)
            end
        end
        if game.entity(id) then
            game.remove(id)
        end
    end
    l.cars = nil
end

local function gone(l)
    hide_train(l)
    unlay(l)
end

-- Where a car is: the train's nose is at l.s, the others behind it (as it goes to b; on the way back it pushes).
local function car_place(l, back)
    local s = l.s - back - 1.6
    local p = on_line(l, s)
    if s < 0 then -- the tail stands in the station
        local _, dx, dz = on_line(l, 0)
        p.x, p.z = p.x + dx * s, p.z + dz * s
    end
    local f, r = on_line(l, math.max(0, s) + 1.4), on_line(l, math.max(0, s) - 1.4)
    if f.x == r.x and f.z == r.z then
        return p, 0
    end
    return { x = p.x, y = p.y + 0.25, z = p.z }, math.deg(math.atan2(f.z - r.z, f.x - r.x))
end

local function arrive(l, now)
    local at, other = if l.dir == 1 then l.b else l.a, if l.dir == 1 then l.a else l.b
    local brought = unload(l, at)
    l.cargo = load_up(at, other, l.long)
    l.dir, l.rest = -l.dir, now + REST
    if next(brought) then
        town.tell(at, "The train brings " .. told(brought) .. " from the " .. string.lower(town.title(other)), 6)
    end
    sound.at("horn", town.middle_of(if l.dir == -1 then l.to else l.from), 0.2)
end

local function run(l, dt, now, players)
    if now >= l.rest then
        local left = if l.dir == 1 then l.long - l.s else l.s - FIRST
        local since = if l.dir == 1 then l.s - FIRST else l.long - l.s
        local v = math.clamp(math.min(left, math.max(0, since)) * 0.35 + 1.2, 1.2, SPEED)
        l.s += l.dir * math.min(left, v * dt)
        l.v = v
        if left <= v * dt then
            l.v = 0
            arrive(l, now)
        end
    end
    local p = on_line(l, l.s)
    local near = false
    for _, q in players do
        near = near or (q.pos.x - p.x) ^ 2 + (q.pos.z - p.z) ^ 2 < SEEN * SEEN
    end
    if near and not l.cars then
        l.cars = {}
        for i, c in TRAIN do
            local at, yaw = car_place(l, c.back)
            local id = game.spawn({ kind = if c.seats then "train" else "train_part", name = if c.seats then "Train" else "", pos = at, yaw = yaw, model = c.model, size = { x = 2.6, y = 2, z = 1.8 }, hover = c.seats })
            if c.seats then
                game.set_body(id, { mass = 4000, gravity = 0, fixed = true })
            end
            l.cars[i] = id
        end
    elseif l.cars and not near then
        hide_train(l)
    end
    if l.cars then
        for i, c in TRAIN do
            local at, yaw = car_place(l, c.back)
            at.y += c.up or 0 -- (a thing with a body is placed by its middle)
            if game.entity(l.cars[i]) then
                game.move(l.cars[i], at, yaw)
            end
        end
    end
end

-- E on the carriage: in, or out again. Returns true if that was it.
-- Whose carriage a player looks at from near: its thin sides let an aimed line through, so nearness and direction count.
local function near_car(p, hit)
    local aim, eye = game.aim(p)
    local best, far = nil, 3.6
    for _, id in game.near(eye, 6, "train") do
        local e = game.entity(id)
        if e then
            local dx, dy, dz = e.pos.x - eye.x, e.pos.y - eye.y, e.pos.z - eye.z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d < far and (dx * aim.x + dy * aim.y + dz * aim.z) > d * 0.7 and not (hit and hit.distance < d - 1.3) then
                best, far = id, d
            end
        end
    end
    return best
end

function M.ride(p, hit)
    if game.seat(p) then
        game.stand(p)
        return true
    end
    local id = near_car(p, hit)
    if not id then
        return false
    end
    local taken = {}
    for _, q in kit.players() do
        local s = game.seat(q.id)
        if s and s.on == id then
            taken[math.round(s.at.x or s.at[1] or 0)] = true
        end
    end
    game.sit(p, id, { at = { if taken[0] then -0.9 else 0, 0.55, 0 }, drive = false })
    host.note(p, "E: get off. The train goes back and forth by itself", 4)
    return true
end

---------------------------------------------------------------- saving

local TEXT, PARTS = 290, 7
-- One text a line (cut in pieces): the other station (3 + 3), its sides, how many corners, them (3 + 3 each), then a step for each knot.
function M.write(t, set)
    for i = 1, MOST do
        local l = (t.lines or {})[i]
        local text
        if l then
            local list = { num(l.bx + 100000, 3), num(l.bz + 100000, 3), num(l.sa, 1), num(l.sb, 1), num(#l.way, 1), num(l.h[0] + 64, 2) }
            for _, c in l.way do
                table.insert(list, num(c[1] + 100000, 3) .. num(c[2] + 100000, 3))
            end
            for k = 1, l.n, 3 do -- three steps in a letter: down, level, up
                local n = 0
                for d = 2, 0, -1 do
                    n = n * 3 + (if k + d <= l.n then l.h[k + d] - l.h[k + d - 1] + 1 else 1)
                end
                table.insert(list, num(n, 1))
            end
            text = table.concat(list)
        end
        set("tk" .. i, text and string.sub(text, 1, TEXT))
        for n = 1, PARTS do -- (a long one takes more than one text)
            local part = text and string.sub(text, n * TEXT + 1, (n + 1) * TEXT) or ""
            set("tk" .. i .. "_" .. n, if part ~= "" then part else nil)
        end
    end
    local list = {}
    for i, res in town.KINDS do
        local keep = t.send and t.send[res]
        if keep then
            table.insert(list, num(i, 1) .. num(keep // 10, 1))
        end
    end
    set("tg", if t.send then "0" .. table.concat(list) else nil)
end

function M.read(t, get)
    t.lines = {}
    for i = 1, MOST do
        local text = get("tk" .. i)
        if text then
            for n = 1, PARTS do
                text ..= get("tk" .. i .. "_" .. n) or ""
            end
            local l = { bx = read(text, 1, 3) - 100000, bz = read(text, 4, 3) - 100000, sa = read(text, 7, 1), sb = read(text, 8, 1), way = {}, h = { [0] = read(text, 10, 2) - 64 }, cargo = {}, s = FIRST, dir = 1, rest = 0, a = t }
            local at = 12
            for _ = 1, read(text, 9, 1) do
                table.insert(l.way, { read(text, at, 3) - 100000, read(text, at + 3, 3) - 100000 })
                at += 6
            end
            survey(l)
            for k = 1, l.n, 3 do
                local n = read(text, at, 1)
                at += 1
                for d = 0, 2 do
                    if k + d <= l.n then
                        l.h[k + d] = l.h[k + d - 1] + n % 3 - 1
                        n //= 3
                    end
                end
            end
            table.insert(t.lines, l)
        end
    end
    local text = get("tg")
    if text then
        t.send = {}
        for at = 2, #text - 1, 2 do
            local res = town.KINDS[read(text, at, 1)]
            if res then
                t.send[res] = read(text, at + 1, 1) * 10
            end
        end
    end
end

-- A town leaves the world: its trains with it. (The land goes too, so the rails are left as they are.)
function M.drop(t)
    for _, o in town.towns do
        for _, l in o.lines or {} do
            if l.a == t or l.b == t then
                hide_train(l)
                l.b, l.from, l.to = nil, nil, nil
                l.laid = {}
            end
        end
    end
end
town.trains = M

-- How the lines of a town stand, for its station.
function M.news(t)
    local out = {}
    for _, o in town.towns do
        for _, l in o.lines or {} do
            if l.b and (l.a == t or l.b == t) then
                local other = if l.a == t then l.b else l.a
                table.insert(out, town.title(other) .. ", " .. l.long .. " m, brings " .. told(if (l.dir == 1) == (l.b == t) then l.cargo else {}))
            end
        end
    end
    return if #out > 0 then table.concat(out, ". ") else nil
end

---------------------------------------------------------------- every tick

game.on("tick", function(dt)
    if searches[1] then
        look(searches[1])
    end
    local now, players = game.time(), nil
    for _, t in town.towns do
        if not t.lines or not t.lines[1] or t.loading then
            continue
        end
        players = players or kit.players()
        for i = #t.lines, 1, -1 do
            local l = t.lines[i]
            if not l.b or not l.from or l.from.gone or l.to.gone then
                -- it waits for the other town, or a station is gone
                if (l.from and l.from.gone) or (l.to and l.to.gone) then
                    gone(l)
                    table.remove(t.lines, i)
                    t.dirty = true
                    continue
                end
                local b, at = town_at(l.bx, l.bz)
                if not b or b.loading or not station(t) then
                    continue
                end
                l.b, l.to, l.from = b, at, station(t)
                l.rest = now + REST
            end
            run(l, dt or 1 / 30, now, players)
        end
    end
end)

-- The pieces of a line within SEEN of a place, the nearest of each straight part first.
local function near_pieces(l, pos, each)
    for i = 2, #l.way do
        local a, b = l.way[i - 1], l.way[i]
        local dx, dz, long = math.sign(b[1] - a[1]), math.sign(b[2] - a[2]), l.cum[i] - l.cum[i - 1]
        local along = (pos.x - a[1]) * dx + (pos.z - a[2]) * dz
        local aside = math.abs((pos.x - a[1]) * dz - (pos.z - a[2]) * dx)
        if aside < SEEN and along > -SEEN and along < long + SEEN then
            local reach = math.sqrt(SEEN * SEEN - aside * aside)
            local from, to = (l.cum[i - 1] + math.max(0, along - reach)) // KNOT, math.min(l.n - 1, (l.cum[i - 1] + math.min(long, along + reach)) // KNOT)
            local mid = math.clamp((l.cum[i - 1] + along) // KNOT, from, to)
            for d = 0, to - from do
                if mid + d <= to then
                    each(mid + d)
                end
                if d > 0 and mid - d >= from then
                    each(mid - d)
                end
            end
        end
    end
end

-- Rails appear where someone comes near, a few pieces at a time.
game.every(0.1, function()
    if land.waiting() > 0 then
        return
    end
    local players
    local laid = 0
    for _, t in town.towns do
        for _, l in t.lines or {} do
            if not l.b then
                continue
            end
            players = players or kit.players()
            for _, q in players do
                near_pieces(l, q.pos, function(k)
                    if not l.laid[k] and game.time_left() > 30 and laid < 8 then
                        laid += 1
                        lay(l, k)
                    end
                end)
            end
        end
    end
end)

return M
