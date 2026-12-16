-- The Cozy Sleeping Bag, out of town: offered while you carry it, it is off cooldown, and its
-- buff (Well-Rested, a bonus to experience after resting in the bag a minute) is short of its three
-- stacks; and, if asked, only by a campfire; never inside a dungeon or raid. A click unrolls it.
return function(allstates)
    local player, items, settings = require("player-state"), require("item-info"), require("settings")
    local state, button = require("single-state"), require("secure-attribute")
    local id = 211527
    local carried, ready = C_Item.GetItemCount(id) > 0, player.itemReady(id)
    local stacks = player.buffStacks("Well-Rested") or 0
    local fire = not settings.get("sleeping.campfire") or player.hasBuff("Campfire Nearby")
    local _, kind = IsInInstance()
    local inside = kind == "party" or kind == "raid"
    local wanted = carried and ready and stacks < 3 and fire and not inside

    --@debug@
    local decision = wanted and "offer" or ("hidden:" .. (carried and "" or " not carried")
        .. (ready and "" or " on cooldown") .. (stacks < 3 and "" or " 3 stacks") .. (fire and "" or " no campfire") .. (inside and " in an instance" or ""))

    if aura_env.decision ~= decision then
        aura_env.decision = decision
        require("log").print("sleeping-bag", decision)
    end
    --@end-debug@

    if not wanted then
        button.set(aura_env.button, "macrotext", nil)

        return state.hide(allstates)
    end

    local name = items.name(id)

    button.set(aura_env.button, "macrotext", "/use " .. (name or ("item:" .. id)))

    return state.show(allstates, { itemId = id, name = name or false, icon = items.icon(id) or false })
end
