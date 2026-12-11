-- The trinket in slot 2, if it has something to use; else greyed, as the trinket worn there, or an
-- empty trinket slot.
return function(allstates)
    return require("action-icon").item(allstates, aura_env.button, require("player-state").onUse(14), nil,
        GetInventoryItemID("player", 14), "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket")
end
