-- The macro is set by the trigger (it knows the best food you are carrying); the button starts
-- empty so it does nothing until there is food to eat.
require("secure-button").attachTo(aura_env, "foodBuffButton", { attributes = { type = "macro" }, hideInCombat = true })
