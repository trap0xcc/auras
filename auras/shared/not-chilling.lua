-- True unless the pack is chilling, or this aura was sent away with Ctrl+Shift+click (see General -
-- Daddy Chill, which sets both and sends TRAP_CHILL when they change), or Trap - Library is not
-- there (yet): without it the pack shows nothing, not icons whose code is waiting (it sends
-- TRAP_LIBRARY when it comes up), or its bar is turned off in the settings (Bars: the Roleplay
-- profile turns them all off). It also lists this aura's icon for the switch, which is how the
-- Ctrl+Shift+click finds it.
return function()
    local ends, away, env = _G.TrapAurasChillUntil, _G.TrapAurasAway, aura_env

    _G.TrapAurasIcons = _G.TrapAurasIcons or {}
    _G.TrapAurasIcons[env.id] = env.region

    local shown = _G.TrapAurasShown

    return _G.TrapAurasLibrary ~= nil and (not shown or shown(env.id)) and not (ends and ends > GetTime())
        and not (away and away[env.id])
end
