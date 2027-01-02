-- Loamhold: dig, craft, build, farm and fight your way to the Warden.
-- world: main
--
-- One tool is equipped, a weapon with skills. Tab changes between it and the bar of things.
-- The tool that is out says what the one bar at the bottom is:
--   no tool, or a tool to work with: nine things to use, 1 to 9 or the wheel
--   a class weapon: its five skills, 1 to 5 (classes, spells, combat.luau)
-- Left click is always the tool: mine, strike, shoot, till.
-- Right click is always the thing chosen on the bar: place, eat, throw; it also
-- opens stations and doors.
-- Making things: crafting.luau, with a station for each kind of work
-- T: the trees (trees.luau), what each way of playing has earned
-- M: the map of what you have seen (map.luau)
-- E or I: inventory and crafting     Q: drop one of the thing chosen
-- C: dodge (dodge.luau)
-- A suit moves you with F and R, and never takes Space or Shift (suits.luau).

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local items = require("items")
local bag = require("bag")
local land = require("land")
local classes = require("classes")
local combat = require("combat")
local spells = require("spells")
local school = require("school")
local suits = require("suits")
local nodes = require("nodes")
local wilds = { fields = require("fields"), places = require("places"), dungeon = require("dungeon"), warbands = require("warbands"), merchants = require("merchants"), boats = require("boats"), danger = require("danger") } -- (one name for seven: 200 is the limit)
local town = require("town")
local roads = require("roads")
local tasks = require("tasks")
local overview = require("overview")
local raid = require("raid")
local events = require("events")
local wonders = require("wonders")
local trains = require("trains")
local horses = require("horses")
local pets = require("pets")
local bosses = require("bosses")
local arena = require("arena")
local gear = require("gear")
local moves = require("moves")
local city = require("city")
local zombies = require("zombies")
local saves = require("saves")
local lands = require("lands")
local volcano = require("volcano")
local worlds = require("worlds")
local steps = require("steps")
local people = require("people")
local title = require("title")
local aiming = require("aim")
local dev = require("dev")
local trees = require("trees")
local feel = require("feel")
local on_server = require("on_server")
local guide = require("guide")
local foes = require("foes")
local stamina = require("stamina")
local dodge = require("dodge")
local shade = require("shade")
local void = require("void")
local horde = require("horde")
local tales = require("tales")
local map = require("map")
local crafting = require("crafting")
local utility = require("utility")
local explorer = require("explorer")
local I, B = items.I, items.B

game.set_digging(false) -- the engine's fine-voxel digging is replaced by blocks
game.set_fall_limit(0) -- a block stays where it was put
game.set_movement({ jump = 1.235, gravity = 24, walk = 4.4, run = 6.4 })
kit.screen("hud")
health.settings.regen = 0 -- food heals instead
health.settings.respawn_time = 3

local REACH = 5
local DAY_MINUTES = 14
local BAG = 36 -- slots 1 to 9 are the hotbar
local WORN = 40 -- 37 to 40: helmet, chestplate, leggings, boots
local TOOL = 41 -- the tool equipped: a weapon with skills
local SLOTS = 41
-- After those come the things worn for the place one goes to (utility.luau). They are saved by themselves.
local BOOK = 60 -- recipes there is room for beside the bag; the stations show all
crafting.slots(BAG, WORN, SLOTS)
people.SLOT = SLOTS + utility.SLOTS + 1 -- the clothes (people.luau), saved by themselves as well
-- Tab takes the tool out and puts it away, and so does G, which the screens said while Cubiq 0.18 lost every key after Tab.
-- X and Z are the things worn in the utility slots.
local KEYS = { primary = "MouseLeft", key0 = { "R", "0" }, own_menu = true, dive = { dodge.KEY, "Ctrl" }, controls = { dev = "F3", tool = { "Tab", "G" }, suit = "F", trees = "T", class = "V", map = "M", animals = "H", dodge = dodge.KEY } }
for i = 1, utility.SLOTS do
    KEYS.controls["wear" .. i] = utility.KEYS[i]
end
-- C also swims down: in water nobody dodges. (Alone on that key the engine would drop the dive, so Ctrl does it too.)
-- On a controller B dodges, LB takes the tool out, RB the thing on the bar, RS and Back are the suit's F and R.
if game.set_pad then -- (engine 0.17 and newer)
    game.set_pad({ scroll_up = false, drop = false, controls = { tool = "LB", suit = "RS", dodge = "B" }, key0 = "Back" })
end

---------------------------------------------------------------- players

local state = {}

local function st(p)
    local s = state[p]
    if not s then
        s = { inv = {}, hide = {}, grid = {}, keys = {}, sel = 1, food = 100, air = 100, next_hit = 0 }
        state[p] = s
    end
    return s
end

local function hint(p, text, seconds)
    local s = st(p)
    s.hint_turn = (s.hint_turn or 0) + 1
    local turn = s.hint_turn
    s.hint_till = game.time() + (seconds or 3)
    game.ui_set(p, "hint", text)
    game.after(seconds or 3, function()
        if state[p] and state[p].hint_turn == turn then
            game.ui_set(p, "hint", nil)
        end
    end)
end

-- A tip for beginners, `seconds` from now: it never takes the place of a message that is still read.
local function tip_later(p, seconds, fn)
    game.after(seconds, function()
        local left = state[p] and (state[p].hint_till or 0) - game.time() or 0
        if left > 0 then
            tip_later(p, left + 1, fn)
        else
            fn()
        end
    end)
end

-- Is the tool out (s.out)? Then the bar is its skills. Else the player builds and crafts, and the bar is things.
local function tool_out(p)
    local s = st(p)
    return s.out == true and s.inv[TOOL] ~= nil and not tasks.carried(p)
end

-- The thing chosen on the bar, for the right button; none while the bar is skills.
local function chosen(p)
    local s = st(p)
    return if tool_out(p) or tasks.carried(p) then nil else s.inv[s.sel]
end

-- The slot of what is in the hand: the tool that is out, else the thing chosen. A weapon with
-- skills only works from its own slot: on the bar it is a thing carried.
local function hand_slot(p)
    if tool_out(p) then
        return TOOL
    end
    local it = chosen(p)
    return if it and not I[it.id].equip then st(p).sel else nil
end

-- Is a tool with skills in the hand: a class weapon, or one of the explorer's?
local function skilled(p)
    return spells.class_of(p) ~= nil or explorer.tool_of(p) ~= nil
end

-- What is in the hand, for the left button.
local function held(p)
    local i = hand_slot(p)
    return i and st(p).inv[i]
end

-- What is worn in the utility slots: { slot -> item id }.
function utility.worn(p)
    local out, inv = {}, st(p).inv
    for i = 1, utility.SLOTS do
        out[i] = inv[SLOTS + i] and inv[SLOTS + i].id
    end
    return out
end

local function lower(id)
    return string.lower(I[id].label)
end

-- A player can have 256 saved values: of the many things made and placed only
-- those the quest asks for are kept, the rest is only counted.
local KEPT = { made_planks = true, made_pick = true, placed_workbench = true, placed_kiln = true, placed_lantern = true }

local function flag(p, key)
    if not KEPT[key] and (string.match(key, "^made_") or string.match(key, "^placed_") or string.match(key, "^cast_")) then
        local s = st(p)
        s.did = s.did or {}
        if not s.did[key] then
            s.did[key] = true
            saves.set_data(p, key, nil)
            game.track(key, p)
        end
        return
    end
    if not saves.data(p, key) then
        saves.set_data(p, key, true)
        game.track(key, p)
    end
end

---------------------------------------------------------------- what the screen shows


local function armour_cut(p)
    local cut = 0
    for i = BAG + 1, WORN do
        local a = st(p).inv[i]
        cut += if a then I[a.id].cut else 0
    end
    return cut
end

-- What the kinds of armour do besides: cloth, leather and metal (items.luau, combat.luau).
local function armour_does(p)
    local does = { sooner = 0, crit = 0, threat = 0 }
    for i = BAG + 1, WORN do
        local a = st(p).inv[i]
        for k in does do
            does[k] += a and I[a.id][k] or 0
        end
    end
    return does
end

local function show_vitals(p)
    local s = st(p)
    local max = health.max(p)
    local h = math.max(0, health.get(p))
    game.ui_set(p, "life", 100 * h / max)
    game.ui_set(p, "life_t", math.ceil(h) .. " / " .. math.floor(max))
    game.ui_set(p, "fed", math.clamp(s.food, 0, 100))
    game.ui_set(p, "air", if s.air < 100 then math.floor(s.air) else nil)
end

-- What is in the hand, seen by the player.
-- What gives light in the hand: { metres, colour, strength, flicker }.
local LAMPS = {
    lantern = { 11, "#ffc680", 2.2, 0.15 }, oil_lamp = { 22, "#ffb860", 3, 0.2 }, wall_lantern = { 11, "#ffc680", 2.2, 0.15 }, glowshard = { 8, "#8fe8ff", 1.6, 0 }, hearth = { 13, "#ff9a48", 2.8, 0.3 }, hollow_lantern = { 7, "#8dff6a", 1.2, 0.3 },
}

local function show_hand(p)
    local s = st(p)
    local it = held(p)
    local id = if it then it.id else ""
    local load = tasks.carried(p) -- goods for a workplace fill both arms
    spells.wield(p, id)
    explorer.wield(p, if load then nil else id)
    local shape = combat.shape(p)
    local paws = shape and shape.arm or nil
    local arm = paws or combat.of(p).arm or people.arm(p)
    local it2 = chosen(p)
    local pick = if it2 then it2.id else ""
    local look = school.look(p, id)
    id = if load then "carry_" .. load else id
    if s.hand_look ~= look and s.in_hand == id and not load then -- the same weapon in another light
        local model, how = gear.in_hand(if paws then nil else look)
        game.hold(p, model, arm, how)
    end
    s.hand_look = look
    if s.in_hand ~= id or s.arm ~= arm or s.picked ~= pick then
        local new = if load then "" elseif s.picked ~= pick and pick ~= "" then pick else id -- the name to show
        s.in_hand, s.arm, s.picked = id, arm, pick
        if s.lamp then
            game.unmark(s.lamp)
            s.lamp = nil
        end
        local glow = LAMPS[id] or LAMPS[pick]
        if glow then
            s.lamp = game.light(p, glow[1], { color = glow[2], strength = glow[3], flicker = glow[4], height = 1.2, side = 0.4, ahead = 0.4 })
        end
        local model, how = gear.in_hand(if it and not paws then look else nil)
        if load then
            model, how = gear.load(load, true)
        end
        game.hold(p, model, arm, how)
        s.name_turn = (s.name_turn or 0) + 1
        local turn = s.name_turn
        game.ui_set(p, "sel_name", if new ~= "" then I[new].label else nil)
        game.after(2, function()
            if state[p] and state[p].name_turn == turn then
                game.ui_set(p, "sel_name", nil)
            end
        end)
    end
    -- what everyone else sees: the item in the hand, the armour worn
    local animal = false
    for _, b in combat.of(p).buffs do
        animal = animal or b.form ~= nil or (b.rig ~= nil and not people.is_person(b.rig))
    end
    local inv = s.inv
    local function piece(i) -- a piece of armour that is set to be hidden protects all the same
        return if inv[BAG + i] and not s.hide[i] then inv[BAG + i].id else nil
    end
    local e = game.entity(p)
    local own = if e and e.rig == "player" then people.head(people.look(p), piece(1), false, piece(2)) else nil
    local shown = { piece(1), piece(2), piece(3), piece(4) }
    people.cover(p, shown)
    gear.show(p, if it then look else nil, shown, animal, suits.of(p) ~= nil, load, utility.worn(p), utility.gliding(p), own)
end

local affords, equip, take_out -- below

local function refresh(p)
    local s = st(p)
    combat.of(p).armour = armour_does(p)
    for i = 1, if s.menu then BAG else 9 do
        game.ui_set(p, "s" .. i, bag.view(s.inv[i], i == s.sel and not s.menu))
    end
    game.ui_set(p, "t1", bag.view(s.inv[TOOL], tool_out(p)) or { tip = "No tool equipped\nPut a weapon or an explorer's tool here, and Tab takes it out" })
    for i = 1, utility.SLOTS do
        local worn = s.inv[SLOTS + i]
        local view = worn and bag.view(worn)
        if view then
            view.tip ..= "\nKey: " .. utility.KEYS[i]
            view.cooldown_until, view.cooldown_for = utility.rest(p, worn.id)
        end
        game.ui_set(p, "w" .. i, view or { tip = "Nothing worn here\nPut on something from one of the lands: a hook, a lantern, a parachute ..." })
        game.ui_set(p, "wk" .. i, view and utility.KEYS[i] or nil)
    end
    people.show_slots(p, s)
    game.ui_set(p, "things", if tool_out(p) then nil else true)
    show_hand(p)
    game.ui_set(p, "armor", if s.menu ~= "bag" then (armour_cut(p) > 0 and math.round(armour_cut(p) * 100) or nil) else nil)
    if not s.menu then
        return
    end
    game.ui_set(p, "cur", bag.view(s.cur))
    if s.menu == "bag" then
        local on = suits.of(p)
        for i, suit in suits.LIST do
            game.ui_set(p, "u" .. i, {
                icon = "i_su_" .. suit.id, on = on == suit, dim = not trees.suit_open(p, suit.id) or nil,
                tip = suit.name .. "\n" .. suit.about .. "\n" .. suit.f .. "\n" .. suit.r .. "\n"
                    .. (if not trees.suit_open(p, suit.id) then "Beat " .. trees.suit_from(suit.id) .. " to wear it" elseif on == suit then "Click to take it off" else "Click to wear it"),
            })
        end
        for i = 1, 4 do
            local a = s.inv[BAG + i]
            game.ui_set(p, "a" .. i, if a then people.piece_view(s, i, a) else { icon = "i_ui_" .. items.PARTS[i], tip = "Put a " .. ({ "helmet", "chestplate", "pair of leggings", "pair of boots" })[i] .. " here" })
        end
        local cut = armour_cut(p)
        local does = combat.of(p).armour
        game.ui_set(p, "guard", if cut > 0 then "Armour " .. math.round(cut * 100) .. "%"
            .. (if does.sooner > 0 then ", skills " .. math.round(does.sooner * 100) .. "% sooner" else "")
            .. (if does.crit > 0 then ", critical +" .. math.round(does.crit * 100) .. "%" else "")
            .. (if does.threat > 0 then ", threat +" .. math.round(does.threat * 100) .. "%" else "") else "No armour on")
    end
    if s.menu == "bag" or s.menu == "bench" then
        for i = 1, 9 do
            game.ui_set(p, "g" .. i, bag.view(s.grid[i]))
        end
        local r = items.match(s.grid)
        s.recipe = r
        game.ui_set(p, "res", if r then bag.view(bag.new(r.out, r.n)) else nil)
        local station = if s.menu == "bench" then "workbench" else nil
        local known = crafting.short(p)
        for i = 1, BOOK do
            game.ui_set(p, "b" .. i, known[i] and crafting.short_view(p, known[i], station))
        end
    elseif s.menu == "craft" then
        crafting.draw(p)
    elseif s.menu == "chest" then
        for i = 1, 27 do
            game.ui_set(p, "c" .. i, bag.view(s.chest[i]))
        end
    elseif s.menu == "kiln" then
        local k = s.kiln
        for i, name in { "kin", "kfuel", "kout" } do
            game.ui_set(p, name, bag.view(k[i]))
        end
        game.ui_set(p, "kburn", if k.burn > 0 then math.ceil(100 * k.burn / math.max(k.full, 1)) else 0)
        game.ui_set(p, "kdone", math.floor(100 * k.done / items.SMELT_TIME))
    end
end

---------------------------------------------------------------- things lying in the world

local drops, drop_count = {}, 0

-- Where something let go at pos comes to rest.
local function rest_of(pos)
    local hit = game.hit_scan({ x = pos.x, y = pos.y + 0.2, z = pos.z }, { x = 0, y = -1, z = 0 }, 60, game.players())
    while hit and hit.id do
        hit = game.hit_scan({ x = pos.x, y = hit.point.y - 0.05, z = pos.z }, { x = 0, y = -1, z = 0 }, 60, game.players())
    end
    return if hit then hit.point.y else pos.y
end

local LIFT = 0.32 -- things float above the grass, not in it
local function spill(stack, pos, wait, push)
    if drop_count >= 160 then
        return
    end
    local at = { x = pos.x + (push and push.x or (game.random() - 0.5) * 0.5), y = pos.y, z = pos.z + (push and push.z or (game.random() - 0.5) * 0.5) }
    local flat = not B[stack.id] or stack.id == "door"
    local id = game.spawn({
        kind = "drop", name = I[stack.id].label, pos = at, model = "i_" .. stack.id, hover = true,
        scale = if stack.id == "bed" then 0.26 elseif flat then 0.62 else 0.36, size = { x = 0.25, y = 0.25, z = 0.25 },
    })
    drop_count += 1
    drops[id] = { stack = stack, at = at, fall = -2.6, floor = rest_of(at) + LIFT, ready = game.time() + (wait or 0.45), ends = game.time() + 300 }
    feel.glow(id, stack.id)
end

-- What a player's look and click go past: themselves, everyone's own animals (not with `touch`), and what lies
-- about, so a dropped log never hides the block behind it.
local function past(p, eye, touch)
    local s, list = st(p), { p }
    if s.satchel and game.entity(s.satchel) then
        table.insert(list, s.satchel)
    end
    local on = pets.riding(p) or wilds.boats.on(p)
    if on then
        table.insert(list, on)
    end
    if not touch then
        for _, id in pets.all() do
            table.insert(list, id)
        end
    end
    if drop_count > 0 then
        for id, d in drops do
            if math.abs(d.at.x - eye.x) < 7 and math.abs(d.at.z - eye.z) < 7 and #list < 60 then
                table.insert(list, id)
            end
        end
    end
    return list
end

-- Put things in the bag; what does not fit lands at their feet.
local function give(p, id, n, left)
    local s = st(p)
    local rest = bag.new(id, n, left)
    if I[id].equip and n == 1 and not s.inv[TOOL] then
        s.inv[TOOL], rest = rest, nil
        if not s.out then
            hint(p, I[id].label .. " equipped. Press Tab to take it out.", 4)
            s.tab_told = s.hint_turn
        end
    end
    if I[id].utility and n == 1 and not table.find(utility.worn(p), id) then
        for i = 1, utility.SLOTS do
            if rest and not s.inv[SLOTS + i] then
                s.inv[SLOTS + i], rest = rest, nil
                hint(p, I[id].label .. " put on. Its key is " .. utility.KEYS[i] .. ".", 4)
            end
        end
    end
    rest = rest and bag.put(s.inv, 1, BAG, rest)
    s.dirty = true
    if rest then
        local e = game.entity(p)
        if e then
            spill(rest, { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z }, 2)
        end
    end
    refresh(p)
end

-- What one looks like (people.luau): the clothes in their slot, and which pieces of armour show.
function people.changed(p, s)
    local it = s.inv[people.SLOT]
    people.wear(p, it and I[it.id].outfit)
end

function people.show_slots(p, s)
    game.ui_set(p, "o1", bag.view(s.inv[people.SLOT]) or { tip = "Your traveler's clothes\nClothes from the lands go here: they show wherever no armor does" })
    for i = 1, 4 do
        game.ui_set(p, "ah" .. i, if s.inv[BAG + i] and s.hide[i] then "hidden" else nil)
    end
end

function people.piece_view(s, i, it)
    local view = bag.view(it)
    view.tip ..= if s.hide[i] then "\nHidden: it still protects you. Right click shows it" else "\nRight click hides it from view"
    return view
end

function people.hide(p, s, i)
    s.hide[i] = not s.hide[i] or nil
    local text = ""
    for k = 1, 4 do
        text ..= if s.hide[k] then "1" else "0"
    end
    saves.set_data(p, "hide", text)
    sound.to(p, "equip", 0.3)
end

function people.come_in(p, s, look)
    s.inv[people.SLOT] = bag.decode(saves.data(p, "outfit"))[1]
    for i = 1, 4 do
        s.hide[i] = string.sub(saves.data(p, "hide") or "", i, i) == "1" or nil
    end
    local it = s.inv[people.SLOT]
    people.be(p, people.read(look), it and I[it.id].outfit)
end

-- Put a utility thing in a free slot of its own. False when there is none, or one like it is worn.
function utility.put_on(p, stack)
    local s = st(p)
    if table.find(utility.worn(p), stack.id) then
        return false
    end
    for i = 1, utility.SLOTS do
        if not s.inv[SLOTS + i] then
            s.inv[SLOTS + i] = stack
            return true
        end
    end
    return false
end

local function count(p, id)
    return bag.count(st(p).inv, 1, SLOTS, id)
end

local function take(p, id, n)
    local s = st(p)
    local ok = bag.take(s.inv, 1, BAG, id, n or 1)
    if ok then
        s.dirty = true
        refresh(p)
    end
    return ok
end

-- Use up one of the thing chosen on the bar.
local function use_up(p)
    local s = st(p)
    local it = s.inv[s.sel]
    if it then
        it.n -= 1
        if it.n <= 0 then
            s.inv[s.sel] = nil
        end
        s.dirty = true
        refresh(p)
    end
end

function affords(p, cost)
    if dev.free(p) then
        return true
    end
    for id, n in cost do
        if count(p, id) < n then
            return false
        end
    end
    return true
end

game.on("tick", function(dt)
    local now = game.time()
    local who
    for id, d in drops do
        if d.floor < d.at.y or d.fall < 2 then -- it hops up, then falls
            d.fall += 24 * dt
            d.at.y = math.max(d.floor, d.at.y - (d.fall - 2) * dt)
            game.move(id, d.at)
        end
        if now > d.ready then
            who = who or kit.players()
            if d.at.y <= d.floor + 0.6 or d.drawn then
                -- close by it comes to the player, unless their bag is full
                for _, q in who do
                    local dx, dy, dz = q.pos.x - d.at.x, q.pos.y + 0.5 - d.at.y, q.pos.z - d.at.z
                    local flat = dx * dx + dz * dz
                    if flat < 7.3 and flat > 0.25 and math.abs(dy) < 2 and not health.is_dead(q.id) and now > (st(q.id).full_bag or 0) then
                        local by = math.min(1, 7 * dt / math.sqrt(flat))
                        d.at.x, d.at.z = d.at.x + dx * by, d.at.z + dz * by
                        d.at.y += dy * by
                        d.floor, d.drawn = math.min(d.floor, d.at.y), true
                        game.move(id, d.at)
                        break
                    end
                end
            end
            for _, q in who do
                if not health.is_dead(q.id) and math.abs(q.pos.x - d.at.x) < 1.4 and math.abs(q.pos.z - d.at.z) < 1.4 and d.at.y - q.pos.y > -1.2 and d.at.y - q.pos.y < 2.2 then
                    local s = st(q.id)
                    local before, item = d.stack.n, d.stack.id
                    local rest = bag.put(s.inv, 1, BAG, d.stack)
                    if rest then
                        if now > (s.full_bag or 0) + 6 then
                            hint(q.id, "Your bag is full.", 2)
                        end
                        s.full_bag = now + 4
                    end
                    if not rest or rest.n < before then
                        feel.picked(q.id, I[item].label, before - (if rest then rest.n else 0))
                        sound.to(q.id, if item == "glowshard" or item == "gold" or item == "gold_bar" or item == "starstone" then "gem_pickup" else "pickup", 0.3)
                        s.dirty = true
                        refresh(q.id)
                        flag(q.id, "got_" .. item)
                    end
                    d.stack = rest
                    break
                end
            end
        end
        if not d.stack or now > d.ends then
            drops[id] = nil
            drop_count -= 1
            game.remove(id)
        end
    end
end)

-- Close by, things say what they are.
game.every(0.3, function()
    if drop_count == 0 then
        return
    end
    local who, named = kit.players(), 0
    for id, d in drops do
        local near = false
        for _, q in who do
            near = near or named < 12 and kit.dist(q.pos, d.at) < 6
        end
        local text = if near then I[d.stack.id].label .. (if d.stack.n > 1 then " x" .. d.stack.n else "") else nil
        named += if near then 1 else 0
        if d.text ~= text then
            d.text = text
            game.label(id, text, if text then { size = 21, height = 0.6, color = "#fff6d8" } else nil)
        end
    end
end)

-- What lies on a block that went falls on.
game.every(0.7, function()
    for id, d in drops do
        if d.at.y <= d.floor then
            local floor = rest_of(d.at) + LIFT
            if floor < d.floor - 0.1 then
                d.floor, d.fall = floor, 2
            elseif not d.stack.left and not d.settled then
                -- the same thing side by side becomes one heap
                d.settled = true
                for other, o in drops do
                    if other ~= id and o.settled and o.stack.id == d.stack.id and o.stack.n + d.stack.n <= I[o.stack.id].max and kit.dist(o.at, d.at) < 1.3 then
                        o.stack.n += d.stack.n
                        drops[id] = nil
                        drop_count -= 1
                        game.remove(id)
                        break
                    end
                end
            end
        end
    end
end)

