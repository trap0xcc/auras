return function(allstates)
    local tiers, potions = require("tiers"), require("potion-tiers")
    local level = UnitLevel("player")
    local _, id = tiers.bestCarried(potions.lines.mana, level)

    -- The potion changes with your level and bags. None carried: greyed, the potion the "Mana Pots"
    -- reminder asks for.
    local th = require("stock").read(require("settings").config("General - Mana Pots"))
    local _, _, _, wanted = potions.count("mana", level, th.grace, th.tier)

    return require("action-icon").item(allstates, aura_env.button, id, true, wanted)
end
