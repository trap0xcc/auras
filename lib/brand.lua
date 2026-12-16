-- TrapAuras' name, colour and version, as TrapKit's modules (chat, log, self-check, player-state,
-- settings and its window) show and name them: frames and globals are named from `global` (TrapAurasSelfCheck,
-- TrapAurasScanTip).
return {
    name = "brand",
    dependencies = {},
    init = function(_, trap)
        return {
            global = "TrapAuras",
            title = "TrapAuras",
            color = "|cff69ccf0",
            -- The Trap Launcher icon on the minimap button (picked in the client, 2026-12-08).
            icon = "Interface\\Icons\\Ability_Hunter_TrapLauncher",
            -- Where to read what an update changed. No `welcome` line: the tour (lib/tour.lua) welcomes a
            -- new account, under the settings' `welcomed` flag.
            releases = "github.com/trap0xcc/auras/releases",
            -- The build's (see the library aura): a release's tag, else "develop".
            version = trap and trap.version or "?",
        }
    end,
}
