-- A Combat potion's icon: the best potion of its line you carry (Use Health Potion: healing, Use
-- Mana Potion: mana). The potion changes with your level and bags. None carried: greyed, the potion
-- its low-stock reminder (Pots, Mana Pots) asks for.
return function(allstates)
    local mana = aura_env.id:find("Mana") ~= nil
    local line, potions = mana and "mana" or "healing", require("potion-tiers")
    local level = UnitLevel("player")
    local _, id = require("tiers").bestCarried(potions.lines[line], level)
    local th = require("stock").read(require("settings").config(mana and "General - Mana Pots" or "General - Pots"))
    local _, _, _, wanted = potions.count(line, level, th.grace, th.tier)

    return require("action-icon").item(allstates, aura_env.button, id, true, wanted)
end
