-- Which spell or item started a cooldown, so a cooldown aura can show that icon instead of the one
-- it tracks: a cooldown shared with another spell (Fire Blast and Ice Lance), or by every item of a
-- kind (every bomb, every potion). The aura keeps the game's own cooldown trigger for the timing and
-- adds a trigger state updater with one always-on state: the icon, and the item or spell id the
-- click button's tooltip names. That trigger is the active one (its state is what the tooltip reads);
-- the swipe is the game trigger's timer (progressSource).
--
-- What you used is read from UNIT_SPELLCAST_SUCCEEDED (your own casts are readable in combat), and an
-- item is matched through the spell it casts (C_Item.GetItemSpell).
return {
    name = "cooldown-cause",
    dependencies = { "item-info", "single-state" },
    init = function(require)
        local items, state = require("item-info"), require("single-state")
        local M = {}

        -- What was used last, in the aura's saved data (aura_env.saved), so a /reload keeps it: a
        -- shared cooldown can outlast one (seen in the client: after a /reload the gem's icon fell
        -- back to Mana Ruby while a Mana Jade cooled down).
        local function remembered(env)
            env.saved = env.saved or {}

            return env.saved
        end

        -- The first of `candidates` you carry, or nil.
        local function carried(candidates)
            for _, item in ipairs(candidates) do
                if C_Item.GetItemCount and (C_Item.GetItemCount(item) or 0) > 0 then
                    return item
                end
            end

            return nil
        end

        -- The spell id of a successful cast of yours, or nil for any other event.
        local function cast(event, unit, spellId)
            if event == "UNIT_SPELLCAST_SUCCEEDED" and unit == "player" and spellId
                and not (issecretvalue and issecretvalue(spellId)) then
                return spellId
            end

            return nil
        end

        -- A spell cooldown aura. `own` is the spell it tracks and `sharing` the names of other spells
        -- that start the same cooldown; the icon is that of whichever of them you cast last (every
        -- rank counts, they are matched by name).
        function M.spell(allstates, env, event, unit, spellId, own, sharing)
            local id = cast(event, unit, spellId)
            local nameOf = C_Spell.GetSpellName
            local name = id and nameOf and nameOf(id)

            if name then
                local found = name == nameOf(own)

                for _, other in ipairs(sharing) do
                    found = found or name == other
                end

                if found then
                    remembered(env).cause = id
                end
            end

            local spell = remembered(env).cause or own

            return state.show(allstates, { icon = C_Spell.GetSpellTexture(spell) or false, spellId = spell })
        end

        -- An item cooldown aura. `candidates` are the item ids that start the cooldown, the first being
        -- the one it tracks; the icon is that of the one whose spell you cast last.
        function M.item(allstates, env, event, unit, spellId, candidates)
            local id = cast(event, unit, spellId)
            local info = C_Item.GetItemSpell or GetItemSpell

            -- Which spell each candidate casts, asked once and again after any other event (the game may
            -- not have had an item loaded the first time), not on every cast.
            if not id then
                env.itemSpells = nil
            elseif info then
                if not env.itemSpells then
                    env.itemSpells = {}

                    for _, item in ipairs(candidates) do
                        local _, itemSpell = info(item)

                        if itemSpell then
                            env.itemSpells[itemSpell] = env.itemSpells[itemSpell] or item
                        end
                    end
                end

                local item = env.itemSpells[id]

                if item then
                    remembered(env).cause = item
                end
            end

            -- Nothing used yet: the one you carry, else the first listed.
            local item = remembered(env).cause or carried(candidates) or candidates[1]

            return state.show(allstates, { icon = items.icon(item) or false, itemId = item })
        end

        return M
    end,
}
