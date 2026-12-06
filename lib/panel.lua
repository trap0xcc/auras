-- The small pieces the list panels share (the shopping list beside the auction window, the two beside
-- the mailbox): a line of text, and the panel's own look.
return {
    name = "panel",
    dependencies = {},
    init = function(require)
        local M = {}

        -- A font string on `parent` at `point`, offset by x and y.
        function M.label(parent, font, point, x, y, text)
            local s = parent:CreateFontString(nil, "OVERLAY", font)

            s:SetPoint(point, x, y)
            s:SetText(text or "")

            return s
        end

        -- A panel `width` wide: above the game's windows, taking the mouse, on a dark background,
        -- hidden until its list has something to show.
        function M.base(panel, width)
            panel:SetFrameStrata("HIGH")
            panel:SetWidth(width)
            panel:EnableMouse(true)
            panel:Hide()

            panel.back = panel.back or panel:CreateTexture(nil, "BACKGROUND")
            panel.back:SetAllPoints(panel)
            panel.back:SetTexture("Interface\\Buttons\\WHITE8X8")
            panel.back:SetVertexColor(0, 0, 0, 0.8)
        end

        return M
    end,
}
