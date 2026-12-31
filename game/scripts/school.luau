-- What the new classes share: how strong a click and a skill are, the version of each skill
-- a player chose and the page for it, throwing things, and the weapon that glows. Each class has
-- a script of its own (shaman.luau, wizard.luau, assassin.luau) that puts itself in M.CLASS.
-- world: none
--
-- A class's script has: KINDS (four, or a list of four for each skill), NAME, COLOUR, SKILLS[skill][kind], picks (M.picks), ICON, TITLE,
-- magic(p, n), element(p, k), strike(p, id, damage), second(c), view(p, k), glow(p) and, if it
-- keeps anything of its own, reset(p). With swing(c, strike) the left click is all its own, also when it hits nothing.

local sound = require("sound")
local kit = require("kit/core")
local saves = require("saves")
local classes = require("classes")
local C = require("combat")
local people = require("people")
local aim = require("aim")
local gear = require("gear")

local M = {}

M.CLASS = {} -- class -> its script

local CLICK_BY_STR, MAGIC_BY_INT, SOONER_BY_SPI = 0.08, 0.06, 0.04

---------------------------------------------------------------- how strong

local function tier(p)
    local t = classes.TIER[C.of(p).weapon or ""]
    return if t then t.strength else 1
end

-- Skills and all that heals or burns: the weapon and Intelligence.
function M.magic(p, n)
    return n * tier(p) * (1 + MAGIC_BY_INT * C.stat(p, "int"))
end

-- A click: the weapon and Strength, never Intelligence.
function M.swing(p, n)
    return n * tier(p) * (1 + CLICK_BY_STR * C.stat(p, "str"))
end

-- How long a skill takes to be ready again.
function M.cooldown(p, seconds)
    return seconds * math.max(0.4, 1 - SOONER_BY_SPI * C.stat(p, "spi"))
end

---------------------------------------------------------------- small things all of them use

function M.up(pos, y)
    return { x = pos.x, y = pos.y + y, z = pos.z }
end
local up = M.up

function M.play(name, pos, volume)
    sound.at(name, pos, volume or 0.25)
end

-- A buff that is given again and again by something close by: only its end moves.
function M.keep(q, key, seconds, b)
    local has = C.of(q).buffs[key]
    if has then
        has.ends = game.time() + seconds
    else
        C.buff(q, key, seconds, b)
    end
end

function M.floor_of(pos)
    local down = game.raycast(up(pos, 0.6), { x = 0, y = -1, z = 0 }, 6)
    return if down then down.point else pos
end

-- A place in front to put something, not in a wall.
function M.ahead(c, far)
    return M.floor_of(C.beyond(c.pos, c.aim, far) or c.pos)
end

function M.hand(c)
    return { x = c.eye.x + c.aim.x * 0.7 - c.aim.z * 0.25, y = c.eye.y + c.aim.y * 0.7 - 0.25, z = c.eye.z + c.aim.z * 0.7 + c.aim.x * 0.25 }
end

-- Where a throw goes: to whom the player means (an ally too, when `ally`), or as far as they look.
function M.throw_to(c, range, ally)
    if ally then
        local best, closest = nil, 0.97
        for _, q in C.friends(c.p, range) do
            local e = q ~= c.p and game.entity(q)
            if e then
                local to = C.unit(e.pos.x - c.eye.x, e.pos.y + 1 - c.eye.y, e.pos.z - c.eye.z)
                local dot = to.x * c.aim.x + to.y * c.aim.y + to.z * c.aim.z
                if dot > closest and game.can_see(c.p, q) then
                    best, closest = e, dot
                end
            end
        end
        if best then
            return up(best.pos, 0.9)
        end
    end
    local _, e = C.target(c.p, c.aim, c.eye, range)
    if e then
        return up(e.pos, 0.9)
    end
    local wall = game.raycast(c.eye, c.aim, range)
    return if wall then wall.point else { x = c.eye.x + c.aim.x * range, y = c.eye.y + c.aim.y * range, z = c.eye.z + c.aim.z * range }
