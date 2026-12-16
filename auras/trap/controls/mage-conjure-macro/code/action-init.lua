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
-- With a friendly player under the mouse or targeted (not yourself) it conjures for them instead:
-- the best rank you know whose food or water they can use at their level (see conjured.plan). The
-- buttons may not be changed in combat, so a target picked in combat counts once combat ends.
--
-- "Switch rank at" and "Tier to stock" are settings of the Conjured Water and Conjured Food
-- reminders, which this aura follows too (conjured.wanted).
--
-- Seen in the client (2026-12-06): a /click from a macro runs a button of ours that casts a spell,
-- as it does one that uses an item; one with a macro text runs nothing.
local function make(name)
    return _G[name] or CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
end

local buttons = { water = make("TrapAurasConjureWater"), food = make("TrapAurasConjureFood") }

local function set(kind, target)
    local conjured = require("conjured")
    local button = buttons[kind]

    if not button.trapReady then
        button.trapReady = true
        button:RegisterForClicks("AnyUp", "AnyDown")
        button:SetAttribute("useOnKeyDown", false)
        button:SetAttribute("type", "spell")
    end

    local least, tier = conjured.wanted(kind)
    local plan = conjured.plan(kind, least, UnitLevel("player"), target, tier)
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

-- The level of the friendly player you conjure for: the one under the mouse first, as the other
-- macros look, else your target; nil when neither is a friendly player other than you.
local function targetLevel()
    for _, unit in ipairs({ "mouseover", "target" }) do
        if UnitIsPlayer(unit) and UnitIsFriend("player", unit) and not UnitIsUnit(unit, "player") then
            local level = UnitLevel(unit)

            -- Another unit's numbers can be secret values, which may not be compared.
            if issecretvalue and issecretvalue(level) then
                return nil
            end

            return level and level > 0 and level or nil
        end
    end
end

local function refresh(_, event)
    if InCombatLockdown() then
        return
    end

    if event ~= "MODIFIER_STATE_CHANGED" and event ~= "UPDATE_MACROS" and event ~= "GET_ITEM_INFO_RECEIVED" then
        local target = targetLevel()

        set("water", target)
        set("food", target)
    end

    require("bar-macro").show("TrapAurasConjureWater",
        IsShiftKeyDown() and buttons.food.trapId or buttons.water.trapId, event == "UPDATE_MACROS")
end

for kind, button in pairs(buttons) do
    -- On the press, before the cast: the rank for whoever is under the mouse or targeted right now
    -- (out of combat; a button cannot change in a fight). The mouse moves on and off people with no
    -- event worth following, so this is where it is looked at.
    button:SetScript("PreClick", function()
        --@debug@
        require("log").print("conjure-macro", "press", button:GetName())
        --@end-debug@

        if not InCombatLockdown() then
            set(kind, targetLevel())
        end
    end)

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
    "BAG_UPDATE_DELAYED", "MODIFIER_STATE_CHANGED", "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED", "PLAYER_TARGET_CHANGED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("Conjure-Trap", "#showtooltip\n/click [btn:2][mod:shift] TrapAurasConjureFood; TrapAurasConjureWater", "macros.conjure")
