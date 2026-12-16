-- Shift+click on the minimap button: a table of every stock reminder, whether or not its icon shows,
-- so you can see where you stand in town and out of it without going there. Each row is an item
-- (the best of its line) with how many you carry and the three lines its reminder compares that
-- with (stock.read):
--   Min out   the out-of-town minimum: out of town the icon shows below this (red while it does)
--   Min town  the in-town minimum: in town the icon shows below this (yellow while it does)
--   Max       the maximum: the most to carry (light blue while you have less, red while you have more)
-- Off where a line is turned off. A box beside the title filters the rows by item name (any part of
-- it, any case). Hovering a line's number shows the item and how many it takes to
-- reach that line; with Shift, what that many cost (restock-tip.totals), as a reminder's tooltip
-- does. The rows go in four groups: below the out-of-town minimum, then below the in-town minimum, then over the maximum,
-- then the rest, each by item name. They come from what the reminders recorded at their last update
-- (TrapAurasStock, see stock.update); a reminder that is off or has no item yet has no row.
return {
    name = "stock-overview",
    dependencies = { "item-info", "item-panel", "log", "restock-tip", "settings" },
    init = function(require)
        local ui, items = require("item-panel"), require("item-info")
        local M = {}

        -- The panel's width, a row's height, each number column's width, and the gap under the
        -- search box. The name gets what is left (NAME), reaching into the Have column, whose
        -- numbers (three digits at most) sit at its right; a longer one is cut short with "..."
        -- rather than widening the panel.
        local WIDTH, HEIGHT, COLUMN, GAP = 392, 18, 50, 6
        -- The rows' version (stock.lua's TrapAurasStockVersion) last drawn.
        local drawn
        local NAME = WIDTH - 2 * ui.pad - (HEIGHT + 2) - 4 * COLUMN + 16
        local RED, YELLOW, BLUE = "|cffff4040", "|cffffd000", "|cff80c0ff"
        local panel

        local function belowOut(e)
            return e.critical > 0 and e.count < e.critical
        end

        local function belowTown(e)
            return e.town > 0 and e.count < e.town
        end

        local function offMax(e)
            return e.max ~= math.huge and e.count ~= e.max
        end

        -- The row's group: 1 below the out-of-town minimum, 2 below the in-town minimum, 3 not at the maximum (over it, or
        -- short of it above the in-town minimum), 4 the rest.
        local function group(e)
            return belowOut(e) and 1 or belowTown(e) and 2 or offMax(e) and 3 or 4
        end

        local function entries()
            local list = {}
            local query = panel.search and panel.search:GetText() or ""

            query = query:lower()

            for _, entry in pairs(_G.TrapAurasStock or {}) do
                local name = (items.name(entry.id) or ""):lower()

                if query == "" or name:find(query, 1, true) then
                    list[#list + 1] = entry
                end
            end

            table.sort(list, function(a, b)
                local p, q = group(a), group(b)

                if p ~= q then
                    return p < q
                end

                local x, y = items.name(a.id) or "", items.name(b.id) or ""

                return x ~= y and x < y or (x == y and a.id < b.id)
            end)

            return list
        end

        -- How many it takes to reach each line from what you carry (negative: that many over), and
        -- what the tooltip says about it.
        local REACH = {
            function(e) return e.critical - e.count, "more to reach the out-of-town minimum" end,
            function(e) return e.town - e.count, "more to reach the in-town minimum" end,
            function(e) return e.max - e.count, "to the maximum", "over the maximum" end,
        }

        -- The item's tooltip, then how many it takes to reach line `i`, and with Shift what that costs.
        local function hover(cell)
            local e, i = cell.entry, cell.index

            if not e then
                return
            end

            GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. e.id .. ":0:0:0:0:0:0:0")

            local n, more, over = REACH[i](e)

            if n > 0 then
                local need = math.ceil(n / (e.per or 1))

                GameTooltip:AddLine(need .. " " .. more, 0.4, 0.8, 1)

                if IsShiftKeyDown() then
                    require("restock-tip").totals(GameTooltip, e.id, need)
                end
            elseif n < 0 and over then
                GameTooltip:AddLine(math.ceil(-n / (e.per or 1)) .. " " .. over, 1, 0.25, 0.25)
            end

            GameTooltip:Show()
        end

        local function row(index)
            local line, made = ui.row(panel, index, "Frame", WIDTH, HEIGHT)

            if made then
                -- Under the title row (the search box) and the headings.
                line:ClearAllPoints()
                line:SetPoint("TOPLEFT", ui.pad, 2 - ui.pad - GAP - (index + 1) * HEIGHT)
                line.text:SetWidth(NAME)
                line.text:SetJustifyH("LEFT")
                line.text:SetWordWrap(false)
                line.cells = {}

                for i = 1, 4 do
                    local cell = CreateFrame("Frame", nil, line)

                    cell:SetSize(COLUMN, HEIGHT)
                    cell:SetPoint("RIGHT", -(4 - i) * COLUMN, 0)
                    cell.label = ui.label(cell, "GameFontHighlightSmall", "RIGHT", 0, 0)
                    cell.index = i - 1

                    -- The three lines (not Have) tell how far it is to them.
                    if i > 1 then
                        cell:EnableMouse(true)
                        cell:SetScript("OnEnter", function(self)
                            panel.hovered = self
                            hover(self)
                        end)
                        cell:SetScript("OnLeave", function()
                            panel.hovered = nil
                            GameTooltip:Hide()
                        end)
                    end

                    line.cells[i] = cell
                end
            end

            return line
        end

        local function set(cell, e, text)
            cell.entry = e
            cell.label:SetText(text)
        end

        local function fill(line, e)
            line.item = e.id                -- its tooltip on hover (panel.row)

            local c = line.cells
            local maxText = e.max == math.huge and "off"
                or e.count > e.max and (RED .. e.max .. "|r")
                or e.count < e.max and (BLUE .. e.max .. "|r")
                or tostring(e.max)

            set(c[1], e, e.count)
            set(c[2], e, e.critical <= 0 and "off" or belowOut(e) and (RED .. e.critical .. "|r") or tostring(e.critical))
            set(c[3], e, e.town <= 0 and "off" or belowTown(e) and (YELLOW .. e.town .. "|r") or tostring(e.town))
            set(c[4], e, maxText)
        end

        -- Fill the panel from what the reminders recorded.
        function M.refresh()
            if not (panel and panel:IsShown()) then
                return
            end

            local list = entries()

            drawn = _G.TrapAurasStockVersion

            ui.show(panel, list, row, fill)
            panel.empty:SetText(panel.search:GetText() ~= "" and "Nothing matches." or "No reminder keeps a stock yet.")
            panel.empty:SetShown(#list == 0)
            panel:SetHeight(2 * ui.pad + GAP + (math.max(#list, 1) + 2) * HEIGHT - 4)
        end

        local function make()
            panel = CreateFrame("Frame", "TrapAurasStockOverview", UIParent)
            ui.base(panel, WIDTH)
            panel.rows = {}
            panel:SetPoint("CENTER")
            panel:SetMovable(true)
            panel:RegisterForDrag("LeftButton")
            panel:SetScript("OnDragStart", panel.StartMoving)
            panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
            ui.label(panel, "GameFontNormal", "TOPLEFT", ui.pad, -ui.pad, "Stock")

            -- A close button as the settings window has (its picture has a few clear pixels round it).
            local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")

            close:SetSize(24, 24)
            close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -ui.pad + 6, -ui.pad + 6)
            close:SetScript("OnClick", function()
                --@debug@
                require("log").print("stock-overview", "click", "close")
                --@end-debug@
                panel:Hide()
            end)
            panel.close = close

            -- The filter: any part of an item's name; Escape leaves the box, an empty box shows all,
            -- and Clear empties it.
            panel.search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
            panel.search:SetSize(150, HEIGHT)
            panel.search:SetAutoFocus(false)
            panel.search:SetText("")
            panel.search:SetScript("OnTextChanged", function()
                M.refresh()
            end)
            panel.search:SetScript("OnEscapePressed", function(self)
                self:ClearFocus()
            end)

            local clear = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")

            clear:SetSize(50, HEIGHT + 2)
            -- At the right of the title row, before the close button, the box just before it.
            clear:SetPoint("RIGHT", close, "LEFT", -2, 0)
            panel.search:SetPoint("RIGHT", clear, "LEFT", -6, 0)
            clear:SetText("Clear")
            clear:SetScript("OnClick", function()
                --@debug@
                require("log").print("stock-overview", "click", "clear")
                --@end-debug@
                panel.search:SetText("")
                panel.search:ClearFocus()
                M.refresh()
            end)
            panel.clear = clear

            for i, name in ipairs({ "Have", "Min out", "Min town", "Max" }) do
                ui.label(panel, "GameFontDisableSmall", "TOPRIGHT", -ui.pad - (4 - i) * COLUMN, -ui.pad - GAP - HEIGHT, name)
            end

            panel.empty = ui.label(panel, "GameFontDisableSmall", "TOPLEFT", ui.pad, -ui.pad - GAP - 2 * HEIGHT,
                "No reminder keeps a stock yet.")

            -- Escape closes it, as it does the game's windows.
            if type(UISpecialFrames) == "table" then
                table.insert(UISpecialFrames, "TrapAurasStockOverview")
            end

            -- The reminders count again when the bags change; look a frame later, after them. Shift
            -- pressed or let go redraws the tooltip of the number under the mouse.
            -- While it is open, a look four times a second at whether any reminder's row changed
            -- (a frame that is hidden gets no OnUpdate, so this costs nothing while closed).
            local elapsed = 0

            panel:SetScript("OnUpdate", function(_, delta)
                elapsed = elapsed + delta

                if elapsed >= 0.25 then
                    elapsed = 0

                    if _G.TrapAurasStockVersion ~= drawn then
                        M.refresh()
                    end
                end
            end)

            panel:RegisterEvent("BAG_UPDATE_DELAYED")
            panel:RegisterEvent("PLAYER_UPDATE_RESTING")
            panel:RegisterEvent("MODIFIER_STATE_CHANGED")
            panel:SetScript("OnEvent", function(_, event)
                if event == "MODIFIER_STATE_CHANGED" then
                    if panel.hovered then
                        hover(panel.hovered)
                    end
                else
                    C_Timer.After(0, M.refresh)
                end
            end)

            -- A changed setting or profile (a tier, a stock factor) changes what the reminders want;
            -- look again once they have recounted, as the shopping list does.
            require("settings").watch("stock-overview", function()
                C_Timer.After(0.3, M.refresh)
            end)
        end

        -- Open the panel, or close it when it is open.
        function M.toggle()
            if not panel then
                make()
            end

            if panel:IsShown() then
                panel:Hide()
            else
                panel:Show()
                M.refresh()
            end
        end

        return M
    end,
}
