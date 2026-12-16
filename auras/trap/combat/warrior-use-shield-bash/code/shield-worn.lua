-- True while a shield is worn in the off hand: Shield Bash needs one, so without it the icon hides
-- and its grey placeholder shows.
return function()
    local id = GetInventoryItemID("player", 17)

    return id ~= nil and select(4, C_Item.GetItemInfoInstant(id)) == "INVTYPE_SHIELD"
end
