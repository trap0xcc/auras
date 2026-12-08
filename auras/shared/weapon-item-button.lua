-- The trigger sets the item and the weapon slot it goes on; the button starts empty, and hides in combat.
require("secure-button").attachTo(aura_env, "button", { attributes = { type = "item" }, hideInCombat = true })
