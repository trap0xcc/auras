-- Right-click on a reminder icon with a "Tier to stock" setting: a small menu of its choices (Best I
-- can use, One tier lower, ... Lowest), the one in use in green, each with the item it comes to
-- and that item's auction price when a price addon knows it (restock-tip's). The choice is kept where the value
-- comes from now (the active profile, this character or every character), and for this character
-- when it is still the default, so it always takes effect; picking what that place would give
-- anyway (the default, say) removes the value instead, so it follows the default again. Not in a
-- fight.
--
-- Every item reminder (every Items icon: each has a stock Enabled setting, the mana gem too) takes
-- a right-click too: "Turn this reminder off", the last line of the tier menu, or the only one where
-- there are no tiers. It is kept the same way; the settings window turns it back on.
--
-- A Buffs or CDs icon takes it as well: "Turn this buff off" ("cooldown" on CDs) adds it to buffs.off or cds.off (kept like the
-- rest), and the window's Icons Turned Off list has it back. A Buffs icon's button casts on a
-- left-click only, and hands a right-click to `trapRightClick` (secure-button).
--
-- Every combat bar menu ends with turning its bar off: an action's with "Turn the combat bar off"
-- (show.combat), a trinket's or a swap offer's with "Turn the trinket bar off" (show.trinkets), the
-- bars' own Show settings, which the window turns back on; and each bar's empty field has a menu
-- of that one line (attachField).
--
-- Every one of these menus has "Hide until level..." too (below the top level): a second menu of
-- levels (the next, two and five on, ten on, the next round ten), and the one picked hides the
-- icon on this character until it gets there (settings.hideUntil; the window's Fiddly Bits lists
-- them).
--
-- Each menu is in groups, a divider between them: the choices (tiers, other armors, kinds), the
-- hiding lines, and turning it off.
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
    dependencies = { "aura-settings", "log", "restock-tip", "settings", "settings-window", "tiers" },
    init = function(require)
        local settings, own = require("settings"), require("aura-settings")
        local M = {}

        local OFF, HIDE, UNTIL = "Turn this item reminder off", "Hide for a while...", "Hide until level..."
        local TOP = 60

        -- The levels "Hide until level..." offers: the next, two and five on, ten on, and the next
        -- round ten, each once, in order, none past the top level (none at all there).
        local function levels()
            local now, seen, out = settings.who().level, {}, {}

            for _, at in ipairs({ now + 1, now + 2, now + 5, now + 10, (math.floor(now / 10) + 1) * 10 }) do
                at = math.min(at, TOP)

                if at > now and not seen[at] then
                    seen[at], out[#out + 1] = true, at
                end
            end

            table.sort(out)

            return out
        end

        -- A second menu at the mouse: the levels, "Level 12"; the one picked hides aura `id` on this
        -- character until it reaches it (aura-settings.hideUntil).
        local function untilMenu(id)
            local names, of = {}, {}

            for _, at in ipairs(levels()) do
                names[#names + 1], of["Level " .. at] = "Level " .. at, at
            end

            require("settings-window").choose("cursor", names, function(name)
                own.hideUntil(id, of[name])
            end, false)
        end

        -- Whether "Hide until level..." has levels to offer.
        local function canWait()
            return settings.who().level < TOP
        end

        -- The hiding line: how long it would hide, when a hiding is counting down (General - Hiding
        -- hides the next icon for what is left of it), else "a while" (it asks how long).
        local function hideText()
            local hidden = _G.TrapAurasHidden
            local left = type(hidden) == "table" and (hidden.expirationTime or 0) - GetTime() or 0

            if left > 0 then
                return "Hide for " .. settings.duration(left / 60)
            end

            return "Hide for a while..."
        end

        -- Hides aura `id` for a while, as Ctrl+Shift+click does (General - Hiding asks how long). Only
        -- while that switch is there: without it nothing could bring the icon back.
        local function canHide()
            return _G.TrapAurasSwitch ~= nil
        end

        local function hideNow(id)
            if _G.TrapAurasSendAway then
                return _G.TrapAurasSendAway(id)
            end

            _G.TrapAurasAway = _G.TrapAurasAway or {}
            _G.TrapAurasAway[id] = true
            WeakAuras.ScanEvents("TRAP_CHILL")
        end

        -- The menu's lines: the choices, then the hiding lines (for aura `id`, when it is one), then
        -- `off` (a list of lines, maybe none), with a divider between groups that have lines.
        local function lines(choices, id, off)
            local hiding, out = {}, {}

            -- The hiding line by its fixed name; it is drawn (and drawn again each second, see
            -- settings-window's choose) with the time left (hideText).
            if id and canHide() then
                hiding[#hiding + 1] = HIDE
            end

            if id and canWait() then
                hiding[#hiding + 1] = UNTIL
            end

            for _, group in ipairs({ choices, hiding, off }) do
                if #out > 0 and #group > 0 then
                    out[#out + 1] = require("settings-window").RULE
                end

                for _, name in ipairs(group) do
                    out[#out + 1] = name
                end
            end

            return out
        end

        -- What a Buffs or CDs icon is called in its menu and tooltip.
        local WORD = { Buffs = "buff", CDs = "cooldown", Combat = "combat action" }

        -- The last line of every combat bar menu (an action, a trinket, a swap offer, a bar's empty
        -- field): turns that bar off by its Show setting (aura-settings.barOff); the window turns it
        -- back on.
        local function barLine(bar)
            return "Turn the " .. own.barOff[bar][2] .. " off"
        end

        -- The "Tier to stock" setting of each aura that has one, the first other choice of each (its
        -- kind: what to stock of it), and each item reminder's Enabled setting.
        local byAura, kinds, offs = {}, {}, {}

        for _, s in ipairs(settings.list) do
            for _, id in ipairs(s.auras or {}) do
                if s.leaf == "tier" then
                    byAura[id] = s
                elseif s.leaf == "enabled" and s.key:find("^stock%.") then
                    offs[id] = s
                elseif s.type == "choice" and s.values and not kinds[id] then
                    kinds[id] = s
                end
            end
        end

        -- Keep `value` for `s` where its value comes from now (this character when that is the
        -- default), or take that place's value away when the place gives `value` without one.
        local function keep(s, value)
            local _, from = settings.get(s.key)
            local where = from == "default" and "character" or from

            settings.clear(s.key, where)

            if settings.get(s.key) ~= value then
                settings.set(s.key, value, where)
            end
        end

        local function turnBarOff(bar)
            keep({ key = own.barOff[bar][1] }, false)
        end

        -- A menu at the mouse of `s`'s choices (none without `s`), the one in use in green, `note(i)`
        -- after each when given, and last "Turn this item reminder off" when `off` is its Enabled setting.
        -- With `same(i)` (what choice i comes to: a tier), a choice that comes to the same as one
        -- before it is left out, and all of them when they all come to one (nothing to choose); the
        -- one in use is green under whichever choice it comes to.
        local function menu(s, note, off, same, id)
            local current = s and settings.get(s.key)
            local names, text, seen, distinct, of = {}, {}, {}, 0, {}

            for i, name in ipairs(s and s.values or {}) do
                local key = same and same(i)

                of[name], text[name] = key, note and note(i)

                if key == nil or not seen[key] then
                    if key ~= nil then
                        seen[key], distinct = true, distinct + 1
                    end

                    names[#names + 1] = name
                end
            end

            if same and distinct == 1 then
                names = {}
            end

            local using = current and of[current]

            require("settings-window").choose("cursor", lines(names, id, { off and OFF }), function(name)
                if name == HIDE then
                    return hideNow(id)
                end

                if name == UNTIL then
                    return untilMenu(id)
                end

                if name == OFF then
                    return keep(off, false)
                end

                keep(s, name)
            end, false, function(name)
                if name == HIDE then
                    return hideText()
                end

                local shown = name .. (text[name] and (":  " .. text[name]) or "")

                local inUse = name == current or (using ~= nil and of[name] == using)

                return inUse and ("|cff40ff40" .. shown .. "|r") or shown
            end)
        end

        -- The spell or item a CDs icon follows, from its first trigger (read while the aura runs:
        -- GetData does not answer outside that).
        local function tracked(id)
            local fa = _G.ForeverAuras
            local d = fa and fa.GetData and fa.GetData(id)
            local t = d and d.triggers and d.triggers[1] and d.triggers[1].trigger

            if type(t) ~= "table" or type(t.event) ~= "string" then
                return
            end

            if t.event:find("(Item)", 1, true) then
                return nil, tonumber(t.itemName)
            end

            return tonumber(t.spellName)
        end

        -- A menu at the mouse of just "Turn the combat bar off" (or the trinket bar), for the empty
        -- field of group `bar`.
        local function fieldMenu(bar)
            require("settings-window").choose("cursor", { barLine(bar) }, function()
                turnBarOff(bar)
            end, false)
        end

        -- The bar macros' toggles, at the mouse: each macro this character is offered (bar-macro's
        -- list), green when on; a pick turns it on or off and opens the menu again.
        local MACROS = "Manage macros..."

        local function macroMenu()
            local holder, wanted, names, of = _G.TrapAurasMacros, {}, {}, {}

            for _, key in pairs(holder and holder.settings or {}) do
                wanted[key] = true
            end

            for _, s in ipairs(settings.list) do
                if wanted[s.key] then
                    names[#names + 1], of[s.name] = s.name, s
                end
            end

            require("settings-window").choose("cursor", names, function(name)
                keep(of[name], not settings.get(of[name].key))
                macroMenu()
            end, false, function(name)
                return settings.get(of[name].key) and ("|cff40ff40" .. name .. "|r") or (name .. "  |cff9d9d9doff|r")
            end, function(name)
                return of[name].desc
            end)
        end

        -- A menu at the mouse with "Turn this buff off" (or cooldown, by its `bar`) for icon `id`.
        local function iconMenu(id, bar)
            local names, swap, off = {}, {}, {}

            if id == "General - Update Macros" then
                names[1] = MACROS
            end

            -- A buff with a choice of which (the mage's armor): each other one first, "Use Mage
            -- Armor instead", by the part of its name before any ":" (the rest describes it).
            local kind = bar == "Buffs" and kinds[id]

            if kind then
                local current = settings.get(kind.key)

                for _, value in ipairs(kind.values) do
                    if value ~= current then
                        local line = "Use " .. (value:match("^(.-):") or value) .. " instead"

                        names[#names + 1], swap[line] = line, value
                    end
                end
            end

            -- The icon's own line (a trinket has none), then the whole bar's on the Combat bar.
            if WORD[bar] then
                off[#off + 1] = "Turn this " .. WORD[bar] .. " off"
            end

            if own.barOff[bar] then
                off[#off + 1] = barLine(bar)
            end

            require("settings-window").choose("cursor", lines(names, id, off), function(name)
                if own.barOff[bar] and name == barLine(bar) then
                    return turnBarOff(bar)
                end

                if swap[name] then
                    return keep(kind, swap[name])
                end

                if name == MACROS then
                    return macroMenu()
                end

                if name == HIDE then
                    return hideNow(id)
                end

                if name == UNTIL then
                    return untilMenu(id)
                end

                local key = own.offKey(id)

                if not key then
                    return
                end

                local list, from = settings.get(key)
                local where = from == "default" and "character" or from
                local copy = { id }

                for _, other in ipairs(list) do
                    if other ~= id then
                        copy[#copy + 1] = other
                    end
                end

                settings.set(key, copy, where)
            end, false, function(name)
                return name == HIDE and hideText() or name
            end)
        end

        -- Gives aura `id`'s icon (TrapAurasIcons, listed by its own trigger) the menu, once.
        function M.attach(id)
            local s, off = byAura[id], offs[id]
            local bar = not (s or off) and own.isIcon(id) and own.bar(id)
            local icon = WORD[bar] ~= nil or own.barOff[bar] ~= nil
            local region = (s or off or icon) and _G.TrapAurasIcons and _G.TrapAurasIcons[id]

            if not region or region.trapTierMenu then
                return
            end

            if icon then
                region.trapTierMenu = true
                region.trapIconOff = bar
                region.trapRightClick = function()
                    --@debug@
                    require("log").print("tier-menu", "open", id, "icon")
                    --@end-debug@
                    if not InCombatLockdown() then
                        iconMenu(id, bar)
                    end
                end

                -- A CDs icon has no button over it: it takes the click itself, and shows its spell's
                -- (or item's) tooltip with the line that says so. A Buffs icon's button hands on a
                -- right-click and says so in its own tooltip; one without a button is like a CD.
                region:EnableMouse(true)

                local spell, item = tracked(id)

                region:SetScript("OnEnter", function(self)
                    _G.TrapAurasHinted = nil
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")

                    -- What the icon shows now, when its active trigger names it (the cause of a
                    -- shared cooldown: the bomb or gem you used, see cooldown-cause), else what its
                    -- first trigger follows.
                    local state = type(self.state) == "table" and self.state or {}
                    local showSpell, showItem = tonumber(state.spellId), tonumber(state.itemId)

                    if not (showSpell or showItem) then
                        showSpell, showItem = spell, item
                    end

                    if showSpell then
                        GameTooltip:SetSpellByID(showSpell)
                    elseif showItem then
                        GameTooltip:SetHyperlink("item:" .. showItem .. ":0:0:0:0:0:0:0")
                    else
                        GameTooltip:SetText(id)
                    end

                    if not _G.TrapAurasHinted then
                        GameTooltip:AddLine("Right-click: " .. (WORD[bar] and ("turn this " .. WORD[bar] .. " off") or ("turn the " .. own.barOff[bar][2] .. " off")), 0.3, 0.75, 1)

                        if canHide() then
                            GameTooltip:AddLine("Ctrl+Shift+click: hide for a while", 0.3, 0.75, 1)
                        end
                    end

                    GameTooltip:Show()
                end)
                region:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)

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

                return
            end

            local kind = kinds[id]

            region.trapTierMenu = true
            region.trapKindName = kind and (kind.short or kind.name)
            region.trapTurnOff = off and true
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

                -- What each tier means now, from the reminder's state (see stock.update), how many of
                -- it are in the bags (when any), and what one of its item costs at the auction house
                -- (nothing without a price).
                local st, tiers, tip = self.state, require("tiers"), require("restock-tip")

                local known = type(st) == "table" and st.tierLine

                menu(s, function(i)
                    local text = known and tiers.choiceText(st.tierLine, st.tierValue, st.tierTop or nil, i)
                    local tier = text and st.tierLine[tiers.choiceTier(st.tierLine, st.tierValue, i)]
                    local price = tier and tip.price(tier.ids[1])
                    local have = 0

                    if tier and C_Item and C_Item.GetItemCount then
                        for _, item in ipairs(tier.ids) do
                            have = have + (C_Item.GetItemCount(item) or 0)
                        end
                    end

                    text = have > 0 and (text .. "  |cffffd100" .. have .. " in bags|r") or text

                    return price and price > 0 and (text .. "  " .. tip.money(price)) or text
                end, off, known and function(i)
                    return tiers.choiceTier(st.tierLine, st.tierValue, i)
                end or nil, id)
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

        -- Gives the region of a combat bar backdrop (the field behind the places of group `bar`,
        -- Combat or Trinket Bar) a right-click that opens the one-line menu "Turn the combat bar
        -- off" (the trinket bar), once. The backdrop is a plain region
        -- (no secure frame, not a child of any, so ForeverAuras still moves and hides it in
        -- combat): it takes the mouse, but icons and their buttons sit above it (their frame levels
        -- are higher), so a click on an icon never reaches it. Not in a fight.
        function M.attachField(region, bar)
            if region.trapTierMenu or not region.EnableMouse then
                return
            end

            region.trapTierMenu = true
            region:EnableMouse(true)
            region:SetScript("OnMouseUp", function(_, button)
                --@debug@
                require("log").print("tier-menu", "click", "field", tostring(button))
                --@end-debug@
                if button == "RightButton" and not InCombatLockdown() then
                    fieldMenu(bar)
                end
            end)
        end

        return M
    end,
}
