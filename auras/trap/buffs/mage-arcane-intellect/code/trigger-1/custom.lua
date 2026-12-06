return function(allstates)
    local spells, player, state = require("mage-spells"), require("player-state"), require("single-state")
    local best = spells.best(spells.intellect)

    -- Nothing to cast until you have learned the first rank.
    if best == 0 then
        return state.hide(allstates)
    end

    -- The highest rank of the buff you have up. If some Arcane Intellect is up but none of the ranks is
    -- recognised, take it to be the best you can cast, so the reminder never nags for nothing.
    local up = 0

    for rank, entry in ipairs(spells.intellect) do
        if C_UnitAuras.GetPlayerAuraBySpellID(entry.spells[1]) then
            up = rank
        end
    end

    -- Another mage's Arcane Brilliance (the group version) is the same buff: nothing to add.
    if up == 0 and (player.hasBuff("Arcane Intellect") or player.hasBuff("Arcane Brilliance")
        or C_UnitAuras.GetPlayerAuraBySpellID(23028)) then
        up = best
    end

    -- Wanted when it is missing, or a lower rank than the one you could cast.
    if up >= best then
        return state.hide(allstates)
    end

    local spell = spells.intellect[best].spells[1]

    return state.show(allstates, { spellId = spell, name = "Arcane Intellect", icon = C_Spell.GetSpellTexture(spell) or false })
end
