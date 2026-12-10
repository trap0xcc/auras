-- A hunter's pet is not out (call it) or is dead (revive it), and a click does it. Not while mounted
-- or on a flight path, when the game sends the pet away itself. A hunter with no pet at all, or
-- one in the stable, is offered Call Pet too (the game then says there is none).
return function(allstates)
    local state, button = require("single-state"), require("secure-attribute")
    local away = IsMounted() or UnitOnTaxi("player")
    local spell = not away and (not UnitExists("pet") and "Call Pet" or UnitIsDead("pet") and "Revive Pet")

    button.set(aura_env.button, "macrotext", spell and ("/cast " .. spell) or nil)

    if not spell then
        return state.hide(allstates)
    end

    return state.show(allstates, { name = spell == "Call Pet" and "Call" or "Revive" })
end
