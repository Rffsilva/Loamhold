-- How bodies move when they act: the clips written in Kata (assets/motions),
-- played for everyone to see. The player's own first-person arm is
-- game.swing. A clip moves the whole body, so each one has a second version
-- (_go) on running legs, for acting on the move.
-- world: none
local people = require("people")
local own = require("own")
local M = {}

-- Seconds each clip lasts.
local LENGTH = {
    slash = 0.55, slash_back = 0.55, thrust = 0.5, twin = 0.55, smash = 0.75, staff = 0.5, spin = 1, cast = 0.6, call = 0.95,
    slam = 0.85, shoot = 0.6, palms = 0.8, use = 0.4, dodge = 0.45, eat = 0.3, attack = 0.6, dig = 0.42, cut = 0.32, cut_back = 0.32, flick = 0.36,
}
local BOSS = { attack = 0.95, slam = 0.95, doom = 3, throw = 1, roar = 1.7 }
local OVER = { cut = true, cut_back = true, flick = true } -- on the move only the upper body does them
local STILL = { slam = true, spin = true, dodge = true } -- no version on running legs
-- What a suit does for a move it has no clip of its own for.
local SUIT = { slash = "slash", use = "use", cast = "cast", smash = "smash", slam = "slam", thrust = "slash", cut = "slash", cut_back = "slash", flick = "cast", twin = "slash", call = "cast", dodge = "dodge" }

local turn, last, flinched = {}, {}, {}

-- On an animal (pets.luau) the legs stay round its back; what the arms do goes over that.
local seated = {}
function M.sat(p, clip)
    if seated[p] == clip then
        return
    end
    seated[p] = clip
    if not turn[p] and game.entity(p) then
        if clip then
            pcall(game.play, p, clip)
        elseif own.on(p) then
            pcall(game.play, p, nil)
            own.rest(p)
        else
            pcall(game.play, p, nil)
        end
    end
end

-- Everyone's speed over the ground, for which legs to use.
game.every(0.1, function()
    for _, p in game.players() do
        local e = game.entity(p)
        if e then
            local was = last[p]
            local dx, dz = if was then e.pos.x - was.x else 0, if was then e.pos.z - was.z else 0
            last[p] = { x = e.pos.x, z = e.pos.z, speed = math.sqrt(dx * dx + dz * dz) * 10 }
        end
    end
end)

-- Clips waiting to start, a few each tick: a crowd striking at once is
-- spread over some ticks.
local queue, first, final = {}, 1, 0

-- Play a clip once and go back to standing, walking or running.
local function once(id, clip, seconds, how)
    local n = (turn[id] or 0) + 1
    turn[id] = n
    final += 1
    queue[final] = { id = id, clip = clip, seconds = seconds, n = n, how = how }
end

local PER_TICK = 8
game.every(0.03, function()
    local left = PER_TICK
    while first <= final and left > 0 do
        local q = queue[first]
        queue[first] = nil
        first += 1
        local id, n = q.id, q.n
        if turn[id] == n and game.entity(id) then -- not replaced by a newer move
            if pcall(game.play, id, q.clip, q.how) then
                game.after(q.seconds, function()
                    if turn[id] == n then
                        turn[id] = nil
                        if seated[id] then
                            pcall(game.play, id, seated[id])
                        elseif own.on(id) then
                            own.rest(id)
                        elseif game.entity(id) then
                            pcall(game.play, id, nil)
                        end
                    end
                end)
            end
            left -= 1
        end
    end
end)

-- Four-legged bodies strike with one paw, then the other; every fourth blow
-- they rear up and come down with both.
local BEASTS = { bear = 1, cat = 1.5, wolf = 1.2 } -- how fast
local PAWS, blows = { "swipe_r", "swipe_l", "swipe_r", "maul" }, {}
local function paw(id, rig, moving)
    blows[id] = (blows[id] or 0) % 4 + 1
    flinched[id] = game.time() + 0.4
    pcall(game.play, id, PAWS[blows[id]], { over = if moving then "torso" else nil, once = true, speed = BEASTS[rig], fade = 0.04 })
