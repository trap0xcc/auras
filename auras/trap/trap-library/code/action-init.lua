-- The pack's library: a build puts every module of lib/ here (see docs/architecture.md, "Runtime
-- libraries"), and the other auras look them up. This aura shows nothing.
--
-- Its own part: the settings (see docs/settings.md), kept in this aura's saved data, with the ones
-- make install hands over through AuraSync when it is installed; and the minimap button and window
-- that change them.
local settings = require("settings")

settings.attach(aura_env, AuraSyncSettings)
require("settings-window").install(settings.minimap())
require("self-check").install()
require("untested").install()

-- Whether an aura's bar is shown, for the trigger every icon carries (shared:not-chilling), which
-- cannot use require(). Asked with the icon just listed, it is also when a reminder with tiers gets
-- its right-click menu.
local menu, bar = require("tier-menu"), require("combat-bar")

_G.TrapAurasShown = function(id)
    menu.attach(id)

    -- A Combat action shows only with a place on the bar, and is moved to it (combat-bar).
    return settings.shown(id) and bar.shown(id, _G.TrapAurasIcons and _G.TrapAurasIcons[id])
end
