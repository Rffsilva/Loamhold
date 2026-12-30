-- Crafting: the recipe book, the stations, and making things better or whole again.
-- world: none
--
-- The loop: find a new material, and the book shows what it makes; carry it to the station
-- that works it (kiln, workbench, forge, loom); what is made fills the crafter's tree, and what
-- was earned there opens the harder recipes. What there is to make is data in items.luau.
-- main.luau opens the screen (assets/ui/craft.glass) and passes clicks on.

local sound = require("sound")
local items = require("items")
local bag = require("bag")
local saves = require("saves")
local trees = require("trees")
local dev = require("dev")
local I = items.I
local M = {}

local host = {}
function M.setup(h)
    host = h
end

M.STATIONS = { { "workbench", "Workbench" }, { "forge", "Forge" }, { "loom", "Loom" } }
local NAME = { hand = "Workbench", workbench = "Workbench", forge = "Forge", loom = "Loom" }
local FIRST = 10 -- what the first of its kind is worth in the crafter's tree
local PIECES, WORN, SLOTS -- slots of the bag: see main.luau

function M.slots(armour, worn, all)
    PIECES, WORN, SLOTS = armour, worn, all
end

---------------------------------------------------------------- what a player has found and made

-- books[p] = { found = { [item] = true }, made = {}, fresh = { [recipe] = true }, tab, page, pick, at, note }
local books = {}

-- A set of items as text: a character for each six of them, in the order of items.ORDER.
local function write(set)
    local out, n = {}, 0
    for i, id in items.ORDER do
        n += if set[id] then 2 ^ ((i - 1) % 6) else 0
        if i % 6 == 0 or i == #items.ORDER then
            table.insert(out, string.char(48 + n))
            n = 0
        end
    end
    return table.concat(out)
