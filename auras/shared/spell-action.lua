-- A Combat spell's icon, hidden while the spell is not known or there is too little mana for it
-- (see action-icon).
return function(allstates)
    -- An icon that lights by a curve (Cannibalize) is refreshed each time its trigger runs.
    if aura_env.glowRefresh then
        aura_env.glowRefresh()
    end

    return require("action-icon").spell(allstates, aura_env.id)
end
