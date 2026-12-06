--@debug@
require("log").print("evocate", "init", InCombatLockdown() and "in combat" or "out of combat")
--@end-debug@

require("secure-button").attachTo(aura_env, "evocButton", { macro = "/cast Evocation", tooltipSpell = function() return 12051 end })
