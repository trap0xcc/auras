return function(allstates)
    local lines = require("consumable-lines")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local line = lines.chosen(require("aura-settings").config(aura_env.id))
    local tier, id

    -- Wanted when a line is chosen, none of its bonuses is on you, and you carry one you can use.
    if line and require("settings").get("flask.offer") and not lines.bonusUp(line) then
        tier, id = lines.pick(line, UnitLevel("player"))
    end

    if not tier then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "item", "item:" .. id)

    return state.show(allstates, { itemId = id, name = items.name(id) or false, icon = items.icon(id) or false })
end
