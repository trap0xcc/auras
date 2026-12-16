-- The icon shows when a bar macro of the pack is missing or no longer what the pack offers (a new
-- character, an update), or is turned off in the settings and still there; see bar-macro. A click
-- runs `Macros-Trap`, the macro the line in the README made, which puts them all right. Aura code
-- may not make, edit or remove a macro itself.
require("bar-macro").offer()
require("secure-button").attachTo(aura_env, "button", {
    attributes = { type = "macro", macro = require("bar-macro").updater },
    label = "update the TrapAuras macros",
    -- Hovering says what a click does, which macros it is about, and that a right-click manages
    -- them (tier-menu's Manage macros...).
    tooltipNote = function()
        local _, names = require("bar-macro").stale()

        return "Update TrapAuras macros\n|cffffffffClick to make, rewrite or remove these (it runs your Macros-Trap macro):\n"
            .. table.concat(names or {}, "\n") .. "|r\nRight-click: manage macros (turn each on or off)"
    end,
    hideInCombat = true,
})
