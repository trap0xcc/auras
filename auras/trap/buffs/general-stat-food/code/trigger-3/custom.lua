return function(allstates)
    local foods = require("food-tiers")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    -- The stat is picked once, on the Buff Food aura.
    local id = require("settings").get("food.offer")
        and foods.bestInBags(require("aura-settings").config("General - Buff Food").stat, UnitLevel("player"))

    -- Nothing to eat: nothing to show, and no click to offer.
    if not id then
        button.set(aura_env.button, "macrotext", nil)

        return state.hide(allstates)
    end

    local name = items.name(id)

    button.set(aura_env.button, "macrotext", "/use " .. (name or ("item:" .. id)))

    return state.show(allstates, { itemId = id, name = name or false, icon = items.icon(id) or false })
end
