-- Walking over whole 1 m blocks, for townsfolk and raiders. The engine's own
-- walkers (game.walk_to) do not find ways up a step of a whole block, so the
-- way is found here, on a map of one height per metre, and the walker is moved
-- along it. A walker is any table with an `id`.
-- world: none

local land = require("land")
local nodes = require("nodes")
local W = {}

-- What a building says of a cell: false (blocked), a height, or nil (the land).
local rule = function()
    return nil
end
-- How many times faster it goes on a cell (a road), or nil.
local quick = function()
    return nil
end
function W.setup(fn, roads)
    rule, quick = fn, roads or quick
end

---------------------------------------------------------------- the map

local OFF, ROW = 524288, 1048576 -- (whole metres as one number, as far out as the engine goes)
local map, seen_at, known = {}, {}, 0 -- heights of the land, when each was looked at, how many
local KEEP = 5 -- seconds a height is trusted
local MOST = 300000 -- heights kept
-- Looking at the land is slow (about 0.2 ms a place). All of it in one tick
-- would hold up the game, and every picture on the screen with it.
local AGAIN, NEW = 8, 40 -- in a tick: old heights looked at again (the others wait their turn), and new ones for finding ways
local again, new = 0, 0
local STAND_IN = { log = true, bush = true, water = true }

local function height(x, z)
    local h = rule(x, z) -- (buildings come and go: asked every time)
    if h ~= nil then
        return h
    end
    local key = (x + OFF) * ROW + z + OFF
    h = map[key]
    local now = game.time()
    if h == nil or (again > 0 and now > seen_at[key] + KEEP) then
        if h == nil then
            new += 1
            known += 1
        else
            again -= 1
        end
        h = nodes.ground(x + 0.5, z + 0.5) or false
        if h and (STAND_IN[land.name(x, h, z)] or h < 0) then
            h = false
        end
        map[key], seen_at[key] = h, now
    end
    return h
end
W.height = height

-- The land changed here (a building went up or came down).
function W.changed(x0, z0, x1, z1)
    for x = x0, x1 do
        for z = z0, z1 do
            local key = (x + OFF) * ROW + z + OFF
            map[key] = nil
        end
    end
end

local WAYS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.42, 1, 3 }, { 1, -1, 1.42, 1, 4 }, { -1, 1, 1.42, 2, 3 }, { -1, -1, 1.42, 2, 4 } }

-- From a place to within `near` of another: a list of { x, z }, and whether it
-- gets there (else it ends as close as it could come).
-- shun(x, z): where this one never goes (the dead, into the light), or nil.
local function find(from, to, near, most, shun)
    local sx, sz = math.floor(from.x), math.floor(from.z)
    local function guess(x, z)
        local dx, dz = math.abs(x + 0.5 - to.x), math.abs(z + 0.5 - to.z)
        return math.max(dx, dz) + 0.42 * math.min(dx, dz)
    end
    -- a binary heap of nodes by cost
    local heap, n = {}, 0
    local function push(node)
        n += 1
        local i = n
        while i > 1 do
            local up = i // 2
            if heap[up].f <= node.f then
                break
            end
            heap[i] = heap[up]
            i = up
        end
        heap[i] = node
    end
    local function pop()
        local top, last = heap[1], heap[n]
        heap[n] = nil
        n -= 1
        if n > 0 then
            local i = 1
            while true do
                local c = i * 2
                if c > n then
                    break
                end
                if c < n and heap[c + 1].f < heap[c].f then
                    c += 1
                end
                if heap[c].f >= last.f then
                    break
                end
                heap[i] = heap[c]
                i = c
            end
            heap[i] = last
        end
        return top
    end
    local first = { x = sx, z = sz, y = height(sx, sz) or from.y, g = 0 }
    first.h = guess(sx, sz)
    first.f = first.h
    push(first)
    local best = first
    local seen = { [(sx + OFF) * ROW + sz + OFF] = 0 }
    local looked, from_here = 0, 0
    while n > 0 do
        local c = pop()
        local ckey = (c.x + OFF) * ROW + c.z + OFF
        if not c.old and seen[ckey] >= c.g then
            c.old = true
            looked += 1
            if c.h < best.h then
                best = c
            end
            if c.h <= near or looked >= most then
                break
            elseif new >= NEW or looked - from_here >= 250 then
                coroutine.yield() -- the rest next tick
                from_here = looked
            end
            local open = { false, false, false, false }
            for i, w in WAYS do
                -- not across a corner
                if i <= 4 or (open[w[4]] and open[w[5]]) then
                    local x, z = c.x + w[1], c.z + w[2]
                    local y = height(x, z)
                    if y and y - c.y <= 1.05 and c.y - y <= 3 and not (shun and shun(x, z)) then
                        if i <= 4 then
                            open[i] = true
                        end
                        local key = (x + OFF) * ROW + z + OFF
                        local g = c.g + w[3] / (quick(x, z) or 1) + math.abs(y - c.y) * 0.5
                        if not seen[key] or g < seen[key] then
                            seen[key] = g
                            local h = guess(x, z)
                            push({ x = x, z = z, y = y, g = g, h = h, f = g + h * 1.25, from = c })
                        end
                    end
                end
            end
        end
    end
    local way = {}
    local c = best
    while c do
        table.insert(way, 1, { c.x + 0.5, c.z + 0.5 })
        c = c.from
    end
    if #way > 1 then
        table.remove(way, 1)
    end
    return way, best.h <= near + 0.01
end
W.find = find

---------------------------------------------------------------- the walkers

local walking = {} -- walker -> true
local asked, head = {}, 1
local job -- the search going on

function W.halt(w)
    walking[w] = nil
    w.way, w.to = nil, nil
end

