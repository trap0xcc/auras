-- The best Healthstone you carry, whoever made it (any class carries one a warlock hands out). Its
-- cooldown is its own, apart from the potions'. None: hidden, so its grey placeholder shows.
return function(allstates)
    return require("action-icon").item(allstates, aura_env.button, (require("healthstones").carried()), true)
end
