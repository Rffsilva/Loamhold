-- world: none
-- The main menu and the pause screen: what they show, where a click goes, the camera behind
-- them, the character creator with its figure, and the settings of a person.
-- Every page is a screen of its own (assets/ui/title*.glass, pause.glass), so this script always
-- knows which one is up. Settings are kept with the person (game.data, keys me_...), not with a world.
local sound = require("sound")
local aiming = require("aim")
local friends = require("friends")
local on_server = require("on_server")
local version = require("version")
local gear = require("gear")
local people = require("people")
local M = {}
local host

local SCREEN = {
    main = "title", new = "title_new", worlds = "title_worlds", delete = "title_delete",
    hero = "title_hero", settings = "title_settings", friends = "title_friends", online = "title_online", sim = "title_sim", wait = "title_wait", pause = "pause",
}
local HOUR = 15.6 -- behind the menu it is always this late in the day: warm light from the west
local MAX_WORLDS = 6

local titles = {} -- player -> the main menu of a player who has it open
local pauses = {} -- player -> the same for the pause screen

---------------------------------------------------------------- settings

local VIEWS = { "Through my eyes", "Behind me" }
local USUAL = { me_view = VIEWS[1], me_fov = 75, me_bright = 100, me_colour = 100, me_tips = true, me_mini = true }
for key, v in sound.USUAL do
    USUAL[key] = v
end
local LIMITS = { me_fov = { 60, 110 }, me_bright = { 60, 180 }, me_colour = { 0, 150 }, me_nature = { 0, 100 },
    me_master = { 0, 150 }, me_music = { 0, 100 }, me_effects = { 0, 100 } }

local function setting(p, key)
    local v = game.data(p, key)
    if v == nil then
        return USUAL[key]
    end
    return v
end

-- What the person chose: view ("first" or "third"), fov (degrees), bright and colour
-- (1 is the usual), tips (true or false).
function M.settings(p)
    return {
        view = if setting(p, "me_view") == VIEWS[2] then "third" else "first",
        fov = setting(p, "me_fov"),
        bright = setting(p, "me_bright") / 100,
        colour = setting(p, "me_colour") / 100,
        tips = setting(p, "me_tips"),
    }
end

function M.mini(p) -- is the mini map wanted?
    return setting(p, "me_mini")
end

-- Their light, over that of the world. Left alone while it is as usual, so rain can still dim it.
local function light(p)
    local s = M.settings(p)
    local own = {}
    if s.bright ~= 1 then
        own.exposure = s.bright
    end
    if s.colour ~= 1 then
        own.saturation = s.colour
    end
    game.set_lighting(nil, p) -- (this also gives them the hour of the world again)
    if next(own) then
        game.set_lighting(own, p)
    end
    if titles[p] then
        game.set_time_of_day(HOUR, 0, p)
    end
end
M.light = light -- (after something else changed it, as a sandstorm does)

-- Their camera while they play. Call it too when something else has given the camera back.
function M.view(p)
    if titles[p] or not game.entity(p) then
        return
    end
    local s = M.settings(p)
    game.set_camera(aiming.camera(p, s.view == "third", s.fov, game.entity(p).rig), p)
    aiming.cursor(p)
end

-- Turns what they look at (degrees), as game.move cannot for a player: the camera is held that way for a moment.
local turned = {}
function M.turn(p, yaw)
    local e = game.entity(p)
    if titles[p] or not e then
        return
    end
    local s = M.settings(p)
    local cam = aiming.camera(p, s.view == "third", s.fov, e.rig)
    cam.yaw, cam.pitch = yaw, -4
    game.set_camera(cam, p)
    local mine = (turned[p] or 0) + 1
    turned[p] = mine
    game.after(0.15, function()
        if turned[p] == mine then
            turned[p] = nil
            if aiming.eyes(p) or aiming.third(p) then -- (not once a menu has the camera)
                M.view(p)
            end
        end
    end)
end

local function click(p, name)
    sound.to(p, name or "ui_click", 0.25)
end

local function show_settings(p)
    for key in USUAL do
        game.ui_set(p, key, setting(p, key))
    end
end

