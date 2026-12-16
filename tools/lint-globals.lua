-- The globals the pack's built code may read, for make lint (tools/lint.lua): luacheck reports
-- any other global it reads (W113), so a misspelt game function fails the lint instead of failing
-- in play. Using a new game function, frame or addon global means adding it here, on purpose.
-- Taken from what the code read on 2026-12-09; check a new name exists on WoW Forever first.
return {
    -- Other addons (each read only when present)
    "AucAdvanced", "Auctionator", "AuraSyncSettings", "LibStub", "TSM_API",

    -- The pack's own globals: shared tables and named frames (written as _G.TrapAurasX, see AGENTS.md)
    "DaddyChill", "TrapAurasBandageWatcher", "TrapAurasBankList", "TrapAurasBombMacrosWatcher", "TrapAurasLeavingWatcher",
    "TrapAurasMailList", "TrapAurasPotionWatcher", "TrapAurasReadinessWatcher", "TrapAurasRegenWatcher", "TrapAurasShoppingList", "TrapAurasShort", "TrapAurasSpellMacrosWatcher",
    "TrapAurasSurplus", "TrapAurasSurplusMail",

    -- The game's frames, fonts and constants
    "ATTACHMENTS_MAX_RECEIVE", "ATTACHMENTS_MAX_SEND", "AuctionFrame", "AuctionFrameBrowse_Search",
    "AuctionHouseFrame", "BANK_CONTAINER", "BankFrame", "BrowseName", "Enum", "GameFontHighlightSmall", "GameTooltip", "InboxFrame",
    "MAX_ACCOUNT_MACROS", "MerchantFrame", "NUM_BAG_SLOTS", "NUM_BANKBAGSLOTS", "NUM_CHAT_WINDOWS",
    "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "PixelUtil", "PlayerName", "SendMailFrame",
    "TooltipDataProcessor", "UIErrorsFrame", "UIParent", "UISpecialFrames",

    -- The game's functions and API namespaces
    "AuraUtil", "BuyMerchantItem", "C_AddOns", "C_ChatInfo", "C_Container", "C_CurveUtil", "C_EventUtils",
    "C_Item", "C_MerchantFrame", "C_MountJournal", "C_PetJournal", "C_Spell", "C_Timer",
    "C_TradeSkillUI", "C_UnitAuras", "ChatEdit_GetActiveWindow", "ChatEdit_InsertLink",
    "ChatFrame_OpenChat", "ClearCursor", "ClickSendMailItemButton", "CreateFrame", "CursorHasItem",
    "GetBuildInfo", "GetChatWindowInfo", "GetCurrentKeyBoardFocus", "GetCursorPosition", "GetInboxHeaderInfo",
    "GetInboxInvoiceInfo", "GetInboxItem", "GetInboxNumItems", "GetInventoryItemCooldown",
    "GetInventoryItemID", "GetItemCooldown", "GetItemInfo", "GetItemInfoInstant", "GetItemSpell",
    "GetMacroIndexByName", "GetMacroInfo", "GetMerchantItemID", "GetMerchantItemInfo",
    "GetMerchantItemMaxStack", "GetMerchantNumItems", "GetMoney", "GetNumMacros",
    "GetPhysicalScreenSize", "GetProfessionInfo", "GetProfessions", "GetSendMailItem",
    "GetSpellLink", "GetTime", "GetWeaponEnchantInfo", "InCombatLockdown", "IsAltKeyDown",
    "IsControlKeyDown", "IsInInstance", "IsMounted", "IsResting", "issecretvalue", "IsShiftKeyDown",
    "IsPlayerMoving", "IsSpellKnown", "IsSwimming", "RegisterStateDriver", "SendChatMessage",
    "SetMacroItem",
    "SetMacroSpell", "TakeInboxItem", "TakeInboxMoney", "time", "UnitAura", "UnitCanAssist",
    "UnitClass", "UnitCreatureType", "UnitExists", "UnitFactionGroup", "UnitIsDead",
    "UnitIsDeadOrGhost", "UnitIsFriend", "UnitIsPlayer", "UnitIsUnit", "UnitLevel", "UnitName",
    "UnitHealthPercent", "UnitOnTaxi", "UnitRace",
}
