-- The people one can be: what the creator in the main menu lets a player choose, and how a body is put together
-- from the pieces of sources/people/build.py. Looks only: nobody plays better or worse for them.
-- Everyone moves with the rig "player"; only what is drawn on it differs, so armour, weapons and moves fit them all.
-- world: none
local FIT = require("people_fit")
local M = {}

-- What can be chosen, one row of the creator each. `n`: how many there are; `from`: the number of the first.
-- `names`: what they are called; `colours`: how they look, for the dots of the creator (as in build.py).
M.ROWS = {
    { id = "sex", label = "Body", n = 2, from = 1, names = { "Male", "Female" } },
    { id = "build", label = "Build", n = 3, from = 1, names = { "Slim", "Medium", "Broad" } },
    { id = "skin", label = "Skin", n = 8, from = 1, colours = { "#f0cdb0", "#e2b18c", "#d09a70", "#b87e54", "#9a6440", "#7a4a2e", "#5a3420", "#40251a" } },
    { id = "face", label = "Face", n = 8, from = 1, names = { "Calm", "Rosy", "Stern", "Wry", "Freckled", "Weathered", "Scarred", "Sharp" } },
    { id = "hair", label = "Hair", n = 13, from = 0, names = { "Bald", "Cropped", "Side part", "Wild", "Curls", "Chin length", "Long", "Ponytail", "Braid", "Topknot", "Two braids", "Mohawk", "Waves" } },
    { id = "shade", label = "Hair color", n = 9, from = 1, colours = { "#1c1a1e", "#3a2618", "#66422a", "#6e3020", "#8e4a28", "#a07c48", "#c8b080", "#8c8c90", "#e8e6e0" } },
    { id = "beard", label = "Beard", n = 6, from = 0, names = { "None", "Moustache", "Goatee", "Short", "Full", "Braided" } },
}

-- What they set out with in a new world: the same for all.
M.GIFT = { { "bread", 3 }, { "lantern", 1 } }

-- What one wears before finding better, and the clothes of the lands (items o_<name>, items.luau).
M.USUAL = "traveler"
M.OUTFITS = { "traveler", "roman", "celtic", "inca", "egyptian", "norse", "chinese" }

-- The parts of a body in its clothes, and those of bare skin that show with them: for men and women (as BARE in build.py).
local ALL_BARE = { "elbow", "hand", "knee", "barearm", "bareleg", "barefoot" }
local ROBED = { "elbow", "hand", "barearm", "barefoot" }
local BARE = {
    traveler = { { "elbow", "hand" }, { "elbow", "hand" } }, roman = { ALL_BARE, ROBED }, celtic = { { "hand" }, { "hand" } }, inca = { ALL_BARE, ALL_BARE },
    egyptian = { ALL_BARE, ROBED }, norse = { { "hand" }, { "hand" } }, chinese = { { "hand" }, { "hand" } },
}
local LIMBS = { "arm", "elbow", "hand", "leg", "knee", "foot" }

local function sides(list, out)
    for _, part in list do
        table.insert(out, part .. "_r")
        table.insert(out, part .. "_l")
    end
    return out
end

local skin_parts, cloth_parts = {}, {} -- outfit -> { of men, of women }
for outfit, both in BARE do
    skin_parts[outfit], cloth_parts[outfit] = {}, {}
    for i, bare in both do
        local limbs = {}
        for _, part in LIMBS do
            if not table.find(bare, part) then
                table.insert(limbs, part)
            end
        end
        skin_parts[outfit][i], cloth_parts[outfit][i] = sides(bare, {}), sides(limbs, { "hips", "belly", "torso" })
    end
end

-- A look is kept as a short text, its rows in order: "1.2.3.1.4.2.0".
function M.code(look)
    local out = {}
    for i, row in M.ROWS do
        out[i] = look[row.id]
    end
    return table.concat(out, ".")
end

