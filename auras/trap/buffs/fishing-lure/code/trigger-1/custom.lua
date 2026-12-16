return function(allstates)
    local lures, player = require("lure-tiers"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local slot = 16
    local tier, id = lures.pick(lures.rank())

    -- Wanted while a fishing pole is in your hand with no lure on it, and you carry a lure your skill
    -- can use: the best of them. A lure is the pole's temporary enchant, which the game's own enchant
    -- call reports for the main hand.
    if not tier or not lures.poleEquipped() or player.weaponEnchant() then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "target-slot", slot)
    button.set(aura_env.button, "item", "item:" .. id)

    return state.show(allstates, { itemId = id, name = tier.name, icon = items.icon(id, tier.icon) or false })
end