-- Put a walker somewhere at once.
function W.place(w, pos, yaw)
    W.halt(w)
    w.at = { x = pos.x, y = pos.y, z = pos.z }
    game.move(w.id, w.at, yaw)
end

function W.face(w, to)
    local e = game.entity(w.id)
    if e then
        w.yaw = math.deg(math.atan2(to.z - e.pos.z, to.x - e.pos.x))
        game.move(w.id, e.pos, w.yaw)
    end
end

-- Straight on, as far as the land lets one see that far: no search, which matters when many
-- come at once (w.bee). Returns the point to walk to, or nil when something is in the way.
local BEE = 14
local function straight(w, from, to)
    if new >= NEW then
        return nil
    end
    local dx, dz = to.x - from.x, to.z - from.z
    local d = math.sqrt(dx * dx + dz * dz)
    local far = math.min(d, BEE)
    if far < 0.1 then
        return nil
    end
    dx, dz = dx / d, dz / d
    local cx, cz, y = math.floor(from.x), math.floor(from.z), from.y
    for s = 0.4, far + 0.4, 0.4 do
        s = math.min(s, far)
        local x, z = math.floor(from.x + dx * s), math.floor(from.z + dz * s)
        if x ~= cx or z ~= cz then
            local h = height(x, z)
            if not h or h - y > 1.05 or y - h > 3 or (w.shun and w.shun(x, z)) then
                return nil
            end
            if x ~= cx and z ~= cz then -- not across a corner
                local a, b = height(x, cz), height(cx, z)
                if not a or not b or a - y > 1.05 or b - y > 1.05 then
                    return nil
                end
            end
            cx, cz, y = x, z, h
        end
    end
    return { from.x + dx * far, from.z + dz * far }
end

-- Walk to within `near` of a place at `speed`. "there" once there, "stuck"
-- when there is no way (the walker is then as close as it could come).
function W.go(w, e, pos, near, speed, most)
    local dx, dz = pos.x - e.pos.x, pos.z - e.pos.z
    if dx * dx + dz * dz <= near * near and math.abs(pos.y - e.pos.y) < 5 then
        W.halt(w)
        w.short = nil
        return "there"
    end
    w.speed = speed
    if w.to and (w.to.x - pos.x) ^ 2 + (w.to.z - pos.z) ^ 2 < 1 then
        if w.way then
            return "walking"
        elseif w.asked then
            return "waiting"
        elseif w.short and game.time() < w.again then
            return "stuck"
        end
    end
    if w.bee and not w.asked then
        local point = straight(w, e.pos, pos)
        if point then
            w.to, w.near, w.most, w.short = pos, near, most or 2200, nil
            w.way, w.k = { point }, 1
            w.at = { x = e.pos.x, y = e.pos.y, z = e.pos.z }
            walking[w] = true
            return "walking"
        end
    end
    if not w.asked then
        w.asked = true
        table.insert(asked, w)
    end
    w.to, w.near, w.most = pos, near, most or 2200
    return if w.way then "walking" else "waiting"
end

local tick = 0
game.on("tick", function(dt)
    tick += 1
    again, new = AGAIN, 0
    if known > MOST then
        map, seen_at, known = {}, {}, 0
    end
    -- one search at a time, a long one over several ticks
    if job then
        local ok, err = coroutine.resume(job)
        if not ok then
            error(err)
        elseif coroutine.status(job) == "dead" then
            job = nil
        end
    end
    while not job and asked[head] do
        local w = asked[head]
        asked[head] = false
        head += 1
        w.asked = nil
        local e = w.to and game.entity(w.id)
        if e then
            w.asked = true
            job = coroutine.create(function()
                local to = w.to
                local way, all = find(e.pos, to, math.max(0.75, w.near), w.most, w.shun)
                w.asked = nil
                if w.to ~= to or not game.entity(w.id) then
                    return -- called off meanwhile
                end
                w.way, w.k = way, 1
                w.short = not all
                w.again = game.time() + 3 + (w.id % 7) * 0.2
                local here = game.entity(w.id).pos
                w.at = { x = here.x, y = here.y, z = here.z }
                walking[w] = true
            end)
            local ok, err = coroutine.resume(job)
            if not ok then
                error(err)
            elseif coroutine.status(job) == "dead" then
                job = nil
            end
            break
        end
    end
    if not asked[head] and head > 1 then
        asked, head = {}, 1
    end
    for w in walking do
        if not game.entity(w.id) then
            walking[w] = nil
            continue
        end
        local way = w.way
        local at = w.at
        -- (raiders get nothing from a town's roads)
        local left = w.speed * dt * (w.def and quick(math.floor(at.x), math.floor(at.z)) or 1)
        while left > 0 do
            local q = way[w.k]
            local dx, dz = q[1] - at.x, q[2] - at.z
            local d = math.sqrt(dx * dx + dz * dz)
            if d <= left then
                at.x, at.z = q[1], q[2]
                left -= d
                w.k += 1
                q = way[w.k]
                if not q then
                    break
                elseif not w.def and rule(math.floor(q[1]), math.floor(q[2])) == false then -- shut before their nose (townsfolk are let in)
                    w.way, w.barred = {}, game.time()
                    break
                end
            else
                at.x += dx / d * left
                at.z += dz / d * left
                w.yaw = math.deg(math.atan2(dz, dx))
                left = 0
            end
        end
        local y = height(math.floor(at.x), math.floor(at.z))
        if y then
            at.y += math.clamp(y + 0.02 - at.y, -9 * dt, 7 * dt)
        end
        if not w.way[w.k] then
            walking[w] = nil
            w.way = nil
            game.move(w.id, at, w.yaw)
        elseif (tick + w.id) % 2 == 0 then
            game.move(w.id, at, w.yaw)
        end
    end
end)

return W
