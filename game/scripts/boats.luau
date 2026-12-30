-- Boats: a small one of planks and sailcloth, for two. Put on water it carries its owner and a friend;
-- whoever owns it gets out, and it is folded up and in the bag again, so none is ever lost or saved.
-- world: none
--
-- The boat has a fixed body and is moved each tick by our own code, like a mount (pets.luau).

local kit = require("kit/core")
local moves = require("moves")
local sound = require("sound")
local M = {}

M.ROW, M.SAIL = 6, 14.5 -- metres a second: by oar, and with the wind (Shift)
M.TURN = 85 -- degrees a second
local DEEP = 0.45 -- how far it lies in the water
local MID = 2.5 -- a model is placed by its middle: half its height (seats count from its foot)
local SEATS = { { -0.6, 0.62, 0 }, { -1.65, 0.62, 0 } }

-- hint(p, text, seconds), give(p): the boat back into the bag, use_up(p), can(p): may they sit in one now?
local host = {}
function M.setup(h)
    host = h
end

local boats = {} -- entity id -> { owner, seats, yaw, speed, at }

-- How high the water stands here (looked for from a metre above y), or nil.
local function water(x, y, z)
    local hit = game.raycast({ x = x, y = y + 1.2, z = z }, { x = 0, y = -1, z = 0 }, 3)
    return if hit and hit.material == "water" then hit.point.y else nil
end

function M.on(p)
    for id, b in boats do
        if b.seats[1] == p or b.seats[2] == p then
            return id, b
        end
    end
    return nil
end

local function seat(p, id, b, n)
    b.seats[n] = p
    game.sit(p, id, { at = SEATS[n], drive = false, toward = true, eye = 1.6 })
    moves.sat(p, "ride_idle")
end

function M.launch(p, eye, aim)
    if not host.can(p) then
        host.hint(p, "Not in this suit or shape: take it off first.", 3)
        return
    end
    local hit = game.raycast(eye, aim, 7)
    if not hit or hit.material ~= "water" then
        host.hint(p, "Point at water.", 2)
        return
    end
    local yaw = math.deg(math.atan2(aim.z, aim.x))
    local dx, dz = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
    for _, far in { 1.5, 3, 0 } do -- a little out from the bank
        local x, z = hit.point.x + dx * far, hit.point.z + dz * far
        local y = water(x, hit.point.y, z)
        if y and water(x + dx * 1.6, y, z + dz * 1.6) and water(x - dx * 1.2, y, z - dz * 1.2) then
            local at = { x = x, y = y - DEEP + MID, z = z }
            local id = game.spawn({ kind = "boat", name = "Boat", pos = at, yaw = yaw, model = "skiff", size = { x = 3.6, y = 1, z = 1.6 } })
            if not id then
                return
            end
            game.set_body(id, { mass = 300, gravity = 0, fixed = true })
            local b = { owner = p, seats = {}, yaw = yaw, speed = 0, at = at }
            boats[id] = b
            host.use_up(p)
            seat(p, id, b, 1)
            sound.at("splash", at, 0.4)
            game.track("launched", p, 1)
            host.hint(p, "Shift: set the sail     E: get out, and take the boat along", 5)
            return
        end
    end
    host.hint(p, "Too shallow or too narrow here.", 2)
end

-- A dry place to step out on, near the boat; else into the water beside it.
local function bank(b)
    for _, r in { 2, 3, 4 } do
        for k = 0, 11 do
            local a = math.rad(b.yaw) + k * math.pi / 6
            local x, z = b.at.x + math.cos(a) * r, b.at.z + math.sin(a) * r
            local hit = game.raycast({ x = x, y = b.at.y + 2.6, z = z }, { x = 0, y = -1, z = 0 }, 4)
            if hit and hit.material ~= "water" and math.abs(hit.point.y - b.at.y) < 1.7 and not game.raycast({ x = x, y = hit.point.y + 0.1, z = z }, { x = 0, y = 1, z = 0 }, 1.8) then
                return { x = x, y = hit.point.y + 0.05, z = z }
            end
        end
    end
    return { x = b.at.x, y = b.at.y - MID + DEEP + 0.2, z = b.at.z }
end

