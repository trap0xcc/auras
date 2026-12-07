-- luacheck: globals _G
-- luacheck: read globals DaddyChill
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

-- Clicking the icon (any mouse button) stops the chill early and brings back every aura that was sent
-- away. The icon is only there while chilling or while something is away.
-- The trigger calls this again each time a chill starts: the icon may not exist yet when this code
-- first runs, and ForeverAuras can switch the icon's mouse off again when it rebuilds it.
local env = aura_env

env.armClick = function()
    local region = env.region

    if not region then
        return
    end

    region:EnableMouse(true)

    region:SetScript("OnMouseUp", function()
        --@debug@
        require("log").print("daddy-chill", "click",
            (IsControlKeyDown() and IsShiftKeyDown()) and "hide everything" or "stop and bring everything back")
        --@end-debug@

        -- Ctrl+Shift+click on the switch itself hides the whole pack, for the default time.
        if IsControlKeyDown() and IsShiftKeyDown() then
            WeakAuras.ScanEvents("DADDYCHILL")

            return
        end

        WeakAuras.ScanEvents("DADDYCHILL", 0)
    end)

    region:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Daddy Chill")
        GameTooltip:AddLine("Click to stop chilling and bring back every hidden aura.", 1, 1, 1, true)
        GameTooltip:AddLine("Ctrl+Shift+click any other icon to hide just that one.", 0.6, 0.6, 0.6, true)
        GameTooltip:AddLine("Ctrl+Shift+click this one to hide them all.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)

    region:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

env.armClick()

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

                _G.TrapAurasAway = _G.TrapAurasAway or {}
                _G.TrapAurasAway[id] = true

                WeakAuras.ScanEvents("TRAP_CHILL")
            end)
        elseif region.trapMouseWas ~= nil then
            region:EnableMouse(region.trapMouseWas)
            region:SetScript("OnMouseUp", region.trapMouseUp or nil)
            region.trapMouseWas, region.trapMouseUp = nil, nil
        end
    end
end

-- Where the icon sits: just under the Combat panel, and one row lower while the Swap Trinket row is
-- showing there (the row's 32 plus the gap of 6). The spare trinket icons are found by name in
-- TrapAurasIcons; without them the icon simply stays up. During a chill the row is hidden with
-- everything else, so the icon is up, and the trigger calls `place` the moment a chill starts: the
-- icon then appears where it belongs and does not jump (it used to show a row low for a moment).
-- The region's relative offset is used, the same one a condition would set.
local LOWER = -38

env.place = function()
    local region = env.region

    if not region or not region.SetYOffsetRelative then
        return
    end

    local shift = 0

    if not (_G.TrapAurasChillUntil and _G.TrapAurasChillUntil > GetTime()) then
        for index = 1, 4 do
            local icon = _G.TrapAurasIcons and _G.TrapAurasIcons["General - Swap Trinket " .. index]

            if icon and icon.IsVisible and icon:IsVisible() then
                shift = LOWER
            end
        end
    end

    if region.trapShift ~= shift then
        region.trapShift = shift
        region:SetYOffsetRelative(shift)
    end
end

-- A frame of its own looks a few times a second, for the row coming and going outside a chill.
if env.region and CreateFrame then
    local watcher = env.region.trapShiftWatcher or CreateFrame("Frame")
    local waited = 0

    env.region.trapShiftWatcher = watcher

    watcher:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed

        if waited >= 0.25 then
            waited = 0
            env.place()
        end
    end)
end
