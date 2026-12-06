-- The macro is set by the trigger (it knows which camp item you chose and carry); the button
-- starts empty so it does nothing until there is something to put down.
require("secure-button").attachTo(aura_env, "campButton", { attributes = { type = "macro" }, onKeyDown = true, hideInCombat = true })
