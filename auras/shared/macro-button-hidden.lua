-- The trigger sets the macro (which rank, item or trinket); the button starts empty, and hides in combat.
require("secure-button").attachTo(aura_env, "button", { attributes = { type = "macro" }, hideInCombat = true })
