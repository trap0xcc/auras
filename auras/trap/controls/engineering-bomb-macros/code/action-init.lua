-- luacheck: globals _G
-- luacheck: read globals TrapAurasBombMacrosWatcher
-- Bar macros for an engineer: the best bomb, and the best target dummy, you carry and can use, as
-- the reminders choose them (the bomb by Engineering - Bombs' "focus", which its reminder leaves in
-- TrapAurasBombFocus). The macros click hidden buttons that use the item (see macro-item), kept up
-- to date out of combat; they are offered only to someone with Engineering. NOT YET SEEN IN THE
-- CLIENT.
--
-- Each macro first clicks a small button that says a quip now and then (Shenanigans in the Custom
-- Options, as on Cannibalize and Comprehend Scroll), never in a fight: the game refuses chat sent
-- by code there. The first bomb of a pull is usually thrown out of combat, so that one can speak.
local env = aura_env

local function settings()
    return require("group-config").flatten(env.config)
end

-- One sayer per macro: its own rhythm, its own lines, the item's name for %s, and its channel
-- (a bomb is yelled, a target dummy just said).
local function sayer(name, key, channel)
    local state = {}
    local button = _G[name] or CreateFrame("Button", name, UIParent)

    require("quip-rhythm").roll(state, settings()[key], nil, settings().quipGap)
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetScript("OnClick", function(self)
        local locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
        local item = self.trapItem and C_Item.GetItemNameByID(self.trapItem)
        local line = state.say and require("quip-rhythm").line(settings()[key], state.index, item)

        --@debug@
        require("log").print("bomb-macro", "say", name, line or "(quiet)",
            InCombatLockdown() and "in combat: no chat" or "")
        --@end-debug@

        if InCombatLockdown() or locked then
            return
        end

        local send = SendChatMessage or (C_ChatInfo and C_ChatInfo.SendChatMessage)

        if line and send then
            send(line, channel)
        end

        require("quip-rhythm").roll(state, settings()[key], nil, settings().quipGap)
    end)

    return button
end

local bombSay, dummySay = sayer("TrapAurasBombSay", "bombLines", "YELL"),
    sayer("TrapAurasDummySay", "dummyLines", "SAY")

local function refresh(_, event)
    if InCombatLockdown() then
        return
    end

    local crafts, item, macros = require("craft-tiers"), require("macro-item"), require("bar-macro")

    if (require("skills").rank(202) or 0) > 0 then
        macros.offer("Bomb-Trap", "#showtooltip\n/click TrapAurasBombSay\n/click TrapAurasBomb")
        macros.offer("Dummy-Trap", "#showtooltip\n/click TrapAurasDummySay\n/click TrapAurasDummy")
    end

    local bomb = crafts.bestInBags(crafts.bombs(_G.TrapAurasBombFocus))
    local dummy = crafts.bestInBags(crafts.lines.dummies)

    item.set("TrapAurasBomb", bomb)
    item.set("TrapAurasDummy", dummy)
    bombSay.trapItem, dummySay.trapItem = bomb, dummy
    macros.show("TrapAurasBomb", bomb, event == "UPDATE_MACROS")
    macros.show("TrapAurasDummy", dummy, event == "UPDATE_MACROS")
end

local watcher = TrapAurasBombMacrosWatcher or CreateFrame("Frame", "TrapAurasBombMacrosWatcher")

watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
    "UPDATE_MACROS", "GET_ITEM_INFO_RECEIVED" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)

refresh()
