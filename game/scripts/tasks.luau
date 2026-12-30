-- Lending a hand: small jobs a player does at a workplace, like the ones villagers do there.
-- world: none
--
-- Each workplace has a post with a board; E there opens the job (assets/ui/task.glass). A job is a
-- board of pictures (clay models kt_*, made by sources/task-art) and flat pieces: S.art is only looked
-- at, S.bits are clicked (each has `fn`), tools and what flies about lie over them (S.top). A round done
-- puts goods in the stores and spurs on whoever works there (town.lend). Places that work with other
-- goods need a sack of them first, from a warehouse or from where they are made; it goes on the
-- player's back (S is kept in jobs[p], a sack in sacks[p]).
-- Places on the board are from its middle, x to the right and y down, in the screen's units.

local sound = require("sound")
local kit = require("kit/core")
local trees = require("trees")
local town = require("town")
local ART = require("task_art")
local M = {}
local CLEAR = "#00000000"
local FIT = 0.935 -- the share of its box a picture fills

local host = {} -- main.luau's functions: open(p), close(p), note(p, text, seconds)
function M.setup(h)
    host = h
end

local jobs, sacks = {}, {}
M.jobs, M.sacks = jobs, sacks
local START = {} -- kind of building -> lays out a round
local B = town.B

-- What a round brings, and the sack it takes: { good, how many }.
local ROUND = {
    farm = { 8 }, camp = { 8 }, quarry = { 7 }, goldmine = { 4 }, coalpit = { 6 }, ironmine = { 3 },
    mill = { 12, { "food", 20 }, "farm" }, sawmill = { 12, { "wood", 20 }, "camp" }, bakery = { 11, { "flour", 9 }, "mill" }, smithy = { 6, { "coal", 10 }, "coalpit" },
    kitchen = { 3 }, coffee = { 3 }, tea = { 3 }, dates = { 3 }, smokehouse = { 3 }, firework_shop = { 3 },
}
M.ROUND = ROUND
local NOISE = { farm = "dig_grass", camp = "dig_wood", quarry = "dig_stone", goldmine = "dig_sand", coalpit = "dig_stone", ironmine = "dig_metal", mill = "touch_wood", sawmill = "dig_wood", bakery = "touch_dirt", smithy = "dig_metal", kitchen = "touch_water", coffee = "dig_grass", tea = "dig_grass", dates = "dig_grass", smokehouse = "touch_wood", firework_shop = "touch_wood" }

---------------------------------------------------------------- the board

-- What is behind the work (drawn in task.glass): fields under the sky, trees, a room, a cave, a smithy.
local SCENE = { farm = "field", camp = "wood", quarry = "field", goldmine = "cave", coalpit = "cave", ironmine = "cave", mill = "room", sawmill = "wood", bakery = "room", smithy = "forge", kitchen = "room", coffee = "field", tea = "field", dates = "field", smokehouse = "forge", firework_shop = "room" }

local function piece(x, y, w, h, c, more)
    local out = { x = x, y = y, w = w, h = h, c = c }
    for k, v in more or {} do
        out[k] = v
    end
    return out
end

-- A picture (one of ART) that stands at x, y; a metre of it is k of the board's units.
local function pic(name, x, y, k, more)
    local b = ART[name]
    k = k or 100
    local out = piece(x + (b[1] + b[3]) / 2 * k, y - (b[2] + b[4]) / 2 * k, (b[3] - b[1]) * k / FIT, (b[4] - b[2]) * k / FIT, CLEAR, more)
    out.p = "kt_" .. name
    return out
end

---------------------------------------------------------------- what moves

-- S.fx: things that move for a moment: fn(ticks since) returns a piece, or nil when it is over.
-- S.tool: what the player works with; it rests where it struck last. Both lie over the rest.
local function fx(S, fn)
    table.insert(S.fx, { fn = fn, at = 0 })
end

