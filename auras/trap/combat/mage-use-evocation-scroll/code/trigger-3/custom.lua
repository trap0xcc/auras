-- A Minor Evocation scroll, while you carry one (a mage can read it from level 1). None: hidden, so
-- its grey placeholder shows.
return function(allstates)
    local id = (C_Item.GetItemCount(213564) or 0) > 0 and 213564 or nil

    return require("action-icon").item(allstates, aura_env.button, id, true)
end
