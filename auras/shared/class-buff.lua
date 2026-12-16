-- The class buff this aura offers (class-buffs): shown while it is missing or running out, with
-- the click casting it; hidden, with no macro, while it is up or you know no spell for it.
return function(allstates)
    local state, button = require("single-state"), require("secure-attribute")
    local buff, macro = require("class-buffs").wanted(aura_env.id, require("aura-settings").config(aura_env.id).choice)

    button.set(aura_env.button, "macrotext", macro)

    if not buff then
        return state.hide(allstates)
    end

    return state.show(allstates, { spellId = buff[2], name = buff[1], icon = C_Spell.GetSpellTexture(buff[2]) or false })
end
