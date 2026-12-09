return function(allstates)
    local config = require("settings").config(aura_env.id)
    local crafts = require("craft-tiers")

    local focus = config.focus

    -- Left where Engineering - Bomb Macros can read it: its code runs from frame events, where
    -- another aura's options cannot be asked for.
    _G.TrapAurasBombFocus = focus

    return crafts.remind(allstates, config, crafts.bombs(focus))
end
