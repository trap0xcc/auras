-- The Elixir and Scroll icons: "General - Elixir 3" offers the third elixir that you carry, can use,
-- and whose bonus is not on you (see consumable-lines). The kind and the number come from the aura's
-- name, so the eight icons carry the same code (and the export string holds it once).
return function(allstates)
    local lines, items = require("consumable-lines"), require("item-info")
    local state, button = require("single-state"), require("secure-attribute")
    local kind, n = aura_env.id:match("(%a+) (%d+)$")
    -- Off ("Offer elixirs and scrolls you carry"): nothing is offered.
    local id = require("settings").get("elixirs.offer") and lines.offers(kind:lower(), UnitLevel("player"))[tonumber(n)]

    if not id then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "item", "item:" .. id)

    return state.show(allstates, { itemId = id, name = items.name(id) or false, icon = items.icon(id) or false })
end
