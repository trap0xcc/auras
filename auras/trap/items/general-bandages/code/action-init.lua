aura_env.bandageNeed = 0

local region = aura_env.region

if region then
    local btn = aura_env.bandageButton

    if not btn then
        btn = CreateFrame("Button", nil, region)
        aura_env.bandageButton = btn
    end

    btn:ClearAllPoints()
    btn:SetAllPoints(region)
    btn:SetFrameLevel(region:GetFrameLevel() + 5)

    btn:RegisterForClicks("AnyUp")
    btn:EnableMouse(false)
    btn:Show()

    local env = aura_env

    -- The button covers the icon, so pass the mouse on to the icon's own tooltip (the restock note).
    for _, script in ipairs({ "OnEnter", "OnLeave" }) do
        btn:SetScript(script, function()
            local tip = region.tooltipFrame
            local run = tip and tip:GetScript(script)

            if run then
                run(tip)
            end
        end)
    end

    btn:SetScript("OnClick", function(_, mouse)
        --@debug@
        require("log").print("bandages", "click", tostring(mouse))
        --@end-debug@

        -- A right-click is the icon's: its "Tier to stock" menu (tier-menu), as on any tiered reminder.
        if mouse == "RightButton" then
            if region.trapRightClick then
                region.trapRightClick(region)
            end

            return
        end

        if InCombatLockdown() then
            return
        end

        -- How many to make is worked out by the trigger (it has the thresholds and the count): the number
        -- that fills you up to the maximum while you are below the in-town minimum, else nothing.
        local needed = env.bandageNeed or 0

        if not env.bandageSpellID or needed <= 0 then
            return
        end

        C_TradeSkillUI.OpenTradeSkill(129)
        C_TradeSkillUI.CraftRecipe(
            env.bandageSpellID, needed, {}
        )
    end)
end
