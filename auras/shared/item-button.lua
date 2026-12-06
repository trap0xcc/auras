-- The item to use is set by the trigger (it knows which one you carry); the button starts empty.
-- It is always used on yourself: a scroll would otherwise go to a friendly target you have selected.
require("secure-button").attachTo(aura_env, "button", {
    attributes = { type = "item", unit = "player" },
    hideInCombat = true,
})
