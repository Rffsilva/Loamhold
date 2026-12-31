-- Wandering merchants: someone with a pack llama who sells what other lands have, for gold nuggets.
-- They cross the land by day, and call at towns, more often where roads and railways lead to the market.
-- What creatures carry in nuggets is here too (M.purse), so that what comes in and what goes out stand together.
-- world: none
--
-- Who is where and what they sell follows from the place and the day alone; only what was bought is saved
-- ("mb", by everyone in the world), and the lands a player has been to ("been"): merchants bring the others.

local sound = require("sound")
local kit = require("kit/core")
local items = require("items")
local saves = require("saves")
local walk = require("walk")
local town = require("town")
local lands = require("lands")
local M = {}
local I = items.I

-- hint(p, text, seconds), day(), hour(), ground(x, z), avoid(x, z), playing(p), open(p), close(p), count(p, id), take(p, id, n), give(p, id, n)
local host = {}
function M.setup(h)
    host = h
end

local SQUARE, SHARE = 420, 0.4 -- of the squares of land have one of them on a day
local COMES, GOES = 7, 19 -- the hours they are about
local SEEN, FORGET = 90, 130 -- metres from a player: there, and gone again
local BAR = 5 -- nuggets in a piece of gold
local OFFERS = 5
-- How likely a town has one on a day: always, with a market, for its roads (all of it from so many metres on), for each line of rails.
local VISIT = { base = 0.15, market = 0.15, roads = 0.25, long = 150, line = 0.2, most = 0.95 }
M.VISIT = VISIT

-- What each land has to sell: { item, how many, nuggets for that, how often }. What isn't in the game is left out.
M.GOODS = {
    plains = { { "flax", 8, 3, 3 }, { "jam", 5, 4, 2 }, { "marble", 8, 5, 3 }, { "concrete", 16, 5, 3 }, { "olive_sapling", 1, 8, 2 }, { "olive_oil", 2, 5, 3 } },
    forest = { { "amber", 4, 4, 3 }, { "rope", 8, 4, 3 }, { "vervain_seeds", 2, 5, 2 }, { "healing_draught", 1, 6, 3 }, { "coffee", 5, 4, 2 } },
    mountains = { { "obsidian", 6, 4, 3 }, { "silver", 3, 5, 3 }, { "qompi", 3, 5, 3 }, { "nuts", 8, 3, 3 }, { "tea", 5, 4, 2 } },
    desert = { { "salt", 4, 3, 3 }, { "papyrus", 6, 4, 3 }, { "papyrus_map", 1, 7, 2 }, { "sugar_cane", 6, 3, 3 }, { "tar", 6, 4, 3 }, { "dates", 5, 4, 2 } },
    tundra = { { "peat", 6, 4, 3 }, { "sailcloth", 4, 4, 3 }, { "barley", 6, 3, 3 }, { "beer", 2, 4, 2 }, { "ice_crystal", 4, 4, 3 }, { "smoked_fish", 5, 4, 2 } },
    volcano = { { "sulfur", 4, 6, 3 }, { "cinnabar", 4, 4, 3 }, { "tea_seeds", 2, 6, 2 }, { "rock_tea", 2, 5, 2 }, { "fire_cloth", 1, 12, 1 } },
}
local LAND = { plains = "the plains", forest = "the forest", mountains = "the mountains", desert = "the desert", tundra = "the snow", volcano = "the volcano" }
local ORDER = { "plains", "forest", "mountains", "desert", "tundra", "volcano" }

---------------------------------------------------------------- what fighting brings

