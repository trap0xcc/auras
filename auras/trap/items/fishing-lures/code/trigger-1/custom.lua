return function(allstates)
    local stock, lures = require("stock"), require("lure-tiers")
    local rank = lures.rank()

    -- Only for someone with Fishing who has a fishing pole with them (in the bags or in the hand):
    -- many with the skill never fish, and lures are no use without a pole.
    if not rank or rank <= 0 or not lures.carriesPole() then
        return stock.hide(allstates)
    end

    -- Lures in tiers by the Fishing skill each needs, like any tiered reminder: the best you can use
    -- counts, with the tier before it for a while (grace, in skill points), and "Tier to stock" picks
    -- a cheaper one.
    local th = stock.read(require("aura-settings").config(aura_env.id))
    local count, name, icon, id, note = require("tiers").counted(lures.tiers, rank, th.grace, 300, th.tier)

    if not name then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
