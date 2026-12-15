-- TrapKit's dark panels with rows of items (the shopping list beside the auction window, the two
-- beside the mailbox, the one beside the bank, the stock overview): each entry's `id` is an item,
-- and its row shows the item's icon and name and, on hover, the item's tooltip. Everything else is
-- the kit's panel (base, label, pad, fit).
return {
    name = "item-panel",
    dependencies = { "item-info", "panel" },
    init = function(require)
        local items, panel = require("item-info"), require("panel")
        local M = setmetatable({}, { __index = panel })

        -- The name and icon of each entry's item, which the kit's panel sorts and shows by.
        local function named(list)
            for _, entry in ipairs(list) do
                entry.name, entry.icon = items.name(entry.id), items.icon(entry.id)
            end
        end

        -- Row `index`, as the kit's (see panel.row), with the tooltip of the row's `item` on hover;
        -- `extra(row)`, if given, adds lines under it. A row with no item shows none.
        function M.row(p, index, kind, width, height, extra)
            local line, new = panel.row(p, index, kind, width, height)

            if new then
                line:SetScript("OnEnter", function(self)
                    if self.item then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetHyperlink("item:" .. self.item .. ":0:0:0:0:0:0:0")

                        if extra then
                            extra(self)
                        end

                        GameTooltip:Show()
                    end
                end)

                line:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
            end

            return line, new
        end

        -- Sorts by the items' names, then their ids (see panel.sort).
        function M.sort(list, last)
            named(list)
            panel.sort(list, last)
        end

        -- One row per entry, with its item's icon and name (see panel.show).
        function M.show(p, list, row, fill)
            named(list)
            panel.show(p, list, row, fill)
        end

        return M
    end,
}
