return function(allstates, event)
    local stock = require("stock")

    -- Find the highest learned bandage recipe: at first, and again when your spells or the First Aid
    -- window change (not on every bag change; a recipe found earlier is kept if the game stops answering).
    if not aura_env.bandageID or (event ~= "BAG_UPDATE_DELAYED" and event ~= "PLAYER_UPDATE_RESTING"
            and event ~= "GET_ITEM_INFO_RECEIVED" and event ~= "PLAYER_REGEN_ENABLED") then
        for i = #aura_env.bandageRanks, 1, -1 do
            local rank = aura_env.bandageRanks[i]
            local recipe = C_TradeSkillUI.GetRecipeInfo(rank.spell)

            if recipe and recipe.learned then
                aura_env.bandageID = rank.item
                aura_env.bandageSpellID = rank.spell
                break
            end
        end
    end

    local btn = aura_env.bandageButton

    -- No bandage recipe has been discovered yet.
    if not aura_env.bandageID then
        aura_env.bandageNeed = 0

        if btn then
            btn:EnableMouse(false)
        end

        return stock.hide(allstates)
    end

    local th = stock.read(require("settings").config(aura_env.id), aura_env.bandageID)
    local count, name, icon, id = stock.items({ aura_env.bandageID })

    -- Crafting is offered only below the town stock and outside combat; a click makes enough to reach
    -- the maximum (the click handler in the init action reads this number).
    aura_env.bandageNeed = count < th.town and th.max - count or 0

    if btn then
        btn:EnableMouse(count < th.town and not InCombatLockdown())
    end

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id })
end
