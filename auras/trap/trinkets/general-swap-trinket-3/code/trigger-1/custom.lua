-- Ready spare trinket number 3 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").update(allstates, aura_env.button, 3)
end
