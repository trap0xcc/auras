-- A rogue's poison buff for one hand (the aura's name says which): wanted when you carry a poison you
-- can use, the hand holds a weapon, and no poison is on it yet. The poison you chose for that hand
-- comes first; another one you carry is offered when you do not carry it.
return function(allstates)
    local poisons, player = require("poison-tiers"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local slot = aura_env.id:find("Off Hand", 1, true) and 17 or 16
    local config = require("aura-settings").config(aura_env.id)
    local tier, id = poisons.pick(config.poison, UnitLevel("player"))

    if not poisons.suits() or not tier or not config.offer or not GetInventoryItemID("player", slot) or player.slotHasLine(slot, poisons.tooltip) then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "target-slot", slot)
    button.set(aura_env.button, "item", "item:" .. id)

    return state.show(allstates, { itemId = id, name = tier.name, icon = items.icon(id, tier.icon) or false })
end
