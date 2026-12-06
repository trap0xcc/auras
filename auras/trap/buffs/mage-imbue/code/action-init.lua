-- The scroll to use is set by the trigger (it knows which imbue you chose and carry); the
-- button starts empty so it does nothing until there is a scroll to read.
require("secure-button").attachTo(aura_env, "imbueButton", {
    attributes = { type = "item" },
    hideInCombat = true,
})