end
local function read(text)
    local set = {}
    for i, id in items.ORDER do
        local n = string.byte(text or "", (i - 1) // 6 + 1)
        if n and ((n - 48) // 2 ^ ((i - 1) % 6)) % 2 == 1 then
            set[id] = true
        end
    end
    return set
end

local function book(p)
    local b = books[p]
    if not b then
        local text = saves.data(p, "cr_found")
        b = { found = read(text), made = read(saves.data(p, "cr_made")), fresh = {}, tab = "workbench", new = text == nil }
        books[p] = b
    end
    return b
end

function M.forget(p)
    books[p] = nil
end

function M.knows(p, r)
    if dev.free(p) then
        return true
    end
    local found = book(p).found
    for _, id in r.taught do
        if found[id] then
            return true
        end
    end
    return false
end

local function find(set, id)
    if set[id] then
        return
    end
    set[id] = true
    for _, other in items.LEADS[id] or {} do
        find(set, other)
    end
end

-- Looks at all a player carries: a thing never held before opens its pages of the book.
-- quiet: the first look in a world says nothing.
function M.look(p, slots)
    local b = book(p)
    local before
    for i = 1, SLOTS do
        local s = slots[i]
        if s and not b.found[s.id] then
            before = before or table.clone(b.found)
            find(b.found, s.id)
        end
    end
    if not before then
        b.new = false
        return false
    end
    saves.set_data(p, "cr_found", write(b.found))
    if b.new then
        b.new = false
        return true
    end
    local names, told = {}, {}
    for i, r in items.RECIPES do
        local knew, knows = false, false
        for _, id in r.taught do
            knew, knows = knew or before[id] == true, knows or b.found[id] == true
        end
        if knows and not knew then
            b.fresh[i] = true
            if not told[r.out] then
                told[r.out] = true
                table.insert(names, string.lower(I[r.out].label))
            end
        end
    end
    if #names > 0 then
        local more = #names - 4
        local text = "New in your recipe book: " .. table.concat(names, ", ", 1, math.min(4, #names)) .. (if more > 0 then " and " .. more .. " more" else "")
        host.later(p, function() -- (never in the place of a message still read)
            host.hint(p, text, 6)
            sound.to(p, "level_up_chime", 0.2)
        end)
        game.track("recipes", p)
    end
    return true
end

---------------------------------------------------------------- making

-- Why this player can't make a thing: the harder ones take a crafter.
function M.too_hard(p, r)
    local need = r.crafter
    if need and trees.earned(p, "crafter") < need and not dev.free(p) then
        return "Takes " .. need .. " points earned in the crafter's tree (" .. trees.earned(p, "crafter") .. " so far), yours or a friend's"
    end
    return nil
end

-- May r be made at this station? ("hand": in the bag.)
function M.here(p, r, station)
    return r.at == "hand" or r.at == station or dev.free(p)
end

local function why_not(p, r, station)
    if not M.here(p, r, station) then
        return "Made at a " .. string.lower(NAME[r.at])
    elseif M.too_hard(p, r) then
        return M.too_hard(p, r)
    elseif not host.affords(p, r.cost) then
        return "Not enough yet"
    end
    return nil
end

-- Something was made, `times` over: the tree, the quests, the first of its kind.
function M.made(p, r, times)
    local id, b = r.out, book(p)
    trees.did(p, "crafter", "made", times, times * (if I[id].tier then 4 * I[id].tier else 1))
    trees.made(p, id)
    for _ = 1, times do
        if not I[id].class and not r.better and game.random() < 0.08 * trees.rank(p, "spare") then
            host.give(p, id, r.n)
        end
    end
    if not b.made[id] then
        b.made[id] = true
        saves.set_data(p, "cr_made", write(b.made))
        trees.did(p, "crafter", "first", 1, FIRST)
    end
    host.flag(p, "made_" .. id)
    if I[id].tool == "pick" then
        host.flag(p, "made_pick")
        if I[id].tier >= 3 then
            host.flag(p, "iron_pick")
        end
    end
    sound.to(p, "craft", 0.4)
end

-- Make r from what is carried and worn. all: as many as there is for, 16 at most. Returns what to
-- say, and whether it went wrong.
function M.make(p, r, station, all)
    local why = why_not(p, r, station)
    if why then
        return why, true
    end
    local inv, free, k = host.inv(p), dev.free(p), 0
    repeat
        local piece = I[r.out].part and PIECES + I[r.out].part
        local on = piece and inv[piece]
        if not free then
            for id, n in r.cost do
                bag.take(inv, 1, SLOTS, id, n) -- (a piece worn, or the mace in the hand, may be made better)
            end
        end
        if on and not inv[piece] and r.n == 1 then
            inv[piece] = bag.new(r.out, 1) -- it was made better on the body
        else
            host.give(p, r.out, r.n)
        end
        k += 1
    until not all or k >= 16 or not host.affords(p, r.cost)
    M.made(p, r, k)
    return "Made " .. r.n * k .. " " .. string.lower(I[r.out].label), false
end

---------------------------------------------------------------- mending

-- What it takes to make a worn thing whole: { item, how many }, or nil.
local function mending(s)
    local d = s and I[s.id]
    if not d or not d.mend or not d.uses or s.left >= d.uses then
        return nil
    end
    local most = if d.part then ({ 3, 5, 4, 2 })[d.part] elseif d.tool == "shovel" then 1 else 3
    return { d.mend, math.max(1, math.ceil(most * (1 - s.left / d.uses))) }
end

local function to_mend(p, station)
    local list, inv = {}, host.inv(p)
    for i = 1, SLOTS do
        local m = mending(inv[i])
        if m and items.MENDS_AT[m[1]] == station then
            table.insert(list, { slot = i, by = m[1], n = m[2], share = inv[i].left / I[inv[i].id].uses })
        end
    end
    table.sort(list, function(a, b)
        return if a.share ~= b.share then a.share < b.share else a.slot < b.slot
    end)
    return list
end

local function mend(p, one)
    local inv = host.inv(p)
    if not dev.free(p) and not bag.take(inv, 1, SLOTS, one.by, one.n) then
        return "Mending takes " .. one.n .. " " .. string.lower(I[one.by].label), true
    end
    local s = inv[one.slot]
    s.left = I[s.id].uses
    sound.to(p, "craft", 0.4)
    trees.did(p, "crafter", "mended", 1, 2)
    game.track("mended", p)
    return "Mended: " .. string.lower(I[s.id].label), false
end

---------------------------------------------------------------- the small book in the bag

-- What the book in the bag (or beside the grid) shows: what is made there first, then the rest.
function M.short(p, station)
    local list = {}
    for _, at in { "hand", "workbench", "forge", "loom" } do
        for _, r in items.RECIPES do
            if r.at == at and M.knows(p, r) then
                table.insert(list, r)
            end
        end
    end
    book(p).short = list
    return list
end

function M.short_view(p, r, station)
    local names = {}
    for id, n in r.cost do
        table.insert(names, n .. " " .. string.lower(I[id].label))
    end
    table.sort(names)
    local why = why_not(p, r, station)
    return {
        icon = "i_" .. r.out, count = r.n, dim = why ~= nil,
        tip = I[r.out].label .. "\n" .. table.concat(names, ", ") .. "\n" .. (why or "Click to make"),
    }
end

-- The recipe behind slot n of it.
function M.short_at(p, n)
    return (book(p).short or {})[n]
end

---------------------------------------------------------------- the screen of a station

-- station: "workbench", "forge", "loom", or nil when the book is only read. r: the recipe to show.
function M.open(p, station, r)
    local b = book(p)
    b.at, b.note, b.page = station, nil, nil
    b.tab = station or (if r then (if r.at == "hand" then "workbench" else r.at) else b.tab)
    if r then
        b.pick = r.i
    end
    game.ui_set(p, "cr_tab", b.tab)
end

local function on_tab(r, tab)
    return r.at == tab or (tab == "workbench" and r.at == "hand")
end

function M.draw(p)
    local b = book(p)
    local station = b.at
    local pages, seen, list, unknown = {}, {}, {}, 0
    b.shown, b.pages = {}, {}
    for _, r in items.RECIPES do
        if not on_tab(r, b.tab) then
            continue
        elseif not M.knows(p, r) then
            unknown += 1
            continue
        end
        seen[r.page] = true
        if not b.page or b.page == r.page then
            table.insert(b.shown, r)
        end
    end
    local picked = false
    for _, r in b.shown do
        picked = picked or r.i == b.pick
    end
    if not picked then
        b.pick = b.shown[1] and b.shown[1].i
    end
    for i, id in items.PAGES do
        if seen[id] then
            table.insert(b.pages, id)
            table.insert(pages, { icon = "i_" .. id, on = b.page == id or nil, tip = I[id].label .. "\nOnly what this makes" })
        end
    end
    for k, r in b.shown do
        local why = why_not(p, r, station)
        list[k] = {
            slot = { icon = "i_" .. r.out, count = if r.n > 1 then r.n else nil, dim = why ~= nil or nil },
            name = I[r.out].label, on = r.i == b.pick, off = why ~= nil, new = b.fresh[r.i] or false,
        }
    end
    game.ui_set(p, "cr_pages", pages)
    game.ui_set(p, "cr_all", b.page == nil)
    game.ui_set(p, "cr_list", list)
    game.ui_set(p, "cr_tab", b.tab)
    game.ui_set(p, "cr_title", if station then NAME[station] else "Recipe book")
    game.ui_set(p, "cr_grid", station == "workbench")
    game.ui_set(p, "cr_more", if #list == 0 then "Nothing here yet. Find a new material, and what it makes is written down."
        elseif unknown > 0 then unknown .. " more " .. (if unknown == 1 then "recipe comes" else "recipes come") .. " with materials you have not found yet." else "You know everything that is made here.")
    -- how far the crafter's tree is, and what it opens next
    local earned, next_step = trees.earned(p, "crafter"), nil
    for _, r in items.RECIPES do
        if r.crafter and r.crafter > earned and (not next_step or r.crafter < next_step) then
            next_step = r.crafter
        end
    end
    game.ui_set(p, "cr_tree", "Crafter's tree: " .. earned .. " earned" .. (if next_step then ". Harder recipes at " .. next_step else ""))
    -- the recipe picked
    local r = b.pick and items.RECIPES[b.pick]
    game.ui_set(p, "cr_has", r ~= nil)
    if r then
        local d, needs = I[r.out], {}
        for _, id in items.ORDER do
            local n = r.cost[id]
            if n then
                local have = host.count(p, id)
                table.insert(needs, { slot = { icon = "i_" .. id, dim = have < n or nil, tip = I[id].label .. (if I[id].tip then "\n" .. I[id].tip else "") }, name = I[id].label, text = math.min(have, 999) .. " / " .. n, ok = have >= n })
            end
        end
        local why = why_not(p, r, station)
        game.ui_set(p, "cr_slot", { icon = "i_" .. r.out, count = if r.n > 1 then r.n else nil })
        game.ui_set(p, "cr_name", (if r.n > 1 then r.n .. " x " else "") .. d.label)
        game.ui_set(p, "cr_tip", d.tip or "A block to build with")
        game.ui_set(p, "cr_needs", needs)
        game.ui_set(p, "cr_why", why)
        game.ui_set(p, "cr_many", d.max > 1)
        game.ui_set(p, "cr_first", if not b.made[r.out] then "The first one is worth " .. FIRST .. " more in the crafter's tree" else nil)
    end
    -- worn things this station can mend
    b.mends = if station then to_mend(p, station) else {}
    local mends, inv = {}, host.inv(p)
    for k = 1, math.min(3, #b.mends) do
        local one = b.mends[k]
        local s = inv[one.slot]
        mends[k] = { slot = bag.view(s), name = I[s.id].label, text = one.n .. " " .. string.lower(I[one.by].label), off = not dev.free(p) and host.count(p, one.by) < one.n }
    end
    game.ui_set(p, "cr_mends", mends)
    game.ui_set(p, "cr_mend", #mends > 0)
    game.ui_set(p, "cr_note", b.note)
    game.ui_set(p, "cr_bad", b.bad)
end

function M.click(p, id, shift)
    local b = book(p)
    local kind, n = string.match(id, "^([%a_]+)%.?(%d*)$")
    n = tonumber(n)
    b.note, b.bad = nil, false
    if kind == "workbench" or kind == "forge" or kind == "loom" then
        b.tab, b.page = kind, nil
    elseif kind == "all" then
        b.page = nil
    elseif kind == "page" and n and b.pages[n] then
        b.page = if b.page == b.pages[n] then nil else b.pages[n]
    elseif kind == "recipe" and n and b.shown[n] then
        b.pick = b.shown[n].i
        b.fresh[b.pick] = nil
    elseif (kind == "make" or kind == "many") and b.pick then
        b.note, b.bad = M.make(p, items.RECIPES[b.pick], b.at, kind == "many" or shift)
    elseif kind == "mend" and n and b.mends[n] then
        b.note, b.bad = mend(p, b.mends[n])
    end
    sound.to(p, if b.bad then "ui_error" else "ui_click", if b.bad then 0.15 else 0.25)
end

return M
