-- The settings window (see docs/settings.md): the project's button on the minimap opens it, and so
-- does a macro with /click <brand.global>Settings should the button ever fail. Escape or the X
-- closes it.
--
-- A setting has a value at each level: every character's, each character's own, each profile's (in
-- a project with profiles). The window edits one level at a time, chosen with the tabs: "Every
-- character", a character (any you have played, picked beside the tab), or the profile in use
-- (another picked or made beside the tab is put in use). A setting shows the value it has at that
-- level; one not set there says so, and shows dimmed what it falls back to. Changing it sets it at
-- that level; Clear takes it away again; Move sends it to another level. Names are picked from what
-- the game says you have.
--
-- The button is a LibDBIcon one, which minimap button managers collect: the project loads LibStub,
-- LibDataBroker-1.1 and LibDBIcon-1.0 (ForeverAuras loads them itself). Without them only the named
-- button for /click is made. Seen in the client (TrapAuras, 2026-12-08): the button, the window, its
-- sections and the mount list.
return {
    name = "settings-window",
    dependencies = { "brand", "settings", "panel", "log", "rounded-panel" },
    init = function(require)
        local BRAND, settings, panel = require("brand"), require("settings"), require("panel")
        local M = {}
        local NAME = BRAND.global .. "Settings"

        local WIDTH, HEIGHT, LEFT, ROW = 640, 560, 130, 22
        local LABEL = 170                                  -- where a setting's control starts
        -- A dropdown is as wide as the window allows (200 to 420: most names fit, and a longer one shows
        -- whole when hovered), and Move and Clear start right after it, in one column, so they never
        -- cover a control (seen in the client: kept at the page's right edge, they covered the
        -- controls in a narrow window). Both are worked out again with the page (M.refresh). The
        -- window is never narrower than a row.
        local CHOICE, BUTTONS = 170, LABEL + 180
        local TOP = -124                                   -- where the settings start
        local HEAD, INDENT, LINE = 28, 14, 20              -- an area heading's height; its sections' indent; a section's line
        local GREY = "|cff9d9d9d"
        -- In a list's names, a divider between groups of lines (a project's menu): a thin rule in a
        -- short gap, never picked.
        local RULE, GAP = "-", 9

        local window, popup, footer, go
        local hooks = {}

        -- Whether a position is being dragged: the settings change at each step, and a redraw then
        -- would throw away the field under the cursor, so the window waits for the button.
        local dragging = false
        local where, owners = "character", {}             -- the level shown, and whose (by level)

        -- The sections in the order the window lists them: those under no area first, in the order
        -- they first appear in setting-list; then each area's under its heading, in `areaOrder`
        -- (setting-list's `areas`: section -> area). A section of only hidden settings is not listed.
        -- Returns the list, and each one's area.
        local AREAS = settings.list.areaOrder or {}

        -- Within its area, a section the list's `mine(section, area, who)` says is this character's
        -- comes first, the others after (TrapAuras' own class and race: asked for in a playtest, so
        -- a setting for every mage can be made from any character, and on a rogue the Mage section
        -- was gone).
        local function mine(name, area)
            return not settings.list.mine or settings.list.mine(name, area, settings.who())
        end

        local function sections()
            local seen, groups, areaOf = {}, { [""] = {} }, {}

            for _, s in ipairs(settings.list) do
                local area = settings.list.areas and settings.list.areas[s.section] or ""

                if not seen[s.section] and not s.hidden then
                    seen[s.section], areaOf[s.section] = true, area
                    groups[area] = groups[area] or {}

                    -- Own first, in the list's order; the rest after.
                    local into = groups[area]

                    if mine(s.section, area) then
                        local at = 1

                        while into[at] and mine(into[at], area) do
                            at = at + 1
                        end

                        table.insert(into, at, s.section)
                    else
                        into[#into + 1] = s.section
                    end
                end
            end

            local list = {}

            for _, area in ipairs({ "", unpack(AREAS) }) do
                for _, name in ipairs(groups[area] or {}) do
                    list[#list + 1] = name
                end
            end

            return list, areaOf
        end

        M.sections = sections

        -- How tall the list of sections is, headings included, with the areas in `collapsed` shut.
        local function sectionsHeight(collapsed)
            local list, areaOf = sections()
            local headings, shown, last = 0, 0, ""

            for _, name in ipairs(list) do
                if areaOf[name] ~= last then
                    headings, last = headings + 1, areaOf[name]
                end

                if not collapsed[areaOf[name]] then
                    shown = shown + 1
                end
            end

            return shown * LINE + headings * HEAD
        end

        local function button(parent, text, width, onClick)
            local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")

            b:SetSize(width, ROW)
            b:SetText(text)

            -- The template places its text for a taller button: centred on ours, a pixel down
            -- (seen in the client: it sat high).
            local label = b:GetFontString()

            if label then
                label:ClearAllPoints()
                label:SetPoint("CENTER", b, "CENTER", 0, -1)
            end

            b:SetScript("OnClick", function(self)
                --@debug@
                require("log").print("settings-window", "click", self:GetText())
                --@end-debug@
                onClick(self)
            end)

            return b
        end

        -- For a frame that a click anywhere else puts away (a list, the time slider): an invisible
        -- frame over the whole screen, just under it, that takes that click and calls
        -- `click(self, mouse)`. It would also take clicks meant for the action bars, so a fight
        -- hides `frame`. Shown with `frame`; `frame`'s OnHide hides it.
        local function clickAway(frame, click)
            local away = CreateFrame("Frame", nil, UIParent)

            away:SetAllPoints(UIParent)
            away:SetFrameStrata("FULLSCREEN")
            away:EnableMouse(true)
            away:Hide()
            away:SetScript("OnMouseDown", click)
            away:RegisterEvent("PLAYER_REGEN_DISABLED")
            away:SetScript("OnEvent", function()
                frame:Hide()
            end)

            return away
        end

        -- A list of names to pick one from, under `anchor`; `pick(name)`, with "" for None when
        -- `none` says so, and a divider for each RULE among them. One list, on the screen's top
        -- layer, whose lines are made once and used again (a line left over from a longer list is
        -- hidden, never left behind; a divider is a line too, that takes no mouse).
        -- `tip(name)`, when given, is a line's tooltip: a text, or nil for none.
        local function choose(anchor, names, pick, none, show, tip)
            if not popup then
                popup = CreateFrame("Frame", NAME .. "Picker", UIParent)
                panel.base(popup, 240)
                popup:SetFrameStrata("FULLSCREEN_DIALOG")
                popup:SetHeight(260)
                popup.scroll = CreateFrame("ScrollFrame", nil, popup, "UIPanelScrollFrameTemplate")
                popup.scroll:SetPoint("TOPLEFT", popup, "TOPLEFT", 6, -6)
                popup.scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -28, 6)
                -- The template's own range check hides the bar when there is nothing to scroll.
                popup.scroll.scrollBarHideable = true
                popup.list = CreateFrame("Frame", nil, popup.scroll)
                popup.list:SetWidth(200)
                popup.scroll:SetScrollChild(popup.list)
                popup.lines = {}

                -- A line whose text runs a clock (the hiding line: "Hide for 4 minutes") is drawn
                -- again each second while the list is open (seen in the client: it stood still).
                local since = 0

                popup:SetScript("OnUpdate", function(_, elapsed)
                    since = since + elapsed

                    if since < 1 or not popup.show then
                        return
                    end

                    since = 0

                    for _, line in ipairs(popup.lines) do
                        if line:IsShown() and line.name and line.name ~= "" then
                            line.label:SetText(popup.show(line.name))
                        end
                    end
                end)
                -- Seen in the client: lines of a closed list stayed on the screen, behind the window.
                -- Each is hidden with the list, whatever the game does with a scroll child.
                popup:SetScript("OnHide", function()
                    for _, line in ipairs(popup.lines) do
                        line:Hide()
                    end

                    popup.away:Hide()
                end)
                -- A click anywhere else closes the list and does nothing more.
                popup.away = clickAway(popup, function(_, mouse)
                    --@debug@
                    require("log").print("settings-window", "click", "away", tostring(mouse))
                    --@end-debug@
                    popup:Hide()

                    -- The project may pass the click on (TrapAuras: a right-click on another icon
                    -- with a menu opens that menu at once; seen in the client, the click only
                    -- closed this one, and took a second).
                    if M.away then
                        M.away(mouse)
                    end
                end)
            end

            local all = {}

            if none then
                all[1] = ""
            end

            for _, name in ipairs(names) do
                all[#all + 1] = name
            end

            local tall = 0

            for i = 1, math.max(#all, #popup.lines) do
                local line = popup.lines[i]

                if not line and all[i] then
                    line = CreateFrame("Button", nil, popup.list)
                    line.label = panel.label(line, "GameFontHighlightSmall", "LEFT", 4, 0)
                    line.label:SetJustifyH("LEFT")
                    line.label:SetWordWrap(false)
                    line:SetWidth(200)
                    line.rule = line:CreateTexture(nil, "ARTWORK")
                    line.rule:SetColorTexture(0.6, 0.6, 0.6, 0.5)
                    -- As tall as a whole number of screen pixels (about one unit), so the game's
                    -- snapping keeps every rule the same thickness wherever it falls (seen in the
                    -- client: at a UI scale that is not 1, a rule one unit tall came out two pixels
                    -- in one place and three in another). A screen pixel in units as the Rows and
                    -- columns grid works it out; without the screen size, a unit is a pixel.
                    local pixel = 1

                    if GetPhysicalScreenSize then
                        local _, screen = GetPhysicalScreenSize()
                        local scale = line:GetEffectiveScale()

                        if screen and screen > 0 and scale and scale > 0 then
                            pixel = 768 / screen / scale
                        end
                    end

                    line.rule:SetHeight(math.max(1, math.floor(1 / pixel + 0.5)) * pixel)
                    line.rule:SetPoint("TOPLEFT", line, "TOPLEFT", 4, -4)
                    line.rule:SetPoint("TOPRIGHT", line, "TOPRIGHT", -4, -4)
                    line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                    line:SetScript("OnClick", function(self)
                        --@debug@
                        require("log").print("settings-window", "click", "pick", tostring(self.name))
                        --@end-debug@
                        popup:Hide()
                        popup.pick(self.name)
                    end)
                    line:SetScript("OnEnter", function(self)
                        local text = popup.tip and self.name and popup.tip(self.name)

                        if text then
                            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                            GameTooltip:SetText(self.name, 1, 1, 1)
                            GameTooltip:AddLine(text, nil, nil, nil, true)
                            GameTooltip:Show()
                        end
                    end)
                    line:SetScript("OnLeave", function()
                        GameTooltip:Hide()
                    end)
                    popup.lines[i] = line
                end

                if all[i] then
                    local rule = all[i] == RULE

                    -- A divider has no name, so it is never picked nor drawn again (OnUpdate).
                    line.name = not rule and all[i] or nil
                    line.label:SetText(rule and "" or all[i] == "" and (GREY .. "None|r") or (show and show(all[i]) or all[i]))
                    line.rule:SetShown(rule)
                    line:EnableMouse(not rule)
                    line:SetHeight(rule and GAP or ROW)
                    line:ClearAllPoints()
                    line:SetPoint("TOPLEFT", popup.list, "TOPLEFT", 0, -tall)
                    tall = tall + (rule and GAP or ROW)
                    line:Show()
                else
                    line:Hide()
                end
            end

            -- As wide as the longest name (within reason), each on one line (seen in the client: the
            -- camp items wrapped onto two lines in a list of fixed width). No wider for short names
            -- (seen in the client: the profile list, names of one word, had room for twice them).
            local wide = 40

            for i = 1, #all do
                wide = math.max(wide, popup.lines[i].label:GetStringWidth() + 12)
            end

            -- Room for a scroll bar only when there is one (seen in the client: the short profile list
            -- was far wider than its names).
            local scrolls = tall + 12 > 260

            wide = math.min(wide, 460)
            popup:SetWidth(wide + (scrolls and 40 or 14))
            popup.scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", scrolls and -28 or -6, 6)
            popup.list:SetWidth(wide)

            for i = 1, #all do
                popup.lines[i]:SetWidth(wide)
                popup.lines[i].label:SetWidth(wide - 8)
            end

            popup.pick, popup.show, popup.tip = pick, show, tip
            popup.list:SetHeight(tall)
            popup:SetHeight(math.min(260, tall + 12))
            popup.scroll:SetVerticalScroll(0)

            -- A scroll bar only for a list taller than the popup. Seen in the client: measured from
            -- the scroll frame, whose height the game has not yet laid out after SetHeight, a short
            -- list (the profiles) had one. So it is worked out from the heights just set.
            if popup.scroll.ScrollBar then
                popup.scroll.ScrollBar:SetShown(scrolls)
            end

            -- Under the anchor, toward the middle of the screen (the minimap button sits at an edge).
            local x, y

            if anchor ~= "cursor" then
                x, y = anchor:GetCenter()
            end

            local right = x and x > UIParent:GetWidth() / 2
            local below = not y or y > UIParent:GetHeight() / 3

            popup:ClearAllPoints()

            -- At the mouse instead (`anchor` "cursor"), dropping down from just under it, its corner a
            -- little behind the pointer (tier-menu); up from
            -- it only where there is no room below.
            if anchor == "cursor" then
                local cx, cy = GetCursorPosition()
                local scale = UIParent:GetEffectiveScale()
                local down = cy / scale - 2 >= popup:GetHeight()

                right = cx / scale > UIParent:GetWidth() / 2
                popup:SetPoint((down and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT"), UIParent, "BOTTOMLEFT",
                    cx / scale + (right and 8 or -8), cy / scale + (down and -2 or 2))
            else
                popup:SetPoint((below and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT"), anchor,
                    (below and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT"), 0, below and -2 or 2)
            end

            popup:SetClampedToScreen(true)
            popup:Show()
            popup.away:Show()
        end

        -- What a profile is for, the list's note (`profileNotes`), shown as a line's tooltip.
        local function profileNote(name)
            return settings.list.profileNotes and settings.list.profileNotes[name]
        end

        -- The profiles to pick from: the project's own, then a divider and the player's (when any).
        local function profileList()
            local names, shipped = settings.profiles(), #(settings.list.profiles or {})

            if shipped > 0 and #names > shipped then
                table.insert(names, shipped + 1, RULE)
            end

            return names
        end

        -- A dropdown: a dark box with the name (or None) and an arrow; a click anywhere on it opens
        -- the list. `dim` shows a value this level does not set itself; `tip` as for choose.
        local function dropdown(parent, value, names, pick, none, dim, width, show, tip)
            local box = CreateFrame("Button", nil, parent)

            width = width or 240
            box:SetSize(width, ROW)
            require("rounded-panel").dress(box, 0.12, 0.12, 0.12, 1, 4)
            box.text = panel.label(box, "GameFontHighlightSmall", "LEFT", 8, 0,
                (dim and GREY or "") .. (value ~= "" and value or "None") .. (dim and "|r" or ""))
            box.text:SetWidth(width - 40)
            box.text:SetJustifyH("LEFT")
            box.text:SetWordWrap(false)

            local arrow = box:CreateTexture(nil, "OVERLAY")

            arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
            arrow:SetSize(ROW, ROW)
            arrow:SetPoint("RIGHT", box, "RIGHT", 0, 0)
            box:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            -- A name too long for the box is cut short there; hovering shows it whole.
            box:SetScript("OnEnter", function(self)
                if self.text:IsTruncated() then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(value, 1, 1, 1, true)
                    GameTooltip:Show()
                end
            end)
            box:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            box:SetScript("OnClick", function(self)
                --@debug@
                require("log").print("settings-window", "click", "dropdown", tostring(value))
                --@end-debug@
                if popup and popup:IsShown() then
                    popup:Hide()
                else
                    choose(self, names, pick, none, show, tip)
                end
            end)

            return box
        end

        -- A level, in words: whose value it is.
        local function level(layer, owner)
            if layer == "account" then
                return "every character"
            elseif layer == "character" then
                return owner or settings.me()
            elseif layer == "profile" then
                return "the profile " .. tostring(owner or settings.profile())
            end

            return "the default"
        end

        -- A hidden font string to measure how wide a line of text is (made on first use).
        local measure

        -- One setting at the level shown, on one line: its label, then its control (a list of names
        -- or of lines goes under it). Hovering the label tells what it does and where its value comes
        -- from; a value this level does not set itself shows dimmed, and Clear takes away one it
        -- does. Returns the height it took.
        local function row(parent, s, y)
            -- Drawn by the grid (or the position field) of the setting it belongs to.
            if s.inGrid then
                return 0
            end

            local owner = owners[where]
            local value = settings.stored(s.key, where, owner)
            local set = value ~= nil
            local under, from, why = settings.under(s.key, where, owner)

            if not set then
                value = under

                -- At its default, a setting with `effective()` shows what is in use now, which a
                -- default cannot work out (TrapAuras' Combat places, packed by the spells known).
                if s.effective and from == "default" then
                    value = s.effective()
                end
            end

            -- A setting with `derive(value, set)` may show a number other than the one it keeps (what a
            -- value left at "worked out" comes to, from other settings), and a `note` for it: then it
            -- is dimmed, the note stands where the range would, and typing a number keeps it even
            -- when it is the one shown.
            local note

            if s.derive then
                local shown

                shown, note = s.derive(value, set)

                if shown ~= nil then
                    value = shown
                end
            end

            local dim = not set or note ~= nil
            local status = set and ("Set for " .. level(where, owner) .. ".")
                or ("Not set for " .. level(where, owner) .. ": uses " .. level(from) .. (why and (" (" .. why .. ")") or "") .. ".")
            local hit = CreateFrame("Frame", nil, parent)
            local label = panel.label(hit, "GameFontHighlightSmall", "LEFT", 0, 0, (dim and GREY or "") .. s.name .. (dim and "|r" or ""))

            label:SetWidth(LABEL - 8)
            label:SetJustifyH("LEFT")
            hit:SetSize(LABEL - 8, ROW)
            hit:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, y)
            hit:EnableMouse(true)
            hit:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(s.name)
                GameTooltip:AddLine(s.desc, 1, 1, 1, true)
                GameTooltip:AddLine(status, 0.6, 0.6, 0.6, true)
                GameTooltip:Show()
            end)
            hit:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            -- A list of places set as a whole: Clear is a Reset, the set goes and the defaults are back.
            if set then
                button(parent, s.places and "Reset" or "Clear", 56, function()
                    settings.clear(s.key, where, owner)

                    if s.grid or s.pad then
                        settings.clear(s.grid or s.pad, where, owner)
                    end

                    M.refresh()
                end):SetPoint("TOPLEFT", parent, "TOPLEFT", BUTTONS + 60, y)

                -- Move: the value goes to another level (every character, this character, a profile)
                -- and leaves this one.
                button(parent, "Move", 56, function(self)
                    local targets, labels, me = {}, {}, settings.me()
                    local function offer(text, layer, whose)
                        if not (layer == where and (whose == owner or (layer == "character" and whose == me and owner == nil))) then
                            labels[#labels + 1] = text
                            targets[text] = { layer, whose }
                        end
                    end

                    offer("To every character", "account")
                    offer("To " .. me .. " only", "character", me)

                    for _, name in ipairs(settings.profiles()) do
                        offer("To the profile " .. name, "profile", name)
                    end

                    if popup and popup:IsShown() then
                        popup:Hide()
                    else
                        choose(self, labels, function(picked)
                            local to = targets[picked]

                            for _, key in ipairs({ s.key, s.grid or s.pad }) do
                                local moving = settings.stored(key, where, owner)

                                if moving ~= nil then
                                    settings.set(key, moving, to[1], to[2])
                                    settings.clear(key, where, owner)
                                end
                            end

                            M.refresh()
                        end, false)
                    end
                end):SetPoint("TOPLEFT", parent, "TOPLEFT", BUTTONS, y)
            end

            local function keep(v)
                settings.set(s.key, v, where, owner)
                M.refresh()
            end

            local x, alpha = LABEL, dim and 0.5 or 1

            if s.grid then
                -- A grid of the largest size, as a table picker: hover (or drag across from a press)
                -- to see a size lit, click (or let go) to take it. `s` is the columns, `s.grid` the rows.
                local other = (settings.stored(s.grid, where, owner)) or settings.under(s.grid, where, owner)

                -- At its default, the size in use now (`effective()` gives both, see above).
                if s.effective and not set and from == "default" then
                    value, other = s.effective()
                end

                local rowsMax = 3

                for _, each in ipairs(settings.list) do
                    if each.key == s.grid then
                        rowsMax = each.max
                    end
                end

                -- Cell and step in whole screen pixels (seen in the client: at a UI scale that is not
                -- 1, steps of 22 fell on fractions of a pixel and the gaps alternated).
                -- One screen pixel in the page's units: the UI is 768 units tall on the screen's
                -- physical height, times the page's scale. Without the screen size, a unit is a pixel.
                local pixel = 1

                if GetPhysicalScreenSize then
                    local _, tall = GetPhysicalScreenSize()

                    if tall and tall > 0 then
                        pixel = 768 / tall / parent:GetEffectiveScale()
                    end
                end

                local CELL = math.floor(20 / pixel + 0.5) * pixel
                local STEP = CELL + 5 * pixel
                local cells, wantC, wantR = {}, value, other

                local function light(c, r)
                    for _, cell in ipairs(cells) do
                        local on = cell.c <= c and cell.r <= r

                        cell.fill:SetColorTexture(on and 1 or 0.25, on and 0.82 or 0.25, on and 0 or 0.25, on and 0.9 or 0.6)
                    end

                end

                for r = 1, rowsMax do
                    for c = 1, s.max do
                        local cell = CreateFrame("Button", nil, parent)

                        cell.c, cell.r = c, r
                        cell:SetSize(CELL, CELL)
                        cell:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 6 + (c - 1) * STEP, y - (r - 1) * STEP)
                        cell.fill = cell:CreateTexture(nil, "ARTWORK")
                        cell.fill:SetAllPoints()

                        -- Not snapped cell by cell: the page may sit at a fraction of a pixel, and each
                        -- cell rounded its own way (seen in the client: gaps of 7 and of 8).
                        if cell.fill.SetSnapToPixelGrid then
                            cell.fill:SetSnapToPixelGrid(false)
                            cell.fill:SetTexelSnappingBias(0)
                        end
                        cell:SetAlpha(alpha)
                        cell:SetScript("OnEnter", function(self)
                            wantC, wantR = self.c, self.r
                            light(wantC, wantR)
                        end)
                        cell:SetScript("OnMouseUp", function(_, mouse)
                            --@debug@
                            require("log").print("settings-window", "click", s.key, wantC, wantR)
                            --@end-debug@
                            if mouse == "LeftButton" then
                                settings.set(s.key, wantC, where, owner)
                                settings.set(s.grid, wantR, where, owner)
                                M.refresh()
                            end
                        end)
                        cells[#cells + 1] = cell
                    end
                end

                -- Leaving a cell shows the size in use again, until the next cell lights its own.
                for _, cell in ipairs(cells) do
                    cell:SetScript("OnLeave", function()
                        light(value, other)
                    end)
                end

                light(value, other)

                return rowsMax * STEP + 6
            end

            if s.pad then
                -- The screen, small and to scale, under the setting's line, with what it places on it
                -- (`s.preview`, below) where it is: drag it, or press anywhere to put its middle there;
                -- the real thing follows as you drag, and never past the screen's edge. `s` is across,
                -- `s.pad` up, both in the screen's units from where it starts. (Asked for in a
                -- TrapAuras playtest: typing offsets in pixels is no way to place something.)
                local up = (settings.stored(s.pad, where, owner)) or settings.under(s.pad, where, owner)
                local across = value
                local halfW, halfH = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
                local wide = math.min(parent:GetWidth() - x - 16, 240)
                local k = wide / (2 * halfW)
                local field = CreateFrame("Frame", nil, parent)

                field:SetSize(wide, 2 * halfH * k)
                field:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 6, y - ROW - 4)
                field:SetAlpha(alpha)
                field:EnableMouse(true)

                local ground = field:CreateTexture(nil, "BACKGROUND")

                ground:SetAllPoints()
                ground:SetColorTexture(0.25, 0.25, 0.25, 0.6)

                -- What `s.preview(get)` gives ({ x, y, w, h } boxes, in the screen's units from its
                -- middle, as the values in effect place them), moved to this level's place; `bars`
                -- carries them, so a drag moves one frame. A box marked `bound` is not drawn and is
                -- not part of the middle taken by a press, but its edges keep to the screen too
                -- (TrapAuras' swap offers' column beside its bars).
                local dx = (tonumber(across) or 0) - (tonumber((settings.get(s.key))) or 0)
                local dy = (tonumber(up) or 0) - (tonumber((settings.get(s.pad))) or 0)
                local bars = CreateFrame("Frame", nil, field)
                local left, right, top, bottom = math.huge, -math.huge, -math.huge, math.huge
                local boxes = s.preview and s.preview(settings.get) or {}

                bars:SetSize(1, 1)

                local function edges(r)
                    left, right = math.min(left, r.x + dx - r.w / 2), math.max(right, r.x + dx + r.w / 2)
                    top, bottom = math.max(top, r.y + dy + r.h / 2), math.min(bottom, r.y + dy - r.h / 2)
                end

                for _, r in ipairs(boxes) do
                    if not r.bound then
                        local box = bars:CreateTexture(nil, "ARTWORK")

                        box:SetColorTexture(1, 0.82, 0, 0.9)
                        box:SetSize(math.max(r.w * k, 2), math.max(r.h * k, 2))
                        box:SetPoint("CENTER", bars, "CENTER", (r.x + dx) * k, (r.y + dy) * k)
                        edges(r)
                    end
                end

                local mx = left <= right and (left + right) / 2 or across
                local my = top >= bottom and (top + bottom) / 2 or up

                for _, r in ipairs(boxes) do
                    if r.bound then
                        edges(r)
                    end
                end

                local function place(a, u)
                    bars:ClearAllPoints()
                    bars:SetPoint("CENTER", field, "CENTER", (a - across) * k, (u - up) * k)
                end

                place(across, up)

                -- Where the cursor is, in the screen's units from its middle.
                local function cursor()
                    local scale = field:GetEffectiveScale()
                    local cx, cy = GetCursorPosition()
                    local fx, fy = field:GetCenter()

                    return (cx / scale - fx) / k, (cy / scale - fy) / k
                end

                -- A whole number between the places that keep every edge on the screen.
                local function within(v, low, high)
                    return math.max(math.ceil(low), math.min(math.floor(high), math.floor(v + 0.5)))
                end

                local gx, gy, wantA, wantU = 0, 0, across, up

                -- What the settings hold before the drag, and what the drag has written: the real
                -- thing follows the cursor, so a place is set as it changes, not when the button is
                -- let go. (Seen in a playtest: TrapAuras' bars on the screen only moved on release.)
                local firstA, firstU = settings.stored(s.key, where, owner), settings.stored(s.pad, where, owner)
                local setA, setU = across, up

                -- The cursor moving has no event, so this looks every frame, only while pressed.
                local idle = 1

                local function follow(_, elapsed)
                    local px, py = cursor()

                    wantA = within(across + px + gx - mx, across - halfW - left, across + halfW - right)
                    wantU = within(up + py + gy - my, up - halfH - bottom, up + halfH - top)
                    place(wantA, wantU)

                    -- The real thing follows at most twenty times a second: every write tells every
                    -- watcher, and one for every frame made TrapAuras' bars choppy.
                    idle = idle + (elapsed or 1)

                    if (wantA ~= setA or wantU ~= setU) and idle >= 0.05 then
                        idle, setA, setU = 0, wantA, wantU
                        settings.setMany({ { s.key, wantA }, { s.pad, wantU } }, where, owner)
                    end
                end

                field:SetScript("OnMouseDown", function(self, mouse)
                    --@debug@
                    require("log").print("settings-window", "click", s.key, "press", tostring(mouse))
                    --@end-debug@
                    if mouse ~= "LeftButton" then
                        return
                    end

                    -- Pressed on the boxes: they keep where they were taken; elsewhere, their middle
                    -- comes to the cursor.
                    local px, py = cursor()

                    if px >= left and px <= right and py >= bottom and py <= top then
                        gx, gy = mx - px, my - py
                    else
                        gx, gy = 0, 0
                    end

                    dragging = true
                    follow()
                    self:SetScript("OnUpdate", follow)
                end)
                field:SetScript("OnHide", function()
                    dragging = false
                end)
                field:SetScript("OnMouseUp", function(self)
                    --@debug@
                    require("log").print("settings-window", "click", s.key, wantA, wantU)
                    --@end-debug@
                    if not self:GetScript("OnUpdate") then
                        return
                    end

                    self:SetScript("OnUpdate", nil)
                    dragging = false

                    if wantA ~= setA or wantU ~= setU then
                        setA, setU = wantA, wantU
                        settings.setMany({ { s.key, wantA }, { s.pad, wantU } }, where, owner)
                    end

                    -- Back where it started: put the settings as they were, not set to the same place.
                    if wantA == across and wantU == up and (setA ~= across or setU ~= up) then
                        if firstA == nil then
                            settings.clear(s.key, where, owner)
                        else
                            settings.set(s.key, firstA, where, owner)
                        end

                        if firstU == nil then
                            settings.clear(s.pad, where, owner)
                        else
                            settings.set(s.pad, firstU, where, owner)
                        end
                    end

                    M.refresh()
                end)

                return ROW + 4 + field:GetHeight() + 6
            end

            if s.type == "toggle" then
                local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")

                check:SetSize(ROW + 4, ROW + 4)
                check:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 4, y + 2)
                check:SetChecked(value == true)
                check:SetAlpha(alpha)
                check:SetScript("OnClick", function(self)
                    --@debug@
                    require("log").print("settings-window", "click", s.key)
                    --@end-debug@
                    keep(self:GetChecked() == true)
                end)

                -- A click on the setting's name ticks the box too.
                hit:SetScript("OnMouseUp", function(_, mouse)
                    --@debug@
                    require("log").print("settings-window", "click", s.key, "name", tostring(mouse))
                    --@end-debug@
                    if mouse == "LeftButton" then
                        check:Click()
                    end
                end)

                return ROW + 4
            elseif s.type == "number" or (s.type == "text" and not s.lines and not s.wrap) then
                local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")

                box:SetSize(s.type == "number" and 60 or 150, ROW)
                box:SetAutoFocus(false)
                box:SetText(tostring(value or ""))
                box:SetAlpha(alpha)
                box:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 6, y)
                box:SetScript("OnEnterPressed", box.ClearFocus)
                box:SetScript("OnEscapePressed", function(self)
                    self:SetText(tostring(value or ""))
                    self:ClearFocus()
                end)
                box:SetScript("OnEditFocusLost", function(self)
                    local text = self:GetText()

                    if s.type == "number" then
                        local n = tonumber(text)

                        if not n then
                            self:SetText(tostring(value))

                            return
                        end

                        n = math.max(s.min, math.min(s.max, n))

                        if n ~= value or note then
                            keep(n)
                        end
                    elseif text ~= value then
                        keep(text)
                    end
                end)

                if s.type == "number" then
                    panel.label(parent, "GameFontDisableSmall", "TOPLEFT", x + 74, y - 6, note or s.min .. " to " .. s.max)
                end

                return ROW + 4
            elseif s.type == "text" then
                -- Lines of text: a tall box under the label, as tall as its lines in its font (seen in
                -- the client: counted at 14 a line, the boxes were half empty), each line as many rows
                -- as it wraps onto (measured on a hidden font string), and one spare row to type
                -- into. A `wrap` setting is one line, wrapped in a box `wrap` rows tall: Enter ends
                -- it, as in chat (TrapPort's ad).
                local lines = s.wrap

                if not lines then
                    local width = parent:GetWidth() - 28

                    measure = measure or UIParent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                    measure:Hide()
                    lines = 1

                    for text in ((value or "") .. "\n"):gmatch("([^\n]*)\n") do
                        measure:SetText(text)
                        lines = lines + math.max(1, math.ceil((measure:GetStringWidth() or 0) / math.max(width, 1)))
                    end
                end

                local back = CreateFrame("Frame", nil, parent)
                local box = CreateFrame("EditBox", nil, back)
                local _, size = GameFontHighlightSmall:GetFont()
                local tall = lines * (size or 10) + 16

                back:SetSize(parent:GetWidth() - 16, tall)
                back:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, y - ROW - 6)
                require("rounded-panel").dress(back, 0.12, 0.12, 0.12, 1, 4)
                box:SetMultiLine(true)
                box:SetAutoFocus(false)
                box:SetFontObject("GameFontHighlightSmall")
                box:SetPoint("TOPLEFT", back, "TOPLEFT", 6, -6)
                box:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT", -6, 6)
                box:SetText(value or "")
                box:SetAlpha(alpha)
                box:SetScript("OnEscapePressed", box.ClearFocus)

                if s.wrap then
                    box:SetMaxLetters(255)
                    box:SetScript("OnEnterPressed", box.ClearFocus)
                end

                box:SetScript("OnEditFocusLost", function(self)
                    local text = self:GetText()

                    if s.wrap then
                        text = text:gsub("\n", " ")
                    end

                    if text ~= value then
                        keep(text)
                    end
                end)

                return ROW + tall + 18
            elseif s.type == "choice" then
                -- A setting with an `order` lists the choices that suit this character first, and
                -- the rest dimmed (the camp items of professions you have not got).
                local names, suits = s.values or s.choices(), nil

                if s.order then
                    names, suits = s.order(settings.who())
                end

                local rank = {}

                for i, name in ipairs(names) do
                    rank[name] = i
                end

                dropdown(parent, value, names, keep, not s.values, not set, CHOICE, suits and function(name)
                    return rank[name] > suits and (GREY .. name .. "|r") or name
                end):SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)

                return ROW + 4
            elseif s.places then
                -- A list of fixed places (TrapAuras' Combat bar): a line each, "<word> 1" and on, picking
                -- from `order`'s names (the ones that suit first, the rest dimmed). The project keeps
                -- a pick: `put(i, name, where, owner)`, the first one copying what is shown.
                local names, suits = s.order(settings.who())
                local rank = {}

                for i, name in ipairs(names) do
                    rank[name] = i
                end

                for i = 1, s.size do
                    local line = y - i * (ROW + 4)

                    panel.label(parent, "GameFontHighlightSmall", "TOPLEFT", 16, line - 4,
                        (set and "" or GREY) .. s.places .. " " .. i .. (set and "" or "|r"))
                    dropdown(parent, value[i] or "None", names, function(name)
                        s.put(i, name, where, owner)
                        M.refresh()
                    end, false, not set, CHOICE, function(name)
                        return rank[name] > suits and (GREY .. name .. "|r") or name
                    end):SetPoint("TOPLEFT", parent, "TOPLEFT", x, line)
                end

                return (s.size + 1) * (ROW + 4)
            elseif s.type == "list" then
                local names = s.choices()

                for i = 1, s.size do
                    dropdown(parent, value[i] or "", names, function(name)
                        local list = {}

                        for j = 1, s.size do
                            local v = (j == i) and name or value[j]

                            if v and v ~= "" then
                                list[#list + 1] = v
                            end
                        end

                        keep(list)
                    end, true, not set, CHOICE):SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - (i - 1) * (ROW + 4))
                end

                return s.size * (ROW + 4)
            end

            -- "choices": a box for each name the game offers, ticked when it is in the list, under the label.
            local picked = {}

            for _, name in ipairs(value) do
                picked[name] = true
            end

            local names = s.choices()

            for i, name in ipairs(names) do
                local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
                local col, line = (i - 1) % 2, math.floor((i - 1) / 2)

                check:SetSize(ROW, ROW)
                check:SetPoint("TOPLEFT", parent, "TOPLEFT", 8 + col * math.floor((parent:GetWidth() - 16) / 2), y - ROW - line * ROW)
                check:SetChecked(picked[name] == true)
                check:SetAlpha(alpha)
                local text = panel.label(check, "GameFontHighlightSmall", "LEFT", ROW + 2, 0, s.label and s.label(name) or name)

                -- The box takes clicks on its name too.
                check:SetHitRectInsets(0, -(text:GetStringWidth() + 4), 0, 0)
                check:SetScript("OnClick", function(self)
                    --@debug@
                    require("log").print("settings-window", "click", s.key, name)
                    --@end-debug@
                    picked[name] = self:GetChecked() == true or nil

                    local list = {}

                    for _, n in ipairs(names) do
                        if picked[n] then
                            list[#list + 1] = n
                        end
                    end

                    keep(list)
                end)
            end

            return ROW + math.ceil(#names / 2) * ROW + 6
        end

        -- Asks before something that cannot be undone: `text` says what goes and what stays, and
        -- `yes` (the button's word) does it. A click anywhere else, Cancel or a fight leaves it.
        local confirm

        function M.confirm(text, yes, onYes, alone)
            if not confirm then
                confirm = CreateFrame("Frame", nil, UIParent)
                panel.base(confirm, 320)
                confirm:SetFrameStrata("FULLSCREEN_DIALOG")
                confirm:SetPoint("CENTER")
                confirm.text = panel.label(confirm, "GameFontHighlight", "TOPLEFT", panel.pad, -panel.pad)
                confirm.text:SetWidth(320 - 2 * panel.pad)
                confirm.text:SetJustifyH("LEFT")
                confirm.yes = button(confirm, "", 80, function()
                    confirm:Hide()
                    confirm.onYes()
                end)
                confirm.no = button(confirm, "Cancel", 80, function()
                    confirm:Hide()
                end)
                confirm.yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -4, panel.pad)
                confirm.no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 4, panel.pad)
                clickAway(confirm, function()
                    confirm:Hide()
                end)
            end

            confirm.onYes = onYes
            confirm.text:SetText(text)
            confirm.yes:SetText(yes)

            -- `alone`: a notice, its one button in the middle.
            confirm.yes:ClearAllPoints()
            confirm.yes:SetPoint(alone and "BOTTOM" or "BOTTOMRIGHT", confirm, "BOTTOM", alone and 0 or -4, panel.pad)
            confirm.no:SetShown(not alone)
            confirm:SetHeight(confirm.text:GetStringHeight() + 3 * panel.pad + ROW)
            confirm:Show()
        end

        -- Beside the tabs: whose level is shown (a character or a profile), and for profiles, making
        -- and deleting one; and a Reset for the level shown. Each of those asks first, saying what
        -- goes. Drawn again with the page.
        local function owner(bar)
            local profiles = settings.list.profiles ~= nil

            if where == "account" then
                panel.label(bar, "GameFontNormalSmall", "LEFT", 0, 0, "Every character")
                button(bar, "Reset", 64, function()
                    M.confirm("Reset every character's settings to the defaults?\n\nThis removes what is set on the "
                        .. "Every character tab. Each character's own settings" .. (profiles and " and the profiles stay."
                        or " stay."), "Reset", function()
                        settings.reset("account")
                        M.refresh()
                    end)
                end):SetPoint("LEFT", bar, "LEFT", 110, 0)
            elseif where == "character" then
                local name = owners.character

                panel.label(bar, "GameFontNormalSmall", "LEFT", 0, 0, "Character:")
                dropdown(bar, owners.character, settings.characters(), function(picked)
                    owners.character = picked
                    M.refresh()
                end, false, false, 180):SetPoint("LEFT", bar, "LEFT", 72, 0)
                button(bar, "Reset", 64, function()
                    M.confirm("Reset " .. name .. "'s settings to the defaults?\n\nThis removes what is set for "
                        .. name .. ". Every character's settings" .. (profiles and (" and the profiles stay, and " .. name
                        .. " keeps the profile it uses.") or " stay."), "Reset", function()
                        settings.reset("character", name)
                        M.refresh()
                    end)
                end):SetPoint("LEFT", bar, "LEFT", 258, 0)

                -- Another character's settings can be forgotten (one no longer played).
                if name ~= settings.me() then
                    button(bar, "Forget", 64, function()
                        M.confirm("Forget " .. name .. "?\n\nThis removes everything kept for " .. name
                            .. ": its own settings" .. (profiles and " and the profile it uses" or "")
                            .. ". Use it for a character you no longer "
                            .. "play; it starts again from the defaults if you log in on it.", "Forget", function()
                            settings.forget(name)
                            owners.character = settings.me()
                            M.refresh()
                        end)
                    end):SetPoint("LEFT", bar, "LEFT", 326, 0)
                end
            elseif where == "profile" then
                panel.label(bar, "GameFontNormalSmall", "LEFT", 0, 0, "Profile:")

                -- The profile shown is the one in use: picking another puts it in use, so what it
                -- sets shows on the auras at once (decided 2026-12-08: a profile looked at but not in
                -- use read as the one in use).
                dropdown(bar, owners.profile, profileList(), function(name)
                    settings.use(name)
                    M.refresh()
                end, false, false, 180, nil, profileNote):SetPoint("LEFT", bar, "LEFT", 60, 0)
                local profile, shipped = owners.profile, settings.shipped(owners.profile)

                button(bar, shipped and "Reset" or "Delete", 64, function()
                    M.confirm(shipped
                        and ("Reset the profile " .. profile .. " to its defaults?\n\nThis removes what is set in "
                            .. profile .. ". Characters' own settings and every character's stay.")
                        or ("Delete the profile " .. profile .. "?\n\nIt and what is set in it go. Characters "
                            .. "using it go back to their default profile."),
                        shipped and "Reset" or "Delete", function()
                        settings.remove(profile)
                        M.refresh()
                    end)
                end):SetPoint("LEFT", bar, "LEFT", 246, 0)

                -- A box to name a new one, with that said inside it while it is empty.
                local box = CreateFrame("EditBox", nil, bar, "InputBoxTemplate")
                local hint = panel.label(box, "GameFontDisableSmall", "LEFT", 2, 0, "New profile name")

                box:SetSize(160, ROW)
                box:SetAutoFocus(false)
                box:SetPoint("LEFT", bar, "LEFT", 322, 0)
                box:SetScript("OnTextChanged", function(self)
                    hint:SetShown(self:GetText() == "" and not self:HasFocus())
                end)
                box:SetScript("OnEditFocusGained", function()
                    hint:Hide()
                end)
                box:SetScript("OnEditFocusLost", function(self)
                    hint:SetShown(self:GetText() == "")
                end)
                box:SetScript("OnEnterPressed", function(self)
                    local name = self:GetText():match("^%s*(.-)%s*$")

                    self:ClearFocus()

                    if name ~= "" then
                        settings.create(name)
                        settings.use(name)
                        M.refresh()
                    end
                end)
            end
        end

        local function build()
            window = _G[NAME .. "Window"] or CreateFrame("Frame", NAME .. "Window", UIParent)
            panel.base(window, WIDTH)
            window:SetFrameStrata("DIALOG")

            -- It can be moved (dragged) and sized (the grip in its corner), and keeps both.
            local place = settings.place("window")
            -- The place is kept by the top-left corner (`top`; older saves have the bottom, `y`), the
            -- corner that stays put while the grip in the opposite one sizes it.
            local function keep()
                place.x, place.top, place.y = window:GetLeft(), window:GetTop(), nil
                place.w, place.h = window:GetWidth(), window:GetHeight()
            end

            -- Anchored by that corner, where the window is now: sizing from the bottom-right then
            -- follows the mouse (seen in the client: anchored by the centre, it grew by twice the
            -- mouse's movement, both sides at once, and jumped about).
            local function pin()
                local left, top = window:GetLeft(), window:GetTop()

                if left and top then
                    window:ClearAllPoints()
                    window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
                end
            end

            -- Each area of sections (TrapAuras' Bars, Items, Classes...) opens and shuts with a click
            -- on its heading, and stays so (kept with the window's place). At first all are shut,
            -- and opening a section opens its area.
            if type(place.collapsed) ~= "table" then
                place.collapsed = {}

                for _, area in ipairs(AREAS) do
                    place.collapsed[area] = true
                end
            end

            -- Never shorter than the list of sections with every area shut (seen in the client: at
            -- 400 the last ones fell out of the bottom). An open area that does not fit scrolls
            -- (the list has a scroll frame of its own), so the window need not be taller than the
            -- screen however many sections there are.
            local shut = {}

            for _, area in ipairs(AREAS) do
                shut[area] = true
            end

            local tall = -TOP + sectionsHeight(shut) + panel.pad

            window:SetSize(math.max(place.w or WIDTH, WIDTH), math.max(place.h or HEIGHT, tall))
            window:ClearAllPoints()

            if place.x and place.top then
                window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", place.x, place.top)
            elseif place.x and place.y then
                window:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", place.x, place.y)
            else
                window:SetPoint("CENTER")
            end

            window:SetMovable(true)
            -- Never dragged off the screen (the grip keeps the size on it too).
            window:SetClampedToScreen(true)

            window:RegisterForDrag("LeftButton")
            window:SetScript("OnDragStart", window.StartMoving)
            window:SetScript("OnDragStop", function(self)
                self:StopMovingOrSizing()
                keep()
            end)

            local grip = CreateFrame("Button", nil, window)

            grip:SetSize(16, 16)
            grip:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 4)
            grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
            grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
            grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
            -- While the grip is held, the window's bottom-right corner goes where the cursor is (less
            -- where on the grip it was taken), within the bounds and the screen. (Seen in the client:
            -- the game's own sizing adds up the mouse's movement, so past the smallest size the
            -- corner came loose from the cursor, and grew again before the cursor was back.) The
            -- cursor moving has no event, so this looks every frame, only while the grip is held.
            local function follow(self)
                local scale = window:GetEffectiveScale()
                local x, y = GetCursorPosition()
                local left, top = window:GetLeft(), window:GetTop()
                local right = UIParent:GetWidth() * UIParent:GetEffectiveScale() / scale

                window:SetSize(math.max(math.min(x / scale + self.dx - left, 1600, right - left), WIDTH),
                    math.max(math.min(top - y / scale + self.dy, 1200, top), tall))
            end

            grip:SetScript("OnMouseDown", function(self)
                --@debug@
                require("log").print("settings-window", "click", "size")
                --@end-debug@
                pin()

                local scale = window:GetEffectiveScale()
                local x, y = GetCursorPosition()

                self.dx, self.dy = window:GetRight() - x / scale, y / scale - window:GetBottom()
                self:SetScript("OnUpdate", follow)
            end)
            grip:SetScript("OnMouseUp", function(self)
                --@debug@
                require("log").print("settings-window", "click", "size done")
                --@end-debug@
                self:SetScript("OnUpdate", nil)
                keep()
                M.refresh()
            end)
            -- Some settings change secure buttons, which cannot change in a fight: the window goes when
            -- one starts, and comes back when it ends if it was open (as ForeverAuras' options do).
            window:RegisterEvent("PLAYER_REGEN_DISABLED")
            window:RegisterEvent("PLAYER_REGEN_ENABLED")
            window:SetScript("OnEvent", function(self, event)
                if event == "PLAYER_REGEN_DISABLED" then
                    self.reopen = self:IsShown()
                    self:Hide()
                elseif self.reopen then
                    self.reopen = false
                    self:Show()
                    M.refresh()
                end
            end)
            window:SetScript("OnHide", function()
                if popup then
                    popup:Hide()
                end
            end)

            -- Escape closes it, as it does the game's own windows.
            local listed = false

            for _, name in ipairs(UISpecialFrames) do
                listed = listed or name == NAME .. "Window"
            end

            if not listed then
                table.insert(UISpecialFrames, NAME .. "Window")
            end

            panel.label(window, "GameFontNormalLarge", "TOPLEFT", panel.pad, -panel.pad, BRAND.color .. BRAND.title .. "|r Settings")

            local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")

            -- Clear of the corner like every corner button (panel.corner).
            close:SetSize(24, 24)
            close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -panel.corner, -panel.corner)
            close:SetScript("OnClick", function()
                --@debug@
                require("log").print("settings-window", "click", "close")
                --@end-debug@
                window:Hide()
            end)

            -- Search: any part of a setting's name, description, group or section. While the box
            -- has text, the page lists every setting that matches instead of a section; Clear (or
            -- an empty box) goes back to the section. Escape leaves the box.
            window.search = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
            window.search:SetSize(170, ROW)
            window.search:SetAutoFocus(false)
            window.search:SetText("")
            window.search:SetScript("OnTextChanged", function()
                M.refresh()
            end)
            window.search:SetScript("OnEscapePressed", function(self)
                self:ClearFocus()
            end)

            local clear = button(window, "Clear", 56, function()
                window.search:SetText("")
                window.search:ClearFocus()
                M.refresh()
            end)

            clear:SetPoint("RIGHT", close, "LEFT", -panel.corner, 0)
            window.search:SetPoint("RIGHT", clear, "LEFT", -8, 0)

            -- The project's own buttons (`hooks.buttons`), left of the search box, the first nearest.
            -- The window goes first: what a button shows would otherwise be behind it.
            local beside = window.search

            window.extra = {}

            for _, extra in ipairs(hooks.buttons or {}) do
                local b = button(window, extra.text, extra.width or 56, function()
                    --@debug@
                    require("log").print("settings-window", "click", extra.text)
                    --@end-debug@
                    window:Hide()
                    extra.click()
                end)

                b:SetPoint("RIGHT", beside, "LEFT", -10, 0)
                window.extra[#window.extra + 1] = b
                beside = b
            end

            -- Back and forward through the sections opened, as in a browser.
            -- The game's own page arrows (the spellbook's), which grey out by themselves when off.
            local function arrow(way, art, step)
                local b = CreateFrame("Button", nil, window)

                b:SetSize(28, 28)
                b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. art .. "Page-Up")
                b:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. art .. "Page-Down")
                b:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. art .. "Page-Disabled")
                b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
                b:SetScript("OnClick", function()
                    --@debug@
                    require("log").print("settings-window", "click", way)
                    --@end-debug@
                    go(table.remove(window.history[step]), nil, way)
                end)

                return b
            end

            window.back = arrow("back", "Prev", "back")
            window.back:SetPoint("TOPLEFT", window, "TOPLEFT", panel.pad, -36)
            window.ahead = arrow("ahead", "Next", "ahead")
            window.ahead:SetPoint("LEFT", window.back, "RIGHT", 4, 0)
            window.history = { back = {}, ahead = {} }

            -- The tabs: which level is shown.
            window.tabs = {}

            for i, layer in ipairs(settings.list.profiles and { "account", "character", "profile" } or { "account", "character" }) do
                local tab = button(window, layer == "account" and "Every Character" or layer == "character" and "Character" or "Profile",
                    150, function()
                        where = layer
                        M.refresh()
                    end)

                tab:SetPoint("TOPLEFT", window, "TOPLEFT", LEFT + (i - 1) * 154, -40)
                window.tabs[layer] = tab
            end

            window.explain = panel.label(window, "GameFontHighlightSmall", "TOPLEFT", LEFT, -98, "")
            window.explain:SetPoint("TOPRIGHT", window, "TOPRIGHT", -panel.pad, -98)
            window.explain:SetJustifyH("LEFT")

            window.sections = {}

            local list, areaOf = sections()

            window.headings = {}

            -- The list scrolls on its own, with the mouse wheel, under the tabs and down to the
            -- window's bottom.
            local nav = CreateFrame("ScrollFrame", nil, window)

            nav:SetPoint("TOPLEFT", window, "TOPLEFT", panel.pad, TOP)
            nav:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", panel.pad, panel.pad)
            nav:SetWidth(LEFT - panel.pad * 2)
            nav.child = CreateFrame("Frame", nil, nav)
            nav.child:SetSize(LEFT - panel.pad * 2, 1)
            nav:SetScrollChild(nav.child)
            nav:EnableMouseWheel(true)
            nav:SetScript("OnMouseWheel", function(self, delta)
                local most = math.max(0, nav.child:GetHeight() - self:GetHeight())

                self:SetVerticalScroll(math.min(most, math.max(0, self:GetVerticalScroll() - delta * 40)))
            end)
            window.nav = nav

            for _, name in ipairs(list) do
                local area = areaOf[name]

                -- a heading where the kind changes: Items, Classes, Races, Professions, Odds & Ends
                if area ~= "" and not window.headings[area] then
                    -- A heading that stands out from the buttons: the game's plus or minus square,
                    -- the area's name in the larger gold font.
                    local heading = CreateFrame("Button", nil, nav.child)

                    heading:SetSize(LEFT - panel.pad * 2, HEAD - 6)
                    heading.sign = heading:CreateTexture(nil, "ARTWORK")
                    heading.sign:SetSize(16, 16)
                    heading.sign:SetPoint("LEFT", heading, "LEFT", 3, 0)
                    heading.text = panel.label(heading, "GameFontNormal", "LEFT", 24, 0, area)
                    heading:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                    heading:SetScript("OnClick", function()
                        --@debug@
                        require("log").print("settings-window", "click", "area", area)
                        --@end-debug@
                        place.collapsed[area] = not place.collapsed[area] or nil
                        M.layout()
                    end)
                    window.headings[area] = heading
                end

                -- Each section a line of text, lit on hover and while it is the one shown (in gold).
                local line = CreateFrame("Button", nil, nav.child)

                line:SetSize(LEFT - panel.pad * 2, LINE)
                line.text = panel.label(line, "GameFontHighlight", "LEFT", 6, 0, name)
                line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                line:SetScript("OnClick", function()
                    --@debug@
                    require("log").print("settings-window", "click", "section", name)
                    --@end-debug@
                    go(name)
                end)
                window.sections[name] = line
            end

            window.section = sections()[1]
            M.layout()

            local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")

            scroll:SetPoint("TOPLEFT", window, "TOPLEFT", LEFT, TOP)
            -- clear of the size grip in the corner below it
            scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -30, 26)
            window.scroll = scroll
        end

        -- Opens section `name` (scrolled to its group `scrollTo` when given), remembering where it
        -- was for the back button; `way` is "back" or "ahead" for those buttons' own steps.
        function go(name, scrollTo, way)
            local history = window.history

            local searching = window.search and window.search:GetText() ~= ""

            if not name or (name == window.section and not searching) then
                return
            end

            -- The section the search was over is not a step to remember.
            if name ~= window.section then
                if way == "back" then
                    history.ahead[#history.ahead + 1] = window.section
                else
                    history.back[#history.back + 1] = window.section

                    if way ~= "ahead" then
                        history.ahead = {}
                    end
                end
            end

            window.section, window.scrollTo = name, scrollTo

            -- Opening a section ends a search.
            if window.search and window.search:GetText() ~= "" then
                window.search:SetText("")
                window.search:ClearFocus()
            end

            -- Its area opens, so its button can be seen lit.
            local _, areaOf = sections()

            settings.place("window").collapsed[areaOf[name]] = nil
            M.layout()
            M.refresh()
        end

        -- Places the area headings and section buttons, the sections of a shut area hidden, and
        -- makes the window tall enough for them.
        function M.layout()
            local place, list, areaOf = settings.place("window"), sections()
            local y, last, at = 0, "", nil

            for _, name in ipairs(list) do
                local area = areaOf[name]
                local shut = place.collapsed[area]

                if area ~= last then
                    last = area

                    local heading = window.headings[area]

                    if heading then
                        heading.sign:SetTexture(shut and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
                        heading:ClearAllPoints()
                        heading:SetPoint("TOPLEFT", window.nav.child, "TOPLEFT", 0, y - 4)
                        y = y - HEAD
                    end
                end

                local b = window.sections[name]

                b:SetShown(not shut)

                if not shut then
                    -- Under a heading, indented.
                    local indent = area ~= "" and INDENT or 0

                    b:SetWidth(LEFT - panel.pad * 2 - indent)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", window.nav.child, "TOPLEFT", indent, y)

                    if name == window.section then
                        at = -y
                    end

                    y = y - LINE
                end
            end

            -- The list as tall as it is now; the section shown kept in view.
            local nav = window.nav

            nav.child:SetHeight(math.max(1, -y))
            nav:UpdateScrollChildRect()

            if at then
                local top, view = nav:GetVerticalScroll(), nav:GetHeight()

                if at < top or at + LINE > top + view then
                    nav:SetVerticalScroll(math.max(0, math.min(at, -y - view)))
                end
            end
        end

        -- A group's footer on `page` at `y`: its line, then a link to each of its sections that the
        -- window lists, side by side and wrapping, which opens that section scrolled to the footer's
        -- target group; returns the `y` under it.
        function footer(page, f, y)
            if not f then
                return y
            end

            y = y - 6

            local text = panel.label(page, "GameFontDisableSmall", "TOPLEFT", 0, y, f.text(window.section))
            local target = f.target and f.target(window.section)

            text:SetWidth(page:GetWidth())
            text:SetJustifyH("LEFT")
            y = y - text:GetStringHeight() - 4

            local listed, x = {}, 0

            for _, name in ipairs(sections()) do
                listed[name] = true
            end

            for _, name in ipairs(f.links and f.links(settings.who(), window.section) or {}) do
                if listed[name] then
                    local link = CreateFrame("Button", nil, page)
                    local label = panel.label(link, "GameFontHighlightSmall", "LEFT", 0, 0, "|cff4fa3ff" .. name .. "|r")
                    local wide = label:GetStringWidth() + 4

                    if x > 0 and x + wide > page:GetWidth() then
                        x, y = 0, y - ROW
                    end

                    link:SetSize(wide, ROW)
                    link:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
                    link:SetScript("OnClick", function()
                        --@debug@
                        require("log").print("settings-window", "click", "link", name)
                        --@end-debug@
                        go(name, target)
                    end)
                    link:SetScript("OnEnter", function()
                        label:SetText("|cff8fc8ff" .. name .. "|r")
                    end)
                    link:SetScript("OnLeave", function()
                        label:SetText("|cff4fa3ff" .. name .. "|r")
                    end)
                    x = x + wide + 12
                end
            end

            return y - (x > 0 and ROW or 0) - 4
        end

        -- Draws the tabs, whose level is shown and the chosen section again (fresh, as values may
        -- have changed).
        function M.refresh()
            if not (window and window:IsShown()) then
                return
            end

            owners.character = owners.character or settings.me()
            owners.profile = settings.profile()

            -- The level and the section shown stay lit.
            for layer, tab in pairs(window.tabs) do
                if layer == where then
                    tab:LockHighlight()
                else
                    tab:UnlockHighlight()
                end
            end

            window.back:SetEnabled(#window.history.back > 0)
            window.ahead:SetEnabled(#window.history.ahead > 0)

            local searching = window.search and window.search:GetText() ~= ""

            for name, b in pairs(window.sections) do
                if name == window.section and not searching then
                    b:LockHighlight()
                    b.text:SetTextColor(1, 0.82, 0)
                else
                    b:UnlockHighlight()
                    b.text:SetTextColor(1, 1, 1)
                end
            end

            if popup then
                popup:Hide()
            end

            if window.bar then
                window.bar:Hide()
            end

            window.bar = CreateFrame("Frame", nil, window)
            window.bar:SetHeight(ROW)
            window.bar:SetPoint("TOPRIGHT", window, "TOPRIGHT", -panel.pad, -68)
            window.bar:SetPoint("TOPLEFT", window, "TOPLEFT", LEFT, -68)
            owner(window.bar)

            window.explain:SetText(where == "account"
                and ("What every character uses, unless the character" .. (owners.profile and " or its profile" or "")
                    .. " sets its own.")
                or where == "character" and ("What " .. owners.character .. " uses, over every character's. Not set: every character's.")
                or ("The profile " .. owners.profile .. ", in use by " .. settings.me()
                    .. ": what it sets wins over the character's own and every character's. Picking another puts that one in use."))

            -- The same page drawn again (a setting changed) keeps its place; another section, level or
            -- owner starts at the top (seen in the client: every change jumped back to the top).
            local query = window.search and window.search:GetText():lower() or ""
            local shown = window.section .. "\n" .. where .. "\n" .. tostring(owners[where]) .. "\n" .. query
            local keepAt = shown == window.shown and window.scroll:GetVerticalScroll() or 0

            window.shown = shown

            if window.page then
                window.page:Hide()
            end

            local page = CreateFrame("Frame", nil, window.scroll)
            local y = 0

            page:SetWidth(window.scroll:GetWidth() - 10)
            CHOICE = math.max(170, math.min(420, page:GetWidth() - LABEL - 130))
            BUTTONS = LABEL + CHOICE + 10

            local group, heading

            -- With a search, every setting of a listed section that matches (see the box above).
            local listed = {}

            for _, name in ipairs(sections()) do
                listed[name] = true
            end

            local function wanted(s)
                if s.hidden then
                    return false
                elseif query == "" then
                    return s.section == window.section
                end

                if not listed[s.section] then
                    return false
                end

                for _, text in ipairs({ s.name, s.desc, s.group, s.section, s.short }) do
                    if type(text) == "string" and text:lower():find(query, 1, true) then
                        return true
                    end
                end

                return false
            end

            local found = 0

            for i, s in ipairs(settings.list) do
                if wanted(s) then
                    found = found + 1

                    -- A heading over the settings of one reminder (or one thing); with a search,
                    -- its section too.
                    local title = query == "" and s.group or (s.section .. " - " .. s.group)

                    if title ~= heading then
                        group, heading = s.group, title
                        y = y - (y < 0 and 8 or 0)
                        panel.label(page, "GameFontNormal", "TOPLEFT", 0, y, title)

                        -- A link asked for this group: remember where it is.
                        if group == window.scrollTo then
                            window.scrollAt = -y
                        end

                        y = y - ROW

                        -- A word on when the reminder matters, under its heading.
                        local note = settings.list.notes[group]

                        if note then
                            local text = panel.label(page, "GameFontDisableSmall", "TOPLEFT", 0, y, note)

                            text:SetWidth(page:GetWidth())
                            text:SetJustifyH("LEFT")
                            y = y - text:GetStringHeight() - 6
                        end

                    end

                    y = y - row(page, s, y)

                    -- Under the group's last setting, its footer (setting-list's `footers`).
                    local nextOne = settings.list[i + 1]

                    if query == "" and (not nextOne or nextOne.section ~= s.section or nextOne.group ~= group) then
                        y = footer(page, settings.list.footers and settings.list.footers[group], y)
                    end
                end
            end

            if query ~= "" and found == 0 then
                panel.label(page, "GameFontDisableSmall", "TOPLEFT", 0, y, "No setting matches \"" .. query .. "\".")
                y = y - ROW
            end

            page:SetHeight(-y + panel.pad)
            window.scroll:SetScrollChild(page)
            window.scroll:UpdateScrollChildRect()
            window.scroll:SetVerticalScroll(math.min(window.scrollAt or keepAt, window.scroll:GetVerticalScrollRange()))
            window.scrollTo, window.scrollAt = nil, nil
            window.page = page

            -- A scroll bar only when there is something to scroll.
            if window.scroll.ScrollBar then
                window.scroll.ScrollBar:SetShown(page:GetHeight() > window.scroll:GetHeight())
            end
        end

        -- The same list, for other code (tier-menu).
        M.choose, M.RULE = choose, RULE

        -- A time slider at the mouse, before a timer starts (hiding, a profile for a while):
        -- `minutes` to begin with, `text` before the time ("Hide for"), and `accept` called with the
        -- time when OK is pressed, and only then (decided 2026-12-09): Escape, a click elsewhere,
        -- four seconds left alone (the mouse not on it), or another slider opening does nothing.
        -- From six seconds to four hours, in steps that grow as they go (a log scale), the starting
        -- time among them.
        local STEPS = { 0.1, 1 / 6, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 240 }
        local slider

        function M.slider(minutes, text, accept)
            if not slider then
                slider = CreateFrame("Frame", BRAND.global .. "TimeSlider", UIParent)
                panel.base(slider, 270)
                slider:SetHeight(48)
                slider:SetFrameStrata("FULLSCREEN_DIALOG")
                slider.text = panel.label(slider, "GameFontHighlightSmall", "TOP", 0, -8)
                slider.bar = CreateFrame("Slider", nil, slider)
                slider.bar:SetOrientation("HORIZONTAL")
                slider.bar:SetSize(190, 16)
                slider.bar:SetPoint("BOTTOMLEFT", 10, 8)
                slider.bar:SetValueStep(1)
                slider.bar:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

                local track = slider.bar:CreateTexture(nil, "BACKGROUND")

                track:SetColorTexture(1, 1, 1, 0.2)
                track:SetHeight(4)
                track:SetPoint("LEFT")
                track:SetPoint("RIGHT")
                slider.bar:SetScript("OnValueChanged", function(_, value)
                    local m = slider.steps[math.floor(value + 0.5)]

                    slider.idle = 0
                    slider.picked = m
                    slider.text:SetText(slider.label .. " " .. settings.duration(m))
                end)
                button(slider, "OK", 50, function()
                    slider:Hide()
                    slider.accept(slider.picked)
                end):SetPoint("BOTTOMRIGHT", -8, 6)
                -- Left alone, it goes, taking nothing.
                slider:SetScript("OnUpdate", function(self, elapsed)
                    self.idle = self:IsMouseOver() and 0 or self.idle + elapsed

                    if self.idle >= 4 then
                        self:Hide()
                    end
                end)
                table.insert(UISpecialFrames, BRAND.global .. "TimeSlider")
                -- A click anywhere else puts it away and does nothing more, as Escape does.
                slider.away = clickAway(slider, function()
                    --@debug@
                    require("log").print("settings-window", "click", "away from the slider")
                    --@end-debug@
                    slider:Hide()
                end)
                slider:SetScript("OnHide", function()
                    slider.away:Hide()
                end)
            end

            local steps, at = {}, 1

            for _, m in ipairs(STEPS) do
                if m > minutes and #steps > 0 and steps[#steps] < minutes then
                    steps[#steps + 1] = minutes
                end

                steps[#steps + 1] = m
            end

            if minutes > steps[#steps] or minutes < steps[1] then
                table.insert(steps, minutes > steps[#steps] and #steps + 1 or 1, minutes)
            end

            for i, m in ipairs(steps) do
                if m == minutes then
                    at = i
                end
            end

            local x, y = GetCursorPosition()
            local scale = UIParent:GetEffectiveScale()

            slider.steps, slider.label, slider.accept = steps, text, accept
            slider.picked, slider.idle = minutes, 0
            slider.bar:SetMinMaxValues(1, #steps)
            slider.bar:SetValue(at)
            slider.text:SetText(text .. " " .. settings.duration(minutes))
            slider:ClearAllPoints()
            -- With its OK button under the mouse, so a click takes the time it starts with.
            slider:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", x / scale + 33, y / scale - 17)
            slider:SetClampedToScreen(true)
            slider:Show()
            slider.away:Show()
        end

        function M.toggle()
            if InCombatLockdown() then
                return
            end

            if not window then
                build()
            end

            -- Opened, it shows this character (the profile shown is always the one in use).
            if not window:IsShown() then
                owners.character = settings.me()
            end

            window:SetShown(not window:IsShown())
            M.refresh()
        end

        -- Opens the window (shown already, it stays) at section `section`, scrolled to its group
        -- `group` when given: for a project's own link to its settings ("Manage macros..."). Not in
        -- a fight.
        function M.open(section, group)
            if InCombatLockdown() then
                return
            end

            if not window then
                build()
            end

            if not window:IsShown() then
                owners.character = settings.me()
                window:Show()
            end

            if section == window.section and not (window.search and window.search:GetText() ~= "") then
                window.scrollTo = group
                M.refresh()
            else
                go(section, group)
            end
        end

        -- Whether a text box in the window has the keyboard: someone is typing there, and a redraw
        -- would throw the box and its text away (the edit saves when it ends, which redraws anyway).
        local function typing()
            local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()

            while focus do
                if focus == window then
                    return true
                end

                focus = focus.GetParent and focus:GetParent()
            end

            return false
        end

        -- A profile picked from the list under `frame` (the minimap button's right-click): the one
        -- in use in green. Ctrl+Shift+click on one lends it for a while instead (see
        -- settings.lend), once the time slider has a time, on top of any lent already (not the one
        -- in use).
        function M.pickProfile(frame)
            if popup and popup:IsShown() then
                popup:Hide()

                return
            end

            if InCombatLockdown() then
                return
            end

            -- The button's tooltip would cover the list (seen in the client): it goes first.
            GameTooltip:Hide()

            local active = settings.profile()

            choose(frame, profileList(), function(name)
                if IsControlKeyDown() and IsShiftKeyDown() then
                    if name ~= settings.profile() then
                        M.slider(hooks.lendMinutes and hooks.lendMinutes() or 60, name .. " for", function(m)
                            settings.lend(name, m)
                            M.refresh()
                        end)
                    end
                else
                    settings.use(name)
                end

                M.refresh()
            end, false, function(name)
                return name == active and ("|cff40ff40" .. name .. "|r") or name
            end, profileNote)
        end

        -- The minimap button's click: the project's own first (`hooks.click(frame, mouse)`, true
        -- when it took the click); else a left-click opens the settings, and a right-click the
        -- profiles (the settings, without profiles).
        function M.minimapClick(frame, mouse)
            --@debug@
            require("log").print("settings-window", "click", "minimap", tostring(mouse))
            --@end-debug@
            if hooks.click and hooks.click(frame, mouse) then
                return
            end

            if mouse == "RightButton" and settings.list.profiles then
                M.pickProfile(frame)
            else
                M.toggle()
            end
        end

        -- Laid out as other addons' minimap buttons are (Questie's): the name and the version, then
        -- what is going on (the profile in use, when each one lent gives way, and the project's own
        -- `hooks.state(tip)`), then what each click does (the project's `hooks.clicks(pair)`, else
        -- the clicks above), the groups a blank line apart.
        local function pair(tip, left, right, r, g, b)
            tip:AddDoubleLine(left, right, 0.3, 0.75, 1, r or 1, g or 1, b or 1)
        end

        local ticker

        function M.minimapTooltip(tip)
            local lent, base = settings.lent()

            tip:AddDoubleLine(BRAND.title, BRAND.version or "", 1, 0.82, 0, 0.6, 0.6, 0.6)
            tip:AddLine(" ")

            if settings.list.profiles then
                -- The profile in use (green, as in the profile list), and each one lent giving way to
                -- the next: "then Raiding in 28 minutes", ... and the last to the one from before them.
                tip:AddLine("Profile: |cff40ff40" .. settings.profile() .. "|r", 1, 1, 1)

                for i, loan in ipairs(lent or {}) do
                    local next = lent[i + 1]

                    tip:AddLine("   then " .. (next and next[1] or base) .. " in "
                        .. settings.duration(math.max(0, loan[2] - time()) / 60), 0.6, 0.6, 0.6)
                end
            end

            if hooks.state then
                hooks.state(tip)
            end

            tip:AddLine(" ")

            if hooks.clicks then
                hooks.clicks(function(left, right, r, g, b)
                    pair(tip, left, right, r, g, b)
                end, tip)
            else
                pair(tip, "Left Click", "Settings")

                if settings.list.profiles then
                    pair(tip, "Right Click", "Pick a profile")
                    tip:AddLine(" ")
                    pair(tip, "Ctrl + Shift + Click a profile", "Use it for "
                        .. settings.duration(hooks.lendMinutes and hooks.lendMinutes() or 60))
                end
            end

            -- A countdown in it (a lent profile, or the project's `hooks.ticking()`) is drawn again
            -- each second while the tooltip stays up for the same button (seen in the client: it
            -- stood still). A small frame of its own looks each second and stops once the tooltip
            -- has moved on.
            local over = tip.GetOwner and tip:GetOwner()

            if (lent or (hooks.ticking and hooks.ticking())) and over then
                ticker = ticker or CreateFrame("Frame")
                ticker.tip, ticker.over, ticker.since = tip, over, 0
                ticker:SetScript("OnUpdate", function(self, elapsed)
                    self.since = self.since + elapsed

                    if self.since < 1 then
                        return
                    end

                    self.since = 0

                    if not (self.tip:IsShown() and self.tip:GetOwner() == self.over) then
                        return self:SetScript("OnUpdate", nil)
                    end

                    self.tip:ClearLines()
                    M.minimapTooltip(self.tip)
                    self.tip:Show()
                end)
            end
        end

        -- The named button for /click and, when the libraries are there, the minimap button (its
        -- place kept in settings.place("minimap")). `with` is the project's hooks, all optional:
        --   click(frame, mouse)  takes a click of the minimap button first; true when it did
        --   state(tip)           lines on what is going on, in its tooltip
        --   clicks(pair)         its click lines instead of the window's: pair(left, right)
        --   ticking()            true while state shows a countdown (drawn again each second)
        --   lendMinutes()        how long a Ctrl+Shift+click lends a profile for (60 if not given)
        --   buttons              { { text =, width =, click = fn }, ... }: buttons left of the search
        --                        box; the window closes, then `click()` is called (a project's tour)
        function M.install(with)
            hooks = with or {}

            -- The window follows every change of a setting or a profile, wherever it was made (the
            -- project's own buttons, another tab), not only its own edits. Closed, it does nothing.
            settings.watch("settings-window", function()
                if not (typing() or dragging) then
                    M.refresh()
                end
            end)

            local named = _G[NAME] or CreateFrame("Button", NAME, UIParent)

            named:SetScript("OnClick", function()
                --@debug@
                require("log").print("settings-window", "click", NAME)
                --@end-debug@
                M.toggle()
            end)

            local broker = LibStub and LibStub("LibDataBroker-1.1", true)
            local icons = LibStub and LibStub("LibDBIcon-1.0", true)

            if not (broker and icons) then
                return
            end

            local launcher = broker:GetDataObjectByName(BRAND.global)
                or broker:NewDataObject(BRAND.global, { type = "launcher", icon = BRAND.icon })

            launcher.icon = BRAND.icon
            launcher.OnClick = M.minimapClick
            launcher.OnTooltipShow = M.minimapTooltip

            if not icons:IsRegistered(BRAND.global) then
                icons:Register(BRAND.global, launcher, settings.place("minimap"))
            end
        end

        return M
    end,
}
