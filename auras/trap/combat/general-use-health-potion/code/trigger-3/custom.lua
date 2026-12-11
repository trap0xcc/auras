return function(allstates)
    local tiers, potions = require("tiers"), require("potion-tiers")
    local level = UnitLevel("player")
    local _, id = tiers.bestCarried(potions.lines.healing, level)

    -- The potion changes with your level and bags. None carried: greyed, the potion the "Pots"
    -- reminder asks for.
    local th = require("stock").read(require("settings").config("General - Pots"))
    local _, _, _, wanted = potions.count("healing", level, th.grace, th.tier)

    return require("action-icon").item(allstates, aura_env.button, id, true, wanted)
end
