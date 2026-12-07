return function()
    aura_env.scroll = nil

    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local item = C_Container.GetContainerItemInfo(bag, slot)

            if item and item.iconFileID == 237446 then
                local name = C_Item.GetItemNameByID(item.itemID)

                if name and name:match("^Scroll:") then
                    aura_env.scroll = {
                        bag = bag,
                        slot = slot,
                        id = item.itemID,
                        name = name,
                    }

                    aura_env.updated = aura_env.updateMacro and aura_env.updateMacro()

                    --@debug@
                    if not aura_env.updated then
                        require("log").print("comprehend", "macro not updated for", name)
                    end
                    --@end-debug@

                    return true
                end
            end
        end
    end

    if aura_env.updateMacro then
        aura_env.updateMacro()
    end

    return false
end
