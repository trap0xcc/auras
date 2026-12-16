-- The pack's library: a build puts every module of lib/ here (see docs/architecture.md, "Runtime
-- libraries"), and the other auras look them up. This aura shows nothing.
--
-- Its own part: the settings (see docs/settings.md), kept in this aura's saved data, with the ones
-- make install hands over through AuraSync when it is installed; and the minimap button and window
-- that change them; and the tour that shows a new player round.
--
-- First, what TrapKit's modules need to know of TrapAuras (lib/brand.lua names it).
--@debug@
-- Debug lines go to a chat window named TrapAuras only, with one line saying how to make it, and
-- are kept in TrapAurasLog (AuraSync's saved variable) for make logs.
local log = require("log")

log.hint, log.sink = true, "TrapAurasLog"
--@end-debug@

-- Every optional game function the pack calls (2026-12-09), by its path from _G, for /click
-- TrapAurasSelfCheck; and ForeverAuras' version on its first line.
local check = require("self-check")

check.apis = {
    "AuraUtil.FindAuraByName", "C_AddOns.GetAddOnMetadata", "C_ChatInfo.InChatMessagingLockdown",
    "C_Container.GetContainerItemCooldown", "C_Container.GetContainerItemInfo", "C_Container.GetItemCooldown",
    "C_EventUtils.IsEventValid", "C_GameRules.IsHardcoreActive", "C_Item.GetItemCooldown", "C_Item.GetItemInfo",
    "C_Item.GetItemInfoInstant", "C_Item.GetItemSpell", "C_Item.RequestLoadItemDataByID", "C_MerchantFrame.GetItemInfo",
    "C_MountJournal.GetMountIDs", "C_PetJournal.GetSummonedPetGUID", "C_Spell.GetSpellLink", "C_Spell.GetSpellName",
    "C_Spell.GetSpellTexture", "C_Spell.IsSpellUsable", "C_TradeSkillUI.CraftRecipe", "C_UnitAuras.GetAuraDataBySpellName",
    "C_UnitAuras.GetPlayerAuraBySpellID", "TooltipDataProcessor.AddTooltipPostCall", "issecretvalue",
}
check.about = function()
    local fa = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("ForeverAuras", "Version")

    return ", ForeverAuras " .. tostring(fa or "?")
end

-- Leaving a rested area (or coming in), the reminders look again: they counted that moment as town.
local player = require("player-state")

player.restless = function()
    WeakAuras.ScanEvents("PLAYER_UPDATE_RESTING")
end

-- A buff is running out at buffs.early percent of its time left, and the icons that remind early look
-- again when a timer finds one has got there (TRAP_BUFF_EARLY).
player.early = function()
    return require("settings").get("buffs.early")
end
player.crossed = function()
    WeakAuras.ScanEvents("TRAP_BUFF_EARLY")
end

-- The settings are kept in this aura's saved data (aura_env.saved), with the installer's taken when
-- AuraSync offers some; then the pack's own side of them and the window (settings-hooks).
aura_env.saved = type(aura_env.saved) == "table" and aura_env.saved or {}
require("settings").attach(aura_env.saved, AuraSyncSettings)
require("settings-hooks").install()
check.install()
require("untested").install()
require("tour").install()

-- Whether an aura's bar is shown, for the trigger every icon carries (shared:not-chilling), which
-- cannot use require(). Asked with the icon just listed, it is also when a reminder with tiers gets
-- its right-click menu.
local menu, bar = require("tier-menu"), require("combat-bar")

_G.TrapAurasShown = function(id)
    menu.attach(id)

    -- Shown by its settings (turned off, its bar, hidden until a level: aura-settings.shown), and a
    -- Combat action only with a place on the bar, and moved to it (combat-bar); one kept off
    -- leaves no button.
    return bar.shown(id, _G.TrapAurasIcons and _G.TrapAurasIcons[id])
end
