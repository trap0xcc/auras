-- The backdrop of a bar of fixed icon places (Combat, the Trinket Bar): a well a shade darker than
-- the panel where each icon sits, 52 by 42 apart, so an empty place reads as "a button goes here"
-- and not as a blank panel. How many columns and rows: the Combat bar's settings for its backdrop
-- (combat-bar; it then grows or shrinks to them, its top edge staying put), else as many places as
-- the aura's size holds, with
-- 4 to spare across and down (2 a side). Plain textures on this aura's own region, and nothing
-- changes while you play. On the Combat and Trinket backdrops the region takes a right-click: the
-- one-line menu "Turn the combat bar off" (the trinket bar; tier-menu's attachField), so the field
-- with no action offered still has a way to turn the bar off. Icons and their buttons sit above it.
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
local combat = aura_env.id == "General - Combat Backdrop"
local trinkets = aura_env.id == "General - Trinket Backdrop"

-- The Combat bar's size comes from its settings, the Trinket Bar's from the trinkets worn
-- (combat-bar), and the backdrop is resized to it (combat-bar moves it); any other bar's from the
-- aura's own size.
local function size()
    if combat then
        local columns, rows = require("combat-bar").layout()

        return columns, rows
    elseif trinkets then
        return 1, math.max(1, require("combat-bar").trinketRows())
    end

    if region.GetWidth and region.GetHeight then
        return math.max(1, math.floor((region:GetWidth() - 8) / WIDE + 0.5)),
            math.max(1, math.floor((region:GetHeight() - 8) / HIGH + 0.5))
    end

    return 4, 2
end

local function draw()
    local COLUMNS, ROWS = size()

    if region.trapSize == COLUMNS .. "x" .. ROWS or (InCombatLockdown and InCombatLockdown()) then
        return
    end

    region.trapSize = COLUMNS .. "x" .. ROWS

    if (combat or trinkets) and region.SetRegionWidth and region.SetRegionHeight then
        region:SetRegionWidth(COLUMNS * WIDE + 8)
        region:SetRegionHeight(ROWS * HIGH + 8)
    end

    for _, texture in ipairs(region.trapWells or {}) do
        texture:Hide()
    end

    for _, texture in ipairs(region.trapLines or {}) do
        texture:Hide()
    end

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

    for row = 0, ROWS - 1 do
        for column = 0, COLUMNS - 1 do
            region.trapWells[#region.trapWells + 1] = block(0.35, (column - COLUMNS / 2) * WIDE, (ROWS / 2 - row) * HIGH, WIDE, HIGH)
        end
    end

    -- The dividers: one down each column boundary and down both sides, one across each row
    -- boundary and across the top and bottom.
    for column = 0, COLUMNS do
        local left = (column - COLUMNS / 2) * WIDE - (column == COLUMNS and pixel or 0)

        region.trapLines[#region.trapLines + 1] = block(0.7, left, ROWS / 2 * HIGH, pixel, ROWS * HIGH)
    end

    for row = 0, ROWS do
        local top = (ROWS / 2 - row) * HIGH + (row == ROWS and pixel or 0)

        region.trapLines[#region.trapLines + 1] = block(0.7, -COLUMNS / 2 * WIDE, top, COLUMNS * WIDE, pixel)
    end
end

if region and region.CreateTexture then
    draw()

    -- Drawn again when the bar changes: combat-bar calls it as it moves the backdrop.
    region.trapRedraw = draw

    if combat or trinkets then
        require("tier-menu").attachField(region, combat and "Combat" or "Trinket Bar")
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