local read = {} -- text -> look, so that nobody reads the same one twice
M.FIRST = "1.2.3.1.1.3.0"
function M.read(text)
    local look = text and read[text]
    if look then
        return look
    end
    look = {}
    local words = string.split(text or "", ".")
    if #words ~= #M.ROWS then
        words = string.split(M.FIRST, ".") -- (one of the eight characters there were before)
    end
    for i, row in M.ROWS do
        look[row.id] = math.clamp(math.floor(tonumber(words[i]) or row.from), row.from, row.from + row.n - 1)
    end
    if look.sex == 2 then
        look.beard = 0
    end
    table.freeze(look)
    read[text or ""] = look
    return look
end

-- The same look with one row changed.
function M.with(look, id, value)
    look = table.clone(look)
    look[id] = value
    return M.read(M.code(look))
end

-- What a row is set to, in a word: "Ponytail", or "3 of 9" where there is only the colour itself.
function M.word(look, row)
    local k = look[row.id] - row.from + 1
    return if row.names then row.names[k] else k .. " of " .. row.n
end

-- A look in a few words: "Long hair, full beard".
function M.about(look)
    local hair = M.word(look, M.ROWS[5])
    local text = if look.hair == 0 then "Bald" elseif string.find("Side part Curls Braid Ponytail Topknot Two braids Mohawk Waves", hair, 1, true) then hair else hair .. " hair"
    local beard = M.word(look, M.ROWS[7])
    if look.beard > 0 then
        text ..= ", " .. string.lower(beard) .. (if look.beard > 2 then " beard" else "")
    end
    return text
end

-- Any look at all.
function M.any(chance)
    local look = {}
    for _, row in M.ROWS do
        look[row.id] = row.from + math.floor(chance() * row.n * 0.9999)
    end
    if chance() < 0.4 then
        look.beard = 0
    end
    return M.read(M.code(look))
end

-- Under a piece of armour that shows there are slim plain clothes (pe_under), or wide ones would poke through it.
local UNDER = {
    [2] = sides({ "arm" }, { "belly", "torso" }), [3] = sides({ "leg", "knee" }, { "hips" }), [4] = sides({ "foot" }, {}),
}
local GONE = { [2] = sides({ "barearm" }, {}), [3] = sides({ "bareleg" }, {}), [4] = sides({ "barefoot" }, {}) }

-- Draws the body, all but the head, in its clothes on somebody whose rig has the parts of "player".
-- `void`: as an after-image is. `armour`: the pieces that show, { head, chest, legs, boots }.
function M.body(id, look, outfit, void, armour)
    outfit = if BARE[outfit] then outfit else M.USUAL
    local sex = if void then 1 else look.sex
    local build = if void then 2 else look.build
    game.set_model(id, nil) -- (single parts stay until then)
    game.set_model(id, "pe_none")
    game.set_model(id, if void then `pe_{outfit}_void` else `pe_{outfit}_{if sex == 2 then "f" else "m"}{build}`, { parts = cloth_parts[outfit][sex] })
    game.set_model(id, if void then "pe_skin_void_2" else `pe_skin_{look.skin}_{build}`, { parts = skin_parts[outfit][sex] })
    for i, parts in UNDER do
        if armour and armour[i] then
            game.set_model(id, if void then "pe_under_void" else "pe_under", { parts = parts })
            game.set_model(id, nil, { parts = GONE[i] })
        end
    end
end

