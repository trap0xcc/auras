-- luacheck: globals _G
-- The pack's "be quiet" switch. Aura code cannot add a slash command, so it is an event, sent by
--     /click DaddyChill 10        (see the init code)
-- which chills for 10 minutes (5 when no number is given; 0 stops, and brings back everything sent
-- away). While chilling, the global TrapAurasChillUntil holds the time it ends and every aura with
-- the "not chilling" trigger hides; entering combat ends it.
--
-- One aura at a time can be sent away with Ctrl+Shift+click on its icon: its name goes into the
-- global TrapAurasAway and it stays hidden (combat or not) until the clock runs out, the switch is
-- stopped or the interface is reloaded. Each aura sent away starts that clock afresh. While any are
-- away this icon shows how many, and the time left.
--
-- How long: the "Minutes" option of this aura (5 unless changed), for a chill with no number and for
-- auras sent away alike.
--
-- Each change is announced with the TRAP_CHILL event, which the "not chilling" triggers listen for.
-- An aura that never sees the flags simply works as usual.
return function(allstates, event, minutes)
    local now = GetTime()
    local env = aura_env
    local config = env.config and env.config.general and env.config.general.chill
    local default = tonumber(config and config.minutes) or 5

    if default <= 0 then
        default = 5
    end

    -- In a fight click buttons cannot be hidden or shown with their icons. So a chill cannot start
    -- there (its buttons would stay live under hidden icons), and stopping the switch there ends the
    -- chill at once but brings back the auras that were sent away only when the fight is over.
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        -- Walking into a dungeon or raid ends a chill: that is where the pack is wanted.
        local _, kind = IsInInstance()
        local inside = kind == "party" or kind == "raid"
        local entered = inside and not aura_env.inside

        aura_env.inside = inside

        if not (entered and _G.TrapAurasChillUntil) then
            return false
        end

        _G.TrapAurasChillUntil = nil
        WeakAuras.ScanEvents("TRAP_CHILL")
    elseif event == "DADDYCHILL" and InCombatLockdown() then
        if (tonumber(minutes) or default) > 0 then
            return false
        end

        aura_env.wakeAfterCombat = _G.TrapAurasAway ~= nil
        _G.TrapAurasChillUntil = nil
        WeakAuras.ScanEvents("TRAP_CHILL")
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not aura_env.wakeAfterCombat then
            return false
        end

        aura_env.wakeAfterCombat = nil
        _G.TrapAurasAway = nil
        WeakAuras.ScanEvents("TRAP_CHILL")
    elseif event == "DADDYCHILL" then
        local length = (tonumber(minutes) or default) * 60

        _G.TrapAurasChillUntil = length > 0 and now + length or nil
        -- A chill asked for again starts over: the clock and the swipe both run from now.
        aura_env.chillStart = length > 0 and now or nil

        -- Put the icon where it belongs before it shows (see the init code).
        if aura_env.place then
            aura_env.place()
        end

        if length > 0 then
            -- Everything is hidden now, so the auras that were sent away one by one are simply part
            -- of it: their count and their clock go, and they return with the rest.
            _G.TrapAurasAway = nil
            env.awayUntil = nil

            -- Tell the auras when the time is up (unless it was changed meanwhile).
            local ends = _G.TrapAurasChillUntil

            C_Timer.After(length + 0.1, function()
                if _G.TrapAurasChillUntil == ends then
                    _G.TrapAurasChillUntil = nil
                    WeakAuras.ScanEvents("TRAP_CHILL")
                end
            end)
        else
            _G.TrapAurasAway = nil
            env.awayUntil = nil
        end

        WeakAuras.ScanEvents("TRAP_CHILL")
    elseif event == "PLAYER_REGEN_DISABLED" and _G.TrapAurasChillUntil then
        -- Combat ends a chill (the Combat buttons put themselves back on this same event).
        _G.TrapAurasChillUntil = nil
        WeakAuras.ScanEvents("TRAP_CHILL")
    elseif event == "MODIFIER_STATE_CHANGED" and aura_env.armIcons then
        -- While Ctrl and Shift are held, the pack's icons take the click that sends them away.
        aura_env.armIcons(IsControlKeyDown() and IsShiftKeyDown() and not IsAltKeyDown())

        return false
    end

    local ends = _G.TrapAurasChillUntil
    local chilling = ends ~= nil and ends > now
    local state = allstates[""]
    local gone = 0

    for _ in pairs(_G.TrapAurasAway or {}) do
        gone = gone + 1
    end

    -- Sending an aura away starts its clock, afresh each time. When it runs out they all come back
    -- (after the fight, if you are in one: a click button cannot be shown again in combat).
    if gone > (env.goneSeen or 0) then
        local back = now + default * 60

        env.awayStart, env.awayUntil = now, back

        C_Timer.After(default * 60 + 0.1, function()
            if env.awayUntil ~= back then
                return
            end

            env.awayUntil = nil

            if InCombatLockdown() then
                env.wakeAfterCombat = true
            else
                _G.TrapAurasAway = nil
            end

            WeakAuras.ScanEvents("TRAP_CHILL")
        end)
    end

    env.goneSeen = gone

    if gone == 0 then
        env.awayUntil = nil
    end

    if not chilling and gone == 0 then
        if state and state.show then
            state.show, state.changed = false, true

            return true
        end

        return false
    end

    -- Make sure the icon takes the click that stops it all (see the init code).
    if aura_env.armClick then
        aura_env.armClick()
    end

    local started = chilling and (aura_env.chillStart or state and state.started or now) or false
    -- The clock on the icon: the chill's while one runs, else the one of the auras sent away.
    local from, to = started, chilling and ends or nil

    if not chilling and env.awayUntil and env.awayUntil > now then
        from, to = env.awayStart, env.awayUntil
    end

    allstates[""] = {
        show = true,
        changed = true,
        progressType = to and "timed" or "static",
        duration = to and to - from or 0,
        expirationTime = to or 0,
        started = started,
        -- The clock hides the icon only when nothing else keeps it up.
        autoHide = chilling and gone == 0,
        stacks = gone,
        name = chilling and "Chilling" or "Hidden auras",
    }

    return true
end
