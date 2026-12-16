-- A regen macro for your action bars: one press to sit down and recover, whatever your class.
--
--   a class with mana       a press drinks; with Shift held, or a right click, it eats as well
--   a warrior or a rogue    a press eats (Shift changes nothing)
--
-- Aura code may not create or edit a macro (ForeverAuras blocks CreateMacro and EditMacro on
-- purpose). So the macro you put on your bar is fixed text, the same for every class,
--
--     #showtooltip
--     /click [btn:2][mod:shift] TrapAurasRegenShift
--     /click TrapAurasRegen
--
-- and this aura keeps the two hidden buttons those lines click (see macro-item), and decides by
-- your class what each uses. Give the macro the question-mark icon and it shows what a press would
-- use (see bar-macro): the drink (the food for a class without mana), or the food while Shift is
-- held. The icon and tooltip are NOT YET SEEN IN THE CLIENT.
--
-- Each button uses one item, kept up to date out of combat whenever your bags or level change: the
-- best plain food you carry, and the best drink. Conjured food and water come first, then the
-- strongest bought ones you are high enough to use; "well fed" buff food is never picked. In combat
-- the items stay as they were (a secure button cannot change there).
-- Classes with no mana to drink for.
local dry = { WARRIOR = true, ROGUE = true }
-- What each button uses, for the macro's icon.
local using = {}
-- What a press says when you carry nothing for it.
local NO_FOOD, NO_DRINK = "No food in your bags", "No drink in your bags"

-- Point a button at an item (nil: at nothing); `empty` is what a press then says.
local function set(name, id, empty)
    --@debug@
    if using[name] ~= id then
        require("log").print("regen-macro", "set", name, tostring(id))
    end
    --@end-debug@

    using[name] = id
    require("macro-item").set(name, id, nil, empty)
end

local function refresh(_, event)
    if InCombatLockdown() then
        return
    end

    if event ~= "MODIFIER_STATE_CHANGED" and event ~= "UPDATE_MACROS" then
        local level = UnitLevel("player")

        local food = require("foods").pick(level, false)
        local _, class = UnitClass("player")

        if dry[class] then
            set("TrapAurasRegen", food, NO_FOOD)
            set("TrapAurasRegenShift", nil)
        else
            set("TrapAurasRegen", require("drinks").pick(level), NO_DRINK)
            set("TrapAurasRegenShift", food, NO_FOOD)
        end
    end

    -- The icon and tooltip of your macro: what a press would use first.
    local held, plain = using.TrapAurasRegenShift, using.TrapAurasRegen

    require("bar-macro").show("TrapAurasRegen", IsShiftKeyDown() and held or plain or held, event == "UPDATE_MACROS")
end

local watcher = TrapAurasRegenWatcher or CreateFrame("Frame", "TrapAurasRegenWatcher")

watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "MODIFIER_STATE_CHANGED", "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("Regen-Trap", "#showtooltip\n/click [btn:2][mod:shift] TrapAurasRegenShift\n/click TrapAurasRegen", "macros.regen")
