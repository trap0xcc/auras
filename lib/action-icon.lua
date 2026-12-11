-- An icon for something you carry, wear or know, which a click uses: an item in your bags, an equipped
-- trinket or a spell. This trigger says whether there is something to use (`available`, which the
-- aura's conditions read) and sets the button over the icon to match, so a click can only ever do
-- what the icon says. It is the aura's active trigger: the button's tooltip reads its state.
--
-- The cooldown is the aura's own native trigger's, shown always, as the icon's swipe and nothing
-- else: in combat its numbers are secret to code (and to its onCooldown condition, which errored),
-- so the icon looks the same in and out of a fight. Not available, the icon is grey and dim;
-- otherwise in colour and half lit, and fully lit while the aura's own health or mana condition is
-- met too.
return {
    name = "action-icon",
    dependencies = { "item-info", "secure-attribute", "settings", "single-state" },
    init = function(require)
        local items = require("item-info")
        local button, state = require("secure-attribute"), require("single-state")
        local M = {}

        -- Show the icon for item `id`, with the button `btn` (from secure-button.attach) set to use
        -- it. `onYou`: always on yourself, whoever is targeted (a bandage would go to a friendly
        -- target). Nil `id`, nothing to use: the button is cleared, and the icon stays, greyed (a
        -- placed icon is always there, so the bar reads as a bar), as item `wanted` (its picture and
        -- tooltip: what the low-stock reminder asks for, the trinket worn), else with picture `icon`.
        -- `extra`: more fields for the state (a trinket's `always`).
        function M.item(allstates, btn, id, onYou, wanted, icon, extra)
            local fields

            if not id then
                button.set(btn, "macrotext", nil)

                fields = {
                    available = false, itemId = wanted or false, name = wanted and items.name(wanted) or false,
                    icon = wanted and items.icon(wanted) or icon or false, stacks = false, progressType = "static",
                    autoHide = false,
                }
            else
                button.set(btn, "macrotext", (onYou and "/use [@player] item:" or "/use item:") .. id)

                fields = {
                    available = true, itemId = id, name = items.name(id) or false, icon = items.icon(id) or false,
                    stacks = C_Item.GetItemCount(id) or 0, progressType = "static", autoHide = false,
                }
            end

            for key, value in pairs(extra or {}) do
                fields[key] = value
            end

            return state.show(allstates, fields)
        end

        -- The spell each Combat aura casts (setting-list's combat list: name, aura, spell).
        local spells

        -- Whether Combat aura `id`'s spell is known. The button keeps the macro its init gave it: a
        -- click on a spell not known does nothing.
        function M.spell(allstates, id)
            if not spells then
                spells = {}

                for _, action in ipairs(require("settings").list.combat) do
                    spells[action[2]] = action[3]
                end
            end

            local spell = spells[id]

            if not spell then
                return state.hide(allstates)
            end

            return state.show(allstates, {
                available = not IsSpellKnown or IsSpellKnown(spell), spellId = spell, progressType = "static",
                autoHide = false,
            })
        end

        return M
    end,
}
