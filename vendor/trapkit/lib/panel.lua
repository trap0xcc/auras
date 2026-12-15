-- The small pieces the dark panels share (settings window, pop-up lists, the list panels beside
-- Blizzard windows): a line of text, the panel's own look, and rows of icon + name.
--
-- Entries of a row list are plain tables: { id = <unique, sortable>, name = "Shown text",
-- icon = <texture path or file id> }; anything else on them is for the caller's own columns.
return {
    name = "panel",
    dependencies = { "rounded-panel" },
    init = function(require)
        local M = {}

        -- Space between a panel's edge and what is in it, on every side.
        M.pad = 10

        -- Icon shown when an entry has none (a question mark).
        M.noIcon = 134400

        -- The room kept clear round a button in a panel's corner (close, settings), and between two
        -- such buttons.
        M.corner = 6

        -- A font string on `parent` at `point`, offset by x and y.
        function M.label(parent, font, point, x, y, text)
            local s = parent:CreateFontString(nil, "OVERLAY", font)

            s:SetPoint(point, x, y)
            s:SetText(text or "")

            return s
        end

        -- Keeps font string `s` inside `width` pixels on one line: text that does not fit is cut
        -- short with "...", never spilling out of its panel or button.
        function M.clip(s, width)
            s:SetWidth(width)
            s:SetWordWrap(false)

            return s
        end

        -- A panel `width` wide: in `strata` (HIGH when not given: above the game's windows), taking
        -- the mouse, on a dark rounded background (black, 80% opaque, 6-unit corners), hidden until
        -- it has something to show. A panel that a game window should cover, as it covers a secure
        -- button beside it, goes in MEDIUM, with the game's windows (TrapPort's).
        function M.base(panel, width, strata)
            panel:SetFrameStrata(strata or "HIGH")
            panel:SetWidth(width)
            panel:EnableMouse(true)
            panel:Hide()

            require("rounded-panel").dress(panel, 0, 0, 0, 0.8, 6)
        end

        -- Row `index` of a panel's list (`panel.rows` must be a table), made the first time it is
        -- asked for: a frame of `kind` ("Button" for a row that takes clicks) `height` high under
        -- the panel's head, with an icon and a text. Returns the row, and true when it was just
        -- made, for the caller to add its own columns. On hover `tooltip(row)`, if given, fills
        -- GameTooltip (the owner is set for it; it is shown afterwards).
        function M.row(panel, index, kind, width, height, tooltip)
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

            if tooltip then
                line:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    tooltip(self)
                    GameTooltip:Show()
                end)

                line:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
            end

            panel.rows[index] = line

            return line, true
        end

        -- Sorts a list of entries by name, then id. Entries that `last(entry)` is true for, if
        -- given, come after all the others.
        function M.sort(list, last)
            table.sort(list, function(a, b)
                local p, q = last and last(a) and 1 or 0, last and last(b) and 1 or 0

                if p ~= q then
                    return p < q
                end

                local x, y = a.name or "", b.name or ""

                if x ~= y then
                    return x < y
                end

                return a.id < b.id
            end)
        end

        -- One row per entry of `list`, from `row(index)` (which makes it the first time): the
        -- entry's icon and name, then whatever `fill(line, entry)` adds. Rows left over from a
        -- longer list are hidden.
        function M.show(panel, list, row, fill)
            for index, entry in ipairs(list) do
                local line = row(index)

                line.icon:SetTexture(entry.icon or M.noIcon)
                line.text:SetText(entry.name or "?")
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
