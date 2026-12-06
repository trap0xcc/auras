-- Cooldown of bag trinket number 4 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").cooldown(allstates, 4)
end
