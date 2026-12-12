-- An icon for something you carry, wear or know, which a click uses: an item in your bags, an equipped
-- trinket or a spell. This trigger shows the icon while there is something to use and sets the button
-- over it to match, so a click can only ever do what the icon says. It is the aura's active trigger:
-- the button's tooltip reads its state.
--
-- The cooldown is the aura's own native trigger's, shown when ready: the icon hides while it cools
-- down (the game works that out, so it holds in combat, where the numbers are secret to code like
-- this). Hidden, its grey placeholder behind it shows, drawing the cooldown's swipe (see combat-bar).
return {
    name = "action-icon",
    dependencies = { "item-info", "secure-attribute", "settings", "single-state" },
    init = function(require)
        local items = require("item-info")
        local button, state = require("secure-attribute"), require("single-state")
        local M = {}

        -- Show the icon for item `id`, with the button `btn` (from secure-button.attach) set to use
        -- it. `onYou`: always on yourself, whoever is targeted (a bandage would go to a friendly
        -- target). Nil `id`, nothing to use: the button is cleared and the icon hides (its grey
        -- placeholder shows). `extra`: more fields for the state (a trinket's `always`).
        function M.item(allstates, btn, id, onYou, extra)
            if not id then
                button.set(btn, "macrotext", nil)

                return state.hide(allstates)
            end

            button.set(btn, "macrotext", (onYou and "/use [@player] item:" or "/use item:") .. id)

            local fields = {
                itemId = id, name = items.name(id) or false, icon = items.icon(id) or false,
                stacks = C_Item.GetItemCount(id) or 0, progressType = "static", autoHide = false,
            }

            for key, value in pairs(extra or {}) do
                fields[key] = value
            end

            return state.show(allstates, fields)
        end

        -- The spell each Combat aura casts (setting-list's combat list: name, aura, spell).
        local spells

        -- Whether there is too little mana (rage, energy) to cast `spell`: C_Spell.IsSpellUsable's
        -- second answer, which leaves the cooldown out. Missing, or an answer the game keeps secret
        -- (in combat), counts as enough: the icon errs on the side of showing.
        local function noMana(spell)
            if not (C_Spell and C_Spell.IsSpellUsable) then
                return false
            end

            local _, short = C_Spell.IsSpellUsable(spell)

            return not (issecretvalue and issecretvalue(short)) and short == true
        end

        -- Show Combat aura `id`'s icon while its spell is known and there is the mana to cast it;
        -- otherwise it hides (its grey placeholder shows). The button keeps the macro its init gave it.
        function M.spell(allstates, id)
            if not spells then
                spells = {}

                for _, action in ipairs(require("settings").list.combat) do
                    spells[action[2]] = action[3]
                end
            end

            local spell = spells[id]

            if not spell or (IsSpellKnown and not IsSpellKnown(spell)) or noMana(spell) then
                return state.hide(allstates)
            end

            return state.show(allstates, { spellId = spell, progressType = "static", autoHide = false })
        end

        return M
    end,
}
