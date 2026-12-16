-- A Combat potion's icon: the best potion of its line you carry (Use Health Potion: healing, Use
-- Mana Potion: mana, a warrior's Use Rage Potion: rage), or a potion of one tier (Free Action,
-- Limited Invulnerability, Swiftness, a rogue's Thistle Tea: potion-tiers' fixed) whenever you
-- carry one; in water, out of combat, the Swiftness place's Swim Speed Potion (forPlace). The
-- potion changes with your level and bags. None carried: hidden, so its grey placeholder shows.
return function(allstates)
    local potions = require("potion-tiers")
    local name = aura_env.id:match("^.- %- Use (.+)$")
    local id

    if potions.fixed[name] then
        id = potions.carried(potions.forPlace(name, aura_env))
    else
        local line = potions.classLines[name] or name:find("Mana") and "mana" or "healing"

        id = select(2, require("tiers").bestCarried(potions.lines[line], UnitLevel("player")))
    end

    return require("action-icon").item(allstates, aura_env.button, id, true)
end
