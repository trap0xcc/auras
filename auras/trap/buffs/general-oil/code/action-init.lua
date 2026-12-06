-- The oil to use is set by the trigger (it knows which one you carry); the button starts empty so it
-- does nothing until there is an oil to put on.
require("secure-button").attachTo(aura_env, "oilButton", {
    attributes = { type = "item" },
    hideInCombat = true,
})
