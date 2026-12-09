-- Elixir number 4 that you carry, can use, and whose bonus is not on you (see consumable-lines).
return function(allstates)
    local lines, items = require("consumable-lines"), require("item-info")
    local state, button = require("single-state"), require("secure-attribute")
    -- Off ("Offer elixirs and scrolls you carry"): nothing is offered.
    local id = require("settings").get("elixirs.offer") and lines.offers("elixir", UnitLevel("player"))[4]

    if not id then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "item", "item:" .. id)

    return state.show(allstates, { itemId = id, name = items.name(id) or false, icon = items.icon(id) or false })
end
