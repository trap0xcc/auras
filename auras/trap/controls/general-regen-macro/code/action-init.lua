-- luacheck: globals _G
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
-- and this aura owns the two buttons those lines click, and decides by your class what each
-- uses. Give the macro the question-mark icon and it shows what a press would use (see bar-macro):
-- the drink (the food for a class without mana), or the food while Shift is held. The icon and
-- tooltip are NOT YET SEEN IN THE CLIENT.
--
-- The buttons are never shown. Each uses one item, kept up to date out of combat whenever your
-- bags or level change: the best plain food you carry, and the best drink. Conjured food and
-- water come first, then the strongest bought ones you are high enough to use; "well fed" buff food
-- is never picked. In combat the items stay as they were (a secure button cannot change there).
--
-- Seen in the client (2026-12-06): a /click from a macro does reach a button of ours and runs it
-- when the button uses an item directly (type "item"), as these do, acting on the release, which
-- is what a plain /click sends. A button whose action was a macro text ("/use item:...") received
-- the same /click, on the press and on the release alike, and ran nothing.
local function make(name)
    return _G[name] or CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
end

local held, plain = make("TrapAurasRegenShift"), make("TrapAurasRegen")

-- Classes with no mana to drink for.
local dry = { WARRIOR = true, ROGUE = true }

-- Point a button at an item (nil: at nothing).
local function set(button, id)
    if not button.trapReady then
        button.trapReady = true
        button:RegisterForClicks("AnyUp", "AnyDown")
        button:SetAttribute("useOnKeyDown", false)
        button:SetAttribute("type", "item")
    end

    local item = id and ("item:" .. id) or nil

    button.trapId = id

    if button.trapItem ~= item then
        button.trapItem = item
        button:SetAttribute("item", item)

        --@debug@
        require("log").print("regen-macro", "set", button:GetName(), tostring(item))
        --@end-debug@
    end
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
            set(plain, food)
            set(held, nil)
        else
            set(plain, require("drinks").pick(level))
            set(held, food)
        end
    end

    -- The icon and tooltip of your macro: what a press would use first.
    require("bar-macro").show("TrapAurasRegen",
        IsShiftKeyDown() and held.trapId or plain.trapId or held.trapId, event == "UPDATE_MACROS")
end

for _, button in ipairs({ held, plain }) do
    button:SetScript("PostClick", function(self, mouse, down)
        --@debug@
        require("log").print("regen-macro", "click", self:GetName(), tostring(mouse), down and "down" or "up",
            IsShiftKeyDown() and "shift" or "plain", tostring(self.trapItem))
        --@end-debug@
    end)
end

local watcher = plain.trapWatcher or CreateFrame("Frame")

plain.trapWatcher = watcher
watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "MODIFIER_STATE_CHANGED", "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("Regen-Trap", "#showtooltip\n/click [btn:2][mod:shift] TrapAurasRegenShift\n/click TrapAurasRegen")
