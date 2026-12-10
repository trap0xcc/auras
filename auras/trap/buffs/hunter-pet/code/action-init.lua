-- The trigger sets the macro (Call Pet or Revive Pet); the button starts empty, and hides in combat.
require("secure-button").attachTo(aura_env, "button", { attributes = { type = "macro" }, hideInCombat = true })
