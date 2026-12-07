-- luacheck: globals _G
-- True unless the pack is chilling, or this aura was sent away with Ctrl+Shift+click (see General -
-- Daddy Chill, which sets both and sends TRAP_CHILL when they change). It also lists this aura's
-- icon for the switch, which is how the Ctrl+Shift+click finds it.
return function()
    local ends, away, env = _G.TrapAurasChillUntil, _G.TrapAurasAway, aura_env

    _G.TrapAurasIcons = _G.TrapAurasIcons or {}
    _G.TrapAurasIcons[env.id] = env.region

    return not (ends and ends > GetTime()) and not (away and away[env.id])
end
