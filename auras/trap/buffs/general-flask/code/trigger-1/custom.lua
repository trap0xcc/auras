return function(allstates)
    local lines, group = require("consumable-lines"), require("group-config")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local line = lines.chosen(group.flatten(aura_env.config))
    local tier, id

    -- Wanted when a line is chosen, none of its bonuses is on you, and you carry one you can use.
    if line and not lines.bonusUp(line) then
        tier, id = lines.pick(line, UnitLevel("player"))
    end

    if not tier then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "item", "item:" .. id)

    return state.show(allstates, { itemId = id, name = items.name(id) or false, icon = items.icon(id) or false })
end
