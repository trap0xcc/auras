-- Cooldown of bag trinket number 2 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").cooldown(allstates, 2)
end
