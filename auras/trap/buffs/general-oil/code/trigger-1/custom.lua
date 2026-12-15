return function(allstates)
    local oils, player = require("oil-tiers"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local slot = 16 -- a mage's off hand holds an orb or a shield, which take no oil
    -- The oil you prefer comes first; another oil you carry is offered when you do not carry it.
    local tier, id = oils.pick(require("aura-settings").config(aura_env.id).oil, UnitLevel("player"))

    -- Wanted when you carry an oil you can use, hold a weapon, and no oil is on it yet (an imbue does not
    -- count: oils sit beside imbues, but not beside each other).
    if not tier or not require("settings").get("oil.offer") or not GetInventoryItemID("player", slot) or player.slotHasLine(slot, oils.tooltip) then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "target-slot", slot)

    -- Use up a started oil before opening a full one: the click goes to the copy in your bags with the
    -- fewest charges left (a bag and slot), or to the item by id if that copy cannot be found.
    local bag, where = player.fewestCharges(id)

    button.set(aura_env.button, "item", bag and (bag .. " " .. where) or ("item:" .. id))

    -- The tooltip is the oil's own; `charges` lets it add what one use costs (see restock-tip).
    require("restock-tip").install()

    return state.show(allstates, {
        itemId = id, name = tier.name, icon = items.icon(id, tier.icon) or false, charges = oils.charges(id),
    })
end
