return function(allstates, event)
    local stock = require("stock")

    -- Find the highest learned bandage recipe: at first, and again when your spells or the First Aid
    -- window change (not on every bag change; a recipe found earlier is kept if the game stops answering).
    -- The recipes come from the library, not the init action, which may run after this trigger.
    local bandages = require("bandages")

    if not aura_env.bandageID or (event ~= "BAG_UPDATE_DELAYED" and event ~= "PLAYER_UPDATE_RESTING"
            and event ~= "GET_ITEM_INFO_RECEIVED" and event ~= "PLAYER_REGEN_ENABLED") then
        for i = #bandages.tiers, 1, -1 do
            local tier = bandages.tiers[i]
            local recipe = C_TradeSkillUI.GetRecipeInfo(tier.recipe)

            if recipe and recipe.learned then
                aura_env.bandageID = tier.ids[1]
                aura_env.bandageSpellID = tier.recipe
                break
            end
        end
    end

    local btn = aura_env.bandageButton
    local skill = bandages.skill()

    -- Bandages in tiers by the First Aid skill each needs, like any tiered reminder: the best you can
    -- use counts, with the tier before it for a while (grace, in skill points), and "Tier to stock"
    -- picks a cheaper one. The best is capped at the best recipe you have learned, so an untrained
    -- bandage is never asked for. The recipe list may say nothing until the First Aid window has been
    -- opened since login (seen 2026-12-10); till then the skill alone decides.
    local th = stock.read(require("aura-settings").config(aura_env.id))
    local learned = aura_env.bandageID and bandages.level(aura_env.bandageID)
    local count, name, icon, id, note

    if skill > 0 then
        local reach = learned and math.min(skill, learned) or skill

        count, name, icon, id, note = require("tiers").counted(bandages.tiers, reach, th.grace, 300, th.tier)
    end

    -- No First Aid, or no bandage it can use yet.
    if not name then
        aura_env.bandageNeed = 0

        if btn then
            btn:EnableMouse(false)
        end

        return stock.hide(allstates)
    end

    -- The thresholds are final once the update knows the item's stack (the maximum is whole stacks).
    local changed = stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })

    -- Crafting (the best learned recipe) is offered only below the in-town minimum and outside combat; a
    -- click makes enough to reach the maximum (the click handler in the init action reads this).
    local craftable = aura_env.bandageID ~= nil

    aura_env.bandageNeed = craftable and count < th.town and th.max - count or 0

    if btn then
        btn:EnableMouse(craftable and count < th.town and not InCombatLockdown())
    end

    return changed
end
