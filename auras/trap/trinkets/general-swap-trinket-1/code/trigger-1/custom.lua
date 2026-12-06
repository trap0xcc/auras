-- Ready spare trinket number 1 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").update(allstates, aura_env.button, 1)
end
