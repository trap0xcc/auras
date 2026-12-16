return function(allstates)
    local spells, state, button = require("mage-spells"), require("single-state"), require("secure-attribute")
    local tiers, level = require("tiers"), UnitLevel("player")

    -- The gems you have learned, and the one "Tier to stock" asks for: the best (the default), or
    -- one a step or more below it.
    local line = spells.line(spells.gems)
    local choice = require("aura-settings").config(aura_env.id).tier
    local pick = line[tiers.choiceTier(line, level, choice or 1) or 0]
    local carried = 0

    -- That gem or a better one you carry will do.
    for i = pick and pick.rank or 1, #spells.gems do
        carried = carried + (C_Item.GetItemCount(spells.gems[i].item) or 0)
    end

    -- The reminder is only while you carry none.
    if not pick or carried > 0 then
        button.set(aura_env.button, "macrotext", nil)

        return state.hide(allstates)
    end

    local gem = spells.gems[pick.rank]

    button.set(aura_env.button, "macrotext", "/cast " .. gem.cast)

    -- The line goes in the state for the right-click menu (tier-menu), as stock.update does.
    return state.show(allstates, {
        itemId = gem.item, name = gem.name, icon = require("item-info").icon(gem.item, gem.icon) or false,
        tierLine = line, tierValue = level, tierTop = 60,
    })
end
