-- The macro is set by the trigger (it knows which item you carry); the button starts empty.
require("secure-button").attachTo(aura_env, "button", { attributes = { type = "macro" } })
