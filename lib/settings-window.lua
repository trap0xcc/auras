-- The settings window (see docs/settings.md): the Trap button on the minimap opens it, and so does a macro
-- with /click TrapAurasSettings should the button ever fail. Neither can be hidden, and chilling does
-- not touch them. Escape or the X closes it.
--
-- A setting has a value at each level: every character's, each character's own, each profile's. The
-- window edits one level at a time, chosen with the tabs: "Every character", a character (any you
-- have played, picked beside the tab), or the profile in use (another picked or made beside the tab is put in use). A
-- setting shows the value it has at that level; one not set there says so, and shows dimmed what it
-- falls back to. Changing it sets it at that level; Clear takes it away again. Names are picked from
-- what the game says you have.
--
-- The button is a LibDBIcon one, which minimap button managers collect: ForeverAuras itself loads
-- LibStub, LibDataBroker-1.1 and LibDBIcon-1.0. Seen in the client (2026-12-08): the button, the
-- window, its sections and the mount list.
return {
    name = "settings-window",
    dependencies = { "settings", "panel", "log", "rounded-panel" },
    init = function(require)
        local settings, panel = require("settings"), require("panel")
        local M = {}

        local WIDTH, HEIGHT, LEFT, ROW = 640, 560, 130, 22
        local LABEL = 170                                  -- where a setting's control starts
        -- A dropdown is as wide as the window allows (200 to 420: most names fit, and a longer one shows
        -- whole when hovered), and Move and Clear start right after it, in one column, so they never
        -- cover a control (seen in the client: kept at the page's right edge, they covered the
        -- controls in a narrow window). Both are worked out again with the page (M.refresh). The
        -- window is never narrower than a row.
        local CHOICE, BUTTONS = 170, LABEL + 180
        local TOP = -124                                   -- where the settings start
        local GREY = "|cff9d9d9d"

        local window, popup
        local where, owners = "character", {}             -- the level shown, and whose (by level)

        -- The sections in the order the window lists them: those for every character first, in the
        -- order they first appear in setting-list; then those for a class, a race and a profession,
        -- each kind under its heading (`settings.list.areas`). Returns the list, and each one's kind.
        local AREAS = { "Items", "Classes", "Races", "Professions", "Odds & Ends" }

        local function sections()
            local seen, groups, areaOf = {}, { [""] = {} }, {}

            for _, s in ipairs(settings.list) do
                if not seen[s.section] then
                    local area = settings.list.areas and settings.list.areas[s.section] or ""

                    seen[s.section], areaOf[s.section] = true, area
                    groups[area] = groups[area] or {}
                    groups[area][#groups[area] + 1] = s.section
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

        -- How tall the list of sections is, headings included.
        local function sectionsHeight()
            local list, areaOf = sections()
            local headings, last = 0, ""

            for _, name in ipairs(list) do
                if areaOf[name] ~= last then
                    headings, last = headings + 1, areaOf[name]
                end
            end

            return #list * (ROW + 4) + headings * 18
        end

        local function button(parent, text, width, onClick)
            local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")

            b:SetSize(width, ROW)
            b:SetText(text)
            b:SetScript("OnClick", function(self)
                --@debug@
                require("log").print("settings-window", "click", self:GetText())
                --@end-debug@
                onClick(self)
            end)

            return b
        end

        -- A list of names to pick one from, under `anchor`; `pick(name)`, with "" for None when
        -- `none` says so. One list, on the screen's top layer, whose lines are made once and used
        -- again (a line left over from a longer list is hidden, never left behind).
        local function choose(anchor, names, pick, none, show)
            if not popup then
                popup = CreateFrame("Frame", "TrapAurasSettingsPicker", UIParent)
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
                -- Seen in the client: lines of a closed list stayed on the screen, behind the window.
                -- Each is hidden with the list, whatever the game does with a scroll child.
                popup:SetScript("OnHide", function()
                    for _, line in ipairs(popup.lines) do
                        line:Hide()
                    end

                    popup.away:Hide()
                end)
                -- A click anywhere else closes the list and does nothing more: an invisible frame
                -- over the whole screen, just under the list, takes that click. It would also take
                -- clicks meant for the action bars, so a fight closes the list.
                popup.away = CreateFrame("Frame", nil, UIParent)
                popup.away:SetAllPoints(UIParent)
                popup.away:SetFrameStrata("FULLSCREEN")
                popup.away:EnableMouse(true)
                popup.away:Hide()
                popup.away:SetScript("OnMouseDown", function()
                    --@debug@
                    require("log").print("settings-window", "click", "away")
                    --@end-debug@
                    popup:Hide()
                end)
                popup.away:RegisterEvent("PLAYER_REGEN_DISABLED")
                popup.away:SetScript("OnEvent", function()
                    popup:Hide()
                end)
            end

            local all = {}

            if none then
                all[1] = ""
            end

            for _, name in ipairs(names) do
                all[#all + 1] = name
            end

            for i = 1, math.max(#all, #popup.lines) do
                local line = popup.lines[i]

                if not line and all[i] then
                    line = CreateFrame("Button", nil, popup.list)
                    line.label = panel.label(line, "GameFontHighlightSmall", "LEFT", 4, 0)
                    line.label:SetJustifyH("LEFT")
                    line.label:SetWordWrap(false)
                    line:SetSize(200, ROW)
                    line:SetPoint("TOPLEFT", popup.list, "TOPLEFT", 0, -(i - 1) * ROW)
                    line:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                    line:SetScript("OnClick", function(self)
                        --@debug@
                        require("log").print("settings-window", "click", "pick", tostring(self.name))
                        --@end-debug@
                        popup:Hide()
                        popup.pick(self.name)
                    end)
                    popup.lines[i] = line
                end

                if all[i] then
                    line.name = all[i]
                    line.label:SetText(all[i] == "" and (GREY .. "None|r") or (show and show(all[i]) or all[i]))
                    line:Show()
                else
                    line:Hide()
                end
            end

            -- As wide as the longest name (within reason), each on one line (seen in the client: the
            -- camp items wrapped onto two lines in a list of fixed width).
            local wide = 80

            for i = 1, #all do
                wide = math.max(wide, popup.lines[i].label:GetStringWidth() + 12)
            end

            -- Room for a scroll bar only when there is one (seen in the client: the short profile list
            -- was far wider than its names).
            local scrolls = #all * ROW + 12 > 260

            wide = math.min(wide, 460)
            popup:SetWidth(wide + (scrolls and 40 or 14))
            popup.scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", scrolls and -28 or -6, 6)
            popup.list:SetWidth(wide)

            for i = 1, #all do
                popup.lines[i]:SetWidth(wide)
                popup.lines[i].label:SetWidth(wide - 8)
            end

            popup.pick = pick
            popup.list:SetHeight(#all * ROW)
            popup:SetHeight(math.min(260, #all * ROW + 12))
            popup.scroll:SetVerticalScroll(0)

            -- A scroll bar only for a list taller than the popup. Seen in the client: measured from
            -- the scroll frame, whose height the game has not yet laid out after SetHeight, a short
            -- list (the profiles) had one. So it is worked out from the heights just set.
            if popup.scroll.ScrollBar then
                popup.scroll.ScrollBar:SetShown(scrolls)
            end

            -- Under the anchor, toward the middle of the screen (the minimap button sits at an edge).
            local x, y = anchor:GetCenter()
            local right = x and x > UIParent:GetWidth() / 2
            local below = not y or y > UIParent:GetHeight() / 3

            popup:ClearAllPoints()
            popup:SetPoint((below and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT"), anchor,
                (below and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT"), 0, below and -2 or 2)
            popup:Show()
            popup.away:Show()
        end

        -- A dropdown: a dark box with the name (or None) and an arrow; a click anywhere on it opens
        -- the list. `dim` shows a value this level does not set itself.
        local function dropdown(parent, value, names, pick, none, dim, width)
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
                    choose(self, names, pick, none)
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

        -- One setting at the level shown, on one line: its label, then its control (a list of names
        -- or of lines goes under it). Hovering the label tells what it does and where its value comes
        -- from; a value this level does not set itself shows dimmed, and Clear takes away one it
        -- does. Returns the height it took.
        local function row(parent, s, y)
            local owner = owners[where]
            local value = settings.stored(s.key, where, owner)
            local set = value ~= nil
            local under, from, why = settings.under(s.key, where, owner)

            if not set then
                value = under
            end

            local status = set and ("Set for " .. level(where, owner) .. ".")
                or ("Not set for " .. level(where, owner) .. ": uses " .. level(from) .. (why and (" (" .. why .. ")") or "") .. ".")
            local hit = CreateFrame("Frame", nil, parent)
            local label = panel.label(hit, "GameFontHighlightSmall", "LEFT", 0, 0, (set and "" or GREY) .. s.name .. (set and "" or "|r"))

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

            if set then
                button(parent, "Clear", 56, function()
                    settings.clear(s.key, where, owner)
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
                            local moving = settings.stored(s.key, where, owner)

                            settings.set(s.key, moving, to[1], to[2])
                            settings.clear(s.key, where, owner)
                            M.refresh()
                        end, false)
                    end
                end):SetPoint("TOPLEFT", parent, "TOPLEFT", BUTTONS, y)
            end

            local function keep(v)
                settings.set(s.key, v, where, owner)
                M.refresh()
            end

            local x, alpha = LABEL, set and 1 or 0.5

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

                return ROW + 4
            elseif s.type == "number" or (s.type == "text" and not s.lines) then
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

                        if n ~= value then
                            keep(n)
                        end
                    elseif text ~= value then
                        keep(text)
                    end
                end)

                if s.type == "number" then
                    panel.label(parent, "GameFontDisableSmall", "TOPLEFT", x + 74, y - 6, s.min .. " to " .. s.max)
                end

                return ROW + 4
            elseif s.type == "text" then
                -- Lines of text: a tall box under the label, as tall as its lines in its font (seen in
                -- the client: counted at 14 a line, the boxes were half empty).
                local lines = select(2, (value or ""):gsub("\n", "")) + 1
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
                box:SetScript("OnEditFocusLost", function(self)
                    if self:GetText() ~= value then
                        keep(self:GetText())
                    end
                end)

                return ROW + tall + 18
            elseif s.type == "choice" then
                dropdown(parent, value, s.order and (s.order(settings.who())) or s.values or s.choices(), keep, not s.values, not set, CHOICE):SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)

                return ROW + 4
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
                panel.label(check, "GameFontHighlightSmall", "LEFT", ROW + 2, 0, name)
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

        -- Beside the tabs: whose level is shown (a character or a profile), and for profiles, making
        -- and deleting one. Drawn again with the page.
        local function owner(bar)
            if where == "character" then
                panel.label(bar, "GameFontNormalSmall", "LEFT", 0, 0, "Character:")
                dropdown(bar, owners.character, settings.characters(), function(name)
                    owners.character = name
                    M.refresh()
                end, false, false, 180):SetPoint("LEFT", bar, "LEFT", 72, 0)

                -- Another character's settings can be forgotten (one no longer played).
                if owners.character ~= settings.me() then
                    button(bar, "Forget", 64, function()
                        settings.forget(owners.character)
                        owners.character = settings.me()
                        M.refresh()
                    end):SetPoint("LEFT", bar, "LEFT", 258, 0)
                end
            elseif where == "profile" then
                panel.label(bar, "GameFontNormalSmall", "LEFT", 0, 0, "Profile:")

                -- The profile shown is the one in use: picking another puts it in use, so what it
                -- sets shows on the auras at once (decided 2026-12-08: a profile looked at but not in
                -- use read as the one in use).
                dropdown(bar, owners.profile, settings.profiles(), function(name)
                    settings.use(name)
                    M.refresh()
                end, false, false, 180):SetPoint("LEFT", bar, "LEFT", 60, 0)
                button(bar, settings.shipped(owners.profile) and "Reset" or "Delete", 64, function()
                    settings.remove(owners.profile)
                    M.refresh()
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
            window = _G.TrapAurasSettingsWindow or CreateFrame("Frame", "TrapAurasSettingsWindow", UIParent)
            panel.base(window, WIDTH)
            window:SetFrameStrata("DIALOG")

            -- It can be moved (dragged) and sized (the grip in its corner), and keeps both.
            local place = settings.window()
            local function keep()
                place.x, place.y = window:GetLeft(), window:GetBottom()
                place.w, place.h = window:GetWidth(), window:GetHeight()
            end

            -- Never shorter than the list of sections (seen in the client: at 400 the last ones fell
            -- out of the bottom).
            local tall = -TOP + sectionsHeight() + panel.pad

            window:SetSize(math.max(place.w or WIDTH, WIDTH), math.max(place.h or HEIGHT, tall))
            window:ClearAllPoints()

            if place.x and place.y then
                window:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", place.x, place.y)
            else
                window:SetPoint("CENTER")
            end

            window:SetMovable(true)
            window:SetResizable(true)

            if window.SetResizeBounds then
                window:SetResizeBounds(WIDTH, tall, 1600, 1200)
            elseif window.SetMinResize then
                window:SetMinResize(WIDTH, tall)
            end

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
            grip:SetScript("OnMouseDown", function()
                --@debug@
                require("log").print("settings-window", "click", "size")
                --@end-debug@
                window:StartSizing("BOTTOMRIGHT")
            end)
            grip:SetScript("OnMouseUp", function()
                --@debug@
                require("log").print("settings-window", "click", "size done")
                --@end-debug@
                window:StopMovingOrSizing()
                keep()
                M.refresh()
            end)
            -- Some settings change secure buttons, which cannot change in a fight: the window goes when
            -- one starts, and comes back when it ends if it was open (as /fa's options do).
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
                listed = listed or name == "TrapAurasSettingsWindow"
            end

            if not listed then
                table.insert(UISpecialFrames, "TrapAurasSettingsWindow")
            end

            panel.label(window, "GameFontNormalLarge", "TOPLEFT", panel.pad, -panel.pad, "|cff69ccf0TrapAuras|r Settings")

            local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")

            -- Inside the padding like the title (the button's picture has a few clear pixels round it).
            close:SetSize(28, 28)
            close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -panel.pad + 4, -panel.pad + 4)
            close:SetScript("OnClick", function()
                --@debug@
                require("log").print("settings-window", "click", "close")
                --@end-debug@
                window:Hide()
            end)

            -- The tabs: which level is shown.
            window.tabs = {}

            for i, layer in ipairs({ "account", "character", "profile" }) do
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
            local y, last = TOP, ""

            for _, name in ipairs(list) do
                -- a heading where the kind changes: Items, Classes, Races, Professions, Odds & Ends
                if areaOf[name] ~= last then
                    last = areaOf[name]
                    panel.label(window, "GameFontNormalSmall", "TOPLEFT", panel.pad + 4, y - 4, last)
                    y = y - 18
                end

                local b = button(window, name, LEFT - panel.pad * 2, function()
                    window.section = name
                    M.refresh()
                end)

                b:SetPoint("TOPLEFT", window, "TOPLEFT", panel.pad, y)
                window.sections[name] = b
                y = y - (ROW + 4)
            end

            window.section = sections()[1]

            local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")

            scroll:SetPoint("TOPLEFT", window, "TOPLEFT", LEFT, TOP)
            -- clear of the size grip in the corner below it
            scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -30, 26)
            window.scroll = scroll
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

            for name, b in pairs(window.sections) do
                if name == window.section then
                    b:LockHighlight()
                else
                    b:UnlockHighlight()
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
                and "What every character uses, unless the character or its profile sets its own."
                or where == "character" and ("What " .. owners.character .. " uses, over every character's. Not set: every character's.")
                or ("The profile " .. owners.profile .. ", in use by " .. settings.me()
                    .. ": what it sets wins over the character's own and every character's. Picking another puts that one in use."))

            -- The same page drawn again (a setting changed) keeps its place; another section, level or
            -- owner starts at the top (seen in the client: every change jumped back to the top).
            local shown = window.section .. "\n" .. where .. "\n" .. tostring(owners[where])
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

            if where ~= "profile" or owners.profile then
                local group

                for _, s in ipairs(settings.list) do
                    if s.section == window.section then
                        -- A heading over the settings of one reminder (or one thing).
                        if s.group ~= group then
                            group = s.group
                            y = y - (y < 0 and 8 or 0)
                            panel.label(page, "GameFontNormal", "TOPLEFT", 0, y, group)
                            y = y - ROW
                        end

                        y = y - row(page, s, y)
                    end
                end
            end

            page:SetHeight(-y + panel.pad)
            window.scroll:SetScrollChild(page)
            window.scroll:UpdateScrollChildRect()
            window.scroll:SetVerticalScroll(math.min(keepAt, window.scroll:GetVerticalScrollRange()))
            window.page = page

            -- A scroll bar only when there is something to scroll.
            if window.scroll.ScrollBar then
                window.scroll.ScrollBar:SetShown(page:GetHeight() > window.scroll:GetHeight())
            end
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

        -- The minimap button and the named button for /click. `saved` keeps the button's place.
        function M.install(saved)
            local named = _G.TrapAurasSettings or CreateFrame("Button", "TrapAurasSettings", UIParent)

            named:SetScript("OnClick", function()
                --@debug@
                require("log").print("settings-window", "click", "TrapAurasSettings")
                --@end-debug@
                M.toggle()
            end)

            local broker = LibStub and LibStub("LibDataBroker-1.1", true)
            local icons = LibStub and LibStub("LibDBIcon-1.0", true)

            if not (broker and icons) then
                return
            end

            -- The Trap Launcher icon (picked in the client, 2026-12-08).
            local launcher = broker:GetDataObjectByName("TrapAuras")
                or broker:NewDataObject("TrapAuras", { type = "launcher", icon = "Interface\\Icons\\Ability_Hunter_TrapLauncher" })

            launcher.icon = "Interface\\Icons\\Ability_Hunter_TrapLauncher"
            -- A click opens the settings; a right-click, the profiles, to pick the one this character uses.
            launcher.OnClick = function(frame, mouse)
                --@debug@
                require("log").print("settings-window", "click", "minimap", tostring(mouse))
                --@end-debug@
                if mouse ~= "RightButton" then
                    M.toggle()
                elseif popup and popup:IsShown() then
                    popup:Hide()
                elseif not InCombatLockdown() then
                    -- The button's tooltip would cover the list (seen in the client): it goes first.
                    GameTooltip:Hide()

                    local active = settings.profile()

                    choose(frame, settings.profiles(), function(name)
                        settings.use(name)
                        M.refresh()
                    end, false, function(name)
                        return name == active and ("|cff40ff40" .. name .. "|r") or name
                    end)
                end
            end
            launcher.OnTooltipShow = function(tip)
                local active = settings.profile()

                tip:AddLine("|cff69ccf0TrapAuras|r")
                tip:AddLine("Profile: " .. active, 1, 1, 1)
                tip:AddLine("Click: settings", 0.6, 0.6, 0.6)
                tip:AddLine("Right-click: pick a profile", 0.6, 0.6, 0.6)
            end

            if not icons:IsRegistered("TrapAuras") then
                icons:Register("TrapAuras", launcher, saved)
            end
        end

        return M
    end,
}
