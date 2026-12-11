-- A Combat potion's icon: the best potion of its line you carry (Use Health Potion: healing, Use
-- Mana Potion: mana). The potion changes with your level and bags. None carried: hidden, so its grey
-- placeholder shows.
return function(allstates)
    local line = aura_env.id:find("Mana") and "mana" or "healing"
    local _, id = require("tiers").bestCarried(require("potion-tiers").lines[line], UnitLevel("player"))

    return require("action-icon").item(allstates, aura_env.button, id, true)
end
