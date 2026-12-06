return function(allstates)
    local scrolls, group, player = require("scroll-tiers"), require("group-config"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    -- The imbue you prefer comes first; any other scroll that suits the weapon in your hands is offered
    -- when you do not carry it. (The setting sits in an option group, so its value is one level down.)
    local kind = player.weaponKind(16)
    local tier, id, line, preferred = scrolls.pick(group.flatten(aura_env.config).imbue, UnitLevel("player"), kind)
    local has, enchant = player.weaponEnchant()

    -- Wanted when a scroll that suits the weapon is carried and the weapon does not have it: the preferred
    -- imbue replaces another imbue, a stand-in is only for a weapon with no imbue at all.
    local wanted = tier and kind and (preferred
        and not (has and (enchant == nil or scrolls.isImbue(line, enchant)))
        or not has)

    if not wanted then
        button.set(aura_env.imbueButton, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.imbueButton, "target-slot", 16)
    button.set(aura_env.imbueButton, "item", tier.name)

    return state.show(allstates, { itemId = id, name = tier.name, icon = items.icon(id, tier.icon) or false })
end