local function change(p, key, text)
    local v = text
    local limit = LIMITS[key]
    if limit then
        v = tonumber(text)
        if not v then
            return
        end
        v = math.clamp(math.floor(v + 0.5), limit[1], limit[2])
    elseif key == "me_tips" or key == "me_mini" then
        v = text == true or text == "true" or text == "1" or text == "on"
    elseif not table.find(VIEWS, text) then
        return
    end
    if v == setting(p, key) then
        return
    end
    game.set_data(p, key, v)
    game.ui_set(p, key, v)
    if sound.USUAL[key] then
        sound.changed(p)
        click(p)
    else
        light(p)
        M.view(p)
    end
    if host.changed then
        host.changed(p, key, v)
    end
end

---------------------------------------------------------------- the world behind the menu

-- The camera drifts along a long loop by the shore and looks out over the water.
-- Asking for the height of the ground takes time, so the land is looked over a little each tick.
local LOOP, STEPS = 260, 26
local heights = {} -- step of the loop -> how high the camera flies there

local function on_loop(k)
    local a = k / STEPS * 2 * math.pi
    return 36 + 9 * math.cos(a), 14 + 34 * math.sin(a), a
end

-- Above the ground and the trees around that step.
local function look_at_step(k)
    local x, z = on_loop(k)
    local top = 0
    for dx = -4, 8, 4 do
        for dz = -4, 4, 4 do
            top = math.max(top, game.ground(x + dx, z + dz) or 0)
        end
    end
    heights[k] = top + 5
end

local function drift(t, dt)
    t.along = (t.along + dt * STEPS / LOOP) % STEPS
    local k = math.floor(t.along)
    for _, near in { k, (k + 1) % STEPS } do
        if not heights[near] then
            look_at_step(near)
        end
    end
    local f = t.along - k
    f = f * f * (3 - 2 * f)
    local want = heights[k] + (heights[(k + 1) % STEPS] - heights[k]) * f
    t.y = if t.y then t.y + (want - t.y) * math.min(1, dt * 0.6) else want
    local x, z, a = on_loop(t.along)
    game.set_camera({
        view = "first", ease = 0,
        at = { x = x, y = t.y, z = z },
        look_at = { x = 120, y = t.y - 16, z = 10 + 45 * math.sin(a + 0.9) },
    }, t.p)
end

-- Where the figure stands: open, level ground with a free view from the camera, near the start.
local BACK = 4.3
local SPOTS = 35
local spots = {} -- number -> { pos, score }: the lower, the better

