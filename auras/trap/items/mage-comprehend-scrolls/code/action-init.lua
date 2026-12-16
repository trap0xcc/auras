-- Closures below run later, when aura_env is some other aura's; keep this aura's own.
local env = aura_env

-- This aura's settings (see lib/setting-list.lua), read on each use so a change counts at once.
local function settings()
    return require("aura-settings").config(env.id)
end

-- Whether the next click speaks, and which line (see quip-rhythm).
env.quipState = {}
require("quip-rhythm").roll(env.quipState, settings().comprehendLines, nil, settings().quipGap, true)

-- What to say for `scroll`: the line tied to it by name when there is one (always that one),
-- otherwise the line the deck dealt. The spoken name drops the "Scroll:" prefix.
env.quipFor = function(scroll)
    local rhythm, name = require("quip-rhythm"), (scroll.name:gsub("^Scroll:%s*", ""))
    local _, tied = rhythm.tied(settings().comprehendLines, name)

    return tied or rhythm.line(settings().comprehendLines, env.quipState.index, name)
end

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

        -- The /use line keeps the full name; what is said does not (see quipFor).
        local line = env.quipState.say and env.quipFor(scroll)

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
                    require("quip-rhythm").roll(env.quipState, settings().comprehendLines, nil, settings().quipGap, true)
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

sayer:SetScript("OnClick", function()
    local scroll = env.scroll
    local line = scroll and env.quipState.say and env.quipFor(scroll)

    --@debug@
    require("log").print("comprehend", "macro click", line or "(quiet)")
    --@end-debug@

    if InCombatLockdown() then
        return
    end

    require("quip-rhythm").say(line, "SAY")
    require("quip-rhythm").roll(env.quipState, settings().comprehendLines, nil, settings().quipGap, true)
    env.updateMacro()
end)

require("bar-macro").offer("Comprehend-Trap", "#showtooltip Comprehend Scroll\n/click TrapAurasComprehendSay\n/cast Comprehend Scroll\n/click TrapAurasComprehendScroll", "macros.comprehend")
