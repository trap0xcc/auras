-- Lights an icon from a hidden health percent, which a native condition cannot do twice (seen in the
-- client 2026-12-12: only the condition on trigger 1 lit). The percent is a secret value in combat
-- and cannot be compared, so this uses the game's own pattern for secret numbers (the one
-- ForeverAuras uses for secret remaining times): a step curve maps the percent to an alpha, and the
-- answer goes straight to SetAlpha, never read or compared. A copy of the icon at full colour lies
-- over the icon, and its alpha is 1 at or under the line and 0 above it.
--
-- Seen in the client (2026-12-12): CreateCurve, a Step curve and UnitHealthPercent(unit, false,
-- curve) work, on a 0 to 1 scale. Unverified: that the copy is drawn (aura_env.region at init, the
-- icon's field name and the layers are guesses, so nothing here relies on them: the region is looked
-- for again on each refresh and the picture is given by the caller). Every function is looked for
-- first; with one missing the copy stays hidden and the icon is just not lit by health.
return {
    name = "curve-glow",
    dependencies = { "log" },
    init = function(require)
        local M = {}

        -- The curve: 1 from 0% up to the line, 0 above it, on the 0 to 1 scale. The tiny excess
        -- makes the line itself count as lit.
        local function makeCurve(line)
            if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType) then
                return nil
            end

            local curve = C_CurveUtil.CreateCurve()

            curve:SetType(Enum.LuaCurveType.Step)
            curve:AddPoint(0, 1)
            curve:AddPoint(line + 0.0001, 0)

            return curve
        end

        -- The picture to draw: the spell's own (what the icon shows), else the caller's file, else what
        -- the region's icon shows (if it has one).
        local function picture(region, opts)
            if opts.spell and C_Spell and C_Spell.GetSpellTexture then
                local texture = C_Spell.GetSpellTexture(opts.spell)

                if texture then
                    return texture
                end
            end

            if opts.picture then
                return opts.picture
            end

            local icon = region.icon

            if type(icon) == "table" and icon.GetTexture then
                return icon:GetTexture()
            end

            return nil
        end

        -- The copy of the icon on `holder.region`: made the first time it can be, once per region.
        -- It covers the whole region, in the zoom `opts.zoom` (0.2 shows the middle 80%), on the
        -- highest sublevel of the overlay layer. Returns nil while there is no region to put it on.
        local function glowOf(holder, opts)
            local region = holder.region

            if not (region and region.CreateTexture) then
                return nil
            end

            local glow = region.trapGlow

            if not glow then
                glow = region:CreateTexture(nil, "OVERLAY", nil, 7)
                glow:SetAllPoints(region)
                glow:SetAlpha(0)
                glow.trapCurve = makeCurve(opts.line)
                region.trapGlow = glow
            end

            if not glow.trapPicture then
                local file = picture(region, opts)

                if file then
                    local edge = (opts.zoom or 0) / 2

                    glow:SetTexture(file)
                    glow:SetTexCoord(edge, 1 - edge, edge, 1 - edge)

                    -- Copy the icon's own crop when it can be read as numbers, so the copy lies exactly on it.
                    local icon = region.icon

                    if type(icon) == "table" and icon.GetTexCoord then
                        local ulx, uly, llx, lly, urx, ury, lrx, lry = icon:GetTexCoord()

                        if type(ulx) == "number" and type(lry) == "number" then
                            glow:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
                        end
                    end
                    glow.trapPicture = file
                end
            end

            return glow
        end

        -- Sets the copy's alpha from the player's health now (the answer is a secret value in
        -- combat: it goes only to SetAlpha). Safe to call at any time and as often as wished: it
        -- makes the copy when it first can, and hooks the region's showing once.
        function M.update(holder)
            local opts = holder.glowOpts

            if not opts then
                return
            end

            local glow = glowOf(holder, opts)
            local region = holder.region

            if glow and region.HookScript and not region.trapGlowHooked then
                region.trapGlowHooked = true
                region:HookScript("OnShow", function(self)
                    if self.trapGlowHolder then
                        M.update(self.trapGlowHolder)
                    end
                end)
            end

            if region then
                region.trapGlowHolder = holder
            end

            local answer

            if glow and glow.trapCurve and glow.trapPicture and UnitHealthPercent then
                answer = UnitHealthPercent("player", false, glow.trapCurve)
                glow:SetAlpha(answer)
            elseif glow then
                glow:SetAlpha(0)
            end

            --@debug@
            if not holder.glowLogged and (glow or holder.glowTries == 3) then
                holder.glowLogged = true
                local icon = region and region.icon
                local ulx, uly, _, _, _, _, lrx, lry

                if type(icon) == "table" and icon.GetTexCoord then
                    ulx, uly, _, _, _, _, lrx, lry = icon:GetTexCoord()
                end

                require("log").print("curve-glow", "crop", tostring(ulx), tostring(uly), tostring(lrx), tostring(lry),
                    "size", glow and glow.GetWidth and tostring(glow:GetWidth()) or "-",
                    region and region.GetWidth and tostring(region:GetWidth()) or "-",
                    "region", region and "yes" or "no",
                    "icon", type(icon), "texture", glow and "made" or "none",
                    "picture", glow and tostring(glow.trapPicture) or "-",
                    "curve", glow and glow.trapCurve and "made" or "none",
                    "answer", (issecretvalue and issecretvalue(answer)) and "secret" or type(answer))
            end

            holder.glowTries = (holder.glowTries or 0) + 1
            --@end-debug@
        end

        -- Keeps it up to date: now, on the events that change health, and from whatever calls
        -- `holder.glowRefresh` (the aura's trigger runs it each time it does). `opts` is `line`
        -- (a fraction of health), `picture` (a file id) or `spell` (an id), and `zoom`.
        function M.watch(holder, opts)
            holder.glowOpts = opts
            holder.glowRefresh = function()
                M.update(holder)
            end

            local watcher = holder.glowWatcher

            if watcher then
                watcher:UnregisterAllEvents()
            else
                watcher = CreateFrame("Frame")
                holder.glowWatcher = watcher
            end

            watcher:RegisterUnitEvent("UNIT_HEALTH", "player")
            watcher:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
            watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
            watcher:SetScript("OnEvent", holder.glowRefresh)

            M.update(holder)
        end

        return M
    end,
}
