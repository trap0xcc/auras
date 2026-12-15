-- TrapAuras' name, colour and version, as TrapKit's modules (chat, log, self-check, player-state)
-- show and name them: frames and globals are named from `global` (TrapAurasSelfCheck,
-- TrapAurasScanTip).
return {
    name = "brand",
    dependencies = {},
    init = function(_, trap)
        return {
            global = "TrapAuras",
            title = "TrapAuras",
            color = "|cff69ccf0",
            icon = "Interface\\Icons\\Ability_Hunter_TrapLauncher",
            -- The build's (see the library aura): a release's tag, else "develop".
            version = trap and trap.version or "?",
        }
    end,
}
