-- True out of town: not resting in an inn or a city. The sleeping bag's rest does not count (see
-- player-state.inTown).
return function()
    return not require("player-state").inTown()
end
