-- A rogue's poison reminder for one hand: the vials of the line chosen for it. The off hand's says
-- nothing when both hands use the same line (the main hand's counts them, at its own rate).
return function(allstates)
    local settings, stock, poisons = require("aura-settings"), require("stock"), require("poison-tiers")
    local config = settings.config(aura_env.id)
    local th = stock.read(config)

    if not poisons.suits() then
        return stock.hide(allstates)
    end

    if aura_env.id:find("Off Hand", 1, true) and config.poison == settings.config("Rogue - Main Hand Poisons").poison then
        return stock.hide(allstates)
    end

    local count, name, icon, id, note = poisons.count(config.poison, UnitLevel("player"), th.grace, th.tier)

    -- Nothing to remind about until the first poison of the line opens.
    if not name then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
