-- Lending a hand: small jobs a player does at a workplace, like the ones villagers do there.
-- world: none
--
-- Each workplace has a post with a board; E there opens the job (assets/ui/task.glass). A job is a
-- picture of flat pieces: S.art is only looked at, S.bits are clicked (each has `fn`). A round done
-- puts goods in the stores and spurs on whoever works there (town.lend). Places that work with other
-- goods need a sack of them first, from a warehouse or from where they are made; it goes on the
-- player's back (S is kept in jobs[p], a sack in sacks[p]).
-- Places on the board are from its middle, x to the right and y down, in the screen's units.

local sound = require("sound")
local kit = require("kit/core")
local trees = require("trees")
local town = require("town")
local M = {}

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
    farm = { 8 }, camp = { 8 }, quarry = { 7 }, goldmine = { 4 }, coalpit = { 6 },
    mill = { 12, { "food", 20 }, "farm" }, sawmill = { 12, { "wood", 20 }, "camp" }, bakery = { 11, { "flour", 9 }, "mill" }, smithy = { 6, { "coal", 10 }, "coalpit" },
    kitchen = { 3 }, coffee = { 3 }, tea = { 3 }, dates = { 3 }, smokehouse = { 3 },
}
M.ROUND = ROUND
local NOISE = { farm = "dig_grass", camp = "dig_wood", quarry = "dig_stone", goldmine = "dig_sand", coalpit = "dig_stone", mill = "touch_wood", sawmill = "dig_wood", bakery = "touch_dirt", smithy = "dig_metal", kitchen = "touch_water", coffee = "dig_grass", tea = "dig_grass", dates = "dig_grass", smokehouse = "touch_wood" }

---------------------------------------------------------------- the board

-- What is behind the work: the open sky, or the inside of a place.
local BACK = { farm = "#A8CFDF", camp = "#7FA88E", quarry = "#B8CBD4", goldmine = "#6B5A48", coalpit = "#3E3A40", mill = "#C9B58E", sawmill = "#A8B890", bakery = "#D8C09A", smithy = "#4A3A38", kitchen = "#D8C8A8", coffee = "#A8C898", tea = "#B8D0D8", dates = "#E8D8A8", smokehouse = "#5C6A78" }

local function piece(x, y, w, h, c, more)
    local out = { x = x, y = y, w = w, h = h, c = c }
    for k, v in more or {} do
        out[k] = v
    end
    return out
end

local function draw(S)
    local bits = {}
    for i, b in S.bits do
        bits[i] = { x = b.x, y = b.y, w = b.w, h = b.h, c = b.c, t = b.t or "" }
    end
    local p = S.p
    game.ui_set(p, "k_art", S.art)
    game.ui_set(p, "k_bits", bits)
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
    S.art, S.bits, S.at, S.of, S.bad, S.tick, S.over = {}, {}, 0, 1, nil, nil, nil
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

local GOLD, GREEN, DIRT, WOOD, BARK, ROCK, DARK, SKIN, LIT = "#E8BC48", "#6FA83E", "#5A3D22", "#C99A5C", "#6A4526", "#8D959B", "#5C646A", "#F2E2BC", "#FFD95E"

local function shuffle(list)
    for i = #list, 2, -1 do
        local k = game.random(i)
        list[i], list[k] = list[k], list[i]
    end
    return list
end

