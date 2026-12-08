return function(allstates)
    local spells, action = require("mage-spells"), require("action-icon")
    local id

    -- The best gem you carry, of the ranks you have learned.
    for rank = spells.best(spells.gems), 1, -1 do
        if (C_Item.GetItemCount(spells.gems[rank].item) or 0) > 0 then
            id = spells.gems[rank].item

            break
        end
    end

    -- The gem changes with what you have conjured, so its cooldown is checked here.
    return action.item(allstates, aura_env.button, id, id and not action.itemReady(allstates, id), true)
end
