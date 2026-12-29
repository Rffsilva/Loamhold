-- What happened to this land: pages of an old diary. They are found one after
-- the other in ruins and dead cities, whichever comes first, so that the story
-- is always told in order; the last lies under the Loam Heart.
-- world: none

local sound = require("sound")
local saves = require("saves")
local M = {}

M.PAGES = {
    { "The first post", "We came over the hills with nine carts. The ground here is black and good, so we named the place for it.\n\nIvo put in the first post. Nobody will ever move us from here, he said, and we all shook his hand on it." },
    { "The oak", "Ivo died on the third day of the harvest. A fall from the barn, nothing more.\n\nWe laid him under the big oak, in his long coat with the wooden button. He is the first of us to die here." },
    { "Open ground", "Wenna took flowers to the oak this morning. The earth was open.\n\nNo animal did it. It was opened from below." },
    { "A visitor", "He came to the door last night, in the same coat. He was black as a burnt log, and light came out of the cracks in him.\n\nHe took the bread from the table and went. He did not know my name." },
    { "It is not only Ivo", "Nobody stays dead here. They lie a little while, and then they get up cold.\n\nThey go looking, and whatever they find they carry off." },
    { "Behind the mill", "I followed one of them. Behind the mill there is a tear in the air, and I looked through.\n\nThere are fields on the other side, and houses. They are our fields and our houses, with nothing in them at all." },
    { "Why they steal", "I understand it now. They think they still live. They want to fill their barns, as we do.\n\nBut nothing grows over there. So they come for ours." },
    { "The towns", "Harrowgate is lost, and the others after it. Those who fell in the night opened the gates from within.\n\nA few come back whole and warm, and leave a cold twin lying where they fell. I do not know why it is given to them." },
    { "Far in the north", "The oldest of them never comes through a gate. He holds them open.\n\nHe stands far in the north, so long that the land has grown over him, and he calls everyone home. If he could rest, I think they all could." },
    { "The wooden button", "Under the roots and the stone there was a long coat, and on it a wooden button.\n\nIt was Ivo, who put in the first post. He only kept his word: nobody would ever move us from here." },
}
local LAST = #M.PAGES

local host = {}
-- open(p): puts the screen up; hint(p, text, seconds); inside(p): in a world.
function M.setup(h)
    host = h
end

local shown = {} -- player -> the page they look at
local waiting = {} -- player -> a page to show once the chest is shut

local function has(p, k)
    return if k == LAST then saves.data(p, "page_last") == true else k <= (saves.data(p, "pages") or 0)
end

function M.count(p)
    local n = 0
    for k = 1, LAST do
        n += if has(p, k) then 1 else 0
    end
    return n
end

function M.draw(p)
    local list = {}
    local at = shown[p]
    for k, page in M.PAGES do
        table.insert(list, { t = if has(p, k) then k .. "  " .. page[1] else k .. "  ...", on = k == at, off = not has(p, k) })
    end
    game.ui_set(p, "pg_list", list)
    game.ui_set(p, "pg_count", M.count(p) .. " of " .. LAST .. " pages")
    local page = at and M.PAGES[at]
    game.ui_set(p, "pg_title", if page then page[1] else "No pages yet")
    game.ui_set(p, "pg_text", if page then page[2] else "Someone kept a diary here, long ago. Its pages lie in the chests of old ruins and in the dead cities.")
end

function M.open(p, k)
    if not k then
        for i = 1, LAST do
            k = if has(p, i) then i else k
        end
    end
    shown[p] = k
    M.draw(p)
    host.open(p)
    sound.to(p, "bag_open", 0.3)
end

function M.click(p, id)
    local k = tonumber(string.match(id, "(%d+)$"))
    if k and M.PAGES[k] and has(p, k) then
        shown[p] = k
        sound.to(p, "ui_click", 0.25)
    end
    M.draw(p)
end

-- One more page. `chest`: it lay in one that is open now, so it is shown when that is shut.
function M.find(p, chest)
    local n = (saves.data(p, "pages") or 0) + 1
    if n >= LAST then
        return
    end
    saves.set_data(p, "pages", n)
    if chest then
        waiting[p] = n
    else
        host.hint(p, "You found a page of an old diary. Esc, then Pages, to read it.", 8)
    end
end

function M.find_last(p)
    if saves.data(p, "page_last") ~= true then
        saves.set_data(p, "page_last", true)
        host.hint(p, "Something lies under the roots. Esc, then Pages, to read it.", 10)
    end
end

-- A chest was shut.
function M.shut(p)
    local n = waiting[p]
    waiting[p] = nil
    if n then
        game.after(0.35, function()
            if game.entity(p) and host.free(p) then
                M.open(p, n)
            end
        end)
    end
end

game.on("leave", function(p)
    shown[p], waiting[p] = nil, nil
end)

return M