-- { chance, how many at most }. Kinds not named here are one of the dead.
local PURSE = {
    dead = { 0.08, 1 }, brute = { 1, 3 }, void_thief = { 0.6, 2 }, void_fighter = { 0.5, 1 }, void_shooter = { 0.5, 1 }, void_fallen = { 0.3, 1 },
    void_climber = { 0.5, 1 }, void_breaker = { 1, 4 }, void_colossus = { 1, 8 }, void_hurler = { 1, 4 }, void_ladder = { 0, 1 }, void_gate = { 1, 5 }, rattler = { 0.3, 1 }, gloomling = { 0.2, 1 }, puffcap = { 0.2, 1 }, warden = { 1, 20 },
}
function M.purse(kind)
    if string.sub(kind, 1, 5) == "dead_" then -- (warbands.luau says itself what its dead carry)
        return 0
    end
    local q = PURSE[kind] or PURSE.dead
    return if game.random() < q[1] then game.random(math.ceil(q[2] / 2), q[2]) else 0
end

---------------------------------------------------------------- the goods

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

local been = {} -- player -> { [land] = true }
local sold, sold_day = {}, 0 -- key -> { [item] = times }
local out = {} -- key -> merchant
local open = {} -- player -> merchant

local function known(land)
    for _, mine in been do
        if mine[land] then
            return true
        end
    end
    return false
end