-- Out of the boat. True if they sat in one. The owner takes it along.
function M.off(p)
    local id, b = M.on(p)
    if not id then
        return false
    end
    local list = if b.owner == p then { b.seats[1], b.seats[2] } else { p }
    local to = bank(b)
    for n = 1, 2 do
        local q = b.seats[n]
        if q and (q == p or b.owner == p) then
            b.seats[n] = nil
            if game.entity(q) then
                game.stand(q)
                moves.sat(q, nil)
                game.move(q, to)
            end
        end
    end
    if b.owner == p then
        boats[id] = nil
        if game.entity(id) then
            game.remove(id)
        end
        host.give(p)
        game.track("ashore", p, 1)
        sound.at("splash", b.at, 0.3)
    end
    return #list > 0
end

-- E on somebody's boat: sit behind them.
function M.use(p, id)
    local b = boats[id]
    if not b then
        return false
    elseif b.seats[2] and game.entity(b.seats[2]) then
        host.hint(p, "Someone sits there already.", 2)
    elseif not host.can(p) then
        host.hint(p, "Not in this suit or shape: take it off first.", 3)
    else
        seat(p, id, b, 2)
        host.hint(p, "E: get out", 3)
    end
    return true
end

local function sail(id, b, dt)
    local p = b.seats[1]
    local m = p and game.entity(p) and not host.busy(p) and game.motion(p)
    local wx, wz = 0, 0
    if m and m.walking then
        wx, wz = m.walking.x or 0, m.walking.z or 0
    end
    local top = 0
    if wx * wx + wz * wz > 0.01 then
        top = if game.held(p, "run") then M.SAIL else M.ROW
        local by = (math.deg(math.atan2(wz, wx)) - b.yaw + 540) % 360 - 180
        b.yaw += math.clamp(by, -M.TURN * dt, M.TURN * dt)
        if math.abs(by) > 70 then
            top *= 0.4
        end
    end
    b.speed += math.clamp(top - b.speed, -7 * dt, 5 * dt)
    local at, dx, dz = b.at, math.cos(math.rad(b.yaw)), math.sin(math.rad(b.yaw))
    local level = at.y - MID + DEEP
    if b.speed > 0.05 then
        local x, z = at.x + dx * b.speed * dt, at.z + dz * b.speed * dt
        local bow, mid = water(x + dx * 2.2, level, z + dz * 2.2), water(x, level, z)
        if bow and mid then
            at.x, at.z = x, z
        else
            if b.speed > 5 then
                sound.at("thump", at, 0.4)
            end
            b.speed = 0
        end
    end
    local y = water(at.x, level, at.z)
    if y then
        at.y += math.clamp(y - DEEP + MID + 0.04 * math.sin(game.time() * 1.7) - at.y, -4 * dt, 4 * dt)
    end
    game.move(id, at, b.yaw)
end

game.on("tick", function(dt)
    for id, b in boats do
        if game.entity(id) then
            sail(id, b, dt)
        end
    end
end)

game.every(0.35, function()
    for id, b in table.clone(boats) do
        local e, there = game.entity(b.owner), game.entity(id)
        local s = e and game.seat(b.owner)
        if not e then
            M.left(b.owner)
        elseif not there or not s or s.on ~= id or not host.can(b.owner) then -- thrown out, or fallen
            M.off(b.owner)
        elseif b.speed > 2 then
            game.effect("dust", { x = b.at.x - math.cos(math.rad(b.yaw)) * 2, y = b.at.y - MID + DEEP, z = b.at.z - math.sin(math.rad(b.yaw)) * 2 }, { x = 0, y = 1, z = 0 }, "water")
            if b.speed > 7 and game.random(3) == 1 then
                sound.at("foot_water", b.at, 0.3)
            end
        end
    end
end)

-- They left the game: the boat goes (they get it back when they return, main.luau), or the seat is free.
function M.left(p)
    for id, b in table.clone(boats) do
        if b.owner == p then
            if b.seats[2] then
                moves.sat(b.seats[2], nil)
                game.stand(b.seats[2])
            end
            boats[id] = nil
            game.remove(id)
        elseif b.seats[2] == p then
            b.seats[2] = nil
        end
    end
end

return M
