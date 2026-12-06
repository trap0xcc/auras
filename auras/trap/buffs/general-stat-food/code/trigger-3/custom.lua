return function(allstates)
    local foods, group = require("food-tiers"), require("group-config")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    -- The stat is picked once, on the Buff Food aura.
    local id = foods.bestInBags(group.read("General - Buff Food").stat, UnitLevel("player"))

    -- Nothing to eat: nothing to show, and no click to offer.
    if not id then
        button.set(aura_env.foodBuffButton, "macrotext", nil)

        return state.hide(allstates)
    end

    local name = items.name(id)

    button.set(aura_env.foodBuffButton, "macrotext", "/use " .. (name or ("item:" .. id)))

    return state.show(allstates, { itemId = id, name = name or false, icon = items.icon(id) or false })
end
