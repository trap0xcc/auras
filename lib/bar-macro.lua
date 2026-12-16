-- The icon and tooltip of a macro you made for your bars. Aura code may not create or edit a macro,
-- but it may say which item a macro stands for (SetMacroItem): a macro with the question-mark icon
-- and #showtooltip then shows that item's icon, tooltip and count. Your macro is found by its text,
-- so it can have any name and sit in either tab. NOT YET SEEN IN THE CLIENT.
return {
    name = "bar-macro",
    dependencies = { "settings" },
    init = function(require)
        local settings = require("settings")
        local M = {}

        local shown = {}

        -- Say what a macro of the pack is called (always `...-Trap`, to stay clear of the player's own
        -- macros, and at most 16 characters) and what its text is. Aura code may not create a
        -- macro, but the player may, with one line typed into chat that reads this list (it is in the
        -- README): every aura that is loaded offers its macros here, so that line makes the ones
        -- this character can use, and after an update puts them right again.
        --
        -- The list hangs on a named frame, TrapAurasMacros.list: a global written by aura code
        -- stays inside ForeverAuras' sandbox, where a line typed into chat cannot see it (seen in
        -- the client 2026-12-06), but a named frame is a real global.
        --
        -- The line goes through `changes` (below) and says in chat which macros it made or updated.
        -- It is in the README and the release notes only, never in an aura: its text names the
        -- macro functions aura code may not call, and wago.io's code review flags every aura that
        -- carries such a name. The player may keep it as a macro named `Macros-Trap`; then
        -- General - Update Macros, which shows when a macro is missing or stale, runs it on a click.
        -- With no name, `offer` only makes the list ready.
        --
        -- Every macro names the toggle in setting-list that turns it off (`setting`, under
        -- "macros."). While it is off the macro is not made, and the line removes the one the pack
        -- made before: only a macro of that name that this session offered, never another.
        M.updater = "Macros-Trap"

        function M.offer(name, body, setting)
            local holder = _G.TrapAurasMacros or CreateFrame("Frame", "TrapAurasMacros")

            if type(holder.list) ~= "table" then
                holder.list = {}
            end

            if type(holder.settings) ~= "table" then
                holder.settings = {}
            end

            holder.changes, holder.sync = M.changes, M.sync

            if name then
                holder.list[name], holder.settings[name] = body, setting
            end

            -- Tell the update icon to look again, once, after the auras have all loaded.
            if not holder.told and C_Timer and WeakAuras and WeakAuras.ScanEvents then
                holder.told = true

                C_Timer.After(2, function()
                    holder.told = nil
                    WeakAuras.ScanEvents("TRAP_MACROS")
                end)
            end
        end

        -- Whether a macro of the list is turned off in the settings, and whether for every character
        -- (the account's layer). The macros are account-wide, so only an account-wide off removes
        -- one: off for one character or profile, the macro is only left alone there (another
        -- character may use it). Off by its default is never removed either: one that starts off (the spell macros, for the cap of 10) is not made, but one
        -- already there is kept and kept up to date (seen in the client: an update removed the 25
        -- spell macros a mage had on the bars).
        local function off(name)
            local holder = _G.TrapAurasMacros
            local key = holder and holder.settings and holder.settings[name]

            if key == nil then
                return false
            end

            local value, from = settings.get(key)

            return value == false, value == false and from == "account"
        end

        -- The macros turned off for every character that are still there, by name (the line removes
        -- them).
        local function removals()
            local holder, out = _G.TrapAurasMacros, {}

            for name in pairs(holder and holder.list or {}) do
                if name ~= M.updater and select(2, off(name)) and GetMacroIndexByName(name) ~= 0 then
                    out[#out + 1] = name
                end
            end

            table.sort(out)

            return out
        end

        -- The names of macros `names` (sorted) as one list for the tooltip: a set under one toggle
        -- (the 25 spell macros) by the toggle's name and how many, the rest by their own.
        local function grouped(names)
            local holder, count, out, done = _G.TrapAurasMacros, {}, {}, {}
            local of = holder and holder.settings or {}

            for _, name in ipairs(names) do
                if of[name] then
                    count[of[name]] = (count[of[name]] or 0) + 1
                end
            end

            table.sort(names)

            for _, name in ipairs(names) do
                local key = of[name]

                if key and count[key] > 1 then
                    if not done[key] then
                        local label = key

                        for _, s in ipairs(settings.list) do
                            if s.key == key then
                                label = s.name
                            end
                        end

                        done[key], out[#out + 1] = true, label .. " (" .. count[key] .. ")"
                    end
                else
                    out[#out + 1] = name
                end
            end

            return table.concat(out, ", ")
        end

        -- Whether a macro on the list is missing, has another text or is turned off and still there,
        -- for a player who has made them before (`Macros-Trap` exists). Someone who never ran the
        -- line is not asked to. Also returns what a click does, one line each: "Create ...",
        -- "Update ..." and "Delete ..." with the macros' names (a set under one toggle by its name).
        -- A Macros-Trap with the older line (it has no `sync()`) cannot remove a macro: then it
        -- says to copy the new line instead of "Delete", and the icon stays until that is done.
        function M.stale()
            local holder = _G.TrapAurasMacros

            if not (holder and type(holder.list) == "table" and GetMacroIndexByName and GetMacroInfo)
                or GetMacroIndexByName(M.updater) == 0 then
                return false
            end

            -- An empty Macros-Trap could not update anything, so a click would do nothing: stay
            -- hidden. (It is also how to say "leave my macros alone": empty it and keep it.)
            local _, _, updater = GetMacroInfo(GetMacroIndexByName(M.updater))

            if not (updater or ""):find("%S") then
                return false
            end

            local create, update, lines = {}, {}, {}

            for name, _, index in M.changes() do
                table.insert(index == 0 and create or update, name)
            end

            local gone = removals()

            if #create > 0 then
                lines[#lines + 1] = "Create " .. grouped(create)
            end

            if #update > 0 then
                lines[#lines + 1] = "Update " .. grouped(update)
            end

            if #gone > 0 then
                lines[#lines + 1] = (updater:find("sync()", 1, true) and "Delete " or "Copy the new Macros-Trap line from the README to delete ")
                    .. grouped(gone)
            end

            return #lines > 0, lines
        end

        -- The macros on the list that are missing or have another text, for the line: an iterator
        -- giving name, text and the macro's index (0 when missing), by name. The index is looked up
        -- as each one is handed out, not beforehand: the game keeps macros sorted by name, so a macro
        -- the line has just created moves the ones after it (seen in the client 2026-12-06: an index
        -- taken before creating Blizzard-Trap and IceBlock-Trap pointed at IceBarrier-Trap when
        -- IceLance-Trap was edited, and renamed it). It only reads macros;
        -- the line the player typed makes and edits them. The game hands a macro's text back with
        -- a newline at the end, so that is not a difference (seen in the client 2026-12-06: compared
        -- as it was, every macro came out "updated").
        function M.changes()
            local holder, out = _G.TrapAurasMacros, {}

            for name, body in pairs(holder and holder.list or {}) do
                local index = GetMacroIndexByName(name)
                local _, _, has = GetMacroInfo(index)

                local isOff, byPlayer = off(name)
                local keep = not isOff or (not byPlayer and index ~= 0)

                if keep and (index == 0 or (has or ""):gsub("%s+$", "") ~= body) then
                    out[#out + 1] = { name, body }
                end
            end

            table.sort(out, function(a, b) return a[1] < b[1] end)

            local n = 0

            return function()
                n = n + 1

                if out[n] then
                    return out[n][1], out[n][2], GetMacroIndexByName(out[n][1])
                end
            end
        end

        -- What the README's line works from: `changes` (name, text, index), then the macros turned
        -- off that are still there (name, no text, index: the line removes them); each with what is
        -- done to it, for the line's chat message ("created", "updated" or "removed"). Each index is
        -- looked up as it is handed out, as in `changes`: removing a macro moves those after it.
        -- `changes` stays for the older line, which only makes and edits.
        function M.sync()
            local change, gone, n = M.changes(), removals(), 0

            return function()
                local name, body, index = change()

                if name then
                    return name, body, index, index == 0 and "created" or "updated"
                end

                n = n + 1

                if gone[n] then
                    return gone[n], nil, GetMacroIndexByName(gone[n]), "removed"
                end
            end
        end

        -- Every macro whose text contains `marker` (the name of a button it clicks) shows the item `id`.
        -- `again` forgets what was shown last, for when the macros themselves changed. Nothing happens
        -- in combat, or while the game does not know the item's name yet.
        -- With `spell`, `id` is a spell's name and the macro shows that spell instead.
        function M.show(marker, id, again, spell)
            if InCombatLockdown() or not (SetMacroItem and GetNumMacros and GetMacroInfo) then
                return
            end

            local name = spell and id or (id and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id))

            if not name or (name == shown[marker] and not again) then
                return
            end

            shown[marker] = name

            -- Account-wide macros come first, the character's own after them.
            local shared, own = GetNumMacros()
            local first = (MAX_ACCOUNT_MACROS or 120) + 1

            for index = 1, first + (own or 0) - 1 do
                if index <= (shared or 0) or index >= first then
                    local _, _, body = GetMacroInfo(index)

                    if body and body:find(marker, 1, true) then
                        if spell then
                            if SetMacroSpell then
                                SetMacroSpell(index, name)
                            end
                        else
                            SetMacroItem(index, name)
                        end
                    end
                end
            end
        end

        return M
    end,
}