-- Bits that fly off: chips, dust, sparks. o: { colours, how many, how far, how large, up (they rise), long }
local function burst(S, x, y, o)
    for _ = 1, o.n or 7 do
        local a, v = game.random() * math.pi * 2, (o.v or 9) * (0.4 + game.random() * 0.6)
        local vx, vy = math.cos(a) * v, math.sin(a) * v - (if o.up then v else v * 0.8)
        local size, c, long = (o.size or 12) * (0.6 + game.random() * 0.8), o[1][game.random(#o[1])], (o.long or 14) + game.random(0, 5)
        fx(S, function(t)
            if t > long then
                return nil
            end
            local s = size * (if o.up then 1 + t / long else 1 - t / long * 0.6)
            return piece(x + vx * t, y + vy * t + (if o.up then 0 else 0.55 * t * t), s, s, c, { o = o.up })
        end)
    end
end

-- Tools: their pictures from raised to struck, where the struck one hits (from where it stands), how large.
local TOOLS = {
    axe = { "axe_1", "axe_2", "axe_3", hit = { 1.87, -0.38 }, k = 80 },
    sledge = { "sledge_1", "sledge_2", "sledge_3", hit = { 2.04, -0.53 }, k = 85 },
    hammer = { "hammer_3", "hammer_2", "hammer_1", hit = { -1.58, 0.04 }, k = 125 },
    scythe = { "scythe_1", "scythe_2", "scythe_3", hit = { 0.3, -0.1 }, k = 115, sweep = 190 },
}

local function tool_piece(q, frame, dx, dy)
    local d = q.def
    return pic(d[frame], q.x - d.hit[1] * d.k + dx, q.y + d.hit[2] * d.k + dy, d.k)
end

-- The tool comes down on x, y; `fn` when it hits.
local function strike(S, name, x, y, fn)
    local q = { def = TOOLS[name], x = x, y = y, at = 0, fn = fn }
    S.tool = q
end

-- The tool at rest, before the first blow.
local function ready(S, name, x, y)
    S.tool = { def = TOOLS[name], x = x, y = y, at = 99 }
end

local function tool_now(q)
    local d, t = q.def, q.at
    if d.sweep then
        if t < 7 then
            return tool_piece(q, 1 + t // 3, d.sweep * (0.5 - t / 7), 0)
        end
        return tool_piece(q, 1, d.sweep * 0.7, -30)
    elseif t < 2 then
        return tool_piece(q, 2, 0, -40)
    elseif t < 7 then
        return tool_piece(q, 3, 0, 0)
    end
    return tool_piece(q, 1, 0, -30)
end

-- A picture is drawn as a square in the middle of its place, so that needs the longer side.
local function sent(b)
    return { x = b.x, y = b.y, w = b.w, h = b.h, c = b.c, o = b.o, t = b.t or "", p = if not b.hide then b.p else nil, s = math.max(b.w, b.h) }
end

-- Tools and what flies about stay on the board: pictures are pushed back in, the rest is left out.
local function kept(b)
    local x, y = 546 - b.w * FIT / 2, 264 - b.h * FIT / 2
    if b.p then
        b.x, b.y = math.clamp(b.x, -math.max(x, 0), math.max(x, 0)), math.clamp(b.y, -math.max(y, 0), math.max(y, 0))
        return true
    end
    return math.abs(b.x) < x and math.abs(b.y) < y
end

local function all(list)
    local out = {}
    for i, b in list do
        out[i] = sent(b)
    end
    return out
end

local function top_of(S)
    local top = {}
    if S.tool then
        local tool = tool_now(S.tool)
        kept(tool)
        table.insert(top, tool)
    end
    for i = #S.fx, 1, -1 do
        local out = S.fx[i].fn(S.fx[i].at)
        if not out then
            table.remove(S.fx, i)
        elseif kept(out) then
            table.insert(top, 1, out)
        end
    end
    return all(top)
end

game.on("tick", function()
    for p, S in jobs do
        local q = S.tool
        local moving = #S.fx > 0 or (q and q.at < 9)
        if q and q.at < 9 then
            q.at += 1
            if q.at == 3 and q.fn then
                q.fn()
                q.fn = nil
            end
        end
        for _, f in S.fx do
            f.at += 1
        end
        if moving then
            game.ui_set(p, "k_top", top_of(S))
        end
    end
end)

local function draw(S)
    local p = S.p
    game.ui_set(p, "k_art", all(S.art))
    game.ui_set(p, "k_bits", all(S.bits))
    game.ui_set(p, "k_top", top_of(S))
    game.ui_set(p, "k_say", S.say)
    game.ui_set(p, "k_bad", S.bad)
    game.ui_set(p, "k_step", S.at)
    game.ui_set(p, "k_steps", S.of)
    game.ui_set(p, "k_made", S.made)
end

local function gain(S)
    return S.b.t == S.t and not S.b.gone and town.towns[S.t.name] == S.t
end

-- A move that went well: one step on, with its sound and the arm swinging.
local function good(S, n)
    S.bad = nil
    S.at = math.min(S.of, S.at + (n or 1))
    local e = game.entity(S.p)
    if e then
        game.swing(S.p)
        sound.at(NOISE[S.kind], e.pos, 0.3)
    end
end

local function bad(S, text)
    S.bad = text
    sound.to(S.p, "ui_error", 0.12)
end

local function begin(S)
    S.art, S.bits, S.fx, S.tool, S.at, S.of, S.bad, S.tick, S.over = {}, {}, {}, nil, 0, 1, nil, nil, nil
    START[S.kind](S)
    draw(S)
end

-- The round is over: the goods come in. Then the next one, while there is something to work with.
local function done(S)
    local p, t, b = S.p, S.t, S.b
    S.at, S.bits, S.tick, S.over = S.of, {}, nil, true
    local n = town.lend(t, b, S.share and math.ceil(ROUND[S.kind][1] * S.share) or ROUND[S.kind][1])
    S.share = nil
    S.rounds += 1
    S.total += n
    local name = town.good(B[S.kind].makes)
    S.made = "+" .. S.total .. " " .. name
    if n > 0 then
        S.say = "Done: " .. n .. " " .. name .. " for the town. Everyone here works faster for a minute"
        trees.did(p, "builder", "helped", 1, 6, b)
        game.track("town_helped", p)
        sound.to(p, "goal", 0.25)
    else
        S.say = "Done, but the warehouses are full of " .. name
    end
    draw(S)
    game.after(1.6, function()
        if jobs[p] ~= S or not gain(S) then
            return
        elseif S.sack then
            S.sack = nil
            if sacks[p] and sacks[p].kind == S.kind then
                M.drop(p)
                S.sack = true
                begin(S)
                return
            end
            host.close(p)
            M.ask(p, t, b)
        else
            begin(S)
        end
    end)
end

function M.click(p, id)
    local S = jobs[p]
    local bit = S and not S.over and S.bits[tonumber(string.match(id, "^bit%.(%d+)$") or "") or 0]
    if not bit then
        return
    elseif not gain(S) then
        host.close(p)
        return
    end
    bit.fn(S, bit)
    if jobs[p] == S and not S.over then
        draw(S)
    end
end

game.every(0.25, function()
    for _, S in jobs do
        if S.tick and not S.over then
            S.tick(S, 0.25)
            if not S.over then
                draw(S)
            end
        end
    end
end)

---------------------------------------------------------------- pieces of jobs

local LIT, CRACK = "#FFD95E", "#24160C"
local CHIPS, STONE, DUST, SPARKS = { { "#E2BA7E", "#C99A5C", "#6A4526" } }, { { "#B0B7BC", "#8D959B" } }, { { "#FBF6EAB0", "#F2E2BCB0" }, up = true, v = 3, size = 26, n = 6 }, { { "#FFD95E", "#FF8A2C", "#FFFFFF" }, n = 12, v = 13, size = 9 }

local function shuffle(list)
    for i = #list, 2, -1 do
        local k = game.random(i)
        list[i], list[k] = list[k], list[i]
    end
    return list
end

-- Many small things in a tray, some of them wanted: { tray, right pictures, wrong pictures, how many
-- right, how many wrong, size, say, wrong text, stir (they move about after a mistake) }
local function sorting(S, o)
    S.say = o.say
    S.of = o.right
    table.insert(S.art, pic(o.tray, 0, 220))
    local places = {}
    for x = -4, 4 do
        for y = -2, 2 do
            table.insert(places, { x * 88, y * 74 })
        end
    end
    local function lay()
        shuffle(places)
        for i, b in S.bits do
            b.x, b.y = places[i][1] + game.random(-10, 10), places[i][2] + game.random(-8, 8)
        end
    end
    for i = 1, o.right + o.wrong do
        local ok = i <= o.right
        local names = if ok then o.yes else o.no
        table.insert(S.bits, pic(names[game.random(#names)], 0, 0, o.k * (0.9 + game.random() * 0.2), { fn = function(_, b)
            if ok then
                good(S)
                table.remove(S.bits, table.find(S.bits, b))
                local x, y, w, h, p = b.x, b.y, b.w, b.h, b.p -- up and away
                fx(S, function(t)
                    return if t < 9 then { x = x, y = y - t * t * 2.4, w = w * (1.3 - t * 0.05), h = h * (1.3 - t * 0.05), p = p } else nil
                end)
                if S.at >= S.of then
                    done(S)
                end
            else
                bad(S, o.oops)
                if o.stir then
                    lay()
                    burst(S, b.x, b.y, { { "#8FC4DC", "#FFFFFF" }, n = 9 })
                end
            end
        end }))
    end
    lay()
end

-- A wheel turned by its handles, one after the other: calls `fn` after so many of them. on: after each.
local function wheel(S, turns, fn, on)
    local at, left = 1, turns
    local function lay()
        S.bits = {}
        for i = 1, 8 do
            local a = (i - 1) * math.pi / 4 - math.pi / 2
            table.insert(S.bits, pic(if i == at then "knob_on" else "knob", math.cos(a) * 200, math.sin(a) * 200, if i == at then 108 else 90, { fn = function()
                if i ~= at then
                    bad(S, "Round the wheel: the bright handle is next")
                    return
                end
                good(S)
                at = at % 8 + 1
                left -= 1
                if left <= 0 then
                    S.bits = {}
                    fn()
                else
                    if on then
                        on(left)
                    end
                    lay()
                end
            end }))
        end
    end
    lay()
end

-- Things to click away one by one, in any order.
local function each(S, list, fn, on)
    for _, b in list do
        b.fn = function(_, me)
            good(S)
            table.remove(S.bits, table.find(S.bits, me))
            if on then
                on(me)
            end
            if #S.bits == 0 then
                fn()
            end
        end
        table.insert(S.bits, b)
    end
end

---------------------------------------------------------------- the jobs

function START.farm(S)
    S.say = "Cut the ripe wheat. Leave the green"
    ready(S, "scythe", 330, 200)
    local green = { [game.random(4)] = true, [4 + game.random(5)] = true }
    S.of = 8
    local left = 7
    for i = 1, 9 do
        local x, k = -440 + (i - 1) * 110, 100 + game.random(0, 18)
        local b = pic((if green[i] then "green_" else "wheat_") .. (if i % 2 == 0 then "a" else "b"), x, 200, k, { w = 104, fn = function(_, b)
            if green[i] then
                bad(S, "Not ripe yet: leave the green ones")
                return
            end
            good(S)
            left -= 1
            table.remove(S.bits, table.find(S.bits, b))
            table.insert(S.art, pic("stubble", x, 200)) -- it falls, and stubble is left
            strike(S, "scythe", x, 196)
            fx(S, function(t)
                if t < 3 then
                    return pic("wheat_a", x, 200, k)
                elseif t < 13 then
                    return pic("wheat_f" .. math.min(3, (t - 3) // 3 + 1), x - (t - 3) * 3, 200, k)
                end
                return nil
            end)
            burst(S, x, 170, { { "#F8DC7C", "#E8BC48" }, n = 6, v = 7, size = 9 })
            table.insert(S.art, pic("loose", -330 + left * 90, 236, 90))
            if left == 0 then
                S.say = "Bind it into a sheaf"
                S.tool = nil
                S.bits = { pic("loose", -40, 120, 200, { t = "Bind", fn = function()
                    good(S)
                    table.insert(S.art, pic("sheaf", 0, 215, 165))
                    burst(S, 0, 40, { { "#F8DC7C", "#E8BC48" }, n = 14, v = 11 })
                    done(S)
                end }) }
            end
        end })
        table.insert(S.bits, b)
    end
end

function START.camp(S)
    S.of = 9
    local log = 1
    ready(S, "axe", -40, -80)
    local function ground()
        S.art = { pic("block", 0, 256, 100) }
        if log > 1 then
            table.insert(S.art, pic("split", 370, 240, 62 + log * 14))
        end
        if log < 3 then
            table.insert(S.art, pic("log", -430, 240, 60))
        end
        if log < 2 then
            table.insert(S.art, pic("log", -330, 250, 60))
        end
    end
    local function lay(hits)
        S.say = "Split the logs: strike where the mark is (" .. log .. " of 3)"
        local x = game.random(-48, 48)
        ground()
        table.insert(S.art, pic("log", 0, 142, 95))
        if hits > 0 then
            table.insert(S.art, piece(0, -78, 10 + hits * 4, 30, CRACK))
            table.insert(S.art, piece(3, -64 + hits * 34, 8 + hits * 5, hits * 68, CRACK))
        end
        S.bits = { piece(x, -80, 56, 30, LIT, { fn = function()
            good(S)
            if hits < 2 then
                strike(S, "axe", x, -84, function()
                    burst(S, x, -84, CHIPS)
                end)
                lay(hits + 1)
                return
            end
            strike(S, "axe", 0, 60, function()
                burst(S, 0, 0, { CHIPS[1], n = 16, v = 13 })
            end)
            S.bits = {}
            ground()
            table.insert(S.art, pic("half_l", -65, 146, 95))
            table.insert(S.art, pic("half_r", 65, 146, 95))
            log += 1
            if log > 3 then
                done(S)
            else
                S.bits = { pic("log", if log == 2 then -330 else -430, if log == 2 then 250 else 240, 78, { t = "Next log", fn = function()
                    ready(S, "axe", -40, -80)
                    lay(0)
                end }) }
            end
        end }) }
    end
    lay(0)
end

function START.quarry(S)
    S.of = 12
    S.say = "Drive the wedges in, a little each: never the same one twice"
    ready(S, "sledge", -212, -190)
    local depth, last = { 0, 0, 0 }, 0 -- (three lines: four pieces)
    local function lay()
        S.art = { pic("slab", 0, 250) }
        S.bits = {}
        for i = 1, 3 do
            local x, d = (i - 2) * 212, depth[i]
            if d > 0 then -- the crack below it
                table.insert(S.art, piece(x, -40 + d * 27, 10, d * 58, CRACK))
                table.insert(S.art, piece(x + 7, -30 + d * 48, 6, d * 30, CRACK))
            end
            table.insert(S.bits, pic("wedge", x, -44 + d * 18, 100, { fn = function()
                if d == 4 then
                    bad(S, "That one is in: strike the others")
                elseif i == last then
                    bad(S, "The stone would break there: strike another one first")
                else
                    good(S)
                    strike(S, "sledge", x, -186 + (d + 1) * 18, function()
                        burst(S, x, -50, STONE)
                    end)
                    depth[i] += 1
                    last = i
                    local open, one = 0, 0
                    for k, n in depth do
                        if n < 4 then
                            open += 1
                            one = k
                        end
                    end
                    if open == 0 then
                        S.art = {}
                        for k = 1, 4 do -- (a quarter between one wedge and the next, all moved apart)
                            table.insert(S.art, pic("slab_" .. k, (k - 3) * 212 + (k - 2.5) * 30, 250))
                        end
                        burst(S, 0, 60, { STONE[1], n = 20, v = 14, size = 18 })
                        done(S)
                        return
                    elseif open == 1 and one == last then
                        last = 0 -- (only this one is left)
                    end
                    lay()
                end
            end }))
        end
    end
    lay()
end

function START.goldmine(S)
    sorting(S, { tray = "pan", yes = { "nug_1", "nug_2" }, no = { "peb_1", "peb_2", "peb_3" }, right = 6, wrong = 24, k = 105, stir = true, say = "Wash the gravel: pick out the gold", oops = "Only gravel. The water stirs it all up" })
end

function START.coalpit(S)
    sorting(S, { tray = "cart", yes = { "coal_1", "coal_2" }, no = { "stone_1", "peb_1" }, right = 11, wrong = 14, k = 130, say = "Fill the cart: only the black coal", oops = "That is stone: it does not burn" })
end

function START.ironmine(S)
    sorting(S, { tray = "cart", yes = { "ore_1", "ore_2" }, no = { "stone_1", "peb_1", "peb_3" }, right = 9, wrong = 16, k = 130, say = "Fill the cart: the stones with rust in them", oops = "Only stone: there is no iron in it" })
end

function START.mill(S)
    S.of = 18
    S.say = "Pour the wheat in"
    S.art = { pic("wheel_1", 60, 0, 108), pic("sack_loose", 430, 235, 90) }
    S.bits = { pic("sack_wheat", -400, 235, 130, { t = "Wheat", fn = function()
        good(S)
        S.say = "Turn the wheel: the bright handle, all the way round, twice"
        burst(S, 0, -120, { { "#E8BC48", "#F8DC7C" }, n = 22, v = 8, size = 10 })
        local function lay(left)
            S.art = { pic("wheel_" .. left % 2 + 1, 0, 0, 108), pic("sack_wheat", -430, 235, 95), pic(if left > 8 then "sack_loose" else "sack_flour", 430, 235, 95) }
        end
        lay(16)
        wheel(S, 16, function()
            S.say = "Tie up the flour"
            S.art = { pic("wheel_1", -330, 20, 80) }
            S.bits = { pic("sack_flour", 60, 225, 190, { t = "Tie", fn = function()
                good(S)
                table.insert(S.art, pic("sack_tied", 60, 225, 190))
                burst(S, 60, -190, DUST)
                done(S)
            end }) }
        end, function(left)
            lay(left)
            burst(S, 400, 60, DUST)
        end)
    end }) }
end

function START.sawmill(S)
    S.of = 16
    S.say = "Lay the log on the bench"
    S.art = { pic("bench", 0, 245) }
    local cut = 0
    local function lay()
        local y, side_x = cut * 7, if cut % 2 == 0 then -36 else 36
        S.art = { pic("bench", 0, 245), pic("logs", 0, 120, 90), piece(0, 8 + cut * 3.5, 9, cut * 7 + 12, CRACK), pic("saw", side_x, 12 + y, 112) }
        S.bits = {}
        for side = 0, 1 do
            local x = side_x + (if side == 0 then -385 else 385)
            if cut % 2 == side then
                table.insert(S.art, pic("knob_on", x, -22 + y, 185))
            end
            table.insert(S.bits, pic("grip", x, 36 + y, 118, { w = 110, t = if side == 0 then "Pull" else "Push", fn = function()
                if cut % 2 ~= side then
                    bad(S, "To and fro: the bright handle is next")
                    return
                end
                good(S)
                cut += 1
                burst(S, 0, 118, { { "#E2BA7E", "#F2E2BC" }, n = 9, v = 6, size = 8 })
                if cut < 12 then
                    lay()
                    return
                end
                S.say = "Stack the planks"
                S.art, S.bits = { pic("bench", 0, 245) }, {}
                each(S, { pic("plank", -270, 118, 112), pic("plank", 0, 118, 112), pic("plank", 270, 118, 112) }, function()
                    done(S)
                end, function()
                    table.insert(S.art, pic("plank", 0, 245 - 40 * (2 - (S.of - S.at)), 95))
                end)
            end }))
        end
    end
    S.bits = { pic("logs", 0, 20, 90, { t = "Log", fn = function()
        good(S)
        S.say = "Saw it through, to and fro"
        lay()
    end }) }
end

function START.bakery(S)
    S.of = 10
    S.say = "Flour and water into the trough"
    S.art = { pic("trough", 0, 245, 88) }
    local function oven()
        S.say = "Into the oven with it"
        S.art = { pic("oven", 190, 238, 104) }
        S.bits = { pic("lump", -340, 225, 120, { t = "Dough", fn = function()
            good(S)
            local time = 0
            local function lay()
                local k = if time < 3 then 1 elseif time < 7.5 then 2 else 3
                S.say = ({ "It bakes: wait until it is golden", "Golden: take it out", "It burns: take it out" })[k]
                S.bits = { pic(if time < 1.5 then "lump" else "loaf_" .. k, 190, 168, 118, { t = if k == 2 then "Take it" else "", fn = function()
                    if k == 1 then
                        bad(S, "Still pale: a moment more")
                        return
                    end
                    good(S)
                    S.share = if k == 3 then 0.5 else nil
                    table.insert(S.art, pic(if k == 3 then "loaf_3" else "loaf_2", -340, 215, 150))
                    burst(S, -340, 130, { { "#FFFFFF", "#E8E0D0" }, up = true, v = 3, size = 26, n = 6 })
                    done(S)
                    if k == 3 then
                        S.bad = "Burnt: only half of it can be eaten"
                        draw(S)
                    end
                end }) }
            end
            lay()
            S.tick = function(_, dt)
                time += dt
                if time > 7.5 then
                    burst(S, 190, 60, { { "#4A4A4E", "#6A6A6E" }, up = true, v = 4, size = 30, n = 2 })
                end
                lay()
            end
        end }) }
    end
    local function knead(left)
        S.say = "Knead: press the dough down where it rises"
        S.art = { pic("dough", 0, 170, 108), pic("trough", 0, 245, 88) }
        local x = game.random(-190, 190)
        S.bits = { pic("bulge", x, 90, 118, { fn = function()
            good(S)
            burst(S, x, 40, DUST)
            if left > 1 then
                knead(left - 1)
            else
                oven()
            end
        end }) }
    end
    each(S, { pic("sack_flour", -430, 240, 105, { t = "Flour" }), pic("jug", 430, 240, 115, { t = "Water" }) }, function()
        knead(6)
    end, function(me)
        burst(S, if me.x < 0 then -120 else 120, 90, if me.x < 0 then DUST else { { "#8FC4DC", "#4F86A8" }, n = 12 })
    end)
end

function START.smithy(S)
    S.of = 13
    local heat, struck = 0, 0
    local forge, anvil
    local function bar()
        return "bar_" .. (if heat > 75 then 4 elseif heat > 50 then 3 elseif heat > 25 then 2 else 1)
    end
    function forge()
        S.say = if struck == 0 then "Work the bellows until the iron glows yellow" else "It got cold: work the bellows again"
        S.tool = nil
        S.art = { pic("fire_" .. (heat // 25) % 2 + 1, 230, 26, 90 + heat * 0.6), pic("forge", 230, 250), pic(bar(), 200, 6, 100) }
        S.bits = { pic("bellows_1", -250, 225, 170, { t = "Bellows", fn = function()
            good(S, if struck == 0 and heat < 80 then 1 else 0)
            heat += 25
            burst(S, 200, 0, { SPARKS[1], up = true, v = 5, size = 9, n = 10 })
            if heat >= 100 then
                anvil()
            else
                forge()
                S.bits[1].hide = true
                fx(S, function(t)
                    if t > 6 then
                        if S.bits[1] then
                            S.bits[1].hide = nil
                        end
                        return nil
                    end
                    return pic("bellows_2", -250, 225, 170)
                end)
            end
        end }) }
    end
    function anvil()
        S.say = "Hammer the bright spots while it glows"
        S.art = { pic("anvil", 0, 252, 104), pic(bar(), 0, -20, 118) }
        local x = S.spot or 0
        if not S.tool then
            ready(S, "hammer", x, -60)
        end
        S.bits = { piece(x, -45, 58, 44, "#FFFFFF", { fn = function()
            good(S)
            struck += 1
            strike(S, "hammer", x, -62, function()
                burst(S, x, -60, SPARKS)
            end)
            S.spot = game.random(-170, 170)
            if struck < 8 then
                anvil()
                return
            end
            S.say = "Into the water with it"
            S.tick, S.tool = nil, nil
            S.art = { pic("tub", 0, 250, 120) }
            S.bits = { pic("bar_3", 0, -40, 130, { t = "Quench", fn = function()
                good(S)
                S.spot = nil
                burst(S, 0, 20, { { "#FFFFFF", "#DDE6EA" }, up = true, v = 6, size = 44, n = 16, long = 24 })
                done(S)
            end }) }
        end }) }
        S.tick = function(_, dt)
            heat -= dt * 9
            if heat <= 25 then
                S.tick = nil
                forge()
            else
                S.art[2] = pic(bar(), 0, -20, 118)
            end
        end
    end
    forge()
end

function START.kitchen(S)
    S.of = 13
    local JARS = { { "Berries", "#C8283A" }, { "Sugar", "#FBF6EA" }, { "Honey", "#D98A32" }, { "Apples", "#6FA83E" } }
    local order, at = {}, 1
    for i = 1, 5 do
        order[i] = game.random(#JARS)
    end
    local function lay()
        S.say = "Into the pot, from left to right as it is written"
        S.art = { piece(0, 78, 1000, 16, "#6A4526"), pic("fire_1", 0, 72, 70), pic("pot", 0, 58, 88), piece(0, -216, 470, 78, "#33241AE8") }
        for i, k in order do
            if i == at then
                table.insert(S.art, piece(-180 + (i - 1) * 90, -216, 76, 70, LIT))
            end
            if i >= at then
                table.insert(S.art, pic("jar_" .. k, -180 + (i - 1) * 90, -192, if i == at then 36 else 28))
            end
        end
        S.bits = {}
        for k, jar in JARS do
            table.insert(S.bits, pic("jar_" .. k, -360 + (k - 1) * 240, 246, 94, { t = jar[1], fn = function()
                if order[at] ~= k then
                    bad(S, "Not that one: look at the row above the pot")
                    return
                end
                good(S)
                burst(S, 0, -110, { { jar[2] }, n = 12, v = 8, size = 14 })
                at += 1
                if at <= #order then
                    lay()
                    return
                end
                S.say = "Stir it once round"
                S.art = { pic("potface", 0, 0, 108) }
                wheel(S, 8, function()
                    burst(S, 0, 0, { { "#EC5A66", "#FFFFFF" }, up = true, v = 4, size = 24, n = 9 })
                    done(S)
                end, function()
                    burst(S, 0, 0, { { "#EC5A66", "#C8283A" }, n = 5, v = 6 })
                end)
            end }))
        end
    end
    lay()
end

function START.coffee(S)
    sorting(S, { tray = "bed_leaf", yes = { "cherry_1" }, no = { "cherry_2" }, right = 10, wrong = 14, k = 88, say = "Pick the red cherries, leave the green", oops = "Still green: leave it on the bush" })
end
function START.tea(S)
    sorting(S, { tray = "bed_leaf", yes = { "tea_1", "tea_2" }, no = { "tea_3", "tea_4" }, right = 10, wrong = 16, k = 66, say = "Pick the young, pale leaves", oops = "An old leaf: too bitter" })
end
function START.dates(S)
    sorting(S, { tray = "bed_sand", yes = { "date_1" }, no = { "date_2" }, right = 10, wrong = 14, k = 86, say = "Pick the dark, sweet dates", oops = "Yellow: it is not ripe" })
end

function START.smokehouse(S)
    S.of = 9
    S.say = "Hang the fish up"
    S.art = { pic("pole", 0, -185, 105) }
    local n = 0
    local list = {}
    for i = 1, 6 do
        table.insert(list, pic("fish", -385 + (i - 1) * 154, 215, 74))
    end
    each(S, list, function()
        S.say = "Light the fire under them"
        each(S, { pic("firewood", -150, 240, 125), pic("firewood", 0, 240, 125), pic("firewood", 150, 240, 125) }, function()
            table.insert(S.art, pic("fire_1", 0, 240, 130))
            burst(S, 0, 60, { { "#B8BCC4", "#8A8E98" }, up = true, v = 6, size = 48, n = 16, long = 26 })
            done(S)
        end, function(me)
            table.insert(S.art, me)
            burst(S, me.x, 190, SPARKS)
        end)
    end, function()
        table.insert(S.art, pic("fish_up", -360 + n * 145, -72, 80))
        n += 1
    end)
end

-- Rockets into the rack in the order that is written, then the fuse is lit.
function START.firework_shop(S)
    S.of = 9
    local KINDS = { { "Red", "#C8283A" }, { "Gold", "#E8BC48" }, { "Green", "#6FA83E" }, { "Blue", "#4F86A8" } }
    local order, at = {}, 1
    for i = 1, 8 do
        order[i] = game.random(#KINDS)
    end
    local function lay()
        S.say = "Into the rack, from left to right as it is written"
        S.art = { pic("pole", 0, 40, 105), piece(0, -216, 700, 78, "#33241AE8") }
        for i, k in order do
            if i == at then
                table.insert(S.art, piece(-294 + (i - 1) * 84, -216, 76, 70, LIT))
            end
            table.insert(S.art, piece(-294 + (i - 1) * 84, -216, 44, 44, KINDS[k][2], { o = if i < at then true else nil }))
            if i < at then
                table.insert(S.art, pic("rocket_" .. k, -364 + (i - 1) * 104, 40, 92))
            end
        end
        S.bits = {}
        if at > #order then
            S.say = "Light the fuse"
            S.bits = { pic("firewood", 0, 246, 125, { fn = function()
                good(S)
                for i, k in order do
                    burst(S, -364 + (i - 1) * 104, -90, { { KINDS[k][2], "#FFFFFF" }, n = 6, v = 9, size = 13 })
                end
                done(S)
            end }) }
            return
        end
        for k, kind in KINDS do
            table.insert(S.bits, pic("rocket_" .. k, -360 + (k - 1) * 240, 246, 120, { t = kind[1], fn = function()
                if order[at] ~= k then
                    bad(S, "Not that one: look at the row above the rack")
                    return
                end
                good(S)
                at += 1
                lay()
            end }))
        end
    end
    lay()
end

---------------------------------------------------------------- the way in

-- The good a player has in both arms, or nil: seen in their hands (show_hand in main.luau), which do
-- nothing else until it is put down.
function M.carried(p)
    local s = sacks[p]
    return if s and not s.empty then s.res else nil
end

-- Both arms bent round the load, for everyone who looks.
local function arms(p, on)
    for _, side in { "l", "r" } do
        local z = if side == "l" then 1 else -1
        pcall(game.bend, p, "arm_" .. side, if on then { turn = { 0, 0, 38 }, fade = 0.2 } else nil)
        pcall(game.bend, p, "elbow_" .. side, if on then { turn = { 0, z * 14, 58 }, fade = 0.2 } else nil)
    end
end

local function sack_look(p, on)
    if game.entity(p) then
        arms(p, on)
        host.hands(p)
    end
end

function M.drop(p, back)
    local s = sacks[p]
    if s then
        if back and not s.empty then -- (what it holds goes back to the town)
            s.t.stock[s.res] += s.n
            s.t.dirty = true
        end
        sacks[p] = nil
        if not s.empty then
            sack_look(p, false)
        end
        game.ui_set(p, "sack", nil)
    end
end

-- Hands wanted for something else: the load goes back to the town. True if there was one.
function M.put_down(p)
    local s = sacks[p]
    if not M.carried(p) then
        return false
    end
    host.note(p, "You put the " .. town.good(s.res) .. " down: villagers bring it back", 3)
    M.drop(p, true)
    return true
end

game.every(0.5, function()
    for p in table.clone(sacks) do
        if not host.free(p) then
            M.drop(p, true)
        end
    end
end)

-- What to fetch, and where from.
function M.ask(p, t, b)
    local r = ROUND[b.kind]
    local res, n = r[2][1], r[2][2]
    M.drop(p, true)
    sacks[p] = { t = t, b = b, kind = b.kind, res = res, n = n, empty = true }
    local from = town.standing(t, r[3])
    local text = "Fetch " .. n .. " " .. town.good(res) .. " for the " .. string.lower(B[b.kind].name) .. ": press E at a warehouse" .. (if from then " or at the " .. string.lower(B[r[3]].name) else "")
    game.ui_set(p, "sack", text)
    sound.to(p, "bag_open", 0.3)
end

-- At a warehouse or a workplace, with an empty sack: is it filled here? True when it was.
function M.fetch(p, t, b)
    local s = sacks[p]
    if s and not s.empty and b.kind == "store" and s.t == t then
        host.note(p, "You put the " .. town.good(s.res) .. " back", 3)
        M.drop(p, true)
        return true
    elseif not s or not s.empty or s.t ~= t or (b.kind ~= "store" and ROUND[s.kind][3] ~= b.kind) then
        return false
    elseif s.b.gone then
        M.drop(p)
        return false
    elseif t.stock[s.res] < s.n then
        host.note(p, "The town has no " .. s.n .. " " .. town.good(s.res) .. " to spare", 4)
        M.drop(p)
        return true
    end
    t.stock[s.res] -= s.n
    t.dirty = true
    s.empty = nil
    sack_look(p, true)
    local e = game.entity(p)
    sound.at("pickup", e.pos, 0.4)
    game.ui_set(p, "sack", "Carry the " .. town.good(s.res) .. " to the " .. string.lower(B[s.kind].name) .. " (X puts it down)")
    return true
end

-- E at the post of a workplace.
function M.use(p, b)
    local t = b.t
    if not b.done or b.grow then
        host.note(p, "Builders are at work here", 3)
        return
    elseif M.fetch(p, t, b) then
        return
    elseif b.ore == 0 then
        host.note(p, "This mine is empty", 3)
        return
    elseif town.room(t, B[b.kind].makes) < 1 then
        host.note(p, "The warehouses are full of " .. town.good(B[b.kind].makes), 4)
        return
    end
    local needs = ROUND[b.kind][2]
    local s = sacks[p]
    if s and s.empty and s.b == b then -- (asked again: never mind)
        M.drop(p)
        return
    elseif needs and not (s and not s.empty and s.kind == b.kind) then
        M.ask(p, t, b)
        return
    end
    if needs then
        M.drop(p)
    end
    local S = { p = p, t = t, b = b, kind = b.kind, rounds = 0, total = 0, sack = needs and true or nil }
    jobs[p] = S
    game.ui_set(p, "k_scene", SCENE[b.kind])
    game.ui_set(p, "k_title", B[b.kind].name)
    game.ui_set(p, "k_made", nil)
    begin(S)
    host.open(p)
end

function M.closed(p)
    jobs[p] = nil
end

-- What a full sack held goes back to the town.
game.on("leave", function(p)
    local s = sacks[p]
    if s and not s.empty then
        s.t.stock[s.res] += s.n
    end
    sacks[p], jobs[p] = nil, nil
end)

return M
