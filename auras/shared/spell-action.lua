-- A Combat spell's icon, greyed while the spell is not known or cooling down (see action-icon).
return function(allstates)
    return require("action-icon").spell(allstates, aura_env.id)
end
