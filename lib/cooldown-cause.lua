-- Which spell or item started a cooldown, so a cooldown aura can show that icon instead of the one
-- it tracks: a cooldown shared with another spell (Fire Blast and Ice Lance), or by every item of a
-- kind (every bomb, every potion). The aura keeps the game's own cooldown trigger for the timing and
-- adds a trigger state updater with one always-on state: the icon, and the item or spell id the
-- click button's tooltip names. That trigger is the active one (its state is what the tooltip reads);
-- the swipe is the game trigger's timer (progressSource).
--
-- What you used is read from UNIT_SPELLCAST_SUCCEEDED (your own casts are readable in combat), and an
-- item is matched through the spell it casts (C_Item.GetItemSpell): an item the aura lists, else
-- (potions, bombs) one in your bags of the same kind as a listed one, so a potion or explosive
-- missing from the lists is still named.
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

        local function secret(value)
            return issecretvalue ~= nil and issecretvalue(value)
        end

        -- The spell id of a successful cast of yours, or nil for any other event.
        local function cast(event, unit, spellId)
            if event == "UNIT_SPELLCAST_SUCCEEDED" and unit == "player" and spellId and not secret(spellId) then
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

        -- The spell an item casts when used, or false; asked once per item until the caches are
        -- emptied (see M.item).
        local function spellOf(env, item)
            local known = env.spellOf[item]

            if known == nil then
                local info = C_Item.GetItemSpell or GetItemSpell
                local _, spell = info(item)

                known = spell and not secret(spell) and spell or false
                env.spellOf[item] = known
            end

            return known
        end

        -- The item in your bags (the reagent bag too) whose use casts spell `id` and whose kind is one
        -- of `kinds`, or nil. Read when the cast is reported; the last of a stack may already be gone.
        local function inBags(env, id, kinds)
            for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
                for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                    local info = C_Container.GetContainerItemInfo(bag, slot)
                    local item = info and info.itemID

                    if item and not secret(item) and spellOf(env, item) == id and kinds[items.kind(item)] then
                        return item
                    end
                end
            end

            return nil
        end

        -- An item cooldown aura. `candidates` are item ids that start the cooldown, the first being
        -- the one it tracks; the icon is that of the item whose spell you cast last. With `byKind`,
        -- an item that is not listed counts too when it is of the same kind (item class and
        -- subclass) as one listed: found in your bags by its spell.
        function M.item(allstates, env, event, unit, spellId, candidates, byKind)
            local id = cast(event, unit, spellId)

            -- What each spell casts (an item, or false for none), asked again after any other event (the
            -- game may not have had an item loaded the first time, or your bags changed), not on every
            -- cast. The candidates are asked first, so a listed item wins and costs no bag scan.
            if not id then
                env.causes = nil
            elseif C_Item.GetItemSpell or GetItemSpell then
                if not env.causes then
                    env.causes, env.spellOf, env.kinds = {}, {}, {}

                    for _, item in ipairs(candidates) do
                        local spell = spellOf(env, item)

                        if spell then
                            env.causes[spell] = env.causes[spell] or item
                        end

                        local kind = byKind and items.kind(item)

                        if kind then
                            env.kinds[kind] = true
                        end
                    end
                end

                if env.causes[id] == nil then
                    env.causes[id] = byKind and inBags(env, id, env.kinds) or false
                end

                if env.causes[id] then
                    remembered(env).cause = env.causes[id]
                end
            end

            -- Nothing used yet: the one you carry, else the first listed.
            local item = remembered(env).cause or carried(candidates) or candidates[1]

            return state.show(allstates, { icon = items.icon(item) or false, itemId = item })
        end

        return M
    end,
}
