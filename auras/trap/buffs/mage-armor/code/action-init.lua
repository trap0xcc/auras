-- The spell to cast is set by the trigger (it knows which armor you chose and the best rank you
-- have learned); the button starts empty so it does nothing until there is something to cast.
require("secure-button").attachTo(aura_env, "armorButton", { attributes = { type = "macro" }, hideInCombat = true })