end

-- A player acts. In an animal's shape only the claws strike.
function M.act(p, name)
    local e = game.entity(p)
    if not e or not name then
        return
    end
    local moving = last[p] ~= nil and last[p].speed > 1.2
    if seated[p] then
        once(p, name, LENGTH[name], { over = "torso" })
    elseif own.on(p) then
        -- never a clip made for third person: those swing the weapon before the eyes
        once(p, own.CLIPS[name] or own.CLIPS.cast, LENGTH[name], { over = own.back(p), fade = 0 })
    elseif people.is_person(e.rig or "player") then
        once(p, if moving and not STILL[name] and not OVER[name] then name .. "_go" else name, LENGTH[name], if moving and OVER[name] then { over = "torso", fade = 0.03 } else nil)
    elseif string.sub(e.rig, 1, 5) == "suit_" then
        if SUIT[name] and moving and name ~= "dodge" then
            pcall(game.play, p, SUIT[name], { over = "torso", once = true, fade = 0.05 })
        elseif SUIT[name] then
            once(p, SUIT[name], LENGTH[SUIT[name]])
        end
    elseif name == "dodge" then
        return -- (an animal's shape only runs)
    elseif BEASTS[e.rig] then
        paw(p, e.rig, moving)
    elseif not moving then
        once(p, "attack", 0.5)
    end
end

-- The arm the player sees, and the body everyone else sees.
function M.swing(p, name)
    game.swing(p)
    M.act(p, name or "use")
end

-- Anyone else: a foe, a friend, a boss.
function M.foe(id, name, seconds)
    local e = game.entity(id)
    if e then
        if name == "attack" and BEASTS[e.rig or ""] then
            paw(id, e.rig, false)
            return
        end
        local boss = e.kind == "boss" or e.rig == "treant"
        once(id, name, seconds or (if boss then BOSS else LENGTH)[name] or 0.6)
    end
end

-- One stroke of a tool, in time with the arm the player sees (0.28 s); the
-- legs go on walking.
function M.dig(p)
    local e = game.entity(p)
    if not e or turn[p] or own.on(p) or seated[p] then
        return
    elseif people.is_person(e.rig or "player") then
        pcall(game.play, p, "dig", { over = "torso", once = true, speed = 1.5, fade = 0.05 })
    elseif game.time() >= (M.next_use or 0) then
        M.next_use = game.time() + 0.45
        M.act(p, "use")
    end
end

-- Struck: the upper body jerks back, unless it is in the middle of a move.
local clips = {}
function M.flinch(id)
    local e = game.entity(id)
    if not e or not e.rig or turn[id] or own.on(id) or seated[id] or game.time() < (flinched[id] or 0) then
        return
    end
    if clips[e.rig] == nil then
        clips[e.rig] = game.clips(e.rig).hurt ~= nil
    end
    if clips[e.rig] then
        flinched[id] = game.time() + 0.5
        pcall(game.play, id, "hurt", { over = if e.rig == "gloomling" then true else "torso", once = true, fade = 0.05 })
    end
end
game.every(30, function()
    for id in flinched do
        if not game.entity(id) then
            flinched[id] = nil
        end
    end
    for id in blows do
        if not game.entity(id) then
            blows[id] = nil
        end
    end
end)

-- The bow is held up for as long as it is drawn; the legs go on walking.
local drawing = {}
function M.draw(p, on)
    if (drawing[p] or false) == on then
        return
    end
    drawing[p] = on or nil
    turn[p] = nil -- the end of an earlier move must not end this one
    local e = game.entity(p)
    if e and people.is_person(e.rig or "player") then
        if on then
            pcall(game.play, p, "shoot", { over = "torso", from = 0.2, speed = 0, fade = 0.15 })
        else
            pcall(game.play, p, seated[p])
        end
    end
end

function M.forget(p)
    seated[p] = nil
    turn[p], last[p], flinched[p], blows[p], drawing[p] = nil, nil, nil, nil, nil
end

return M
