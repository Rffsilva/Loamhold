-- How the void lays siege: what it brings against a town of each age, in how many steps, through
-- how many gates. As the towns learn to build, so does it: at first it only loots, then come
-- ladders over the walls, then brutes that break them, then engines that throw from afar.
-- world: none
--
-- A raid is a grid: every gate lets out one squad in every step, and every squad is as big as the
-- others (SQUAD). So the size of a raid is one number, and each gate broken early is worth the same.

local S = {}

S.SQUAD = 5

local KIND = { t = "void_thief", f = "void_fighter", s = "void_shooter", c = "void_climber", b = "void_breaker", B = "void_colossus", h = "void_hurler" }

-- By the town's age. gates: at most this many; might: how strong each raider is; steps: what comes one
-- after another, a squad for the first gate, one for the second and so on (over again when there are more
-- gates); a smaller raid has only the first steps. tip: told at dusk, when the step with `tool` comes along.
S.AGES = {
    { name = "looters", gates = 1, might = 1, steps = {
        { name = "looters", say = "Looters! They want what lies in your stores", squads = { "ttftf" } },
        { name = "archers", say = "More of them come, with archers", squads = { "tsfts" } },
    } },
    { name = "a warband", gates = 2, might = 1.1, steps = {
        { name = "looters", say = "Looters come first", squads = { "ttfsf", "tftsf" } },
        { name = "ladders", tool = "c", say = "They carry ladders! Throw them down before they are over your walls", squads = { "cftst", "cfttf" } },
    } },
    { name = "a siege", gates = 3, might = 1.6, steps = {
        { name = "ladders", tool = "c", say = "Ladders! Throw them down before they are over your walls", squads = { "cftst", "tsftf", "cfttf" } },
        { name = "brutes", tool = "b", say = "Brutes! They break walls and gates: stop them on the way", squads = { "bftst", "bfttf", "cstft" } },
        { name = "the storm", tool = "b", say = "Now all of them storm the town", squads = { "bftts", "cbftt", "bfsft" } },
    } },
    { name = "a great siege", gates = 4, might = 2.4, steps = {
        { name = "ladders", tool = "c", say = "Ladders! Throw them down before they are over your walls", squads = { "cftst", "bftsf", "cfttf", "bsftt" } },
        { name = "siege engines", tool = "h", say = "Siege engines! They throw over your walls from far off: ride out and break them", squads = { "hftst", "bfttf", "hsftf", "cbftt" } },
        { name = "the colossus", tool = "B", say = "A colossus walks with them! No gate holds it for long", squads = { "Bftts", "bftsf", "hbftt", "Bfstf" } },
    } },
}

-- What helps, told at dusk for the heaviest thing they bring.
S.TIPS = {
    c = "They bring ladders. Keep people on the walls, and throw the ladders down",
    b = "They bring brutes for your walls and gates. Towers and archers stop them on the way",
    h = "They bring siege engines that throw from afar. Riders reach them best",
    B = "They bring engines and a colossus. Break gates early: each one closed is a part of the siege gone",
}

function S.might(age)
    return S.AGES[math.clamp(age, 1, #S.AGES)].might
end

-- The raid that `size` raiders make against a town of this age, in even squads.
-- Returns { age, gates, steps, n }.
function S.plan(age, size)
    age = math.clamp(age, 1, #S.AGES)
    local def, want = S.AGES[age], math.max(1, size / S.SQUAD)
    local best, plan
    for gates = 1, def.gates do
        for steps = 1, #def.steps do
            -- (between two as near: more steps rather than more gates)
            local off = math.abs(gates * steps - want) + 0.01 * gates
            if not best or off < best then
                best, plan = off, { age = age, gates = gates, steps = steps, n = gates * steps * S.SQUAD }
            end
        end
    end
    return plan
end

-- Who comes out of gate i in step k: a list of kinds. has: { walls, forts } is what the town
-- built: nobody drags a ladder to a town without walls, or a brute to one with nothing to break.
-- more: a kind there is more of tonight.
function S.squad(plan, k, i, has, more)
    local squads = S.AGES[plan.age].steps[k].squads
    local out, put = {}, false
    for c in string.gmatch(squads[(i - 1) % #squads + 1], ".") do
        if (c == "c" and not has.walls) or (c == "b" and not has.forts) then
            c = "f"
        end
        local kind = KIND[c]
        if more and not put and (c == "f" or c == "t") and kind ~= more then
            kind, put = more, true
        end
        table.insert(out, kind)
    end
    return out
end

-- The heaviest tool of a raid, or nil: a key of TIPS.
function S.tool(plan, has)
    for k = plan.steps, 1, -1 do
        local c = S.AGES[plan.age].steps[k].tool
        if c and not (c == "c" and not has.walls) and not (c == "b" and not has.forts) then
            return c
        end
    end
    return nil
end

return S
