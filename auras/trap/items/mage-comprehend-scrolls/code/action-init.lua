-- Closures below run later, when aura_env is some other aura's; keep this aura's own.
local env = aura_env

-- The settings sit in an option group, so their values are one level down.
local function settings()
    return require("group-config").flatten(env.config)
end

-- Whether the next click speaks, and which line (see quip-rhythm).
env.quipState = {}
require("quip-rhythm").roll(env.quipState, settings().comprehendLines, nil, settings().quipGap)

-- Build the button's macro for the scroll found by the trigger: comprehend it, and
-- sometimes say something silly after. The /say goes last so it never delays the cast.
-- Out of combat only: the button is a secure frame.
--
-- For a bar macro of your own (aura code may not make one):
--
--     #showtooltip Comprehend Scroll
--     /click TrapAurasComprehendSay
--     /cast Comprehend Scroll
--     /click TrapAurasComprehendScroll
--
-- The last button uses the scroll found by the trigger (see macro-item), which the spell is then
-- cast on. The first says the quip, when one is due (never in a fight: the game refuses chat
-- sent by code there).
env.updateMacro = function()
    local btn = env.comprehendScrollButton
    local scroll = env.scroll

    if not require("macro-item").set("TrapAurasComprehendScroll", scroll and scroll.id) or not btn then
        return false
    end

    if scroll then
        local macro = "/cast Comprehend Scroll\n/use " .. scroll.name

        -- The spoken name drops the "Scroll:" prefix; the /use line keeps the full name.
        local line = env.quipState.say and require("quip-rhythm").line(
            settings().comprehendLines, env.quipState.index, (scroll.name:gsub("^Scroll:%s*", "")))

        if line then
            macro = macro .. "\n/say " .. line
        end

        btn:SetAttribute("*macrotext*", macro)
    else
        btn:SetAttribute("*macrotext*", nil)
    end

    return true
end

if not InCombatLockdown() and env.region then
    env.comprehendScrollButton = require("secure-button").attach(
        env.region, env.comprehendScrollButton,
        {
            onKeyDown = true,
            attributes = { ["*type*"] = "macro" },
            -- Hovering shows the scroll a click would comprehend, and says so.
            tooltipItem = function() return env.scroll and env.scroll.id end,
            tooltipNote = function()
                return env.scroll and ("Click to comprehend " .. env.scroll.name) or nil
            end,
            label = function()
                return (env.scroll and env.scroll.name or "no scroll")
                    .. (env.quipState.say and " (spoke)" or " (quiet)")
            end,
            -- Prepare the next click.
            postClick = function()
                if not InCombatLockdown() then
                    require("quip-rhythm").roll(env.quipState, settings().comprehendLines, nil, settings().quipGap)
                    env.updateMacro()
                end
            end,
            hideInCombat = true,
        }
    )
end

local sayer = _G.TrapAurasComprehendSay or CreateFrame("Button", "TrapAurasComprehendSay", UIParent)

-- Whatever kind of click the /click line sends (a press or a release), it must arrive.
sayer:RegisterForClicks("AnyUp", "AnyDown")

sayer:SetScript("OnClick", function(_, mouse)
    local scroll = env.scroll
    local line = scroll and env.quipState.say and require("quip-rhythm").line(
        settings().comprehendLines, env.quipState.index, (scroll.name:gsub("^Scroll:%s*", "")))

    --@debug@
    require("log").print("comprehend", "macro click", tostring(mouse), line or "(quiet)")
    --@end-debug@

    local locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
    local send = SendChatMessage or (C_ChatInfo and C_ChatInfo.SendChatMessage)

    if InCombatLockdown() then
        return
    end

    if line and send and not locked then
        send(line, "SAY")
    end

    require("quip-rhythm").roll(env.quipState, settings().comprehendLines, nil, settings().quipGap)
    env.updateMacro()
end)

require("bar-macro").offer("Comprehend-Trap", "#showtooltip Comprehend Scroll\n/click TrapAurasComprehendSay\n/cast Comprehend Scroll\n/click TrapAurasComprehendScroll")
