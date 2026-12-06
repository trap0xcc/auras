-- The macro is set by the trigger (it knows the best gem you have learned); the button starts
-- empty so it does nothing until there is a gem to conjure.
if not InCombatLockdown() and aura_env.region then
    aura_env.manaGemButton = require("secure-button").attach(
        aura_env.region, aura_env.manaGemButton,
        { attributes = { type = "macro" }, hideInCombat = true }
    )
end