-- Many small things in a tray, some of them wanted: { ground, right colours, wrong colours, how many
-- right, how many wrong, size, say, wrong text, stir (they move about after a mistake) }
local function sorting(S, o)
    S.say = o.say
    S.of = o.right
    table.insert(S.art, piece(0, 0, 900, 440, o.edge))
    table.insert(S.art, piece(0, 0, 868, 408, o.ground))
    local places = {}
    for x = -4, 4 do
        for y = -2, 2 do
            table.insert(places, { x * 92, y * 78 })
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
        local colors = if ok then o.yes else o.no
        table.insert(S.bits, piece(0, 0, o.w + game.random(-6, 6), o.h + game.random(-6, 6), colors[game.random(#colors)], { fn = function(_, b)
            if ok then
                good(S)
                table.remove(S.bits, table.find(S.bits, b))
                if S.at >= S.of then
                    done(S)
                end
            else
                bad(S, o.oops)
                if o.stir then
                    lay()
                end
            end
        end }))
    end
    lay()
end

-- A wheel turned by its handles, one after the other: calls `fn` after so many of them.
local function wheel(S, turns, fn, spokes, hub)
    local at, left = 1, turns
    local function lay()
        S.bits = {}
        for i = 1, 8 do
            local a = (i - 1) * math.pi / 4 - math.pi / 2
            table.insert(S.bits, piece(math.cos(a) * 190, math.sin(a) * 190, 74, 74, if i == at then LIT else spokes, { fn = function()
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
                    lay()
                end
            end }))
        end
        table.insert(S.bits, piece(0, 0, 150, 150, hub, { fn = function()
            bad(S, "Turn it by the bright handle")
        end }))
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
    table.insert(S.art, piece(0, 215, 1000, 70, DIRT))
    local green = { [game.random(4)] = true, [4 + game.random(5)] = true }
    S.of = 8
    local left = 7
    for i = 1, 9 do
        local x, h = -440 + (i - 1) * 110, 220 + game.random(0, 70)
        local color = if green[i] then GREEN else GOLD
        local ear = piece(x, 180 - h - 25, 52, 84, color)
        table.insert(S.art, ear)
        table.insert(S.bits, piece(x, 180 - h / 2, 40, h, color, { fn = function(_, b)
            if green[i] then
                bad(S, "Not ripe yet: leave the green ones")
                return
            end
            good(S)
            left -= 1
            table.remove(S.art, table.find(S.art, ear))
            table.remove(S.bits, table.find(S.bits, b))
            table.insert(S.art, piece(x, 165, 34, 36, "#B98F34")) -- the stubble
            table.insert(S.art, piece(-120 + left * 40, 236, 220, 16, GOLD)) -- and what fell
            if left == 0 then
                S.say = "Bind it into a sheaf"
                S.bits = { piece(0, 60, 260, 220, GOLD, { t = "Bind", fn = function()
                    good(S)
                    table.insert(S.art, piece(0, 60, 260, 220, GOLD))
                    table.insert(S.art, piece(0, 70, 280, 34, BARK))
                    done(S)
                end }) }
            end
        end }))
    end
end

function START.camp(S)
    S.of = 9
    local log = 1
    local function lay(hits)
        S.say = "Split the logs: strike where the mark is (" .. log .. " of 3)"
        local x = game.random(-90, 90)
        S.art = { piece(0, 200, 420, 90, BARK), piece(0, 160, 400, 24, WOOD), piece(0, 0, 280, 300, BARK), piece(0, -140, 280, 60, WOOD), piece(0, -140, 190, 34, "#B5854A") }
        if hits > 0 then
            table.insert(S.art, piece(0, -90 + hits * 40, 14, 80 + hits * 80, "#2E1C10"))
        end
        S.bits = { piece(x, -140, 64, 44, LIT, { fn = function()
            good(S)
            if hits < 2 then
                lay(hits + 1)
                return
            end
            S.bits, S.art = {}, { piece(0, 200, 420, 90, BARK), piece(-250, 60, 130, 300, BARK), piece(-190, 60, 26, 300, WOOD), piece(250, 60, 130, 300, BARK), piece(190, 60, 26, 300, WOOD) }
            log += 1
            if log > 3 then
                done(S)
            else
                S.bits = { piece(0, 60, 200, 220, BARK, { t = "Next log", fn = function()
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
    local depth, last = { 0, 0, 0, 0 }, 0
    local function lay()
        S.art = { piece(0, 90, 900, 300, ROCK), piece(0, -52, 900, 20, "#A9B1B7"), piece(0, 230, 900, 20, DARK) }
        S.bits = {}
        for i = 1, 4 do
            local x, d = -330 + (i - 1) * 220, depth[i]
            if d > 0 then
                table.insert(S.art, piece(x, -40 + d * 40, 12, d * 80, "#2A2E32"))
            end
            table.insert(S.bits, piece(x, -120 + d * 26, 60, 130 - d * 6, if i == last or d == 3 then DARK else "#C8D0D8", { fn = function()
                if d == 3 then
                    bad(S, "That one is in: strike the others")
                elseif i == last then
                    bad(S, "The stone would break there: strike another one first")
                else
                    good(S)
                    depth[i] += 1
                    last = i
                    local open, one = 0, 0
                    for k, n in depth do
                        if n < 3 then
                            open += 1
                            one = k
                        end
                    end
                    if open == 0 then
                        S.art = { piece(-235, 90, 430, 300, ROCK), piece(235, 90, 430, 300, ROCK), piece(-235, -52, 430, 20, "#A9B1B7"), piece(235, -52, 430, 20, "#A9B1B7") }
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
    sorting(S, { edge = BARK, ground = "#4A6B78", yes = { "#FFD24A", "#F0B830" }, no = { "#8A7A62", "#6A6258", "#A0917A", "#5C5850" }, right = 6, wrong = 24, w = 50, h = 42, stir = true, say = "Wash the gravel: pick out the gold", oops = "Only gravel. The water stirs it all up" })
end

function START.coalpit(S)
    sorting(S, { edge = BARK, ground = "#7A6A58", yes = { "#1C1E24", "#26282F" }, no = { "#8D959B", "#A3A9AE" }, right = 11, wrong = 14, w = 74, h = 60, say = "Fill the cart: only the black coal", oops = "That is stone: it does not burn" })
end

function START.mill(S)
    S.of = 18
    S.say = "Pour the wheat in"
    S.art = { piece(0, 40, 420, 300, WOOD), piece(0, -120, 300, 40, BARK) }
    S.bits = { piece(-340, 60, 170, 220, SKIN, { t = "Wheat", fn = function()
        good(S)
        S.say = "Turn the wheel: the bright handle, all the way round, twice"
        S.art = { piece(0, 0, 420, 24, BARK), piece(0, 0, 24, 420, BARK), piece(-400, 190, 160, 60, BARK) }
        wheel(S, 16, function()
            S.say = "Tie up the flour"
            S.art = { piece(0, 80, 260, 260, SKIN), piece(0, -70, 150, 60, "#FFFFFF") }
            S.bits = { piece(0, -36, 190, 40, BARK, { t = "Tie", fn = function()
                good(S)
                done(S)
            end }) }
        end, WOOD, ROCK)
    end }) }
end

function START.sawmill(S)
    S.of = 16
    S.say = "Lay the log on the bench"
    S.art = { piece(0, 150, 800, 40, BARK), piece(-300, 210, 40, 90, BARK), piece(300, 210, 40, 90, BARK) }
    local cut = 0
    local function lay()
        S.art = { piece(0, 150, 800, 40, BARK), piece(0, 60, 700, 140, "#7D5530"), piece(-340, 60, 30, 130, WOOD), piece(0, 60 - 70 + cut * 6, 10, cut * 12 + 4, "#2E1C10"), piece(if cut % 2 == 0 then -30 else 30, -30 + cut * 8, 560, 34, "#C8D0D8") }
        S.bits = {}
        for side = 0, 1 do
            table.insert(S.bits, piece(if side == 0 then -390 else 390, -30 + cut * 8, 110, 84, if cut % 2 == side then LIT else WOOD, { t = if side == 0 then "Pull" else "Push", fn = function()
                if cut % 2 ~= side then
                    bad(S, "To and fro: the bright handle is next")
                    return
                end
                good(S)
                cut += 1
                if cut < 12 then
                    lay()
                    return
                end
                S.say = "Stack the planks"
                S.art, S.bits = { piece(0, 150, 800, 40, BARK) }, {}
                each(S, { piece(-220, 60, 200, 40, WOOD), piece(0, 60, 200, 40, WOOD), piece(220, 60, 200, 40, WOOD) }, function()
                    done(S)
                end, function()
                    table.insert(S.art, piece(0, -190 + 46 * (S.of - S.at), 420, 38, WOOD))
                end)
            end }))
        end
    end
    S.bits = { piece(0, -60, 560, 130, "#7D5530", { t = "Log", fn = function()
        good(S)
        S.say = "Saw it through, to and fro"
        lay()
    end }) }
end

function START.bakery(S)
    S.of = 10
    S.say = "Flour and water into the trough"
    S.art = { piece(0, 120, 700, 160, BARK), piece(0, 105, 660, 110, "#4A3018") }
    local function oven()
        S.say = "Into the oven with it"
        S.art = { piece(150, 0, 560, 420, "#A8583C"), piece(150, 40, 360, 240, "#2A1A14"), piece(150, 145, 340, 26, "#FF9A3C") }
        S.bits = { piece(-340, 80, 200, 110, SKIN, { t = "Dough", fn = function()
            good(S)
            local time = 0
            local function lay()
                local k = if time < 3 then 1 elseif time < 7.5 then 2 else 3
                S.say = ({ "It bakes: wait until it is golden", "Golden: take it out", "It burns: take it out" })[k]
                S.bits = { piece(150, 70, 230, 110, ({ if time < 1.5 then SKIN else "#EBCB8C", "#D98A32", "#3A2416" })[k], { t = if k == 2 then "Take it" else "", fn = function()
                    if k == 1 then
                        bad(S, "Still pale: a moment more")
                        return
                    end
                    good(S)
                    S.share = if k == 3 then 0.5 else nil
                    table.insert(S.art, piece(-340, 80, 230, 110, if k == 3 then "#3A2416" else "#D98A32"))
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
                lay()
            end
        end }) }
    end
    local function knead(left)
        S.say = "Knead: press the dough down where it rises"
        S.art = { piece(0, 120, 700, 160, BARK), piece(0, 60, 560, 170, SKIN) }
        S.bits = { piece(game.random(-200, 200), -30, 130, 80, "#FFF6DC", { fn = function()
            good(S)
            if left > 1 then
                knead(left - 1)
            else
                oven()
            end
        end }) }
    end
    each(S, { piece(-300, -90, 170, 200, SKIN, { t = "Flour" }), piece(300, -90, 150, 200, "#4F86A8", { t = "Water" }) }, function()
        knead(6)
    end)
end

function START.smithy(S)
    S.of = 13
    local heat, struck = 0, 0
    local forge, anvil
    local function glow()
        return if heat > 75 then "#FFE27A" elseif heat > 50 then "#FF9A3C" elseif heat > 25 then "#C8442C" else "#5A3A38"
    end
    function forge()
        S.say = if struck == 0 then "Work the bellows until the iron glows yellow" else "It got cold: work the bellows again"
        S.art = { piece(180, 90, 520, 280, "#A8583C"), piece(180, -20, 440, 60, "#FF9A3C"), piece(180, -60, 300, 40, glow()) }
        S.bits = { piece(-320, 60 - (heat % 40), 230, 130 + heat % 40, BARK, { t = "Bellows", fn = function()
            good(S, if struck == 0 and heat < 80 then 1 else 0)
            heat += 25
            if heat >= 100 then
                anvil()
            else
                forge()
            end
        end }) }
    end
    function anvil()
        S.say = "Hammer the bright spots while it glows"
        S.art = { piece(0, 170, 260, 160, BARK), piece(0, 60, 620, 80, DARK), piece(0, 0, 460, 46, glow()) }
        S.bits = { piece(S.spot or 0, -6, 66, 60, "#FFFFFF", { fn = function()
            good(S)
            struck += 1
            S.spot = game.random(-190, 190)
            if struck < 8 then
                anvil()
                return
            end
            S.say = "Into the water with it"
            S.tick = nil
            S.art = { piece(0, 120, 520, 200, BARK), piece(0, 60, 480, 60, "#4F86A8") }
            S.bits = { piece(0, -90, 360, 50, "#FF9A3C", { t = "Quench", fn = function()
                good(S)
                S.spot = nil
                done(S)
            end }) }
        end }) }
        S.tick = function(_, dt)
            heat -= dt * 9
            if heat <= 25 then
                S.tick = nil
                forge()
            else
                S.art[3].c = glow()
            end
        end
    end
    forge()
end

function START.kitchen(S)
    S.of = 13
    local JARS = { { "Berries", "#C0364A" }, { "Sugar", "#F4F0E4" }, { "Honey", "#E0A030" }, { "Apples", "#7FA83E" } }
    local order, at = {}, 1
    for i = 1, 5 do
        order[i] = game.random(#JARS)
    end
    local function lay()
        S.say = "Into the pot, from left to right as it is written"
        S.art = { piece(0, -60, 340, 200, "#3A3E44"), piece(0, -150, 300, 30, "#C0364A") }
        for i, k in order do
            table.insert(S.art, piece(-160 + (i - 1) * 80, -225, 56, if i == at then 56 else 40, if i < at then "#33241A" else JARS[k][2]))
        end
        S.bits = {}
        for k, jar in JARS do
            table.insert(S.bits, piece(-330 + (k - 1) * 220, 160, 170, 150, jar[2], { t = jar[1], fn = function()
                if order[at] ~= k then
                    bad(S, "Not that one: look at the row above the pot")
                    return
                end
                good(S)
                at += 1
                if at <= #order then
                    lay()
                    return
                end
                S.say = "Stir it once round"
                S.art = { piece(0, 0, 460, 460, "#3A3E44"), piece(0, 0, 420, 420, "#8E2438") }
                wheel(S, 8, function()
                    done(S)
                end, "#C0364A", "#8E2438")
            end }))
        end
    end
    lay()
end

function START.coffee(S)
    sorting(S, { edge = "#3E5A26", ground = "#4F6A30", yes = { "#C8283A", "#B01E30" }, no = { "#7FB04A", "#93C05A" }, right = 10, wrong = 14, w = 48, h = 48, say = "Pick the red cherries, leave the green", oops = "Still green: leave it on the bush" })
end
function START.tea(S)
    sorting(S, { edge = "#24401C", ground = "#2F5224", yes = { "#C8E87A", "#D4F08A" }, no = { "#4F8A34", "#437A2C" }, right = 10, wrong = 16, w = 60, h = 36, say = "Pick the young, pale leaves", oops = "An old leaf: too bitter" })
end
function START.dates(S)
    sorting(S, { edge = BARK, ground = "#C9B07A", yes = { "#5A3018", "#6A3A1C" }, no = { "#E0B040", "#D0A034" }, right = 10, wrong = 14, w = 42, h = 58, say = "Pick the dark, sweet dates", oops = "Yellow: it is not ripe" })
end

function START.smokehouse(S)
    S.of = 9
    S.say = "Hang the fish up"
    S.art = { piece(0, -190, 860, 26, BARK) }
    local n = 0
    local list = {}
    for i = 1, 6 do
        table.insert(list, piece(-350 + (i - 1) * 140, 170, 110, 50, "#9FC4D8"))
    end
    each(S, list, function()
        S.say = "Light the fire under them"
        each(S, { piece(-150, 200, 130, 60, BARK, { t = "Wood" }), piece(0, 200, 130, 60, BARK, { t = "Wood" }), piece(150, 200, 130, 60, BARK, { t = "Wood" }) }, function()
            table.insert(S.art, piece(0, 180, 420, 70, "#FF9A3C"))
            done(S)
        end)
    end, function()
        table.insert(S.art, piece(-350 + n * 140, -110, 50, 130, "#9FC4D8"))
        n += 1
    end)
end

---------------------------------------------------------------- the way in

local function sack_look(p, on)
    pcall(if on then game.attach else game.detach, p, "torso", if on then "ld_coffee" else nil, if on then { offset = { x = -0.3, y = 0.1, z = 0 } } else nil)
end

function M.drop(p, back)
    local s = sacks[p]
    if s then
        if back and not s.empty then -- (what it holds goes back to the town)
            s.t.stock[s.res] += s.n
            s.t.dirty = true
        end
        sacks[p] = nil
        sack_look(p, false)
        game.ui_set(p, "sack", nil)
    end
end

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
    game.ui_set(p, "sack", "Carry the " .. town.good(s.res) .. " to the " .. string.lower(B[s.kind].name))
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
    game.ui_set(p, "k_back", BACK[b.kind])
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
