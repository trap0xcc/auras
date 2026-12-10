require("secure-button").attachTo(aura_env, "button", {
    macro = "/cast [@player] Blessing of Protection",
    tooltipSpell = function() return 1022 end,
})
