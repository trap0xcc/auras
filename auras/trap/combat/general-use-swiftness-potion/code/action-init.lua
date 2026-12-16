-- The macro is set by the trigger (it knows which potion you carry); the button starts empty.
require("secure-button").attachTo(aura_env, "button", { attributes = { type = "macro" } })

-- In water this place drinks the Swim Speed Potion (potion-tiers.forPlace). The game says nothing
-- when you start or stop swimming, so ask IsSwimming twice a second and tell this aura and its
-- placeholder when it changes (FA_SWIMMING_CHANGED). The ticker runs later, when aura_env is some
-- other aura's; keep this aura's own.
local env = aura_env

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
