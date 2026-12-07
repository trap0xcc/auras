-- luacheck: globals _G
-- A conjure macro for your action bars that casts the rank worth casting (see conjured): the
-- rank before your newest until the newest makes enough a cast.
--
-- Aura code may not create or edit a macro, so the macro you put on your bar is fixed text,
--
--     #showtooltip
--     /click [btn:2][mod:shift] TrapAurasConjureFood; TrapAurasConjureWater
--
-- and this aura owns the two buttons it clicks. They are never shown. Each casts one spell by name
-- and rank, kept up to date out of combat as you level and train. Give the macro the question-mark
-- icon and it shows the water (the food while Shift is held) and how many you carry (see bar-macro).
--
-- "Switch rank at" is set on the Conjured Water and Conjured Food reminders, which leave it where
-- this aura can read it (conjured.wanted).
--
-- Seen in the client (2026-12-06): a /click from a macro runs a button of ours that casts a spell,
-- as it does one that uses an item; one with a macro text runs nothing.
local function make(name)
    return _G[name] or CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
end

local buttons = { water = make("TrapAurasConjureWater"), food = make("TrapAurasConjureFood") }

local function set(kind)
    local conjured = require("conjured")
    local button = buttons[kind]

    if not button.trapReady then
        button.trapReady = true
        button:RegisterForClicks("AnyUp", "AnyDown")
        button:SetAttribute("useOnKeyDown", false)
        button:SetAttribute("type", "spell")
    end

    local plan = conjured.plan(kind, conjured.wanted(kind), UnitLevel("player"))
    local spell = plan and plan.spell or nil

    button.trapId = plan and plan.item or nil

    if button.trapSpell ~= spell then
        button.trapSpell = spell
        button:SetAttribute("spell", spell)

        --@debug@
        require("log").print("conjure-macro", "set", button:GetName(), tostring(spell), plan and ("makes " .. plan.makes) or "")
        --@end-debug@
    end
end

local function refresh(_, event)
    if InCombatLockdown() then
        return
    end

    if event ~= "MODIFIER_STATE_CHANGED" and event ~= "UPDATE_MACROS" and event ~= "GET_ITEM_INFO_RECEIVED" then
        set("water")
        set("food")
    end

    require("bar-macro").show("TrapAurasConjureWater",
        IsShiftKeyDown() and buttons.food.trapId or buttons.water.trapId, event == "UPDATE_MACROS")
end

for _, button in pairs(buttons) do
    button:SetScript("PostClick", function(self, mouse, down)
        --@debug@
        require("log").print("conjure-macro", "click", self:GetName(), tostring(mouse), down and "down" or "up",
            tostring(self.trapSpell))
        --@end-debug@
    end)
end

local watcher = buttons.water.trapWatcher or CreateFrame("Frame")

buttons.water.trapWatcher = watcher
watcher:UnregisterAllEvents()

for _, event in ipairs({ "SPELLS_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "BAG_UPDATE_DELAYED", "MODIFIER_STATE_CHANGED", "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("Conjure-Trap", "#showtooltip\n/click [btn:2][mod:shift] TrapAurasConjureFood; TrapAurasConjureWater")
