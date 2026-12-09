-- The pack's library: a build puts every module of lib/ here (see docs/architecture.md, "Runtime
-- libraries"), and the other auras look them up. This aura shows nothing.
--
-- Its own part: the settings (see docs/settings.md), kept in this aura's saved data, with the ones
-- make install hands over through AuraSync when it is installed; and the minimap button and window
-- that change them.
local settings = require("settings")

settings.attach(aura_env, AuraSyncSettings)
require("settings-window").install(settings.minimap())
