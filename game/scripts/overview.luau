-- The view from above: at the map table in the town center the player looks
-- down on the town, chooses people and buildings, and gives orders.
-- world: none
--
-- The player is the camera: they hang in the air (nobody can see or hurt them
-- there), look down at a fixed slant, and the mouse is free. Everything the
-- mouse does comes with the "pointer" event.
--
-- They sit on a small thing (v.rig) that the script moves every tick (v.pos).
-- The player's machine draws a seat evenly between what it hears, 15 times a
-- second. Do not carry the view with game.set_motion or set_camera{at} every
-- tick: with the first the machine guesses ahead, and the picture leaps when a
-- tick comes late; the second moves in 15 steps a second.
--
-- Keys. Since engine 0.18 (with world_clicks) our own controls arrive, pressed
-- and let go. What follows is for older ones, and for test players:
-- while the mouse is free the game window sends only presses of the
-- engine's own sixteen controls: not whether a key is still down, and no
-- controls of our own. So W A S D have a control each, 1 to 9 too, and every
-- other key presses three at once: two of the numbers and then key0. How long
-- a key is held is told from its repeats. Where our own controls do arrive (the
-- editor, test players, a later engine), they are used instead.
-- (Tab finds idle villagers too, but the window of engine 0.7 keeps it to
-- itself, and takes no other key after it until Esc: the hints say the dot.)

local sound = require("sound")
local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")
local combat = require("combat")
local nodes = require("nodes")
local town = require("town")
local events = require("events")
local trains = require("trains")
local walk = require("walk")
local raid = require("raid")
local O = {}

local host = {}
function O.setup(h)
    host = h
end

local views = {} -- player -> view
local B, U = town.B, town.U
local FOV, PITCH = 70, -55
local STEEP, FLAT = -82, -32 -- how far the view can be tilted, straight down and toward the sky
local SWING, TILT = 220, 90 -- degrees it turns and tilts for a pull across the whole screen
local TAN = math.tan(math.rad(FOV / 2)) -- half the screen's width, one metre away
local UP = { 15, 20, 26, 33, 41, 50 } -- heights the wheel goes through (at the slant it starts with)
local EDGE = 0.006 -- this close to the screen's edge (of its width or height) the mouse pushes the view
local TURN_TIME = 0.3
local PULL_X, PULL_Y = 0.008, 0.012 -- of the screen: a mouse that went further with a button down pulls, it does not click
local RIG = "p_arrow" -- what the camera sits on: any small model, never in the picture
local TAPS = 0.21 -- seconds: presses of one key closer than this are taps, not the first repeat
local CONFIRM = 2 -- seconds a key must have been quiet to say yes: longer than any keyboard waits to repeat
local TAG_LINE = 30 -- how high the words over a building are, on a screen 1080 high
local GREEN, AMBER, RED = "#8CFF6A", "#FFD95E", "#FF5A4A"

---------------------------------------------------------------- keys

local PAN = { -- control -> name, keys, how far forward and right
    primary = { "ahead", { "W", "Up" }, 1, 0 },
    secondary = { "back", { "S", "Down" }, -1, 0 },
    drop = { "left", { "A", "Left" }, 0, -1 },
    inventory = { "right", { "D", "Right" }, 0, 1 },
}
local HOTKEYS = { "Z", "X", "C", "V", "N", "M", "J", "K", "L", "O", "P", "I", "U" } -- of the slots in the panel, and of the first buildings in the menu
local SLOTS = 24 -- the last ones have no key
local OTHER = {
    { "cancel", { "Escape" } }, { "turn_left", { "Q" } }, { "turn_right", { "R" } }, { "look", { "Space" } }, { "home", { "H" } }, { "idle", { "Period", "Tab" } },
    { "soldiers", { "F" } }, { "workers", { "G" } }, { "raze", { "Delete", "Backspace" } }, { "help", { "F1" } },
}
for i, key in HOTKEYS do
    table.insert(OTHER, { "slot" .. i, { key } })
end
table.insert(OTHER, { "raid", { "T" } })
table.insert(OTHER, { "menu", { "B" } })

local KEYS = { forward = false, back = false, left = false, right = false, jump = false, run = false, menu = false, interact = "E", own_menu = true, key0 = {}, controls = { dev = "F3" } }
local CODE = {} -- two numbers (tens and ones) -> what the key does
local MOVES = {}
for control, m in PAN do
    KEYS[control] = m[2]
    KEYS.controls["town_" .. m[1]] = m[2]
    MOVES[m[1]] = { m[3], m[4] }
end
for i = 1, 9 do
    KEYS["key" .. i] = { tostring(i) }
    KEYS.controls["town_g" .. i] = tostring(i)
end
do
    local a, b = 1, 1
    for _, o in OTHER do
        b += 1
        if b > 9 then
            a += 1
            b = a + 1
        end
        CODE[a * 10 + b] = o[1]
        KEYS.controls["town_" .. o[1]] = o[2]
        for _, key in o[2] do
            table.insert(KEYS["key" .. a], key)
            table.insert(KEYS["key" .. b], key)
            table.insert(KEYS.key0, key)
        end
    end
end

function O.on(p)
    return views[p] ~= nil
end
town.above = O.on

-- Where the player stood at the table (what a save should remember).
function O.from(p)
    return views[p] and views[p].from
end

local function say(p, text, seconds)
    host.note(p, text, seconds or 3)
end

local function no(p, text)
    say(p, text, 3)
    sound.to(p, "ui_error", 0.12)
end

---------------------------------------------------------------- the camera

-- Which way the view looks, its right and its up.
local function basis(yaw, pitch)
    local y, t = math.rad(yaw), math.rad(pitch)
    local c, s = math.cos(y), math.sin(y)
    return { x = c * math.cos(t), y = math.sin(t), z = s * math.cos(t) }, { x = -s, y = 0, z = c }, { x = -c * math.sin(t), y = math.cos(t), z = -s * math.sin(t) }
end

-- The place on the ground in the middle of the view.
local function focus(v)
    local k = (v.level - v.pos.y) / v.f.y
    return { x = v.pos.x + v.f.x * k, y = v.level, z = v.pos.z + v.f.z * k }
end

-- How high over the town it is: as far from the place in the middle, however the view is tilted.
local function high(v)
    return UP[v.up] * math.sin(math.rad(v.pitch)) / math.sin(math.rad(PITCH))
end

local function eye_over(v, at)
    local up = high(v)
    local k = up / v.f.y
    return { x = at.x + v.f.x * k, y = v.level + up, z = at.z + v.f.z * k }
end

-- `ease`: seconds the picture takes to get there.
local function camera(v, ease)
    game.set_camera({ view = "first", fov = FOV, pitch = v.pitch, yaw = v.yaw, at = v.at, ease = ease }, v.p)
end

-- The camera is here from now on.
local function put_eye(v, x, y, z)
    local q = v.pos
    if q.x ~= x or q.y ~= y or q.z ~= z then
        q.x, q.y, q.z = x, y, z
        game.move(v.rig, { x = x, y = y - v.eye, z = z })
    end
end

-- Straight to another place, or round: the picture is taken there by itself
-- while the seat follows, so that both have arrived when it is let go.
local function jump(v, at, ease)
    v.grab = nil
    v.vx, v.vz = 0, 0
    v.zooming = nil
    v.at = eye_over(v, at)
    v.held_till = game.time() + (ease or 0.15) + 0.2
    put_eye(v, v.at.x, v.at.y, v.at.z)
    camera(v, ease or 0.15)
end

-- Is this place on the screen? Its place there, 0 to 1 from the left and the
-- top. `from` is where the camera is. The screen's shape is learned from the
-- pointer (v.tv: half its height, one metre away), so this fits every window.
local function project(v, from, x, y, z)
    local dx, dy, dz = x - from.x, y - from.y, z - from.z
    local f, r, u = v.f, v.r, v.u
    local far = dx * f.x + dy * f.y + dz * f.z
    if far < 0.5 then
        return nil
    end
    return 0.5 + (dx * r.x + dz * r.z) / (far * 2 * TAN), 0.5 - (dx * u.x + dy * u.y + dz * u.z) / (far * 2 * v.tv)
end

local function learn_shape(v, at)
    local d, f, r, u = at.dir, v.f, v.r, v.u
    local far = d.x * f.x + d.y * f.y + d.z * f.z
    if far < 0.1 or math.abs(at.y - 0.5) < 0.05 then
        return
    end
    local across = (d.x * r.x + d.z * r.z) / far
    local tv = (d.x * u.x + d.y * u.y + d.z * u.z) / far / (1 - 2 * at.y)
    -- (only if the ray fits the view as it is now, not half way through a turn)
    if math.abs(across - (at.x * 2 - 1) * TAN) < 0.03 and tv > TAN / 4 and tv < TAN * 2 then
        v.tv = tv
    end
end

-- Where someone is on the screen: left, top, right, bottom.
local function on_screen(v, from, e)
    local x, foot = project(v, from, e.pos.x, e.pos.y, e.pos.z)
    local _, top = project(v, from, e.pos.x, e.pos.y + 1.8, e.pos.z)
    if not x or not top then
        return nil
    end
    local half = (foot - top) * 0.2
    return x - half, top, x + half, foot
end

local function turn(v, way)
    local now = game.time()
    if now < (v.turning or 0) or (v.grab and v.grab.land) then
        return
    end
    local at = focus(v)
    v.yaw = (math.round(v.yaw / 45) * 45 + 45 * way + 180) % 360 - 180
    v.f, v.r, v.u = basis(v.yaw, v.pitch)
    jump(v, at, TURN_TIME)
    v.turning = now + TURN_TIME
end

