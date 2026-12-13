-- The bandage's own timer for the Combat bar (see lib/bandage-timer.lua): the icon's trigger is
-- shown while no bandage cooldown runs, its placeholder's always, with the swipe while one does.
return function(allstates, event, unit, _, spellId)
    return require("bandage-timer").trigger(allstates, aura_env.id:find("Placeholder", 1, true) ~= nil, event, unit, spellId)
end
