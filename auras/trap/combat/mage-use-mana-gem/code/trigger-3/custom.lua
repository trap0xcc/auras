return function(allstates)
    local spells = require("mage-spells")
    local best = spells.best(spells.gems)
    local id

    -- The best gem you carry, of the ranks you have learned.
    for rank = best, 1, -1 do
        if (C_Item.GetItemCount(spells.gems[rank].item) or 0) > 0 then
            id = spells.gems[rank].item

            break
        end
    end

    -- No gem: greyed, the gem you would conjure (as the reminder to conjure one).
    return require("action-icon").item(allstates, aura_env.button, id, true, spells.gems[best > 0 and best or 1].item)
end
