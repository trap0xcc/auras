-- A Combat spell's icon, hidden while the spell is not known or there is too little mana for it
-- (see action-icon).
return function(allstates)
    return require("action-icon").spell(allstates, aura_env.id)
end
