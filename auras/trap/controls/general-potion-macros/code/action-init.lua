-- luacheck: globals _G
-- Potion macros for your action bars that always use the best potion you carry: the same choice
-- as the Combat bar's potion buttons (the best tier your level can use that is in your bags, and
-- of it the item you hold most of). A potion above your level is never picked.
--
-- Aura code may not create or edit a macro, so the macros you put on your bar are fixed text,
--
--     #showtooltip                          #showtooltip
--     /click TrapAurasHealthPotion          /click TrapAurasManaPotion
--
-- and this aura owns the buttons they click, which are never shown. Each uses one item, kept up
-- to date out of combat as your bags and level change. In combat it stays as it was (a secure
-- button cannot change there): the potion you entered the fight with is the one a press drinks.
-- Give a macro the question-mark icon and it shows the potion with its count and cooldown (see
-- bar-macro).
--
-- A /click from a macro runs a button of ours that uses an item directly, acting on the release
-- (seen in the client on General - Regen Macro, which this copies).
local buttons = {}

for line, name in pairs({ healing = "TrapAurasHealthPotion", mana = "TrapAurasManaPotion" }) do
    local button = _G[name] or CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")

    buttons[line] = button

    button:SetScript("PostClick", function(self, mouse, down)
        --@debug@
        require("log").print("potion-macro", "click", name, tostring(mouse), down and "down" or "up", tostring(self.trapItem))
        --@end-debug@
    end)
end

local function refresh(_, event)
    if InCombatLockdown() then
        return
    end

    for line, button in pairs(buttons) do
        if not button.trapReady then
            button.trapReady = true
            button:RegisterForClicks("AnyUp", "AnyDown")
            button:SetAttribute("useOnKeyDown", false)
            button:SetAttribute("type", "item")
        end

        if event ~= "UPDATE_MACROS" and event ~= "GET_ITEM_INFO_RECEIVED" then
            local _, id = require("tiers").bestCarried(require("potion-tiers").lines[line], UnitLevel("player"))
            local item = id and ("item:" .. id) or nil

            button.trapId = id

            if button.trapItem ~= item then
                button.trapItem = item
                button:SetAttribute("item", item)

                --@debug@
                require("log").print("potion-macro", "set", line, tostring(item))
                --@end-debug@
            end
        end

        require("bar-macro").show(button:GetName(), button.trapId, event == "UPDATE_MACROS")
    end
end

local watcher = buttons.healing.trapWatcher or CreateFrame("Frame")

buttons.healing.trapWatcher = watcher
watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("HealthPot-Trap", "#showtooltip\n/click TrapAurasHealthPotion")
-- Only a class with mana is offered the mana potion macro.
local _, class = UnitClass("player")

if class ~= "WARRIOR" and class ~= "ROGUE" then
    require("bar-macro").offer("ManaPot-Trap", "#showtooltip\n/click TrapAurasManaPotion")
end