-- The bar of the tree that grows, or that the tool in the hand belongs to.
local function show_tree(p)
    local tree, t = trees.shown(p)
    if tree then
        local n = trees.points(p, tree.id)
        game.ui_set(p, "xp", math.floor(100 * trees.full(t)))
        game.ui_set(p, "tree", tree.name .. (if n > 0 then " +" .. n else ""))
        game.ui_set(p, "tree_c", tree.color)
    end
end

-- What the trees' choices do to the body.
local function show_body(p)
    local max = trees.health(p)
    game.set_prop(p, "max_hp", max)
    if health.get(p) > max then
        game.set_prop(p, "hp", max)
    end
    combat.refresh(p)
    show_vitals(p)
end

-- Wear down what is in slot i by one use.
local function wear(p, i)
    local s = st(p)
    local it = s.inv[i]
    if not it or not I[it.id].uses then
        return
    elseif I[it.id].tree and game.random() < 0.12 * trees.rank(p, "care") then
        return
    end
    it.left -= 1
    s.dirty = true
    if it.left <= 0 then
        s.inv[i] = nil
        hint(p, "Your " .. lower(it.id) .. " broke.", 4)
        sound.to(p, "break", 0.4)
    end
    refresh(p)
end

---------------------------------------------------------------- the world, by cells

local function cell(v)
    return math.floor(v + 1e-6)
end

-- The cell a ray hit, and the one in front of it.
local function cells_of(hit)
    local n, at = hit.normal, hit.point
    local x, y, z = cell(at.x - n.x * 0.03), cell(at.y - n.y * 0.03), cell(at.z - n.z * 0.03)
    return x, y, z, x + math.round(n.x), y + math.round(n.y), z + math.round(n.z)
end

-- The height of the ground itself: not the trees on it.
local function ground_at(x, z)
    local y = game.ground(x, z)
    if not y then
        return nil
    end
    y = math.round(y)
    local cx, cz = math.floor(x), math.floor(z)
    for _ = 1, 14 do
        local name = land.name(cx, y - 1, cz)
        if name ~= "leaves" and name ~= "log" and name ~= "air" then
            break
        end
        y -= 1
    end
    return y
end

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

local function middle(x, y, z)
    return { x = x + 0.5, y = y + 0.3, z = z + 0.5 }
end

local function chest_key(t)
    return "c" .. land.key(t.x, t.y, t.z)
end

local LOOT = {
    { bread = 4, arrow = 12, coal = 8, bow = 1, iron_shovel = 1 }, { ingot = 5, lantern = 6, wool = 3, bone = 2, iron_sword = 1 },
    { starstone = 2, tonic = 2, gloom = 5, iron_plate = 1 }, { starstone = 3, ingot = 6, tonic = 3, star_boots = 1 },
    { cinnabar = 8, fireworks = 6, starstone = 2, tonic = 2, fire_cloth = 1 }, { cinnabar = 6, fireworks = 4, rock_tea = 4, starstone = 3, fire_cloth = 1 }, -- the pagodas (volcano.luau)
}

-- A chest that stands in a lost place: what it holds jumps out, for each player once.
-- (t.all: once for everybody together, as deep below.)
function wilds.hoard(p, t)
    local had = "," .. (saves.data(p, "hoards") or "") .. ","
    if t.emptied or string.find(had, "," .. t.hoard .. ",", 1, true) then
        hint(p, "Empty. You have been here before.", 3)
        return
    end
    local list = string.split(saves.data(p, "hoards") or "", ",")
    if list[1] == "" then
        table.remove(list, 1)
    end
    table.insert(list, t.hoard)
    while #list > 120 do
        table.remove(list, 1)
    end
    saves.set_data(p, "hoards", table.concat(list, ","))
    t.emptied = t.all
    local at = middle(t.x, t.y + 1, t.z)
    for i, l in wilds.places.LOOT[t.holds] do
        if game.random() < l[4] then
            local a = i * 1.3
            spill(bag.new(l[1], game.random(l[2], l[3])), at, 0.6, { x = math.cos(a) * 1.6, z = math.sin(a) * 1.6 })
        end
    end
    flag(p, "looted")
    trees.did(p, "explorer", "ruins", 1, if t.all then 120 else 25)
    kit.message(p, "Treasure!", 3)
    tales.find(p, true)
end

-- What is in a chest, as slots. A ruin's chest starts with its treasure.
local function chest_of(p, t)
    if t.hoard then
        return {}
    end
    if t.loot and not saves.data(p, "loot" .. t.loot) then
        flag(p, "loot" .. t.loot)
        local slots, k, lucky = {}, t.loot, explorer.lucky(p)
        for id, n in LOOT[t.loot] do
            repeat
                k = (k * 7 + 5) % 27
            until not slots[k + 1]
            slots[k + 1] = bag.new(id, if lucky then math.min(2 * n, I[id].max) else n)
        end
        saves.set_data(p, chest_key(t), bag.encode(slots, 27))
        flag(p, "looted")
        trees.did(p, "explorer", "ruins", 1, 40)
        explorer.opened(p, middle(t.x, t.y, t.z))
        kit.message(p, "Treasure!", 3)
        tales.find(p, true)
    end
    return bag.decode(saves.data(p, chest_key(t)))
end

-- Kilns go on working while nobody looks: one per cell, { in, fuel, out }.
local kilns = {}

local function kiln_of(p, t)
    local key = "k" .. land.key(t.x, t.y, t.z)
    local k = kilns[key]
    if not k then
        k = bag.decode(saves.data(p, key))
        k.burn, k.full, k.done, k.owner, k.key, k.at = 0, 1, 0, p, key, middle(t.x, t.y, t.z)
        kilns[key] = k
    end
    return k
end

local function save_kiln(k)
    if state[k.owner] then
        saves.set_data(k.owner, k.key, bag.encode(k, 3))
    end
end

game.every(0.25, function()
    for _, k in kilns do
        local made = k[1] and items.SMELT[k[1].id]
        local yield = k[1] and items.YIELD[k[1].id] or 1
        local room = made and (not k[3] or (k[3].id == made and k[3].n + yield <= 64))
        local before = k.done
        if k.burn <= 0 and made and room and k[2] and items.FUEL[k[2].id] then
            k.full = items.FUEL[k[2].id] * (1 + 0.08 * trees.rank(k.owner, "coals"))
            k.burn = k.full
            k[2].n -= 1
            if k[2].n == 0 then
                k[2] = nil
            end
            save_kiln(k)
        end
        if k.burn > 0 then
            k.burn -= 0.25
            if game.time() >= (k.crackle or 0) then
                k.crackle = game.time() + 0.6 + 1.1 * game.random()
                sound.at("kiln_fire", k.at, 0.35)
            end
            k.done = if made and room then k.done + 0.25 * (1 + 0.06 * trees.rank(k.owner, "fires")) else 0
            if k.done >= items.SMELT_TIME then
                k.done = 0
                k[1].n -= 1
                if k[1].n == 0 then
                    k[1] = nil
                end
                k[3] = k[3] or { id = made, n = 0 }
                k[3].n += yield
                trees.did(k.owner, "crafter", "smelted", 1, 2)
                sound.at("kiln_done", k.at, 0.35)
                save_kiln(k)
            end
        else
            k.done = 0
        end
        if k.burn > 0 or before ~= k.done then
            for p, s in state do
                if s.kiln == k then
                    refresh(p)
                end
            end
        end
    end
end)

-- Leaves with no trunk near wither, a few at a time.
local function wither(p, x, y, z)
    local function trunk_near(cx, cy, cz)
        for dx = -2, 2 do
            for dz = -2, 2 do
                for dy = -3, 1 do
                    if land.name(cx + dx, cy + dy, cz + dz) == "log" then
                        return true
                    end
                end
            end
        end
        return false
    end
    local todo = {}
    for dy = 4, -1, -1 do
        for dx = -2, 2 do
            for dz = -2, 2 do
                table.insert(todo, { x + dx, y + dy, z + dz })
            end
        end
    end
    local i = 0
    local timer
    timer = game.every(0.1, function()
        local n = 0
        while i < #todo and n < 6 do
            i += 1
            n += 1
            local c = todo[i]
            local name, t = land.name(c[1], c[2], c[3])
            if name == "leaves" and not t and not trunk_near(c[1], c[2], c[3]) then
                land.remove(p, c[1], c[2], c[3])
                sound.at("dig", middle(c[1], c[2], c[3]), 0.12, "leaves")
                local r = game.random()
                if r < 0.07 then
                    spill(bag.new("berries", 1), middle(c[1], c[2], c[3]))
                elseif r < 0.12 then
                    spill(bag.new("stick", 1), middle(c[1], c[2], c[3]))
                end
                n += 3
            end
        end
        if i >= #todo then
            game.cancel(timer)
        end
    end)
end

-- What a plant bears, for whoever picks it (who: whose world remembers it). It bears again after a while.
function wilds.pick(who, t, p)
    local plant = items.PLANTS[B[t.name].plant]
    local at = middle(t.x, t.y, t.z)
    land.remove(nil, t.x, t.y, t.z)
    land.set(who, plant.name .. "2", t.x, t.y, t.z, 0, true)
    spill(bag.new(plant.gives, game.random(plant.least, plant.most)), at)
    if game.random() < plant.again then
        spill(bag.new(plant.seed, 1), at)
    end
    sound.at("dig", at, 0.4, "leaves")
    trees.did(p, "builder", "grown", 1, 4, at)
end

-- Break the block in a cell: gone from the world, its item on the ground.
local function break_block(p, x, y, z, how)
    if arena.on() then
        return -- the ring stays as it is
    end
    local name, t = land.name(x, y, z)
    local b = B[name]
    if not b or not b.hard or town.owns(x, y, z) then
        return
    end
    local who = p -- whose saved world remembers it: the dead cities stand again next time
    if city.owns(x, y, z) then
        who = nil
    end
    local at = middle(x, y, z)
    if t then
        at = middle(t.x, t.y, t.z)
    end
    if name == "chest" then
        for _, stack in chest_of(p, t) do
            spill(stack, at)
        end
        saves.set_data(p, chest_key(t), nil)
    elseif name == "kiln" then
        local k = kiln_of(p, t)
        for i = 1, 3 do
            if k[i] then
                spill(k[i], at)
            end
        end
        kilns[k.key] = nil
        saves.set_data(p, k.key, nil)
    end
    -- a crop, a lantern or a door does not hang in the air
    if b.plant and string.sub(name, -1) == "3" then
        wilds.pick(who, t, p) -- its fruit first; the plant stays
        return
    end
    if name == "tilled" then
        local up, crop = land.name(x, y + 1, z)
        if crop and items.CROP[up] then
            break_block(p, x, y + 1, z, how or "uprooted")
        end
    end
    land.remove(who, x, y, z)
    pets.dug(p, x, y, z)
    if how ~= "lost" then
        if b.drop then
            spill(bag.new(b.drop, 1), at)
            if name == "log" and game.random() < 0.05 * trees.rank(p, "timber") then
                spill(bag.new("log", 1), at)
            elseif name == "stone" and game.random() < 0.01 * trees.rank(p, "eye") then
                spill(bag.new("coal", 1), at)
            end
        end
        local crop = items.CROP[name]
        if crop then
            local of, ripe = crop.of, crop.ripe
            local seeds = if not ripe then 1 elseif of.stays then game.random(0, 1) else game.random(1, 3)
            if seeds > 0 then
                spill(bag.new(crop.seed, seeds), at)
            end
            if ripe then
                spill(bag.new(of.gives, game.random(of.least, of.most) + (if game.random() < 0.06 * trees.rank(p, "green") then 1 else 0)), at)
                trees.did(p, "builder", "grown", 1, 4, at)
                flag(p, "harvested")
                if of.stays and how ~= "uprooted" then
                    land.set(who, of.name .. of.stays, x, y, z) -- the bush stays
                end
            end
        elseif name == "grass" and game.random() < 0.2 then
            spill(bag.new("seeds", 1), at)
        elseif name == "leaves" and game.random() < 0.15 then
            spill(bag.new("berries", 1), at)
        end
        if b.also then
            spill(bag.new(b.also, 1), at)
        end
        if b.xp then
            trees.did(p, "crafter", "ore", 1, b.xp, at)
            if who then
                explorer.mined(p, x, y, z)
            end
            if name == "star_ore" then
                trees.count(p, "crafter", "stars")
            end
            if game.random() < 0.12 * trees.rank(p, "veins") then
                spill(bag.new(b.drop, 1), at)
            end
        end
    end
    if not who then
        return
    end
    land.settle(p, x, y, z)
    if name == "log" and not t then
        game.after(0.4, function()
            wither(p, x, y, z)
        end)
    end
end

---------------------------------------------------------------- mining: hold the button

local function stop_mining(p)
    local s = st(p)
    if s.mining then
        s.mining = nil
        game.block_progress(p, 0)
    end
end

-- Seconds to break a block with what is in the hand, and whether it drops.
local function mining_time(p, b)
    if dev.quick(p) then
        return 0.05, true
    end
    local it = held(p)
    local d = it and I[it.id]
    local right = d and d.tool and d.tool == b.tool
    local keeps = not b.tier or (right and d.tier >= b.tier) or false
    local time = b.hard
    if right then
        time /= d.speed or items.SPEED[d.tier]
    end
    time /= 1 + 0.1 * trees.rank(p, "hands")
    return if keeps then time else time * 2.2, keeps
end

local maul_wall -- below
local TILLED = { grass = true, dirt = true, tilled = true }
local function mine(p, s, dt)
    if s.menu or s.restoring or arena.on() or health.is_dead(p) or skilled(p) or (held(p) and held(p).id == "bow") or not game.held(p, "primary") then
        stop_mining(p)
        s.beat = 0.07
        return
    end
    -- the arm the player sees strikes every 0.28 s: the sound keeps time with it
    s.beat = (s.beat or 0.07) - dt
    local struck = s.beat <= 0
    if struck then
        s.beat += 0.28
    end
    local dir, eye = aiming.of(p, past(p, select(2, game.aim(p)) or game.entity(p).pos))
    if dir and held(p) and held(p).id == "maul" and maul_wall(p, dir, eye) then
        stop_mining(p)
        return
    end
    local hit = dir and game.hit_scan(eye, dir, REACH, past(p, eye))
    if not hit or hit.id then
        stop_mining(p)
        return
    end
    local x, y, z = cells_of(hit)
    local hoe = held(p) ~= nil and held(p).id == "hoe"
    if wilds.fields.at(x, y + 1, z) then
        if struck then
            moves.dig(p)
            local got = wilds.fields.cut(x, y + 1, z, if hoe then 1 else 0)
            local at = middle(x, y + 1, z)
            for _ = 1, got.wheat or 0 do
                if game.random() < 0.4 then
                    spill(bag.new("wheat", 1), at)
                end
            end
            for _ = 1, (got.wheat or 0) + (got.grass or 0) do
                if game.random() < 0.18 then
                    spill(bag.new("seeds", 1), at)
                end
            end
        end
        stop_mining(p)
        return
    end
    if hoe and TILLED[land.name(x, y, z)] then
        stop_mining(p) -- a hoe turns soil over, it does not dig it out
        return
    end
    local key = land.key(x, y, z) .. (hand_slot(p) or "")
    local m = s.mining
    if not m or m.key ~= key then
        local name = land.name(x, y, z)
        local b = B[name]
        if not b or not b.hard then
            stop_mining(p)
            return
        elseif town.owns(x, y, z) then
            hint(p, "This belongs to the town. Take it down at the map table.", 2)
            stop_mining(p)
            return
        end
        local time, keeps = mining_time(p, b)
        m = { key = key, t = 0, time = time, keeps = keeps, name = name }
        if not keeps and game.time() > (s.told_tier or 0) then
            s.told_tier = game.time() + 6
            hint(p, "Too hard for this: it will crumble. Take a " .. ({ "wooden", "stone", "iron", "starstone" })[b.tier] .. " pick or better.", 4)
            sound.to(p, "ui_error", 0.12)
        end
        s.mining = m
    end
    m.t += dt
    if struck then
        game.effect("dust", hit.point, hit.normal, hit.material)
        if m.keeps and B[m.name].tier then
            require("flair").spark(hit.point, hit.normal)
        end
        feel.chip(p, hit.point, hit.normal, m.name)
        moves.dig(p)
        sound.at("dig", hit.point, 0.34, hit.material)
    end
    if m.t < m.time then
        game.block_progress(p, m.t / m.time)
        return
    end
    stop_mining(p)
    game.effect("debris", middle(x, y, z), { x = 0, y = 1, z = 0 }, hit.material)
    feel.broke(p, middle(x, y, z), m.name)
    sound.at("dig", hit.point, 0.6, hit.material)
    break_block(p, x, y, z, if m.keeps then nil else "lost")
    trees.did(p, "crafter", "dug", 1, 1, middle(x, y, z), 1)
    if not m.keeps then
        local tier = B[m.name].tier
        hint(p, "It crumbled. That takes a " .. ({ "wooden", "stone", "iron", "starstone" })[tier] .. " pick or better.", 4)
    elseif m.name == "log" then
        flag(p, "got_log")
    elseif m.name == "stone" then
        flag(p, "got_stone")
    end
    if held(p) and I[held(p).id].tool then
        wear(p, hand_slot(p))
    end
end

---------------------------------------------------------------- placing

local function in_the_way(x, y, z, x2, y2, z2)
    for _, q in kit.players() do
        for _, c in { { x, y, z }, { x2 or x, y2 or y, z2 or z } } do
            if q.pos.x > c[1] - 0.3 and q.pos.x < c[1] + 1.3 and q.pos.z > c[3] - 0.3 and q.pos.z < c[3] + 1.3 and q.pos.y < c[2] + 0.98 and q.pos.y + 1.79 > c[2] then
                return true
            end
        end
    end
    return false
end

-- 0 to 3: the way a player looks (see land.luau).
local function turn_of(aim)
    if math.abs(aim.x) > math.abs(aim.z) then
        return if aim.x > 0 then 3 else 1
    end
    return if aim.z > 0 then 0 else 2
end

local wake_warden -- below

local function place(p, hit, aim)
    local it = chosen(p)
    local name = it and it.id
    if not name or not B[name] or arena.on() then
        return false
    end
    local _, _, _, x, y, z = cells_of(hit)
    local turn = turn_of(aim)
    local x2, y2, z2 = land.second(name, x, y, z, turn)
    local free = land.open(x, y, z) and (not x2 or land.open(x2, y2, z2))
    if not free or in_the_way(x, y, z, x2, y2, z2) or y < -43 or y > 78 then
        return false
    end
    if name == "house_map" and not map.room(p) then
        hint(p, "You have " .. map.HOUSES .. " house maps standing. Take one down first.", 4)
        return false
    end
    if name == "heartstone" and #game.entities("warden") > 0 then
        hint(p, "The Warden is already awake.", 3)
        return false
    end
    local made = name
    if name == "lantern" and math.abs(hit.normal.y) < 0.5 then
        made = "wall_lantern"
        turn = turn_of({ x = -hit.normal.x, z = -hit.normal.z })
    end
    land.set(p, made, x, y, z, turn)
    if name == "house_map" then
        map.placed(p, x, y, z)
        hint(p, "Right click the map to draw on it what you know. Everyone who comes here can.", 7)
    end
    use_up(p)
    moves.swing(p, "use")
    sound.at("build", middle(x, y, z), 0.45, B[name].fill or "planks")
    if name == "sand" then
        -- let go in the air, it falls
        game.after(0.15, function()
            if land.name(x, y - 1, z) == "air" and land.name(x, y, z) == "sand" then
                land.remove(p, x, y, z)
                local floor = y
                while floor > y - 40 and land.name(x, floor - 1, z) == "air" do
                    floor -= 1
                end
                land.set(p, "sand", x, floor, z)
            end
        end)
    end
    flag(p, "placed_" .. name)
    trees.did(p, "builder", "placed", 1, 1, middle(x, y, z), 1)
    if name == "heartstone" then
        wake_warden(p, middle(x, y, z))
    end
    return true
end

---------------------------------------------------------------- inventory, crafting, chests, kilns

local function close_menu(p)
    local s = st(p)
    if not s.menu then
        return
    end
    if s.menu == "town" then
        overview.close(p)
        title.view(p)
        game.set_keys(KEYS, p)
        s.in_hand = nil
        s.last_y = nil
    end
    -- what is on the mouse and the grid goes back in the bag
    local back = { s.cur }
    for i = 1, 9 do
        table.insert(back, s.grid[i])
        s.grid[i] = nil
    end
    s.cur = nil
    if s.menu == "task" then
        tasks.closed(p)
    end
    if s.menu == "map" then
        map.close(p)
    end
    wilds.merchants.closed(p)
    if s.menu == "chest" then
        sound.at("chest_shut", game.entity(p).pos, 0.3)
        tales.shut(p)
    elseif s.menu == "bag" or s.menu == "bench" or s.menu == "craft" then
        sound.to(p, "bag_open", 0.2)
    end
    s.menu, s.chest, s.kiln, s.stores = nil, nil, nil, nil
    s.shut = game.time()
    game.ui(p, "hud")
    game.ui_set(p, "cur", nil)
    for _, stack in back do
        give(p, stack.id, stack.n, stack.left)
    end
    refresh(p)
end

local function open_menu(p, menu)
    local s = st(p)
    stop_mining(p)
    s.menu = menu
    refresh(p)
    game.ui(p, menu)
    game.ui_set(p, "hint", nil)
end

-- At the map table: up above the town.
local function open_table(p, pos)
    local b = town.building_at(pos.x, pos.z)
    local t = b and b.t
    local s = st(p)
    stop_mining(p)
    suits.let_go(p)
    if t and overview.open(p, t) then
        s.menu = "town"
        game.ui_set(p, "hint", nil)
        flag(p, "ran_town")
    else
        s.menu = nil
    end
end

-- At the goods in a warehouse: what the town has, and players put in what they carry.
local GOOD_LOOKS = { food = "wheat", wood = "log", fish = "smoked_fish", iron = "ingot" }
local function lend_hand(p, pos)
    local b = town.building_at(pos.x, pos.z)
    if b then
        tasks.use(p, b)
    end
end
local function draw_stores(p)
    local t = st(p).stores
    if not t or not town.towns[t.name] then
        close_menu(p)
        return
    end
    local cap, goods, posts, busy, wait = town.cap(t), {}, 0, 0, 0
    for i, res in town.KINDS do
        local have, name = math.floor(t.stock[res]), town.good(res)
        if i > 5 and have < 1 then
            continue -- (made, or a treat, and the town has none)
        end
        table.insert(goods, { name = string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2), icon = { icon = "i_" .. (GOOD_LOOKS[res] or res) }, have = have, cap = math.max(1, cap), text = have .. " / " .. cap, color = town.TINT[res], full = have >= cap })
    end
    for _, b in t.builds do
        posts += if b.done then b.want or 0 else 0
    end
    for _, u in t.units do
        busy += if u.job.type == "staff" then 1 else 0
        wait += if u.job.type == "idle" and not u.def.soldier then 1 else 0
    end
    game.ui_set(p, "st_goods", goods)
    game.ui_set(p, "st_line", busy .. " of " .. posts .. " places at work are filled. " .. wait .. (if wait == 1 then " villager has" else " villagers have") .. " nothing to do.")
end

local function open_stores(p, pos)
    local b = town.building_at(pos.x, pos.z)
    if not b or tasks.fetch(p, b.t, b) then
        return
    end
    st(p).stores = b.t
    game.ui_set(p, "st_note", nil)
    draw_stores(p)
    open_menu(p, "stores")
    sound.at("chest_open", pos, 0.35)
end

local function click_stores(p, id)
    if st(p).stores and id == "put" then
        game.ui_set(p, "st_note", town.deposit(st(p).stores, p))
        sound.to(p, "ui_click", 0.2)
        draw_stores(p)
    end
end

