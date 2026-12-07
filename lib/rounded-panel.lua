-- A dark panel with rounded corners, drawn on a frame from seven plain textures: four corners cut
-- from a round texture the game ships (the mask it uses to make portraits round), two edge bands
-- between them and a centre band. ForeverAuras has no rounded background of its own (its tooltip
-- border came out as a square bevelled box; seen in the client 2026-12-07).
--
-- Seen in the client (2026-12-07): the round texture is there, and the corners come out round.
return {
    name = "rounded-panel",
    dependencies = {},
    init = function()
        local M = {}

        M.round = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
        M.plain = "Interface\\Buttons\\WHITE8X8"

        -- Put the panel on `frame` (once; later calls return the pieces made the first time). The
        -- colour is r, g, b, a; `radius` is the corner's size in UI units.
        function M.dress(frame, r, g, b, a, radius)
            if frame.trapPanel then
                return frame.trapPanel
            end

            local pieces = {}

            local function piece(file)
                local texture = frame:CreateTexture(nil, "BACKGROUND")

                texture:SetTexture(file)
                texture:SetVertexColor(r, g, b, a)
                pieces[#pieces + 1] = texture

                return texture
            end

            -- The corners: a quarter of the round texture each, in the frame's corners.
            local corners = {}

            for _, c in ipairs({
                { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 },
                { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 },
            }) do
                local texture = piece(M.round)

                texture:SetTexCoord(c[2], c[3], c[4], c[5])
                texture:SetSize(radius, radius)
                texture:SetPoint(c[1], frame, c[1])
                corners[c[1]] = texture
            end

            -- Between the top corners, between the bottom ones, and the full width in the middle:
            -- nothing overlaps, so the colour is even everywhere.
            local top = piece(M.plain)

            top:SetPoint("TOPLEFT", corners.TOPLEFT, "TOPRIGHT")
            top:SetPoint("BOTTOMRIGHT", corners.TOPRIGHT, "BOTTOMLEFT")

            local bottom = piece(M.plain)

            bottom:SetPoint("TOPLEFT", corners.BOTTOMLEFT, "TOPRIGHT")
            bottom:SetPoint("BOTTOMRIGHT", corners.BOTTOMRIGHT, "BOTTOMLEFT")

            local middle = piece(M.plain)

            middle:SetPoint("TOPLEFT", corners.TOPLEFT, "BOTTOMLEFT")
            middle:SetPoint("BOTTOMRIGHT", corners.BOTTOMRIGHT, "TOPRIGHT")

            frame.trapPanel = pieces

            return pieces
        end

        return M
    end,
}
