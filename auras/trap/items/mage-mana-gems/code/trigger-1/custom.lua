return function(allstates)
    local spells, state, button = require("mage-spells"), require("single-state"), require("secure-attribute")
    local count, name, icon, rank, item = spells.count(spells.gems)

    -- The reminder is for the best gem you have learned, and only while you do not carry one.
    if rank == 0 or count > 0 then
        button.set(aura_env.manaGemButton, "macrotext", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.manaGemButton, "macrotext", "/cast " .. spells.gems[rank].cast)

    return state.show(allstates, { itemId = item, name = name, icon = icon or false })
end