-- At the market: the town's goods for things a player can use, a column for each sort of thing.
local function draw_market(p)
    local t = st(p).stores
    if not t or not town.towns[t.name] then
        close_menu(p)
        return
    end
    local ids = {}
    st(p).goods = ids
    for _, shelf in town.SHELVES do
        local list = {}
        for _, o in town.TRADES[shelf] do
            local d, why = I[o[2]], town.no_trade(t, o)
            local own = o[4][if o[2] == "smoked_fish" then "fish" else o[2]]
            if o[1] > t.age + 1 or (shelf == "treat" and own and why) then
                continue -- (the next age's show, as something to look forward to; treats only where there are any)
            end
            table.insert(list, {
                slot = { icon = "i_" .. o[2], count = o[3], dim = why ~= nil or nil }, name = d.label, off = why ~= nil,
                cost = if o[1] > t.age then why else town.cost_text(o[4]), poor = why ~= nil and o[1] <= t.age, later = o[1] > t.age,
                about = if shelf == "treat" and own then math.floor(t.stock[if o[2] == "smoked_fish" then "fish" else o[2]]) .. " in the stores" elseif d.food and d.food > 0 then "feeds " .. d.food elseif d.heals then "heals " .. d.heals else "",
            })
            ids[shelf .. "." .. #list] = o
        end
        game.ui_set(p, "m_" .. shelf, list)
        game.ui_set(p, "m_no_" .. shelf, #list == 0)
    end
    local have = {}
    for _, res in town.KINDS do
        if t.stock[res] >= 1 and not town.TREATS[res] and not table.find(town.BROUGHT, res) then
            table.insert(have, { icon = { icon = "i_" .. (GOOD_LOOKS[res] or res) }, n = math.floor(t.stock[res]) })
        end
    end
    game.ui_set(p, "m_have", have)
    game.ui_set(p, "m_saw", t.stock.planks >= 1)
    local full = town.room(t, "wood") < town.BACK
    game.ui_set(p, "m_few", full or t.stock.planks < 10)
    game.ui_set(p, "m_some", full or t.stock.planks < 50)
    game.ui_set(p, "m_full", full)
end

local function open_market(p, pos)
    local b = town.building_at(pos.x, pos.z)
    if not b then
        return
    end
    st(p).stores = b.t
    game.ui_set(p, "m_note", nil)
    draw_market(p)
    open_menu(p, "market")
    sound.at("coin", pos, 0.3)
end

local function click_market(p, id)
    local t, why = st(p).stores, nil
    local o = (st(p).goods or {})[id]
    if not t then
        return
    elseif o then
        why = town.trade(t, o, p)
        game.ui_set(p, "m_note", why)
        game.ui_set(p, "m_bad", why ~= nil)
        sound.to(p, if why then "ui_error" else "coin", 0.25)
    elseif town.UNSAW[id] then
        local text, done = town.unsaw(t, town.UNSAW[id])
        game.ui_set(p, "m_note", text)
        game.ui_set(p, "m_bad", not done)
        sound.to(p, if done then "coin" else "ui_error", 0.25)
    elseif id == "put" then
        game.ui_set(p, "m_note", town.deposit(t, p))
        game.ui_set(p, "m_bad", false)
        sound.to(p, "ui_click", 0.2)
    end
    draw_market(p)
end

game.every(0.5, function()
    for _, p in game.players() do
        if state[p] and state[p].menu == "stores" then
            draw_stores(p)
        elseif state[p] and state[p].menu == "market" then
            draw_market(p)
        end
    end
end)

crafting.setup({
    inv = function(p)
        return st(p).inv
    end,
    affords = affords, count = count, give = give, hint = hint, flag = flag,
    later = function(p, fn)
        tip_later(p, 0.1, function()
            if state[p] then
                fn()
            end
        end)
    end,
})

-- At a workbench, forge or loom; station nil: the recipe book, to read.
local function open_craft(p, station, recipe)
    close_menu(p)
    crafting.open(p, station, recipe)
    open_menu(p, "craft")
    sound.to(p, "bag_open", 0.3)
end

local function craft_from_grid(p, s)
    local r = items.match(s.grid)
    if not r or crafting.too_hard(p, r) then
        return nil
    end
    for i = 1, 9 do
        local g = s.grid[i]
        if g then
            g.n -= 1
            if g.n == 0 then
                s.grid[i] = nil
            end
        end
    end
    crafting.made(p, r, 1)
    return r
end

-- Put a suit on (nil: take it off).
local function wear_suit(p, id)
    local suit = suits.wear(p, id)
    saves.set_data(p, "suit", id)
    show_hand(p)
    if not suit then
        sound.to(p, "equip", 0.3)
    else
        flag(p, "wore_suit")
        hint(p, suit.name .. ". " .. suit.f .. ". " .. suit.r .. ".", 10)
    end
end

local open_trees, open_elements, open_map -- below

packed = {} -- who has packed a llama (counted once)
local function click_slot(p, id, right, shift)
    if overview.click(p, id) then
        return
    end
    local s = st(p)
    if not s.menu then
        return
    end
    s.dirty = true
    local kind, n = string.match(id, "^(%a+)(%d*)$")
    n = tonumber(n)
    if kind == "close" then
        close_menu(p)
        return
    elseif kind == "k" then -- a skill of the bar, in the inventory
        local class = spells.class_of(p)
        if class and class.new then
            close_menu(p)
            open_elements(p)
        end
        return
    elseif id == "to_trees" then
        close_menu(p)
        open_trees(p)
        return
    elseif kind == "u" and suits.LIST[n] then
        local suit = suits.LIST[n]
        if trees.suit_open(p, suit.id) then
            wear_suit(p, if suits.of(p) == suit then nil else suit.id)
            sound.to(p, "ui_click", 0.25)
        else
            game.ui_set(p, "note", "Beat " .. trees.suit_from(suit.id) .. " to wear the " .. suit.name)
            sound.to(p, "ui_error", 0.2)
        end
    elseif kind == "b" and crafting.short_at(p, n) then
        -- the recipe book: make it straight from what is carried, or see at which station
        local r, station = crafting.short_at(p, n), if s.menu == "bench" then "workbench" else nil
        if not crafting.here(p, r, station) then
            open_craft(p, nil, r)
            return
        end
        local note, bad = crafting.make(p, r, station, shift)
        game.ui_set(p, "note", note)
        if bad then
            sound.to(p, "ui_error", 0.2)
        end
    elseif kind == "res" then
        if shift then
            for _ = 1, 64 do
                local r = craft_from_grid(p, s)
                if not r then
                    break
                end
                give(p, r.out, r.n)
            end
        else
            local r = items.match(s.grid)
            if r and crafting.too_hard(p, r) then
                game.ui_set(p, "note", crafting.too_hard(p, r))
                sound.to(p, "ui_error", 0.2)
            elseif r and (not s.cur or (s.cur.id == r.out and s.cur.n + r.n <= I[r.out].max)) then
                craft_from_grid(p, s)
                s.cur = if s.cur then { id = r.out, n = s.cur.n + r.n, left = s.cur.left } else bag.new(r.out, r.n)
            end
        end
    else
        local slots, i, accepts = s.inv, n, nil
        if kind == "a" then
            i = BAG + n
            accepts = function(item)
                return I[item].part == n
            end
        elseif kind == "t" then
            i = TOOL
            accepts = function(item)
                return I[item].equip == true
            end
        elseif kind == "w" then
            if n < 1 or n > utility.SLOTS then
                return
            end
            i = SLOTS + n
            accepts = function(item) -- (never the same thing twice)
                local at = table.find(utility.worn(p), item)
                return I[item].utility == true and (at == nil or at == n)
            end
        elseif kind == "o" then
            i = people.SLOT
            accepts = function(item)
                return I[item].outfit ~= nil
            end
        elseif kind == "g" then
            slots = s.grid
        elseif kind == "c" and s.chest then
            slots = s.chest
        elseif s.kiln and (kind == "kin" or kind == "kfuel" or kind == "kout") then
            slots, i = s.kiln, ({ kin = 1, kfuel = 2, kout = 3 })[kind]
            accepts = function(item)
                return (kind == "kfuel" and items.FUEL[item] ~= nil) or (kind == "kin" and items.SMELT[item] ~= nil)
            end
        elseif kind ~= "s" then
            return
        end
        if kind == "a" and right and not s.cur and slots[i] then
            people.hide(p, s, n)
        elseif shift and slots[i] then
            -- send the stack to the other side
            local stack = slots[i]
            slots[i] = nil
            local rest
            local part = I[stack.id].part
            if slots ~= s.inv or kind == "a" or kind == "t" or kind == "w" or kind == "o" then
                rest = bag.put(s.inv, 1, BAG, stack)
            elseif s.chest then
                rest = bag.put(s.chest, 1, 27, stack)
            elseif s.kiln and items.SMELT[stack.id] and not (items.FUEL[stack.id] and s.kiln[1] and s.kiln[1].id ~= stack.id) then
                rest = bag.put(s.kiln, 1, 1, stack)
            elseif s.kiln and items.FUEL[stack.id] then
                rest = bag.put(s.kiln, 2, 2, stack)
            elseif part and not s.inv[BAG + part] then
                s.inv[BAG + part] = stack
            elseif I[stack.id].equip and not s.inv[TOOL] then
                s.inv[TOOL] = stack
            elseif I[stack.id].utility and utility.put_on(p, stack) then
                rest = nil
            elseif I[stack.id].outfit and not s.inv[people.SLOT] then
                s.inv[people.SLOT] = stack
            elseif i <= 9 then
                rest = bag.put(s.inv, 10, BAG, stack)
            else
                rest = bag.put(s.inv, 1, 9, stack)
            end
            slots[i] = slots[i] or rest
        elseif kind == "kout" and s.cur then
            -- only taking from here
            local out = slots[i]
            if out and out.id == s.cur.id and out.n + s.cur.n <= I[out.id].max then
                s.cur.n += out.n
                slots[i] = nil
            end
        else
            s.cur = bag.click(slots, i, s.cur, right, accepts)
        end
        utility.changed(p)
        people.changed(p, s)
        if kind == "kout" then
            flag(p, "smelted")
        end
        if s.chest then
            saves.set_data(p, s.chest_key, bag.encode(s.chest, 27))
            if s.chest_key == "llama" and not packed[p] then
                packed[p] = true
                game.track("pet_packed", p)
            end
        elseif s.kiln then
            save_kiln(s.kiln)
        end
        sound.to(p, "ui_click", 0.25)
    end
    refresh(p)
end

-- A thing never held before opens its pages of the recipe book.
game.every(0.5, function()
    for p, s in state do
        if not s.restoring and s.menu ~= "title" and worlds.inside(p) and not arena.on() and game.entity(p) and crafting.look(p, s.inv) and s.menu then
            refresh(p)
        end
    end
end)

-- The trees, and what every land asks (trees.luau).
tales.setup({
    open = function(p)
        open_menu(p, "pages")
    end,
    free = function(p)
        return state[p] ~= nil and worlds.inside(p) and state[p].menu == nil and not health.is_dead(p)
    end,
    hint = hint,
})

function open_trees(p)
    trees.draw(p)
    open_menu(p, "trees")
    sound.to(p, "bag_open", 0.3)
end

function open_animals(p)
    if arena.on() then
        hint(p, "No animals in the ring.", 2)
        return
    end
    pets.draw(p)
    open_menu(p, "animals")
    sound.to(p, "bag_open", 0.3)
end

function open_map(p)
    if arena.on() then
        hint(p, "There is no map of the ring.", 2)
    elseif map.open(p) and not saves.data(p, "opened_map") then
        flag(p, "opened_map")
    end
end

-- Which version each skill of a new class is in (school.luau).
function open_elements(p)
    if school.draw(p) then
        open_menu(p, "shaman")
        sound.to(p, "bag_open", 0.3)
    else
        hint(p, "V is for a mace, a wand or knives: take one out to choose what its skills do.", 3)
    end
end

local save
game.on("ui_click", function(p, id, screen, button, shift)
    if screen == "shaman" and id ~= "close" then
        school.click(p, id)
        school.draw(p)
        sound.to(p, "ui_click", 0.25)
        return
    end
    if screen == "trees" and id ~= "close" then
        local why, changed = trees.click(p, id)
        trees.draw(p)
        sound.to(p, if why then "ui_error" elseif changed then "level_up_chime" else "ui_click", if why then 0.12 else 0.25)
    elseif screen == "stores" and id ~= "close" then
        click_stores(p, id)
    elseif screen == "market" and id ~= "close" then
        click_market(p, id)
    elseif screen == "merchant" and id ~= "close" then
        wilds.merchants.click(p, id)
    elseif screen == "task" and id ~= "close" then
        tasks.click(p, id)
    elseif screen == "animals" and id ~= "close" then
        pets.click(p, id)
    elseif screen == "pages" and id ~= "close" then
        tales.click(p, id)
    elseif screen == "craft" and id == "grid" then
        close_menu(p)
        open_menu(p, "bench")
        sound.to(p, "bag_open", 0.3)
    elseif screen == "craft" and id ~= "close" then
        if st(p).menu == "craft" then
            st(p).dirty = true
            crafting.click(p, id, shift)
            refresh(p)
        end
    elseif screen == "map" and id ~= "close" then
        map.click(p, id)
    elseif not title.mine(screen) and screen ~= "dev" then
        click_slot(p, id, button == "right", shift)
    end
end)

---------------------------------------------------------------- day, night and weather

local day = 1
local server_hour = nil -- the hour the always-on server stopped at when the last one left
local was_night = false
local was_part = ""
local raining = 0
local first_clock = true
game.set_time_of_day(7, if on_server then 0 else DAY_MINUTES)

local function clock()
    local h = game.time_of_day() or 12
    local part = if h >= 20 or h < 5 then "Night" elseif h < 10 then "Morning" elseif h < 14 then "Midday" elseif h < 18 then "Afternoon" else "Dusk"
    return part, part == "Night"
end

local function under_ground(pos)
    local top = ground_at(pos.x, pos.z)
    return top ~= nil and top - pos.y > 2.5
end

local function home_of(p)
    return kit.vec(game.prop(p, "checkpoint")) or kit.vec(game.prop(p, "spawn_pos"))
end

local function heading(from, to)
    local dx, dz = to.x - from.x, to.z - from.z
    local d = math.sqrt(dx * dx + dz * dz)
    if d < 12 then
        return nil
    end
    local a = math.floor(math.deg(math.atan2(dx, -dz)) / 45 + 0.5) % 8
    return (if d < 1000 then math.floor(d) .. " m " else string.format("%.1f km ", d / 1000)) .. ({ "N", "NE", "E", "SE", "S", "SW", "W", "NW" })[a + 1]
end

local ruins = {} -- filled in below
local hall -- { pos }, too
local use_hall -- below

local function fade_night_things()
    for _, kind in { "gloomling", "rattler", "puffcap" } do
        for _, id in game.entities(kind) do
            local e = game.entity(id)
            if e and not under_ground(e.pos) and not game.prop(id, "guard") then
                require("flair").effect("poof", e.pos)
                game.remove(id)
            end
        end
    end
end

game.every(1, function()
    if not worlds.current() then
        return
    elseif arena.on() then
        game.ui_set(nil, "clock", "Fighting simulator")
        game.ui_set(nil, "threat", nil)
        for _, q in kit.players() do
            if worlds.inside(q.id) then
                game.ui_set(q.id, "where", arena.line(q.id))
            end
        end
        return
    end
    local part, night = clock()
    if was_night and not night then
        day += 1
        fade_night_things()
        void.dawn()
        horde.dawn()
        events.dawn()
        kit.message(nil, "Dawn of day " .. day .. ".", 4)
    elseif night and not was_night and not first_clock then
        kit.message(nil, if worlds.hard().calm then "Night falls." else "Night falls. The dead walk, and the void may open a gate.", 5)
        raid.nightfall()
        horde.nightfall()
    elseif part == "Midday" and was_part ~= "Midday" and not first_clock then
        events.midday()
    elseif part == "Dusk" and was_part ~= "Dusk" and not first_clock then
        horde.dusk()
        raid.dusk((20 - game.time_of_day()) * DAY_MINUTES * 60 / 24)
    end
    was_part = part
    first_clock = false
    was_night = night
    if night and not worlds.hard().calm then
        local h = game.time_of_day()
        void.night(day, (if h >= 20 then 29 - h else 5 - h) * DAY_MINUTES * 60 / 24)
    end
    game.ui_set(nil, "clock", "Day " .. day .. "  " .. part .. (if raining > 0 then "  Rain" else ""))
    for _, q in kit.players() do
        if not worlds.inside(q.id) then
            continue
        end
        local home = home_of(q.id)
        local where = home and heading(q.pos, home)
        local text = if where then "Home " .. where else "At home"
        local s = state[q.id]
        local left_there = s and s.satchel_pos and heading(q.pos, s.satchel_pos)
        if left_there then
            text = (if s.shade then "Your after-image " else "Your satchel ") .. left_there .. "   " .. text
        end
        local gate, tearing = void.near(q.pos)
        if gate then
            text = (if tearing then "The air is tearing " elseif gate.rift then "Old rift " else "Void gate ") .. (heading(q.pos, gate.pos) or "right here") .. "   " .. text
        end
        local here = horde.here(q.pos)
        game.ui_set(q.id, "threat", if here then string.upper(string.sub(here.land, 1, 1)) .. string.sub(here.land, 2) .. ": " .. string.lower(here.word) .. (if town.lit(q.pos.x, q.pos.z) then ", safe behind lit walls" else "") else nil)
        if here then
            game.ui_set(q.id, "threat_n", here.threat)
            game.ui_set(q.id, "threat_c", here.color)
            if s and s.land ~= here.land then -- (told on the way into another land, not at its edge again and again)
                s.land_for = if s.land_new == here.land then (s.land_for or 0) + 1 else 0
                s.land_new = here.land
                if s.land_for >= 3 then
                    s.land = here.land
                    kit.message(q.id, "The " .. here.land .. ". Threat: " .. string.lower(here.word) .. ". " .. here.about, 6)
                    local told = require("signs").told(here.land, q)
                    if told then
                        game.after(7, function()
                            if game.entity(q.id) then
                                kit.message(q.id, told, 8)
                            end
                        end)
                    end
                end
            end
        end
        local camp = horde.near(q.pos, 130)
        if camp then
            text = horde.NAMES[camp.size] .. " " .. (heading(q.pos, camp) or "right here") .. "   " .. text
        end
        local oaths = hall and not saves.data(q.id, "oath") and heading(q.pos, hall.pos)
        if oaths then
            text ..= "   Hall of Oaths " .. oaths
        end
        for _, r in ruins do
            if not saves.data(q.id, r.key) then
                local there = kit.dist(q.pos, r.pos) < 1500 and heading(q.pos, r.pos)
                if there then
                    text ..= "   Ruin " .. there
                end
                break
            end
        end
        local lair, lair_at = bosses.next_lair(q.id, q.pos)
        local to_lair = lair and heading(q.pos, lair_at)
        if to_lair then
            text ..= "   " .. string.gsub(lair.name, "^The ", "") .. " " .. to_lair
        end
        local dead, dead_at = city.next(q.id, q.pos)
        local to_dead = dead and heading(q.pos, dead_at)
        if to_dead then
            text ..= "   " .. dead.name .. " " .. to_dead
        end
        local city_here, how_many = zombies.report(q.pos)
        if city_here and how_many then
            text = city_here.name .. ": " .. how_many.nests .. (if how_many.nests == 1 then " nest" else " nests") .. " left, " .. how_many.near .. " dead about"
        end
        local mine = town.of(q.id)
        local way = mine and mine.builds[1] and heading(q.pos, town.middle_of(mine.builds[1]))
        if way then
            text ..= "   " .. town.title(mine) .. " " .. way
        end
        game.ui_set(q.id, "where", (string.gsub(text, "   ", "\n"))) -- (each place on a line of its own)
    end
end)

local function set_rain(seconds)
    raining = seconds
    if seconds > 0 then
        game.set_lighting({ sun_strength = 0.45, fog_m = 220, saturation = 0.8 })
    else
        game.set_lighting(nil)
    end
end

game.every(5, function()
    if raining > 0 then
        raining -= 5
        if raining <= 0 then
            set_rain(0)
            return
        end
    elseif not arena.on() and game.random(60) == 1 then -- about every five minutes
        set_rain(75)
    end
end)

---------------------------------------------------------------- the sounds of the land

-- What creatures say now and then, and how loud.
local VOICES = {
    gloomling = { "gloom_voice", 0.28 }, rattler = { "rattler_voice", 0.28 }, puffcap = { "puff_voice", 0.28 }, warden = { "warden_voice", 0.4 }, zombie = { "zombie_groan", 0.25 },
    void_thief = { "thief_voice", 0.3 }, void_fighter = { "void_growl", 0.3 }, void_shooter = { "shade_voice", 0.25 }, void_breaker = { "breaker_voice", 0.4 }, void_climber = { "void_growl", 0.3 }, void_colossus = { "breaker_voice", 0.7 }, void_fallen = { "shade_voice", 0.3 },
    cow = { "cow", 0.28 }, pig = { "pig", 0.26 }, sheep = { "sheep_baa", 0.25 }, chicken = { "chicken_cluck", 0.25 }, wolf = { "wolf_growl", 0.18 }, horse = { "horse", 0.28 },
    camel = { "camel", 0.28 }, llama = { "llama", 0.25 }, wildcat = { "cat_meow", 0.3 }, salamander = { "salamander", 0.25 },
}
-- And when they are struck.
local CRIES = {
    gloomling = "gloom_hurt", rattler = "rattler_hurt", puffcap = "puff_voice", warden = "warden_voice", void_thief = "thief_hurt", void_fighter = "fighter_hurt", void_shooter = "thief_hurt", void_breaker = "breaker_hurt", void_fallen = "fighter_hurt", void_climber = "fighter_hurt", void_colossus = "breaker_hurt",
    cow = "cow_hurt", pig = "pig_hurt", sheep = "sheep_hurt", chicken = "chicken_hurt", wolf = "wolf_hurt", horse = "horse", camel = "camel", llama = "llama", wildcat = "cat_meow", salamander = "salamander",
}
local cried = {} -- creature or player -> when it may cry out again

local function cry(id, volume)
    local e = game.entity(id)
    local name = e and CRIES[if e.kind == "animal" then e.props.species else e.kind]
    if name and game.time() >= (cried[id] or 0) then
        cried[id] = game.time() + (if e.kind == "warden" then 3 else 0.55)
        sound.at(name, e.pos, volume)
    end
end

kit.on("damage", function(id, amount, by, left)
    if not kit.is_player(id) then
        if by and left > 0 then
            cry(id, 0.35)
        end
        return
    end
    if game.time() < (cried[id] or 0) then
        return
    end
    cried[id] = game.time() + 0.4
    sound.to(id, "pain", if amount < 9 then 0.5 else 1)
end)

local spoke = {} -- creature -> when it may speak again
game.every(60, function()
    for _, list in { spoke, cried } do
        for id in list do
            if not game.entity(id) then
                list[id] = nil
            end
        end
    end
end)

-- One creature near each player speaks up, and then keeps quiet a while: friends standing together never make a din.
game.every(3.5, function()
    for _, q in kit.players() do
        if game.random() < 0.55 then
            local near = {}
            for kind in { gloomling = 1, rattler = 1, puffcap = 1, warden = 1, zombie = 1, animal = 1, void_thief = 1, void_fighter = 1, void_shooter = 1, void_breaker = 1, void_fallen = 1, void_climber = 1, void_colossus = 1 } do
                for _, id in game.near(q.pos, 22, kind) do
                    if game.time() >= (spoke[id] or 0) then
                        table.insert(near, id)
                    end
                end
            end
            local id = near[game.random(1, math.max(1, #near))]
            local e = id and game.entity(id)
            local v = e and VOICES[if e.kind == "animal" then e.props.species else e.kind]
            if v then
                sound.at(v[1], e.pos, v[2])
                spoke[id] = game.time() + 12 + 10 * game.random()
            end
        end
    end
end)

local function by_water(pos)
    for k = 0, 7 do
        local a = k * math.pi / 4
        local x, z = math.floor(pos.x + math.cos(a) * 9), math.floor(pos.z + math.sin(a) * 9)
        for y = math.floor(pos.y) - 3, math.floor(pos.y) do
            if land.name(x, y, z) == "water" then
                return true
            end
        end
    end
    return false
end

-- The place itself, softly: drips below, birds by day, crickets by night, wind on bare ground, waves by a lake.
-- Each is heard only by the one standing there.
local BARE = { desert = true, mountains = true, tundra = true, volcano = true }
local hush = {} -- player -> when the next one may start

-- A sound that goes on for one player. The engine has 32 such places in all,
-- for everyone together, so a quiet one is given back; when a crowd has taken
-- them all, the last to come simply hear less.
local on = {} -- "player slot" -> the sound
local function keep_on(p, slot, name, volume)
    local key = p .. slot
    volume = (volume or 0) * sound.of(p).nature
    if name ~= on[key] then
        if name then
            on[key] = if pcall(game.loop_to, p, slot, name, { volume = volume, fade = 3 }) then name else nil
        else
            on[key] = nil
            game.loop_to(p, slot, nil, { fade = 3 })
            game.after(3.5, function()
                if not on[key] and game.entity(p) then
                    game.end_loop(slot, p)
                end
            end)
        end
    end
end
game.on("leave", function(p)
    on[p .. "weather"], on[p .. "place"] = nil, nil
    aiming.forget(p)
end)

game.every(1.5, function()
    local now = game.time()
    local part, night = clock()
    for _, q in kit.players() do
        -- what goes on without end: the rain, and the place's own air
        local below = under_ground(q.pos)
        local stormy = not below and utility.storm.blowing(q.pos)
        keep_on(q.id, "weather", if stormy then "loop_wind" elseif raining > 0 and not below then "rain_loop" else nil, if stormy then 0.6 else 0.12)
        local air, loud = nil, 0
        if below then
            air = nil
        elseif city.at(q.pos.x, q.pos.z, 10) then
            air, loud = "loop_city", 0.2
        elseif by_water(q.pos) then
            air, loud = "loop_waves", 0.14
        elseif BARE[lands.of(q.pos.x, q.pos.z) or ""] then
            air, loud = "loop_wind", 0.16
        elseif night and raining <= 0 then
            air, loud = "loop_crickets", 0.06
        end
        keep_on(q.id, "place", air, loud)
        if now >= (hush[q.id] or 0) and not health.is_dead(q.id) then
            local name, volume, wait
            local roll = game.random()
            if under_ground(q.pos) then
                if roll < 0.6 then
                    name, volume, wait = "amb_drip", 0.12, 3 + 6 * game.random()
                else
                    name, volume, wait = "amb_cave", 0.25, 8 + 6 * game.random()
                end
            elseif raining > 0 then
                if roll < 0.15 then
                    name, volume, wait = "thunder", 0.16, 14 + 12 * game.random()
                end
            elseif city.at(q.pos.x, q.pos.z, 10) then
                if roll < 0.35 then
                    name, volume, wait = "crows", 0.1, 14 + 16 * game.random()
                end
            elseif night then
                if roll < 0.2 then
                    name, volume, wait = "amb_owl", 0.1, 8 + 6 * game.random()
                end
            elseif part ~= "Dusk" and not BARE[lands.of(q.pos.x, q.pos.z) or ""] then
                name, volume, wait = "amb_birds", 0.1, 5 + 9 * game.random()
            end
            if name then
                sound.to(q.id, name, volume, "nature")
                hush[q.id] = now + wait
            else
                hush[q.id] = now + 4
            end
        end
    end
end)

-- Into the water, and strokes while swimming.
local wet = {} -- who -> when it may splash again
game.on("enter_water", function(id)
    local e, now = game.entity(id), game.time()
    if e and now >= (wet[id] or 0) and (e.is_player or e.kind == "animal" or e.kind == "companion") then
        wet[id] = now + 1.2
        local m = game.motion(id)
        sound.at("splash", e.pos, if m and m.velocity.y < -4 then 0.6 else 0.3)
        require("flair").effect("splash", { x = e.pos.x, y = e.pos.y + 0.5, z = e.pos.z })
    end
end)
game.on("leave", function(p)
    wet[p], cried[p] = nil, nil
end)
game.every(0.6, function()
    for _, p in game.players() do
        if game.in_water(p) and not health.is_dead(p) then
            local m = game.motion(p)
            if m and not m.on_ground and m.speed > 0.8 then
                sound.at("foot", game.entity(p).pos, 0.3, "water")
            end
        end
    end
end)

---------------------------------------------------------------- farming

game.every(10, function()
    for t in land.crops do
        local crop = items.CROP[t.name]
        if not crop.ripe and game.random() < (if raining > 0 then 0.6 else 0.3) then
            land.set(t.owner, crop.of.name .. crop.stage + 1, t.x, t.y, t.z)
        end
    end
end)

-- Olive trees and their like. Those nobody ever touched stand ripe already.
game.every(10, function()
    for t in table.clone(land.plants) do
        local plant, stage = items.PLANTS[B[t.name].plant], tonumber(string.sub(t.name, -1))
        if not t.gone and stage < 3 and game.random() < 10 / plant.ripens * (if raining > 0 then 1.5 else 1) then
            local next = plant.name .. stage + 1
            if land.room(next, t.x, t.y, t.z, t) then
                local who = t.owner
                land.remove(nil, t.x, t.y, t.z)
                land.set(who, next, t.x, t.y, t.z, 0, true)
            end
        end
    end
end)

-- Is there water within r metres, on this level or just below it?
function wilds.by_water(x, y, z, r)
    for dx = -r, r do
        for dz = -r, r do
            for dy = 0, -2, -1 do
                if land.name(x + dx, y + dy, z + dz) == "water" then
                    return true
                end
            end
        end
    end
    return false
end

function wilds.sow(p, seed, x, y, z)
    local plant = items.SEEDS[seed]
    if plant.water and not wilds.by_water(x, y, z, plant.water) then
        hint(p, plant.needs, 3)
        return
    end
    if not plant.on[land.name(x, y, z)] or land.name(x, y + 1, z) ~= "air" then
        hint(p, plant.needs, 3)
        return
    elseif not land.room(plant.name .. "2", x, y + 1, z) then
        hint(p, "It needs more room to grow.", 3)
        return
    end
    use_up(p)
    moves.swing(p, "use")
    land.set(p, plant.name .. "1", x, y + 1, z)
    sound.at("build", middle(x, y, z), 0.35, "leaves")
    flag(p, "planted")
end

-- A map somebody drew long ago: all land around is on one's own map at once.
function wilds.chart(p)
    if not map.can_see(p) then
        hint(p, "Read it under the open sky.", 3)
        return
    end
    use_up(p)
    sound.to(p, "equip", 0.4)
    map.chart(p, game.entity(p).pos, 480, function(n)
        if game.entity(p) then
            hint(p, if n > 0 then "Drawn: " .. map.area(n) .. " of land around you." else "All of that is on your map already.", 4)
        end
    end)
end

local function till(p, x, y, z)
    local name = land.name(x, y, z)
    if (name ~= "grass" and name ~= "dirt" and name ~= "ash" and name ~= "snow") or land.name(x, y + 1, z) ~= "air" then
        hint(p, "Till the top of grass, dirt, ash or snow.", 2)
        return
    end
    land.set(p, "tilled", x, y, z)
    moves.swing(p, "use")
    wear(p, hand_slot(p))
    sound.at("dig", middle(x, y, z), 0.45, "dirt")
end

local function plant(p, x, y, z)
    if land.name(x, y, z) ~= "tilled" or land.name(x, y + 1, z) ~= "air" then
        hint(p, "Plant seeds on tilled soil (use a hoe on grass).", 3)
        return
    end
    local crop = items.CROPS[chosen(p).id]
    use_up(p)
    moves.swing(p, "use")
    land.set(p, crop.name .. 1, x, y + 1, z)
    sound.at("build", middle(x, y, z), 0.35, "leaves")
    flag(p, "planted")
end

---------------------------------------------------------------- creatures

local function near_lantern(pos)
    for t in land.lanterns do
        if kit.dist(t, pos) < (if t.name == "oil_lamp" then 24 else 11) then
            return true
        end
    end
    return false
end

local function enemy_props(damage, hp, extra)
    local props = { damage = damage, max_hp = hp, sight = 22, needs_sight = false, hit_every = 1.5, points = 0 }
    for k, v in extra or {} do
        props[k] = v
    end
    return props
end

local function spawn_foe(kind, pos, guard, tough, more)
    tough = (tough or 1) * wilds.danger.TOUGH
    require("flair").effect("poof", pos)
    if kind == "rattler" then
        local props = { attack = "none", damage = 7, range = 13, sight = 20, leash = if guard then 14 else 45,
                max_hp = 35 * tough, flee_below = 0, points = 0, run = false, guard = guard } -- (foes.luau draws its bow)
        for k, v in more or {} do
            props[k] = v
        end
        local id = game.spawn({ kind = "rattler", pos = pos, rig = "skeleton", script = "kit/npc", props = props })
        foes.arm(id, "bonebow")
        return id
    elseif kind == "puffcap" then
        return game.spawn({
            kind = "puffcap", pos = pos, model = "puffcap", script = "kit/enemy",
            props = enemy_props(1, 16 * tough, { run = true, stomp = false, reach = 1.7 }),
        })
    end
    local props = enemy_props(6, 30 * tough, { stomp_damage = 30, reach = 0 }) -- (foes.luau strikes)
    for k, v in more or {} do
        props[k] = v
    end
    return game.spawn({ kind = "gloomling", pos = pos, rig = "gloomling", script = "kit/enemy", props = props })
end

-- A spot near a player: on the surface, or on a cave floor when they are underground.
local function spot_near(pos, deep, min, max)
    for _ = 1, 6 do
        local a = game.random() * math.pi * 2
        local dist = min + game.random() * (max - min)
        local dir = { x = math.cos(a), y = 0, z = math.sin(a) }
        local at
        if deep then
            local from = { x = pos.x, y = pos.y + 1.2, z = pos.z }
            local wall = game.raycast(from, dir, dist)
            local run = if wall then wall.distance - 0.8 else dist
            if run > 5 then
                local floor = game.raycast({ x = pos.x + dir.x * run, y = pos.y + 1.2, z = pos.z + dir.z * run }, { x = 0, y = -1, z = 0 }, 8)
                at = floor and floor.point
            end
        else
            local x, z = pos.x + dir.x * dist, pos.z + dir.z * dist
            local y = ground_at(x, z)
            if y and math.abs(y - pos.y) < 9 and game.voxel({ x = x, y = y + 0.3, z = z }) == nil then
                at = { x = x, y = y, z = z }
            end
        end
        if at and not near_lantern(at) then
            return { x = at.x, y = at.y + 0.05, z = at.z }
        end
    end
    return nil
end

local FOES = { "gloomling", "rattler", "puffcap" }

-- Creatures left far behind are let go.
game.every(11, function()
    for _, kind in { "gloomling", "rattler", "puffcap", "animal" } do
        for _, id in game.entities(kind) do
            local e = game.entity(id)
            if e and not kit.nearest_player(e.pos, if kind == "animal" then 110 elseif game.prop(id, "raid") then 140 else 60) and not game.prop(id, "guard") then
                game.remove(id)
            end
        end
    end
end)

-- A puffcap bursts when it reaches someone. It harms no blocks.
kit.on("enemy_hit", function(id)
    local e = game.entity(id)
    if not e or e.kind ~= "puffcap" then
        return
    end
    sound.at("puff_fuse", e.pos, 0.35)
    game.after(0.45, function()
        e = game.entity(id)
        if not e then
            return
        end
        require("flair").effect("explosion", e.pos)
        sound.at("boom", e.pos, 0.35)
        for _, hit in game.hit_sphere({ x = e.pos.x, y = e.pos.y + 0.6, z = e.pos.z }, 2.8, id) do
            game.damage(hit, 26, id)
        end
        game.remove(id)
    end)
end)

local WORTH = { gloomling = 10, rattler = 15, puffcap = 12, warden = 150, void_thief = 10, void_fighter = 18, void_shooter = 18, void_breaker = 45, void_climber = 20, void_colossus = 120, void_hurler = 60, void_ladder = 8, void_fallen = 12, void_gate = 40 }
local function foe_down(id, p)
    p = if p and kit.is_player(p) then p else nil -- (a soldier of a town, a helper)
    local e = game.entity(id)
    local dead = e and wilds.warbands.KINDS[string.match(e.kind, "^dead_(.+)$") or ""]
    if e and wilds.warbands.risen[id] then
        wilds.warbands.risen[id] = nil
        sound.at("zombie_die", e.pos, 0.35)
        return
    end
    if e and (dead or WORTH[e.kind]) then
        trees.fell(e.pos, if dead then dead.worth else WORTH[e.kind], p)
    end
    if not e or not p then
        return
    end
    local function give(_, item, n)
        spill(bag.new(item, n), { x = e.pos.x, y = e.pos.y + 0.5, z = e.pos.z })
    end
    local dies = ({ rattler = "rattler_die", gloomling = "gloom_die", void_thief = "thief_die", void_fighter = "fighter_die", void_shooter = "thief_die", void_breaker = "breaker_die", void_climber = "fighter_die", void_colossus = "breaker_die", void_hurler = "rock_break", void_ladder = "break", void_fallen = "shade_die", void_gate = "void_crack" })[e.kind]
    if dead then
        sound.at("zombie_die", e.pos, 0.4)
        for item, n in dead.drops do
            local k = math.floor(n * (if item == "gold" then 0.5 else 1) + game.random()) -- (there are many of them, and gold is rare)
            if k > 0 then
                give(p, item, k)
            end
        end
    elseif dies then
        sound.at(dies, e.pos, 0.35)
    else
        cried[id] = nil
        cry(id, 0.4)
    end
    if e.kind ~= "animal" then
        st(p).beaten = (st(p).beaten or 0) + 1
        if st(p).beaten >= 5 then
            guide.did(p, "oath_foes")
        end
    end
    local coins = if e.kind ~= "animal" then wilds.merchants.purse(e.kind) else 0
    if coins > 0 then
        give(p, "gold", coins)
    end
    if e.kind == "gloomling" then
        give(p, "gloom", game.random(1, 2))
        if game.random() < 0.35 then
            give(p, "glowshard")
        end
    elseif e.kind == "rattler" then
        give(p, "bone", game.random(1, 2))
        give(p, "arrow", game.random(1, 3))
    elseif e.kind == "puffcap" then
        give(p, "gloom", 3)
    elseif e.kind == "void_thief" then
        give(p, "gloom", 1)
    elseif e.kind == "void_fighter" then
        give(p, "bone", game.random(1, 2))
        give(p, "gloom", 1)
    elseif e.kind == "void_fallen" then
        give(p, "bone", 1)
    elseif e.kind == "void_shooter" then
        give(p, "arrow", game.random(2, 4))
        give(p, "gloom", 1)
    elseif e.kind == "void_breaker" or e.kind == "void_hurler" then
        give(p, "bone", 3)
        give(p, "glowshard", 1)
    elseif e.kind == "void_climber" then
        give(p, "bone", 1)
        give(p, "gloom", 1)
    elseif e.kind == "void_colossus" then
        give(p, "bone", 6)
        give(p, "glowshard", 4)
    elseif e.kind == "void_gate" then
        give(p, "glowshard", 2)
    elseif e.kind == "animal" then
        local drop = ({ cow = { raw_meat = 3, hide = 2 }, horse = { hide = 2 }, pig = { raw_meat = 2, hide = 1 }, sheep = { raw_meat = 1, wool = 2 }, chicken = { raw_meat = 1, feather = 3 }, wolf = { bone = 1 },
            camel = { raw_meat = 2, hide = 2 }, llama = { wool = 2, hide = 1 }, wildcat = { bone = 1 }, salamander = { coal = 2 } })[e.props.species] or {}
        for item, n in drop do
            give(p, item, n)
        end
    elseif e.kind == "warden" then
        flag(p, "champion")
        give(p, "starstone", 8)
        game.track("win", p)
        kit.emit("win", p)
        sound.to(p, "jingle_win", 0.4)
        kit.message(nil, kit.name(p) .. " has put the Warden to rest. Loamhold is yours!", 10)
    end
end
kit.on("enemy_down", foe_down)
kit.on("npc_down", foe_down)

-- Animals
-- What lives in each land: its own kind (pets.luau), and something to eat everywhere.
local HERDS = {
    plains = { "horse", "horse", "cow", "sheep", "pig", "chicken", "cow" }, forest = { "wildcat", "wildcat", "pig", "chicken", "pig", "sheep" },
    mountains = { "llama", "llama", "sheep", "sheep", "chicken" }, desert = { "camel", "camel", "camel", "chicken" },
    tundra = { "wolf", "wolf", "sheep", "sheep", "cow" }, volcano = { "salamander" },
}
local FODDER = { sheep = "wheat", cow = "wheat", pig = "wheat", chicken = "seeds", wolf = "bone", horse = "wheat", camel = "wheat", llama = "wheat", wildcat = "raw_meat", salamander = "coal" }

local function spawn_animal(species, at)
    local function near_by()
        -- Somewhere it can walk to: no lake, no cliff.
        for _ = 1, 5 do
            local x, z = at.x + game.random(-6, 6), at.z + game.random(-6, 6)
            local y = ground_at(x, z)
            if y and math.abs(y - at.y) < 1.6 and not game.voxel({ x = x, y = y + 0.5, z = z }) then
                return { x, y, z }
            end
        end
        return { at.x, at.y, at.z }
    end
    return game.spawn({
        kind = "animal", pos = at, rig = species, script = "kit/npc",
        props = { hostile = false, attack = "none", patrol = { { at.x, at.y, at.z }, near_by(), near_by() }, wait = 5, run = true,
            max_hp = if species == "chicken" then 10 elseif species == "cow" then 30 elseif species == "horse" or species == "camel" or species == "llama" then 40 else 20, points = 0, species = species },
    })
end

game.every(6, function()
    for _, q in kit.players() do
        if worlds.inside(q.id) and not arena.on() and not under_ground(q.pos) and not city.at(q.pos.x, q.pos.z, 30) and #game.near(q.pos, 60, "animal") < 8 and #game.entities("animal") < 24 then
            local at = spot_near(q.pos, false, 18, 45)
            if at then
                local herd = HERDS[lands.of(at.x, at.z) or ""] or HERDS.plains
                spawn_animal(herd[game.random(#herd)], at)
            end
        end
    end
end)

local function feed(p, id)
    local e = game.entity(id)
    if not e or e.kind ~= "animal" then
        return false
    elseif not game.prop(id, "led") and pets.feed(p, id, e, chosen(p) and chosen(p).id, function()
        use_up(p)
    end) then
        return true
    end
    local food = FODDER[e.props.species]
    if game.prop(id, "led") then
        hint(p, "It follows " .. (if game.prop(id, "led") == p then "you" else "someone else") .. ". It belongs in a town's stable.", 3)
        return true
    elseif game.prop(id, "fed") then
        hint(p, "It has had enough for now.", 2)
        return true
    end
    local it = chosen(p)
    if not food or not it or it.id ~= food then
        hint(p, "It would like " .. lower(food or "wheat") .. ".", 2)
        return true
    end
    use_up(p)
    moves.swing(p, "use")
    sound.at("eat", e.pos, 0.4)
    if e.props.species == "horse" then
        require("flair").effect("heal_aura", e.pos)
        sound.at("horse", e.pos, 0.4)
        horses.lead(p, id)
        hint(p, "It follows you. Lead it to the stable of a town: riders need horses.", 5)
        return true
    end
    game.set_prop(id, "fed", true)
    require("flair").effect("heal_aura", e.pos)
    game.after(0.5, function()
        local v, now = VOICES[e.props.species], game.entity(id)
        if v and now then
            sound.at(v[1], now.pos, v[2])
        end
    end)
    for _, other in game.near(e.pos, 10, "animal") do
        local o = game.entity(other)
        if other ~= id and o and o.props.fed and o.props.species == e.props.species then
            local twins = game.random() < 0.06 * trees.rank(p, "herd")
            for k = 0, if twins then 1 else 0 do
                local young = spawn_animal(e.props.species, { x = (e.pos.x + o.pos.x) / 2 + k * 0.6, y = e.pos.y + 0.2, z = (e.pos.z + o.pos.z) / 2 })
                game.set_prop(young, "fed", true)
            end
            hint(p, if twins then "Twins! Two more join the herd." else "A new " .. e.props.species .. " joins the herd.", 3)
            trees.did(p, "builder", "bred", if twins then 2 else 1, 10, e.pos)
            break
        end
    end
    game.after(90, function()
        if game.entity(id) then
            game.set_prop(id, "fed", nil)
        end
    end)
    return true
end

---------------------------------------------------------------- what the void takes (void.luau)

do
    local function key_of(t)
        return "crop " .. t.x .. " " .. t.y .. " " .. t.z
    end
    local function ripe_at(key)
        local x, y, z = string.match(key, "^crop (%S+) (%S+) (%S+)$")
        x, y, z = tonumber(x), tonumber(y), tonumber(z)
        local crop = items.CROP[land.name(x, y, z)]
        return if crop and crop.ripe then { x = x, y = y, z = z } else nil
    end
    -- Level ground all round it, and no building on it.
    local function open_ground(at)
        for dx = -3, 3, 1.5 do
            for dz = -3, 3, 1.5 do
                local y = ground_at(at.x + dx, at.z + dz)
                if not y or math.abs(y - at.y) > 1.6 or game.voxel({ x = at.x + dx, y = y + 1.2, z = at.z + dz }) ~= nil then
                    return false
                end
            end
        end
        return not city.at(at.x, at.z, 15) and not town.building_at(at.x, at.z) and not town.lit(at.x, at.z)
    end
    void.setup({
        playing = function(p)
            local s = state[p]
            return s ~= nil and worlds.inside(p) and not s.restoring and s.menu ~= "title" and not title.is_open(p)
        end,
        outside = function(q)
            local s = state[q.id]
            return s ~= nil and worlds.inside(q.id) and not s.restoring and not title.is_open(q.id) and not health.is_dead(q.id)
                and not under_ground(q.pos) and not city.at(q.pos.x, q.pos.z, 12)
        end,
        spot = function(pos, least, most)
            for _ = 1, 4 do
                local at = spot_near(pos, false, least, most)
                if at and open_ground(at) then
                    return at
                end
            end
            return nil
        end,
        deep = function(q)
            local top = ground_at(q.pos.x, q.pos.z)
            return top ~= nil and top - q.pos.y > 8 and not wilds.dungeon.at(q.pos) and not worlds.hard().calm and not city.at(q.pos.x, q.pos.z, 12)
        end,
        -- On a cave's floor, round a corner if there is one: from a place near them on to another.
        cave_spot = function(pos)
            local seen = nil
            for _ = 1, 4 do
                local first = spot_near(pos, true, 6, 14)
                local at = first and (spot_near(first, true, 6, 12) or first)
                if at and kit.dist(at, pos) > 9 and (ground_at(at.x, at.z) or 0) - at.y > 5 then
                    local up = game.raycast({ x = at.x, y = at.y + 0.2, z = at.z }, { x = 0, y = 1, z = 0 }, 2.7)
                    for k = 0, 3 do -- room at its sides, too
                        up = up or game.raycast({ x = at.x, y = at.y + 1.2, z = at.z }, { x = math.cos(k * math.pi / 2), y = 0, z = math.sin(k * math.pi / 2) }, 1.1)
                    end
                    local from = { x = pos.x, y = pos.y + 1.4, z = pos.z }
                    local to = { x = at.x - from.x, y = at.y + 1.2 - from.y, z = at.z - from.z }
                    local far = math.sqrt(to.x * to.x + to.y * to.y + to.z * to.z)
                    if not up and game.raycast(from, { x = to.x / far, y = to.y / far, z = to.z / far }, far - 0.5) then
                        return at
                    elseif not up and far > 13 then
                        seen = at
                    end
                end
            end
            return seen
        end,
        old = function(kind, pos)
            return spawn_foe(kind, pos)
        end,
        -- Broken rifts are remembered by everyone who was in the world.
        safe = function(pos)
            for _, q in kit.players() do
                for x, y, z in string.gmatch(worlds.inside(q.id) and saves.data(q.id, "rifts") or "", "(%-?%d+) (%-?%d+) (%-?%d+)") do
                    if math.abs(tonumber(x) - pos.x) < 40 and math.abs(tonumber(z) - pos.z) < 40 and math.abs(tonumber(y) - pos.y) < 20 then
                        return true
                    end
                end
            end
            return false
        end,
        made_safe = function(pos)
            local mark = string.format("%d %d %d", math.floor(pos.x), math.floor(pos.y), math.floor(pos.z))
            for _, q in kit.players() do
                if worlds.inside(q.id) then
                    if kit.dist(q.pos, pos) < 40 then
                        trees.count(q.id, "fighter", "rifts")
                        game.track("cave_safe", q.id)
                    end
                    local list = string.split(saves.data(q.id, "rifts") or "", ";")
                    if list[1] == "" then
                        list = {}
                    end
                    table.insert(list, mark)
                    if #list > 60 then
                        table.remove(list, 1)
                    end
                    saves.set_data(q.id, "rifts", table.concat(list, ";"))
                end
            end
        end,
        loose = function(pos, r)
            local list = {}
            for id, d in drops do
                if kit.dist(d.at, pos) < r and d.at.y <= d.floor + 0.1 then
                    table.insert(list, { id = id, pos = d.at })
                end
            end
            return list
        end,
        pick = function(id)
            local d = drops[id]
            if not d then
                return nil
            end
            drops[id] = nil
            drop_count -= 1
            game.remove(id)
            return d.stack
        end,
        ripe = function(pos, r)
            local list = {}
            for t in land.crops do
                if items.CROP[t.name].ripe and math.abs(t.x - pos.x) < r and math.abs(t.z - pos.z) < r then
                    table.insert(list, { key = key_of(t), pos = middle(t.x, t.y, t.z) })
                end
            end
            return list
        end,
        ripe_at = ripe_at,
        reap = function(key)
            for t in land.crops do
                if items.CROP[t.name].ripe and key_of(t) == key then
                    local of = items.CROP[t.name].of
                    land.set(t.owner, of.name .. 1, t.x, t.y, t.z) -- the roots stay
                    return bag.new(of.gives, 2)
                end
            end
            return nil
        end,
        -- A few of what they have most of; never a tool, armour or anything worn.
        snatch = function(p)
            local s, most = st(p), nil
            for i = 1, BAG do
                local it = s.inv[i]
                if it and not it.left and I[it.id].max > 1 and not I[it.id].equip and not I[it.id].part and (not most or it.n > s.inv[most].n) then
                    most = i
                end
            end
            if not most then
                return nil
            end
            local it = s.inv[most]
            local n = math.min(8, math.ceil(it.n / 2))
            it.n -= n
            if it.n <= 0 then
                s.inv[most] = nil
            end
            s.dirty = true
            refresh(p)
            return bag.new(it.id, n)
        end,
        label = function(stack)
            return I[stack.id].label
        end,
        small = function(stack)
            return if B[stack.id] and stack.id ~= "door" then 0.4 else 0.7
        end,
        cry = function(id)
            cry(id, 0.45)
        end,
        spill = function(stack, pos, push)
            spill(stack, pos, 0.6, push)
        end,
        animal = spawn_animal, hint = hint, fell = foe_down,
    })
end

---------------------------------------------------------------- ruins

local RUIN_SPOTS = { { 44, -58 }, { -106, 46 }, { 4, 112 }, { -126, -118 } } -- from where players start

-- The flattest dry place near a spot.
local function flat_place(x, z, breathe)
    local best, at
    for r = 0, 4 do
        for a = 0, 7 do
            breathe()
            local cx, cz = math.floor(x + math.cos(a * 0.785) * r * 9), math.floor(z + math.sin(a * 0.785) * r * 9)
            local low, high = math.huge, -math.huge
            for dx = 0, 9, 3 do
                for dz = 0, 9, 3 do
                    local y = ground_at(cx + dx + 0.5, cz + dz + 0.5) or -99
                    low, high = math.min(low, if lands.wet(cx + dx + 0.5, cz + dz + 0.5, y) then -99 else y), math.max(high, y)
                end
            end
            local cost = (high - low) + r * 0.3
            if low > 1 and (not best or cost < best) then
                best, at = cost, { cx, math.round((low + high) / 2), cz }
            end
        end
    end
    return at
end

local function build_ruin(i, at)
    local x, y, z = at[1], at[2], at[3]
    local function wall(x0, y0, z0, x1, y1, z1, m)
        land.box({ x = x + x0, y = y + y0, z = z + z0 }, { x = x + x1, y = y + y1, z = z + z1 }, m)
    end
    wall(0, 0, 0, 10, 9, 10, nil)
    wall(0, -4, 0, 10, 0, 10, "ruin_stone")
    for n = 0, 9 do
        local function tall(salt)
            return 1 + math.floor(hash(i, n, salt) * 5)
        end
        wall(n, 0, 0, n + 1, tall(1), 1, "ruin_stone")
        wall(0, 0, n, 1, tall(2), n + 1, "ruin_stone")
        wall(9, 0, n, 10, tall(3), n + 1, "ruin_stone")
        if n < 4 or n > 5 then
            wall(n, 0, 9, n + 1, tall(4), 10, "ruin_stone")
        end
    end
    for _, c in { { 0, 0 }, { 9, 0 }, { 0, 9 }, { 9, 9 } } do
        wall(c[1], 0, c[2], c[1] + 1, 6, c[2] + 1, "lib_stone")
    end
    for step = 1, 3 do
        wall(4, -step - 1, 9 + step, 6, -step, 10 + step, "ruin_stone")
    end
    local chest = land.set(nil, "chest", x + 4, y, z + 2, 2)
    chest.loot = i
    if i > 1 then -- (the nearest one is kept by three skeletons only: it is everybody's first)
        wilds.places.post("Ruin", { x = x + 5, y = y, z = z + 16 }, ({ 0, 3, 5, 7 })[i])
    end
    table.insert(ruins, { key = "loot" .. i, pos = { x = x + 5, y = y, z = z + 5 }, chest = middle(x + 4, y, z + 2) })
end


game.every(3, function()
    for _, r in if worlds.hard().calm then {} else ruins do
        local p = kit.nearest_player(r.pos, 24)
        if p and worlds.inside(p) and not r.woken and not saves.data(p, r.key) then
            r.woken = true
            for k = -1, 1 do
                spawn_foe("rattler", { x = r.pos.x + k * 2, y = r.pos.y + 0.1, z = r.pos.z }, true)
            end
        end
    end
end)

---------------------------------------------------------------- the Hall of Oaths: thirteen weapons, and something to try them on

local function find_hall(sx, sz, found, breathe) -- near where players start
    if found.hall then
        return
    end
    local best, at
    for r = 22, 46, 8 do
        for a = 6, 17 do -- (from the west: the first world's town goes to the east)
            breathe()
            local cx, cz = math.floor(sx + math.cos(a * 0.5236) * r), math.floor(sz + math.sin(a * 0.5236) * r)
            local low, high = math.huge, -math.huge
            for dx = -9, 9, 6 do
                for dz = -9, 9, 6 do
                    local y = ground_at(cx + dx + 0.5, cz + dz + 0.5) or -99
                    low, high = math.min(low, y), math.max(high, y)
                end
            end
            local cost = (high - low) + math.abs(r - 30) * 0.1
            if low > 0 and (not best or cost < best) then
                best, at = cost, { cx, math.round((low + high) / 2), cz }
            end
        end
    end
    found.hall = at
end

local function build_hall(at)
    if not at then
        return
    end
    -- (none of it twice, if this was cut short before: see steps.luau)
    for _, kind in { "oath", "dummy", "bell" } do
        for _, id in game.entities(kind) do
            game.remove(id)
        end
    end
    local x, y, z = at[1], at[2], at[3]
    local function box(x0, y0, z0, x1, y1, z1, m)
        land.box({ x = x + x0, y = y + y0, z = z + z0 }, { x = x + x1, y = y + y1, z = z + z1 }, m)
    end
    -- terraces up or down to the land around, then the floor
    for d = 5, 1, -1 do
        box(-8 - d, d, -8 - d, 9 + d, 14, 9 + d, nil)
        box(-8 - d, -10, -8 - d, 9 + d, -d, 9 + d, "ruin_stone")
    end
    box(-8, 0, -8, 9, 14, 9, nil)
    box(-8, -10, -8, 9, 0, 9, "lib_stone")
    box(-7, -1, -7, 8, 0, 8, "ruin_stone")
    for n = -6, 6, 3 do
        box(n, -1, -7, n + 1, 0, 8, "lib_stone")
        box(-7, -1, n, 8, 0, n + 1, "lib_stone")
    end
    for _, c in { { -8, -8 }, { 8, -8 }, { -8, 8 }, { 8, 8 } } do
        box(c[1], 0, c[2], c[1] + 1, 5, c[2] + 1, "lib_stone")
        box(c[1], 5, c[2], c[1] + 1, 6, c[2] + 1, "glowshard")
    end
    local n = #classes.LIST
    for i, c in classes.LIST do
        -- a horseshoe open to the south
        local a = math.rad(-90 + (i - (n + 1) / 2) * 22)
        local px, pz = math.floor(0.5 + math.cos(a) * 6.4), math.floor(0.5 + math.sin(a) * 6.4)
        box(px, 0, pz, px + 1, 1, pz + 1, "lib_stone")
        local pos = { x = x + px + 0.5, y = y + 1.15, z = z + pz + 0.5 }
        game.spawn({ kind = "oath", name = c.label, pos = pos, model = "wp_" .. c.weapon, hover = true, scale = 0.75, size = { x = 0.9, y = 1.4, z = 0.9 }, props = { class = c.id } })
    end
    for k = -1, 1 do
        game.spawn({ kind = "dummy", name = "Practice dummy", pos = { x = x + 0.5 + k * 3, y = y, z = z + 6.5 }, model = "dummy", size = { x = 0.9, y = 1.8, z = 0.9 }, props = { hp = 400, max_hp = 400, keep = true } })
    end
    game.spawn({ kind = "bell", name = "Trial bell", pos = { x = x + 0.5, y = y, z = z + 0.5 }, model = "trial_bell", size = { x = 1.2, y = 1.8, z = 0.6 } })
    hall = { pos = { x = x + 0.5, y = y, z = z + 0.5 } }
end

-- Everything a world has that the land itself has not, at its own places: a
-- little each tick, until city.built.
local build_turn = 0
function build_world(at)
    build_turn += 1
    if arena.on() then
        arena.build()
        return
    end
    local mine = build_turn
    local sx, sz = at.start[1], at.start[2]
    local pieces = {}
    for i, spot in RUIN_SPOTS do
        table.insert(pieces, function(breathe)
            local place = at.found["ruin" .. i]
            for far = 1, 3, 0.25 do
                local x, z = sx + spot[1] * far, sz + spot[2] * far
                place = place or (not on_site(at, x, z) and flat_place(x, z, breathe) or nil)
            end
            at.found["ruin" .. i] = place
        end)
        table.insert(pieces, function()
            if at.found["ruin" .. i] then
                build_ruin(i, at.found["ruin" .. i])
            end
        end)
    end
    table.insert(pieces, function(breathe)
        find_hall(sx, sz, at.found, breathe)
    end)
    table.insert(pieces, function()
        build_hall(at.found.hall)
    end)
    table.insert(pieces, function(breathe)
        bosses.place(at, breathe)
    end)
    table.insert(pieces, function()
        nodes.on, wilds.places.on, wilds.fields.on, wilds.dungeon.on = true, true, true, true
        city.place(at, ground_at)
    end)
    for _, piece in volcano.places(at) do
        table.insert(pieces, piece)
    end
    steps.run(function()
        return build_turn == mine -- (else the world was closed meanwhile)
    end, pieces, steps.QUICK)
end

-- Would a ruin here stand in a lair or a dead city?
function on_site(at, x, z)
    for id, c in at do
        if id == "found" then
            continue
        end
        local r = if city.BY[id] then 62 else 24
        if id ~= "start" and math.abs(x - c[1]) < r + 8 and math.abs(z - c[2]) < r + 8 then
            return true
        end
    end
    return false
end

-- Dummies are as good as new after a moment.
game.every(2, function()
    for _, id in game.entities("dummy") do
        local hp = health.get(id)
        if hp < 400 and hp == game.prop(id, "before") then
            health.heal(id, 400)
        end
        game.set_prop(id, "before", health.get(id))
    end
end)

-- The bell: three waves of creatures, tougher the more the ringer has fought.
local trial

local function next_wave(p)
    trial.wave += 1
    trial.foes, trial.ends = {}, game.time() + 90
    local tough = 1.6 + 0.12 * trees.earned(p, "fighter") + 0.4 * trial.wave
    local kinds = ({ { "gloomling", "gloomling", "gloomling" }, { "gloomling", "gloomling", "rattler", "puffcap" }, { "gloomling", "gloomling", "gloomling", "rattler", "rattler", "puffcap" } })[trial.wave]
    for i, kind in kinds do
        local a = i / #kinds * math.pi * 2
        local pos = { x = hall.pos.x + math.cos(a) * 4.2, y = hall.pos.y + 0.1, z = hall.pos.z + 1 + math.sin(a) * 3.5 }
        table.insert(trial.foes, spawn_foe(kind, pos, true, tough))
    end
    kit.message(p, "Wave " .. trial.wave .. " of 3", 2.5)
end

game.every(0.5, function()
    if not trial then
        return
    end
    local p, left = trial.p, 0
    for _, id in trial.foes do
        if game.entity(id) then
            left += 1
        end
    end
    local e = game.entity(p)
    if not e or health.is_dead(p) or kit.dist(e.pos, hall.pos) > 45 or game.time() > trial.ends then
        for _, id in trial.foes do
            if game.entity(id) then
                require("flair").effect("poof", game.entity(id).pos)
                game.remove(id)
            end
        end
        trial = nil
        if e then
            hint(p, "The trial is over. Ring the bell to try again.", 5)
        end
    elseif left == 0 and not trial.resting then
        if trial.wave == 3 then
            trial = nil
            trees.did(p, "fighter", "foes", 0, 60)
            trees.count(p, "fighter", "trial")
            give(p, "glowshard", 4)
            give(p, "tonic", 1)
            flag(p, "trial_won")
            sound.to(p, "jingle_win", 0.25)
            kit.message(p, "The trial is won!", 4)
        else
            trial.resting = true
            game.after(2.5, function()
                if trial then
                    trial.resting = nil
                    next_wave(p)
                end
            end)
        end
    end
end)

-- Right click on what stands in the hall.
function use_hall(p, id)
    local e = game.entity(id)
    if not e then
        return false
    elseif arena.use(p, id) or wilds.merchants.use(p, id) or wilds.dungeon.use(p, id) then
        return true
    end
    if e.kind == "war_table" then
        open_table(p, e.pos)
        return true
    elseif e.kind == "stores" then
        open_stores(p, e.pos)
        return true
    elseif e.kind == "market" then
        open_market(p, e.pos)
        return true
    elseif e.kind == "work_post" then
        lend_hand(p, e.pos)
        return true
    elseif e.kind == "altar" then
        bosses.summon(p, e.props.boss)
        return true
    elseif e.kind == "wukong" then
        volcano.talk(p)
        return true
    elseif e.kind == "bell" then
        if trial then
            hint(p, "The trial is on already.", 2)
        else
            sound.at("bell", e.pos, 0.35)
            trial = { p = p, wave = 0, foes = {} }
            next_wave(p)
        end
        return true
    elseif e.kind == "oath" then
        local c = classes.BY_ID[e.props.class]
        for _, id in classes.tiers(c.id) do
            if count(p, id) > 0 then
                hint(p, "You carry " .. (c.held or c.label) .. " already.", 2)
                return true
            end
        end
        give(p, c.weapon, 1)
        take_out(p, c.weapon) -- into the hand at once
        flag(p, "oath")
        sound.to(p, "sk_paladin_5", 0.3)
        require("flair").effect("holy_aura", game.entity(p).pos)
        kit.message(p, c.name .. ": " .. c.label, 3)
        hint(p, "1 to 5: skills     Left click: strike" .. (if c.new then "     Right click: " .. c.right .. "     V: choose what each skill does" else "") .. "     Tab: back to building     Point at the skills in the inventory (E) to read them", 9)
        return true
    end
    return false
end

-- What a weapon on its stand is, for whoever looks at it.
game.every(0.3, function()
    for _, q in kit.players() do
        local s = st(q.id)
        local deep = wilds.dungeon.at(q.pos)
        if not s.menu and (deep or hall and kit.dist(q.pos, hall.pos) < 14) then
            local aim, eye = aiming.of(q.id)
            local hit = aim and game.hit_scan(eye, aim, REACH, past(q.id, eye))
            local e = hit and hit.id and game.entity(hit.id)
            if e and e.kind == "relic" then
                if s.looking ~= hit.id and wilds.dungeon.about(hit.id) then
                    hint(q.id, wilds.dungeon.about(hit.id) .. ".", 5)
                end
                s.looking = hit.id
            elseif e and (e.kind == "oath" or e.kind == "bell") then
                if s.looking ~= hit.id then
                    s.looking = hit.id
                    local c = classes.BY_ID[e.props.class]
                    hint(q.id, if c then c.label .. ", the " .. c.name .. "'s weapon. " .. c.about .. ". Right click: take it" else "Trial bell. Right click: three waves come for you", 6)
                end
            else
                s.looking = nil
            end
        end
    end
end)

---------------------------------------------------------------- the Warden

function wake_warden(p, at)
    kit.message(nil, "The heartstone hums. Something answers...", 4)
    game.effect("magic_sparkle", { x = at.x, y = at.y + 1, z = at.z })
    game.after(5, function()
        local e = game.entity(p)
        local spot = e and (spot_near(e.pos, under_ground(e.pos), 8, 13) or at)
        if not spot then
            return
        end
        require("flair").effect("explosion", spot)
        sound.at("boom", spot, 0.2)
        sound.at("warden_voice", spot, 0.4)
        local id = game.spawn({
            kind = "warden", name = "The Warden", pos = spot, rig = "warden", script = "kit/enemy",
            props = enemy_props(26, 1100, { stomp = false, sight = 60, run = false, reach = 0 }),
        })
        kit.message(nil, "The Warden is awake. Keep moving!", 4)
        local timer
        timer = game.every(3, function()
            local w = game.entity(id)
            if not w then
                game.cancel(timer)
                game.ui_set(nil, "boss", nil)
                return
            end
            local target, d = kit.nearest_player(w.pos, 40)
            local te = target and game.entity(target)
            if te and d > 4 then
                local from = { x = w.pos.x, y = w.pos.y + 1.6, z = w.pos.z }
                moves.foe(id, "attack")
                sound.at("zap_shot", from, 0.3)
                game.flare("lh_glint", id, { part = "hand_r", color = "#c070ff" })
                local shot = game.shoot({ from = from, dir = { x = te.pos.x - from.x, y = te.pos.y + 1 - from.y, z = te.pos.z - from.z }, speed = 17, owner = id, damage = 18, radius = 0.25, effect = "magic_sparkle", model = "", life = 4 })
                if shot then
                    combat.hostile[shot] = true
                end
            end
            if #game.entities("gloomling") < 3 and game.random() < 0.3 then
                spawn_foe("gloomling", { x = w.pos.x + 1.5, y = w.pos.y + 0.2, z = w.pos.z })
            end
            if target then
                hint(target, "Warden: " .. math.ceil(100 * health.get(id) / 1100) .. "%", 3.5)
            end
        end)
    end)
end

---------------------------------------------------------------- kegs

local function light_keg(p, t)
    if t.lit then
        return
    end
    t.lit = true
    local c = { x = t.x + 0.5, y = t.y + 0.5, z = t.z + 0.5 }
    for i = 0, 4 do
        game.after(i * 0.5, function()
            game.effect("sparks", { x = c.x, y = c.y + 0.5, z = c.z }, { x = 0, y = 1, z = 0 })
            sound.at("fuse", c, 0.3)
        end)
    end
    game.after(2.6, function()
        if t.gone then
            return
        end
        land.remove(p, t.x, t.y, t.z)
        city.hit(c, 4.5, 420, p)
        require("flair").effect("explosion", c)
        sound.at("boom", c, 0.4)
        for _, id in game.hit_sphere(c, 4.5, nil, true) do
            game.damage(id, 45, p)
        end
        for dy = 3, -3, -1 do
            for dx = -3, 3 do
                for dz = -3, 3 do
                    local far = dx * dx + dy * dy + dz * dz
                    if far < 8 + hash(t.x + dx, t.y + dy, t.z + dz) * 4 then
                        local x, y, z = t.x + dx, t.y + dy, t.z + dz
                        local name, other = land.name(x, y, z)
                        local b = B[name]
                        if name == "keg" then
                            light_keg(p, other)
                        elseif b and b.hard and not b.proof and not (other and other.loot) and not city.owns(x, y, z) then
                            if b.drop and game.random() < 0.3 and (b.tier or 0) < 3 then
                                spill(bag.new(b.drop, 1), middle(x, y, z))
                            end
                            if name == "chest" or name == "kiln" then
                                break_block(p, x, y, z, "lost")
                            else
                                land.remove(p, x, y, z)
                            end
                        end
                    end
                end
            end
        end
        game.after(0.4, function()
            for dx = -3, 3 do
                for dz = -3, 3 do
                    land.settle(p, t.x + dx, t.y + 3, t.z + dz)
                end
            end
        end)
    end)
end

---------------------------------------------------------------- using things

local function sleep(p)
    local e = game.entity(p)
    game.set_prop(p, "checkpoint", { x = e.pos.x, y = e.pos.y + 0.1, z = e.pos.z })
    saves.set_data(p, "home", string.format("%.2f,%.2f,%.2f", e.pos.x, e.pos.y + 0.1, e.pos.z))
    flag(p, "slept")
    local _, night = clock()
    if not night then
        sound.to(p, "ui_click", 0.25)
        kit.message(p, "This is home now. Come back at night to sleep.", 4)
        return
    end
    for _, kind in FOES do
        if #game.near(e.pos, 10, kind) > 0 then
            hint(p, "Not with something prowling so close.", 3)
            return
        end
    end
    local gate = void.near(e.pos)
    if gate and kit.dist(gate.pos, e.pos) < 45 then
        hint(p, "Not with a void gate so close.", 3)
        return
    end
    game.set_time_of_day(6.2, DAY_MINUTES)
    health.heal(p, 60)
    st(p).food = math.max(10, st(p).food - 15)
    sound.to(p, "rest", 0.4)
    kit.message(p, "You slept till morning.", 3)
end

local function use_thing(p, t)
    local s = st(p)
    local at = middle(t.x, t.y, t.z)
    if t.name == "workbench" or t.name == "forge" or t.name == "loom" then
        open_craft(p, t.name)
    elseif t.name == "kiln" then
        s.kiln = kiln_of(p, t)
        sound.at("build", at, 0.25, "stone")
        open_menu(p, "kiln")
    elseif t.name == "chest" and t.hoard then
        sound.at("chest_open", at, 0.35)
        wilds.hoard(p, t)
    elseif t.name == "chest" then
        s.chest, s.chest_key = chest_of(p, t), chest_key(t)
        sound.at("chest_open", at, 0.35)
        open_menu(p, "chest")
    elseif t.name == "door" then
        if t.open and in_the_way(t.x, t.y, t.z) then
            return true
        end
        land.swing_door(t)
        sound.at(if t.open then "door_creak" else "door_shut", at, 0.35)
    elseif t.name == "bed" then
        sleep(p)
    elseif t.name == "house_map" then
        map.open_house(p, t.x, t.y, t.z)
    elseif B[t.name].plant then
        wilds.pick(p, t, p)
    elseif t.name == "keg" then
        hint(p, "Run!", 2)
        light_keg(p, t)
    elseif t.name == "hung_cloth" then
        break_block(p, t.x, t.y, t.z)
        sound.at("equip", at, 0.4)
        hint(p, "Fire-washed cloth: no flame burns it.", 4)
    else
        return false
    end
    moves.swing(p, "use")
    return true
end

local function strike(p, hit)
    local s = st(p)
    local e = game.entity(hit.id)
    if not e or e.is_player or not (combat.FOES[e.kind] or e.kind == "animal") or game.time() < s.next_hit then
        return
    end
    s.next_hit = game.time() + 0.35 / combat.haste(p)
    local it = held(p)
    local d = it and I[it.id]
    if it and it.id == "maul" then
        s.next_hit = game.time() + 0.6
        for _, id in combat.around(hit.point, 1.8) do
            if id ~= hit.id then
                game.damage(id, 18, p)
            end
            combat.throw(id, game.entity(p).pos, 7, 4)
        end
    end
    if it and it.id == "palm_fan" then -- a gust: whatever stands before it flies off
        s.next_hit = game.time() + 0.55
        local from = game.entity(p).pos
        game.effect("jade_burst", hit.point)
        sound.at("whoosh", hit.point, 0.35)
        for _, id in combat.cone({ x = from.x, y = from.y + 1, z = from.z }, aiming.of(p) or { x = 1, y = 0, z = 0 }, 5, 0.6) do
            if id ~= hit.id then
                game.damage(id, 16 * combat.power(p), p)
            end
            combat.throw(id, from, 11, 5)
        end
    end
    s.back = not s.back
    moves.act(p, if not (d and d.tool) then "thrust" elseif s.back then "slash" else "slash_back")
    game.effect("hit", hit.point)
    feel.landed(p, hit.point, it and it.id == "maul" or d and d.tool == "sword")
    if e.kind ~= "zombie" and e.kind ~= "warden" and e.kind ~= "boss" and combat.FOES[e.kind] and e.kind ~= "dummy" and not combat.FIXED[e.kind] and not (it and (it.id == "maul" or it.id == "palm_fan")) and not game.prop(e.id, "raid") then
        combat.throw(hit.id, game.entity(p).pos, 3, 3.2) -- knocked back a step
    end
    sound.at(if d and d.tool == "sword" then "sword_hit" else "tool_hit", hit.point, 0.4)
    game.damage(hit.id, (d and d.damage or 7) * combat.power(p), p)
    if d and d.tool then
        wear(p, hand_slot(p))
    end
end

-- A swing of the maul at a wall of a dead city.
function maul_wall(p, aim, eye)
    local s = st(p)
    local hit = game.raycast(eye, aim, 4.2)
    if not hit or game.time() < s.next_hit or not city.at(hit.point.x, hit.point.z, 1) then
        return false
    end
    s.next_hit = game.time() + 0.6
    game.swing(p)
    moves.act(p, "smash")
    game.after(0.24, function()
        if city.hit(hit.point, 1.7, 150, p) > 0 and held(p) and held(p).id == "maul" then
            wear(p, hand_slot(p))
        end
    end)
    return true
end

-- A breach charge flies, sticks where it lands and goes off.
local arrows = {} -- arrows of players in the air
local charges = {}
local function throw_charge(p, aim, eye)
    local id = game.shoot({
        from = { x = eye.x + aim.x * 0.6, y = eye.y + aim.y * 0.6, z = eye.z + aim.z * 0.6 }, dir = { x = aim.x, y = aim.y + 0.12, z = aim.z }, speed = 20, gravity = 12, life = 4,
        owner = p, radius = 0.15, model = "p_charge", effect = "sparks", sound = "",
    })
    if id then
        charges[id] = p
        sound.at("throw", eye, 0.35)
    end
end

-- A firework climbs where one looks and opens in three colours. The dead of a city go to see what it was.
local rockets = {} -- rocket -> what opens it
local function light_firework(p, aim, eye)
    local from = { x = eye.x + aim.x * 0.6, y = eye.y + aim.y * 0.6, z = eye.z + aim.z * 0.6 }
    local dir = combat.unit(aim.x, math.max(aim.y, 0.15) + 0.35, aim.z)
    local id = game.shoot({ from = from, dir = dir, speed = 24, gravity = 0, life = 1.6, owner = p, radius = 0.1, model = "p_rocket", effect = "sparks", sound = "" })
    if not id then
        return
    end
    sound.at("fire_cast", eye, 0.3)
    local left = game.time()
    rockets[id] = function()
        rockets[id] = nil
        local far = 24 * (game.time() - left)
        local at = { x = from.x + dir.x * far, y = from.y + dir.y * far, z = from.z + dir.z * far }
        if game.entity(id) then
            game.remove(id)
        end
        local flair = require("flair")
        for k, name in ({ { "fire_burst", "holy_burst", "jade_burst" }, { "blood_burst", "holy_burst", "storm_burst" }, { "arcane_burst", "fire_burst", "holy_burst" } })[game.random(1, 3)] do
            local a = k * math.pi * 2 / 3
            flair.effect(name, { x = at.x + math.cos(a) * 1.4, y = at.y + (k - 2), z = at.z + math.sin(a) * 1.4 })
        end
        game.effect("stars", at)
        game.light(at, 22, { color = "#ffd08a", strength = 10, seconds = 0.8, to_radius = 6 })
        sound.at("boom", at, 0.3)
        local c = city.at(at.x, at.z, 20)
        if c and c.ready then
            city.on_noise(c, at, 80)
        end
    end
    game.after(1.3, function()
        if rockets[id] then
            rockets[id]()
        end
    end)
end
game.on("projectile_hit", function(hit)
    if arrows[hit.id] then
        arrows[hit.id] = nil
        sound.at("arrow_hit", hit.pos, 0.8)
        return
    end
    if rockets[hit.id] then
        rockets[hit.id]()
        return
    end
    local p = charges[hit.id]
    if not p then
        return
    end
    charges[hit.id] = nil
    local at = hit.pos
    local stuck = game.spawn({ kind = "charge", pos = { x = at.x, y = at.y - 0.12, z = at.z }, model = "p_charge" })
    local blink = game.light(at, 3, { color = "#ff5030", strength = 3, seconds = 1.2, flicker = 1 })
    for i = 0, 3 do
        game.after(i * 0.3, function()
            sound.at("beep", at, 0.6)
        end)
    end
    game.after(1.2, function()
        game.unmark(blink)
        if stuck then
            game.remove(stuck)
        end
        require("flair").effect("explosion", at)
        game.light(at, 14, { color = "#ffb060", strength = 12, seconds = 0.5, to_radius = 3 })
        sound.at("boom", at, 0.4)
        city.hit(at, 3.6, 330, p)
        for _, id in game.hit_sphere(at, 4, nil, true) do
            local e = game.entity(id)
            if e and not e.is_player then
                game.damage(id, if combat.FIXED[e.kind] then 130 else 60, p)
                combat.throw(id, at, 11, 7)
            elseif id == p then
                game.damage(id, 15, p)
            end
        end
    end)
end)

-- Roman concrete, on what a town built.
-- The place in the wall or road that is looked at (the ray stops on its face), or nil.
function wilds.pours(hit, eye)
    local d = { x = hit.point.x - eye.x, y = hit.point.y - eye.y, z = hit.point.z - eye.z }
    local n = 0.3 / math.max(0.1, math.sqrt(d.x ^ 2 + d.y ^ 2 + d.z ^ 2))
    local at = { x = hit.point.x + d.x * n, y = hit.point.y, z = hit.point.z + d.z * n }
    return if town.building_at(at.x, at.z) or roads.at(math.floor(at.x), math.floor(at.z)) then at else nil
end
function wilds.pour(p, at)
    local need, why = town.firm(at.x, at.z, count(p, "concrete"))
    if not need then
        hint(p, why, 3)
        sound.to(p, "ui_error", 0.2)
        return
    end
    take(p, "concrete", need)
    refresh(p)
    moves.swing(p, "use")
    sound.at("build", at, 0.6, "stone")
    game.effect("dust", at, { x = 0, y = 1, z = 0 }, "roman_concrete")
    hint(p, why, 4)
end

-- Right click: what is looked at first, then the thing chosen on the bar.
local function use(p, aim, eye, again)
    local s = st(p)
    if chosen(p) and chosen(p).id == "breach_charge" then
        if not again then
            throw_charge(p, aim, eye)
            use_up(p)
            moves.swing(p, "cast")
        end
        return
    end
    if chosen(p) and chosen(p).id == "fireworks" then
        if not again then
            light_firework(p, aim, eye)
            use_up(p)
            moves.swing(p, "cast")
        end
        return
    end
    local hit = game.hit_scan(eye, aim, REACH, past(p, eye))
    if hit and hit.id then
        if again or use_hall(p, hit.id) then
            return
        elseif spells.second(p, aim, eye) then
            s.second = true -- (held down it goes on)
        else
            feed(p, hit.id)
        end
        return
    end
    local x, y, z
    if hit then
        x, y, z = cells_of(hit)
        local _, t = land.name(x, y, z)
        if t and B[t.name].use then
            if not again then
                use_thing(p, t)
            end
            return
        end
    end
    if spells.second(p, aim, eye) then
        s.second = true
        return
    end
    local it = chosen(p)
    local d = it and I[it.id]
    if not d then
        return
    end
    if it.id == "bow" or it.id == "hoe" then
        if not again then
            hint(p, if it.id == "bow" then "Hold left click to draw the bow." else "Left click grass or dirt to till it.", 3)
        end
    elseif d.equip then
        if not again then
            equip(p, s.sel)
        end
    elseif it.id == "concrete" and hit and wilds.pours(hit, eye) then
        if not again then
            wilds.pour(p, wilds.pours(hit, eye))
        end
    elseif d.salts then
        if again then
            return
        elseif (s.salt or 0) > 0 then
            hint(p, "Your food is salted already, for " .. s.salt .. " more.", 3)
        else
            s.salt = d.salts
            use_up(p)
            sound.to(p, "eat", 0.3)
            hint(p, "The next " .. d.salts .. " things you eat fill you half as much again.", 4)
        end
    elseif B[it.id] then
        if hit then
            place(p, hit, aim)
        end
    elseif it.id == "town_center" then
        if again then
            return
        end
        local far = hit or game.raycast(eye, aim, 14)
        if not far then
            hint(p, "Point at open ground.", 2)
            return
        end
        local why = town.found(p, far.point)
        if why then
            hint(p, why .. ".", 3)
            sound.to(p, "ui_error", 0.2)
        else
            use_up(p)
            sound.at("build", far.point, 0.4, "planks")
            kit.message(p, "You found a town!", 4)
            hint(p, "Your first three villagers are building the town center", 8)
        end
    elseif again then
        return
    elseif d.part then
        -- armour goes on, and what was on comes to the hand
        s.inv[BAG + d.part], s.inv[s.sel] = it, s.inv[BAG + d.part]
        s.dirty = true
        sound.to(p, "equip", 0.4)
        hint(p, d.label .. " on.", 2)
        refresh(p)
    elseif d.outfit then
        -- clothes: those worn until now come to the hand
        s.inv[people.SLOT], s.inv[s.sel] = it, s.inv[people.SLOT]
        s.dirty = true
        people.changed(p, s)
        sound.to(p, "equip", 0.4)
        hint(p, d.label .. " on.", 2)
        refresh(p)
    elseif d.utility then
        -- worn, in place of the first when all slots are full
        s.inv[s.sel] = nil
        if table.find(utility.worn(p), it.id) then
            s.inv[s.sel] = it
            hint(p, "You wear one already.", 2)
            return
        elseif not utility.put_on(p, it) then
            s.inv[SLOTS + 1], s.inv[s.sel] = it, s.inv[SLOTS + 1]
        end
        s.dirty = true
        utility.changed(p)
        sound.to(p, "equip", 0.4)
        hint(p, d.label .. " put on. Its key is " .. utility.KEYS[table.find(utility.worn(p), it.id)] .. ".", 3)
        refresh(p)
    elseif it.id == "boat" then
        wilds.boats.launch(p, eye, aim)
    elseif it.id == "papyrus_map" then
        wilds.chart(p)
    elseif items.CROPS[it.id] and hit then
        plant(p, x, y, z)
    elseif items.SEEDS[it.id] and hit then
        wilds.sow(p, it.id, x, y, z)
    elseif d.food and d.food > 0 and s.food > 96 and not d.keeps and not d.brew then
        hint(p, "You are full.", 2)
    end
end

-- Held down: eating takes a moment and blocks go on being placed (right), a bow draws (left).
local function hold_use(p, s, dt)
    local free = not s.menu and not s.restoring and not health.is_dead(p)
    local down = free and game.held(p, "secondary")
    local it = chosen(p)
    local d = it and I[it.id]
    local tea = d and d.brew and combat.of(p).buffs[if d.brew == "beer" then "beer" else "tea"]
    if tea and tea.ends - game.time() > 30 then
        d = nil -- one bowl at a time
    end
    if d and d.food and down and (d.heals or d.brew or d.keeps or s.food <= 96) then
        if s.eating ~= s.sel then
            s.eating, s.chew = s.sel, 0
        end
        s.chew += dt
        if s.chew % 0.3 < dt then
            moves.swing(p, "eat")
            sound.to(p, if d.heals or d.brew then "gulp" else "eat", 0.4)
        end
        game.ui_set(p, "draw", math.floor(100 * s.chew / 1.2))
        if s.chew >= 1.2 then
            s.eating = nil
            local full = d.food
            if (s.salt or 0) > 0 and not d.brew and not d.heals then
                s.salt -= 1
                full *= 1.5
                hint(p, if s.salt > 0 then "Well salted. Enough for " .. s.salt .. " more." else "Well salted. That was the last of it.", 2)
            end
            s.food = math.min(100, s.food + full)
            if d.keeps then
                s.kept = game.time() + d.keeps
                hint(p, "No hunger for " .. d.keeps // 60 .. " minutes.", 3)
            end
            if d.heals then
                health.heal(p, d.heals)
                sound.to(p, "heal", 0.3)
                require("flair").effect("heal_aura", game.entity(p).pos)
            end
            if d.brew == "beer" then
                combat.buff(p, "beer", 180, { label = "Beer", breath = 1, speed = 1.05 })
            elseif d.brew then -- rock tea: focus and stamina
                combat.buff(p, "tea", 180, { label = "Rock tea", sooner = 0.15, speed = 1.1, breath = 1 })
            end
            use_up(p)
            flag(p, "ate")
            show_vitals(p)
            game.ui_set(p, "draw", nil)
        end
        return
    elseif s.eating then
        s.eating = nil
        game.ui_set(p, "draw", nil)
    end
    local bow = held(p) ~= nil and held(p).id == "bow"
    if bow and free and game.held(p, "primary") and count(p, "arrow") > 0 then
        if not s.drawn then
            sound.to(p, "bow_draw", 0.35)
            moves.draw(p, true)
        end
        s.drawn = math.min(1, (s.drawn or 0) + dt)
        game.ui_set(p, "draw", math.floor(100 * s.drawn))
        return
    elseif s.drawn then
        local power = s.drawn
        s.drawn = nil
        moves.draw(p, false)
        game.ui_set(p, "draw", nil)
        local aim, eye = aiming.of(p)
        if aim and free and bow and power > 0.15 and take(p, "arrow", 1) then
            local flying = game.shoot({
                from = { x = eye.x + aim.x * 0.5, y = eye.y + aim.y * 0.5 - 0.1, z = eye.z + aim.z * 0.5 }, dir = aim, speed = 14 + 34 * power, gravity = 9, owner = p,
                damage = math.floor((8 + 26 * power) * combat.power(p)), radius = 0.15, effect = "hit", sound = "",
            })
            if flying then
                arrows[flying] = true
            end
            sound.at("bow_shot", eye, 0.35)
            moves.swing(p, "shoot")
            wear(p, hand_slot(p))
        end
    end
    if down and it and B[it.id] then
        s.again = (s.again or 0.3) - dt
        if s.again <= 0 then
            s.again = 0.2
            local aim, eye = aiming.of(p)
            if aim then
                use(p, aim, eye, true)
            end
        end
    else
        s.again = 0.3
    end
end

-- Third person: the camera fits the body, and the block in view has its outline.
local function behind(p, s)
    local view
    for _, b in combat.of(p).buffs do
        view = view or b.view
    end
    if aiming.outside(p, view) then
        title.view(p)
    end
    -- first person with a weapon of the new classes: through the eyes of the real body
    local c, body = spells.class_of(p), game.entity(p)
    if aiming.own.set(p, c ~= nil and c.new == true and s.menu ~= "town" and aiming.eyes(p) and aiming.own.fits(body.rig)
        and not health.is_dead(p) and not game.in_water(p), c ~= nil and c.id == "assassin") then
        title.view(p)
    end
    if not aiming.third(p) then
        return
    end
    local e = game.entity(p)
    if s.cam_rig ~= e.rig then
        s.cam_rig = e.rig
        title.view(p)
    end
    s.look = (s.look or 0) + 1
    if s.look % 3 == 0 then
        local hit
        if not s.menu and not s.restoring and not health.is_dead(p) and not skilled(p) then
            local dir, eye = game.aim(p)
            local skip = dir and past(p, eye)
            dir = aiming.fix(p, dir, eye, skip)
            hit = dir and game.hit_scan(eye, dir, REACH, skip)
        end
        aiming.outline(p, if hit and not hit.id then hit else nil, s.mining and s.mining.t / s.mining.time)
    end
end

game.on("tick", function(dt)
    for p, s in state do
        if game.entity(p) then
            mine(p, s, dt)
            hold_use(p, s, dt)
            behind(p, s)
            local c = spells.class_of(p)
            if c then
                show_hand(p) -- an animal shape has its own paws
                if not s.menu and not s.restoring and not health.is_dead(p) and game.held(p, "primary") then
                    local aim, eye = aiming.of(p)
                    if aim then
                        spells.strike(p, aim, eye)
                    end
                elseif c.new and not s.menu and not s.restoring and not health.is_dead(p) and game.held(p, "secondary") then
                    local aim, eye = aiming.of(p)
                    if aim and s.second then
                        spells.second(p, aim, eye)
                    end
                else
                    s.second = nil
                end
            end
        end
    end
end)

suits.on_smash = function(p, x, y, z)
    break_block(p, x, y, z)
end

game.on("tick", function()
    suits.tick(function(p)
        local s = state[p]
        return not s or s.menu ~= nil or s.restoring
    end)
end)

local function pick_slot(p, slot)
    st(p).sel = slot
    refresh(p)
end

-- What the hand was doing stops when the tool changes.
local function changed_tool(p)
    local s = st(p)
    s.dirty = true
    if s.tab_told and s.tab_told == s.hint_turn then -- (told to press Tab: done)
        game.ui_set(p, "hint", nil)
    end
    s.tab_told = nil
    stop_mining(p)
    refresh(p)
    sound.to(p, "equip", 0.2)
end

-- Equip the tool in slot i of the bag and take it out. The one that was equipped takes its place.
function equip(p, i)
    local s = st(p)
    s.inv[TOOL], s.inv[i] = s.inv[i], s.inv[TOOL]
    s.out = true
    changed_tool(p)
end

-- Have this tool out, wherever it is carried.
function take_out(p, id)
    local s = st(p)
    if s.inv[TOOL] and s.inv[TOOL].id == id then
        s.out = true
        changed_tool(p)
        return
    end
    for i = 1, BAG do
        if s.inv[i] and s.inv[i].id == id then
            equip(p, i)
            return
        end
    end
end

game.on("control", function(p, name, down)
    local s = state[p]
    if down and s and ((name == "trees" and s.menu == "trees") or (name == "class" and s.menu == "shaman") or (name == "map" and s.menu == "map") or (name == "animals" and s.menu == "animals")) then
        close_menu(p)
        return
    elseif not down or not s or s.menu or s.restoring or title.is_open(p) or dev.is_open(p) or health.is_dead(p) then
        return
    elseif name == "animals" then
        open_animals(p)
    elseif name == "dodge" then
        local _, why = dodge.press(p)
        if why then
            hint(p, why .. ".", 2)
        end
    elseif name == "suit" and pets.riding(p) then
        hint(p, "Get off first: E.", 2)
    elseif name == "suit" then
        if suits.of(p) then
            suits.down(p)
        else
            hint(p, "F and R are for suits: press E and click one to wear it.", 3)
        end
    elseif name == "tool" and tasks.put_down(p) then
        sound.to(p, "touch_wood", 0.3)
    elseif name == "tool" then
        if s.inv[TOOL] then
            s.out = not s.out
            changed_tool(p)
        else
            s.out = nil
            hint(p, "No tool equipped: press E and put a weapon or an explorer's tool beside your armour.", 3)
        end
    elseif string.match(name, "^wear%d$") then
        utility.press(p, tonumber(string.sub(name, 5)))
        refresh(p)
    elseif name == "trees" then
        open_trees(p)
    elseif name == "map" then
        open_map(p)
    elseif name == "class" then
        open_elements(p)
    end
end)

suits.say = function(p, word)
    hint(p, word .. ".", 1.5)
    show_hand(p)
end

game.on("action", function(p, which, aim, eye)
    local s = st(p)
    if title.is_open(p) or s.menu == "title" then
        if which == "menu" then
            title.esc(p)
        end
        return
    elseif which == "menu" then
        -- Esc shuts what is open, or opens the menu. It also presses a "close" button, before
        -- or after this: once shut, it stays shut for a moment. A held Esc is one press.
        if overview.again(s.keys, "menu", 0.55) then
            return
        elseif s.menu == "menu" and title.esc(p) then
            return
        elseif s.menu then
            close_menu(p)
        elseif game.time() - (s.shut or -9) <= 0.3 then
            s.shut = game.time()
        elseif not s.restoring then
            pause(p)
        end
        return
    end
    if health.is_dead(p) or s.restoring then
        return
    end
    if overview.action(p, which, aim, eye) then
        return
    end
    if not s.menu then
        aim, eye = aiming.fix(p, aim, eye, past(p, eye, which == "interact"))
    end
    if which == "interact" or which == "inventory" then
        if s.menu then
            close_menu(p)
            return
        end
        if which == "interact" and (pets.off(p) or wilds.boats.off(p)) then
            return
        end
        local hit = which == "interact" and game.hit_scan(eye, aim, REACH, past(p, eye, true))
        if hit and hit.id and (pets.use(p, hit.id) or wilds.boats.use(p, hit.id)) then
            return
        end
        local at = hit and hit.id and game.entity(hit.id)
        if at and at.kind == "war_table" then
            open_table(p, at.pos)
            return
        elseif at and at.kind == "stores" then
            open_stores(p, at.pos)
            return
        elseif at and at.kind == "market" then
            open_market(p, at.pos)
            return
        elseif at and at.kind == "work_post" then
            lend_hand(p, at.pos)
            return
        elseif at and wilds.merchants.use(p, hit.id) then
            return
        elseif which == "interact" and trains.ride(p, hit) then
            return
        end
        if hit and not hit.id then
            local x, y, z = cells_of(hit)
            local _, t = land.name(x, y, z)
            if t and B[t.name].use then
                use_thing(p, t)
                return
            end
        end
        game.ui_set(p, "note", nil)
        open_menu(p, "bag")
        sound.to(p, "bag_open", 0.3)
        flag(p, "opened_bag")
        return
    end
    if s.menu then
        return
    end
    if which == "key0" then -- R
        if suits.of(p) then
            local word = suits.press(p)
            if word then
                hint(p, word .. ".", 1.5)
            end
            show_hand(p)
        else
            hint(p, "F and R are for suits: press E and click one to wear it.", 3)
        end
        return
    end
    local key = string.match(which, "^key([1-9])$")
    local class = spells.class_of(p)
    if class and key and tonumber(key) <= 5 then
        local name, why = spells.cast(p, tonumber(key), aim, eye)
        if why then
            hint(p, why .. ".", 1.5)
            sound.to(p, "ui_error", 0.12)
        elseif name then
            flag(p, "cast_" .. class.id)
            s.casts = (s.casts or 0) + 1
            if s.casts == 3 then
                guide.did(p, "oath_skills")
            end
        end
    elseif skilled(p) and (key or which == "scroll_up" or which == "scroll_down") then
        if key and not class then
            explorer.use(p, tonumber(key), aim, eye)
        end
        return -- the bar is skills
    elseif key then
        local i = tonumber(key)
        if s.inv[i] and I[s.inv[i].id].equip then
            equip(p, i)
        else
            pick_slot(p, i)
        end
    elseif which == "scroll_up" or which == "scroll_down" then
        pick_slot(p, if which == "scroll_up" then (s.sel - 2) % 9 + 1 else s.sel % 9 + 1)
        local it = chosen(p)
        if it and I[it.id].equip then
            hint(p, "Right click: equip the " .. lower(it.id) .. ".", 2)
        end
    elseif which == "drop" then
        local it = chosen(p)
        if it then
            spill({ id = it.id, n = 1, left = it.left }, { x = eye.x, y = eye.y - 0.4, z = eye.z }, 1.5, { x = aim.x * 1.8, z = aim.z * 1.8 })
            use_up(p)
            moves.swing(p, "use")
            sound.at("throw", eye, 0.16)
        end
    elseif which == "primary" and class then
        spells.strike(p, aim, eye)
    elseif which == "primary" and skilled(p) then
        explorer.click(p, aim, eye)
    elseif which == "primary" and held(p) and held(p).id == "bow" then
        if count(p, "arrow") < 1 then
            hint(p, "No arrows: a stone, a stick and a feather make four.", 3)
        end
    elseif which == "primary" then
        if held(p) and held(p).id == "hoe" then
            local ground = game.hit_scan(eye, aim, REACH, past(p, eye))
            if ground and not ground.id then
                local x, y, z = cells_of(ground)
                local name = land.name(x, y, z)
                if name == "grass" or name == "dirt" or name == "ash" or name == "snow" then
                    till(p, x, y, z)
                    return
                end
            end
        end
        local hit = game.hit_scan(eye, aim, 3.6, past(p, eye))
        if aiming.third(p) and not (hit and hit.id) then
            -- from behind it is hard to point exactly: whoever is in front will do
            local id, e = combat.target(p, aim, eye, 3.2)
            if id then
                hit = { id = id, point = { x = e.pos.x, y = e.pos.y + math.min(1, (e.size and e.size.y or 1.4) * 0.6), z = e.pos.z } }
            end
        end
        if hit and hit.id then
            strike(p, hit)
        elseif held(p) and held(p).id == "maul" then
            maul_wall(p, aim, eye)
        elseif not hit and game.time() >= s.next_hit then
            -- through the air: the body swings too, not only the arm
            s.next_hit = game.time() + 0.35 / combat.haste(p)
            s.back = not s.back
            local d = held(p) and I[held(p).id]
            moves.act(p, if not (d and d.tool) then "thrust" elseif s.back then "slash" else "slash_back")
        end
    elseif which == "secondary" then
        s.again = 0.3
        use(p, aim, eye)
    end
end)

---------------------------------------------------------------- hunger, falling, air, armour

local told_dodge = {}
kit.on("damage", function(id, _, by)
    if kit.is_player(id) then
        show_vitals(id)
        if by and by ~= id and not told_dodge[id] then
            told_dodge[id] = true
            tip_later(id, 1.5, function()
                if state[id] and not health.is_dead(id) then
                    hint(id, dodge.KEY .. ": dodge the way you walk", 5)
                end
            end)
        end
    end
end)

-- Armour turns away blows (not hunger or falls), and wears.
health.filter(function(id, amount, by)
    -- a boss's warned blows go through armour: dodge them instead
    if state[id] and (state[id].restoring or (state[id].menu == "menu" and #game.players() == 1)) then
        return 0
    elseif state[id] and by and by ~= id and not kit.is_player(by) then
        amount *= worlds.hard().harm
    end
    local cut = if by and by ~= id and state[id] and not bosses.piercing then armour_cut(id) else 0
    if cut > 0 then
        for i = BAG + 1, WORN do
            wear(id, i)
        end
    end
    if by and by ~= id then
        amount *= 1 - 0.05 * trees.rank(id, "steady")
    end
    return amount * (1 - cut)
end)

game.on("tick", function(dt)
    for _, p in game.players() do
        local s, e = state[p], game.entity(p)
        if s and e and not s.restoring then
            local y = e.pos.y
            local drop = (s.last_y or y) - y
            s.last_y = y
            if drop > 2 or drop < -2 then
                s.fallen = nil -- moved by the game, not falling
            elseif drop / dt > 9.5 then
                s.fallen = (s.fallen or 2) + drop
            elseif s.fallen then
                if drop / dt < 4 then
                    local d = s.fallen
                    s.fallen = nil
                    if d > 3.6 and not combat.is_soft(p) and not game.in_water(p) and not health.is_dead(p) then
                        game.damage(p, math.max(1, math.floor((d - 3) * 6 * (1 - 0.25 * trees.rank(p, "soft")))))
                        hint(p, "Ouch. That was a long way down.", 2)
                    end
                end
            end
        end
    end
end)

game.every(1, function()
    for _, q in kit.players() do
        local p = q.id
        local s = st(p)
        if not health.is_dead(p) and not s.restoring and s.menu ~= "town" then
            local moved = if s.walk_from then kit.dist(s.walk_from, q.pos) else 0
            s.walk_from = q.pos
            local least = if worlds.hard().calm then 20 else 0
            s.food = math.max(math.min(s.food, least), s.food - (0.05 + (if moved > 2 then 0.04 else 0)) * (if (s.kept or 0) > game.time() then 0 else worlds.hard().hunger or 1) * (1 - 0.1 * trees.rank(p, "belly")))
            local hp, max = health.get(p), health.max(p)
            if s.food <= 0 then
                game.damage(p, 2)
                hint(p, "You are starving. Find something to eat.", 2)
            elseif s.food > 55 and hp < max then
                health.heal(p, 2)
                s.food -= 0.25
            elseif s.food < 20 and game.random(12) == 1 then
                hint(p, "You are hungry.", 3)
            end
            local head = game.voxel({ x = q.pos.x, y = q.pos.y + 1.55, z = q.pos.z })
            if head == "water" then
                s.air -= 7 / (1 + 0.5 * trees.rank(p, "lungs"))
                if s.air <= 0 then
                    s.air = 0
                    game.damage(p, 8)
                end
            else
                s.air = math.min(100, s.air + 30)
            end
            show_vitals(p)
        end
    end
end)

---------------------------------------------------------------- dying: an after-image keeps what was in the bag

local function forget_things(p)
    local s = st(p)
    if s.satchel and game.entity(s.satchel) then
        game.remove(s.satchel)
    end
    if s.shade then
        shade.drop(s.shade)
    end
    s.satchel, s.shade, s.satchel_pos, s.satchel_text = nil, nil, nil, nil
end

local function drop_satchel(p, pos, text)
    forget_things(p)
    local s = st(p)
    s.satchel = game.spawn({ kind = "satchel", name = "Your satchel", pos = pos, model = "satchel", size = { x = 0.7, y = 0.7, z = 0.7 } })
    s.satchel_pos, s.satchel_text = pos, text
end

-- What someone leaves where they fell: themselves, gone over to the void, with
-- what was in their bag. A satchel where none can stand (water, lava), and in a
-- peaceful world. True if it is an after-image.
local function leave_behind(p, pos, text, again)
    forget_things(p)
    local at = not worlds.hard().calm and shade.fits(pos)
    local id = at and shade.raise(p, at, bag.decode(saves.data(p, "satchel_look")), again)
    if not id then
        drop_satchel(p, pos, text)
        return false
    end
    local s = st(p)
    s.shade, s.satchel_pos, s.satchel_text = id, at, text
    return true
end

local function things_back(p)
    local s = st(p)
    local text = s.satchel_text
    forget_things(p)
    for _, stack in bag.decode(text) do
        local part = I[stack.id].part
        if part and not s.inv[BAG + part] then
            s.inv[BAG + part] = stack
        else
            give(p, stack.id, stack.n, stack.left)
        end
    end
    s.dirty = true
    saves.set_data(p, "satchel", nil)
    saves.set_data(p, "satchel_at", nil)
    saves.set_data(p, "satchel_look", nil)
    refresh(p)
    sound.to(p, "equip", 0.4)
    hint(p, "You have your things back.", 3)
end

local function keep_place(p, pos)
    saves.set_data(p, "satchel_at", string.format("%.2f,%.2f,%.2f", pos.x, pos.y, pos.z))
end

shade.setup({
    playing = function(p)
        local s = state[p]
        return s ~= nil and not s.restoring and s.menu ~= "title" and not title.is_open(p)
    end,
    -- beaten: its things go to their owner, or wait in a satchel until they come
    fell = function(p, pos)
        local s, e = state[p], game.entity(p)
        if not s or not e then
            return
        end
        s.shade = nil
        if not health.is_dead(p) and kit.dist(e.pos, pos) < 12 then
            things_back(p)
            return
        end
        keep_place(p, pos)
        drop_satchel(p, pos, s.satchel_text)
        hint(p, "Your after-image is beaten. Your things lie there in a satchel.", 7)
    end,
})

kit.on("death", function(id)
    if not kit.is_player(id) then
        return
    end
    close_menu(id)
    stop_mining(id)
    spells.reset(id)
    show_vitals(id)
    local s, e = st(id), game.entity(id)
    s.food = 70
    if not e or arena.on() then -- (practice costs nothing)
        return
    end
    if bosses.fighting(id) or city.at(e.pos.x, e.pos.z, 20) then
        game.after(3.5, function()
            if state[id] then
                hint(id, "In a lair or a dead city your things stay with you.", 6)
            end
        end)
        return
    end
    -- One after-image at a time: with a new one the old is gone, and all it held. What is
    -- equipped (the tool, the armour) stays on its player, and so does a pick, sword or the like chosen on the bar.
    local lost, carried, worn = s.satchel_text ~= nil, {}, {}
    for i = BAG + 1, SLOTS do
        worn[i - BAG] = if s.hide[i - BAG] then nil else s.inv[i]
    end
    for i = 1, BAG do
        local it = s.inv[i]
        if i == s.sel and it and I[it.id].tree and not I[it.id].equip then
            worn[SLOTS - BAG + 1] = it
        else
            carried[i], s.inv[i] = it, nil
        end
    end
    forget_things(id)
    s.dirty = true
    local text = bag.encode(carried, BAG)
    saves.set_data(id, "satchel", text)
    saves.set_data(id, "satchel_look", bag.encode(worn, SLOTS - BAG + 1))
    if not text then
        saves.set_data(id, "satchel_at", nil)
        refresh(id)
        if lost then
            game.after(3.5, function()
                if state[id] then
                    hint(id, "You fell again before you reached your things. They are gone.", 9)
                end
            end)
        end
        return
    end
    local lies = wilds.dungeon.grave(e.pos) or e.pos -- when the deep falls in: up on the land
    keep_place(id, lies)
    local risen = leave_behind(id, lies, text, false)
    refresh(id)
    if risen and lies == e.pos then -- they see themselves get up
        game.hide(id)
        for k = 0, 7 do
            local a = math.rad(e.yaw + 180 + 45 * k)
            local from = combat.beyond(e.pos, { x = math.cos(a), y = 0, z = math.sin(a) }, 4.5)
            if from and kit.dist(from, e.pos) > 2.5 then
                game.set_camera({ view = "first", ease = 0, at = { x = from.x, y = from.y + 1.7, z = from.z }, look_at = { x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z } }, id)
                break
            end
        end
    end
    game.after(3.5, function()
        if state[id] then
            local where = if risen then "Your after-image rose where you fell, with all that was in your bag. Beat it to get it back." else "What was in your bag lies in a satchel where you fell."
            hint(id, where .. (if lost then " What you left before is gone." else " Fall again before that, and it is gone."), 10)
        end
    end)
end)

-- Back to life at the nearest town. With none, or with a bed in it, at home.
local function wake_up(p)
    local t = state[p] and town.of(p)
    local hall_of = t and t.builds[1]
    if not hall_of or not hall_of.done then
        return
    end
    local home, middle = home_of(p), town.middle_of(hall_of)
    if home and kit.dist(home, middle) < 45 then
        return
    end
    local at = town.door_of(hall_of, 3)
    at = { x = at.x, y = (ground_at(at.x, at.z) or at.y) + 0.1, z = at.z }
    if combat.room(at) then
        game.move(p, at)
    end
end
kit.on("respawn", function(p)
    local s = state[p]
    if not s then
        return
    end
    game.show(p)
    title.view(p)
    wake_up(p)
    local woke = game.entity(p).pos
    local up = combat.dug_out(woke, ground_at)
    if up ~= woke then
        game.move(p, up)
    end
    -- fallen on their own doorstep: not in the arms of what got up there
    local e, other = game.entity(p), s.shade and game.entity(s.shade)
    if other and kit.dist(e.pos, other.pos) < 6 then
        for k = 0, 7 do
            local spot = combat.beyond(other.pos, { x = math.cos(k * math.pi / 4), y = 0, z = math.sin(k * math.pi / 4) }, 8)
            if spot and kit.dist(spot, other.pos) > 6 then
                game.move(p, spot, math.deg(math.atan2(other.pos.z - spot.z, other.pos.x - spot.x)))
                break
            end
        end
    end
    s.last_y = nil
end)

game.every(0.5, function()
    for p, s in state do
        local e = s.satchel and game.entity(p)
        if e and not health.is_dead(p) and kit.dist(e.pos, s.satchel_pos) < 1.8 then
            things_back(p)
        end
    end
end)

---------------------------------------------------------------- the biome bosses

bosses.setup({
    give = give, ground = ground_at, enemy_props = enemy_props,
    class_of = function(p)
        local it = held(p)
        return it and I[it.id] and I[it.id].class
    end,
    note = function(p, text, seconds)
        hint(p, text, seconds or 4)
    end,
    beaten = function(p)
        guide.did(p, "oath_boss")
    end,
    won = function(id, party)
        trees.won(id, party)
        if id == "heart" then
            for p in party do
                game.after(9, function()
                    if state[p] and worlds.inside(p) then
                        tales.find_last(p)
                    end
                end)
            end
        end
    end,
    asks = function(p, id)
        return if trees.can_wake(id) then nil else trees.asks(p, id)
    end,
})

---------------------------------------------------------------- the trees

trees.setup({
    way = function(p, boss)
        local e, lair = game.entity(p), bosses.lair(boss)
        return e and lair and heading(e.pos, lair.pos) or nil
    end,
    told = function(p, text, seconds)
        hint(p, text, seconds)
    end,
    heal = health.heal,
    show = show_tree,
    grown = function(p, tree, n, pos)
        if n >= 4 then -- (a block at a time shows on the bar alone)
            feel.earned(p, n, tree, pos)
        end
    end,
    point = function(p, tree)
        local e = game.entity(p)
        if e then
            game.effect("level_up", e.pos)
        end
        sound.to(p, "level_up_chime", 0.35)
        kit.message(p, tree.name .. ": a point to spend (T)", 3)
    end,
    later = function(p, text) -- (when nothing else is being read)
        tip_later(p, 8, function()
            if state[p] and worlds.inside(p) then
                hint(p, text, 8)
            end
        end)
    end,
    -- An achievement: a big moment for whoever did it, and friends hear of it. It has a place of its own on
    -- the screen, since it comes together with other messages; several wait for each other.
    feat = function(p, name, points, tree)
        local function show(q, first, second, mine)
            local s = st(q)
            local wait = math.max(0, (s.feat_till or 0) - game.time())
            s.feat_till = game.time() + wait + 5
            game.after(wait + 0.5, function()
                if not state[q] or not worlds.inside(q) then
                    return
                end
                game.ui_set(q, "feat", first)
                game.ui_set(q, "feat2", second)
                game.ui_set(q, "feat_c", tree.color)
                local e = mine and game.entity(q)
                if e then
                    game.effect("level_up", e.pos)
                    sound.to(q, "jingle_win", 0.3)
                end
                game.after(4.4, function()
                    if state[q] then
                        game.ui_set(q, "feat", nil)
                    end
                end)
            end)
        end
        local way = string.lower(tree.name)
        show(p, "Achievement: " .. name, "+" .. points .. (if points == 1 then " point" else " points") .. " for the " .. way .. " (T)", true)
        for _, q in game.players() do
            if q ~= p and state[q] and worlds.inside(q) then
                show(q, kit.name(p) .. ": " .. name, "An achievement as " .. (if string.find(way, "^[aeiou]") then "an " else "a ") .. way, false)
            end
        end
    end,
    changed = function(p)
        show_body(p)
        show_tree(p)
    end,
    hand = function(p)
        local i = hand_slot(p)
        return i and I[st(p).inv[i].id].tree
    end,
    boss = function(id)
        return bosses.BY[id].name
    end,
    city = function(id)
        for _, c in city.LIST do
            if c.id == id then
                return c.name
            end
        end
        return id
    end,
    suit = function(id)
        return suits.BY_ID[id].name
    end,
})

-- The map (map.luau): M for one's own, right click for one that stands in a house.
map.setup({
    open = function(p)
        open_menu(p, "map")
    end,
    hint = hint,
    sees = function(p)
        local s = state[p]
        return s ~= nil and not s.restoring and s.menu ~= "town" and worlds.inside(p) and not health.is_dead(p)
    end,
    below = under_ground, home = home_of,
    mini = function(p)
        local s = state[p]
        if not s or s.restoring or not worlds.inside(p) or arena.on() then
            return false
        end
        return if s.menu then nil else title.mini(p)
    end,
    places = function()
        local list = {}
        local function add(pos, icon, color, name)
            table.insert(list, { x = pos.x, z = pos.z, i = icon, c = color, t = name })
        end
        for _, r in ruins do
            add(r.pos, "columns", "#D8CDB4", "Ruin")
        end
        if hall then
            add(hall.pos, "bank", "#F2C75C", "Hall of Oaths")
        end
        for _, d in bosses.LIST do
            local lair = bosses.lair(d.id)
            if lair then
                add(lair.pos, "crown", "#FF9A7A", d.name)
            end
        end
        for _, t in volcano.pagodas do
            add(t.pos, "columns", "#E0604A", "Pagoda")
        end
        for _, c in city.LIST do
            if c.ready then
                add({ x = c.at[1], z = c.at[2] }, "skull", "#C9D8B0", c.name)
            end
        end
        for _, c in horde.camps do
            add(c, "campfire", "#A6E36A", horde.NAMES[c.size])
        end
        for _, at in wilds.merchants.met() do
            add(at, "package", "#FFD95E", "Wandering merchant")
        end
        for _, t in town.towns do
            if t.builds[1] then
                add(town.middle_of(t.builds[1]), "castle-turret", "#F2C75C", town.title(t))
            end
        end
        return list
    end,
    sight = explorer.sight,
    day = function()
        return day
    end,
    fallen = function(p)
        local s = st(p)
        return s.satchel_pos, s.shade ~= nil
    end,
})
land.on_gone = function(t)
    if t.name == "house_map" then
        map.taken(t.x, t.y, t.z)
    end
end

-- New land, and what stands in it.
game.every(1, function()
    local w = worlds.current()
    for _, q in kit.players() do
        local s = state[q.id]
        if w and s and not s.restoring and worlds.inside(q.id) then
            show_tree(q.id)
            if s.menu ~= "town" and not arena.on() then
                trees.see(q.id, q.pos, w.at.start)
                trees.reach(q.id, "explorer", "map", map.squares(q.id))
                trees.reach(q.id, "explorer", "pages", tales.count(q.id))
                for _, d in bosses.LIST do
                    local lair = bosses.lair(d.id)
                    if lair and kit.dist(q.pos, lair.pos) < 30 and trees.found(q.id, "lairs", d.id, 20) then
                        kit.message(q.id, "Found: the lair of " .. d.name, 4)
                    end
                end
                for _, c in city.LIST do
                    if c.ready and math.abs(q.pos.x - c.at[1]) < 60 and math.abs(q.pos.z - c.at[2]) < 60 and trees.found_city(q.id, c.id) then
                        kit.message(q.id, "Found: " .. c.name, 4)
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------- the town

feel.setup({
    hint = function(p, text, seconds)
        hint(p, text, seconds)
    end,
    playing = function(p)
        local s = state[p]
        return s ~= nil and not s.restoring and s.menu ~= "title" and not title.is_open(p)
    end,
    has_class = function(p)
        return spells.class_of(p) ~= nil
    end,
})
stamina.setup({
    food = function(p)
        return st(p).food
    end,
    hint = hint,
})

guide.setup({
    playing = function(p)
        local s = state[p]
        return s ~= nil and not arena.on() and not s.restoring and s.menu ~= "title" and not title.is_open(p)
    end,
    has_class = function(p)
        return spells.class_of(p) ~= nil
    end,
    flag = flag,
    held = function(p)
        local it = chosen(p)
        it = if it and it.id == "town_center" then it else held(p)
        return it and it.id
    end,
    in_town = function(p)
        local t, e = town.of(p), game.entity(p)
        return t ~= nil and t.builds[1] ~= nil and (st(p).menu == "town" or kit.dist(town.middle_of(t.builds[1]), e.pos) < 22)
    end,
})
tasks.setup({
    open = function(p)
        open_menu(p, "task")
    end,
    close = function(p)
        close_menu(p)
    end,
    note = hint,
    hands = function(p)
        show_hand(p)
    end,
    free = function(p) -- can this player go on carrying something?
        return state[p] ~= nil and game.entity(p) ~= nil and worlds.inside(p) and not health.is_dead(p) and not title.is_open(p)
    end,
})
town.setup({
    give = give, take = take, count = count, spawn_foe = spawn_foe,
    inside = function()
        local out = {}
        for _, p in game.players() do
            if worlds.inside(p) and game.entity(p) then
                table.insert(out, p)
            end
        end
        return out
    end,
    world = worlds.key,
    note = function(p, text, seconds)
        hint(p, (string.gsub(text .. ".", "!%.$", "!")), seconds or 4)
    end,
    avoid = function(x, z, r)
        if bosses.near_lair(x, z, r) or city.at(x, z, 14 + r) then
            return true
        end
        if hall and math.abs(x - hall.pos.x) < 13 + r and math.abs(z - hall.pos.z) < 13 + r then
            return true
        end
        for _, ruin in ruins do
            if math.abs(x - ruin.pos.x) < 9 + r and math.abs(z - ruin.pos.z) < 9 + r then
                return true
            end
        end
        return false
    end,
    raised = function(p, b, at)
        if b.kind == "wall" then
            trees.did(p, "builder", "raised", 0, b.len, at, b.len)
        else
            trees.did(p, "builder", "raised", 1, 25, at, 10)
        end
    end,
    founded = function(p)
        flag(p, "founded")
        kit.message(p, "Your town center stands", 4)
        hint(p, "Go in and press E at the map table: run the town from above", 12)
    end,
})
function at_start(x, z)
    local w = worlds.current()
    return w ~= nil and math.abs(x - w.at.start[1]) + math.abs(z - w.at.start[2]) < 6
end
do
local function unused(x, z) -- does nothing of ours stand here?
    if bosses.near_lair(x, z, 0) or city.at(x, z, 11) or volcano.near_pagoda(x, z, 14) then
        return false
    end
    if town.building_at(x, z) or at_start(x, z) then
        return false
    end
    if hall and math.abs(x - hall.pos.x) < 14 and math.abs(z - hall.pos.z) < 14 then
        return false
    end
    for _, ruin in ruins do
        if math.abs(x - ruin.pos.x) < 9 and math.abs(z - ruin.pos.z) < 9 then
            return false
        end
    end
    return true
end
local function wild(x, z)
    return unused(x, z) and not wilds.places.covers(x, z)
end
nodes.setup(wild)
wilds.fields.setup(wild)
wilds.places.setup({
    ground = ground_at, free = unused,
    day = function()
        return day
    end,
    calm = function()
        return worlds.hard().calm == true
    end,
    chest = function(x, y, z, turn, key, holds, all)
        local t = land.set(nil, "chest", x, y, z, turn)
        t.hoard, t.holds, t.all = key, holds, all
        return t
    end,
    cleared = function(p, by)
        local name = p.name or p.kind.name
        for _, q in if name then kit.players() else {} do
            if worlds.inside(q.id) and (q.id == by or kit.dist(q.pos, p) < 45) then
                hint(q.id, name .. ": the dead who kept it are beaten, until tomorrow.", 5)
            end
        end
    end,
})
land.fleeting = function(x, y, z)
    return wilds.dungeon.at({ x = x, y = y, z = z }) ~= nil or wilds.places.of_doors(x, z)
end
wilds.dungeon.setup({
    ground = ground_at, free = unused, hint = hint,
    day = function()
        return day
    end,
    start = function()
        local at = worlds.current().at.start
        return at[1], at[2]
    end,
    calm = function()
        return worlds.hard().calm == true
    end,
    playing = function(q)
        return worlds.inside(q.id) and not title.is_open(q.id)
    end,
    chest = function(x, y, z, turn, key, holds, all)
        local t = land.set(nil, "chest", x, y, z, turn)
        t.hoard, t.holds, t.all = key, holds, all
    end,
    spill = function(item, n, pos, k)
        spill(bag.new(item, n), pos, 0.6, { x = math.cos(k * 1.3) * 1.8, z = math.sin(k * 1.3) * 1.8 })
    end,
    found = function(p)
        trees.did(p, "explorer", "ruins", 1, 60)
    end,
    reward = function(p)
        trees.did(p, "explorer", "ruins", 1, 200)
        flag(p, "looted")
        tales.find(p, true)
        kit.message(p, "The treasure of the deep!", 4)
    end,
    -- What the fallen left where the deep fell in stands up on the land now.
    lift = function(inside, to)
        for p, s in state do
            local at = s.satchel_pos
            if at and inside(at) then
                local up = { x = to.x + game.random() * 3 - 1.5, y = to.y, z = to.z + game.random() * 3 - 1.5 }
                s.satchel_pos = up
                keep_place(p, up)
                for _, id in { s.shade or 0, s.satchel or 0 } do
                    if game.entity(id) then
                        game.move(id, up)
                    end
                end
            end
        end
    end,
})
wilds.warbands.setup({
    playing = function(q)
        return worlds.inside(q.id) and not title.is_open(q.id) and not combat.hidden(q.id)
    end,
    hint = hint,
})
volcano.setup({
    ground = ground_at, taken = on_site, give = give,
    note = function(p, text, seconds)
        hint(p, text, seconds or 4)
    end,
    free = function(x, z) -- (no lava where players start)
        local w = worlds.current()
        return w ~= nil and math.abs(x - w.at.start[1]) + math.abs(z - w.at.start[2]) > 20 and wild(x, z)
    end,
    playing = function(p)
        local s = state[p]
        return s ~= nil and worlds.inside(p) and not s.restoring and not title.is_open(p) and s.menu ~= "town" and not arena.on()
    end,
    heat = function(p) -- what is left of the harm lava and flames do: 1 is all of it
        local suit, it = suits.of(p), held(p)
        local cool = suit ~= nil and suit.id == "emberpaw" or it ~= nil and it.id == "palm_fan"
        return if cool then 0 else utility.heat(p)
    end,
})
-- In the world, and not at a menu (menu: that does not matter).
function utility.free(p, menu)
    local s = state[p]
    return s ~= nil and not s.restoring and game.entity(p) ~= nil and s.menu ~= "title" and s.menu ~= "town" and not title.is_open(p) and (menu or s.menu == nil)
end
utility.setup({
    worn = utility.worn, note = hint, past = past, aim = aiming.of, free = utility.free, changed = refresh,
})
utility.storm.setup({
    note = hint, light = title.light,
    veil = function(p)
        return utility.has(p, "sand_veil")
    end,
    out = function(p)
        local e = game.entity(p)
        return e ~= nil and utility.free(p, true) and not arena.on() and not bosses.fighting(p) and not under_ground(e.pos)
    end,
})
end
-- What one of the dead leaves behind.
local function dead_fell(p, kind, pos, n)
    trees.fell(pos, n, p)
    local at = { x = pos.x, y = pos.y + 0.5, z = pos.z }
    local r = game.random()
    if kind == "brute" then
        spill(bag.new("raw_iron", game.random(2, 4)), at)
    elseif r < 0.12 then
        spill(bag.new("gloom", 1), at)
    elseif r < 0.18 then
        spill(bag.new("coal", 2), at)
    end
    local coins = wilds.merchants.purse(kind)
    if coins > 0 then
        spill(bag.new("gold", coins), at)
    end
end
zombies.setup({
    note = function(p, text, seconds)
        hint(p, text, seconds)
    end,
    break_other = function(x, y, z)
        land.lose(x, y, z)
        land.remove(nil, x, y, z)
        sound.at("rock_break", { x = x + 0.5, y = y + 0.5, z = z + 0.5 }, 0.2)
    end,
    fell = dead_fell,
    freed = function(p, c)
        local key = "city_" .. c.id
        guide.did(p, "oath_city")
        kit.message(p, c.name .. " is free of the dead!", 7)
        sound.to(p, "jingle_win", 0.4)
        give(p, "gold", 20)
        give(p, "breach_charge", 4)
        if not saves.data(p, key) then
            flag(p, key)
            trees.did(p, "fighter", "cities", 1, 100)
            give(p, "starstone", 5)
            game.after(7.5, function()
                if state[p] and worlds.inside(p) then
                    tales.find(p)
                end
            end)
        end
        game.track("city_free", p)
    end,
})
land.on_cell = function(x, y, z, solid, p)
    if solid then
        explorer.laid(x, y, z)
    else
        explorer.dug(p, x, y, z)
    end
    city.changed_cell(x, y, z, solid, p)
end

-- The explorer's tools.
spells.other = explorer.show
explorer.setup({
    hint = hint, ground = ground_at,
    day = function()
        return day
    end,
    spill = function(id, n, pos)
        spill(bag.new(id, n), pos, 0.8)
    end,
    open_map = open_map,
    busy = function(p)
        local s = state[p]
        return s == nil or s.menu ~= nil or s.restoring == true or not worlds.inside(p) or arena.on() or health.is_dead(p)
    end,
    avoid = function(x, z)
        if bosses.near_lair(x, z, 6) or city.at(x, z, 12) or town.building_at(x, z) then
            return true
        end
        for _, o in { hall and hall.pos or false, table.unpack(ruins) } do
            local at = o and (o.pos or o)
            if at and math.abs(x - at.x) < 16 and math.abs(z - at.z) < 16 then
                return true
            end
        end
        return false
    end,
    chests = function(p)
        local list = {}
        for _, r in ruins do
            if not saves.data(p, r.key) then
                table.insert(list, { key = r.key, pos = r.chest, name = "A chest" })
            end
        end
        return list
    end,
})
horde.setup({
    below = under_ground,
    day_seconds = DAY_MINUTES * 60,
    playing = function(p)
        local s = state[p]
        return s ~= nil and worlds.inside(p) and not s.restoring and s.menu ~= "title" and not title.is_open(p)
    end,
    start = function()
        local w = worlds.current()
        return w and { x = w.at.start[1], z = w.at.start[2] }
    end,
    -- Nothing else stands or is meant to stand there, and nobody lives there.
    free = function(x, z)
        if bosses.near_lair(x, z, 14) or city.at(x, z, 24) or volcano.near_pagoda(x, z, 20) or (hall and math.abs(x - hall.pos.x) < 30 and math.abs(z - hall.pos.z) < 30) then
            return false
        end
        for _, ruin in ruins do
            if math.abs(x - ruin.pos.x) < 20 and math.abs(z - ruin.pos.z) < 20 then
                return false
            end
        end
        for _, q in kit.players() do
            local home = worlds.inside(q.id) and home_of(q.id)
            if home and math.abs(x - home.x) < 60 and math.abs(z - home.z) < 60 then
                return false
            end
        end
        return true
    end,
    fell = dead_fell,
    cleared = function(c, by, word)
        local at = { x = c.x, y = c.y + 0.6, z = c.z }
        spill(bag.new("gold", 2 + 2 * c.size), at)
        spill(bag.new("raw_iron", 1 + c.size), at)
        if c.size >= 4 then
            spill(bag.new("starstone", c.size - 3), at)
        end
        for _, q in kit.players() do
            if state[q.id] and (q.id == by or kit.dist(q.pos, c) < 40) then
                trees.did(q.id, "fighter", "foes", 0, 40 * c.size, at)
                kit.message(q.id, "The " .. string.lower(horde.NAMES[c.size]) .. " is no more. Threat in the " .. c.land .. ": " .. string.lower(word), 6)
                sound.to(q.id, "jingle_win", 0.4)
            end
        end
    end,
})
wilds.merchants.setup({
    hint = hint, ground = ground_at, count = count, give = give, take = take,
    day = function()
        return day
    end,
    hour = function()
        return game.time_of_day() or 12
    end,
    avoid = function(x, z)
        return bosses.near_lair(x, z, 10) or city.at(x, z, 20) or volcano.near_pagoda(x, z, 14) or wilds.places.covers(x, z)
    end,
    playing = function(p)
        local s = state[p]
        return s ~= nil and worlds.inside(p) and not s.restoring and not title.is_open(p) and not arena.on()
    end,
    open = function(p)
        open_menu(p, "merchant")
    end,
    close = function(p)
        if state[p] and state[p].menu == "merchant" then
            close_menu(p)
        end
    end,
})
horses.setup({
    note = function(p, text, seconds)
        hint(p, text .. ".", seconds)
    end,
    did = function(p, pos)
        trees.did(p, "builder", "bred", 1, 10, pos)
    end,
})
pets.setup({
    hint = hint, under = under_ground, ground = ground_at,
    packs = function(p)
        local s = st(p)
        s.chest, s.chest_key = bag.decode(saves.data(p, "llama")), "llama"
        open_menu(p, "chest")
    end,
    spot = function(pos, least, most)
        return spot_near(pos, false, least, most)
    end,
    spill = function(id, n, pos)
        spill(bag.new(id, n), pos)
    end,
    ruins = function(p)
        local out = {}
        for _, r in ruins do
            if not saves.data(p, r.key) then
                table.insert(out, r)
            end
        end
        return out
    end,
    did = function(p, pos)
        trees.did(p, "explorer", "won", 1, 25, pos)
    end,
    found = function(p, pos)
        trees.did(p, "explorer", "caches", 1, 12, pos)
    end,
    busy = function(p)
        return state[p] == nil or state[p].menu ~= nil or state[p].restoring or health.is_dead(p) or title.is_open(p)
    end,
    fighting = function(p)
        return bosses.fighting(p) or arena.on()
    end,
    avoid = function(pos)
        return city.at(pos.x, pos.z, 6) ~= nil and city.at(pos.x, pos.z, 6) ~= false or town.building_at(pos.x, pos.z) ~= nil or kit.dist(pos, ruins[1] and ruins[1].pos or { x = 1e5, y = 0, z = 0 }) < 14
    end,
})
local let_go = suits.let_go
suits.let_go = function(p) -- (who goes far away by magic leaves the horse behind)
    pets.off(p)
    wilds.boats.off(p)
    let_go(p)
end
wilds.boats.setup({
    hint = hint,
    use_up = function(p)
        use_up(p)
        saves.set_data(p, "afloat", true)
    end,
    give = function(p)
        saves.set_data(p, "afloat", nil)
        give(p, "boat", 1)
    end,
    can = function(p)
        return require("people").is_person(game.entity(p).rig or "player") and not health.is_dead(p) and not game.seat(p) or wilds.boats.on(p) ~= nil and not health.is_dead(p)
    end,
    busy = function(p)
        return state[p] == nil or state[p].menu ~= nil or state[p].restoring
    end,
})
-- Flames in the hearths and braziers, smoke over a kiln at work, rain on who stands in the open.
game.every(1, function()
    local want, players = {}, kit.players()
    if raining > 0 then
        for _, q in players do
            if worlds.inside(q.id) and not under_ground(q.pos) and not game.raycast({ x = q.pos.x, y = q.pos.y + 1.5, z = q.pos.z }, { x = 0, y = 1, z = 0 }, 30) then
                table.insert(want, { key = "rain " .. q.id, name = "lh_rain", where = q.id, player = q.id })
            end
        end
    end
    for t in land.hearths do
        require("flair").near(want, players, t, "lh_hearth", t.x + 0.5, t.y + 0.35, t.z + 0.5)
    end
    require("dungeon").fires(want, players)
    for _, k in kilns do
        if k.burn > 0 then
            require("flair").near(want, players, k.key .. k.owner, "lh_chimney", k.at.x, k.at.y + 0.6, k.at.z)
        end
    end
    require("flair").keep(want)
end)
-- Whoever rests by a hearth heals, and leaves it warm.
game.every(1, function()
    for t in land.hearths do
        for _, q in kit.players() do
            if kit.dist(t, q.pos) < 4.5 and not health.is_dead(q.id) and worlds.inside(q.id) then
                local had = combat.of(q.id).buffs.warm
                if health.get(q.id) < health.max(q.id) then
                    health.heal(q.id, 2)
                end
                combat.buff(q.id, "warm", 240, { label = "Warm", breath = 0.5 })
                if not had then
                    hint(q.id, "Warm: you heal by the hearth, and your breath comes back faster for a while.", 4)
                    game.track("warm", q.id, 1)
                end
            end
        end
    end
end)
trains.setup({
    note = function(p, text, seconds)
        hint(p, text .. ".", seconds)
    end,
})
raid.setup({
    note = function(p, text, seconds)
        hint(p, (string.gsub(text .. ".", "!%.$", "!")), seconds or 5)
    end,
})
overview.setup({
    close = function(p, esc)
        close_menu(p)
        if esc then
            overview.again(st(p).keys, "menu", 0.55) -- the same Esc, if it stays down
        end
    end,
    clock = clock, label = lower,
    note = function(p, text, seconds)
        hint(p, (string.gsub(text .. ".", "!%.$", "!")), seconds)
    end,
})

dev.setup({
    data = saves.data, set_data = saves.set_data,
    give = give, hint = hint, refresh = refresh, st = st, spawn_foe = spawn_foe, spawn_animal = spawn_animal, ground = ground_at, 
    trees_changed = function(p)
        show_body(p)
        show_tree(p)
    end,
    rain = set_rain, storm = utility.storm, close = close_menu, wear_suit = wear_suit, take_out = take_out, day_minutes = DAY_MINUTES,
    day = function()
        return day
    end,
    set_day = function(n)
        day = n
    end,
    hall = function()
        return hall
    end,
    ruins = function()
        return ruins
    end,
})

---------------------------------------------------------------- joining, leaving and saving

local function vec_of(text)
    local x, y, z = string.match(text or "", "^(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)$")
    return x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
end

-- Someone comes: the main menu first.
game.on("join", function(p)
    state[p] = nil
    game.set_inventory(p, false)
    game.set_keys(KEYS, p)
    saves.bring_old(p)
    to_title(p)
end)

function to_title(p)
    local s = st(p)
    s.restoring, s.menu = true, "title" -- nothing in the world reaches them
    game.block_cursor(p, nil)
    game.hold(p, nil)
    title.open(p)
end

-- Into the fighting simulator: a class weapon in the hand and nothing else to think of.
local PRACTICE = 60 -- points for the fighter's tree, to try its choices with
arena.setup({
    hint = hint,
    feed = function(p)
        st(p).food = 100
    end,
    -- in the place of the one before
    arm = function(p, id)
        local s = st(p)
        s.inv[TOOL], s.out = bag.new(id, 1), true
        changed_tool(p)
    end,
})
local function enter_arena(p, hero)
    land.forget_player(p)
    crafting.forget(p)
    state[p] = nil
    local s = st(p)
    s.restoring, s.menu = true, "title"
    people.be(p, people.read(hero), people.USUAL)
    game.set_time_of_day(10.5, 0)
    set_rain(0)
    trees.enter(p)
    if trees.earned(p, "fighter") < PRACTICE then
        trees.give(p, "fighter", PRACTICE - trees.earned(p, "fighter"))
    end
    show_body(p)
    show_tree(p)
    health.heal(p, 1000)
    game.set_prop(p, "checkpoint", arena.start())
    game.move(p, arena.start(), -90)
    land.after_edits(function()
        if state[p] ~= s or not game.entity(p) then
            return -- gone again meanwhile
        end
        s.restoring, s.menu, s.last_y = nil, nil, nil
        game.move(p, combat.beside(p, arena.start(), ground_at, function(q)
            return st(q).menu ~= "title"
        end), -90)
        title.close(p)
        game.ui(p, "hud")
        game.ui_set(p, "goal", nil)
        local class = classes.BY_ID[game.data(p, "me_sim") or ""] or arena.classes()[1]
        s.inv[TOOL], s.out = bag.new(class.weapon, 1), true
        refresh(p)
        show_vitals(p)
        arena.enter(p)
    end)
end

-- Into the world that is open (worlds.luau), as this hero. first: nobody is
-- in it yet, so it is their day that counts. In pieces (steps.luau), each of
-- which may start again from its top; the menu stays up until all is there.
function enter_world(p, hero, first)
    if arena.on() then
        enter_arena(p, hero)
        return
    end
    land.forget_player(p)
    crafting.forget(p)
    state[p] = nil
    local s = st(p)
    s.restoring, s.menu = true, "title"
    local start, starts_over
    local been = saves.data(p, "started") == 3
    local function ready()
        saves.show_log(p)
        s.inv, s.dirty = {}, nil
        people.come_in(p, s, hero)
        s.food = saves.data(p, "food") or 100
        if been then
            local text = (saves.data(p, "bag1") or string.rep("0", 100)) .. (saves.data(p, "bag2") or "")
            s.inv = bag.decode(text)
            if #text ~= 5 * SLOTS then
                -- saved with two tool slots, or none: one weapon with skills stays equipped, the rest goes in the bag
                local was = { s.inv[TOOL] or false, s.inv[TOOL + 1] or false }
                s.inv[TOOL], s.inv[TOOL + 1], s.no_room = nil, nil, {}
                for _, stack in was do
                    if stack and I[stack.id].equip and not s.inv[TOOL] then
                        s.inv[TOOL] = stack
                    elseif stack then
                        table.insert(s.no_room, bag.put(s.inv, 1, BAG, stack))
                    end
                end
                for i = 1, 9 do
                    if not s.inv[TOOL] and s.inv[i] and I[s.inv[i].id].equip then
                        s.inv[TOOL], s.inv[i] = s.inv[i], nil
                    end
                end
                s.dirty = true
            end
            for i, stack in bag.decode(saves.data(p, "worn")) do
                if i <= utility.SLOTS then
                    s.inv[SLOTS + i] = stack
                else -- (worn when there were more slots)
                    s.no_room = s.no_room or {}
                    table.insert(s.no_room, bag.put(s.inv, 1, BAG, stack))
                end
            end
            if saves.data(p, "afloat") then -- they left while they sat in their boat
                saves.set_data(p, "afloat", nil)
                s.no_room, s.dirty = s.no_room or {}, true
                table.insert(s.no_room, bag.put(s.inv, 1, BAG, bag.new("boat", 1)))
            end
        else
            bag.put(s.inv, 1, BAG, bag.new("berries", 3))
            for _, g in people.GIFT do
                bag.put(s.inv, 1, BAG, bag.new(g[1], g[2]))
            end
            s.dirty = true
            saves.set_data(p, "started", 3)
        end
        if first then
            -- (the server goes on where the last one left it, whoever comes back first)
            if not server_hour then
                day = saves.data(p, "day") or 1
            end
            game.set_time_of_day(server_hour or saves.data(p, "hour") or 7, DAY_MINUTES)
            first_clock, was_night = true, false
        end
        starts_over = trees.enter(p) or starts_over
        wonders.read(p, saves.data(p, "gifts"))
        show_body(p)
        show_tree(p)
        health.heal(p, 200)
    end
    local function stand()
        start = worlds.current().at.start
        start = { x = start[1] + 0.5, y = (ground_at(start[1] + 0.5, start[2] + 0.5) or 20) + 0.1, z = start[2] + 0.5 }
        -- Up to 0.41.0 caves opened under the sky. Those mouths are closed: who left the game, sleeps or
        -- fell far down would be shut in, so all that comes up to the surface, once.
        if not saves.data(p, "mouths") then
            for _, key in { "at", "home", "satchel_at" } do
                local q = vec_of(saves.data(p, key))
                if q and under_ground(q) then
                    saves.set_data(p, key, string.format("%.2f,%.2f,%.2f", q.x, ground_at(q.x, q.z) + 0.1, q.z))
                end
            end
            saves.set_data(p, "mouths", true)
        end
        game.set_prop(p, "checkpoint", vec_of(saves.data(p, "home")) or start)
        game.move(p, vec_of(saves.data(p, "at")) or start)
        refresh(p)
        show_vitals(p)
    end
    local function kit_in_bag()
        if not saves.data(p, "town_kit") then
            if s.inv[9] then
                bag.put(s.inv, 1, BAG, bag.new("town_center", 1))
            else
                s.inv[9] = bag.new("town_center", 1) -- in sight, at the end of the hotbar
            end
            s.dirty = true
            saves.set_data(p, "town_kit", true)
            refresh(p)
        end
    end
    -- the dead cities stand first: what the player built in them goes on top
    local function land_there(breathe)
        while not city.built do
            game.busy("Making the land ready", nil)
            breathe(true)
        end
        game.not_busy("Making the land ready")
    end
    local function towns_lined()
        town.enter(p)
    end
    local function towns_there(breathe)
        while town.enter_next(p) do
            breathe(true)
        end
    end
    local function blocks_there(breathe)
        land.restore(p, breathe)
    end
    local function find_room()
        local at = vec_of(saves.data(p, "at")) or start
        if at and game.entity(p) then
            -- (the hall may have been built where an older save left them)
            if not combat.room(at) then
                at.y = ground_at(at.x, at.z) or at.y
            end
            at = combat.beside(p, at, ground_at, function(q)
                return st(q).menu ~= "title"
            end)
            game.move(p, { x = at.x, y = at.y + 0.1, z = at.z })
        end
    end
    local function finish()
        s.restoring, s.menu, s.last_y = nil, nil, nil
        title.close(p)
        game.ui(p, "hud")
        s.in_hand = nil
        refresh(p)
        for _, stack in s.no_room or {} do
            give(p, stack.id, stack.n, stack.left)
        end
        s.no_room = nil
    end
    local function folk(breathe)
        town.wake(p, breathe)
    end
    local function dead()
        if first then
            horde.enter(worlds.key(), worlds.hard().calm, saves.data(p, "horde"))
        end
    end
    local function charts(breathe)
        map.enter(p, breathe)
        explorer.enter(p)
        wilds.merchants.enter(p)
    end
    local function company()
        local sat = vec_of(saves.data(p, "satchel_at"))
        if sat and saves.data(p, "satchel") then
            leave_behind(p, combat.dug_out(sat, ground_at), saves.data(p, "satchel"), true)
        end
        pets.enter(p)
    end
    local function dress()
        if saves.data(p, "at") then
            horde.arrived(p)
        end
        local suit = saves.data(p, "suit")
        if suit and suits.BY_ID[suit] and trees.suit_open(p, suit) then
            suits.wear(p, suit)
            show_hand(p)
        end
        guide.start(p)
        if title.settings(p).tips then
            hint(p, "Hold left click: mine     Right click: place or use     E: inventory     1-9 or wheel: pick", 14)
        end
        if starts_over then
            hint(p, "Levels are gone and everyone starts over: grow your trees and win the suits from the bosses. Press T.", 14)
        elseif not saves.data(p, "wore_suit") then
            tip_later(p, 15, function()
                if state[p] == s and title.settings(p).tips and not s.menu and not saves.data(p, "wore_suit") then
                    hint(p, "Each land's boss guards two suits: fly, swing, leap, tunnel... Press T to see what wakes it.", 10)
                end
            end)
        end
        if not saves.data(p, "opened_map") then
            tip_later(p, 54, function()
                if state[p] == s and title.settings(p).tips and not s.menu and not saves.data(p, "opened_map") then
                    hint(p, "M: your map. It fills in where you go, and you can mark places on it.", 8)
                end
            end)
        end
        if not saves.data(p, "founded") then
            tip_later(p, 27, function()
                if state[p] == s and title.settings(p).tips and not town.own(p)[1] then
                    hint(p, "You carry a Town center (9): right click open ground with it to found your own town.", 10)
                end
            end)
        end
        if not saves.data(p, "oath") then
            tip_later(p, 40, function()
                if state[p] == s and title.settings(p).tips and not s.menu and not saves.data(p, "oath") then
                    hint(p, "The Hall of Oaths is close (see the top right): thirteen weapons, one for each class.", 10)
                end
            end)
        end
    end
    steps.run(function()
        return state[p] == s -- (else they are gone again)
    end, { ready, stand, kit_in_bag, land_there, towns_lined, towns_there, blocks_there, charts, find_room, finish, folk, dead, company, dress })
end

function save(p)
    local s, e = state[p], game.entity(p)
    if not s or s.restoring then
        return
    end
    if not land.save(p) and not s.full then
        s.full = true
        hint(p, "The land can hold no more changes between visits: new ones last until you leave.", 8)
    end
    if s.dirty then
        s.dirty = nil
        local all = table.clone(s.inv)
        -- nothing on the mouse or the grid is lost if the game stops now
        for _, stack in { s.cur or false, table.unpack(s.grid, 1, 9) } do
            if stack then
                bag.put(all, 1, BAG, { id = stack.id, n = stack.n, left = stack.left })
            end
        end
        local text = bag.encode(all, SLOTS) or string.rep("0", 5 * SLOTS)
        saves.set_data(p, "bag1", string.sub(text, 1, 100))
        saves.set_data(p, "bag2", string.sub(text, 101))
        local worn = {}
        for i = 1, utility.SLOTS do
            worn[i] = all[SLOTS + i]
        end
        saves.set_data(p, "worn", bag.encode(worn, utility.SLOTS))
        saves.set_data(p, "outfit", bag.encode({ all[people.SLOT] }, 1))
    end
    trees.save(p)
    map.save(p)
    saves.set_data(p, "food", math.floor(s.food))
    saves.set_data(p, "gifts", wonders.text(p))
    saves.set_data(p, "day", day)
    saves.set_data(p, "hour", math.floor((game.time_of_day() or 7) * 100) / 100)
    town.save(p)
    local camps = horde.text()
    if camps then
        saves.set_data(p, "horde", camps)
    end
    saves.keep_log(p)
    if e and not health.is_dead(p) then
        local at = overview.from(p) or e.pos
        saves.set_data(p, "at", string.format("%.2f,%.2f,%.2f", at.x, at.y, at.z))
    end
end

game.every(3, function()
    for _, p in game.players() do
        save(p)
    end
    town.save_others()
end)

-- The town view answers nobody any more (overview.luau, O.stuck): down to the ground with everyone.
game.every(1, function()
    for _, p in if overview.stuck() then game.players() else {} do
        if overview.on(p) then
            close_menu(p)
            kit.message(p, "The view over the town has stopped. All else goes on; it is back when the game is started again.", 8)
        end
    end
end)

-- shapes and suits come and go with buffs: keep the body's gear in step
game.every(0.5, function()
    for _, p in game.players() do
        if state[p] and game.entity(p) then
            show_hand(p)
        end
    end
end)

-- Out of the world: to the main menu, or out of the game.
function leave_world(p)
    local s = state[p]
    pets.leave(p)
    if game.entity(p) then
        if health.is_dead(p) then
            health.respawn(p)
        end
        close_menu(p)
        dev.forget(p)
        feel.forget(p)
        stop_mining(p)
        spells.reset(p)
        save(p)
        suits.wear(p, nil)
    end
    gear.show(p, nil, {}, true, false)
    gear.forget(p)
    people.forget(p)
    moves.forget(p)
    if s then
        if s.lamp then
            game.unmark(s.lamp)
        end
        if s.shade then
            shade.drop(s.shade)
        end
        if s.satchel and game.entity(s.satchel) then
            game.remove(s.satchel)
        end
    end
    for key, k in kilns do
        if k.owner == p then
            kilns[key] = nil
        end
    end
    state[p] = nil
    map.leave(p)
    explorer.forget(p)
    trees.forget(p)
    overview.forget(p)
    town.leave(p)
    suits.forget(p)
    utility.forget(p)
    utility.storm.forget(p)
    spells.forget(p)
    wonders.forget(p)
    land.forget_player(p)
end

game.on("leave", function(p)
    worlds.leave(p)
    pets.leave(p)
    wilds.boats.left(p)
    wilds.merchants.leave(p)
    state[p] = nil
    title.close(p)
end)

-- The last one is out: the world is empty until the next is opened.
function clear_world()
    build_turn += 1
    arena.clear()
    if on_server then -- no days go by while nobody is there
        server_hour = game.time_of_day() or 7
        game.set_time_of_day(server_hour, 0)
    end
    nodes.on = false
    wilds.fields.clear()
    wilds.places.clear()
    wilds.dungeon.clear()
    wilds.warbands.clear()
    zombies.clear()
    void.clear()
    pets.clear()
    raid.clear()
    horde.clear()
    bosses.clear()
    city.clear()
    volcano.clear()
    wilds.merchants.clear()
    land.clear()
    for _, id in game.entities() do
        local e = game.entity(id)
        if e and not e.is_player then
            game.remove(id)
        end
    end
    map.clear()
    explorer.clear()
    table.clear(ruins)
    table.clear(kilns)
    table.clear(drops)
    drop_count, hall, trial = 0, nil, nil
    game.ui_set(nil, "boss", nil)
    set_rain(0)
end

---------------------------------------------------------------- music

-- A quiet piece now and then, not on and on; in a boss fight for as long as it lasts.
local play_till, play_next = {}, {}
game.every(1, function()
    local now = game.time()
    local _, night = clock()
    for _, p in game.players() do
        local s = state[p]
        if not s or s.restoring or title.is_open(p) then
            play_till[p], play_next[p] = nil, now + 25
        elseif bosses.fighting(p) or raid.alarm(p) then
            sound.music(p, "music_fight")
            play_till[p] = now + 3
        elseif play_till[p] then
            if now >= play_till[p] then
                play_till[p], play_next[p] = nil, now + 120 + 90 * game.random()
                sound.music(p, nil)
            end
        elseif now >= (play_next[p] or 0) and not health.is_dead(p) then
            local dark = night or under_ground(game.entity(p).pos)
            play_till[p] = now + (if dark then 84 else 70) -- each piece twice through
            sound.music(p, if dark then "music_night" else "music_day")
        end
    end
end)
game.on("leave", function(p)
    play_till[p], play_next[p], told_dodge[p] = nil, nil, nil
end)

---------------------------------------------------------------- the menus

function pause(p)
    save(p)
    stop_mining(p)
    st(p).menu = "menu"
    game.ui_set(p, "hint", nil)
    title.pause(p)
    game.ui_set(p, "m_note", if #game.players() == 1 then "Nothing can hurt you while this is open. The day goes on." else "The others play on.")
    sound.to(p, "ui_click", 0.25)
end

worlds.setup({
    build = build_world, clear = clear_world, enter = enter_world, leave = leave_world, back = to_title, ground = ground_at,
    day = function()
        return day
    end,
    note = function(p, text)
        kit.message(p, text, 4)
    end,
})
title.setup({
    worlds = worlds.list, lands = lands.LIST, hards = lands.HARDS, people = people,
    classes = arena.classes, roles = arena.ROLES, role = arena.role, set_role = arena.set_role, practising = arena.on, can_practise = worlds.can_practise,
    practise = function(p)
        return worlds.practise(p, arena.AT)
    end,
    play = worlds.play, create = worlds.create, delete = worlds.delete, hero = worlds.hero, set_hero = worlds.set_hero,
    changed = function(_p, key)
        if key == "me_nature" then
            table.clear(on)
        end
    end,
    dev_ok = dev.allowed,
    resume = close_menu,
    leave = function(p)
        worlds.leave(p)
        to_title(p)
    end,
    quit = function(p)
        if worlds.inside(p) then
            close_menu(p)
            save(p)
        end
        game.quit(p)
    end,
    dev = function(p)
        close_menu(p)
        dev.toggle(p)
    end,
    pages = function(p)
        close_menu(p)
        tales.open(p)
    end,
    animals = function(p)
        close_menu(p)
        open_animals(p)
    end,
    map = function(p)
        close_menu(p)
        open_map(p)
    end,
    trees = function(p)
        close_menu(p)
        open_trees(p)
    end,
})
