-- The Combat bar, the Trinket Bar beside it and the Swap Trinket offers, laid out together.
--
-- Combat: a grid of places (columns and rows from the settings), each holding the action its
-- setting names; an action with no place hides. Trinket Bar: one place per trinket worn, one above
-- the other, to the left of Combat, and nothing with none. The two bars together are centred on
-- the screen (Combat alone without trinkets). Combat's top edge stays put and more rows grow it
-- downward; the Trinket Bar is centred on Combat's height beside it (seen in the client: with one
-- trinket, level with Combat's top, it looked out of place). The Swap Trinket offers sit to the
-- left of the Trinket Bar (of Combat without it), as far from it as the bars are from each other,
-- one under another, the column centred on that bar's height (seen in the client: side by side
-- and close, they did not read as part of the bars; from the top row, they sat high).
-- Each Combat and Trinket Bar icon has a grey placeholder behind it, laid out with it.
--
-- Every aura here is moved from the position its definition carries (BASE: the layout of a 4 by 2
-- Combat bar with two trinkets) by a relative offset (`SetXOffsetRelative`, `SetYOffsetRelative`,
-- the region calls a condition would make), out of combat only, as a click button follows its icon
-- only then. A backdrop is resized by its own code (`trapRedraw`, see shared:bar-backdrop).
return {
    name = "combat-bar",
    dependencies = { "aura-settings", "potion-tiers", "settings", "trinket-swap" },
    init = function(require)
        local settings, own, potions = require("settings"), require("aura-settings"), require("potion-tiers")
        local M = {}

        -- BETWEEN is the space between the Trinket Bar and the Combat bar, and left of them to the
        -- swap offers (seen in the client: 6 looked cramped). An offer is SWAP_W by SWAP_H.
        local WIDE, HIGH, BETWEEN, MARGIN, SWAP_W, SWAP_H = 52, 42, 12, 4, 40, 32
        -- The top edge of Combat's backdrop.
        local TOP = -134

        M.MAX_COLUMNS, M.MAX_ROWS = 5, 3

        -- Each action that can take a place, and its aura (setting-list's `combat`).
        M.actions = {}

        -- And the spell each needs, where it is one.
        local spellOf = {}

        for _, action in ipairs(settings.list.combat) do
            M.actions[action[1]] = action[2]
            spellOf[action[1]] = action[3]
        end

        -- Whether you carry fixed potion `name` (potion-tiers: Free Action, Limited Invulnerability,
        -- Swiftness) or a potion of its class line (Rage Potion), asked of the bags out of combat
        -- only: no place comes or goes in a fight, when nothing on the bar can move (the last one
        -- drunk, its icon hides and its grey placeholder stays).
        local held = {}

        local function carried(name)
            if not (InCombatLockdown and InCombatLockdown()) then
                local water = potions.fixed[name] and potions.fixed[name].water

                held[name] = (potions.carried(name) or water and potions.carried(water)) ~= nil
            end

            return held[name]
        end

        -- Whether this character can use action `name`: a fixed or class line potion while carried,
        -- any other item always, a spell once known (asked of the game; seen in the client: going by
        -- which icons had shown, every untrained spell counted, the triggers having run once at
        -- login before the load conditions).
        local function known(name)
            if potions.fixed[name] or potions.classLines[name] then
                return carried(name)
            end

            local spell = spellOf[name]

            return not spell or not IsSpellKnown or IsSpellKnown(spell)
        end

        M.known = known

        local byAura = {}

        for name, id in pairs(M.actions) do
            byAura[id] = name
        end

        -- The CDs aura that shows the cooldown of each Combat action and trinket, by its name
        -- ("Mage - Evocation" for Evocation; the potions share General - Potion; Nature's
        -- Swiftness drops the class it names). Actions with no cooldown aura are listed too, and
        -- match none.
        local covers = {
            ["General - Trinket 1"] = { "General - Use Trinket 1" },
            ["General - Trinket 2"] = { "General - Use Trinket 2" },
        }

        for name, id in pairs(M.actions) do
            local cd = name:find("Potion$") and "General - Potion"
                or id:match("^(.-) %- ") .. " - " .. name:gsub(" %(.*%)$", "")

            covers[cd] = covers[cd] or {}
            table.insert(covers[cd], id)
        end

        -- Whether Combat or Trinket Bar aura `id` has a place showing (its bar on, and a place on it).
        local function onBar(id)
            if not own.shown(id) then
                return false
            end

            if id == "General - Use Trinket 1" or id == "General - Use Trinket 2" then
                local slot = id == "General - Use Trinket 1" and 13 or 14

                for _, worn in ipairs(M.worn()) do
                    if worn == slot then
                        return true
                    end
                end

                return false
            end

            local _, _, places = M.layout()

            return places[id] ~= nil
        end

        -- Each icon's placeholder: a grey copy behind it (`<icon> Placeholder`), seen while the icon
        -- hides because it cannot be used, and drawing the cooldown's swipe. It takes its icon's
        -- place, and shows whenever its icon has one.
        local liveOf = {}

        for id in pairs(byAura) do
            liveOf[id .. " Placeholder"] = id
        end

        for i = 1, 2 do
            liveOf["General - Use Trinket " .. i .. " Placeholder"] = "General - Use Trinket " .. i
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
        --
        -- The places are one setting, `combat.places`: a list of the 15 places' actions. Not set
        -- anywhere, the bar follows the defaults, laid out each time: each place takes the next
        -- default action that is known (a spell not yet trained is left out), so a new character's
        -- bar has no gaps and each spell takes the next place once trained (seen in the client: a
        -- level 2 priest's bar was mostly holes). Once set (the first change in the window copies
        -- the whole set the bar shows, see `put`), the list is the bar as it stands: nothing is
        -- packed or moved by what is known or by the level (seen in the client: picking one place
        -- by hand while the others followed the defaults moved them about).
        --
        -- With neither size set anywhere, the bar fits the places in use: as many as the last one
        -- with an action (setting-list's combatSize), so filling or emptying a place resizes it.
        -- The defaults are laid out on the size that fits them; should the places in use need
        -- another, each place keeps its number. `defaults`: as if no set were kept.
        function M.layout(defaults)
            local count = M.MAX_COLUMNS * M.MAX_ROWS
            local set, from = settings.get("combat.places")

            if defaults then
                from = "default"
            end

            -- The size: set, else what fits the places in use (the defaults: what fits them, to
            -- lay them out).
            local columns, fromC = settings.get("combat.columns")
            local rows, fromR = settings.get("combat.rows")
            local fits = fromC == "default" and fromR == "default"
            local named = {}

            local function sized()
                columns = math.max(1, math.min(M.MAX_COLUMNS, tonumber(columns) or 4))
                rows = math.max(1, math.min(M.MAX_ROWS, tonumber(rows) or 2))
            end

            if from ~= "default" then
                for i = 1, count do
                    local name = type(set) == "table" and set[i]

                    named[i] = M.actions[name] and name or nil
                end
            else
                -- The class's two default rows (setting-list's combatRows), each its actions
                -- known; an action not known gives way to its stand-in (combatFallback: Mana
                -- Shield for Ice Barrier, the Evocation Scroll for Evocation).
                local fallback, taken = settings.list.combatFallback or {}, {}

                local function knownOf(list)
                    local out = {}

                    for _, name in ipairs(list) do
                        if not known(name) then
                            name = fallback[name]
                        end

                        if name and M.actions[name] and known(name) and not taken[name] then
                            taken[name] = true
                            out[#out + 1] = name
                        end
                    end

                    return out
                end

                local top, bottom = settings.list.combatRows(settings.who())

                top, bottom = knownOf(top), knownOf(bottom)

                if fits then
                    columns, rows = settings.list.combatSize(#top + #bottom)

                    -- Two rows as wide as the longer of the default rows, so the bottom one starts
                    -- the second row: Health Potion under Mana Potion (the player asked for it;
                    -- seen in the client: a level-1 warlock's Health Potion sat beside its Mana
                    -- Potion).
                    if rows == 2 and #top > 0 then
                        columns = math.max(columns, math.min(M.MAX_COLUMNS, math.max(#top, #bottom)))
                    end

                    -- A bottom row too long for one row (the potions carried) goes on to a third,
                    -- the bar as narrow as holds them all: the bottom row from the second row's
                    -- first place, and what of the top row does not fit the first after it (seen
                    -- in the client: an undead mage's top row of five made 12 places 5 by 3).
                    if #top > 0 and #bottom > columns then
                        columns = math.min(M.MAX_COLUMNS, math.max(#top, math.ceil(#bottom / (M.MAX_ROWS - 1))))
                        rows = math.min(M.MAX_ROWS, 1 + math.ceil(#bottom / columns))

                        for width = M.MAX_COLUMNS, 1, -1 do
                            local need = math.ceil((math.max(width, #top) + #bottom) / width)

                            if need <= M.MAX_ROWS and (#top >= width or #bottom <= width) then
                                columns, rows = width, need
                            end
                        end
                    end
                end

                sized()

                -- The top row's actions from the first place, the bottom's from the second row's
                -- first (so Health Potion leads it however wide the bar is), and whatever did not
                -- fit after (seen in the client: a four-place bar had Health Potion second). A
                -- short top row leaves the rest of the first row empty, as long as the bottom row
                -- fits the second; else (a size set by hand too narrow for it) the bottom's follow
                -- straight on, so none goes past the end of the bar (seen in the client: a level-1
                -- troll rogue's fourth action went past the end of a 2 by 2 bar, with an empty
                -- place before it).
                local full = #top >= columns or #bottom <= columns

                local function fill(queue, at)
                    for i = at, count do
                        if #queue == 0 then
                            return
                        end

                        if not named[i] then
                            named[i] = table.remove(queue, 1)
                        end
                    end
                end

                for i = 1, math.min(columns, #top) do
                    named[i] = table.remove(top, 1)
                end

                fill(bottom, rows > 1 and full and columns + 1 or 1)
                fill(top, 1)
            end

            local last = 0

            for i = 1, count do
                if named[i] then
                    last = i
                end
            end

            -- A saved set: what fits its places; the defaults' size stands as laid out.
            if fits and from ~= "default" then
                columns, rows = settings.list.combatSize(last)
            end

            sized()

            local places = {}

            for i = 1, columns * rows do
                local id = named[i] and M.actions[named[i]]

                if id and not places[id] then
                    places[id] = i
                end
            end

            M.named = named

            return columns, rows, places
        end

        -- What the bar uses now, for the settings window to show in place of a default: the size,
        -- and the action in each place (nil for none), after packing by what is known.
        -- `defaults`: what the defaults alone give, whatever set is kept.
        function M.effective(defaults)
            local columns, rows = M.layout(defaults)

            return columns, rows, M.named
        end

        -- Puts action `name` ("None": nothing) in place `i` of the set kept at layer `where`
        -- (`owner` as for settings.set). With no set there yet, the set this layer falls back to
        -- is copied whole first: a lower layer's, else the defaults as the bar shows them now. The
        -- action leaves any other place it had (that one becomes None); nothing else moves. The
        -- whole list is kept as one value.
        function M.put(i, name, where, owner)
            local count = M.MAX_COLUMNS * M.MAX_ROWS
            local set = settings.stored("combat.places", where, owner)
            local list = {}

            if set == nil then
                local under, from = settings.under("combat.places", where, owner)

                set = from == "default" and select(3, M.effective(true)) or under
            end

            for j = 1, count do
                local was = set[j]

                list[j] = (M.actions[was] and not (name ~= "None" and was == name)) and was or "None"
            end

            list[i] = M.actions[name] and name or "None"
            settings.set("combat.places", list, where, owner)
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
        -- trinkets), and where the swap offers go: the right edge and top of their column.
        --
        -- With no place holding an action, the Combat bar is not there at all (`combat.empty`: its
        -- backdrop hides) and the Trinket Bar is centred alone.
        --
        -- A bar turned off in the settings takes no room either, so the other is centred alone.
        -- All of it moved by the settings combat.x and combat.y (Position: across and up).
        function M.frame()
            local columns, rows, places = M.layout()
            local top = TOP + (tonumber((settings.get("combat.y"))) or 0)
            local empty = next(places) == nil or settings.get("show.combat") == false
            local trinkets = settings.get("show.trinkets") == false and 0 or #M.worn()
            local cw, ch = empty and 0 or columns * WIDE + 2 * MARGIN, rows * HIGH + 2 * MARGIN
            local tw = trinkets > 0 and WIDE + 2 * MARGIN or 0
            local gap = (trinkets > 0 and not empty) and BETWEEN or 0
            local left = -(tw + gap + cw) / 2 + (tonumber((settings.get("combat.x"))) or 0)
            local out = { top = top, combat = { x = left + tw + gap + cw / 2, y = top - ch / 2, w = cw, h = ch, empty = empty } }

            if trinkets > 0 then
                local th = trinkets * HIGH + 2 * MARGIN
                out.trinkets = { x = left + tw / 2, y = out.combat.y, w = tw, h = th }
            end

            local beside = out.trinkets or out.combat

            -- The column as tall as the offers there are now (trinket-swap), centred beside.
            local offers = math.max(1, math.min(4, #require("trinket-swap").current().offers))

            local high = offers * (SWAP_H + 2) - 2

            out.swaps = { right = beside.x - beside.w / 2 - BETWEEN, top = beside.y + high / 2, w = SWAP_W, h = high, offers = offers }

            return out
        end

        -- Where place `i` is: the centre of its icon.
        function M.where(i, columns)
            local f = M.frame()
            local column, row = (i - 1) % columns, math.floor((i - 1) / columns)

            return f.combat.x + (column - (columns - 1) / 2) * WIDE, f.top - MARGIN - HIGH / 2 - row * HIGH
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
        -- A CDs aura whose cooldown a placed Combat or Trinket Bar icon already shows: false (one
        -- swipe, not two). An aura of none of these: true, untouched.
        local laidFor, seen, again, regionOf = {}, {}, false, {}

        local function laid(id, region)
            if covers[id] then
                for _, action in ipairs(covers[id]) do
                    if onBar(action) then
                        return false
                    end
                end

                return true
            end

            -- A placeholder goes with its icon: not where the icon is turned off or sent away
            -- (Ctrl+Shift+click), and else laid out as it is. The icon's region is told where its
            -- placeholder is, for its button to sit over (secure-button: the icon itself hides).
            local live = liveOf[id]

            if region then
                regionOf[id] = region

                local placeholder = id .. " Placeholder"

                if liveOf[placeholder] then
                    region.trapPlace = function()
                        return regionOf[placeholder]
                    end
                end
            end

            if live then
                local away = _G.TrapAurasAway

                if not own.shown(live) or (away and away[live]) then
                    return false
                end

                id = live
            end

            if not BASE[id] then
                return true
            end

            -- A Combat action seen for the first time (loaded at login, or a spell just trained)
            -- may move the others when the places are packed: lay them out again, once a frame.
            if byAura[id] and not seen[id] then
                seen[id] = true

                if not again and C_Timer then
                    again = true
                    C_Timer.After(0, function()
                        again = false
                        WeakAuras.ScanEvents("TRAP_CHILL")
                    end)
                end
            end

            local f = M.frame()
            local x, y, show = nil, nil, true

            if id == "General - Combat Backdrop" then
                show = not f.combat.empty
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

                x, y = f.swaps.right - SWAP_W / 2, f.swaps.top - SWAP_H / 2 - (i - 1) * (SWAP_H + 2)

                -- How many offers this icon was placed for (the watcher below compares).
                laidFor[id] = f.swaps.offers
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

        -- Whether aura `id` may show by the layout (see `laid` above). The ones it keeps off are
        -- also kept in the shared table TrapAurasOffBar, for secure-button: at the start of a fight
        -- their buttons are not put over their old places (seen in the client: a Combat action with
        -- no place sits where place 1 is, and its button took the clicks meant for the Mana Potion
        -- there until the fight ended). One the settings keep off (turned off, its bar off, hidden
        -- until a level) is kept off the same way: no place for it, no button.
        function M.shown(id, region)
            local show = own.shown(id) and laid(id, region)
            local off = _G.TrapAurasOffBar or {}

            _G.TrapAurasOffBar = off
            off[id] = not show or nil

            return show
        end

        -- A trinket put on or taken off moves the bars, and a change in how many swap offers there
        -- are (a trinket banked or bought, the bags loading at login) moves their column: every
        -- aura looks again (TRAP_CHILL, which the shared trigger that places them listens for).
        -- trinket-swap says when the count changes, the frame after it sees the new bags; an offer
        -- placed for another count is laid out again (seen in the client: three offers laid out
        -- for one, and a 0.2 second wait after each bag change looked slow).
        require("trinket-swap").onCount = function()
            local now = math.max(1, math.min(4, #require("trinket-swap").current().offers))

            for _, count in pairs(laidFor) do
                if count ~= now then
                    return WeakAuras.ScanEvents("TRAP_CHILL")
                end
            end
        end

        if CreateFrame then
            local watcher = CreateFrame("Frame")

            watcher:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
            -- A spell trained (or the spellbook loaded at login) changes what the default places hold.
            watcher:RegisterEvent("SPELLS_CHANGED")
            -- So does a fixed potion bought or used up, once out of combat (`carried`).
            watcher:RegisterEvent("BAG_UPDATE_DELAYED")
            watcher:RegisterEvent("PLAYER_REGEN_ENABLED")

            local bags = {}

            watcher:SetScript("OnEvent", function(_, event, slot)
                if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_REGEN_ENABLED" then
                    if InCombatLockdown() then
                        return
                    end

                    local changed = false

                    for _, names in ipairs({ potions.fixed, potions.classLines }) do
                        for name in pairs(names) do
                            local now = potions.carried(name) ~= nil

                            changed = changed or bags[name] ~= now
                            bags[name] = now
                        end
                    end

                    if changed then
                        WeakAuras.ScanEvents("TRAP_CHILL")
                    end
                elseif event == "SPELLS_CHANGED" or slot == 13 or slot == 14 then
                    WeakAuras.ScanEvents("TRAP_CHILL")
                end
            end)
        end

        return M
    end,
}
