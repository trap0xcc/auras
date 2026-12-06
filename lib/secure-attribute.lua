-- Change an attribute (the macro, the item) of an aura's click button from trigger code. A secure
-- button cannot change in combat, so nothing happens then; the next call after combat sets it.
--
-- This is apart from secure-button on purpose: a trigger only ever sets an attribute, and should not
-- carry the code that builds the button (that belongs to the aura's init action).
return {
    name = "secure-attribute",
    dependencies = {},
    init = function(require)
        local M = {}

        -- `btn` is a button made by secure-button.attach (nil while it does not exist yet); nil as the
        -- value clears the attribute.
        function M.set(btn, attribute, value)
            if btn and not InCombatLockdown() then
                btn:SetAttribute(attribute, value)
            end
        end

        return M
    end,
}