end

function M.fly(c, to, spec, land)
    local from = M.hand(c)
    local far = kit.dist(from, to)
    local t = far / spec.speed
    spec.from = from
    spec.dir = { x = to.x - from.x, y = to.y - from.y + 0.5 * (spec.gravity or 0) * t * t, z = to.z - from.z }
    return C.shoot(c.p, spec, land), t
end

---------------------------------------------------------------- which version of each skill

-- key: where it is saved; name: every kind there is; first: what each skill starts with.
function M.picks(key, name, first)
    local mine, P = {}, {}
    function P.of(p)
        local pick = mine[p]
        if not pick then
            pick = table.clone(first)
            local k = 0
            for el in string.gmatch(kit.is_player(p) and saves.data(p, key) or "", "%a+") do
                k += 1
                if name[el] and k <= 5 then
                    pick[k] = el
                end
            end
            mine[p] = pick
        end
        return pick
    end
    function P.set(p, k, el)
        local pick = P.of(p)
        if pick[k] and name[el] then
            pick[k] = el
            saves.set_data(p, key, table.concat(pick, ","))
        end
    end
    function P.forget(p)
        mine[p] = nil
    end
    return P
end

-- A tip with its numbers as they are for this player now: {12} is 12 made stronger.
function M.words(cl, p, text)
    return (string.gsub(text, "{(%d+)}", function(n)
        return tostring(math.round(cl.magic(p, tonumber(n)) * C.power(p)))
    end))
end

-- How long a version of a skill takes, when it has a time of its own.
function M.seconds(cl, k, el, usual)
    return cl.SKILLS[k][el].cd or usual
end

-- The four versions of a skill.
local function kinds(cl, k)
    return if type(cl.KINDS[1]) == "table" then cl.KINDS[k] else cl.KINDS
end

-- The class whose weapon a player has out, or nil.
local function class_of(p)
    local c = classes.BY_WEAPON[C.of(p).weapon or ""]
    return if c and c.new then c else nil
end

-- The page where the versions are chosen (assets/ui/shaman.glass). False: no such weapon is out.
function M.draw(p)
    local c = class_of(p)
    if not c then
        return false
    end
    local cl = M.CLASS[c.id]
    local rows, pick = {}, cl.picks.of(p)
    for k, s in c.skills do
        local cells, least, most = {}, math.huge, 0
        for i, el in kinds(cl, k) do
            local v = cl.SKILLS[k][el]
            local cd = math.max(1, math.round(M.cooldown(p, M.seconds(cl, k, el, s.cd))))
            least, most = math.min(least, cd), math.max(most, cd)
            cells[i] = { name = v.name, brief = M.words(cl, p, v.brief), icon = { icon = cl.ICON .. k .. "_" .. el, tip = v.name .. "\n" .. M.words(cl, p, v.tip) }, color = cl.COLOUR[el], on = pick[k] == el }
        end
        rows[k] = { key = tostring(k), name = s.name, cd = "Every " .. (if least < most then least .. " to " .. most else tostring(most)) .. " s", a = cells[1], b = cells[2], c = cells[3], d = cells[4] }
    end
    game.ui_set(p, "sh_title", cl.TITLE)
    game.ui_set(p, "sh_say", cl.SAY)
    game.ui_set(p, "sh_rows", rows)
    return true
end

-- A click there: "a.3" is the first kind for skill 3.
function M.click(p, id)
    local col, k = string.match(id, "^([abcd])%.(%d)$")
    local c = class_of(p)
    if col and c then
        local cl = M.CLASS[c.id]
        cl.picks.set(p, tonumber(k), kinds(cl, tonumber(k))[string.byte(col) - 96])
    end
end

-- The model of what is in the hand.
function M.look(p, item)
    local c = classes.BY_WEAPON[item]
    local cl = c and M.CLASS[c.id]
    return if cl and cl.look then cl.look(p, item) else item
