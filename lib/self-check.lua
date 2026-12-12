-- For a bug report: /click TrapAurasSelfCheck prints the pack's version, the game's version and
-- build, ForeverAuras' version, and each game function the pack calls where it can that this client
-- lacks. The pack guards every one of them, so a missing one is a feature that stays quiet, not an
-- error; this says which.
return {
    name = "self-check",
    dependencies = { "log" },
    init = function(require, trap)
        local M = {}

        -- Every optional game function the pack calls (2026-12-09), by its path from _G.
        M.apis = {
            "AuraUtil.FindAuraByName", "C_AddOns.GetAddOnMetadata", "C_ChatInfo.InChatMessagingLockdown",
            "C_Container.GetContainerItemCooldown", "C_Container.GetContainerItemInfo", "C_Container.GetItemCooldown",
            "C_EventUtils.IsEventValid", "C_GameRules.IsHardcoreActive", "C_Item.GetItemCooldown", "C_Item.GetItemInfo",
            "C_Item.GetItemInfoInstant", "C_Item.GetItemSpell", "C_Item.RequestLoadItemDataByID", "C_MerchantFrame.GetItemInfo",
            "C_MountJournal.GetMountIDs", "C_PetJournal.GetSummonedPetGUID", "C_Spell.GetSpellLink", "C_Spell.GetSpellName",
            "C_Spell.GetSpellTexture", "C_Spell.IsSpellUsable", "C_TradeSkillUI.CraftRecipe", "C_UnitAuras.GetAuraDataBySpellName",
            "C_UnitAuras.GetPlayerAuraBySpellID", "TooltipDataProcessor.AddTooltipPostCall", "issecretvalue",
        }

        -- The APIs of M.apis this client lacks, in order.
        function M.missing()
            local out = {}

            for _, path in ipairs(M.apis) do
                local value = _G

                for part in path:gmatch("[^.]+") do
                    value = type(value) == "table" and value[part] or nil
                end

                if value == nil then
                    out[#out + 1] = path
                end
            end

            return out
        end

        -- The report, one line each.
        function M.report()
            local version, build = GetBuildInfo()
            local fa = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("ForeverAuras", "Version")
            local missing = M.missing()

            return {
                "TrapAuras " .. tostring(trap and trap.version or "?") .. ", game " .. tostring(version) .. " (" .. tostring(build)
                    .. "), ForeverAuras " .. tostring(fa or "?"),
                #missing == 0 and "Every game function the pack uses is here." or ("Missing: " .. table.concat(missing, ", ")),
            }
        end

        -- The button /click TrapAurasSelfCheck presses (not a secure one: it only prints).
        function M.install()
            local button = _G.TrapAurasSelfCheck or CreateFrame("Button", "TrapAurasSelfCheck", UIParent)

            button:SetScript("OnClick", function()
                --@debug@
                require("log").print("self-check", "click")
                --@end-debug@
                for _, line in ipairs(M.report()) do
                    print("|cff69ccf0TrapAuras|r: " .. line)
                end
            end)
        end

        return M
    end,
}
