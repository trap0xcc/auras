-- luacheck: globals _G
return function(allstates)
    local crafts = require("craft-tiers")

    local focus = require("group-config").flatten(aura_env.config).focus

    -- Left where Engineering - Bomb Macros can read it: its code runs from frame events, where
    -- another aura's options cannot be asked for.
    _G.TrapAurasBombFocus = focus

    return crafts.remind(allstates, aura_env.config, crafts.bombs(focus))
end
