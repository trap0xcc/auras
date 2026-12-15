-- The Cozy Sleeping Bag (a quest reward, not a consumable) is missing from your bags: left in the
-- bank, or destroyed. Only for a character that has carried it (noted in this aura's saved data,
-- by name), so one that never did the quest is not nagged. It cannot be bought, so it stays off the
-- shopping list.
return function(allstates)
    local stock, settings = require("stock"), require("settings")
    local count, name, icon, id = stock.items({ 211527 })
    local me = settings.me()

    aura_env.saved = type(aura_env.saved) == "table" and aura_env.saved or {}

    if count > 0 then
        aura_env.saved[me] = true
    end

    if not aura_env.saved[me] then
        return stock.hide(allstates)
    end

    local th = stock.read({ enabled = require("aura-settings").config(aura_env.id).enabled, rate = 1, urgent = 0, supply = 0 })

    return stock.update(allstates, th, count, true, name, icon, { itemId = id, made = true })
end
