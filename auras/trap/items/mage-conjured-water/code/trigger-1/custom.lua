return function(allstates)
    local config = require("settings").config(aura_env.id)
    local stock, conjured = require("stock"), require("conjured")
    local level = UnitLevel("player")
    local plan = conjured.plan("water", conjured.setting(config, "water"), level)
    local button = aura_env.button

    if not plan then
        if button and not InCombatLockdown() then
            button:EnableMouse(false)
        end

        return stock.hide(allstates)
    end

    local th = stock.read(config, plan.item)
    local count, note = conjured.stock("water", plan, level)

    -- Casting the spell makes more, so only offer the click when there is room for more. The rank
    -- cast is the one that counts (see conjured), not always the newest.
    if button and not InCombatLockdown() then
        require("secure-attribute").set(button, "macrotext", "/cast " .. plan.spell)
        button:EnableMouse(count < th.max)
    end

    -- `made`: conjured, not bought, so it stays off the shopping list.
    return stock.update(allstates, th, count, stock.inTown(), plan.name, plan.icon,
        { itemId = plan.item, made = true, note = note })
end
