return function(allstates)
    local id = require("bandages").pick()
    local action = require("action-icon")

    -- The bandage changes with your skill and bags, so its cooldown is checked here. It goes to a
    -- friendly target, else to you (the game's Auto Self Cast).
    return action.item(allstates, aura_env.button, id, id and not action.itemReady(allstates, id), true)
end
