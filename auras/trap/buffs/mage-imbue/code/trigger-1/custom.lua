return function(allstates)
    local scrolls, player = require("scroll-tiers"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    -- The imbue you prefer comes first; any other scroll that suits the weapon in your hands is offered
    -- when you do not carry it.
    local kind = player.weaponKind(16)
    local tier, id, line, preferred = scrolls.pick(require("aura-settings").config(aura_env.id).imbue, UnitLevel("player"), kind)
    local has, enchant = player.weaponEnchant()

    -- Wanted when a scroll that suits the weapon is carried and the weapon does not have it: the preferred
    -- imbue replaces another imbue, a stand-in is only for a weapon with no imbue at all.
    local wanted = tier and kind and require("settings").get("imbue.offer") and (preferred
        and not (has and (enchant == nil or scrolls.isImbue(line, enchant)))
        or not has)

    if not wanted then
        button.set(aura_env.button, "item", nil)

        return state.hide(allstates)
    end

    button.set(aura_env.button, "target-slot", 16)
    button.set(aura_env.button, "item", tier.name)

    return state.show(allstates, { itemId = id, name = tier.name, icon = items.icon(id, tier.icon) or false })
end
