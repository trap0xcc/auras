return function(allstates)
    local stones, player = require("stone-tiers"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local level = UnitLevel("player")

    -- The main hand first, then the off hand: wanted when the hand holds a weapon a stone goes on, you
    -- carry a stone of its line that you can use, and nothing temporary is on it yet (a stone, a
    -- poison or an oil: a stone would replace it).
    if require("settings").get("stone.offer") then
        for _, slot in ipairs({ 16, 17 }) do
            local line = stones.line(slot)
            local tier, id

            if line then
                tier, id = require("tiers").bestCarried(line, level)
            end

            if tier and not player.slotHasLine(slot, stones.tooltip) then
                button.set(aura_env.button, "target-slot", slot)
                button.set(aura_env.button, "item", "item:" .. id)

                return state.show(allstates, { itemId = id, name = tier.name, icon = items.icon(id, tier.icon) or false })
            end
        end
    end

    button.set(aura_env.button, "item", nil)

    return state.hide(allstates)
end
