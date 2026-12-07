-- The icon and tooltip of a macro you made for your bars. Aura code may not create or edit a macro,
-- but it may say which item a macro stands for (SetMacroItem): a macro with the question-mark icon
-- and #showtooltip then shows that item's icon, tooltip and count. Your macro is found by its text,
-- so it can have any name and sit in either tab. NOT YET SEEN IN THE CLIENT.
return {
    name = "bar-macro",
    dependencies = {},
    init = function(require)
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
        -- The list always holds `Macros-Trap`, a macro of that same line: once it exists, pressing
        -- it (or clicking General - Update Macros, which shows when a macro is missing or stale)
        -- does what the pasted line did. With no name, only that one is offered.
        M.updater = "Macros-Trap"
        -- It goes through `changes` (below) and says in chat which macros it made or updated.
        M.line = '/run local i="INV_MISC_QUESTIONMARK" for n,b,x in TrapAurasMacros.changes() do if x<1 then CreateMac'
            .. 'ro(n,i,b) else EditMacro(x,n,i,b) end print("TrapAuras: "..(x<1 and "created" or "updated").." macro "..n) end'

        function M.offer(name, body)
            local holder = _G.TrapAurasMacros or CreateFrame("Frame", "TrapAurasMacros")

            if type(holder.list) ~= "table" then
                holder.list = {}
            end

            holder.list[M.updater] = M.line
            holder.changes = M.changes

            if name then
                holder.list[name] = body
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

        -- Whether a macro on the list is missing or has another text, for a player who has made
        -- them before (`Macros-Trap` exists). Someone who never ran the line is not asked to.
        -- Also returns which ones, as a list of "Name (missing)" and "Name (out of date)".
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

            local names = {}

            for name, _, index in M.changes() do
                names[#names + 1] = name .. (index == 0 and " (missing)" or " (out of date)")
            end

            return #names > 0, names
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

                if index == 0 or (has or ""):gsub("%s+$", "") ~= body then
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
