require("secure-button").attachTo(aura_env, "intBuffButton", {
    -- On you only, whoever is targeted (the bar macro ArcaneInt-Trap is the one that buffs others).
    macro = "/cast [@player] Arcane Intellect",
    -- The tooltip is for the highest rank you have learned (the first if none).
    tooltipSpell = function()
        local spells = require("mage-spells")

        return spells.intellect[math.max(1, spells.best(spells.intellect))].spells[1]
    end,
    hideInCombat = true,
})
