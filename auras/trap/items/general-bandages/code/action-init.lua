aura_env.bandageRanks = {
    { spell = 3275,  item = 1251  }, -- Linen
    { spell = 3276,  item = 2581  }, -- Heavy Linen
    { spell = 3277,  item = 3530  }, -- Wool
    { spell = 3278,  item = 3531  }, -- Heavy Wool
    { spell = 7928,  item = 6450  }, -- Silk
    { spell = 7929,  item = 6451  }, -- Heavy Silk
    { spell = 10840, item = 8544  }, -- Mageweave
    { spell = 10841, item = 8545  }, -- Heavy Mageweave
    { spell = 18629, item = 14529 }, -- Runecloth
    { spell = 18630, item = 14530 }, -- Heavy Runecloth
}

aura_env.bandageID = nil
aura_env.bandageSpellID = nil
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
        -- that fills you up to the maximum while you are below the town stock, else nothing.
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
