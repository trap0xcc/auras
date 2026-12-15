return function(allstates)
    local crafts, player = require("craft-tiers"), require("player-state")
    local items, state, button = require("item-info"), require("single-state"), require("secure-attribute")
    local id
    --@debug@
    local why = "turned off"
    --@end-debug@
    -- Off ("Offer a campfire and camp item"): nothing is offered.
    local offer = require("settings").get("camp.offer")

    if offer and not player.hasBuff("Campfire Nearby") then
        -- No campfire: offer the best kit you carry.
        local kit = crafts.bestInBags(crafts.campfire)

        id = kit and player.itemReady(kit) and kit
        --@debug@
        why = not kit and "no campfire nearby and no campfire kit in the bags" or "the campfire kit is on cooldown"
        --@end-debug@
    elseif offer then
        -- A campfire is burning: the camp item you chose, else any other you carry.
        local kings = player.hasBuff("Blessing of Kings")
        local usable = {}

        for _, candidate in ipairs(crafts.carriedCamp()) do
            -- The Fish Bowl does not stack with Blessing of Kings.
            if player.itemReady(candidate) and not (kings and crafts.isFishBowl(candidate)) then
                usable[#usable + 1] = candidate
            end
        end

        local function usableItem(item)
            for _, candidate in ipairs(usable) do
                if candidate == item then
                    return item
                end
            end
        end

        -- Not carried or not ready: keep the same random pick while it stays usable.
        id = usableItem(crafts.bestInBags(crafts.campLine(require("aura-settings").config(aura_env.id).camp)))
            or usableItem(aura_env.campPick) or (#usable > 0 and usable[math.random(#usable)] or nil)
        aura_env.campPick = id
        --@debug@
        why = "no camp item that is carried and ready"
        --@end-debug@
    end

    --@debug@
    local decision = id and ("offer " .. id) or ("hidden: " .. why)

    if aura_env.campDecision ~= decision then
        aura_env.campDecision = decision
        require("log").print("camp-item", decision)
    end
    --@end-debug@

    if not id then
        button.set(aura_env.campButton, "macrotext", nil)

        return state.hide(allstates)
    end

    local name = items.name(id)

    button.set(aura_env.campButton, "macrotext", "/use " .. (name or ("item:" .. id)))

    return state.show(allstates, { itemId = id, name = name or false, icon = items.icon(id) or false })
end
