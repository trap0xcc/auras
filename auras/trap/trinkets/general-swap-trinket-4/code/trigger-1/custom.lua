-- Ready spare trinket number 4 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").update(allstates, aura_env.button, 4)
end