end

---------------------------------------------------------------- the glow of the weapon

-- Brighter the likelier the next blow is a critical one. how: { el (what is in the weapon, or nil),
-- light (its colour), head (the glowing end, from the middle of the hand), eyes (the same end as
-- the player sees it from the eyes, when the engine's own hand holds it) }.
local lit = {} -- player -> { look, light, loops, spot, eyes }
local GLOWS = { 0.6, 1.1, 1.8, 2.8 }

-- Where the player sees the end of their own weapon: forward, up and right of their eyes.
local function before(p, o)
    local d, eye = game.aim(p)
    if not d then
        return nil
    end
    local f = C.flat(d)
    local rise = math.sqrt(math.max(0, 1 - d.y * d.y))
    return { -- (right is -f.z, f.x; up leans back as the player looks up)
        x = eye.x + d.x * o.x - f.x * d.y * o.y - f.z * o.z,
        y = eye.y + d.y * o.x + rise * o.y,
        z = eye.z + d.z * o.x - f.z * d.y * o.y + f.x * o.z,
    }
end

function M.glow(p, how)
    local m = lit[p]
    if not m then
        if not how then
            return
        end
        m = {}
        lit[p] = m
    end
    local dull = (C.of(p).dull or 0) * C.crit_first(p)
    local step = if not how or not game.entity(p) or people.formed(p) then 0 else 1 + math.min(3, math.floor(dull * 4.2))
    local el = how and how.el
    local own = not aim.third(p) and not aim.own.on(p) -- (an animal shape or a suit: only the weapon is seen)
    local look = if step == 0 then "" else how.class .. step .. (el or "") .. (if own then "o" else gear.weapon(p) or "")
    if m.look == look then
        return
    end
    m.look = look
    if m.light then
        game.unmark(m.light)
        m.light = nil
    end
    for _, id in m.loops or {} do
        game.flare_stop(id)
    end
    m.loops = {}
    if step == 0 then
        if m.spot and game.entity(m.spot) then
            game.remove(m.spot)
        end
        m.spot = nil
        return
    end
    if step > 1 or el then
        m.light = game.light(p, 2.5 + step, { color = how.light or "#ffd890", strength = GLOWS[step], height = 1.2, side = 0.45, ahead = 0.6 })
    end
    -- Everyone sees it on the weapon in the hand. Through their own eyes the engine's hand holds
    -- it closer to the camera: for them it burns on something unseen that is kept there.
    m.eyes = how.eyes
    if own and not (m.spot and game.entity(m.spot)) then
        m.spot = game.spawn({ kind = "mace_glow", pos = before(p, m.eyes) })
    elseif m.spot and not own then
        game.remove(m.spot)
        m.spot = nil
    end
    for _, q in kit.players() do
        local eyes = own and q.id == p
        local on = if eyes then { player = p, scale = 1.15 } else { part = "hand_r", offset = how.head, player = q.id }
        for _, name in { if step > 1 then "sh_glow_" .. step else "", if el then "sh_imbue_" .. el else "" } do
            local held = not eyes and name == "sh_imbue_fire" and gear.weapon(p) -- (it lies along the weapon: `within=blade`)
            local id = name ~= "" and game.flare(if held then "sh_blaze" else name, if eyes then m.spot else p, if held then { part = held, player = q.id } else on)
            if id then
                table.insert(m.loops, id)
            end
        end
    end
end

game.on("tick", function()
    for p, m in lit do
        if m.spot and game.entity(m.spot) and next(m.loops or {}) then
            local pos = before(p, m.eyes)
            if pos then
                game.move(m.spot, pos)
            end
        end
    end
end)

---------------------------------------------------------------- the end of it

function M.reset(p)
    M.glow(p, nil)
    lit[p] = nil
    for _, cl in M.CLASS do
        cl.picks.forget(p)
        if cl.reset then
            cl.reset(p)
        end
    end
end

return M
