-- The Combat bar, the Trinket Bar beside it and the Swap Trinket offers, laid out together.
--
-- Combat: a grid of places (columns and rows from the settings), each holding the action its
-- setting names; an action with no place hides. Trinket Bar: one place per trinket worn, one above
-- the other, to the left of Combat, and nothing with none. The two bars together are centred on
-- the screen (Combat alone without trinkets). Combat's top edge stays put and more rows grow it
-- downward; the Trinket Bar's top is level with Combat's while Combat is two rows or fewer, and it
-- is centred beside a taller one. The Swap Trinket offers sit to the left of the Trinket Bar (of
-- Combat without it), the first nearest, centred on it.
--
-- Every aura here is moved from the position its definition carries (BASE: the layout of a 4 by 2
-- Combat bar with two trinkets) by a relative offset (`SetXOffsetRelative`, `SetYOffsetRelative`,
-- the region calls a condition would make), out of combat only, as a click button follows its icon
-- only then. A backdrop is resized by its own code (`trapRedraw`, see shared:bar-backdrop).
return {
    name = "combat-bar",
    dependencies = { "settings" },
    init = function(require)
        local settings = require("settings")
        local M = {}

        -- BETWEEN is the space between the Trinket Bar and the Combat bar (seen in the client: 6
        -- looked cramped), GAP the space left of them for the swap offers.
        local WIDE, HIGH, GAP, BETWEEN, MARGIN = 52, 42, 6, 12, 4
        -- The top edge of Combat's backdrop.
        local TOP = -134

        M.MAX_COLUMNS, M.MAX_ROWS = 5, 3

        -- Each action that can take a place, and its aura.
        M.actions = {
            ["Health Potion"] = "General - Use Health Potion",
            ["Mana Potion"] = "General - Use Mana Potion",
            ["Bandage"] = "General - Use Bandage",
            ["Evocation"] = "Mage - Apply Evocate",
            ["Mana Gem"] = "Mage - Use Mana Gem",
            ["Ice Block"] = "Mage - Use Ice Block",
            ["Cannibalize"] = "Undead - Use Cannibalize",
        }

        local byAura = {}

        for name, id in pairs(M.actions) do
            byAura[id] = name
        end

        -- Where each aura's definition puts it.
        local BASE = {
            ["General - Combat Backdrop"] = { 33, -180 },
            ["General - Trinket Backdrop"] = { -111, -180 },
            ["General - Use Trinket 1"] = { -111, -159 },
            ["General - Use Trinket 2"] = { -111, -201 },
        }

        for id in pairs(byAura) do
            BASE[id] = { -45, -159 }
        end

        for i = 1, 4 do
            BASE["General - Swap Trinket " .. i] = { -167 - (i - 1) * 40, -180 }
        end

        -- Columns, rows, and the place of each aura that has one (its number, 1 at the top left,
        -- row by row). An action named twice keeps its first place.
        function M.layout()
            local columns = math.max(1, math.min(M.MAX_COLUMNS, tonumber((settings.get("combat.columns"))) or 4))
            local rows = math.max(1, math.min(M.MAX_ROWS, tonumber((settings.get("combat.rows"))) or 2))
            local places = {}

            for i = 1, columns * rows do
                local id = M.actions[settings.get("combat.place" .. i)]

                if id and not places[id] then
                    places[id] = i
                end
            end

            return columns, rows, places
        end

        -- The trinket slots that hold something, in order (13, then 14).
        function M.worn()
            local list = {}

            for _, slot in ipairs({ 13, 14 }) do
                if GetInventoryItemID and GetInventoryItemID("player", slot) then
                    list[#list + 1] = slot
                end
            end

            return list
        end

        -- Where everything goes: the Combat backdrop's centre and size, the Trinket Bar's (nil with no
        -- trinkets), and the centre of the space left of them for the swap offers.
        function M.frame()
            local columns, rows = M.layout()
            local trinkets = #M.worn()
            local cw, ch = columns * WIDE + 2 * MARGIN, rows * HIGH + 2 * MARGIN
            local tw = trinkets > 0 and WIDE + 2 * MARGIN or 0
            local left = -(tw + (trinkets > 0 and BETWEEN or 0) + cw) / 2
            local out = { combat = { x = left + (tw > 0 and tw + BETWEEN or 0) + cw / 2, y = TOP - ch / 2, w = cw, h = ch } }

            if trinkets > 0 then
                local th = trinkets * HIGH + 2 * MARGIN
                local y = rows <= 2 and TOP - th / 2 or out.combat.y

                out.trinkets = { x = left + tw / 2, y = y, w = tw, h = th }
            end

            local beside = out.trinkets or out.combat

            out.swaps = { right = beside.x - beside.w / 2 - GAP, y = beside.y }

            return out
        end

        -- Where place `i` is: the centre of its icon.
        function M.where(i, columns)
            local f = M.frame()
            local column, row = (i - 1) % columns, math.floor((i - 1) / columns)

            return f.combat.x + (column - (columns - 1) / 2) * WIDE, TOP - MARGIN - HIGH / 2 - row * HIGH
        end

        -- The Combat backdrop's size and centre (for its code), and the Trinket Bar's rows.
        function M.backdrop()
            local f = M.frame()

            return f.combat.w, f.combat.h, f.combat.y
        end

        function M.trinketRows()
            return #M.worn()
        end

        local function move(id, region, x, y)
            local base = BASE[id]

            if region.SetXOffsetRelative and region.SetYOffsetRelative then
                region:SetXOffsetRelative(x - base[1])
                region:SetYOffsetRelative(y - base[2])
            end
        end

        -- Whether aura `id` may show by the layout, and, out of combat, its region moved there.
        -- An aura of none of the three: true, untouched.
        function M.shown(id, region)
            if not BASE[id] then
                return true
            end

            local f = M.frame()
            local x, y, show = nil, nil, true

            if id == "General - Combat Backdrop" then
                x, y = f.combat.x, f.combat.y
            elseif id == "General - Trinket Backdrop" then
                show = f.trinkets ~= nil
                x, y = f.trinkets and f.trinkets.x, f.trinkets and f.trinkets.y
            elseif id == "General - Use Trinket 1" or id == "General - Use Trinket 2" then
                -- One place per trinket worn, from the top: a lone trinket in either slot is first.
                local slot = id == "General - Use Trinket 1" and 13 or 14
                local index

                for i, worn in ipairs(M.worn()) do
                    if worn == slot then
                        index = i
                    end
                end

                show = index ~= nil and f.trinkets ~= nil

                if show then
                    x, y = f.trinkets.x, f.trinkets.y + f.trinkets.h / 2 - MARGIN - HIGH / 2 - (index - 1) * HIGH
                end
            elseif id:find("^General %- Swap Trinket ") then
                local i = tonumber(id:match("(%d+)$"))

                x, y = f.swaps.right - 20 - (i - 1) * 40, f.swaps.y
            else
                local columns, _, places = M.layout()
                local place = places[id]

                show = place ~= nil

                if show then
                    x, y = M.where(place, columns)
                end
            end

            if region and x and not (InCombatLockdown and InCombatLockdown()) then
                move(id, region, x, y)

                if region.trapRedraw then
                    region.trapRedraw()
                end
            end

            return show
        end

        -- A trinket put on or taken off moves the bars: every aura looks again (TRAP_CHILL, which the
        -- shared trigger that places them listens for).
        if CreateFrame then
            local watcher = CreateFrame("Frame")

            watcher:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
            watcher:SetScript("OnEvent", function(_, _, slot)
                if slot == 13 or slot == 14 then
                    WeakAuras.ScanEvents("TRAP_CHILL")
                end
            end)
        end

        return M
    end,
}
