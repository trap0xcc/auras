return {
    name = "secure-button",
    dependencies = { "log" },
    init = function(require)
        --@debug@
        local log = require("log")
        --@end-debug@
        local M = {}

        -- How visible the region is: its effective alpha, else its own, else the alpha ForeverAuras
        -- keeps on it (nil when none of them is a number; some regions answer nil to the first).
        local function alphaOf(region)
            local alpha = region:GetEffectiveAlpha()

            if type(alpha) ~= "number" and region.GetAlpha then
                alpha = region:GetAlpha()
            end

            if type(alpha) ~= "number" then
                alpha = region.alpha
            end

            return alpha
        end

        -- A field of the aura's state: the item or spell it is about. `icon.state` is the state of the
        -- first active trigger only, which on many auras is one of the game's own triggers and names
        -- nothing; `icon.states` has every trigger's, so look there too.
        -- A state that says false has none: no looking further (seen in the client: a greyed potion
        -- icon took the item its cooldown trigger tracks, another potion, for its tooltip).
        local function named(icon, field)
            local state = icon.state

            if type(state) == "table" and state[field] ~= nil then
                return state[field] or nil
            end

            for _, other in pairs(type(icon.states) == "table" and icon.states or {}) do
                if type(other) == "table" and other[field] then
                    return other[field]
                end
            end

            return nil
        end

        -- Put the button over its region. Secure frames cannot change in combat, so this
        -- does nothing then and the button keeps its last place until combat ends.
        --
        -- A region with a placeholder (`trapPlace()`, set by combat-bar: a grey copy behind it, shown
        -- whenever the icon has a place) hides while it cannot be used. The button then sits over
        -- the placeholder, so the place stays clickable, with the icon's tooltip and menu; it stays
        -- in the icon's strata, above the placeholder's.
        local function follow(btn, force)
            local region = btn.trapRegion
            local over = region and region.trapPlace and region.trapPlace() or region

            if InCombatLockdown() or not region then
                return
            end

            if not force and not over:IsVisible() then
                if btn:IsShown() then
                    btn:Hide()
                end

                return
            end

            local x, y = over:GetCenter()

            if not x or not y then
                return
            end

            local scale = over:GetEffectiveScale() / UIParent:GetEffectiveScale()

            btn:ClearAllPoints()
            btn:SetSize(over:GetWidth() * scale, over:GetHeight() * scale)
            btn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * scale, y * scale)
            btn:SetFrameStrata(region:GetFrameStrata())
            btn:SetFrameLevel(region:GetFrameLevel() + 5)

            if not btn:IsShown() then
                btn:Show()
            end
        end

        -- One screen-sized frame that the game itself hides in combat and shows after it; the
        -- `hideInCombat` buttons are its children, so they vanish with it. The driver must NOT be on a
        -- button: the game re-applies a visibility driver several times a second, which showed every
        -- such button again right after `follow` had hidden it, so the buttons of hidden icons stayed
        -- clickable (and, in a row where each icon takes the first place, lay on top of each other).
        local function combatHider()
            local hider = _G.TrapAurasCombatHiderV1

            if not hider then
                hider = CreateFrame("Frame", nil, UIParent)
                hider:SetAllPoints(UIParent)
                RegisterStateDriver(hider, "visibility", "[combat] hide; show")
                _G.TrapAurasCombatHiderV1 = hider
            end

            return hider
        end

        -- Put a secure macro button over an aura's region and return it.
        --
        -- The button is NOT a child of the region and is not anchored to it. A secure child
        -- would make the region itself "protected", and ForeverAuras then cannot show, hide
        -- or move the aura in combat ("Cannot change secure frame in combat lockdown").
        -- Instead the button lives on the screen and a timer of its own moves it over
        -- the region whenever you are out of combat. In combat the button stays where it
        -- was, so an icon that a group moves in combat can be a little off its button.
        --
        -- region:   the aura's region (aura_env.region); the button follows it
        -- existing: the button this aura created earlier, or nil; reused so
        --           repeated init calls never stack buttons
        -- opts:     macro      (string)  macro text to run when clicked
        --           attributes (table)   extra secure attributes, applied
        --                                after macro, e.g. {type = "item"}
        --           onKeyDown  (boolean) act on key down only; default is
        --                                both up and down with useOnKeyDown off
        --           hideInCombat (boolean) hide the button whenever you are in combat (it is made
        --                                a child of a frame the game hides then, see combatHider),
        --                                so it cannot be clicked after its aura unloads. Use it for
        --                                auras that only load out of combat; the button cannot hide
        --                                itself in combat.
        --           label      (string or function)  what to show in debug-build logs instead
        --                                of opts.macro, for macros that change at runtime
        --           onPress    (function) called when the mouse button or key goes down, outside
        --                                the secure action. By default the action runs on release,
        --                                so this runs a moment BEFORE it; with onKeyDown it runs
        --                                just after it
        --           postClick  (function) called once per click, right after the action has
        --                                run (on release, or on press with onKeyDown), outside
        --                                the secure action; it must not touch secure frames
        --                                in combat
        --
        --           tooltipItem (function) an item id to show the item's standard tooltip for when
        --                                the mouse is over the button. By default the item the aura's
        --                                state names (state.itemId), if any. The button sits over the
        --                                icon, so without this the icon's own tooltip never shows.
        --
        --           tooltipSpell (function) a spell id to show the spell's tooltip for, for buttons whose
        --                                aura state names no spell.
        --
        --           tooltipNote (function) a line to add under that tooltip, saying what a click does
        --                                (the whole tooltip when there is no item or spell to show).
        --
        -- The button answers every mouse button: use the plain `type` and
        -- `macrotext` attributes, never the left-only `type1` / `macrotext1`.
        --
        -- Call this only when InCombatLockdown() is false. The module keeps no state; each
        -- aura stores the returned button in its own aura_env.
        function M.attach(region, existing, opts)
            -- Re-adding an aura (changing an option, an install) gives it a fresh aura_env, so
            -- `existing` is lost while the old button is still on the screen. Buttons are
            -- therefore also remembered by aura id; otherwise each re-add would stack another
            -- button over the icon, and they fight over the mouse (the tooltip flashes) and keep
            -- stale macros.
            local key = type(region.id) == "string" and region.id or nil
            local known = _G.TrapAurasButtonsV1

            if not known then
                known = {}
                _G.TrapAurasButtonsV1 = known
            end

            local btn = existing or (key and known[key]) or nil
            --@debug@
            local reused = btn ~= nil
            --@end-debug@

            if not btn then
                btn = CreateFrame(
                    "Button", nil, opts.hideInCombat and combatHider() or UIParent,
                    "SecureActionButtonTemplate"
                )

                -- Each button has a timer of its own, so one that fails (a deleted aura's stale
                -- region, say) cannot stop the others from following their icons. Nothing here can
                -- catch an error: pcall is blocked in the aura sandbox.
                local watcher = CreateFrame("Frame")
                local waited = 0

                watcher:SetScript("OnUpdate", function(_, elapsed)
                    waited = waited + elapsed

                    if waited >= 0.25 then
                        waited = 0
                        follow(btn)
                    end
                end)

                -- A button cannot be shown or moved once a fight has locked it, and an icon that only
                -- comes up during the fight (low mana, a cooldown ending, the chill switch letting go)
                -- would have no button under it: the press does nothing. PLAYER_REGEN_DISABLED comes
                -- just before the lock, so put the button over its icon's place now, whether or not
                -- the icon is up. Until the fight ends the place is clickable even while the icon is
                -- hidden; afterwards the timer above hides the button again with its icon. A button
                -- that hides in combat anyway needs none of this.
                if not opts.hideInCombat then
                    watcher:RegisterEvent("PLAYER_REGEN_DISABLED")

                    watcher:SetScript("OnEvent", function()
                        local away, off = _G.TrapAurasAway, _G.TrapAurasOffBar
                        local owner = btn.trapRegion

                        -- Not for an aura that was sent away, nor one the Combat bar keeps off (no
                        -- place, or covered by the bar): its icon is not coming back this fight.
                        if owner and ((away and away[owner.id]) or (off and off[owner.id])) then
                            return
                        end

                        follow(btn, true)
                    end)
                end

                btn.trapWatcher = watcher
            end

            if key then
                known[key] = btn
            end

            -- A re-added aura gets a new region; follow that one.
            btn.trapRegion = region

            if opts.onKeyDown then
                btn:RegisterForClicks("AnyDown")
            else
                btn:RegisterForClicks("AnyUp", "AnyDown")
            end

            btn:SetAttribute("useOnKeyDown", opts.onKeyDown == true)

            -- Ctrl+Shift+click does not run the action: it sends the aura away (see General - Daddy
            -- Chill). Shift+click puts the item's (or spell's) link in chat, as on an item in your bags.
            -- "away" and "link" are no action types the game knows, so the secure click does nothing, and
            -- PostClick below does the rest.
            btn:SetAttribute("ctrl-shift-type*", "away")
            btn:SetAttribute("shift-type*", "link")

            -- On a Buffs, Combat, Trinket Bar, Trinkets or Items icon a right-click opens the icon's own menu (tier-menu) and
            -- casts nothing: "menu" is no action type either. Elsewhere (the bars' controls) both
            -- clicks run the action. The group comes from ForeverAuras while the aura runs; unknown,
            -- both clicks run it.
            local fa = _G.ForeverAuras
            local data = fa and fa.GetData and type(region.id) == "string" and fa.GetData(region.id)
            local parent = type(data) == "table" and data.parent

            btn.trapMenuRight = parent == "Buffs" or parent == "Combat" or parent == "Items" or parent == "Trinket Bar" or parent == "Trinkets"
            btn:SetAttribute("type2", btn.trapMenuRight and "menu" or nil)

            if opts.macro then
                btn:SetAttribute("type", "macro")
                btn:SetAttribute("macrotext", opts.macro)
            end

            for name, value in pairs(opts.attributes or {}) do
                btn:SetAttribute(name, value)
            end

            btn:EnableMouse(true)
            follow(btn)

            -- The button covers the icon, so show the item tooltip itself.
            btn:SetScript("OnEnter", function(self)
                -- Nothing to describe over a hidden or faded-out icon (an alpha the game keeps
                -- secret cannot be read, so the tooltip shows then). An icon with a placeholder: over
                -- whichever of the two shows (see `follow`).
                local icon = self.trapRegion
                local seen = icon and (icon.trapPlace and icon.trapPlace() or icon)
                local alpha = seen and alphaOf(seen)

                if not icon or not seen:IsVisible()
                    or (alpha and not (issecretvalue and issecretvalue(alpha)) and alpha <= 0) then
                    return
                end

                -- The item or spell comes from the aura's state (see `named`).
                local id = opts.tooltipItem and opts.tooltipItem() or named(icon, "itemId")
                local spell = opts.tooltipSpell and opts.tooltipSpell() or named(icon, "spellId")

                -- A line of the aura's own under it, saying what the click does.
                local note = opts.tooltipNote and opts.tooltipNote()

                _G.TrapAurasHinted = nil

                if id then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetHyperlink("item:" .. id .. ":0:0:0:0:0:0:0")
                elseif spell then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetSpellByID(spell)
                elseif note then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(note)
                    note = nil
                end

                if id or spell or opts.tooltipNote then
                    if note then
                        GameTooltip:AddLine(note, 0.4, 0.8, 1)
                    end

                    -- What the right-click menu turns off (see tier-menu).
                    local hinted = _G.TrapAurasHinted
                    local what = self.trapMenuRight and (icon.trapIconOff == "Trinket Bar" or icon.trapIconOff == "Trinkets") and "trinket bar"
                        or self.trapMenuRight
                        and (({ Buffs = "buff", CDs = "cooldown", Combat = "combat action" })[icon.trapIconOff or ""]
                            or icon.trapTurnOff and "item reminder")

                    if what and not hinted then
                        GameTooltip:AddLine("Right-click: turn " .. (what == "trinket bar" and "the " or "this ") .. what .. " off", 0.3, 0.75, 1)
                    end

                    if _G.TrapAurasSwitch and not hinted then
                        GameTooltip:AddLine("Ctrl+Shift+click: hide for a while", 0.3, 0.75, 1)
                    end

                    GameTooltip:Show()
                end
            end)

            btn:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            -- PostClick runs insecurely after the secure action.
            local after, pressed = opts.postClick, opts.onPress

            --@debug@
            -- What logs say about this button: the label, else the macro.
            local function describe()
                local label = opts.label

                if type(label) == "function" then
                    label = label()
                end

                -- A button whose trigger sets the action: what it holds right now.
                return label or opts.macro or btn:GetAttribute("macrotext") or btn:GetAttribute("item") or "(nothing set)"
            end

            log.print("secure-button", reused and "reused" or "created", describe())
            --@end-debug@

            btn:SetScript("PostClick", function(_, button, down)
                --@debug@
                log.print("secure-button", "click", button, down and "down" or "up", describe())
                --@end-debug@

                -- Sent away: once per click, on the event that would have run the action. Only while
                -- the switch exists (it sets TrapAurasSwitch; without it nothing could bring the aura
                -- back) and out of combat (the button could not be hidden with its icon in a fight).
                if IsControlKeyDown() and IsShiftKeyDown() and not IsAltKeyDown() then
                    if (down and true or false) == (opts.onKeyDown == true) and type(region.id) == "string"
                        and _G.TrapAurasSwitch and not InCombatLockdown() then
                        if _G.TrapAurasAway == nil then
                            _G.TrapAurasAway = {}
                        end

                        --@debug@
                        log.print("secure-button", "click", "sent away", region.id)
                        --@end-debug@

                        -- Through General - Hiding, which may ask how long first (its time slider).
                        if _G.TrapAurasSendAway then
                            _G.TrapAurasSendAway(region.id)
                        else
                            _G.TrapAurasAway[region.id] = true
                            WeakAuras.ScanEvents("TRAP_CHILL")
                        end
                    end

                    return
                end

                -- A right-click on a Buffs icon: the icon's menu, once per click, instead of the action.
                if button == "RightButton" and btn.trapMenuRight and not IsShiftKeyDown() then
                    local icon = btn.trapRegion

                    if (down and true or false) == (opts.onKeyDown == true) and icon and icon.trapRightClick then
                        icon.trapRightClick(icon)
                    end

                    return
                end

                -- Shift alone: the link, once per click, instead of the action.
                if IsShiftKeyDown() and not IsControlKeyDown() and not IsAltKeyDown() then
                    if (down and true or false) == (opts.onKeyDown == true) then
                        local icon = btn.trapRegion
                        local id = opts.tooltipItem and opts.tooltipItem() or icon and named(icon, "itemId")
                        local spell = opts.tooltipSpell and opts.tooltipSpell() or icon and named(icon, "spellId")
                        local item, spellLink = C_Item.GetItemInfo or GetItemInfo, C_Spell and C_Spell.GetSpellLink or GetSpellLink
                        local link = id and select(2, item(id)) or spell and spellLink and spellLink(spell)

                        -- Into the chat box being typed in, else a new one (restock-tip does the same
                        -- for a reminder without a button).
                        if link and not (ChatEdit_InsertLink and ChatEdit_InsertLink(link)) and ChatFrame_OpenChat then
                            ChatFrame_OpenChat(link)
                        end
                    end

                    return
                end

                if pressed and down then
                    pressed(button)
                end

                -- A click has two events, press and release, and the action runs on one
                -- of them. Follow up once, after the one that ran the action, so the
                -- macro never changes between the press and the release.
                if after and (down and true or false) == (opts.onKeyDown == true) then
                    after(button, down)
                end
            end)

            return btn
        end

        -- `attach` for an aura's init code: makes the button over aura_env.region and keeps it in
        -- env[key], only while out of combat and once the region exists.
        function M.attachTo(env, key, opts)
            if not InCombatLockdown() and env.region then
                env[key] = M.attach(env.region, env[key], opts)
            end
        end

        return M
    end,
}
