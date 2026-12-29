-- Long work in small pieces, a little each tick. A script may run only so long
-- in one tick, and the engine cuts off a call that runs longer: on a busy
-- computer (a rented server) that happens to work that is quick elsewhere.
-- Here such a piece starts again on the next tick, so the work always ends.
-- world: none
local M = {}
local works = {} -- what is being done, each a function(): is there more to do?

local SPARE = 15 -- ms of a tick left for everything else
local TRIES = 6 -- then the rest goes on without this piece
M.QUICK = 30 -- ms of a tick for work that nobody plays beside

-- Run the pieces in order. Each is a function(breathe) that calls breathe()
-- now and then, and may run again from its start: it must not mind that.
-- breathe(true) always waits for the next tick. on() says whether the work is
-- still wanted; the first piece starts on the next tick. ms: how much of each
-- tick to use (10 unless given).
function M.run(on, pieces, ms)
    local mine = ms or 10
    local i, tries = 1, 0
    local job, began = nil, 0
    local function full()
        return game.clock() - began > mine or game.time_left() < SPARE
    end
    local function breathe(wait)
        if wait or full() then
            coroutine.yield()
        end
    end
    local function go()
        if not on() or not pieces[i] then
            return false
        end
        began = game.clock()
        repeat
            if not job or coroutine.status(job) == "dead" then -- (dead: cut off last time)
                tries += 1
                if tries > TRIES then
                    i, tries, job = i + 1, 0, nil
                    return true
                end
                job = coroutine.create(pieces[i])
            end
            local ok, err = coroutine.resume(job, breathe)
            if not ok then
                if not string.find(tostring(err), "script time is up", 1, true) then
                    i, tries, job = i + 1, 0, nil -- a mistake in the piece: again would not help
                    error(err)
                end
                return true
            elseif coroutine.status(job) ~= "dead" then
                return true
            end
            i, tries, job = i + 1, 0, nil
        until not pieces[i] or not on() or full()
        return true
    end
    table.insert(works, go)
end

-- (Not game.after: what a script asked for that way is lost if it is cut off
-- before it can ask again.)
game.on("tick", function()
    for i = #works, 1, -1 do
        if not works[i]() then
            table.remove(works, i)
        end
    end
end)

return M
