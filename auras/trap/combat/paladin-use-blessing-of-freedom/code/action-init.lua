require("secure-button").attachTo(aura_env, "button", {
    macro = "/cast [@player] Blessing of Freedom",
    tooltipSpell = function() return 1044 end,
})
