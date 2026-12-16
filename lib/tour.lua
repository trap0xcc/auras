-- The first-run tour: five small panels, one after another, each beside a part of the pack with
-- an outline round it, saying what it is for. Shown on the frame after the pack loads (after the OK
-- of the "not played with" notice, when that is up) on an account, and at each login after that
-- until it is finished: Done on the last step or Skip sets the settings'
-- `welcomed`, nothing else does. The Tour button in the settings window shows it again, and
-- finishing it there sets the flag too. Back, Next (Done on the last) and Skip step through it;
-- Escape closes it, and so does a fight, leaving it for the next login. The step shown is kept
-- (the settings' saved table, `tour`), so the next login or /reload goes on from it; the Tour
-- button starts again from the first.
--
-- Where each part is (see docs/architecture.md, "First-run tour"): a bar is the box round its icons
-- that show now (TrapAurasIcons, by their group); with none showing, one icon where its group's
-- definition puts the first. The Combat and Trinket bars are where combat-bar places them, and the minimap button is
-- LibDBIcon's.
return {
    name = "tour",
    dependencies = { "settings", "aura-settings", "panel", "combat-bar", "untested", "log" },
    init = function(require)
        local settings, panel = require("settings"), require("panel")
        local auras = require("aura-settings")
        local M = {}

        local WIDTH, ROW, GAP = 280, 22, 12

        -- The size of one icon of the Items, Buffs and Cooldown bars (every aura of those groups).
        local ICON_W, ICON_H = 52, 42

        -- How much of its box a group's selfPoint is in from the left and from the bottom.
        local FRACTION = { RIGHT = { 1, 0.5 }, LEFT = { 0, 0.5 }, BOTTOM = { 0.5, 0 } }

        local EMPTY = "Nothing is showing here right now: it fills as you need it."

        -- Each step: its title and text; where the panel goes (below, above or beside); what it
        -- outlines (a group's icons, the Combat and Trinket bars, or the minimap button); and where
        -- that is when it cannot be found: for a bar, `group` (its group's xOffset, yOffset and selfPoint,
        -- which a test keeps equal to the definition), where its one first icon goes; else `at`, from
        -- the screen's centre, or from its top right corner with `corner`. When it cannot be found,
        -- `missing` goes after the text.
        -- A dynamic group centres its icons across the way it grows (gridType "VL", "VR", "HU") and
        -- puts its selfPoint at the offset from UIParent's centre (anchorPoint CENTER): with one
        -- icon, its box is that icon, with that point at the offset.
        M.steps = {
            { title = "Items bar", side = "below", bar = "Items", missing = EMPTY, group = { x = -350, y = 160, point = "RIGHT" },
              text = "What items you are running low on. This displays differently if you are in town resting or out in"
                  .. " the world. Right-click an icon for its options." },
            { title = "Buffs bar", side = "below", bar = "Buffs", missing = EMPTY, group = { x = 0, y = 380, point = "BOTTOM" },
              text = "Buffs you could have up but don't. Click an icon to cast. Right-click an icon for its options." },
            { title = "Cooldown bar", side = "below", bar = "CDs", missing = EMPTY, group = { x = 350, y = 160, point = "LEFT" },
              text = "Your abilities and items while they cool down, with the time left." },
            { title = "Combat bar", side = "above", bar = "combat", at = { -100, -224, 100, -134 },
              text = "What you reach for in a fight, in one place. Trinkets appear beside it. Right-click for options." },
            { title = "TrapAuras Minimap Button", side = "beside", bar = "minimap", at = { -230, -60, -200, -30 }, corner = true,
              missing = "If you cannot see it, another addon may have tucked it away.",
              text = "Click it for settings. Right-click to pick a profile (how you play)." },
        }

        local frame

        -- A frame's box { left, bottom, right, top } in UIParent's units, nil while it has none.
        local function box(f)
            local l, b, w, h = f:GetRect()

            if not l then
                return nil
            end

            local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()

            return { l * s, b * s, (l + w) * s, (b + h) * s }
        end

        local function union(a, b)
            if not a then
                return b
            end

            return { math.min(a[1], b[1]), math.min(a[2], b[2]), math.max(a[3], b[3]), math.max(a[4], b[4]) }
        end

        -- Where step `step`'s part is now, and whether it was found (false: the fallback place).
        function M.where(step)
            local cx, cy = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
            local out

            if step.bar == "combat" then
                -- combat-bar's places are from the screen's centre, in UIParent's units.
                local f = require("combat-bar").frame()

                for _, part in pairs({ not f.combat.empty and f.combat or nil, f.trinkets }) do
                    out = union(out, { cx + part.x - part.w / 2, cy + part.y - part.h / 2, cx + part.x + part.w / 2,
                        cy + part.y + part.h / 2 })
                end
            elseif step.bar == "minimap" then
                local icons = LibStub and LibStub("LibDBIcon-1.0", true)
                local button = icons and icons.GetMinimapButton and icons:GetMinimapButton("TrapAuras")

                out = button and button:IsVisible() and box(button)
            else
                for id, region in pairs(_G.TrapAurasIcons or {}) do
                    if auras.bar(id, true) == step.bar and region:IsVisible() then
                        out = union(out, box(region))
                    end
                end
            end

            if out then
                return out, true
            end

            local group = step.group

            if group then
                local f = FRACTION[group.point]
                local l, b = cx + group.x - f[1] * ICON_W, cy + group.y - f[2] * ICON_H

                return { l, b, l + ICON_W, b + ICON_H }, false
            end

            local x, y, at = step.corner and 2 * cx or cx, step.corner and 2 * cy or cy, step.at

            return { x + at[1], y + at[2], x + at[3], y + at[4] }, false
        end

        local function button(text, onClick)
            local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")

            b:SetSize(64, ROW)
            b:SetText(text)
            b:SetScript("OnClick", function()
                --@debug@
                require("log").print("tour", "click", text, frame.step)
                --@end-debug@
                onClick()
            end)

            return b
        end

        local function build()
            frame = CreateFrame("Frame", "TrapAurasTour", UIParent)
            panel.base(frame, WIDTH)
            frame:SetClampedToScreen(true)

            frame.title = panel.label(frame, "GameFontNormal", "TOPLEFT", panel.pad, -panel.pad)
            frame.text =panel.label(frame, "GameFontHighlight", "TOPLEFT", panel.pad, -panel.pad - 20)
            frame.text:SetWidth(WIDTH - 2 * panel.pad)
            frame.text:SetJustifyH("LEFT")

            frame.skip = button("Skip", M.finish)
            frame.skip:SetPoint("BOTTOMLEFT", panel.pad, panel.pad)
            frame.next = button("Next", function()
                if frame.step == #M.steps then
                    return M.finish()
                end

                M.show(frame.step + 1)
            end)
            frame.next:SetPoint("BOTTOMRIGHT", -panel.pad, panel.pad)
            frame.back = button("Back", function()
                M.show(frame.step - 1)
            end)
            frame.back:SetPoint("RIGHT", frame.next, "LEFT", -4, 0)

            -- The outline round the part, a gold line. A child of the panel, so it goes with it
            -- (Escape included).
            frame.outline = CreateFrame("Frame", nil, frame)

            -- Each edge between two corners, 2 high (across) or 2 wide (up).
            for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
                local line = frame.outline:CreateTexture(nil, "BORDER")

                line:SetColorTexture(1, 0.82, 0, 0.9)
                line:SetPoint(edge[1])
                line:SetPoint(edge[2])

                if edge[3] then
                    line:SetHeight(2)
                else
                    line:SetWidth(2)
                end
            end

            -- The area inside the outline, shaded behind the icons (the lowest layer), so a part
            -- with no icon yet, or a column that is not full, still shows its shape. Not a child of
            -- the panel, which is above the icons: it hides with it.
            frame.fill = CreateFrame("Frame", nil, UIParent)
            frame.fill:SetFrameStrata("BACKGROUND")
            frame.fill:SetAllPoints(frame.outline)

            local shade = frame.fill:CreateTexture(nil, "BACKGROUND")

            shade:SetAllPoints()
            shade:SetColorTexture(0, 0, 0, 0.5)
            frame:SetScript("OnHide", function()
                frame.fill:Hide()
            end)

            -- Not in a fight: a fight closes it, for good.
            frame:RegisterEvent("PLAYER_REGEN_DISABLED")
            frame:SetScript("OnEvent", M.close)

            -- Escape closes it, as it does the game's own windows (it is made once per session).
            table.insert(UISpecialFrames, "TrapAurasTour")
        end

        -- Step `i`, beside its part with the outline round it.
        function M.show(i)
            local step = M.steps[i]

            if not step then
                return M.close()
            end

            local place, found = M.where(step)

            frame.step = i
            settings.place("tour").step = i
            frame.title:SetText(step.title .. "  |cff9d9d9d" .. i .. " / " .. #M.steps .. "|r")
            frame.text:SetText(step.text .. (not found and step.missing and (" " .. step.missing) or ""))
            frame:SetHeight(2 * panel.pad + 20 + frame.text:GetStringHeight() + GAP + ROW)
            frame.back:SetEnabled(i > 1)
            frame.next:SetText(i == #M.steps and "Done" or "Next")
            frame.skip:SetShown(i < #M.steps)

            local l, b, r, t = unpack(place)
            local cx = UIParent:GetWidth() / 2

            frame.outline:ClearAllPoints()
            frame.outline:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - 4, b - 4)
            frame.outline:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", r + 4, t + 4)
            frame:ClearAllPoints()

            if step.side == "below" then
                frame:SetPoint("TOP", UIParent, "BOTTOMLEFT", (l + r) / 2, b - GAP)
            elseif step.side == "above" then
                frame:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (l + r) / 2, t + GAP)
            elseif (l + r) / 2 > cx then
                frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l - GAP, t)
            else
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r + GAP, t)
            end

            frame:Show()
            frame.fill:Show()
        end

        -- From step `from` (the first when left out); not in a fight. True when it opened.
        function M.open(from)
            if InCombatLockdown() then
                return false
            end

            -- The library can start more than once in a session (an install applied while you play
            -- starts it again), each time with a module of its own: a tour another one left up goes,
            -- so there is never more than one.
            local old = _G.TrapAurasTour

            if old and old ~= frame then
                old:Hide()
            end

            if not frame then
                build()
            end

            M.show(M.steps[from] and from or 1)

            return true
        end

        function M.close()
            if frame then
                frame:Hide()
            end
        end

        -- Done or Skip: closed, and this account has been shown round.
        function M.finish()
            settings.welcomed(true)
            settings.place("tour").step = nil
            M.close()
        end

        function M.shown()
            return frame ~= nil and frame:IsShown()
        end

        -- At each login until the tour is finished, on the frame after the library starts (a timer
        -- felt like forever); once per session, and not in a fight, where it waits for the next
        -- login. The "not played with" notice appears at the same moment: the tour waits for its OK.
        -- It opens on the step last shown.
        function M.install()
            C_Timer.After(0, function()
                local other = _G.TrapAurasTour

                -- One already up (from an earlier start of the library) is left as it is.
                if settings.welcomed() or (other and other:IsShown()) then
                    return
                end

                local function resume()
                    return M.open(settings.place("tour").step)
                end

                if require("untested").pending() then
                    require("untested").whenTold(resume)
                else
                    resume()
                end
            end)
        end

        return M
    end,
}
