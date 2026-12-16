-- Closures below run later, when aura_env is some other aura's; keep this aura's own.
local env = aura_env

-- This aura's settings (see lib/setting-list.lua), read on each use so a change counts at once.
local function settings()
    return require("aura-settings").config(env.id)
end

-- Whether the next click speaks, and which line (see quip-rhythm).
env.quipState = {}
require("quip-rhythm").roll(env.quipState, settings().cannibalizeLines, nil, settings().quipGap)

-- The cast and what you consume with it go out together as one macro (set again whenever your bags or
-- level change, out of combat). The "Also consume" option says what, and in which order the macro
-- uses them: water (the default), food, food then water, nothing, or water then food. Conjured water
-- and food come first, then the strongest bought ones; buff food only with "Include buff food".
local orders = { { "water" }, { "food" }, { "food", "water" }, {}, { "water", "food" } }

-- For a bar macro of your own (aura code may not make one):
--
--     #showtooltip Cannibalize
--     /click TrapAurasCannibalizeSay
--     /cast Cannibalize
--     /click TrapAurasCannibalizeFirst
--     /click TrapAurasCannibalizeSecond
--
-- The two last buttons use what "Also consume" says, in its order (see macro-item); they are set
-- wherever the icon's own macro is. The first says the quip, when one is due, before the cast.
-- A bar button runs its macro once, so the line and the cast cannot be a press and a release
-- apart as they are on the icon: they go out together, the line first (seen in the client
-- 2026-12-06).
local function currentMacro()
    local options, level = settings(), UnitLevel("player")
    local macro = "/cast Cannibalize"
    local also = {}

    for _, kind in ipairs(orders[options.also or 1] or orders[1]) do
        local item

        if kind == "food" then
            item = require("foods").pick(level, options.buffFood)
        else
            item = require("drinks").pick(level)
        end

        if item then
            macro = macro .. "\n/use item:" .. item
            also[#also + 1] = item
        end
    end

    require("macro-item").set("TrapAurasCannibalizeFirst", also[1])
    require("macro-item").set("TrapAurasCannibalizeSecond", also[2])

    return macro
end

-- Say something about dinner when the mouse button goes DOWN. The macro runs when it is
-- released, a moment later, so the chat line is long gone before Cannibalize starts channelling
-- (its interrupt flags include a "talk" one). A press is a hardware event, which the game
-- requires for chat in the open world; a timer would not be.
--
-- Not in a fight: there the game refuses chat sent by code even on a press ("tried to call the
-- protected function", seen in the client 2026-12-05), and nothing here can catch that. The cast
-- still goes out; only the line is skipped.
local function say()
    local quips = require("quip-rhythm")

    if env.quipState.say then
        quips.say(quips.line(settings().cannibalizeLines, env.quipState.index), "SAY")
    end
end

if not InCombatLockdown() and env.region then
    env.cannibalizeButton = require("secure-button").attach(
        env.region, env.cannibalizeButton,
        {
            macro = currentMacro(),
            tooltipSpell = function() return 20578 end,
                    onPress = say,
            label = function()
                return env.quipState.say
                    and require("quip-rhythm").line(settings().cannibalizeLines, env.quipState.index) or "(quiet)"
            end,
            -- Prepare the next click. This only changes our own state, never the secure button.
            postClick = function()
                require("quip-rhythm").roll(env.quipState, settings().cannibalizeLines, nil, settings().quipGap)
            end,
        }
    )
end

-- Light the icon at half health too. A native condition can light by one hidden percent only (the
-- mana one, trigger 1), so health lights a copy of the icon through a curve (see curve-glow); the trigger asks it to refresh too.
local curveGlow = require("curve-glow")

curveGlow.watch(env, { line = 0.5, picture = 132278, spell = 20577, zoom = 0.2 })

-- Out of combat, keep the macro's food and water current. A secure button cannot change in combat, so
-- a change is picked up when combat ends.
if env.cannibalizeWatcher then
    env.cannibalizeWatcher:UnregisterAllEvents()
end

local watcher = env.cannibalizeWatcher or CreateFrame("Frame")

env.cannibalizeWatcher = watcher

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", function()
    local button = env.cannibalizeButton

    if not InCombatLockdown() then
        local macro = currentMacro()

        if button then
            button:SetAttribute("macrotext", macro)
        end
    end
end)

local sayer = _G.TrapAurasCannibalizeSay or CreateFrame("Button", "TrapAurasCannibalizeSay", UIParent)

-- Whatever kind of click the /click line sends (a press or a release), it must arrive.
sayer:RegisterForClicks("AnyUp", "AnyDown")

sayer:SetScript("OnClick", function()
    --@debug@
    require("log").print("cannibalize", "macro click",
        env.quipState.say and "a quip is due" or "(quiet)", InCombatLockdown() and "in combat: no chat" or "",
        C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() and "chat locked" or "")
    --@end-debug@
    say()
    require("quip-rhythm").roll(env.quipState, settings().cannibalizeLines, nil, settings().quipGap)
end)

-- The other undead racial, for the same bars: it ends fear, charm and sleep, so it must work
-- even mid-cast or mounted.
require("bar-macro").offer("WotF-Trap", "#showtooltip\n/dismount\n/stopcasting\n/cast Will of the Forsaken", "macros.willOfTheForsaken")

require("bar-macro").offer("Cannibal-Trap", "#showtooltip Cannibalize\n/click TrapAurasCannibalizeSay\n/cast Cannibalize\n/click TrapAurasCannibalizeFirst\n/click TrapAurasCannibalizeSecond", "macros.cannibalize")
