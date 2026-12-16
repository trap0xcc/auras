-- What TrapKit's settings and window leave to the pack (see docs/settings.md), set up once by
-- Trap - Library: the minimap button's own clicks and tooltip lines, the Combat bar's settings shown
-- as the bar is now, and the auras told of every change.
return {
    name = "settings-hooks",
    dependencies = { "aura-settings", "combat-bar", "settings", "settings-window", "stock", "stock-overview", "tour" },
    init = function(require)
        local settings, window = require("settings"), require("settings-window")
        local own = require("aura-settings")
        local M = {}

        -- The minimap button (settings-window.install's hooks). Ctrl+Shift+click: everything hidden
        -- comes back; with nothing hidden, the whole pack hides for Fiddly Bits' Minutes, once the
        -- slider has a time (seen in the client: hiding before it was settled read as a glitch).
        -- General - Hiding does both, and keeps what is hidden in TrapAurasHidden. Shift+click: the
        -- stock overview. The rest is the window's: a click opens the settings, a right-click the
        -- profiles.
        M.minimap = {
            click = function(_, mouse)
                if IsControlKeyDown() and IsShiftKeyDown() then
                    if _G.TrapAurasHidden then
                        WeakAuras.ScanEvents("DADDYCHILL", 0)
                    else
                        window.slider((settings.get("chill.minutes")), "Hide everything for", function(m)
                            WeakAuras.ScanEvents("DADDYCHILL", m)
                        end)
                    end

                    return true
                elseif IsShiftKeyDown() and mouse ~= "RightButton" then
                    require("stock-overview").toggle()

                    return true
                end
            end,
            -- What is hidden, and until when.
            state = function(tip)
                local hidden = _G.TrapAurasHidden

                if hidden then
                    local left = math.max(0, (hidden.expirationTime or 0) - GetTime())

                    tip:AddLine((hidden.chilling and "Everything hidden"
                        or (hidden.stacks .. (hidden.stacks == 1 and " aura hidden" or " auras hidden")))
                        .. (left > 0 and (" for " .. settings.duration(left / 60)) or ""), 1, 0.82, 0)
                end
            end,
            clicks = function(pair, tip)
                pair("Left Click", "Settings")
                pair("Right Click", "Pick a profile")
                pair("Shift + Click", "Stock overview")
                tip:AddLine(" ")
                -- A time only once one has been picked on the slider; at the default, "a while...", as
                -- the right-click menus say.
                local function long(key)
                    local minutes, from = settings.get(key)

                    return from == "default" and "a while..." or settings.duration(minutes)
                end

                pair("Ctrl + Shift + Click", _G.TrapAurasHidden and "Show everything" or ("Hide everything for " .. long("chill.minutes")))
                pair("Ctrl + Shift + Click a profile", "Use it for " .. long("temporary.minutes"))
            end,
            ticking = function()
                return _G.TrapAurasHidden ~= nil
            end,
            lendMinutes = function()
                return settings.get("temporary.minutes")
            end,
            -- The first-run tour again (the window goes first: it would cover the bars).
            buttons = { { text = "Tour", click = function()
                require("tour").open()
            end } },
        }

        function M.install()
            local bar = require("combat-bar")

            -- The window's "Never show" lists are aura-settings' (setting-list's offerIcons).
            require("aura-settings")

            -- Triggers hear of a change through TRAP_LIBRARY (every trigger that uses the library
            -- lists it); code that runs on game events through settings.watch.
            settings.watch("TRAP_LIBRARY", function()
                WeakAuras.ScanEvents("TRAP_LIBRARY")
            end)

            -- The Combat bar's places and size at their defaults show what the bar uses now (the
            -- defaults are packed by the spells known, which a default cannot ask), and a pick in the
            -- places is kept by the bar (combat-bar's put); its Position is
            -- a small screen with the bars on it where they are, their edges counting the swap
            -- offers' column beside them.
            for _, s in ipairs(settings.list) do
                if s.key == "combat.places" then
                    s.effective = function()
                        local _, _, named = bar.effective(true)
                        local out = {}

                        for i = 1, s.size do
                            out[i] = named[i] or "None"
                        end

                        return out
                    end
                    s.put = bar.put

                    -- The Place lists: what this character knows and can use now, then the rest of
                    -- its class's and race's (a spell not trained, a potion not carried), then
                    -- everyone else's, a divider between; all but the first dimmed.
                    local order = s.order

                    s.order = function(who)
                        local names, count = order(who)
                        local out, later = { names[1] }, {}

                        for i = 2, count do
                            table.insert(bar.known(names[i]) and out or later, names[i])
                        end

                        local lit = #out

                        for _, group in ipairs({ later, { unpack(names, count + 1) } }) do
                            if #group > 0 then
                                out[#out + 1] = window.RULE

                                for _, name in ipairs(group) do
                                    out[#out + 1] = name
                                end
                            end
                        end

                        return out, lit
                    end
                elseif s.pair then
                    -- A stock threshold in hours and in items: of the two one counts, and the one that does
                    -- not shows dimmed. An items box left at -1 shows the items its hours come to
                    -- (stock.read works them out, without a stack size: the maximum is not rounded to
                    -- stacks here); hours not used while items count say so. A maximum in hours left at
                    -- its default follows the in-town minimum, scaled by the global multiplier (the
                    -- default is a plain -1: it cannot ask).
                    s.derive = function(value, set)
                        if s.hours then
                            if (tonumber(value) or -1) < 0 then
                                local th = require("stock").read(own.config(s.auras[1]))
                                local n = ({ urgentQuantity = th.critical, supplyQuantity = th.town,
                                             maximumQuantity = th.max })[s.leaf]

                                if n and n ~= math.huge then
                                    return n, "worked out from the hours"
                                end
                            end

                            return
                        end

                        local shown

                        if s.follows and not set and (tonumber(value) or -1) < 0 then
                            local town = settings.get(s.follows)

                            shown = town < 0 and town or town * settings.get("stock.scale")
                        end

                        if (tonumber((settings.get(s.pair))) or -1) >= 0 then
                            return shown, "not used: items count"
                        end

                        return shown
                    end
                elseif s.key == "combat.columns" then
                    s.effective = function()
                        local columns, rows = bar.effective()

                        return columns, rows
                    end
                elseif s.key == "combat.x" then
                    s.preview = function()
                        local f, boxes = bar.frame(), {}

                        if f.trinkets then
                            boxes[#boxes + 1] = f.trinkets
                        end

                        if not f.combat.empty then
                            boxes[#boxes + 1] = f.combat
                        end

                        local sw = f.swaps

                        boxes[#boxes + 1] = { x = sw.right - sw.w / 2, y = sw.top - sw.h / 2, w = sw.w, h = sw.h, bound = true }

                        return boxes
                    end
                end
            end

            -- A right-click away from a pick list on another reminder with tiers opens its menu at
            -- once (seen in the client: the click only closed the list, and took a second).
            window.away = function(mouse)
                if mouse == "RightButton" then
                    for _, region in pairs(_G.TrapAurasIcons or {}) do
                        if region.trapRightClick and region:IsVisible() and region:IsMouseOver() then
                            return region.trapRightClick(region)
                        end
                    end
                end
            end

            window.install(M.minimap)
        end

        return M
    end,
}
