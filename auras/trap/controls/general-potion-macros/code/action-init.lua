-- Potion macros for your action bars that always use the best potion you carry: the same choice
-- as the Combat bar's potion buttons (the best tier your level can use that is in your bags, and
-- of it the item you hold most of). A potion above your level is never picked.
--
-- Aura code may not create or edit a macro, so the macros you put on your bar are fixed text,
--
--     #showtooltip                          #showtooltip
--     /click TrapAurasHealthPotion          /click TrapAurasManaPotion
--
-- and this aura keeps the hidden buttons they click (see macro-item), each using one item, up to
-- date out of combat as your bags and level change. In combat it stays as it was (a secure button
-- cannot change there): the potion you entered the fight with is the one a press drinks. Give a
-- macro the question-mark icon and it shows the potion with its count and cooldown (see
-- bar-macro).
local BUTTONS = { healing = "TrapAurasHealthPotion", mana = "TrapAurasManaPotion" }
-- The potion each button uses, for its macro's icon.
local using = {}

local function refresh(_, event)
    if InCombatLockdown() then
        return
    end

    for line, name in pairs(BUTTONS) do
        if event ~= "UPDATE_MACROS" and event ~= "GET_ITEM_INFO_RECEIVED" then
            local _, id = require("tiers").bestCarried(require("potion-tiers").lines[line], UnitLevel("player"))

            --@debug@
            if using[name] ~= id then
                require("log").print("potion-macro", "set", line, tostring(id))
            end
            --@end-debug@

            using[name] = id
            require("macro-item").set(name, id)
        end

        require("bar-macro").show(name, using[name], event == "UPDATE_MACROS")
    end
end

local watcher = TrapAurasPotionWatcher or CreateFrame("Frame", "TrapAurasPotionWatcher")

watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("HealthPot-Trap", "#showtooltip\n/click TrapAurasHealthPotion", "macros.healthPotion")
-- Only a class with mana is offered the mana potion macro.
local _, class = UnitClass("player")

if class ~= "WARRIOR" and class ~= "ROGUE" then
    require("bar-macro").offer("ManaPot-Trap", "#showtooltip\n/click TrapAurasManaPotion", "macros.manaPotion")
end
