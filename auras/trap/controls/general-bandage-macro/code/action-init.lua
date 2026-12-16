-- A bandage macro for your action bars that always uses the best bandage you carry and your First
-- Aid skill can use (see bandages), on the friend under your mouse first, as the other macros do.
-- Otherwise it goes to your target as any item would: a friendly target gets it, and with an enemy
-- or nobody targeted the game puts it on you (its Auto Self Cast setting, on by default).
--
-- Aura code may not create or edit a macro, so the macro you put on your bar is fixed text,
--
--     #showtooltip
--     /click [@mouseover,help,nodead] TrapAurasBandageMouseover; TrapAurasBandage
--
-- and this aura keeps the two hidden buttons it clicks (the first uses the bandage on whoever is
-- under the mouse) (see macro-item), out of combat, as your bags
-- and skill change. In combat it stays as it was. Give the macro the question-mark icon and it
-- shows the bandage with its count (see bar-macro).
local function refresh(_, event)
    local bandages = require("bandages")
    local id = bandages.pick()

    if event ~= "UPDATE_MACROS" and event ~= "GET_ITEM_INFO_RECEIVED" then
        require("macro-item").set("TrapAurasBandage", id)
        require("macro-item").set("TrapAurasBandageMouseover", id, "mouseover")

        --@debug@
        require("log").print("bandage-macro", "set", tostring(id), "First Aid", bandages.skill())
        --@end-debug@
    end

    require("bar-macro").show("TrapAurasBandage", id, event == "UPDATE_MACROS")
end

local watcher = TrapAurasBandageWatcher or CreateFrame("Frame", "TrapAurasBandageWatcher")

watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()

require("bar-macro").offer("Bandage-Trap", "#showtooltip\n/click [@mouseover,help,nodead] TrapAurasBandageMouseover; TrapAurasBandage", "macros.bandage")
