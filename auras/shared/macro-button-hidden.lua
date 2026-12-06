-- The trigger sets the macro (which trinket, into which slot); the button starts empty.
require("secure-button").attachTo(aura_env, "button", { attributes = { type = "macro" }, hideInCombat = true })
