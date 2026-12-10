require("secure-button").attachTo(aura_env, "button", {
    macro = "/cast [@player] Lay on Hands",
    tooltipSpell = function() return 633 end,
})
