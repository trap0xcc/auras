return function(allstates)
    local spells, player = require("mage-spells"), require("player-state")
    local state, button = require("single-state"), require("secure-attribute")
    local armor = spells.armor(require("aura-settings").config(aura_env.id).armor)
    local rank = armor.ranks[spells.best(armor.ranks)]

    -- Remind only for an armor you have learned, and only while its buff is missing or running out.
    if not rank or player.hasBuff(rank.name) and not player.runningOut(rank.name) then
        button.set(aura_env.button, "macrotext", nil)

        return state.hide(allstates)
    end

    local spellId = rank.spells[1]

    button.set(aura_env.button, "macrotext", "/cast " .. rank.name)

    return state.show(allstates, { spellId = spellId, name = rank.name, icon = C_Spell.GetSpellTexture(spellId) or false })
end
