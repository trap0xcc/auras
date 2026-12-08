-- Eight wells on the backdrop, a shade darker than the panel, one where each Combat icon sits (two
-- rows of four, 52 by 42 apart), so an empty place reads as "a button goes here" and not as a blank
-- panel. Plain textures on this aura's own region: nothing to click, and nothing changes while you
-- play.
--
-- The wells fill their places and are parted by hairlines that are darker still. Lines lighter than
-- the wells (the bare panel showing between them) were tried first: around a dim, see-through icon
-- they read as a glow, and removing them only around showing icons left empty wells running into
-- their neighbours (both seen in the client, 2026-12-06). A dark line reads as a border beside an
-- icon and as a divider beside an empty well.
--
-- Everything is placed by its top-left corner on whole units and snapped to the screen's pixels
-- (PixelUtil, where the client has it), and a line is exactly one screen pixel thick, so no line
-- comes out blurred or doubled at an odd UI scale.
local region = aura_env.region
local WIDE, HIGH = 52, 42

if region and region.CreateTexture and not region.trapWells then
    local snap = PixelUtil
    local pixel = 1

    if snap and snap.GetNearestPixelSize and region.GetEffectiveScale then
        pixel = snap.GetNearestPixelSize(1, region:GetEffectiveScale(), 1)
    end

    -- A black block: its top-left corner at (left, top) from the panel's centre.
    local function block(alpha, left, top, width, height)
        local texture = region:CreateTexture(nil, "OVERLAY")

        texture:SetTexture("Interface\\Buttons\\WHITE8X8")
        texture:SetVertexColor(0, 0, 0, alpha)

        if snap and snap.SetSize and snap.SetPoint then
            snap.SetSize(texture, width, height)
            snap.SetPoint(texture, "TOPLEFT", region, "CENTER", left, top)
        else
            texture:SetSize(width, height)
            texture:SetPoint("TOPLEFT", region, "CENTER", left, top)
        end

        return texture
    end

    region.trapWells, region.trapLines = {}, {}

    for row = 0, 1 do
        for column = 0, 3 do
            region.trapWells[#region.trapWells + 1] = block(0.35, (column - 2) * WIDE, (1 - row) * HIGH, WIDE, HIGH)
        end
    end

    -- The dividers: one down each column boundary and down both sides, one across the middle and
    -- across the top and bottom.
    for column = 0, 4 do
        local left = (column - 2) * WIDE - (column == 4 and pixel or 0)

        region.trapLines[#region.trapLines + 1] = block(0.7, left, HIGH, pixel, 2 * HIGH)
    end

    for row = 0, 2 do
        local top = (1 - row) * HIGH + (row == 2 and pixel or 0)

        region.trapLines[#region.trapLines + 1] = block(0.7, -2 * WIDE, top, 4 * WIDE, pixel)
    end
end

-- The panel itself, rounded (see rounded-panel), 2 larger than the places on every side: the least that keeps a square icon's corner
-- inside a corner of radius 6 (it curves in about 1.8), on a frame just below this region
-- so the wells and lines stay on top. This aura's own texture is left clear. Its colour is the list
-- panels' (see panel.base).
if region and not region.trapPanelFrame and CreateFrame then
    local frame = CreateFrame("Frame", nil, region)

    frame:SetPoint("TOPLEFT", region, "TOPLEFT", -2, 2)
    frame:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 2, -2)
    frame:SetFrameLevel(math.max(0, (region.GetFrameLevel and region:GetFrameLevel() or 1) - 1))
    require("rounded-panel").dress(frame, 0, 0, 0, 0.8, 6)
    region.trapPanelFrame = frame
end
