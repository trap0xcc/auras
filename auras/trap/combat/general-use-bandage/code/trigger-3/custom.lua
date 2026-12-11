return function(allstates)
    -- The bandage changes with your skill and bags. It goes to a friendly target, else to you (the
    -- game's Auto Self Cast). None carried: hidden, so its grey placeholder shows.
    return require("action-icon").item(allstates, aura_env.button, require("bandages").pick(), true)
end
