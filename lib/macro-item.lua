-- A hidden, named button that uses one item or casts one spell, for a line of a macro the user made:
--
--     /click TrapAurasSomething
--
-- Seen in the client (2026-12-06): a /click from a macro runs a button of ours when the button
-- uses an item or casts a spell directly (type "item" or "spell") and acts on the release, which is
-- what a plain /click sends. A button whose action is a macro text receives the click and runs
-- nothing.
return {
    name = "macro-item",
    dependencies = { "log" },
    init = function(require)
        local M = {}

        -- The button called `name`, made the first time it is asked for, whose action is of `kind`
        -- ("item" or "spell"); `unit` is who it acts on (the game's choice when left out). The
        -- caller sets the item or spell, out of combat.
        function M.button(name, kind, unit)
            local button = _G[name]

            if not button then
                button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
                button:RegisterForClicks("AnyUp", "AnyDown")
                button:SetAttribute("useOnKeyDown", false)
                button:SetAttribute("type", kind)
                button:SetAttribute("unit", unit)
                button:SetScript("PostClick", function(self, ...)
                    local down = select(2, ...)
                    --@debug@
                    require("log").print("macro-item", "click", name, tostring((...)), down and "down" or "up", tostring(self.trapItem))
                    --@end-debug@
                    -- A press that found nothing to use says why, in the game's red error text,
                    -- once (on the release, which is when the button acts).
                    if not down and not self.trapItem and self.trapEmpty and UIErrorsFrame then
                        UIErrorsFrame:AddMessage(self.trapEmpty, 1, 0.1, 0.1)
                    end
                end)
            end

            return button
        end

        -- Point the item button called `name` at item `id` (nil: at nothing), making it on first use.
        -- A secure button cannot change in combat: false then, and the caller tries again after.
        -- `unit` is who the item is used on ("player" for a bandage); the game's choice when left out.
        -- `empty` is what a press says when there is no item ("No drink in your bags"); silent when
        -- left out.
        function M.set(name, id, unit, empty)
            if InCombatLockdown() then
                return false
            end

            local button = M.button(name, "item", unit)
            local item = id and ("item:" .. id) or nil

            button.trapEmpty = empty

            if button.trapItem ~= item then
                button.trapItem = item
                button:SetAttribute("item", item)
            end

            return true
        end

        return M
    end,
}
