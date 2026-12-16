return function(allstates)
    local stones, state, button = require("healthstones"), require("single-state"), require("secure-attribute")
    local best = stones.best()

    -- The reminder is only while you carry no stone of the best rank you know, or a better one
    -- (another warlock's). A cast needs a Soul Shard; that has its own reminder.
    if best == 0 or stones.carried(best) then
        button.set(aura_env.button, "macrotext", nil)

        return state.hide(allstates)
    end

    local rank = stones.ranks[best]

    button.set(aura_env.button, "macrotext", "/cast " .. rank.cast)

    return state.show(allstates, {
        itemId = rank.items[1], name = rank.name, icon = require("item-info").icon(rank.items[1], stones.icon) or false,
    })
end
