-- Right-click on a reminder icon with a "Tier to stock" setting: a small menu of its choices (Best I
-- can use, One tier lower, ... Lowest), the one in use in green. The choice is kept where the value
-- comes from now (the active profile, this character or every character), and for this character
-- when it is still the default, so it always takes effect; picking what that place would give
-- anyway (the default, say) removes the value instead, so it follows the default again. Not in a
-- fight.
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

        -- The "Tier to stock" setting of each aura that has one.
        local byAura = {}

        for _, s in ipairs(settings.list) do
            if s.leaf == "tier" then
                for _, id in ipairs(s.auras or {}) do
                    byAura[id] = s
                end
            end
        end

        -- Gives aura `id`'s icon (TrapAurasIcons, listed by its own trigger) the menu, once.
        function M.attach(id)
            local s = byAura[id]
            local region = s and _G.TrapAurasIcons and _G.TrapAurasIcons[id]

            if not region or region.trapTierMenu then
                return
            end

            region.trapTierMenu = true
            region:EnableMouse(true)
            region.trapRightClick = function(self)
                --@debug@
                require("log").print("tier-menu", "open", id)
                --@end-debug@
                if InCombatLockdown() then
                    return
                end

                local current, from = settings.get(s.key)
                -- What each choice means now, from the reminder's state (see stock.update).
                local st, tiers, which = self.state, require("tiers"), {}

                for i, name in ipairs(s.values) do
                    which[name] = type(st) == "table" and st.tierLine and tiers.choiceText(st.tierLine, st.tierValue, st.tierTop or nil, i)
                end

                require("settings-window").choose("cursor", s.values, function(name)
                    local where = from == "default" and "character" or from

                    -- Without a value here, the setting already gives what was picked: keep none.
                    settings.clear(s.key, where)

                    if settings.get(s.key) ~= name then
                        settings.set(s.key, name, where)
                    end
                end, false, function(name)
                    local text = name .. (which[name] and (":  " .. which[name]) or "")

                    return name == current and ("|cff40ff40" .. text .. "|r") or text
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