local function look_at_spot(i)
    local x = 46.5 - (i % 7) * 2
    local z = 18.5 + ({ 0, 5, -5, 10, -10 })[i // 7 + 1]
    local y = game.ground(x, z)
    if not y then
        spots[i] = nil
        return
    end
    local score = i * 0.02
    for d = 1, 5 do
        score += math.abs((game.ground(x - d, z) or y + 9) - y)
    end
    for d = 1, 5, 2 do
        score += math.max(0, (game.ground(x + d, z) or y) - y) * 0.5
    end
    -- in the sun, not under a tree
    for _, up in { 0.6, 1.6 } do
        if not game.can_see({ x = x, y = y + up, z = z }, { x = x - 14, y = y + up + 11, z = z }) then
            score += 3
        end
    end
    spots[i] = { pos = { x = x, y = y, z = z }, score = score }
end

local function free_spot(t)
    local best, best_score
    for i = 0, SPOTS - 1 do
        if not spots[i] and i < 7 then
            look_at_spot(i)
        end
        local one = spots[i]
        if one then
            local score = one.score
            for _, other in titles do
                if other ~= t and other.spot and math.abs(other.spot.z - one.pos.z) + math.abs(other.spot.x - one.pos.x) < 4 then
                    score += 50
                end
            end
            if not best_score or score < best_score then
                best, best_score = one.pos, score
            end
        end
    end
    return best or { x = 36.5, y = 20, z = 18.5 }
end

-- One step and one spot each tick, over and over with a rest between: the land may change.
local seen, rest_until = 0, 0
local function look_over()
    if game.time() < rest_until then
        return
    end
    if seen < STEPS then
        look_at_step(seen)
    end
    look_at_spot(seen)
    seen += 1
    if seen >= SPOTS then
        seen, rest_until = 0, game.time() + 10
    end
end

local function no_figure(t)
    if t.figure then
        gear.forget(t.figure)
        if game.entity(t.figure) then
            game.remove(t.figure)
        end
    end
    t.figure = nil
end

local FRONT = 168 -- how the figure is turned at first: to the camera, which is to the west
local function show_figure(p, t)
    t.spot = t.spot or free_spot(t)
    local s = t.spot
    if not t.figure or not game.entity(t.figure) then
        t.figure = game.spawn({ kind = "menu_figure", name = "", pos = { x = s.x, y = s.y + 0.02, z = s.z }, yaw = FRONT + t.turned_by, rig = "player", size = { x = 0.6, y = 1.8, z = 0.6 } })
        t.drawn = nil
    end
    if t.drawn ~= t.look then
        t.drawn = t.look
        people.body(t.figure, t.look, people.USUAL)
        gear.show(t.figure, nil, {}, false, false, nil, nil, nil, people.head(t.look))
    end
    -- it looks past the figure's side, so that it stands right of the panel; close for a face, back for a body
    local far, high, aside = if t.close then 1.75 else BACK, if t.close then 1.62 else 1.45, if t.close then 0.42 else 1.0
    game.set_camera({
        view = "first", fov = 58, ease = if t.staged then 0.35 else 0,
        at = { x = s.x - far, y = s.y + high, z = s.z },
        look_at = { x = s.x, y = s.y + (if t.close then 1.56 else 0.98), z = s.z - aside },
    }, p)
    t.staged = true
end

---------------------------------------------------------------- the pages

local function named(list, id)
    for _, one in list do
        if one.id == id then
            return one
        end
    end
    return list[1]
end

local function day_text(w)
    return if w.new then "not begun yet" else "day " .. (w.day or 1)
end

-- The world played last, or else the first there is.
local function last_world(p)
    local list = host.worlds(p)
    local slot = game.data(p, "me_last")
    for _, w in list do
        if w.slot == slot then
            return w, list
        end
    end
    return list[1], list
end

-- "My world", or "My world 2" when that is taken.
local function free_name(p)
    local taken = {}
    for _, w in host.worlds(p) do
        taken[w.name] = true
    end
    local n = 1
    while taken[if n == 1 then "My world" else "My world " .. n] do
        n += 1
    end
    return if n == 1 then "My world" else "My world " .. n
end

local function usual_hard()
    for _, h in host.hards do
        if h.id == "normal" then
            return h.id
        end
    end
    return host.hards[math.min(2, #host.hards)].id
end

-- A row of buttons to pick from: the screen has room for `most`, those without a name do not show.
local function show_choices(p, key, list, id, most)
    for i = 1, most do
        local one = list[i]
        game.ui_set(p, key .. "_" .. i, if one then one.name else nil)
        game.ui_set(p, key .. "_on_" .. i, if one and one.id == id then true else nil)
    end
end

local fill = {}

function fill.main(p)
    game.ui_set(p, "t_version", version)
    local w, list = last_world(p)
    game.ui_set(p, "t_go", if not w then "Play" elseif w.joined then "Join" else "Continue")
    game.ui_set(p, "t_where", if w then w.name .. ", " .. day_text(w) else "A new world, right away")
    game.ui_set(p, "t_have", #list > 0 and not on_server)
    game.ui_set(p, "t_own", friends.is_host(p))
    game.ui_set(p, "t_home", not friends.is_host(p))
    game.ui_set(p, "t_sim_ok", friends.is_host(p) and host.can_practise())
    game.ui_set(p, "t_shut", if friends.ONLINE_OPEN then nil else "Not available for now")
    game.ui_set(p, "t_who", if host.hero(p) == "" then "Make your own" else people.about(people.read(host.hero(p))))
end

function fill.new(p, t)
    local f = t.form
    game.ui_set(p, "t_name", f.name)
    game.ui_set(p, "t_seed", f.seed_text)
    show_choices(p, "land", host.lands, f.land, 6)
    show_choices(p, "hard", host.hards, f.hard, 4)
    game.ui_set(p, "t_land_about", named(host.lands, f.land).about)
    game.ui_set(p, "t_hard_about", named(host.hards, f.hard).about)
    game.ui_set(p, "t_who", people.about(people.read(f.hero)))
end

function fill.worlds(p, t)
    local last, list = last_world(p)
    t.list = list
    for i = 1, MAX_WORLDS do
        local w = list[i]
        game.ui_set(p, "w_name_" .. i, w and w.name)
        if w then
            game.ui_set(p, "w_land_" .. i, named(host.lands, w.land).name)
            game.ui_set(p, "w_day_" .. i, (if w.new then "Not begun yet" else "Day " .. (w.day or 1)) .. ", " .. named(host.hards, w.hard).name)
            game.ui_set(p, "w_last_" .. i, w == last)
        end
    end
    game.ui_set(p, "t_count", #list .. " of " .. MAX_WORLDS)
    game.ui_set(p, "t_free", #list < MAX_WORLDS)
end

function fill.delete(p, t)
    game.ui_set(p, "t_gone", t.gone.name)
    game.ui_set(p, "t_gone_day", day_text(t.gone))
end

-- The creator: a row of buttons or dots for some of what one can choose, an arrow to each side for the rest.
function fill.hero(p, t)
    for _, row in people.ROWS do
        local at = t.look[row.id] - row.from + 1
        game.ui_set(p, "kw_" .. row.id, people.word(t.look, row))
        for i = 1, row.n do
            game.ui_set(p, "k_on_" .. row.id .. "_" .. i, if i == at then true else nil)
        end
    end
    game.ui_set(p, "k_man", t.look.sex == 1)
    game.ui_set(p, "k_near", if t.close then "Farther" else "Closer")
    show_figure(p, t)
end

function fill.settings(p)
    show_settings(p)
end

-- The class last played in the fighting simulator, or the first.
local function sim_class(p)
    local id = game.data(p, "me_sim")
    for i, c in host.classes() do
        if c.id == id then
            return c, i
        end
    end
    return host.classes()[1], 1
end

function fill.sim(p)
    local c = sim_class(p)
    show_choices(p, "class", host.classes(), c.id, 24)
    show_choices(p, "role", host.roles, host.role(p).id, 3)
    game.ui_set(p, "c_name", c.name .. ": " .. c.label)
    game.ui_set(p, "c_about", c.about .. ".")
    for k = 1, 5 do
        local s = c.skills[k]
        game.ui_set(p, "c_skill_" .. k, s and s.name)
        game.ui_set(p, "c_tip_" .. k, s and s.tip)
        game.ui_set(p, "c_icon_" .. k, s and s.icon)
    end
end

function fill.friends(p)
    friends.show(p)
end

function fill.online(p)
    friends.show_online(p)
end

local function of(p)
    return titles[p] or pauses[p]
end

local function turn(p, page)
    local t = of(p)
    if t.page == "hero" and page ~= "hero" then
        no_figure(t)
        t.staged, t.y, t.spot = nil, nil, nil
    end
    t.page = page
    t.turned = game.time()
    if fill[page] then
        fill[page](p, t)
    end
    game.ui(p, SCREEN[page])
end

local function new_form(p, t)
    t.form = { name = free_name(p), land = host.lands[1].id, hard = usual_hard(), seed_text = "", hero = host.hero(p) }
end

local function back(p)
    local t = of(p)
    if t.page == "hero" then
        turn(p, t.hero_for)
    elseif t.page == "delete" then
        turn(p, "worlds")
    elseif (t.page == "settings" or t.page == "friends") and not titles[p] then
        turn(p, "pause")
    elseif t.page == "new" and t.from_worlds then
        turn(p, "worlds")
    elseif t.page ~= "main" and t.page ~= "wait" and t.page ~= "pause" then
        turn(p, "main")
    end
end

local function pick_hero(p, t, page)
    t.hero_for = page
    t.look, t.turned_by, t.close = people.read(if page == "new" then t.form.hero else host.hero(p)), 0, false
    turn(p, "hero")
end

-- Into a world: a short word on the screen, until the host calls M.close.
local function go(p, t, name, enter)
    game.ui_set(p, "t_going", name)
    turn(p, "wait")
    if enter() == false and titles[p] == t then
        click(p, "ui_error")
        turn(p, "main")
    end
end

local function play(p, t, w)
    game.set_data(p, "me_last", w.slot)
    go(p, t, w.name, function()
        return host.play(p, w.slot)
    end)
end

local function create(p, t)
    local f = t.form
    local before = {}
    for _, w in host.worlds(p) do
        before[w.slot] = true
    end
    go(p, t, f.name, function()
        local answer = host.create(p, { name = f.name, land = f.land, hard = f.hard, seed_text = f.seed_text, hero = f.hero })
        for _, w in host.worlds(p) do
            if not before[w.slot] then
                game.set_data(p, "me_last", w.slot)
            end
        end
        return answer
    end)
end

---------------------------------------------------------------- clicks and typing

local press = table.clone(friends.press) -- what a button does; those on both the main menu and the pause screen come first

function press.t_settings(p)
    turn(p, "settings")
end

function press.t_friends(p)
    turn(p, "friends")
end

function press.t_online(p)
    if friends.ONLINE_OPEN then
        turn(p, "online")
    end
end

function press.t_sim(p)
    turn(p, "sim")
end

function press.s_class(p, _, n)
    local c = host.classes()[n]
    if c then
        game.set_data(p, "me_sim", c.id)
        fill.sim(p)
    end
end

function press.s_role(p, _, n)
    if host.roles[n] then
        host.set_role(p, host.roles[n].id)
        fill.sim(p)
    end
end

function press.s_go(p, t)
    go(p, t, "Fighting simulator", function()
        return host.practise(p)
    end)
end

function press.t_back(p)
    back(p)
end

function press.me_reset(p)
    for key, v in USUAL do
        change(p, key, if type(v) == "boolean" then v else tostring(v))
    end
end

function press.close(p)
    pauses[p] = nil
    host.resume(p)
end

function press.t_leave(p)
    pauses[p] = nil
    host.leave(p)
end

function press.m_quit(p)
    host.quit(p)
end

function press.t_dev(p)
    pauses[p] = nil
    host.dev(p)
end

function press.t_trees(p)
    pauses[p] = nil
    host.trees(p)
end

function press.t_map(p)
    pauses[p] = nil
    host.map(p)
end

function press.t_pages(p)
    pauses[p] = nil
    host.pages(p)
end

function press.t_animals(p)
    pauses[p] = nil
    host.animals(p)
end

function press.t_play(p, t)
    local w = last_world(p)
    if w then
        play(p, t, w)
    else
        new_form(p, t)
        create(p, t)
    end
end

function press.t_new(p, t)
    if #host.worlds(p) >= MAX_WORLDS then
        turn(p, "worlds")
        return
    end
    t.from_worlds = t.page == "worlds"
    new_form(p, t)
    turn(p, "new")
end

function press.t_worlds(p)
    turn(p, "worlds")
end

function press.t_hero(p, t)
    pick_hero(p, t, "main")
end

function press.t_quit(p)
    host.quit(p)
end

function press.t_land(p, t, n)
    t.form.land = host.lands[n].id
    fill.new(p, t)
end

function press.t_hard(p, t, n)
    t.form.hard = host.hards[n].id
    fill.new(p, t)
end

function press.t_pick(p, t)
    pick_hero(p, t, "new")
end

function press.t_create(p, t)
    create(p, t)
end

function press.w_play(p, t, n)
    play(p, t, t.list[n])
end

function press.w_delete(p, t, n)
    t.gone = t.list[n]
    turn(p, "delete")
end

function press.t_delete(p, t)
    host.delete(p, t.gone.slot)
    if game.data(p, "me_last") == t.gone.slot then
        game.set_data(p, "me_last", nil)
    end
    turn(p, if #host.worlds(p) > 0 then "worlds" else "main")
end

-- k_<row>_<n>: this one; k_<row>_less and k_<row>_more: the one before or after it, round and round.
for _, row in people.ROWS do
    local function choose(p, t, n)
        t.look = people.with(t.look, row.id, row.from + (n - 1) % row.n)
        t.close = row.id ~= "sex" and row.id ~= "build" and row.id ~= "skin"
        fill.hero(p, t)
    end
    press["k_" .. row.id] = choose
    press["k_" .. row.id .. "_less"] = function(p, t)
        choose(p, t, t.look[row.id] - row.from)
    end
    press["k_" .. row.id .. "_more"] = function(p, t)
        choose(p, t, t.look[row.id] - row.from + 2)
    end
end

function press.h_any(p, t)
    t.look, t.close = people.any(game.random), false
    fill.hero(p, t)
end

local function turn_figure(p, t, by)
    t.turned_by = (t.turned_by + by) % 360
    game.move(t.figure, game.entity(t.figure).pos, FRONT + t.turned_by)
end

function press.h_left(p, t)
    turn_figure(p, t, 45)
end

function press.h_right(p, t)
    turn_figure(p, t, -45)
end

function press.h_near(p, t)
    t.close = not t.close
    fill.hero(p, t)
end

function press.h_take(p, t)
    local look = people.code(t.look)
    if t.hero_for == "new" then
        t.form.hero = look
    end
    host.set_hero(p, look)
    turn(p, t.hero_for)
end

game.on("ui_click", function(p, id, screen)
    local t = of(p)
    -- a click for a page that has just been left (Esc is both a click and a key) counts no more
    if not t or screen ~= SCREEN[t.page] then
        return
    end
    local name, n = string.match(id, "^(.-)_?(%d*)$")
    if name and press[name] then
        click(p)
        friends.stayed(p)
        press[name](p, t, tonumber(n) or 1)
    end
end)

game.on("ui_input", function(p, id, text, screen)
    local t = of(p)
    if not t or screen ~= SCREEN[t.page] then
        return
    end
    if t.page == "friends" and friends.input(p, id, text) then
        return
    elseif t.page == "online" then
        friends.input_online(p, id, text)
    elseif USUAL[id] ~= nil then
        change(p, id, text)
    elseif t.form and id == "t_name" then
        local name = string.match(text, "^%s*(.-)%s*$")
        t.form.name = if name == "" then free_name(p) else name
        game.ui_set(p, "t_name", t.form.name)
    elseif t.form and id == "t_seed" then
        t.form.seed_text = string.match(text, "^%s*(.-)%s*$")
        game.ui_set(p, "t_seed", t.form.seed_text)
    end
end)

---------------------------------------------------------------- opening and closing

-- The main menu. The host keeps the player still meanwhile (s.restoring, s.menu = "title").
function M.open(p, page)
    pauses[p] = nil
    aiming.off(p)
    local t = titles[p]
    if not t then
        t = { p = p, along = 0 }
        titles[p] = t
    end
    -- the body waits unseen and untouchable at the start, so that the place in view is the one around it
    game.hide(p, nil, { untouchable = true })
    game.move(p, { x = 36.5, y = (game.ground(36.5, 18.5) or 20) + 0.1, z = 18.5 })
    game.hold(p, nil)
    light(p)
    show_settings(p)
    sound.music(p, "music_menu")
    if page == "new" or not SCREEN[page or ""] then
        new_form(p, t)
    end
    if page == "hero" then
        pick_hero(p, t, "main")
    else
        turn(p, if page and fill[page] and page ~= "delete" then page else "main")
    end
end

-- Out of the main menu, into the game: camera, light and body are the player's again.
function M.close(p)
    local t = titles[p]
    if not t then
        return
    end
    no_figure(t)
    titles[p] = nil
    if not game.entity(p) then
        return
    end
    game.show(p)
    light(p)
    M.view(p)
    sound.music(p, nil)
    friends.entered(p)
    game.ui(p, "hud")
end

-- Is this one of the screens this script looks after?
function M.mine(screen)
    return screen == "pause" or string.sub(screen or "", 1, 5) == "title"
end

function M.is_open(p)
    return titles[p] ~= nil
end

-- The pause screen, over the game.
function M.pause(p)
    if titles[p] then
        return
    end
    pauses[p] = { p = p, page = "pause", turned = game.time() }
    game.ui_set(p, "t_dev_ok", host.dev ~= nil and (not host.dev_ok or host.dev_ok(p)))
    game.ui_set(p, "t_out", if host.practising() then "Leave the ring" else "Save and go to main menu")
    game.ui(p, SCREEN.pause)
end

-- Esc, as the "menu" action, while the main menu or the pause screen is up. True: dealt with
-- here (back a page, or nothing to go back to); false: the pause screen itself should close.
function M.esc(p)
    local t = of(p)
    if not t then
        return false
    end
    -- Esc also presses the page's own button, before or after this: it counts once
    if game.time() - (t.turned or -9) < 0.3 then
        return true
    end
    if t.page == "pause" then
        return false
    end
    back(p)
    return true
end

function M.setup(h)
    host = h
end

game.on("tick", function(dt)
    if next(titles) then
        look_over()
    end
    for p, t in titles do
        if game.entity(p) then
            game.hold(p, nil) -- (the game puts the arm back now and then)
            if t.page ~= "hero" then
                drift(t, dt)
            end
        end
    end
end)

game.on("leave", function(p)
    if titles[p] then
        no_figure(titles[p])
    end
    titles[p], pauses[p] = nil, nil
end)

return M
