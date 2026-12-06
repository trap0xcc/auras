-- The ticker runs later, when aura_env is some other aura's; keep this aura's own.
local env = aura_env

require("secure-button").attachTo(aura_env, "swiftnessPotButton", { macro = "/use Swiftness Potion", hideInCombat = true })

-- Tells the Swiftness and Swim Speed auras when you start or stop swimming.
if env.swimTicker then
    env.swimTicker:Cancel()
end

env.isSwimming = IsSwimming()

env.swimTicker = C_Timer.NewTicker(0.5, function()
    local swimming = IsSwimming()

    if swimming ~= env.isSwimming then
        env.isSwimming = swimming
        WeakAuras.ScanEvents("FA_SWIMMING_CHANGED", swimming)
    end
end)
