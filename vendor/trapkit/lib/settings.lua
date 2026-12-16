-- Layered settings (see docs/settings.md). A value is the first one found in: the active profile,
-- this character, every character (account), else the default worked out for this character. A
-- project without profiles (no `profiles` on its setting-list) has the last three only. All are
-- kept in one table, the project's saved data handed to `attach`:
--   { account = {...}, characters = { ["First Last"] = { profile = "Raiding", ... } },
--     profiles = { Raiding = {...} }, window = {...}, minimap = {...} }
-- each layer holding only what it sets, shaped by the dotted keys of setting-list ("ui.scale" is
-- ui = { scale = ... }).
--
-- A change calls every watcher (`watch`), and moves `generation` on, so a project that works
-- something out from the settings can keep it until the next change.
return {
    name = "settings",
    dependencies = { "brand", "chat", "log", "setting-list" },
    init = function(require)
        local BRAND, chat = require("brand"), require("chat")
        local M = {}
        local byKey = {}

        M.list = require("setting-list")
        M.layers = M.list.profiles and { "profile", "character", "account" } or { "character", "account" }
        M.generation = 0

        for _, s in ipairs(M.list) do
            byKey[s.key] = s
        end

        local store = { account = {}, characters = {}, profiles = {} }
        local who, default
        local shipped = {}

        for _, name in ipairs(M.list.profiles or {}) do
            shipped[name] = true
        end

        local function find(t, key)
            for part in key:gmatch("[^.]+") do
                if type(t) ~= "table" then
                    return nil
                end

                t = t[part]
            end

            return t
        end

        local function copy(v)
            if type(v) ~= "table" then
                return v
            end

            local out = {}

            for k, x in pairs(v) do
                out[k] = copy(x)
            end

            return out
        end

        -- Writes `value` at `key` in `t` (nil removes it, and any table it leaves empty).
        local function put(t, key, value)
            local parts, path = {}, { t }

            for part in key:gmatch("[^.]+") do
                parts[#parts + 1] = part
            end

            for i = 1, #parts - 1 do
                if type(t[parts[i]]) ~= "table" then
                    if value == nil then
                        return
                    end

                    t[parts[i]] = {}
                end

                t = t[parts[i]]
                path[#path + 1] = t
            end

            t[parts[#parts]] = value

            for i = #parts - 1, 1, -1 do
                if next(path[i + 1]) == nil then
                    path[i][parts[i]] = nil
                end
            end
        end

        local watchers = {}

        local function changed()
            M.generation = M.generation + 1

            for _, fn in pairs(watchers) do
                fn()
            end
        end

        -- Calls `fn` after every change of a setting, a profile or a default. One per `name`:
        -- registering again replaces it.
        function M.watch(name, fn)
            watchers[name] = fn
        end

        -- This character's name in the store: its whole name. WoW Forever has no realms, and
        -- characters have a first and a last name. Seen in the client (2026-12-08): UnitName gives
        -- the first name only ("Cuda" for Cuda Kernel, Cuda Bank and Cuda Test alike), while the
        -- player frame shows the whole name; so the name is read from there (PlayerName, its text),
        -- and from UnitName only while that is empty.
        function M.me()
            local shown = PlayerName and PlayerName.GetText and PlayerName:GetText()

            if type(shown) == "string" and shown ~= "" then
                return shown
            end

            return UnitName("player") or "?"
        end

        -- Notes this character as one that has played (so the window can list it), once its whole
        -- name is known; and tells the watchers when the name it answers to changed, as the
        -- character layer it reads may be another. Called on PLAYER_ENTERING_WORLD.
        local known

        function M.arrive()
            local me = M.me()

            -- What was worked out before the whole name was known may be another character's.
            M.generation = M.generation + 1
            store.characters[me] = type(store.characters[me]) == "table" and store.characters[me] or {}

            -- The first time on this account: one chat line on where things are, when the project
            -- has one. A project that welcomes in its own way leaves it out and uses `welcomed`.
            if not store.welcomed and BRAND.welcome then
                store.welcomed = true
                chat.say(BRAND.welcome)
            end

            -- After an update: one chat line with the new version. The first load only notes the
            -- version, and a development build says nothing.
            local version = BRAND.version

            if version and version ~= "develop" and not version:find("@", 1, true) then
                if store.version and store.version ~= version then
                    chat.say("updated to " .. version .. " (from " .. store.version .. ")"
                        .. (BRAND.releases and ("; what is new: " .. BRAND.releases) or ""))
                end

                store.version = version
            end

            -- A profile lent before a reload or a logout: back now if the time is up, else when it is.
            local lent = M.lent()

            if lent then
                C_Timer.After(math.max(0, lent[1][2] - time()), M.expire)
            end

            if known and known ~= me then
                known = me
                changed()
            end

            known = me
        end

        -- Whether this account has been welcomed yet (the first-run line above, or the project's own
        -- way: a tour); `done` notes that it has (true) or clears the note (false); nil only reads.
        function M.welcomed(done)
            if done ~= nil then
                store.welcomed = done and true or nil
            end

            return store.welcomed == true
        end

        -- Every value set in one layer, the account's or a character's (`owner`, this one when left
        -- out), taken away, so its settings follow the defaults again. A character keeps the profile
        -- it uses; nothing but the values of the settings goes.
        function M.reset(where, owner)
            local t = where == "account" and store.account or store.characters[owner or M.me()]

            if type(t) ~= "table" then
                return
            end

            for _, s in ipairs(M.list) do
                put(t, s.key, nil)
            end

            changed()
        end

        -- A character's own settings gone (one no longer played, or a name that was wrong).
        function M.forget(name)
            store.characters[name] = nil
            changed()
        end

        -- The table of one layer (nil when it has none yet): the account's, a character's or a
        -- profile's, by `owner` (its name); with no owner, this character and its active profile.
        local function layer(name, create, owner)
            if name == "account" then
                return store.account
            end

            local list = name == "character" and store.characters or store.profiles

            if name == "character" then
                owner = owner or M.me()
            else
                owner = owner or M.profile()
            end

            if owner and create and type(list[owner]) ~= "table" then
                list[owner] = {}
            end

            return owner and list[owner]
        end

        local function character(create)
            return layer("character", create)
        end

        -- The character, as the defaults see it: `class` (token), `race` (token), `level` and
        -- `faction`, then what the project's setting-list adds (its `who(w)`: TrapAuras' professions
        -- and ruleset). Read here once, never inside a default (defaults must not call the game, so
        -- a test can run them with a made-up `who`).
        function M.who()
            if not who then
                local _, class = UnitClass("player")
                local _, race = UnitRace("player")

                who = { class = class, race = race, level = UnitLevel("player") or 1,
                        faction = UnitFactionGroup("player") }

                if M.list.who then
                    M.list.who(who)
                end
            end

            return who
        end

        -- A setting's default for this character, under `profile` (the active one when nil): the
        -- defaults see it as `who.profile`, so a profile the project ships (setting-list's
        -- `profiles`) sets nothing itself and still has defaults of its own.
        function default(s, profile)
            local w = M.who()

            w.profile = profile or M.profile()

            return s.default(w)
        end

        -- The value of setting `key`, the layer it came from ("profile", "character", "account" or
        -- "default"), and for a default, why (when its function says).
        function M.get(key)
            local s = assert(byKey[key], "no setting " .. tostring(key))

            for _, name in ipairs(M.layers) do
                local value = find(layer(name), key)

                if value ~= nil then
                    return value, name
                end
            end

            local value, why = default(s)

            return value, "default", why
        end

        -- The value setting `key` has in one layer (`owner` as for the layers above), nil when it
        -- is not set there.
        function M.stored(key, where, owner)
            local value = find(layer(where, false, owner), key)

            return value
        end

        -- What a layer falls back to where it sets nothing: the value and its layer, and for a
        -- default why. Every character falls back to the default; a character to every character;
        -- a profile to what this character has without it. (A default is this character's.)
        function M.under(key, where, owner)
            local s = assert(byKey[key], "no setting " .. tostring(key))
            local order = where == "account" and {} or where == "character" and { "account" } or { "character", "account" }

            for _, name in ipairs(order) do
                local value = find(layer(name), key)

                if value ~= nil then
                    return value, name
                end
            end

            local value, why = default(s, where == "profile" and owner or nil)

            return value, "default", why
        end

        -- Writes `value` for setting `s` into layer table `t`, and what the setting's `with(value)` says
        -- to write beside it, { { key, value }, ... } (a nil value removes): settings that go together,
        -- such as two ways to say one number, of which one counts.
        local function write(t, s, value)
            put(t, s.key, copy(value))

            for _, pair in ipairs(s.with and s.with(value) or {}) do
                assert(byKey[pair[1]], "no setting " .. tostring(pair[1]))
                put(t, pair[1], copy(pair[2]))
            end
        end

        -- Keeps `value` for setting `key` in `where` ("character", "account" or "profile"), for
        -- `owner` (this character, or its active profile, when nil).
        function M.set(key, value, where, owner)
            local s = assert(byKey[key], "no setting " .. tostring(key))

            local t = layer(where, true, owner)

            if t then
                write(t, s, value)
                changed()
            end
        end

        -- Keeps several settings at once, `list` being { { key, value }, ... }: one change, so
        -- everything that follows a change looks once, not once for each.
        function M.setMany(list, where, owner)
            local t = layer(where, true, owner)

            if t then
                for _, pair in ipairs(list) do
                    write(t, assert(byKey[pair[1]], "no setting " .. tostring(pair[1])), pair[2])
                end

                changed()
            end
        end

        -- Drops setting `key` from `where`, so the next layer down answers.
        function M.clear(key, where, owner)
            local t = layer(where, false, owner)

            if t then
                put(t, key, nil)
                changed()
            end
        end

        -- Where `name` keeps its place, out of the settings list (where a thing is, not how the
        -- project works) but in the same saved table: "window" (the settings window's place, size
        -- and shut areas), "minimap" (LibDBIcon writes it), and any of the project's own.
        function M.place(name)
            store[name] = type(store[name]) == "table" and store[name] or {}

            return store[name]
        end

        -- The profile of a character that has not picked one: the project's choice for this
        -- character (its setting-list's `firstProfile(who)`: TrapAuras' Hardcore on the Hardcore
        -- ruleset), else the first it ships. Nil without profiles.
        function M.first()
            local list = M.list

            return list.profiles and (list.firstProfile and list.firstProfile(M.who()) or list.profiles[1])
        end

        -- This character's active profile.
        function M.profile()
            local mine = character()

            return mine and mine.profile or M.first()
        end

        -- Every profile's name: the project's own first, in their order, then the player's in
        -- alphabetical order.
        function M.profiles()
            local names = {}

            for name in pairs(store.profiles) do
                if not shipped[name] then
                    names[#names + 1] = name
                end
            end

            table.sort(names)

            for i, name in ipairs(M.list.profiles or {}) do
                table.insert(names, i, name)
            end

            return names
        end

        -- Whether profile `name` is one the project ships (it cannot be removed, only emptied).
        function M.shipped(name)
            return shipped[name] == true
        end

        local function use(name)
            character(true).profile = name
            changed()
        end

        -- Profiles for a while (the minimap button's list, Ctrl+Shift+click), per character, as a
        -- stack: { base = the profile before them all (false: none), stack = { { name, ends }, ... } },
        -- the one in use last, `ends` a time(). Each one lent goes on top; any under it that would end
        -- sooner goes, since it could never come back. When the top one ends the next comes back,
        -- and after the last the base. Picking a profile for good clears it all. Kept in the saved
        -- data, so a reload or a login after the time is up goes back too.
        local function borrowed()
            store.borrowed = type(store.borrowed) == "table" and store.borrowed or {}

            return store.borrowed
        end

        -- This character's loans (nil for none; one kept in an older shape is dropped).
        local function loans()
            local mine = borrowed()[M.me()]

            if mine and type(mine.stack) ~= "table" then
                mine, borrowed()[M.me()] = nil, nil
            end

            return mine
        end

        -- Picks the profile this character uses, for good (profiles used for a while are forgotten).
        function M.use(name)
            borrowed()[M.me()] = nil
            use(name)
        end

        -- The profiles lent, the one in use first, as { name, ends }, and the one after them all
        -- (nil when there are none).
        function M.lent()
            local mine = loans()

            if mine and #mine.stack > 0 then
                local out = {}

                for i = #mine.stack, 1, -1 do
                    out[#out + 1] = mine.stack[i]
                end

                return out, mine.base or M.first()
            end
        end

        -- The ones whose time is up go, and the next comes back (early calls change nothing); a
        -- look again when the next one ends.
        function M.expire()
            local mine = loans()

            if not mine then
                return
            end

            local before = #mine.stack

            while #mine.stack > 0 and time() >= mine.stack[#mine.stack][2] - 1 do
                table.remove(mine.stack)
            end

            if #mine.stack == before then
                return
            end

            local top = mine.stack[#mine.stack]

            if top then
                use(top[1])
                C_Timer.After(math.max(0, top[2] - time()), M.expire)
            else
                borrowed()[M.me()] = nil
                use(mine.base or nil)
            end

            chat.say("back to the profile " .. M.profile() .. ".")
        end

        -- A number of minutes in words: "6 seconds", "1 minute", "2 minutes 30 seconds".
        function M.duration(minutes)
            local total = math.floor(minutes * 60 + 0.5)
            local m, s = math.floor(total / 60), total % 60
            local parts = {}

            if m > 0 then
                parts[#parts + 1] = m .. (m == 1 and " minute" or " minutes")
            end

            if s > 0 or m == 0 then
                parts[#parts + 1] = s .. (s == 1 and " second" or " seconds")
            end

            return table.concat(parts, " ")
        end

        -- Uses profile `name` for `minutes`, on top of any lent already (see borrowed). Not the one
        -- in use: it would only give way to itself.
        function M.lend(name, minutes)
            if name == M.profile() then
                return false
            end

            local mine = loans()

            if not mine then
                local own = character()

                mine = { base = own and own.profile or false, stack = {} }
                borrowed()[M.me()] = mine
            end

            local ends = time() + minutes * 60

            while #mine.stack > 0 and mine.stack[#mine.stack][2] <= ends do
                table.remove(mine.stack)
            end

            mine.stack[#mine.stack + 1] = { name, ends }
            use(name)
            C_Timer.After(minutes * 60, M.expire)
            chat.say("the profile " .. name .. " for " .. M.duration(minutes) .. ".")

            return true
        end

        -- The characters with settings of their own, and this one, by name.
        function M.characters()
            local names, seen = {}, {}

            for name in pairs(store.characters) do
                seen[name] = true
                names[#names + 1] = name
            end

            if not seen[M.me()] then
                names[#names + 1] = M.me()
            end

            table.sort(names)

            return names
        end

        -- A new profile, empty (nothing happens when one of that name exists).
        function M.create(name)
            store.profiles[name] = type(store.profiles[name]) == "table" and store.profiles[name] or {}
            changed()
        end

        -- A profile gone, and no character uses it any more; one the project ships is only emptied,
        -- back to its defaults, and stays in use.
        function M.remove(name)
            store.profiles[name] = nil

            if shipped[name] then
                changed()

                return
            end

            for _, t in pairs(store.characters) do
                if type(t) == "table" and t.profile == name then
                    t.profile = nil
                end
            end

            changed()
        end

        -- Settings from an installer (TrapAuras' make install, from config.local.lua: shaped like the
        -- store, with `id` and `reset`), applied once per install: `reset` empties every layer first and clears
        -- the welcomed note, a clean start.
        -- Only keys of known settings are taken.
        function M.apply(given)
            if type(given) ~= "table" or given.id == nil or given.id == store.applied then
                return
            end

            if given.reset then
                store.account, store.characters, store.profiles, store.borrowed = {}, {}, {}, {}
                store.welcomed = nil
            end

            local function take(into, from)
                for key in pairs(byKey) do
                    local value = find(from, key)

                    if value ~= nil then
                        put(into, key, copy(value))
                    end
                end
            end

            take(store.account, given.account)

            for name, values in pairs(type(given.characters) == "table" and given.characters or {}) do
                store.characters[name] = type(store.characters[name]) == "table" and store.characters[name] or {}
                take(store.characters[name], values)

                if type(values) == "table" and values.profile ~= nil then
                    store.characters[name].profile = values.profile
                end
            end

            for name, values in pairs(type(given.profiles) == "table" and given.profiles or {}) do
                store.profiles[name] = type(store.profiles[name]) == "table" and store.profiles[name] or {}
                take(store.profiles[name], values)
            end

            -- Where the minimap button and the window sit, when the installer says (after a reset they
            -- would be back at their defaults).
            for _, name in ipairs({ "minimap", "window" }) do
                if type(given[name]) == "table" then
                    store[name] = copy(given[name])
                end
            end

            store.applied = given.id
            M.generation = M.generation + 1
        end

        -- Profiles the project no longer ships (its setting-list's `renamed`, { { old, new }, ... }) are
        -- moved to the one that took their place: a character's choice of one, a profile lent and the
        -- one to come back after, and what was set in it, setting by setting, where the new one sets
        -- nothing (so the first of two folded into one wins).
        local function rename()
            for _, pair in ipairs(M.list.renamed or {}) do
                local old, new = pair[1], pair[2]
                local from = store.profiles[old]

                if type(from) == "table" then
                    local into = type(store.profiles[new]) == "table" and store.profiles[new] or {}

                    for key in pairs(byKey) do
                        local value = find(from, key)

                        if value ~= nil and find(into, key) == nil then
                            put(into, key, value)
                        end
                    end

                    store.profiles[new] = into
                end

                store.profiles[old] = nil

                for _, t in pairs(store.characters) do
                    if type(t) == "table" and t.profile == old then
                        t.profile = new
                    end
                end

                for _, t in pairs(type(store.borrowed) == "table" and store.borrowed or {}) do
                    if type(t) == "table" and t.base == old then
                        t.base = new
                    end

                    for _, loan in ipairs(type(t) == "table" and type(t.stack) == "table" and t.stack or {}) do
                        if type(loan) == "table" and loan[1] == old then
                            loan[1] = new
                        end
                    end
                end
            end
        end

        -- The character read again (a level, or what the project's `who` adds and its `same(before,
        -- after)` compares: a profession learned or ranked up), and the watchers told when a default
        -- may have changed. A level-up event gives the new `level`, taken should UnitLevel still answer
        -- the old one then.
        function M.relearn(level)
            local before = M.who()

            who = nil

            local after = M.who()

            if tonumber(level) and tonumber(level) > after.level then
                after.level = tonumber(level)
            end

            if before.level ~= after.level or (M.list.same and not M.list.same(before, after)) then
                changed()
            end
        end

        -- Call once, after the saved data is loaded (ADDON_LOADED for an addon): `saved` is the table
        -- the game stores (made first when nil: `MyAddonDB = MyAddonDB or {}`), and `given` what an
        -- installer hands over, if any (see apply). The setting-list's `migrate(layer, settings)` goes
        -- first, for each layer already kept (the account's, each character's and each profile's). The
        -- defaults are worked out again when the level changes, and on the setting-list's `relearnOn`
        -- events (TrapAuras' SKILL_LINES_CHANGED).
        function M.attach(saved, given)
            store = saved

            for _, name in ipairs({ "account", "characters", "profiles" }) do
                store[name] = type(store[name]) == "table" and store[name] or {}
            end

            M.generation = M.generation + 1

            -- What the project kept in an older shape, brought up to date before the installer's.
            if M.list.migrate then
                M.list.migrate(store.account, M)

                for _, name in ipairs({ "characters", "profiles" }) do
                    for _, t in pairs(store[name]) do
                        if type(t) == "table" then
                            M.list.migrate(t, M)
                        end
                    end
                end
            end

            M.apply(given)
            -- After the installer's, so an installer that still names an old profile is moved too.
            rename()

            --@debug@
            require("log").print("settings", "for", M.me(), "profile", tostring(M.profile()))
            --@end-debug@

            local watcher = CreateFrame("Frame")

            watcher:RegisterEvent("PLAYER_LEVEL_UP")
            watcher:RegisterEvent("PLAYER_ENTERING_WORLD")

            for _, event in ipairs(M.list.relearnOn or {}) do
                watcher:RegisterEvent(event)
            end

            watcher:SetScript("OnEvent", function(_, event, level)
                if event == "PLAYER_ENTERING_WORLD" then
                    M.arrive()
                else
                    M.relearn(event == "PLAYER_LEVEL_UP" and level or nil)
                end
            end)
        end

        return M
    end,
}
