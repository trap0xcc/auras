-- The trinket in slot 1, if it has something to use; else greyed, as the trinket worn there, or an
-- empty trinket slot.
return function(allstates)
    return require("action-icon").item(allstates, aura_env.button, require("player-state").onUse(13), nil,
        GetInventoryItemID("player", 13), "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket")
end
