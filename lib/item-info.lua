-- An item's name and icon as the game knows them right now. Items the game has not loaded answer
-- with a question mark (icon 134400) or nothing: the caller's fallback is used then, and the game
-- is asked to load the item (GET_ITEM_INFO_RECEIVED then refreshes whatever listens for it).
return {
    name = "item-info",
    dependencies = {},
    init = function()
        local M = {}

        function M.icon(id, fallback)
            local icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)

            if icon and icon ~= 134400 then
                return icon
            end

            if C_Item.RequestLoadItemDataByID then
                C_Item.RequestLoadItemDataByID(id)
            end

            return fallback
        end

        function M.name(id)
            return C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or nil
        end

        -- What kind of item it is, as the game's item class and subclass ids joined ("0:1"), or nil
        -- when the game does not say. GetItemInfoInstant answers without the item being loaded.
        function M.kind(id)
            local instant = C_Item.GetItemInfoInstant or GetItemInfoInstant
            local class, subclass

            if instant then
                class, subclass = select(6, instant(id))
            end

            if class == nil or subclass == nil
                or (issecretvalue and (issecretvalue(class) or issecretvalue(subclass))) then
                return nil
            end

            return class .. ":" .. subclass
        end

        -- How many of the item fit in one bag slot, nil while the game has not loaded the item.
        function M.stack(id)
            local info = C_Item.GetItemInfo or GetItemInfo
            local stack = info and select(8, info(id))

            return tonumber(stack)
        end

        return M
    end,
}
