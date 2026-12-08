-- An icon for something you carry, wear or know, which a click uses: an item in your bags, an equipped
-- trinket or a spell. The aura's own native triggers decide when it is useful (low health or mana, and
-- the cooldown where the item or spell is fixed); this shows the icon while there is something to use
-- and sets the button over it to match, so a click can only ever do what the icon says.
--
-- An aura whose item changes (the best potion you carry) cannot use a native cooldown trigger: it asks
-- `itemReady`, which hides it while on cooldown and looks again when the cooldown ends.
return {
    name = "action-icon",
    dependencies = { "item-info", "player-state", "secure-attribute", "single-state" },
    init = function(require)
        local items, character = require("item-info"), require("player-state")
        local button, state = require("secure-attribute"), require("single-state")
        local M = {}
        local waiting = setmetatable({}, { __mode = "k" })

        -- Whether a cooldown (start, duration) is over; if not, look again when it is.
        local function ready(allstates, start, duration)
            if duration <= 0 then
                return true
            end

            local finish = start + duration

            if waiting[allstates] ~= finish then
                waiting[allstates] = finish
                C_Timer.After(math.max(finish - GetTime(), 0) + 0.1, function()
                    WeakAuras.ScanEvents("FA_REGEN_CHECK")
                end)
            end

            return false
        end

        local function hide(allstates, btn)
            button.set(btn, "macrotext", nil)

            return state.hide(allstates)
        end

        -- Whether item `id` is off cooldown, for an aura whose item changes (the best potion you carry)
        -- and so cannot use the game's own cooldown trigger. While it is on cooldown a timer asks every
        -- aura listening for FA_REGEN_CHECK to look again when it ends.
        function M.itemReady(allstates, id)
            return ready(allstates, character.itemCooldown(id))
        end

        -- Show the icon for item `id` (nil: nothing to use, hide it), with the button `btn` (from
        -- secure-button.attach) set to use it. `cooling`: the item is on cooldown, so the icon hides
        -- but the button keeps the item. A button cannot change in combat: if the macro were cleared
        -- while the item cools down, an icon that comes back mid-fight would do nothing when pressed.
        -- `onYou`: always on yourself, whoever is targeted (a bandage would go to a friendly target).
        function M.item(allstates, btn, id, cooling, onYou)
            if not id then
                return hide(allstates, btn)
            end

            button.set(btn, "macrotext", (onYou and "/use [@player] item:" or "/use item:") .. id)

            if cooling then
                return state.hide(allstates)
            end

            return state.show(allstates, {
                itemId = id, name = items.name(id) or false, icon = items.icon(id) or false,
                stacks = C_Item.GetItemCount(id) or 0, progressType = "static", autoHide = false,
            })
        end

        return M
    end,
}
