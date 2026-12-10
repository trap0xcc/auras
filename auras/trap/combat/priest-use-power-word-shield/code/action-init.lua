require("secure-button").attachTo(aura_env, "button", {
    macro = "/cast [@player] Power Word: Shield",
    tooltipSpell = function() return 17 end,
})
