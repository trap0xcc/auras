return function(allstates)
    local tiers, potions = require("tiers"), require("potion-tiers")
    local _, id = tiers.bestCarried(potions.lines.healing, UnitLevel("player"))
    local action = require("action-icon")

    -- The potion changes with your level and bags, so its cooldown is checked here.
    return action.item(allstates, aura_env.button, id, id and not action.itemReady(allstates, id), true)
end
