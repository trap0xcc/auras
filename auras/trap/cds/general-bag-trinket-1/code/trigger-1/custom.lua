-- Cooldown of bag trinket number 1 (see trinket-swap).
return function(allstates)
    return require("trinket-swap").cooldown(allstates, 1)
end
