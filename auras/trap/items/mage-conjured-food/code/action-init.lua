-- The macro is set by the trigger (it knows which rank to conjure); the button starts empty.
if not InCombatLockdown() and aura_env.region then
    aura_env.button = require("secure-button").attach(
        aura_env.region, aura_env.button,
        { attributes = { type = "macro" }, hideInCombat = true }
    )
end
