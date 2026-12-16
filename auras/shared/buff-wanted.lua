-- True while this aura's buff is missing or running out (buff-wanted.wanted).
return function()
    return require("buff-wanted").wanted(aura_env.id)
end
