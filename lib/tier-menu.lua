-- Right-click on a reminder icon with a "Tier to stock" setting: a small menu of its choices (Best I
-- can use, One tier lower, ... Lowest), the one in use in green. The choice is kept where the value
-- comes from now (the active profile, this character or every character), and for this character
-- when it is still the default, so it always takes effect; picking what that place would give
-- anyway (the default, say) removes the value instead, so it follows the default again. Not in a
-- fight.
--
-- Shift+right-click on one that also has a kind to choose (the bombs' longest stun or most damage,
-- the buff food's stat, an elixir line, a flask, an oil, an imbue): the same menu for that setting,
-- kept the same way. The icon's tooltip says so (restock-tip reads `trapKindName`).
--
-- The icon takes the mouse from then on (a reminder is a button of sorts: clicks no longer pass
-- through it). Its click handler is restock-tip's when that has given it one (Shift-click links the
-- item; seen in the client: it replaced this one), which hands a right-click to `trapRightClick`;
-- until then, a handler of its own that does only that. Ctrl+Shift+click still hides it.
return {
    name = "tier-menu",
    dependencies = { "log", "settings", "settings-window", "tiers" },
    init = function(require)
        local settings = require("settings")
        local M = {}

        -- The "Tier to stock" setting of each aura that has one, and the first other choice of each
        -- (its kind: what to stock of it).
        local byAura, kinds = {}, {}

        for _, s in ipairs(settings.list) do
            for _, id in ipairs(s.auras or {}) do
                if s.leaf == "tier" then
                    byAura[id] = s
                elseif s.type == "choice" and s.values and not kinds[id] then
                    kinds[id] = s
                end
            end
        end

        -- A menu at the mouse of `s`'s choices, the one in use in green, `note(i)` after each when
        -- given. The pick is kept where the value comes from now (this character when that is the
        -- default), and taken away instead when that place gives it without one.
        local function menu(s, note)
            local current, from = settings.get(s.key)
            local text = {}

            for i, name in ipairs(s.values) do
                text[name] = note and note(i)
            end

            require("settings-window").choose("cursor", s.values, function(name)
                local where = from == "default" and "character" or from

                settings.clear(s.key, where)

                if settings.get(s.key) ~= name then
                    settings.set(s.key, name, where)
                end
            end, false, function(name)
                local shown = name .. (text[name] and (":  " .. text[name]) or "")

                return name == current and ("|cff40ff40" .. shown .. "|r") or shown
            end)
        end

        -- Gives aura `id`'s icon (TrapAurasIcons, listed by its own trigger) the menu, once.
        function M.attach(id)
            local s = byAura[id]
            local region = s and _G.TrapAurasIcons and _G.TrapAurasIcons[id]

            if not region or region.trapTierMenu then
                return
            end

            local kind = kinds[id]

            region.trapTierMenu = true
            region.trapKindName = kind and (kind.short or kind.name)
            region:EnableMouse(true)
            region.trapRightClick = function(self)
                --@debug@
                require("log").print("tier-menu", "open", id, IsShiftKeyDown() and "kind" or "tier")
                --@end-debug@
                if InCombatLockdown() then
                    return
                end

                -- Shift: the kind to stock, where there is one to choose.
                if kind and IsShiftKeyDown() then
                    return menu(kind)
                end

                -- What each tier means now, from the reminder's state (see stock.update).
                local st, tiers = self.state, require("tiers")

                menu(s, function(i)
                    return type(st) == "table" and st.tierLine and tiers.choiceText(st.tierLine, st.tierValue, st.tierTop or nil, i)
                end)
            end

            if not region.trapSearch then
                region:SetScript("OnMouseUp", function(self, button)
                    --@debug@
                    require("log").print("tier-menu", "click", id, tostring(button))
                    --@end-debug@
                    if button == "RightButton" then
                        self.trapRightClick(self)
                    end
                end)
            end
        end

        return M
    end,
}