-- What one of them has today: from lands nobody here has been to first, never from the land they stand in.
local function stock_of(key, x, z)
    local here, list = lands.of(x, z), {}
    for n, land in ORDER do
        for i, g in if land ~= here then M.GOODS[land] else {} do
            if I[g[1]] then
                table.insert(list, { id = g[1], n = g[2], price = g[3], times = g[4], land = land, rank = hash(x + i, z + n, host.day() + 11) + (if known(land) then 1 else 0) })
            end
        end
    end
    table.sort(list, function(a, b)
        return a.rank < b.rank
    end)
    -- at most two of one land, as long as there are others
    local many, first, rest = {}, {}, {}
    for _, g in list do
        many[g.land] = (many[g.land] or 0) + 1
        table.insert(if many[g.land] <= 2 then first else rest, g)
    end
    table.move(rest, 1, #rest, #first + 1, first)
    return table.move(first, 1, OFFERS, 1, {})
end

local function left(m, g)
    return g.times - ((sold[m.key] or {})[g.id] or 0)
end

local function remember()
    local list = {}
    for key, had in sold do
        for id, n in had do
            table.insert(list, key .. ":" .. id .. ":" .. n)
        end
    end
    table.sort(list)
    local text = tostring(sold_day)
    for _, one in list do
        if #text + #one < 290 then
            text ..= ";" .. one
        end
    end
    for _, q in kit.players() do
        if host.playing(q.id) then
            saves.set_data(q.id, "mb", text)
        end
    end
end

local function purse_of(p)
    return host.count(p, "gold") + BAR * host.count(p, "gold_bar")
end

local function draw(p)
    local m = open[p]
    local list, have = {}, purse_of(p)
    for i, g in m.stock do
        local n = left(m, g)
        local d = I[g.id]
        list[i] = {
            slot = { icon = "i_" .. g.id, count = g.n, dim = n < 1 or nil }, name = g.n .. " " .. string.lower(d.label), from = "From " .. LAND[g.land],
            tip = string.gsub(d.tip or "", "\n", " "), cost = if n < 1 then "Sold out" else g.price .. (if g.price == 1 then " nugget" else " nuggets"),
            left = if n < 1 then "" else n .. " left", off = n < 1 or have < g.price,
        }
    end
    game.ui_set(p, "mc_list", list)
    game.ui_set(p, "mc_have", have .. (if have == 1 then " nugget" else " nuggets"))
end

-- Pays with nuggets; when they don't reach, pieces of gold are broken.
local function pay(p, price)
    if purse_of(p) < price then
        return false
    end
    while host.count(p, "gold") < price do
        if not host.take(p, "gold_bar", 1) then
            return false
        end
        host.give(p, "gold", BAR)
    end
    return host.take(p, "gold", price)
end

function M.click(p, id)
    local m = open[p]
    local g = m and m.stock[tonumber(string.match(id, "^buy%.(%d+)$") or "") or 0]
    if not g then
        return
    end
    local why = if left(m, g) < 1 then "That is all they had" elseif not pay(p, g.price) then "Not enough gold. The dead and the creatures of the void carry some" else nil
    if not why then
        local had = sold[m.key] or {}
        sold[m.key] = had
        had[g.id] = (had[g.id] or 0) + 1
        remember()
        host.give(p, g.id, g.n)
        game.track("bought", p)
    end
    game.ui_set(p, "mc_note", why)
    sound.to(p, if why then "ui_error" else "coin", 0.25)
    for q, other in open do -- whoever else is trading with them sees it go
        if other == m then
            draw(q)
        end
    end
end

-- Someone clicked an entity. True when it was a merchant, or their llama.
function M.use(p, id)
    for _, m in out do
        if m.id == id or m.llama.id == id then
            open[p] = m
            game.ui_set(p, "mc_note", nil)
            draw(p)
            host.open(p)
            sound.to(p, "coin", 0.3)
            return true
        end
    end
    return false
end

function M.closed(p)
    open[p] = nil
end

---------------------------------------------------------------- where they are

local function on_land(x, z)
    local y = host.ground(x, z)
    return y and y >= 1 and not lands.wet(x, z, y) and walk.height(math.floor(x), math.floor(z)) and not host.avoid(x, z) and y or nil
end

-- A place to stand near x, z, or nil.
local function spot(x, z, salt)
    for k = 0, 11 do
        local a, r = (hash(x, z, salt) + k / 12) * math.pi * 2, 4 * k
        local sx, sz = math.floor(x + math.cos(a) * r) + 0.5, math.floor(z + math.sin(a) * r) + 0.5
        local y = on_land(sx, sz)
        if y then
            return { x = sx, y = y + 0.02, z = sz }
        end
    end
    return nil
end

local function put_away(m, puff)
    for _, w in { m, m.llama } do
        local e = w.id and game.entity(w.id)
        if e then
            m.at = if w == m then e.pos else m.at
            if puff then
                require("flair").effect("poof", e.pos)
            end
            walk.halt(w)
            game.remove(w.id)
        end
        w.id = nil
    end
    for p, o in open do
        if o == m then
            host.close(p)
            open[p] = nil
        end
    end
end

local function bring(m, at)
    local behind = spot(at.x - 2, at.z - 1, 3) or at
    m.id = game.spawn({ kind = "merchant", name = "Wandering merchant", pos = at, rig = "merchant" })
    m.llama.id = game.spawn({ kind = "merchant", name = "Pack llama", pos = behind, rig = "llama" })
    m.clip = nil
end

local function clip(m, name)
    if m.clip ~= name then
        m.clip = name
        pcall(game.play, m.id, name)
    end
end

-- How likely a town has a merchant on a day.
function M.chance(t)
    local n, lines = VISIT.base, 0
    for _, b in t.builds do
        if b.kind == "market" and b.done then
            n += VISIT.market
        end
    end
    n += VISIT.roads * math.min(1, (t.roads or 0) / VISIT.long)
    for _, o in town.towns do
        for _, l in o.lines or {} do
            if o == t or l.b == t then
                lines += 1
            end
        end
    end
    return math.min(VISIT.most, n + VISIT.line * lines)
end

-- In front of the market, else of the town center; where they come in; how they came.
local function town_place(t)
    local market, station
    for _, b in t.builds do
        if b.done then
            market = if b.kind == "market" then b else market
            station = if b.kind == "station" and #(t.lines or {}) > 0 then b else station
        end
    end
    local c = town.middle_of(t.builds[1])
    local d = town.door_of(market or t.builds[1], if market then 2.5 else 5)
    d.y = math.min(d.y, (market or t.builds[1]).y + 1.02) -- (not on a roof that reaches over the door)
    if station then
        return d, town.door_of(station, 2), true
    end
    for k = 0, 7 do
        local a = (k + math.floor(8 * hash(c.x, c.z, host.day()))) * math.pi / 4
        local x, z = d.x + math.cos(a) * 38, d.z + math.sin(a) * 38
        if not town.building_at(x, z) then
            local at = spot(x, z, 5)
            if at then
                return d, at, false
            end
        end
    end
    return d, d, false
end

local function near(pos, r)
    local q = kit.nearest_player(pos, r)
    return q ~= nil
end

local function add(key, m)
    m.key, m.llama, m.wait = key, {}, 0
    m.stock = stock_of(key, m.x, m.z)
    out[key] = m
    return m
end

-- A merchant for a town, now. Returns it. (The developer menu asks for one too.)
function M.visit(t, key)
    local d, from, train = town_place(t)
    local m = add(key, { x = d.x, z = d.z, stand = d, at = from, town = t })
    town.tell(t, "A wandering merchant " .. (if train then "comes to " .. string.lower(town.title(t)) .. " by train" else "is coming to " .. string.lower(town.title(t))) .. ". They sell what other lands have, for gold nuggets", 8)
    return m
end

-- One beside a player (the developer menu).
function M.beside(p)
    local e = game.entity(p)
    local at = e and spot(e.pos.x + 5, e.pos.z, 1)
    return at and add("p" .. math.floor(game.time()), { x = at.x, z = at.z, at = at, always = true })
end

-- Those this player's surroundings should have.
local function look_for(pos, day)
    for _, t in town.towns do
        local b = t.builds[1]
        if b and b.done and t.age >= 1 and not t.loading then
            local key = "t" .. b.x .. "," .. b.z
            local c = town.middle_of(b)
            if not out[key] and kit.dist(c, pos) < SEEN and not t.raid and hash(b.x, b.z, day + 0.5) < M.chance(t) then
                M.visit(t, key)
            end
        end
    end
    local cx, cz = pos.x // SQUARE, pos.z // SQUARE
    for dx = -1, 1 do
        for dz = -1, 1 do
            local x, z = cx + dx, cz + dz
            local key = x .. "," .. z
            if out[key] == nil and hash(x, z, day) < SHARE then
                local at = { x = (x + 0.15 + 0.7 * hash(x, z, day + 1)) * SQUARE, z = (z + 0.15 + 0.7 * hash(x, z, day + 2)) * SQUARE }
                if (at.x - pos.x) ^ 2 + (at.z - pos.z) ^ 2 < SEEN * SEEN then
                    local s = lands.of(at.x, at.z) and spot(at.x, at.z, 2)
                    out[key] = false -- (nowhere to stand: none today)
                    if s and not town.building_at(s.x, s.z) then
                        add(key, { x = s.x, z = s.z, at = s })
                    end
                end
            end
        end
    end
end

-- Who trades with them, or stands close: they wait for them.
local function company(m, e)
    for _, o in open do
        if o == m then
            return true
        end
    end
    return near(e.pos, 7)
end

local function step(m, e, late)
    local l = game.entity(m.llama.id)
    if l and walk.go(m.llama, l, e.pos, 2.6, if kit.dist(l.pos, e.pos) > 7 then 5 else 2.6, 900) == "stuck" and kit.dist(l.pos, e.pos) > 14 then
        walk.place(m.llama, { x = e.pos.x, y = e.pos.y, z = e.pos.z })
    end
    if late and not company(m, e) then
        -- they leave as they came
        m.leaving = m.leaving or game.time() + 40
        if game.time() > m.leaving or not m.town then
            put_away(m, true)
            out[m.key] = false
            return
        end
        clip(m, if walk.go(m, e, m.from, 2, 2.4) == "walking" then "walk" else nil)
        return
    end
    if not m.met then
        local q = kit.nearest_player(e.pos, 14)
        if q and host.playing(q) then
            m.met = true
            clip(m, nil)
            pcall(game.play, m.id, "cheer")
            host.hint(q, "A wandering merchant. Right click to see what they sell; they take gold nuggets.", 6)
        end
    end
    if m.stand then
        local how = walk.go(m, e, m.stand, 0.9, 2.6, 4000)
        if how == "stuck" then
            m.lost = (m.lost or 0) + 1
            if m.lost > 12 then -- (walls without a gate on that side)
                m.lost = 0
                walk.place(m, m.stand)
            end
        end
        clip(m, if how == "walking" then "walk" else nil)
        if how == "there" then
            local q = kit.nearest_player(e.pos, 9)
            if q then
                walk.face(m, game.entity(q).pos)
            end
        end
        return
    end
    -- across the land, with a rest now and then
    if company(m, e) then
        walk.halt(m)
        clip(m, nil)
        m.to_go = nil
        local q = kit.nearest_player(e.pos, 9)
        if q then
            walk.face(m, game.entity(q).pos)
        end
        return
    end
    if game.time() < m.wait then
        return
    end
    if not m.to_go then
        m.leg = (m.leg or 0) + 1
        local a = hash(m.x, m.z, 9) * 6.28 + m.leg * 0.9
        m.to_go = spot(e.pos.x + math.cos(a) * 26, e.pos.z + math.sin(a) * 26, m.leg)
        m.wait = game.time() + (if m.to_go then 0 else 5)
        return
    end
    local how = walk.go(m, e, m.to_go, 1.5, 1.8)
    if how == "there" or how == "stuck" then
        m.to_go, m.wait = nil, game.time() + 12 + 20 * hash(m.x, m.leg, 4)
        clip(m, nil)
    else
        clip(m, if how == "walking" then "walk" else nil)
    end
end

game.every(0.5, function()
    local players, day = {}, nil
    for _, q in kit.players() do
        if host.playing and host.playing(q.id) then
            table.insert(players, q)
        end
    end
    if #players == 0 then
        return
    end
    day = host.day()
    if day ~= sold_day then
        for key, m in out do
            if m then
                put_away(m)
            end
        end
        table.clear(out)
        table.clear(sold)
        sold_day = day
    end
    local h = host.hour()
    local about = h >= COMES and h < GOES
    for _, q in players do
        local land = lands.of(q.pos.x, q.pos.z)
        local mine = been[q.id]
        if mine and LAND[land or ""] and not mine[land] then
            mine[land] = true
            local list = {}
            for i, l in ORDER do
                table.insert(list, if mine[l] then tostring(i) else "")
            end
            saves.set_data(q.id, "been", table.concat(list))
        end
        if about then
            look_for(q.pos, day)
        end
    end
    for _, m in out do
        if m then
            local e = m.id and game.entity(m.id)
            if e then
                m.at = e.pos
                if near(e.pos, FORGET) then
                    step(m, e, not about and not m.always)
                else
                    put_away(m)
                end
            elseif near(m.at, SEEN) and (about or m.always) then
                m.from = m.from or m.at
                bring(m, m.at)
            end
        end
    end
    for p, m in open do
        local e, a = game.entity(p), m.id and game.entity(m.id)
        if not e or not a or kit.dist(e.pos, a.pos) > 9 then
            host.close(p)
            open[p] = nil
        end
    end
end)

---------------------------------------------------------------- coming and going

-- Those met today, for the map.
function M.met()
    local list = {}
    for _, m in out do
        if m and m.met then
            table.insert(list, m.at)
        end
    end
    return list
end

function M.enter(p)
    been[p] = {}
    for i in string.gmatch(saves.data(p, "been") or "", "%d") do
        been[p][ORDER[tonumber(i)] or ""] = true
    end
    local day, list = string.match(saves.data(p, "mb") or "", "^(%d+);(.*)$")
    if tonumber(day) == host.day() then
        sold_day = host.day()
        for key, id, n in string.gmatch(list, "([^:;]+):([%a_]+):(%d+)") do
            sold[key] = sold[key] or {}
            sold[key][id] = math.max(sold[key][id] or 0, tonumber(n))
        end
    end
end

function M.leave(p)
    been[p], open[p] = nil, nil
end

function M.clear()
    for _, m in out do
        if m then
            put_away(m)
        end
    end
    table.clear(out)
    table.clear(sold)
    sold_day = 0
end

return M
