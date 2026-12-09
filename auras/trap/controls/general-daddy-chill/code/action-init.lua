-- A named button, so the switch can be typed:  /click DaddyChill 10
-- (the word after the name is normally a mouse button; here it is the minutes). Aura code cannot add
-- a slash command of its own. The button is never shown and does nothing secure.
local button = DaddyChill or CreateFrame("Button", "DaddyChill", UIParent)

-- The click buttons of the other auras send their aura away only while this switch exists.
_G.TrapAurasSwitch = true

button:SetScript("OnClick", function(_, minutes)
    --@debug@
    require("log").print("daddy-chill", "click", "/click DaddyChill", tostring(minutes))
    --@end-debug@

    WeakAuras.ScanEvents("DADDYCHILL", tonumber(minutes))
end)

local env = aura_env

-- Sends aura `id` away. The first one of a hiding waits for the time slider (settings-window): OK
-- takes a time and hides it; anything else hides nothing. The rest of that hiding
-- goes at once, for the same time. Click buttons send their aura away through this too
-- (TrapAurasSendAway, see secure-button).
env.sendAway = function(id)
    local function away(minutes)
        _G.TrapAurasAway = _G.TrapAurasAway or {}
        _G.TrapAurasAway[id] = true

        -- The time first (Daddy Chill alone hears it), then TRAP_CHILL for the aura itself to hide
        -- (seen in the client: with only the first, the icon stayed until the next TRAP_CHILL).
        if minutes then
            WeakAuras.ScanEvents("DADDYCHILL_TIME", minutes)
        end

        WeakAuras.ScanEvents("TRAP_CHILL")
    end

    if _G.TrapAurasHidden then
        return away()
    end

    require("settings-window").slider(tonumber((require("settings").get("chill.minutes"))) or 5, "Hide for", away)
end

_G.TrapAurasSendAway = env.sendAway

-- Ctrl+Shift+click on an icon of the pack sends that one aura away (the "not chilling" trigger of each
-- aura puts its icon in TrapAurasIcons and hides it while its name is in TrapAurasAway). Icons do not
-- normally take the mouse, so they take it only while both keys are held; `held` false puts every
-- icon back as it was. An icon under a click button is handled by the button itself (secure-button).
env.armIcons = function(held)
    if held == (env.iconsArmed == true) then
        return
    end

    env.iconsArmed = held

    -- Ask every aura to list its icon again: one that loaded since is still missing.
    if held then
        WeakAuras.ScanEvents("TRAP_CHILL")
    end

    for id, region in pairs(_G.TrapAurasIcons or {}) do
        if held then
            if region.trapMouseWas == nil then
                region.trapMouseWas = region:IsMouseEnabled() and true or false
                region.trapMouseUp = region:GetScript("OnMouseUp") or false
            end

            region:EnableMouse(true)

            region:SetScript("OnMouseUp", function()
                --@debug@
                require("log").print("daddy-chill", "click", "on", tostring(id),
                    (IsControlKeyDown() and IsShiftKeyDown()) and "send away" or "keys released")
                --@end-debug@

                -- The keys may have been let go while the game was not looking (another window had
                -- the keyboard): then this is an ordinary click, and the icons are put back.
                if not (IsControlKeyDown() and IsShiftKeyDown()) then
                    env.armIcons(false)

                    return
                end

                -- Not in a fight: a click button could not follow its icon away.
                if InCombatLockdown() then
                    return
                end

                env.sendAway(id)
            end)
        elseif region.trapMouseWas ~= nil then
            region:EnableMouse(region.trapMouseWas)
            region:SetScript("OnMouseUp", region.trapMouseUp or nil)
            region.trapMouseWas, region.trapMouseUp = nil, nil
        end
    end
end
