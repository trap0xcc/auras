-- The small pieces the list panels share (the shopping list beside the auction window, the two beside
-- the mailbox, the one beside the bank): a line of text, the panel's own look, and its rows of items.
return {
    name = "panel",
    dependencies = { "item-info", "rounded-panel" },
    init = function(require)
        local items = require("item-info")
        local M = {}

        -- Space between a panel's edge and what is in it, on every side.
        M.pad = 10

        -- A font string on `parent` at `point`, offset by x and y.
        function M.label(parent, font, point, x, y, text)
            local s = parent:CreateFontString(nil, "OVERLAY", font)

            s:SetPoint(point, x, y)
            s:SetText(text or "")

            return s
        end

        -- A panel `width` wide: above the game's windows, taking the mouse, on a dark rounded
        -- background like the Combat bar's (same colour and corners), hidden until its list has
        -- something to show.
        function M.base(panel, width)
            panel:SetFrameStrata("HIGH")
            panel:SetWidth(width)
            panel:EnableMouse(true)
            panel:Hide()

            require("rounded-panel").dress(panel, 0, 0, 0, 0.8, 6)
        end

        -- Row `index` of a panel's list, made the first time it is asked for: a frame of `kind`
        -- ("Button" for a row that takes clicks) `height` high under the panel's head, with an item's
        -- icon and name, and the tooltip of the row's `item` on hover. Returns the row, and true when
        -- it was just made, for the caller to add its own columns. `extra(row)`, if given, adds lines
        -- under that tooltip.
        function M.row(panel, index, kind, width, height, extra)
            local line = panel.rows[index]

            if line then
                return line, false
            end

            line = CreateFrame(kind, nil, panel)
            line:SetSize(width - 2 * M.pad, height)
            line:SetPoint("TOPLEFT", M.pad, 2 - M.pad - index * height)

            line.icon = line:CreateTexture(nil, "ARTWORK")
            line.icon:SetSize(height - 2, height - 2)
            line.icon:SetPoint("LEFT")

            line.text = M.label(line, "GameFontHighlightSmall", "LEFT", height + 2, 0)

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

            panel.rows[index] = line

            return line, true
        end

        -- Sorts a list of entries (each with an item `id`) by the item's name, then its id. Entries
        -- that `last(entry)` is true for, if given, come after all the others.
        function M.sort(list, last)
            table.sort(list, function(a, b)
                local p, q = last and last(a) and 1 or 0, last and last(b) and 1 or 0

                if p ~= q then
                    return p < q
                end

                local x, y = items.name(a.id) or "", items.name(b.id) or ""

                if x ~= y then
                    return x < y
                end

                return a.id < b.id
            end)
        end

        -- One row per entry of `list`, from `row(index)` (which makes it the first time): the
        -- entry's item icon and name, then whatever `fill(line, entry)` adds. Rows left over from a
        -- longer list are hidden.
        function M.show(panel, list, row, fill)
            for index, entry in ipairs(list) do
                local line = row(index)

                line.icon:SetTexture(items.icon(entry.id) or 134400)
                line.text:SetText(items.name(entry.id) or "?")
                fill(line, entry)
                line:Show()
            end

            for index = #list + 1, #panel.rows do
                panel.rows[index]:Hide()
            end
        end

        -- The panel's width with its name column as wide as the longest of the first `count` names
        -- (`least` at least, and 6 more to keep it off the amounts), `other` being the width of
        -- the rest of a row (the icon and the amounts). Each of those rows is made that wide, so a
        -- short list has no gap between the names and the amounts.
        function M.fit(panel, count, least, other)
            local names = least

            for index = 1, count do
                names = math.max(names, math.ceil(panel.rows[index].text:GetStringWidth()) + 6)
            end

            for index = 1, count do
                panel.rows[index]:SetWidth(names + other)
            end

            return 2 * M.pad + names + other
        end

        return M
    end,
}
