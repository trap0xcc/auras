-- The small pieces the list panels share (the shopping list beside the auction window, the two beside
-- the mailbox): a line of text, and the panel's own look.
return {
    name = "panel",
    dependencies = { "rounded-panel" },
    init = function(require)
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

        return M
    end,
}