-- Was another key pressed since? (A moment ago: the presses of one key can
-- arrive a little mixed with the next one's.)
local function other_key(list, name, now)
    return list.latest ~= list[name] and now - list.latest.last > 0.1
end

-- Is this press only a held key repeating? The first repeat comes a quarter to
-- half a second after the press (`first`: the longest to expect), the others
-- soon after each other; two taps in a row come faster than the first repeat.
-- A keyboard repeats only the key pressed last: after another key it is a new
-- press. `list` remembers each key's last press.
function O.again(list, name, first)
    local now = game.time()
    local k = list[name]
    local gap = if k then now - k.last else 99
    local held = gap < first and (if k.held then gap < 0.3 else gap > TAPS and not other_key(list, name, now))
    list[name] = { last = now, held = held }
    list.latest = list[name]
    return held, gap
end

-- A direction key went down, or repeated.
local function push(v, name)
    local now = game.time()
    local k = v.keys[name]
    local gap = if k then now - k.last else 99
    if gap < 0.2 and k.gap and k.gap > 0.2 and k.gap < 1.2 then
        v.wait = math.clamp(k.gap + 0.1, 0.3, 1.1) -- how long this keyboard waits before it repeats
    end
    local held = k and now < k.till
    -- (the game hears a key at most every tenth of a second, some repeats only every fifth)
    local till = now + (if held and gap < 0.4 then math.max(0.26, gap * 1.4) else v.wait)
    -- only the last key repeats: another one that was held goes on too, for a
    -- second (nobody tells when it is let go)
    for other, o in v.keys do
        if other ~= name and now < o.till then
            local a, b = MOVES[name], MOVES[other]
            if a[1] == -b[1] and a[2] == -b[2] then
                o.till = 0
            elseif o.sure then
                o.till = math.max(o.till, math.min(till, o.last + 1))
            end
        end
    end
    v.keys[name] = { last = now, gap = gap, till = till, sure = held and (k.sure or gap > TAPS) }
end

-- Which way the view is pushed: forward, right, and how hard.
local function pushed(v, now)
    local a, r, hard = 0, 0, 1
    local tapped = true
    for name, m in MOVES do
        local k = v.keys[name]
        if v.down[name] or (k and now < k.till) then
            a += m[1]
            r += m[2]
            tapped = tapped and not v.down[name] and not k.sure
        end
    end
    if a ~= 0 or r ~= 0 then
        return a, r, if tapped then 0.6 else 1
    end
    local at = v.ptr
    if not at then
        return 0, 0, 0
    end
    if not v.box and now - v.ptr_at < 0.25 and now > v.since + 0.6 then
        -- (the pointer speaks up every tick while the view moves; silent, it left the window)
        a = if at.y < EDGE then 1 elseif at.y > 1 - EDGE then -1 else 0
        r = if at.x < EDGE then -1 elseif at.x > 1 - EDGE then 1 else 0
        if a == 0 and r == 0 then
            v.pulled = nil
        elseif v.pulled then
            return 0, 0, 0 -- a pull ended at the edge: not straight back again
        end
    end
    return a, r, hard
end

local function ease(from, to, step)
    return if from < to then math.min(to, from + step) else math.max(to, from - step)
end

-- Pulled with the right button: the view goes round the place in the middle of the screen, as the hand does.
-- (A camera told every tick where it is and what it looks at is drawn smoothly between those places; an `ease` would not be.)
local function orbit(v, now)
    local g, at = v.grab, v.ptr
    if not g.pivot then
        g.pivot, g.x, g.y, g.yaw, g.pitch = focus(v), at.x, at.y, v.yaw, v.pitch
        v.level = g.pivot.y
        v.vx, v.vz, v.zooming = 0, 0, nil
    end
    v.held_till = now + 0.35 -- (then the seat has arrived, too)
    local yaw = (g.yaw + (at.x - g.x) * SWING + 180) % 360 - 180
    local pitch = math.clamp(g.pitch - (at.y - g.y) * TILT, STEEP, FLAT)
    if v.at and yaw == v.yaw and pitch == v.pitch then
        return
    end
    repeat -- not into a hill
        v.yaw, v.pitch = yaw, pitch
        v.f, v.r, v.u = basis(yaw, pitch)
        v.at = eye_over(v, g.pivot)
        local under = game.ground(v.at.x, v.at.z)
        pitch -= 6
    until not under or under + 5 < v.at.y or pitch < STEEP
    put_eye(v, v.at.x, v.at.y, v.at.z)
    game.set_camera({ view = "first", fov = FOV, at = v.at, look_at = g.pivot }, v.p)
end

-- The middle button took hold of the land: it stays under the
-- pointer, so the view goes exactly as far as the hand does.
local function pull(v, dt)
    local g, at = v.grab, v.ptr
    local function ray(x, y)
        local across, up = (x * 2 - 1) * TAN, (1 - y * 2) * v.tv
        local f, r, u = v.f, v.r, v.u
        return f.x + r.x * across + u.x * up, math.min(-0.12, f.y + u.y * up), f.z + r.z * across + u.z * up
    end
    local x, y, z = ray(at.x, at.y)
    if not g.land then
        local eye = v.pos
        local over = at.point and at.point.y -- what is under the pointer: the ground, a roof, a tree
        local high = if over and over < eye.y - 6 then over else v.level
        local k = (high - eye.y) / y
        g.land = { x = eye.x + x * k, y = high, z = eye.z + z * k }
        g.up = eye.y
        v.zooming = nil
    end
    v.vx, v.vz = 0, 0
    v.level = ease(v.level, v.want, 5 * dt)
    g.up += (v.level + high(v) - g.up) * math.min(1, 7 * dt)
    local k = (g.land.y - g.up) / y
    local eye = { x = g.land.x - x * k, y = g.up, z = g.land.z - z * k }
    -- not away from the town
    local far = (v.level - eye.y) / v.f.y
    local ox, oz = eye.x + v.f.x * far - v.home.x, eye.z + v.f.z * far - v.home.z
    local out = math.sqrt(ox * ox + oz * oz)
    if out > v.reach then
        eye.x -= ox * (1 - v.reach / out)
        eye.z -= oz * (1 - v.reach / out)
    end
    if v.at then
        v.at = nil
        camera(v)
    end
    put_eye(v, eye.x, eye.y, eye.z)
end

-- One tick of the view.
local function fly(v, now, dt)
    if v.grab and v.grab.pulls then
        if v.grab.button == "right" then
            orbit(v, now)
        else
            pull(v, dt)
        end
        return
    end
    if v.at then
        if now < v.held_till then
            return
        end
        v.at = nil
        camera(v)
    end
    local a, r, hard = pushed(v, now)
    local x, z = 0, 0
    if a ~= 0 or r ~= 0 then
        local flat = math.sqrt(v.f.x * v.f.x + v.f.z * v.f.z)
        local n = math.sqrt(a * a + r * r)
        local speed = (6 + 0.75 * UP[v.up]) * hard / n
        x = (v.f.x / flat * a + v.r.x * r) * speed
        z = (v.f.z / flat * a + v.r.z * r) * speed
    end
    -- not away from the town
    local at = focus(v)
    local ox, oz = at.x - v.home.x, at.z - v.home.z
    local out = math.sqrt(ox * ox + oz * oz)
    if out > v.reach then
        local away = (x * ox + z * oz) / out
        if away > 0 then
            x -= ox / out * away
            z -= oz / out * away
            v.vx, v.vz = x, z
        end
    end
    -- a short start and a shorter stop
    local dx, dz = x - v.vx, z - v.vz
    local d = math.sqrt(dx * dx + dz * dz)
    local step = (if x == 0 and z == 0 then 130 else 100) * dt
    if d <= step then
        v.vx, v.vz = x, z
    else
        v.vx += dx / d * step
        v.vz += dz / d * step
    end
    -- the height: the wheel moves along the line of sight; hills lift it slowly
    v.level = ease(v.level, v.want, 5 * dt)
    local err = v.level + high(v) - v.pos.y
    local vy = if math.abs(err) < 0.02 then 0 else math.clamp(err * 7, -40, 40)
    local zx, zz = 0, 0
    if v.zooming then
        zx, zz = v.f.x / v.f.y * vy, v.f.z / v.f.y * vy
        if vy == 0 then
            v.zooming = nil
        end
    end
    put_eye(v, v.pos.x + (v.vx + zx) * dt, v.pos.y + vy * dt, v.pos.z + (v.vz + zz) * dt)
end

-- The height the view keeps is that of the land it is over, but only when that
-- is really another height: not every bump, roof or tree.
local function land_level(v)
    local at = focus(v)
    local sum, n = 0, 0
    for _, q in { { 0, 0 }, { 9, 0 }, { -9, 0 }, { 0, 9 }, { 0, -9 } } do
        local b = town.building_at(at.x + q[1], at.z + q[2])
        local y = if b then b.y else nodes.ground(at.x + q[1], at.z + q[2])
        if y then
            sum += math.max(0, y)
            n += 1
        end
    end
    if n > 0 and math.abs(sum / n - v.want) > 4 then
        v.want = math.round(sum / n)
    end
    -- never into a mountain
    local under = game.ground(v.pos.x, v.pos.z)
    if under and under + 10 > v.want + high(v) then
        v.want = math.round(under + 10 - high(v))
    end
end

---------------------------------------------------------------- what is selected

-- The window draws marks (lines, rings, words over the land) on top of the screen (Cubiq-Engine issue 333), so what would
-- lie over a panel is left out here: a line or a ring on the land is cut where it goes under one, a ring round somebody or a word is not drawn. Every mark goes
-- through `draw`, which also keeps going when all of a player's 256 marks are in use.

-- Where the panels are: { left, top, right, bottom }, 0 to 1 of the screen. It follows assets/ui/town.glass.
local function panels(v)
    local wide = 1080 * TAN / v.tv -- of the screen, as the panels are measured
    local out = {}
    local function plate(x0, y0, x1, y1)
        table.insert(out, { (x0 - 6) / wide, (y0 - 6) / 1080, (x1 + 6) / wide, (y1 + 6) / 1080 })
    end
    for _, q in v.plates or {} do
        -- { from the left (or "middle", "right"), its width, from the top (or below 0: from the bottom), its height }
        local w = math.min(q[2], wide - 28)
        local x = if q[1] == "middle" then (wide - w) / 2 elseif q[1] == "right" then wide - 14 - w else 14
        local y = if q[3] < 0 then 1080 + q[3] - q[4] else q[3]
        plate(x, y, x + w, y + q[4])
    end
    return out
end

-- The parts of a line that no panel is over, added to `show`. Returns which parts, as a text.
local function cut(v, a, b, opts, show)
    local eye = v.at or v.pos
    local function seen(q)
        local dx, dy, dz = q.x - eye.x, q.y - eye.y, q.z - eye.z
        local f, r, u = v.f, v.r, v.u
        return dx * r.x + dz * r.z, dx * u.x + dy * u.y + dz * u.z, dx * f.x + dy * f.y + dz * f.z
    end
    local ax, ay, az = seen(a)
    local bx, by, bz = seen(b)
    local parts = { { 0, 1 } }
    for _, q in v.covers do
        -- a panel covers a wedge of the world: the part of the line within its four sides
        local from, to = 0, 1
        local function side(p0, p1) -- inside where this is above 0
            if p0 < 0 and p1 < 0 then
                to = -1
            elseif p0 < 0 then
                from = math.max(from, p0 / (p0 - p1))
            elseif p1 < 0 then
                to = math.min(to, p0 / (p0 - p1))
            end
        end
        local l, t, r, d = (2 * q[1] - 1) * TAN, (1 - 2 * q[2]) * v.tv, (2 * q[3] - 1) * TAN, (1 - 2 * q[4]) * v.tv
        side(az - 0.1, bz - 0.1)
        side(ax - l * az, bx - l * bz)
        side(r * az - ax, r * bz - bx)
        side(t * az - ay, t * bz - by)
        side(ay - d * az, by - d * bz)
        if from < to then
            local left = {}
            for _, s in parts do
                if from > s[1] then
                    table.insert(left, { s[1], math.min(s[2], from) })
                end
                if to < s[2] then
                    table.insert(left, { math.max(s[1], to), s[2] })
                end
            end
            parts = left
        end
    end
    local key = ""
    for _, s in parts do
        if s[2] - s[1] > 0.004 then
            local function at(k)
                return { x = a.x + (b.x - a.x) * k, y = a.y + (b.y - a.y) * k, z = a.z + (b.z - a.z) * k }
            end
            table.insert(show, { at(s[1]), at(s[2]), opts })
            key ..= math.round(s[1] * 200) .. "-" .. math.round(s[2] * 200) .. " "
        end
    end
    return key
end

local ROUND = 24 -- lines a ring on the land is made of where a panel is over a part of it

-- Shows a mark as far as no panel is over it; done again when the view or the panels change.
local function place(v, e)
    local key, show, fn = "", {}, e.fn
    if not v then
        show = { e.args }
    elseif e.fn == game.beam then
        key = cut(v, e.args[1], e.args[2], e.args[3], show)
    elseif e.fn == game.ring and type(e.args[1]) == "table" then
        -- a ring on the land can be wide: whole where no panel is over it, else the lines of it that can be seen
        local m, r, whole = e.args[1], e.args[2], true
        local function at(i)
            local k = i / ROUND * 2 * math.pi
            return { x = m.x + math.cos(k) * r, y = m.y, z = m.z + math.sin(k) * r }
        end
        for i = 1, ROUND do
            local part = cut(v, at(i - 1), at(i), e.args[3], show)
            whole = whole and part == "0-200 "
            key ..= i .. ":" .. part
        end
        if whole then
            key, show = "all", { e.args }
        else
            fn = game.beam
        end
    else
        local at, over = e.args[1], false
        local x, y
        if type(at) ~= "table" then
            local o = game.entity(at)
            at = o and o.pos
        end
        if at then
            x, y = project(v, v.at or v.pos, at.x, at.y, at.z)
        end
        if x then
            local w, up, down = 0, 0, 0
            if e.fn == game.ring then
                local side = project(v, v.at or v.pos, at.x + v.r.x * e.args[2], at.y, at.z + v.r.z * e.args[2])
                w = math.abs((side or x) - x)
                up, down = w * TAN / v.tv * 0.8, w * TAN / v.tv * 0.8
            else
                w, up = #e.args[2] * 7.5 / 1080 * v.tv / TAN, TAG_LINE / 1080
            end
            for _, q in v.covers do
                over = over or (x + w > q[1] and x - w < q[3] and y + down > q[2] and y - up < q[4])
            end
        end
        key = if over then "" else "all"
        show = if over then {} else { e.args }
    end
    if e.key == key then
        return
    end
    for _, id in e.ids do
        game.unmark(id)
    end
    e.key = key
    table.clear(e.ids)
    for _, args in show do
        local ok, id = pcall(fn, table.unpack(args))
        if ok and id then
            table.insert(e.ids, id)
        end
    end
end

local function draw(list, fn, ...)
    local args = { ... }
    local e = { fn = fn, args = args, ids = {} }
    table.insert(list, e)
    place(views[args[#args].player], e)
end

local function wipe(list)
    for _, e in list do
        e.gone = true
        for _, id in e.ids do
            game.unmark(id)
        end
    end
    table.clear(list)
end

-- The view moved, or a panel came or went: all marks again, as far as that changes them. A big
-- town has hundreds, and they are looked at again on every tick the view moves: so only as many
-- as fit in PORTION, the rest on the next ticks. (All scripts of a tick have 50 ms, and a script
-- that needs more again and again is stopped for good: on the server, for everybody.)
local PORTION, SPARE = 3, 22 -- ms; what the rest of the game should still have
local function uncover(v)
    if v.todo then
        v.again = true -- (once more from the start when these are done)
        return
    end
    local todo = {}
    for _, list in { v.marks, v.ghost, v.plans, v.arrow, v.foes } do
        for _, e in list do
            table.insert(todo, e)
        end
    end
    for _, tag in v.tags do
        for _, e in tag.ids do
            table.insert(todo, e)
        end
    end
    v.todo, v.done_to = todo, 0
end
local function uncover_some(v)
    if not v.todo then
        return
    end
    local began, i = game.clock(), v.done_to
    while v.todo[i + 1] do
        i += 1
        if not v.todo[i].gone then
            place(v, v.todo[i])
        end
        if i % 4 == 0 and (game.clock() - began > PORTION or game.time_left() < SPARE) then
            break
        end
    end
    v.done_to = i
    if not v.todo[i + 1] then
        v.todo = nil
        if v.again then
            v.again = nil
            uncover(v)
        end
    end
end

local function well(u)
    local k = health.get(u.id) / u.def.hp
    return if k > 0.66 then GREEN elseif k > 0.33 then AMBER else RED
end

-- Lines between a workplace and the houses that make it faster (or a house and the workplaces
-- it helps), for a building of a kind at a corner. Returns how much faster, 0 to 1, or how many.
function O.links(v, list, kind, x, z)
    local def, n = B[kind], 0
    if def.size and not def.tiers then -- what a house likes near it, and what not
        local here = { kind = kind, x = x, z = z }
        for _, o in v.t.builds do
            local says = o.done and (o.x ~= x or o.z ~= z) and (if kind == "house" then B[o.kind].size and town.neighbour(here, o) elseif o.kind == "house" then town.neighbour(o, here) else nil)
            if says then
                local m = town.middle_of(o)
                draw(list, game.beam, { x = m.x, y = m.y + 1.6, z = m.z }, { x = x + def.size / 2, y = m.y + 1.6, z = z + def.size / 2 }, { color = if says == "bad" then "#FF6A5AC0" else "#6AC8FFC0", size = 5, seconds = 0, player = v.p })
                n += if kind == "well" then 1 else 0
            end
        end
        if kind == "well" then
            return n
        end
    end
    if not def.size or (kind ~= "house" and not def.staff) then
        return 0
    end
    for _, o in v.t.builds do
        local od = B[o.kind]
        if o.done and (if kind == "house" then od.staff ~= nil else o.kind == "house") then
            local gap = math.max(math.abs(o.x + od.size / 2 - x - def.size / 2), math.abs(o.z + od.size / 2 - z - def.size / 2)) - (od.size + def.size) / 2
            if gap <= town.NEARBY.gap and (o.x ~= x or o.z ~= z) then
                n += 1
                local m = town.middle_of(o)
                draw(list, game.beam, { x = m.x, y = m.y + 1, z = m.z }, { x = x + def.size / 2, y = m.y + 1, z = z + def.size / 2 }, { color = "#8CFF6AC0", size = 5, seconds = 0, player = v.p })
            end
        end
    end
    return if kind == "house" then n else town.nearby(v.t, x, z, def.size)
end

local function mark(v)
    wipe(v.marks)
    local look = {}
    for _, u in v.units do
        local color = well(u)
        table.insert(look, color)
        draw(v.marks, game.ring, u.id, 0.75, { color = color, size = 5, seconds = 0, player = v.p })
    end
    v.health = table.concat(look)
    if v.build then
        local m = town.middle_of(v.build)
        local r = if v.build.len then v.build.len / 2 + 0.6 else B[v.build.kind].size * 0.74
        draw(v.marks, game.ring, { x = m.x, y = m.y + 0.3, z = m.z }, r, { color = GREEN, size = 6, seconds = 0, player = v.p })
        O.links(v, v.marks, v.build.kind, v.build.x, v.build.z)
        local rally = v.build.rally
        if rally then
            local q = { x = rally.pos.x, y = rally.pos.y + 0.2, z = rally.pos.z }
            draw(v.marks, game.ring, q, 0.9, { color = AMBER, size = 5, seconds = 0, player = v.p })
            draw(v.marks, game.beam, { x = m.x, y = m.y + 0.3, z = m.z }, q, { color = "#FFD95E90", size = 2, seconds = 0, player = v.p })
        end
    end
end

-- What is ordered and not built yet stays drawn in its place, over trees and
-- hills: blue while it waits, amber once somebody works on it. While a wall or
-- gate is being placed the walls that stand shine too, so that they can be joined.
local PLANNED, BEGUN, STANDS = "#5FD0FF", "#FFC23D", "#FFFFFF"

local function draw_plans(v)
    local joins = v.place == "wall" or v.place == "gate" or v.place == "clear"
    local list, key = {}, {}
    for _, b in v.t.builds do
        local color = if not b.done then (if b.prog > 0 then BEGUN else PLANNED) elseif b.grow then (if b.grow > 0 then BEGUN else PLANNED) elseif joins and b.len then STANDS else nil
        if color then
            table.insert(list, { b, color })
            table.insert(key, b.kind .. b.x .. "," .. b.z .. "," .. (b.len or 0) .. color)
        end
    end
    local now = table.concat(key, " ")
    if now == v.planned then
        return
    end
    v.planned = now
    wipe(v.plans)
    local function line(color, size, x0, y0, z0, x1, y1, z1)
        draw(v.plans, game.beam, { x = x0, y = y0, z = z0 }, { x = x1, y = y1, z = z1 }, { color = color, size = size, seconds = 0, player = v.p })
    end
    for _, q in list do
        local b, color = q[1], q[2]
        if b.len then
            -- a broad line along it, on the ground (on top, where it stands), up and down with the land
            local along = b.turn == 0
            local up = if b.done then 3.1 else 0.15
            local from = 1
            for k = 1, b.len do
                local y = b.ys and b.ys[k] or b.y
                if k == b.len or (b.ys and b.ys[k + 1] or b.y) ~= y then
                    -- its two sides, and a broad pale middle
                    for side, size in { [0] = 5, [0.5] = 14, [1] = 5 } do
                        local c = if side == 0.5 then color .. "70" else color
                        if along then
                            line(c, size, b.x + from - 1, y + up, b.z + side, b.x + k, y + up, b.z + side)
                        else
                            line(c, size, b.x + side, y + up, b.z + from - 1, b.x + side, y + up, b.z + k)
                        end
                    end
                    from = k + 1
                end
            end
        else
            local d, y = B[b.kind].size, b.y + 0.15
            local x, z = b.x, b.z
            line(color, 6, x, y, z, x + d, y, z)
            line(color, 6, x + d, y, z, x + d, y, z + d)
            line(color, 6, x + d, y, z + d, x, y, z + d)
            line(color, 6, x, y, z + d, x, y, z)
            line(color, 2, x, y, z, x + d, y, z + d)
            line(color, 2, x + d, y, z, x, y, z + d)
        end
    end
end

-- Over each building: what it is, how many of its workers are there, how far the builders are.
local ROMAN = { "", " II", " III" }

local function tag_of(t, b, now, crew)
    local def = B[b.kind]
    if b.len then
        return nil
    elseif not b.done then
        return def.name .. "  " .. (if b.prog > 0 then math.floor(b.prog * 100) .. "%" else "waits for builders"), if b.prog > 0 then BEGUN else PLANNED
    end
    local name = def.name .. ROMAN[b.level]
    if b.hit and now - b.hit < 4 then
        return name .. "  under attack", RED
    elseif town.overrun(b) then
        return name .. "  overrun: mend it", RED
    elseif b.grow then
        return name .. "  level " .. b.level + 1 .. ": " .. math.floor(b.grow * 100) .. "%", BEGUN
    elseif b.ore == 0 then
        return name .. "  empty", "#B0B4BC"
    elseif def.staff then
        local n = crew[b] or 0
        if b.want == 0 then
            return name .. "  closed", "#B0B4BC"
        elseif town.room(t, def.makes) < 1 then
            return name .. "  stores full", AMBER
        elseif town.starved(t, b.kind) then
            return name .. "  needs " .. town.good(town.starved(t, b.kind)), AMBER
        end
        return name .. "  " .. n .. "/" .. b.want .. (if n < b.want then " workers" else ""), if n < b.want then AMBER else GREEN
    elseif def.army then
        local have, want = town.heads(t, def.line), ({ town.army(t, def.line) })[2]
        return name .. "  " .. have .. "/" .. want, if have < want then AMBER else GREEN
    elseif b.kind == "center" and t.aging then
        return town.AGES[t.age + 1].name .. " age in " .. math.ceil(t.aging) .. " s", "#FFE9A8"
    elseif b.queue[1] then
        return name .. "  +" .. #b.queue, "#FFE9A8"
    end
    return nil
end

-- A mark of its own over what can be upgraded: amber, it can be done now; red, something is missing.
local UPGRADE, arrows = { ready = AMBER, short = RED }, {}
local function draw_tags(v)
    local now, crew, seen = game.time(), {}, {}
    for _, u in v.t.units do
        if u.job.type == "staff" then
            crew[u.job.b] = (crew[u.job.b] or 0) + 1
        end
    end
    -- Where they stand on the screen, seen from over the town center (so they keep still while the view moves).
    local eye, list, free = eye_over(v, v.home), {}, {}
    for _, b in v.t.builds do
        local text, color = tag_of(v.t, b, now, crew)
        local up = town.up_state(v.t, b)
        if text or up then
            local m = town.middle_of(b)
            local at = { x = m.x, y = b.y + math.min(b.top or B[b.kind].tall, 24) + 0.5, z = m.z }
            local d = { x = at.x - eye.x, y = at.y - eye.y, z = at.z - eye.z }
            local far = math.max(2, d.x * v.f.x + d.y * v.f.y + d.z * v.f.z)
            local k = 540 / v.tv / far
            local x, y = (d.x * v.r.x + d.z * v.r.z) * k, (d.x * v.u.x + d.y * v.u.y + d.z * v.u.z) * k
            if text then
                table.insert(list, { b = b, text = text, color = color, at = at, k = k, x = x, y = y, half = #text * 6.5 })
            end
            if up then
                arrows[b] = arrows[b] or {}
                table.insert(list, { b = arrows[b], text = "▲", color = UPGRADE[up], at = at, k = k, x = x, y = y + 0.1, half = 12, size = 26 })
            end
        end
    end
    table.sort(list, function(a, b)
        return a.y < b.y
    end)
    for _, q in list do
        -- never over another one: up to the first free place, at most four lines higher
        local lift, clash = -1, true
        while clash and lift < 4 do
            lift += 1
            clash = false
            for _, o in free do
                clash = clash or (math.abs(o.x - q.x) < o.half + q.half + 8 and math.abs(o.y - q.y - lift * TAG_LINE) < TAG_LINE)
            end
        end
        if not clash or q.color == RED then
            q.y += lift * TAG_LINE
            table.insert(free, q)
            local b, key = q.b, q.text .. q.color .. lift .. "," .. v.up .. "," .. v.pitch // 6
            seen[b] = true
            local tag = v.tags[b]
            if not tag or tag.key ~= key or now > tag.till then
                if tag then
                    wipe(tag.ids)
                end
                tag = { ids = {}, key = key, till = now + 600 }
                v.tags[b] = tag
                draw(tag.ids, game.float_text, { x = q.at.x, y = q.at.y + lift * TAG_LINE / q.k / v.u.y, z = q.at.z }, q.text, { color = q.color, size = q.size or 19, seconds = 3600, rise = 0, height = 0, player = v.p })
            end
        end
    end
    for b, tag in v.tags do
        if not seen[b] then
            wipe(tag.ids)
            v.tags[b] = nil
        end
    end
    for b in arrows do
        if b.gone then
            arrows[b] = nil
        end
    end
end

-- Where raiders come from: an arrow on the land into the town, amber while they gather.
local function draw_raid(v)
    local r = v.t.raid
    local key = r and (r.from .. (if r.at then "a" else "b"))
    for _, gr in r and r.group and r.group.gates or {} do
        key ..= if gr.broken then "x" else "o"
    end
    if key == v.raided then
        return
    end
    v.raided = key
    wipe(v.arrow)
    if not r then
        return
    end
    local color = if r.at then "#FFC23D" else "#FF4A3A"
    for i, side_at in r.sides do
        if r.group and r.group.gates[i].broken then
            continue
        end
        local a = side_at * math.pi / 4
        local dx, dz = math.cos(a), math.sin(a)
        local function at(out, side)
            local x, z = v.home.x + dx * out - dz * side, v.home.z + dz * out + dx * side
            return { x = x, y = math.max(v.home.y, nodes.ground(x, z) or 0) + 1, z = z }
        end
        for _, side in { -1, 1 } do
            draw(v.arrow, game.beam, at(34, side), at(17, side), { color = color, size = 9, seconds = 0, player = v.p })
            draw(v.arrow, game.beam, at(17, side), at(17, side * 3.5), { color = color, size = 9, seconds = 0, player = v.p })
            draw(v.arrow, game.beam, at(17, side * 3.5), at(12, 0), { color = color, size = 9, seconds = 0, player = v.p })
        end
        draw(v.arrow, game.beam, at(34, -1), at(34, 1), { color = color, size = 9, seconds = 0, player = v.p })
    end
end

local function choose(v, units, build)
    v.units, v.build = units or {}, build
    v.place, v.corner, v.sure, v.sweep, v.menu = nil, nil, nil, nil, nil
    wipe(v.ghost)
    mark(v)
    O.show(v)
end

-- Put people to those chosen (Shift): the ones there already leave if `toggle`.
local function add(v, units, toggle)
    local out = table.clone(v.units)
    for _, u in units do
        local i = table.find(out, u)
        if not i then
            table.insert(out, u)
        elseif toggle then
            table.remove(out, i)
        end
    end
    choose(v, out)
end

local function chosen(v, soldier)
    local out = {}
    for _, u in v.units do
        if (u.def.soldier or false) == soldier and v.t.by_id[u.id] then
            table.insert(out, u)
        end
    end
    return out
end

local function pick_all(v, fn)
    local out = {}
    for _, u in v.t.units do
        if fn(u) then
            table.insert(out, u)
        end
    end
    return out
end

local WORKING = { food = "farming", wood = "cutting wood", stone = "cutting stone", coal = "digging coal", jam = "making jam", coffee = "picking coffee", tea = "picking tea", dates = "picking dates", fish = "smoking fish", fireworks = "making fireworks", gold = "digging for gold", iron = "digging iron", flour = "grinding flour", planks = "sawing planks", bread = "baking bread", tools = "forging tools" }
local DOING = { idle = "waiting", move = "walking", build = "building", attack = "fighting", follow = "guarding you" }

local function doing(u)
    local job = u.job
    return if job.type == "gather" then "gathering " .. town.good(job.res) elseif job.type == "staff" then WORKING[B[job.b.kind].makes] elseif u.t and town.defends(u.t, u) then "defending the town" elseif u.hold then "waiting where you told them" else DOING[job.type]
end

---------------------------------------------------------------- the panel

-- Were all the villagers chosen told to wait?
local function waiting(v)
    for _, u in v.units do
        if not u.def.soldier and not u.hold then
            return false
        end
    end
    return #v.units > 0
end

-- The build menu: a row for each age, a column for each purpose (town.PURPOSES). Each thing in it is an action for `use`.
local COLUMNS = { -- as they stand in town.glass
    economy = "eco", town = "adm", army = "mil", defence = "def",
}
local function offer(t, kind)
    local def, one, locked = B[kind], town.standing(t, kind), town.locked(t, kind)
    local cost = town.price(t, kind)
    local poor = town.lacks(t, cost)
    local each = if kind == "wall" or kind == "road" then " a metre" else ""
    return {
        do_ = if one then "goto" else "place", arg = one or kind, icon = "i_" .. def.icon, name = town.called(t, kind),
        cost = if one then "You have it" else town.cost_text(cost) .. each,
        about = def.about .. (if def.land then ". With " .. string.lower(town.TREATS[def.makes].name) .. ", " .. town.TREATS[def.makes].does else ""),
        why = if one then "A town has one of each workplace. Click to go there: upgrade it, or set how many work there" else locked or poor,
        -- how it looks: to be had, standing already, too dear, or not in this age
        fill = if one then "#22331E" elseif locked then "#1C1C22" elseif poor then "#2C2C34" else "#3E4A34",
        line = if one then "#4E7A3A" elseif locked then "#2A2A32" elseif poor then "#4A4A55" else "#8CB060",
        color = if one then "#A8D890" elseif locked then "#74747E" elseif poor then "#B8B8C2" else "#FFFFFF",
        dim = locked ~= nil or nil, mark = if one then "✓" else nil,
    }
end

local ROWS = 0.7 -- seconds
local function menu_rows(v)
    local t, rows, n = v.t, {}, 0
    if v.rows and game.time() < v.rows_till and v.rows_age == t.age then
        return v.rows, true
    end
    v.rows, v.rows_till, v.rows_age = rows, game.time() + ROWS, t.age
    local kinds = table.clone(town.BUILD)
    table.insert(kinds, town.special(t))
    table.insert(kinds, town.wonder(t))
    for i, age in town.AGES do
        rows[i] = {
            name = age.name, brings = age.brings,
            state = if i == t.age then "Your age now" elseif i < t.age then "Open" elseif i == t.age + 1 then "Next age" else "Later",
            color = if i == t.age then "#FFE9A8" elseif i < t.age then "#C8C8D0" else "#8C8C98",
            fill = if i == t.age then "#FFE9A81C" elseif i < t.age then "#FFFFFF0C" else "#00000040",
            eco = {}, adm = {}, mil = {}, def = {},
        }
    end
    v.offers = {}
    for _, kind in kinds do
        local q = offer(t, kind)
        n += 1
        q.key = HOTKEYS[n]
        v.offers[n] = q
        table.insert(rows[B[kind].age or 1][COLUMNS[town.purpose(kind)]], q)
    end
    return rows
end

-- The slots under the town, by what is selected: { id, icon, tip, cost, dim, on }
local function actions(v)
    local t, out = v.t, {}
    local b = v.build
    if b then
        local def = B[b.kind]
        for _, kind in def.trains or town.LINES[def.line] or {} do
            local u = U[kind]
            if (u.age or 1) > t.age + 1 then
                continue
            end
            local shut = (u.age or 1) > t.age
            table.insert(out, { do_ = "train", arg = kind, icon = u.icon, tip = "Hire a " .. string.lower(u.name) .. "\n" .. town.cost_text(u.cost) .. (if shut then "\nOpens in the " .. town.AGES[u.age].name .. " age" elseif u.cost.iron then "\nIron comes from an iron mine, or players put it in a warehouse" .. (if u.cost.starstone then ". Players bring the starstone" else "") else "") .. (if u.cost.horses and not shut then "\nGive a wild horse wheat and lead it here. Two have foals" else ""), dim = shut or not b.done or not town.can_pay(t, u.cost) })
        end
        if b.kind == "center" then
            local a = town.next_age(t)
            if a then
                local list = {}
                for _, r in a.rows do
                    table.insert(list, (if r[2] then "+ " else "- ") .. r[1])
                end
                table.insert(out, { do_ = "age", icon = "t_up", tip = "Become a " .. a.name .. "\n" .. table.concat(list, "\n") .. "\nOpens: " .. a.opens, dim = not a.ready and not t.aging, on = t.aging ~= nil })
            end
        end
        local up = town.up_cost(t, b)
        if up and not b.grow then
            local tiers = def.tiers
            local two = def.staff and b.level == 2 -- a choice: a larger crew, or masters
            table.insert(out, { do_ = "up", icon = "t_up", tip = (if tiers then town.called(t, b.kind, math.max(b.level + 1, town.tier(t))) else "Upgrade to level " .. b.level + 1 .. (if two then ", a larger crew" else "")) .. ": " .. town.cost_text(up) .. (if b.kind == "wall" then " a metre" else "") .. "\n" .. town.up_brings(b) .. (if town.up_short(t, b) then "\n" .. town.up_short(t, b) else ""), dim = not b.done or town.up_short(t, b) ~= nil })
            if two then
                table.insert(out, { do_ = "up", arg = 2, icon = "t_smithy", tip = "Or level 3 with " .. string.lower((town.MASTERS[b.kind] or { name = "masters" }).name) .. ": " .. town.cost_text(up) .. "\n" .. town.up_brings(b, 2) .. (if town.up_short(t, b) then "\n" .. town.up_short(t, b) else ""), dim = not b.done or town.up_short(t, b) ~= nil })
            end
        end
        if def.tiers and town.tier(t) > 1 then
            table.insert(out, { do_ = "upall", icon = "t_wall", tip = "Better walls everywhere\nEvery wall, gate and tower as this age builds them, as far as the goods last", dim = b.level >= town.tier(t) })
        end
        if def.army or def.staff then
            local n = b.want or b.army
            local whom = if def.army then "soldiers" else "workers"
            table.insert(out, { do_ = "less", icon = "t_less", tip = "Fewer " .. whom .. " here\nNow " .. n .. " wanted", dim = n == 0 })
            table.insert(out, { do_ = "more", icon = "t_more", tip = "More " .. whom .. " here\nNow " .. n .. " wanted, room for " .. town.amount(b, def.grows), dim = n >= town.amount(b, def.grows) })
        end
        if def.staff then
            local res = def.makes
            table.insert(out, { do_ = "push", arg = res, icon = "t_push", tip = "Work harder on " .. town.good(res) .. ": " .. town.PUSH.food .. " food\nHalf as much again for " .. town.PUSH.seconds // 60 .. " minutes, from everyone who makes it. One good at a time", dim = t.stock.food < town.PUSH.food, on = town.pushed(t, res) })
        end
        if b.kind == "station" and b.done then
            for _, o in town.towns do -- a line to each other town, then what goes on the trains
                if o ~= t and #out < 5 and not o.loading then
                    local far, line = trains.metres(t, o), trains.linked(t, o)
                    table.insert(out, { do_ = "line", arg = o, icon = "t_rails", on = line ~= nil, dim = not far and not line, tip = "Line to the " .. string.lower(town.title(o)) .. "\n" .. (if line then line.long .. " m, a train goes back and forth" elseif not far then "It has no station yet" else "About " .. far .. " m of rails: " .. town.cost_text(trains.COST, far) .. "\nThe rails find their own way") })
                end
            end
            for _, res in trains.goods() do
                if #out < SLOTS - 1 then
                    local keep = trains.sends(t)[res]
                    table.insert(out, { do_ = "send", arg = res, icon = ({ food = "wheat", wood = "log", fish = "smoked_fish", iron = "ingot" })[res] or res, count = keep, on = keep ~= nil, tip = (if keep then "Sends " .. town.good(res) .. ", and keeps " .. keep else "Keeps all its " .. town.good(res)) .. "\nClick for another choice. A train takes " .. trains.LOAD .. " of all goods together" })
                end
            end
        end
        if def.store and b.done then
            table.insert(out, { do_ = "deposit", icon = "t_gift", tip = "Give the town what you carry\nLogs, stone, gold, food, meat, iron and starstone, treats from other towns" })
        end
        if b.len then
            table.insert(out, { do_ = "clear", icon = "t_wall", tip = "Tear down many at once\nPull a box over the walls and gates that should go" })
        end
        if b.kind ~= "center" then
            table.insert(out, { do_ = "raze", icon = "t_raze", tip = if b.prog == 0 then "Call it off (Delete)\nYou get the cost back" else "Tear it down (Delete)\nClick twice, or press Delete twice with a pause" })
        end
    elseif #v.units > 0 and #chosen(v, false) == 0 then
        table.insert(out, { do_ = "guard", icon = "t_follow", tip = "Guard me\nThey come with you when you leave the table" })
        table.insert(out, { do_ = "stop", icon = "t_stop", tip = "Stay here" })
    else
        if #v.units > 0 then
            local free = waiting(v)
            table.insert(out, { do_ = if free then "free" else "stop", icon = "t_stop", on = free, tip = if free then "Let them find work again" else "Stop and wait\nThey take no work until you say so" })
        end
    end
    return out
end

-- The panel's two lines, broken between words (a text on the screen has no line breaks of its own).
-- What would help the town most now.
local function next_step(t)
    local have, soldiers, busy, idle, posts = {}, 0, 0, 0, 0
    for _, b in t.builds do
        have[b.kind] = true
        posts += if b.done and b.want and b.ore ~= 0 then b.want else 0
    end
    for _, u in t.units do
        soldiers += if u.def.soldier then 1 else 0
        busy += if u.job.type ~= "idle" then 1 else 0
        idle += if u.job.type == "idle" and not u.def.soldier then 1 else 0
        posts -= if u.job.type == "staff" then 1 else 0
    end
    local a = town.next_age(t)
    local left = 0
    for _, b in t.builds do
        left += if b.kind == "wall" and not b.done then b.len else 0
    end
    if left > 0 then
        return left .. " m of wall are still to be built, where the blue and amber lines are: more idle villagers build faster"
    end
    if busy == 0 and #t.units > 0 and not have.house and not have.camp then
        return "Pull a box over your villagers, then right click a tree, a bush or a rock"
    elseif a and a.ready and not t.aging then
        return "Everything is ready: press the button on the left to become a " .. a.name
    elseif idle >= 3 and posts <= 0 then
        return idle .. " villagers have no work: build or upgrade a workplace, or press the dot and right click a tree"
    elseif posts > 0 and idle == 0 and town.heads(t, "villager") < town.homes(t) then
        return "Work for " .. posts .. (if posts == 1 then " more villager" else " more villagers") .. ": hire them at the town center"
    elseif town.heads(t, "villager") >= town.homes(t) and town.homes(t) < 80 then
        return "No room for more people: build or upgrade houses. Close to workplaces they make them faster"
    end
    for _, res in town.KINDS do
        if town.room(t, res) < 1 then
            return "The warehouses are full of " .. town.good(res) .. ": use it, or build another one"
        end
    end
    if #t.units < 6 and t.stock.food >= 50 then
        return "Click the town center to hire more villagers"
    elseif not have.farm then
        return "Build a farm for food. Villagers go and work there by themselves, and you can lend a hand"
    elseif not have.camp then
        return "A woodcutter camp brings in wood by itself"
    elseif not have.market and t.stock.wood >= 80 then
        return "At a market you get food and materials for yourself out of the town's goods"
    elseif t.age >= 2 and not have.sawmill then
        return "A sawmill makes planks of wood: for upgrades and the next age"
    elseif t.age >= 2 and not have.mill then
        return "A mill grinds food into flour: the next age needs it"
    elseif t.age >= 2 and not have.quarry then
        return "A quarry brings in stone by itself: you need it for walls, upgrades and the next age"
    elseif t.age >= 3 and not have.bakery then
        return "A bakery makes bread of flour: better soldiers and the City age need it"
    elseif t.age >= 3 and not have.ironmine then
        return "An iron mine digs iron: for the City age, for soldiers in armour, and for players at the market"
    elseif t.age >= 4 and not have.smithy then
        return "A smithy makes tools: for level 3 of every building"
    elseif t.age >= 2 and not have.barracks and not have.range then
        return "The dead come at night: build an archery range"
    elseif t.age >= 3 and town.special(t) and not have[town.special(t)] then
        local def = B[town.special(t)]
        return "Only this land has a " .. string.lower(def.name) .. ". With " .. string.lower(town.TREATS[def.makes].name) .. ", " .. town.TREATS[def.makes].does
    elseif t.age >= 2 and soldiers == 0 then
        return "No soldiers yet: militia need food and wood, slingers food and stone"
    elseif t.age >= 2 and not t.light then
        return "Close a ring of walls, with gates in it: their lamps keep the dead off all that is inside"
    elseif t.light and #town.exposed(t) > 0 then
        local out = #town.exposed(t)
        return out .. (if out == 1 then " building stands" else " buildings stand") .. " outside the lit walls, where the dead can get at " .. (if out == 1 then "it" else "them")
    elseif a then
        return "On the left: what your town needs to become a " .. a.name
    end
    return "Pull a box over people to choose them. Right click: send them"
end

local function info(v)
    local t = v.t
    if v.place == "clear" or v.sweep then
        return "Tear down walls", v.sweep and v.swept or "Press and pull a box over the walls and gates that should go. Right click: done"
    elseif v.place == "wall" or v.place == "road" then
        return town.called(t, v.place), v.why or (if v.corner and v.lifts then "Let go to take this road away" elseif v.corner and v.long == 0 then "Click where the next piece ends. Right click: done" elseif v.corner then v.long .. " m: " .. town.cost_text(town.price(t, v.place), v.long) .. ". " .. (if v.gaps then v.gaps else "Click where it ends. Right click: done") else "Press where it starts and pull to where it ends" .. (if v.place == "road" then ". With Shift: takes a road away" else ". With Shift: pull a box over walls to tear them down"))
    elseif v.place then
        return B[v.place].name, v.why or v.good or "Click where it goes. Shift: more than one. Right click: cancel"
    end
    local b = v.build
    if b then
        local def = B[b.kind]
        local line
        if not b.done or b.grow then
            line = if b.grow then "Builders are at work on level " .. b.level + 1 .. ": " .. math.floor(b.grow * 100) .. "%" elseif b.prog == 0 then "Waiting for a builder" else "Being built: " .. math.floor(b.prog * 100) .. "%"
        elseif b.queue[1] then
            line = "Training: " .. string.lower(U[b.queue[1]].name) .. ", " .. math.ceil(b.left) .. " s" .. (if #b.queue > 1 then " (" .. #b.queue - 1 .. " more waiting)" else "")
        elseif def.army then
            local _, want = town.army(t, def.line)
            local have = town.heads(t, def.line)
            local best, known = town.best(t, def.line)
            line = have .. " of " .. want .. " soldiers. "
            if have < want then
                line ..= if best then "The next one comes soon" else "The next one waits for " .. town.short(t, town.LINES[def.line][1])
            elseif best ~= known then
                line ..= "To make " .. U[known].plural .. " of them: " .. town.short(t, known)
            else
                line ..= "Who falls is replaced"
            end
        elseif def.trains then
            line = "Right click the ground: where new people go"
        elseif def.staff then
            line = #town.staff(t, b) .. " of " .. b.want .. " " .. def.who .. ". " .. (if town.room(t, def.makes) < 1 then "They rest: the warehouses are full" elseif b.kind == "sawmill" and town.starved(t, b.kind) then "They leave the last " .. town.leaves(t, b.kind, "wood") .. " wood for your buildings" elseif town.starved(t, b.kind) then "They wait for more " .. town.good(town.starved(t, b.kind)) elseif t.slow and game.time() < t.slow.till then t.slow.why .. ", slow for another " .. math.ceil(t.slow.till - game.time()) .. " s" elseif town.pushed(t, def.makes) then "Working hard: " .. math.ceil(t.push.till - game.time()) .. " s" elseif b.want == 0 then "Closed" elseif #town.staff(t, b) < b.want then "Hire more: they come by themselves" else "All at work") .. (if (t.fair or 0) > 0 then ". Marble: " .. math.round(t.fair * 100) .. "% faster" else "")
            local near = town.nearby(t, b.x, b.z, def.size)
            line ..= if near > 0 then ". Houses close by: " .. math.floor(near * 100 + 0.5) .. "% faster" else ". A house close by would make it faster"
            if b.rich or b.way == 2 then
                line ..= (if b.way == 2 then ". " .. (town.MASTERS[b.kind] or { name = "Masters" }).name .. " work here" else "") .. (if b.rich then ". " .. town.RICH.names[b.kind] .. ": " .. math.floor((town.RICH.faster - 1) * 100 + 0.5) .. "% faster" else "")
            end
            if b.ore then
                line = b.ore .. " gold left in the rocks. " .. line
            end
        elseif b.kind == "station" then
            line = trains.news(t) or "No line yet. Choose the town it goes to: the other one needs a station too"
        elseif b.kind == "house" then
            local _, bad, good = town.mood(t, b)
            local want = b.level < 3 and town.wants(t, b)
            line = "Home for " .. town.amount(b, "homes") .. " people. " .. (if want then want .. " to grow. " elseif b.level < 3 then "Has what it needs to grow. " else "")
                .. (if bad then "Dust from the " .. string.lower(B[bad].name) .. ": helps workplaces less" elseif good then "Likes the market close by: helps workplaces more" else "")
        else
            line = def.about
        end
        local up, short = town.up_state(t, b)
        return town.called(t, b.kind, b.level) .. (if def.grows then ", level " .. b.level else "") .. "   " .. math.ceil(b.hp) .. " / " .. b.max, line, if line == def.about then nil else def.about,
            if up == "ready" then (if b.kind == "center" then "The next age can begin" else "Can be upgraded now: press the green arrow below") else nil, if up == "short" then "To upgrade it: " .. string.lower(string.sub(short, 1, 1)) .. string.sub(short, 2) else nil
    elseif #v.units == 1 then
        local u = v.units[1]
        return u.def.name .. "   " .. math.ceil(health.get(u.id)) .. " / " .. u.def.hp, "Is " .. doing(u) .. (if u.carry and u.carry.n > 0 then ", carries " .. u.carry.n .. " " .. town.good(u.carry.res) else "")
    elseif #v.units > 1 then
        local n, defend = {}, 0
        for _, u in v.units do
            n[u.kind] = (n[u.kind] or 0) + 1
            defend += if town.defends(t, u) then 1 else 0
        end
        local parts = {}
        for _, kind in { "villager", "militia", "warrior", "knight", "slinger", "archer", "crossbow", "horseman", "lancer" } do
            if n[kind] then
                table.insert(parts, n[kind] .. " " .. (if n[kind] == 1 then string.lower(U[kind].name) else U[kind].plural))
            end
        end
        return table.concat(parts, ", "), (if defend > 0 then defend .. " defend the town. " else "") .. "Right click: send them there, to work, to build or to fight"
    end
    local at = v.ptr
    local b = at and at.point and not at.on_screen and not v.menu and town.building_at(at.point.x + at.dir.x * 0.3, at.point.z + at.dir.z * 0.3)
    if b and b.t == t then -- the mouse is over it (looked at only when the panel is drawn anyway, four times a second)
        return town.called(t, b.kind, b.level) .. (if B[b.kind].grows then ", level " .. b.level else ""), B[b.kind].about .. ". Click for more"
    end
    return town.title(t) .. ", a " .. town.AGES[t.age].name, next_step(t)
end

-- How high the panels of town.glass are, on a screen 1080 high.
local PLATE = { top = 68, goods = 56, treats = 32, foot = 52, groups = 42, menu = 800, raid = 76, age = 54, row = 29, button = 58, buttons = 134, card = 330 }

function O.show(v)
    local p, t = v.p, v.t
    v.stale, v.shown = nil, game.time()
    local treats = {}
    local income, crew, posts = town.income(t), {}, {}
    for _, b in t.builds do
        local res = B[b.kind].makes
        if res and b.done and b.ore ~= 0 then
            posts[res] = (posts[res] or 0) + b.want
        end
    end
    for _, u in t.units do
        local res = if u.job.type == "staff" then B[u.job.b.kind].makes elseif u.job.type == "gather" then u.job.res else nil
        if res then
            crew[res] = (crew[res] or 0) + 1
        end
    end
    local made = t.age >= 2
    for _, k in town.KINDS do
        made = made or (table.find(town.MADE, k) ~= nil and t.stock[k] >= 1)
    end
    for _, k in town.KINDS do
        if town.TREATS[k] or k == "iron" or table.find(town.BROUGHT, k) then
            if t.stock[k] >= 1 then
                table.insert(treats, (if town.TREATS[k] then town.TREATS[k].name else string.upper(string.sub(k, 1, 1)) .. string.sub(k, 2)) .. " " .. math.floor(t.stock[k]) .. (if k == "iron" and (income[k] or 0) > 0 then " (+" .. income[k] .. "/min)" else ""))
            end
            continue
        end
        local late = table.find(town.MADE, k)
        game.ui_set(p, if late then "tm_" .. k else "t_" .. k, if not late then math.floor(t.stock[k]) .. " / " .. town.cap(t) elseif made then tostring(math.floor(t.stock[k])) else nil)
        game.ui_set(p, "tc_" .. k, if town.room(t, k) < 1 then AMBER else "#FFFFFF")
        local n, of = crew[k] or 0, posts[k] or 0
        game.ui_set(p, "tr_" .. k, if n < of then "+" .. (income[k] or 0) .. "/min, needs " .. of - n .. " more" elseif n > 0 or (income[k] or 0) > 0 then "+" .. (income[k] or 0) .. "/min" else nil)
        game.ui_set(p, "tq_" .. k, if n < of then AMBER elseif n > 0 then "#A8E898" else "#9A9AA4")
    end
    game.ui_set(p, "t_made", made or nil)
    game.ui_set(p, "t_treats", if #treats > 0 then table.concat(treats, "    ") else nil)
    local idle, soldiers = 0, 0
    for _, u in t.units do
        if u.def.soldier then
            soldiers += 1
        elseif u.job.type == "idle" then
            idle += 1
        end
    end
    local homes = town.homes(t)
    game.ui_set(p, "t_pop", #t.units - soldiers .. " / " .. homes)
    game.ui_set(p, "t_idle", if idle > 0 then "Choose " .. idle .. " idle (dot)" else nil)
    game.ui_set(p, "t_popq", if #t.units - soldiers >= homes then "homes full" else "room for " .. homes - #t.units + soldiers)
    local a = town.next_age(t)
    game.ui_set(p, "t_age", if t.aging then town.AGES[t.age + 1].name .. " age in " .. math.ceil(t.aging) .. " s" elseif a then "Next age: " .. a.name else nil)
    for i = 1, 8 do
        local r = a and not t.aging and a.rows[i]
        game.ui_set(p, "t_g" .. i, if r then r[1] else nil)
        game.ui_set(p, "t_gc" .. i, if r then (if r[2] then GREEN else "#E8E8EC") else nil)
    end
    game.ui_set(p, "t_agego", a ~= nil and a.ready and not t.aging or nil)
    game.ui_set(p, "t_night", host.clock())
    local card = t.event
    game.ui_set(p, "t_ev", if card then card.title else nil)
    game.ui_set(p, "t_evtext", if card then card.text .. "." else nil)
    game.ui_set(p, "t_evt5", if card then math.max(0, math.ceil(card.till - game.time())) .. " s to decide" else nil)
    game.ui_set(p, "t_evy", if card then card.yes else nil)
    game.ui_set(p, "t_evn", if card then card.no else nil)
    game.ui_set(p, "t_evc", if card and town.lacks(t, card.cost) then "#9A9AA4" else "#FFFFFF")
    local groups = {}
    for i = 1, 9 do
        local n = 0
        for _, u in t.groups and t.groups[i] or {} do
            n += if t.by_id[u.id] then 1 else 0
        end
        if n > 0 then
            table.insert(groups, i .. ": " .. n)
        end
    end
    game.ui_set(p, "t_groups", if #groups > 0 then "Groups  " .. table.concat(groups, "   ") else nil)
    local title, line, about, yes, short = info(v)
    game.ui_set(p, "t_title", title)
    game.ui_set(p, "t_line", line)
    game.ui_set(p, "t_about", about)
    game.ui_set(p, "t_upyes", yes)
    game.ui_set(p, "t_upno", short)
    v.acts = actions(v)
    for i = 1, SLOTS do
        local a = v.acts[i]
        -- (a tip only while the pointer is on the slot: the engine keeps showing the last one, Cubiq-Engine issue 334)
        game.ui_set(p, "ta" .. i, if a then { icon = "i_" .. a.icon, tip = if v.over == "ta" .. i or not v.mouse then a.tip else nil, dim = a.dim or nil, on = a.on or nil, count = a.count } else nil)
        game.ui_set(p, "tk" .. i, if a then HOTKEYS[i] else nil)
    end
    game.ui_set(p, "t_menu", v.menu or nil)
    if v.menu then
        local rows, same = menu_rows(v)
        local shown = {}
        for i, row in if same and v.rows_on then {} else rows do -- (only what the screen draws)
            shown[i] = table.clone(row)
            for _, column in COLUMNS do
                shown[i][column] = {}
                for k, q in row[column] do
                    shown[i][column][k] = { name = q.name, icon = q.icon, key = q.key, mark = q.mark, dim = q.dim, fill = q.fill, line = q.line, color = q.color }
                end
            end
        end
        if not (same and v.rows_on) then
            game.ui_set(p, "t_rows", shown)
            v.rows_on = true
        end
        -- what the pointer is on, in words, at the foot of the menu
        local column, row, i = string.match(v.over or "", "^(%a+)%.(%d+)%.(%d+)$")
        local q = column and rows[tonumber(row)] and rows[tonumber(row)][column]
        q = q and q[tonumber(i)]
        game.ui_set(p, "tm_name", if q then q.name else "Point at a building to see what it is for")
        game.ui_set(p, "tm_cost", if q then q.cost else nil)
        game.ui_set(p, "tm_about", if q then q.about else "Each row is an age, each column what the buildings are for. Bright green: you can build it now")
        game.ui_set(p, "tm_why", if q then q.why else nil)
        game.ui_set(p, "tm_news", if t.raid then "Raiders are coming" elseif card then card.title .. ": " .. math.max(0, math.ceil(card.till - game.time())) .. " s to decide" else nil)
    else
        game.ui_set(p, "t_rows", nil)
        v.rows, v.rows_on = nil, nil
    end
    -- where the panels are, for the marks over the land
    local two, lower = made or idle > 0, #v.acts > 12
    local top = PLATE.top + (if two then PLATE.goods else 0) + (if #treats > 0 then PLATE.treats else 0)
    local at = 14 + top + 8
    v.plates = { { "middle", 1400, 14, top } }
    if v.menu then
        table.insert(v.plates, { "middle", 1700, at, PLATE.menu })
    else
        local slots = math.min(#v.acts, 12)
        local wide = 1376 - 206 - (if slots > 0 then slots * 74 + 12 else 0) -- what is left for the words
        local function lines(text, size)
            return if text then math.ceil(#text * size * 0.48 / wide) * size * 1.32 else 0
        end
        local words = lines(title, 25) + lines(line, 20) + lines(about, 17) + lines(yes or short, 18) + 14
        local low = math.ceil(math.max(words, if lower then 148 else 74)) + PLATE.foot
        game.ui_set(p, "t_low", low)
        table.insert(v.plates, { "middle", 1400, -14, low })
        if #groups > 0 then
            table.insert(v.plates, { "left", 420, -14 - low - 6, PLATE.groups })
        end
        if t.raid then
            table.insert(v.plates, { "middle", 1000, at, PLATE.raid })
            at += PLATE.raid + 8
        end
        if a or t.aging then
            table.insert(v.plates, { "left", 340, at, PLATE.age + (if t.aging then 0 else #a.rows * PLATE.row + (if a.ready then PLATE.button else 0)) })
        end
        table.insert(v.plates, { "right", 200, at, PLATE.buttons })
        if card then
            table.insert(v.plates, { "right", 340, at + PLATE.buttons + 8, PLATE.card })
        end
    end
    if v.help then
        table.insert(v.plates, { "middle", 1000, 180, 720 })
    end
    v.covers = panels(v)
    uncover(v)
end

---------------------------------------------------------------- going up and coming down

local function help(v, on)
    v.help = on
    game.ui_set(v.p, "t_help", on or nil)
end

function O.open(p, t)
    if views[p] or not t or t.loading or not t.builds[1].done or O.stuck() then
        return false
    end
    local e = game.entity(p)
    local m = town.middle_of(t.builds[1])
    local aim, eye = game.aim(p)
    local yaw = if aim and math.abs(aim.x) + math.abs(aim.z) > 0.05 then math.round(math.deg(math.atan2(aim.z, aim.x)) / 45) * 45 else 0
    local v = {
        p = p, t = t, from = { x = e.pos.x, y = e.pos.y, z = e.pos.z }, since = game.time(), units = {}, marks = {}, ghost = {}, lines = {}, plans = {}, foes = {}, tags = {}, arrow = {},
        home = m, up = 4, yaw = yaw, level = m.y, want = m.y, eye = if eye then eye.y - e.pos.y else 1.62, tv = TAN * 9 / 16, pitch = PITCH, vx = 0, vz = 0,
        covers = {}, keys = {}, down = {}, heard = {}, presses = {}, did = {}, wait = 0.55, long = 1,
    }
    v.f, v.r, v.u = basis(yaw, PITCH)
    v.reach = 80
    for _, b in t.builds do
        v.reach = math.max(v.reach, kit.dist(town.middle_of(b), m) + 50)
    end
    views[p] = v
    combat.buff(p, "above", 1e6, { hidden = true, immune = true })
    combat.soften(p, 1e6) -- coming down with the wheel is no fall
    game.set_prop(p, "above", true)
    game.set_keys(KEYS, p)
    -- (world_clicks: else the buttons of the panel keep the keys that are held down from us)
    game.set_pointer({ free = true, events = true, world_clicks = true }, p)
    game.block_cursor(p, nil)
    require("aim").off(p)
    game.hold(p, nil)
    v.pos = eye_over(v, m)
    v.rig = game.spawn({ kind = "town_eye", pos = { x = v.pos.x, y = v.pos.y - v.eye, z = v.pos.z }, model = RIG, size = { x = 0.1, y = 0.1, z = 0.1 } })
    game.set_body(v.rig, { fixed = true, gravity = 0, mass = 1 })
    game.sit(p, v.rig, { at = { 0, 0, 0 }, eye = v.eye, drive = false })
    jump(v, m)
    game.ui(p, "town")
    help(v, not saves.data(p, "town_keys"))
    saves.set_data(p, "town_keys", 1)
    sound.to(p, "ui_click", 0.1)
    O.show(v)
    return true
end

-- The view is gone, and what was drawn for it.
function O.forget(p)
    local v = views[p]
    if v then
        wipe(v.marks)
        wipe(v.ghost)
        wipe(v.lines)
        wipe(v.plans)
        wipe(v.arrow)
        if v.lamp then
            game.unmark(v.lamp)
        end
        for _, tag in v.tags do
            wipe(tag.ids)
        end
        for _, ring in v.foes do
            wipe({ ring })
        end
        if game.entity(p) and game.seat(p) then
            game.stand(p)
        end
        if game.entity(v.rig) then
            game.remove(v.rig)
        end
        views[p] = nil
    end
end

function O.close(p)
    local v = views[p]
    if not v then
        return
    end
    O.forget(p)
    if game.entity(p) then
        combat.of(p).soft = 0
        combat.soften(p, 2)
        game.move(p, { x = v.from.x, y = v.from.y + 0.05, z = v.from.z })
        game.set_prop(p, "above", nil)
        combat.unbuff(p, "above")
        game.set_camera(nil, p)
        game.set_pointer(nil, p)
    end
end

-- What is looked at again four times a second, in three parts. Each tick does one part for one
-- view at most, so that several players over a big town cost no more at a time than one.
local PARTS = {
    function(v)
        -- who comes to fight, easy to see in the dark: a ring each, for as long as they are near
        local me, n, near = game.entity(v.p), 0, {}
        for kind in combat.FOES do
            for _, id in if kind == "dummy" then {} else game.entities(kind) do
                local e = game.entity(id)
                if e and me and n < 40 and kit.dist(e.pos, me.pos) < 90 and e.pos.y > (walk.height(math.floor(e.pos.x), math.floor(e.pos.z)) or 0) - 2 then
                    n += 1
                    near[id] = true
                    if not v.foes[id] then
                        local one = {}
                        draw(one, game.ring, id, 0.9, { color = "#FF4A3A", size = 5, seconds = 0, player = v.p })
                        v.foes[id] = one[1]
                    end
                end
            end
        end
        for id, ring in v.foes do
            if not near[id] then
                wipe({ ring })
                v.foes[id] = nil
            end
        end
    end,
    function(v)
        if not v.at or (v.grab and not v.grab.pivot) then
            land_level(v)
        end
        draw_tags(v)
        draw_raid(v)
    end,
    function(v)
        -- a soft light over the town at night: whoever looks down has to see
        local hour = game.time_of_day() or 12
        local dark = hour >= 19 or hour < 5.5
        if dark and not v.lamp then
            local _, id = pcall(game.light, { x = v.home.x, y = v.home.y + 26, z = v.home.z }, 70, { color = "#C8D4FF", strength = 1.1, seconds = 0, player = v.p })
            v.lamp = tonumber(id)
        elseif v.lamp and not dark then
            game.unmark(v.lamp)
            v.lamp = nil
        end
        -- who was lost is not selected any more
        local left = {}
        for _, u in v.units do
            if v.t.by_id[u.id] then
                table.insert(left, u)
            end
        end
        if #left ~= #v.units or (v.build and v.build.gone) then
            choose(v, left, if v.build and v.build.gone then nil else v.build)
        else
            local look = {}
            for _, u in v.units do
                table.insert(look, well(u))
            end
            if table.concat(look) ~= v.health then
                mark(v)
            end
            O.show(v)
        end
    end,
}
local EACH, LATE = 0.25, 1.5 -- seconds from one look to the next; after this it is done on a full tick, too

local function look_again(now)
    local first
    for _, v in views do
        v.part, v.due = v.part or 1, v.due or now
        if now >= v.due and (not first or v.due < first.due) then
            first = v
        end
    end
    if not first or (game.time_left() < SPARE and now < first.due + LATE) then
        return
    end
    local v = first
    local part = v.part
    v.part = part % #PARTS + 1
    v.due = now + EACH / #PARTS
    PARTS[part](v)
end

---------------------------------------------------------------- pointing

-- How far a point is from a ray, and how far along.
local function off(eye, aim, q)
    local dx, dy, dz = q.x - eye.x, q.y - eye.y, q.z - eye.z
    local along = dx * aim.x + dy * aim.y + dz * aim.z
    if along < 1 then
        return math.huge, along
    end
    return math.sqrt(math.max(0, dx * dx + dy * dy + dz * dz - along * along)), along
end

-- What is under the pointer: { unit, foe, build, node, pos }
local function point(v, aim, eye)
    local out = {}
    local hit = game.raycast(eye, aim, 220)
    local far = if hit then hit.distance else 220
    local best = math.huge
    for _, u in v.t.units do
        local e = game.entity(u.id)
        if e then
            local d, along = off(eye, aim, { x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z })
            if d < math.max(0.9, along * 0.028) and along < far + 4 and d < best then
                best, out.unit = d, u
            end
        end
    end
    for kind in combat.FOES do
        for _, id in game.entities(kind) do
            local e = game.entity(id)
            if e then
                local d, along = off(eye, aim, { x = e.pos.x, y = e.pos.y + 0.8, z = e.pos.z })
                if d < math.max(1, along * 0.03) and along < far + 4 and d < best then
                    best, out.foe, out.unit = d, id, nil
                end
            end
        end
    end
    if not hit then
        return out
    end
    local q = hit.point
    out.pos = { x = q.x, y = q.y, z = q.z }
    local ix, iz = q.x + aim.x * 0.3, q.z + aim.z * 0.3
    out.build = town.building_at(ix, iz) or town.building_at(q.x, q.z)
    if not out.build then
        for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
            local b = town.building_at(q.x + s[1], q.z + s[2])
            if b and q.y > b.y + 2 then -- the edge of a roof
                out.build = b
            end
        end
    end
    if not out.build then
        out.node = nodes.at(q.x, q.y - 0.4, q.z)
        if not out.node and (string.find(hit.material, "lea") or string.find(hit.material, "bark") or string.find(hit.material, "wood")) then
            out.node = nodes.tree(ix, q.y, iz)
            if out.node then
                out.pos = { x = out.node.x, y = out.node.y, z = out.node.z }
            end
        end
        if not out.node then
            out.pos.y = nodes.ground(q.x, q.z) or q.y
        end
    end
    return out
end

local function ping(v, pos, color)
    game.ring({ x = pos.x, y = pos.y + 0.25, z = pos.z }, 1.8, { color = color, size = 7, to_radius = 0.3, seconds = 0.5, player = v.p })
end

-- The ground the pointer is over, through trees and roofs (for putting things down).
local function spot(at)
    local q = at.point
    if not q or at.dir.y > -0.1 then
        return nil
    end
    local over = town.building_at(q.x, q.z)
    if over and over.kind == "wall" then
        return { x = q.x, y = over.y, z = q.z } -- a gate goes in it
    end
    local y = q.y
    for _ = 1, 3 do
        local k = (y - at.from.y) / at.dir.y
        q = { x = at.from.x + at.dir.x * k, y = y, z = at.from.z + at.dir.z * k }
        y = nodes.ground(q.x, q.z) or y
    end
    return { x = q.x, y = y, z = q.z }
end

-- The edges of a block of air, green or red.
local function frame(v, q, color)
    local x0, z0, x1, z1, y, top = q[1], q[2], q[3], q[4], q[5] + 0.1, q[5] + q[6]
    local c = { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } }
    for i = 1, 4 do
        local a, b = c[i], c[i % 4 + 1]
        draw(v.ghost, game.beam, { x = a[1], y = y, z = a[2] }, { x = b[1], y = y, z = b[2] }, { color = color, size = 5, seconds = 0, player = v.p })
        draw(v.ghost, game.beam, { x = a[1], y = top, z = a[2] }, { x = b[1], y = top, z = b[2] }, { color = color .. "A0", size = 2, seconds = 0, player = v.p })
        draw(v.ghost, game.beam, { x = a[1], y = y, z = a[2] }, { x = a[1], y = top, z = a[2] }, { color = color .. "A0", size = 2, seconds = 0, player = v.p })
    end
end

-- What would stand under the pointer, and whether it may.
local function preview(v)
    local at = v.ptr
    if v.sweep and at then -- the walls in the box that is pulled over the land
        local now, pos = game.time(), spot(at)
        if not pos or now < (v.drawn or 0) + 0.06 then
            return
        end
        v.drawn = now
        wipe(v.ghost)
        local a = v.sweep
        local function line(x0, z0, x1, z1)
            draw(v.ghost, game.beam, { x = x0, y = a.y + 0.4, z = z0 }, { x = x1, y = a.y + 0.4, z = z1 }, { color = "#FF5A4AA0", size = 3, seconds = 0, player = v.p })
        end
        line(a.x, a.z, pos.x, a.z)
        line(pos.x, a.z, pos.x, pos.z)
        line(pos.x, pos.z, a.x, pos.z)
        line(a.x, pos.z, a.x, a.z)
        local list, metres, gates = town.walls_in(v.t, a, pos)
        for i, q in list do
            if i > 60 then
                break
            end
            local b, one, last = q[1], q[2][1], q[2][#q[2]]
            local up = if b.kind == "gate" then 5.6 else 3.6
            local x, z = if b.turn == 0 then 0 else 0.5, if b.turn == 0 then 0.5 else 0
            draw(v.ghost, game.beam, { x = one[1] + x, y = one[3] + up, z = one[2] + z }, { x = last[1] + (if b.turn == 0 then 1 else 0.5), y = last[3] + up, z = last[2] + (if b.turn == 0 then 0.5 else 1) }, { color = RED, size = 12, seconds = 0, player = v.p })
        end
        local gone = (if metres > 0 then metres .. " m of wall" else "") .. (if metres > 0 and gates > 0 then " and " else "") .. (if gates > 0 then gates .. (if gates == 1 then " gate" else " gates") else "")
        local says = if gone == "" then "No walls in this box yet: pull it over them" else "Let go to tear down " .. gone .. " (red). Right click: leave them"
        if says ~= v.swept then
            v.swept = says
            O.show(v)
        end
        return
    end
    if not v.place or v.place == "clear" or not at or at.on_screen then
        if #v.ghost > 0 then
            wipe(v.ghost)
            v.cell = nil
        end
        return
    end
    local now = game.time()
    if now < (v.drawn or 0) + 0.06 then
        return
    end
    local pos = spot(at)
    if not pos then
        return
    end
    local cell = v.place .. (if at.shift then "off" else "") .. math.floor(pos.x * 2) .. "," .. math.floor(pos.z * 2)
    if cell == v.cell and now < v.drawn + 0.5 then
        return
    end
    v.cell, v.drawn = cell, now
    wipe(v.ghost)
    local why, good
    if v.place == "wall" or v.place == "road" then
        local runs, missed, left
        runs, v.long, why, missed, left = (if v.place == "road" then town.road_outline else town.wall_outline)(v.t, v.corner or pos, pos)
        if left ~= v.gaps then
            v.gaps, v.cell = left, nil
        end
        if v.corner and kit.dist(v.corner, pos) < 1.5 then
            why = nil -- where the last piece ended
        end
        v.lifts = v.place == "road" and at.shift
        why = if v.lifts then nil else why
        local color = if why or v.lifts then RED else GREEN
        local function line(c, size, q, y) -- along the middle of a run
            local long = q[3] - q[1] >= q[4] - q[2]
            local mx, mz = (q[1] + q[3]) / 2, (q[2] + q[4]) / 2
            draw(v.ghost, game.beam, { x = if long then q[1] else mx, y = y, z = if long then mz else q[2] }, { x = if long then q[3] else mx, y = y, z = if long then mz else q[4] }, { color = c, size = size, seconds = 0, player = v.p })
        end
        for i, q in runs do -- all of it: on a slope that is many short runs
            if #runs <= 6 then
                frame(v, q, color)
            elseif i <= 60 then
                line(color .. "90", 14, q, q[5] + 0.15)
                line(color, 4, q, q[5] + q[6])
            end
        end
        for i, c in missed or {} do -- where nothing can stand: a red cross on the ground
            if i <= 30 then
                local y = (nodes.ground(c[1] + 0.5, c[2] + 0.5) or pos.y) + 0.2
                y = math.max(y, if type(c[3]) == "table" then c[3].y + 0.3 else 0.3)
                for _, d in { 0, 1 } do
                    draw(v.ghost, game.beam, { x = c[1], y = y, z = c[2] + d }, { x = c[1] + 1, y = y, z = c[2] + 1 - d }, { color = RED, size = 4, seconds = 0, player = v.p })
                end
            end
        end
    else
        local q, bad, rocks
        q, why, bad, rocks = town.outline(v.t, v.place, pos)
        frame(v, q, if why then RED else GREEN)
        if bad then -- what is in the way
            local x, z, y = (bad[1] + bad[3]) / 2, (bad[2] + bad[4]) / 2, bad[5]
            draw(v.ghost, game.ring, { x = x, y = y + 0.3, z = z }, 1.1, { color = RED, size = 7, seconds = 0, player = v.p })
            draw(v.ghost, game.beam, { x = x, y = y, z = z }, { x = x, y = y + 5, z = z }, { color = RED, size = 5, seconds = 0, player = v.p })
        end
        if v.place ~= "gate" then
            good = O.links(v, v.ghost, v.place, q[1], q[2])
            local mood, bad_one = 1, nil
            if v.place == "house" then
                mood, bad_one = town.mood(v.t, { kind = "house", x = q[1], z = q[2] })
            end
            good = if v.place == "well" then (if good == 0 then "No house within 14 m of here" else "Water for " .. good .. (if good == 1 then " house" else " houses"))
                elseif bad_one then "Dust and noise from the " .. string.lower(B[bad_one].name) .. ": a house here helps only half as much"
                elseif mood > 1 then "Close to the market: a house here helps workplaces half as much again"
                elseif good == 0 then (if B[v.place].staff then "A house close by would make it faster" elseif v.place == "house" then "Close to workplaces it makes them faster" else nil)
                elseif v.place == "house" then "Makes " .. good .. (if good == 1 then " workplace" else " workplaces") .. " faster by " .. town.NEARBY.each * 100 .. "%"
                else "Houses close by: " .. math.floor(good * 100 + 0.5) .. "% faster"
            if town.RICH.names[v.place] then -- where the ground gives more
                for _, s in town.rich_spots(v.place, pos.x, pos.z, 60) do
                    local y = nodes.ground(s.x, s.z)
                    if y then
                        draw(v.ghost, game.ring, { x = s.x, y = y + 0.3, z = s.z }, town.RICH.radius, { color = "#FFD95E", size = 7, seconds = 0, player = v.p })
                    end
                end
                if town.is_rich(v.place, q[1], q[2]) then
                    good = town.RICH.names[v.place] .. ": " .. math.floor((town.RICH.faster - 1) * 100 + 0.5) .. "% faster here. " .. (good or "")
                end
            end
            if rocks and #rocks > 0 and not B[v.place].on then
                good = "Clears the " .. (if rocks[1].res == "food" then "berry bushes" else "rocks") .. " here. " .. (good or "")
            end
        end
        if B[v.place].on then -- where such rocks are
            for i, node in town.rocks_near(v.t, B[v.place].on) do
                draw(v.ghost, game.ring, { x = node.x, y = node.y + 0.3, z = node.z }, 3.5, { color = town.TINT.gold, size = 7, seconds = 0, player = v.p })
                if i == 1 then
                    draw(v.ghost, game.beam, { x = v.home.x, y = v.home.y + 1, z = v.home.z }, { x = node.x, y = node.y + 1, z = node.z }, { color = "#FFD95E80", size = 4, seconds = 0, player = v.p })
                end
            end
        end
    end
    if why ~= v.why or good ~= v.good or v.corner then
        v.why, v.good = why, good
        O.show(v)
    end
end

-- The box pulled with the left button: four lines, hung in the
-- air far behind the town so that they lie flat on the screen.
local function draw_box(v)
    wipe(v.lines)
    local at, a = v.ptr, v.press
    if not v.box or not at or not a then
        return
    end
    local far = 60
    local function corner(x, y)
        local r, u = (x * 2 - 1) * TAN * far, (1 - y * 2) * v.tv * far
        return { x = at.from.x + v.f.x * far + v.r.x * r + v.u.x * u, y = at.from.y + v.f.y * far + v.u.y * u, z = at.from.z + v.f.z * far + v.r.z * r + v.u.z * u }
    end
    local x0, x1, y0, y1 = math.min(a.x, at.x), math.max(a.x, at.x), math.min(a.y, at.y), math.max(a.y, at.y)
    local function line(ax, ay, bx, by, color, size)
        draw(v.lines, game.beam, corner(ax, ay), corner(bx, by), { color = color, size = size, seconds = 0, player = v.p })
    end
    line(x0, y0, x1, y0, "#D8FFC8", 2)
    line(x0, y1, x1, y1, "#D8FFC8", 2)
    line(x0, y0, x0, y1, "#D8FFC8", 2)
    line(x1, y0, x1, y1, "#D8FFC8", 2)
end

---------------------------------------------------------------- clicks

local function put(v, at)
    local t, kind, pos = v.t, v.place, spot(at)
    if not pos then
        return
    end
    local who = chosen(v, false)
    if kind == "wall" or kind == "road" then
        if not v.corner then
            v.corner, v.cell = pos, nil
            return
        end
        local b, why
        if kind == "road" then
            b, why = town.road(t, v.corner, pos, at.shift)
        else
            local left, open
            b, why, left, open = town.wall(t, v.corner, pos, who, v.p)
            if b and left then
                say(v.p, left, 6)
                sound.to(v.p, if open > 0 then "ui_error" else "ui_click", 0.1)
            end
        end
        if not b then
            no(v.p, why)
            return
        end
        v.corner = pos -- the next piece goes on from here
    else
        local b, why = town.build(t, kind, pos, who, v.p)
        if not b then
            no(v.p, why)
            return
        end
        if not at.shift then
            v.place = nil
            wipe(v.ghost)
        end
    end
    v.cell, v.why = nil, nil
    ping(v, pos, GREEN)
    sound.to(v.p, "build", 0.2)
    O.show(v)
end

-- The box over the walls is let go: they come down.
local function sweep(v, at)
    local a, pos = v.sweep, spot(at)
    v.sweep, v.swept, v.cell = nil, nil, nil
    wipe(v.ghost)
    if pos and kit.dist(a, pos) > 1 then
        local _, metres, gates = town.walls_in(v.t, a, pos, true)
        say(v.p, if metres + gates == 0 then "No walls there" else "Torn down: " .. (if metres > 0 then metres .. " m of wall" else "") .. (if metres > 0 and gates > 0 then ", " else "") .. (if gates > 0 then gates .. (if gates == 1 then " gate" else " gates") else ""))
    end
    O.show(v)
end

local function drop_place(v)
    v.place, v.corner, v.why, v.cell, v.sweep, v.gaps = nil, nil, nil, nil, nil, nil
    wipe(v.ghost)
    O.show(v)
end

-- Everyone like someone, as far as the screen shows.
local function alike(v, from, kind)
    return pick_all(v, function(u)
        local e = u.kind == kind and game.entity(u.id)
        if not e then
            return false
        end
        local x0, y0, x1, y1 = on_screen(v, from, e)
        return x0 and x1 > 0 and x0 < 1 and y1 > 0 and y0 < 1
    end)
end

local function left_click(v, at)
    local hit = point(v, at.dir, at.from)
    local now = game.time()
    if hit.unit then
        local twice = v.last == hit.unit and now < v.last_at + 0.45
        local who = if twice then alike(v, at.from, hit.unit.kind) else { hit.unit }
        if at.shift then
            add(v, who, not twice)
        else
            choose(v, who)
        end
        v.last, v.last_at = hit.unit, now
        sound.to(v.p, "ui_click", 0.08)
    elseif at.shift then
        return -- a miss does not lose the group
    elseif hit.build and hit.build.t == v.t then
        choose(v, {}, hit.build)
        sound.to(v.p, "ui_click", 0.08)
    else
        choose(v, {})
    end
end

-- Everyone the box touches. Soldiers and villagers together: the soldiers.
local function box_select(v, a, at)
    local x0, x1, y0, y1 = math.min(a.x, at.x), math.max(a.x, at.x), math.min(a.y, at.y), math.max(a.y, at.y)
    local soldiers = {}
    local all = pick_all(v, function(u)
        local e = game.entity(u.id)
        if not e then
            return false
        end
        local ax, ay, bx, by = on_screen(v, at.from, e)
        local inside = ax and bx >= x0 and ax <= x1 and by >= y0 and ay <= y1
        if inside and u.def.soldier then
            table.insert(soldiers, u)
        end
        return inside
    end)
    local who = if #soldiers > 0 then soldiers else all
    if at.shift then
        add(v, who)
    else
        choose(v, who)
    end
    if #who > 0 then
        sound.to(v.p, "ui_click", 0.08)
    end
end

-- Send people to a place, in rows.
local function march(v, who, pos)
    local cx, cz, n, places = 0, 0, 0, {}
    for _, u in who do
        local e = game.entity(u.id)
        if e then
            cx, cz, n = cx + e.pos.x, cz + e.pos.z, n + 1
            table.insert(places, { u = u, x = e.pos.x, z = e.pos.z })
        end
    end
    if n == 0 then
        return
    end
    local dx, dz = pos.x - cx / n, pos.z - cz / n
    local d = math.sqrt(dx * dx + dz * dz)
    if d < 0.5 then
        dx, dz, d = 1, 0, 1
    end
    dx, dz = dx / d, dz / d
    -- those who fight hand to hand in front, then villagers, archers last; the
    -- nearest first within that
    local RANK = { horse = 0, foot = 1, far = 3 }
    table.sort(places, function(a, b)
        local ra, rb = RANK[a.u.def.line] or 2, RANK[b.u.def.line] or 2
        if ra ~= rb then
            return ra < rb
        end
        return a.x * dx + a.z * dz > b.x * dx + b.z * dz
    end)
    local slots = if n == 1 then { pos } else town.formation(pos, n, dx, dz)
    local wide = math.ceil(math.sqrt(n * 1.7))
    for from = 1, n, wide do
        -- in each row from left to right, so that nobody crosses
        local row = {}
        for i = from, math.min(n, from + wide - 1) do
            table.insert(row, places[i])
        end
        table.sort(row, function(a, b)
            return a.z * dx - a.x * dz < b.z * dx - b.x * dz
        end)
        for i, q in row do
            town.order(v.t, q.u, { type = "move", pos = slots[from + i - 1], now = true, rest = 15 }, true)
        end
    end
end

local function right_click(v, ptr)
    if v.menu then
        O.menu(v, false)
        return
    elseif v.place then
        drop_place(v)
        return
    end
    local t = v.t
    local at = point(v, ptr.dir, ptr.from)
    if not at.pos and not at.foe then
        return
    end
    local b = v.build
    if b and (B[b.kind].trains or B[b.kind].line) then
        if at.build == b then
            b.rally = nil
        else
            b.rally = { pos = at.pos, node = at.node }
            ping(v, at.pos, AMBER)
        end
        mark(v)
        sound.to(v.p, "ui_click", 0.08)
        return
    end
    local who = v.units
    if #who == 0 then
        -- nobody chosen: the nearest villager with nothing to do goes
        local best, u0
        for _, u in t.units do
            local e = u.job.type == "idle" and not u.def.soldier and game.entity(u.id)
            if e and at.pos then
                local d = kit.dist(e.pos, at.pos)
                if not best or d < best then
                    best, u0 = d, u
                end
            end
        end
        if not u0 then
            no(v.p, "Nobody is idle: choose a villager first")
            return
        end
        who = { u0 }
    end
    local color = "#FFFFFF"
    local workers = 0
    local posts = at.build and at.build.ore ~= 0 and town.amount(at.build, "staff")
    if posts then
        for _, u in town.staff(t, at.build) do
            workers += if table.find(who, u) then 0 else 1
        end
    end
    if at.foe then
        local e = game.entity(at.foe)
        at.pos = at.pos or (e and e.pos)
    end
    local walkers = {}
    for _, u in who do
        if at.foe then
            if u.def.soldier then
                color = RED
                town.order(t, u, { type = "attack", id = at.foe })
            end
        elseif not u.def.soldier and at.node then
            color = town.TINT[at.node.res]
            town.order(t, u, { type = "gather", res = at.node.res, node = at.node })
        elseif not u.def.soldier and at.build and (not at.build.done or at.build.hp < at.build.max) then
            color = "#8CC8FF"
            town.order(t, u, { type = "build", b = at.build })
        elseif not u.def.soldier and posts then
            if workers < posts then
                workers += 1
                at.build.want = math.max(at.build.want, workers)
                color = town.TINT[B[at.build.kind].makes]
                town.order(t, u, { type = "staff", b = at.build, told = true })
            else
                no(v.p, "All " .. posts .. " places here are taken: upgrade it for more")
            end
        else
            table.insert(walkers, u)
        end
    end
    if #walkers > 0 then
        march(v, walkers, if at.build then town.edge_of(at.build, at.pos) else at.pos)
    end
    if at.pos then
        ping(v, at.pos, color)
    end
    sound.to(v.p, "ui_click", 0.08)
    O.show(v)
end

-- Take the chosen building down: at the second time of asking. `sure`: this
-- can not be a held key repeating.
local function raze(v, sure)
    local b = v.build
    if not b then
        return
    end
    local now = game.time()
    if b.prog > 0 and b.kind ~= "center" and not (sure and v.sure and now < v.sure + 8) then
        v.sure = now
        say(v.p, "Tear down the " .. string.lower(B[b.kind].name) .. "? Click it again, or wait " .. CONFIRM .. " seconds and press the key again", 6)
        return
    end
    local why = town.raze(v.t, b)
    if why then
        no(v.p, why)
    else
        choose(v, {})
    end
end

-- A slot of the panel, clicked or by its key.
local function use(v, a, sure)
    local p, why = v.p, nil
    if a.do_ == "place" then
        why = town.locked(v.t, a.arg) or town.lacks(v.t, town.price(v.t, a.arg))
        if not why then
            v.place, v.corner, v.cell, v.why, v.gaps, v.menu = a.arg, nil, nil, nil, nil, nil
        end
    elseif a.do_ == "clear" then
        v.place, v.corner, v.cell, v.why, v.menu = "clear", nil, nil, nil, nil
    elseif a.do_ == "train" then
        why = town.train(v.t, v.build, a.arg)
    elseif a.do_ == "deposit" then
        say(p, town.deposit(v.t, p))
    elseif a.do_ == "goto" then
        local m = town.middle_of(a.arg)
        jump(v, m, 0.3)
        choose(v, {}, a.arg)
    elseif a.do_ == "raze" then
        raze(v, sure)
    elseif a.do_ == "guard" then
        for _, u in v.units do
            town.order(v.t, u, { type = "follow", who = p })
        end
        say(p, "They will come with you")
    elseif a.do_ == "stop" then
        for _, u in v.units do
            town.order(v.t, u, { type = "idle", hold = true }, true)
        end
    elseif a.do_ == "free" then
        for _, u in v.units do
            town.order(v.t, u, { type = "idle" })
        end
    elseif a.do_ == "less" or a.do_ == "more" then
        why = town.set_staff(v.t, v.build, if a.do_ == "less" then -1 else 1)
    elseif a.do_ == "upall" then
        local n, all, why = town.up_all(v.t)
        say(v.p, if all == 0 then "They are all as good as this age builds them" elseif n == all then "Builders make all " .. n .. " of them better" else n .. " of " .. all .. " begun. " .. (why or ""))
    elseif a.do_ == "up" then
        why = town.upgrade(v.t, v.build, a.arg)
    elseif a.do_ == "age" then
        why = town.advance(v.t)
    elseif a.do_ == "line" then
        why = trains.connect(p, v.t, a.arg)
    elseif a.do_ == "send" then
        trains.next_choice(v.t, a.arg)
    elseif a.do_ == "push" then
        why = town.push(v.t, a.arg)
    end
    if why then
        no(p, why)
    else
        sound.to(p, "ui_click", 0.1)
    end
    O.show(v)
end

function O.menu(v, on)
    if on and v.place then
        drop_place(v)
    end
    v.menu = on or nil
    O.show(v)
end

-- The panel's slots and buttons.
function O.click(p, id)
    local v = views[p]
    if not v then
        return false
    end
    if id == "close" then
        host.close(p)
    elseif id == "t_keys" or id == "t_ok" then
        help(v, not v.help)
    elseif id == "t_build" or id == "t_back" then
        O.menu(v, id == "t_build")
        sound.to(p, "ui_click", 0.1)
    elseif id == "t_clear" then
        use(v, { do_ = "clear" })
    elseif id == "tt_idle" then
        O.idle(v)
    elseif id == "t_look" then
        O.look_raid(v)
    elseif id == "ev_yes" or id == "ev_no" then
        local why = events.answer(v.t, id == "ev_yes")
        if why then
            no(p, why)
        end
        O.show(v)
    elseif id == "t_ages" then
        use(v, { do_ = "age" }, true)
    else
        local a = v.acts and v.acts[tonumber(string.match(id, "^ta(%d+)$") or "") or 0]
        local column, row, i = string.match(id, "^(%a+)%.(%d+)%.(%d+)$")
        if v.menu and column then
            local rows = menu_rows(v)
            a = rows[tonumber(row)] and rows[tonumber(row)][column] and rows[tonumber(row)][column][tonumber(i)]
        end
        if a then
            use(v, a, true)
        end
    end
    return true
end

---------------------------------------------------------------- the mouse

game.on("pointer", function(p, at)
    local v = views[p]
    if not v then
        return
    end
    v.ptr, v.ptr_at = at, game.time()
    learn_shape(v, at)
    -- (the window tells the innermost thing under the mouse, such as a picture in a button: `eco_b.1.2` stands in `eco.1.2`, the letter
    -- `ta1_k` on `ta1`. So everything in them has such a name in town.glass)
    local raw = if at.on_screen then at.over or "panel" else nil
    if raw ~= v.raw or not v.mouse then
        v.raw, v.mouse = raw, v.mouse or at.on_screen
        v.over = if raw then string.gsub(string.gsub(raw, "^(%a+)_%a%.", "%1."), "^(ta%d+)_k$", "%1") else nil
        v.stale = true -- (shown on the next tick: many of these can come in one)
    end
    if at.phase == "press" then
        if at.on_screen then
            return -- the panel's
        elseif at.button == "left" then
            v.press = { x = at.x, y = at.y }
            if v.place == "clear" or (v.place == "wall" and at.shift and not v.corner) then
                v.sweep = spot(at)
            elseif (v.place == "wall" or v.place == "road") and not v.corner then
                put(v, at)
                v.pulling = v.corner
            end
        elseif not v.grab then
            -- right: an order, or the land in hand; which one shows when it moves or is let go
            v.grab = { button = at.button, at = at }
        end
    elseif at.phase == "drag" then
        local g = v.grab
        if g and not at.buttons[g.button] then
            v.grab = nil -- let go outside the window
        elseif g and not g.pulls and game.time() >= (v.turning or 0) then
            g.pulls = math.abs(at.x - g.at.x) > PULL_X or math.abs(at.y - g.at.y) > PULL_Y
        end
        local a = v.press
        if a and at.buttons.left and not v.place and not v.box then
            v.box = math.abs(at.x - a.x) > PULL_X or math.abs(at.y - a.y) > PULL_Y or nil
        end
    elseif at.phase == "release" and v.grab and at.button == v.grab.button then
        local g = v.grab
        v.grab, v.pulled = nil, g.pulls
        if not g.pulls and g.button == "right" and math.abs(at.x - g.at.x) <= PULL_X and math.abs(at.y - g.at.y) <= PULL_Y then
            right_click(v, g.at) -- (where it was pressed: the view may have moved since)
        end
    elseif at.phase == "release" and at.button == "left" and v.press then
        local a, box, pulling = v.press, v.box, v.pulling
        v.press, v.box, v.pulling = nil, nil, nil
        if v.sweep then
            sweep(v, at)
        elseif v.place == "clear" then
            return
        elseif v.place then
            local pos = pulling and spot(at)
            if not pulling or (pos and kit.dist(pos, pulling) > 1.5) then
                put(v, at)
            end
        elseif box or math.abs(at.x - a.x) > PULL_X or math.abs(at.y - a.y) > PULL_Y then
            box_select(v, a, at)
        else
            left_click(v, at)
        end
    elseif at.phase == "move" then
        v.press, v.box, v.grab, v.pulling = nil, nil, nil, nil -- let go outside the window
        if v.sweep then
            v.sweep, v.swept = nil, nil
            wipe(v.ghost)
        end
    end
end)

---------------------------------------------------------------- the keys

local function middle_of(units)
    local x, z, n = 0, 0, 0
    for _, u in units do
        local e = game.entity(u.id)
        if e then
            x, z, n = x + e.pos.x, z + e.pos.z, n + 1
        end
    end
    return n > 0 and { x = x / n, z = z / n }
end

local function group(v, i, ctrl)
    local t = v.t
    t.groups = t.groups or {}
    if ctrl then
        if #v.units > 0 then
            t.groups[i] = table.clone(v.units)
            say(v.p, "Group " .. i .. ": press " .. i .. " to choose them again")
            O.show(v)
        end
        return
    end
    local who = {}
    for _, u in t.groups[i] or {} do
        if t.by_id[u.id] then
            table.insert(who, u)
        end
    end
    if #who == 0 then
        say(v.p, "Nobody is in group " .. i .. ". Choose people and press Ctrl and " .. i)
        return
    end
    local now = game.time()
    if v.group == i and now < v.group_at + 0.5 then
        jump(v, middle_of(who) or v.home)
    end
    choose(v, who)
    v.group, v.group_at = i, now
end

local KEY = {}

function KEY.cancel(v)
    if v.help then
        help(v, false)
    elseif v.menu then
        O.menu(v, false)
    elseif v.place then
        drop_place(v)
    elseif #v.units > 0 or v.build then
        choose(v, {})
    else
        host.close(v.p, true)
    end
end

function KEY.turn_left(v)
    turn(v, -1)
end

function KEY.turn_right(v)
    turn(v, 1)
end

function KEY.menu(v)
    O.menu(v, not v.menu)
end

function KEY.home(v)
    jump(v, v.home)
end

function KEY.look(v)
    jump(v, middle_of(v.units) or (if v.build then town.middle_of(v.build) else v.home))
end

function KEY.help(v)
    help(v, not v.help)
end

-- Everybody with nothing to do; again, while they are chosen: one after the other.
function O.idle(v)
    local idle = pick_all(v, function(u)
        return not u.def.soldier and u.job.type == "idle"
    end)
    if #idle == 0 then
        say(v.p, "Everybody is at work")
        return
    end
    local same = #v.units == #idle or (v.turn ~= nil and #v.units == 1)
    for _, u in v.units do
        same = same and table.find(idle, u) ~= nil
    end
    if same and #idle > 1 then
        v.turn = (v.turn or 0) % #idle + 1
        choose(v, { idle[v.turn] })
    else
        v.turn = nil
        choose(v, idle)
        say(v.p, if #idle == 1 then "1 villager with nothing to do" else #idle .. " villagers with nothing to do: right click where they should go. Again: one by one", 5)
    end
    jump(v, middle_of(v.units) or v.home)
end
KEY.idle = O.idle

-- Where the raiders are, or will come from.
function O.look_raid(v)
    local r = v.t.raid
    if not r then
        local plan = town.raid_plan(v.t)
        say(v.p, if not town.envied(v.t) then "Nothing here is worth a gate to the void yet. The dead may still come" else "No raid now. One tonight: " .. plan.n .. " raiders through " .. plan.gates .. (if plan.gates == 1 then " gate" else " gates") .. (if plan.steps > 1 then ", in " .. plan.steps .. " steps" else ""), 6)
        return
    end
    local a = r.side * math.pi / 4
    jump(v, (raid.where(v.t)) or { x = v.home.x + math.cos(a) * 28, z = v.home.z + math.sin(a) * 28 }, 0.3)
end
KEY.raid = O.look_raid

function KEY.soldiers(v)
    choose(v, pick_all(v, function(u)
        return u.def.soldier
    end))
    if #v.units == 0 then
        say(v.p, "No soldiers yet: build a barracks")
    end
end

function KEY.workers(v)
    choose(v, pick_all(v, function(u)
        return not u.def.soldier
    end))
end

KEY.raze = raze

-- `real`: a control of our own, which comes once for every press.
local function press(v, name, real, ctrl)
    local h = v.heard[name]
    if real then
        v.heard[name] = math.huge
    elseif h and game.time() < h then
        return -- our own control told it already
    end
    if MOVES[name] then
        push(v, name)
        v.did.latest = v.keys[name]
        return
    end
    local held, gap = O.again(v.did, name, math.max(0.55, v.wait))
    if held and not real then
        return
    end
    local sure = real or gap > CONFIRM
    local slot = string.match(name, "^slot(%d+)$")
    if string.match(name, "^g%d$") then
        group(v, tonumber(string.sub(name, 2)), if ctrl == nil then v.ptr and v.ptr.ctrl else ctrl)
    elseif slot then
        local a = if v.menu then v.offers and v.offers[tonumber(slot)] else v.acts and v.acts[tonumber(slot)]
        if a then
            use(v, a, sure)
        end
    elseif KEY[name] then
        KEY[name](v, sure)
    end
end

-- The presses since the last tick, as keys.
local function read_keys(v, tick)
    local keep, digits, late = {}, {}, {}
    for _, q in v.presses do
        q.ctrl = q.ctrl or (v.ptr ~= nil and v.ptr.ctrl == true)
        if q.tick > tick - 1 then
            table.insert(late, q) -- maybe they are on their way
        elseif PAN[q.which] then
            press(v, PAN[q.which][1])
        elseif q.which == "key0" then
            local n = #digits
            local name = n >= 2 and CODE[digits[n - 1].n * 10 + digits[n].n]
            v.coded = tick
            if name then
                if n == 3 then
                    press(v, "g" .. digits[1].n, false, digits[1].ctrl)
                end
                press(v, name)
            end
            digits = {}
        else
            table.insert(digits, { n = tonumber(string.sub(q.which, 4)), tick = q.tick, which = q.which, ctrl = q.ctrl })
        end
        if not views[v.p] then
            return
        end
    end
    -- a number by itself (the rest of a key may still be on its way)
    if #digits > 0 and tick - digits[1].tick < 3 then
        keep = digits
    elseif #digits == 1 and tick - (v.coded or -9) > 4 then
        press(v, "g" .. digits[1].n, false, digits[1].ctrl)
    end
    for _, q in late do
        table.insert(keep, q)
    end
    v.presses = keep
end

game.on("control", function(p, name, down)
    local v = views[p]
    name = string.match(name, "^town_(.+)$")
    if not v or not name then
        return
    end
    if down then
        if MOVES[name] then
            v.down[name], v.heard[name] = true, math.huge
        else
            press(v, name, true)
        end
    else
        v.down[name], v.keys[name] = nil, nil
        v.heard[name] = game.time() + 0.3 -- (its last repeats may still come)
    end
end)

-- Presses of the engine's controls. True: it was for this view.
function O.action(p, which)
    local v = views[p]
    if not v then
        return false
    end
    if which == "interact" then
        host.close(p)
    elseif which == "scroll_up" or which == "scroll_down" then
        local up = math.clamp(v.up + (if which == "scroll_up" then -1 else 1), 1, #UP)
        if up ~= v.up and game.time() >= (v.turning or 0) then
            v.up, v.zooming = up, true
        end
    else
        table.insert(v.presses, { which = which, tick = v.tick or 0, ctrl = v.ptr ~= nil and v.ptr.ctrl == true })
    end
    return true
end

-- The engine stops a script for good that is too slow again and again. Nobody may be left up here
-- then, where no key and no button answers any more: main.luau asks, and brings them down.
local beat
function O.stuck()
    return beat ~= nil and game.time() - beat > 5 -- (it may rest for 2 seconds and go on)
end

game.on("tick", function(dt)
    local now = game.time()
    beat = now
    for p, v in table.clone(views) do
        if not game.entity(p) then
            continue
        end
        v.tick = (v.tick or 0) + 1
        read_keys(v, v.tick - 1)
        if views[p] then
            fly(v, now, dt)
            preview(v)
            draw_plans(v)
            local eye = v.at or v.pos
            local seen = eye.x + eye.y * 3 + eye.z * 7 + v.yaw * 11 + v.pitch * 13
            if seen ~= v.seen then
                v.seen = seen
                uncover(v)
            end
            uncover_some(v)
            if v.stale and (game.time_left() > SPARE or now > (v.shown or 0) + 0.5) then
                O.show(v)
            end
            if v.box or #v.lines > 0 then
                draw_box(v)
            end
        end
    end
    look_again(now)
end)

return O
