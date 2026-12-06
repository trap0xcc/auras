-- Cooldown of bag trinket number 3 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").cooldown(allstates, 3)
end
