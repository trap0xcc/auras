-- The Recently Bandaged cooldown, timed by us in combat. In combat the player's auras are secret to
-- addon code ("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by ***
-- ForceTaint_Strong ***", seen in the client 2026-12-12), so ForeverAuras' aura trigger cannot see
-- the debuff there. What the addon can know is its own casts (readable in combat), so the end of the
-- cooldown is kept here as our own numbers (GetTime, not secret): a bandage cast starts 60 seconds.
-- Out of combat the real debuff is read and wins, so the timer never overstays: its end is taken from
-- the debuff, and a missing debuff clears it. Dying removes the debuff and clears it too.
--
-- One trigger code serves the icon (shown while it can be used) and its placeholder (always shown,
-- the swipe from the timer).
return {
    name = "bandage-timer",
    dependencies = { "bandages", "single-state" },
    init = function(require)
        local state = require("single-state")
        local M = {}

        M.debuff, M.duration = "Recently Bandaged", 60

        -- When the cooldown ends (GetTime), when a cast started it (nil when it was read), and the
        -- end a game timer was last set for.
        local ends, cast, scheduled

        local function number(value)
            return type(value) == "number" and not (issecretvalue and issecretvalue(value))
        end

        -- Whether a spell id is one a bandage casts. Asked again until the game has the items loaded.
        local spells
        local function bandageSpell(id)
            if not spells or not next(spells) then
                spells = {}

                for _, tier in ipairs(require("bandages").tiers) do
                    local _, spell = (C_Item.GetItemSpell or GetItemSpell)(tier.ids[1])

                    if spell then
                        spells[spell] = true
                    end
                end
            end

            return spells[id] == true
        end

        -- When the real debuff ends: a time, false for none, nil when it cannot be read (in combat; a
        -- secret value). Never asks the game in combat, where it throws.
        local function real()
            if InCombatLockdown() then
                return nil
            end

            local found, expires

            if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
                found = C_UnitAuras.GetAuraDataBySpellName("player", M.debuff, "HARMFUL")
                expires = found and found.expirationTime
            elseif AuraUtil and AuraUtil.FindAuraByName then
                local name, _, _, _, _, expiration = AuraUtil.FindAuraByName(M.debuff, "player", "HARMFUL")

                found, expires = name, expiration
            else
                return nil
            end

            if not found then
                return false
            end

            return number(expires) and expires or nil
        end

        -- Whether the bandage cools down now, and when it ends.
        function M.cooling()
            if ends and ends <= GetTime() then
                ends, cast = nil, nil
            end

            return ends ~= nil, ends
        end

        -- Take in an event; ask `cooling` after it.
        function M.track(event, unit, spellId)
            local now = GetTime()

            if event == "PLAYER_DEAD" then
                ends, cast = nil, nil
            elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_CHANNEL_START" then
                if unit == "player" and number(spellId) and bandageSpell(spellId) then
                    ends, cast = now + M.duration, now
                end
            else
                -- Out of combat the debuff is the truth. Just after a cast it may not be there yet.
                local seen = real()

                if seen then
                    ends, cast = seen, nil
                elseif seen == false and not (cast and now - cast < 3) then
                    ends, cast = nil, nil
                end
            end

            -- The end of the cooldown is no event of its own: send one, so the icon comes back.
            if ends and ends ~= scheduled and C_Timer and C_Timer.After and WeakAuras then
                scheduled = ends

                C_Timer.After(ends - now + 0.1, function()
                    WeakAuras.ScanEvents("TRAP_BANDAGE")
                end)
            end
        end

        -- The trigger state. The icon (`place` false) shows while it can be used; the placeholder
        -- shows always, with the swipe while it cools down.
        function M.trigger(allstates, place, event, unit, spellId)
            M.track(event, unit, spellId)

            local cooling, finish = M.cooling()

            if not place then
                if cooling then
                    return state.hide(allstates)
                end

                return state.show(allstates, { progressType = "static", autoHide = false })
            end

            return state.show(allstates, {
                progressType = cooling and "timed" or "static",
                duration = cooling and M.duration or false,
                expirationTime = cooling and finish or false,
                autoHide = false,
            })
        end

        return M
    end,
}
