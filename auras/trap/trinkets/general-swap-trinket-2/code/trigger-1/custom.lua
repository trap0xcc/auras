-- Ready spare trinket number 2 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").update(allstates, aura_env.button, 2)
end
