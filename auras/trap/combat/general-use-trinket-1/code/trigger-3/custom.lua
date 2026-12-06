-- The trinket in slot 1, if it has something to use.
return function(allstates)
    return require("action-icon").item(allstates, aura_env.button, require("player-state").onUse(13))
end