-- The head and all on it, as gear.show carries it: part -> { model, how }. A helmet hides the hair, but not what hangs down;
-- with a crown all of it shows. What hangs down in front lies on a breastplate (`plate`), not in it.
local heads = {} -- look -> what M.head answered, for this is asked every tick
local FORWARD = { b4 = 0.03, b5 = 0.055, l8 = 0.055, l10 = 0.055 }
function M.head(look, helmet, void, plate)
    helmet = helmet ~= nil and helmet ~= "harrow_crown"
    local key = (if void then "void" else "") .. (if helmet then "helmet" else "") .. (if plate then "plate" else "")
    local known = heads[look] or {}
    if known[key] then
        return known[key]
    end
    local sex = if look.sex == 2 then "f" else "m"
    local out = {}
    local function put(part, model, piece)
        if FIT[piece] then -- (a style without anything there has no piece)
            local at = FIT[piece]
            if plate and FORWARD[piece] then
                out[part] = { model .. "--" .. piece, { offset = { at[1] + FORWARD[piece], at[2], at[3] } }, "plate" }
            else
                out[part] = { model .. "--" .. piece, { offset = at } }
            end
        end
    end
    local shade = "pe_hair_" .. (if void then "void" else look.shade)
    put("face", if void then "pe_head_void" else `pe_head_{look.skin}{sex}`, sex .. (if void then 1 else look.face))
    if not helmet then
        put("hair", shade .. (if look.hair > 8 then "i" else "h"), "h" .. look.hair)
    end
    put("locks", shade .. "l", "l" .. look.hair)
    if not void then
        put("beard", shade .. "b", "b" .. look.beard)
    end
    known[key], heads[look] = out, known
    return out
end

-- Who each player is right now: { look, outfit }. Set by the game when they come in or change clothes.
local now = {}

local function of(p)
    return now[p] or { look = M.read(nil), outfit = M.USUAL }
end

local forms = {} -- player -> the model drawn in place of their body (see M.form)
local function draw(p, q)
    if forms[p] then
        game.set_model(p, nil)
        game.set_model(p, forms[p])
    else
        M.body(p, q.look, q.outfit, false, q.armour)
    end
end

function M.look(p)
    return of(p).look
end

function M.outfit(p)
    return of(p).outfit
end

-- Something else drawn in place of the whole body, or nil: for a spell that makes one thing of somebody (combat.luau,
-- `form`). The body still moves as a person's. The model needs the part names of "player" (as pe_none has them).
function M.form(p, model)
    forms[p] = model
    if model then
        M.own_body(p)
    end
end

function M.formed(p)
    return forms[p] ~= nil
end

-- Their own body, after something else had them in another (a suit, a spell), or in new clothes.
function M.own_body(p)
    local q = of(p)
    game.set_prop(p, "clothes", q.outfit)
    game.rig(p, "player")
    draw(p, q)
end

-- The armour that shows on them, whenever it may have changed.
function M.cover(p, armour)
    local q = of(p)
    local was = q.armour or {}
    if (was[2] == nil) == (armour[2] == nil) and (was[3] == nil) == (armour[3] == nil) and (was[4] == nil) == (armour[4] == nil) then
        return
    end
    q.armour = armour
    now[p] = q
    local e = game.entity(p)
    if e and e.rig == "player" then
        draw(p, q)
    end
end

-- Other clothes, on whatever body they are in now.
function M.wear(p, outfit)
    local q = of(p)
    outfit = if BARE[outfit] then outfit else M.USUAL
    if q.outfit ~= outfit then
        now[p] = { look = q.look, outfit = outfit, armour = q.armour }
        game.set_prop(p, "clothes", outfit)
        local e = game.entity(p)
        if e and e.rig == "player" then
            draw(p, now[p])
        end
    end
end

function M.be(p, look, outfit)
    now[p] = { look = look, outfit = if BARE[outfit] then outfit else M.USUAL }
    M.own_body(p)
end

-- The arm they see in first person.
function M.arm(p)
    local q = of(p)
    return `pe_arm_{q.look.skin}--{q.outfit}`
end

-- When a player leaves.
function M.forget(p)
    now[p], forms[p] = nil, nil
end

-- Is this the body of a person (so it has a person's moves and wears
-- armour)? A player without a rig of their own is one.
local PERSON = { player = true, person_dark = true, person_bolt = true }
function M.is_person(rig)
    return rig == nil or PERSON[rig] == true
end

return M
