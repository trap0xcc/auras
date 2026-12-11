-- The pack's settings (see docs/settings.md). A value is the first one found in: the active profile, this
-- character, every character (account), else the default worked out for this character. All are kept
-- in Trap - Library's saved data, which ForeverAuras keeps for the whole account:
--   { account = {...}, characters = { ["First Last"] = { profile = "Raiding", ... } },
--     profiles = { Raiding = {...} } }
-- each holding only what it sets, shaped by the dotted keys of setting-list ("trinkets.preference"
-- is trinkets = { preference = ... }). A change sends TRAP_LIBRARY, which every trigger that uses the
-- library listens for.
return {
    name = "settings",
    dependencies = { "log", "setting-list", "skills" },
    init = function(require, trap)
        local M = {}
        local byKey = {}

        local skills = require("skills")

        M.list = require("setting-list")
        M.layers = { "profile", "character", "account" }

        local byAura = {}

        for _, s in ipairs(M.list) do
            byKey[s.key] = s

            for _, id in ipairs(s.auras or {}) do
                byAura[id] = byAura[id] or {}
                byAura[id][s.leaf] = s
            end
        end

        local store = { account = {}, characters = {}, profiles = {} }
        local who, default
        local shipped = {}

        for _, name in ipairs(M.list.profiles) do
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

        -- Triggers hear of a change through TRAP_LIBRARY; code that runs on game events (a frame's
        -- OnEvent) through `watch`.
        local configs = {}

        local function changed()
            configs = {}
            WeakAuras.ScanEvents("TRAP_LIBRARY")

            for _, fn in pairs(watchers) do
                fn()
            end
        end

        -- Calls `fn` after every change of a setting, a profile or a default. One per `name` (an
        -- aura's id): an aura that is set up again replaces its own.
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
        -- name is known; and tells the pack when the name it answers to changed, as the character
        -- layer it reads may be another.
        local known

        function M.arrive()
            local me = M.me()

            -- What was worked out before the whole name was known may be another character's.
            configs = {}
            store.characters[me] = type(store.characters[me]) == "table" and store.characters[me] or {}

            -- The first time the pack loads on this account: one chat line on where things are.
            if not store.welcomed then
                store.welcomed = true
                print("|cff69ccf0TrapAuras:|r click the Trap button on the minimap for the settings, and right-click"
                    .. " it to pick how you play; Ctrl+Shift+click hides any icon for a while.")
            end

            -- After an update: one chat line with the new version and where to read what changed. The
            -- first load only notes the version, and a development build says nothing.
            local version = trap and trap.version

            if version and version ~= "develop" then
                if store.version and store.version ~= version then
                    print("|cff69ccf0TrapAuras:|r updated to " .. version .. " (from " .. store.version
                        .. "); what is new: github.com/trap0xcc/auras/releases")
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

        -- A character's own settings gone (one no longer played, or a name that was wrong).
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

        -- The character, as the defaults see it.
        function M.who()
            if not who then
                local _, class = UnitClass("player")
                local _, race = UnitRace("player")
                -- Every profession, by its English name (from its skill line, as the setting-list names
                -- them, whatever the client's language). GetProfessions answers up to six list
                -- positions, some of them nil; all are kept (seen in the client: written
                -- `{ GetProfessions and GetProfessions() }`, only the first one was, so a miner with
                -- Fishing and Engineering was given the Mining camp item). A client without it has none.
                local professions, indexes = {}, {}

                if GetProfessions then
                    indexes = { GetProfessions() }
                end

                for i = 1, 6 do
                    if indexes[i] then
                        local name, _, rank, _, _, _, line = GetProfessionInfo(indexes[i])

                        name = skills.names[line] or name

                        if name then
                            professions[name] = rank or 0
                        end
                    end
                end

                -- The Hardcore ruleset (seen in the client 2026-12-09: C_GameRules is there and says
                -- false on a PvE character; not yet seen true, the ruleset is not out).
                local rules = _G.C_GameRules

                who = { class = class, race = race, level = UnitLevel("player") or 1,
                        faction = UnitFactionGroup("player"), professions = professions,
                        hardcore = rules and rules.IsHardcoreActive and rules.IsHardcoreActive() == true }
            end

            return who
        end

        -- A setting's default for this character, under `profile` (the active one when nil): the
        -- defaults see it as `who.profile`, so a profile the pack ships (setting-list's `profiles`)
        -- sets nothing itself and still has defaults of its own.
        function default(s, profile)
            local w = M.who()

            w.profile = profile or M.profile()

            return s.default(w)
        end

        -- Whether aura `id` may show by its bar's setting (setting-list's "show." keys): its group is
        -- its parent in ForeverAuras' data. Asked from each aura's own trigger (shared:not-chilling),
        -- where GetData answers (it fails outside an aura's run, see conjured). An aura whose group is
        -- not known (yet) shows.
        -- The swap offers (Trinkets) go with the Trinket Bar.
        local bars = { Items = "show.items", Buffs = "show.buffs", Combat = "show.combat", ["Trinket Bar"] = "show.trinkets",
                       Trinkets = "show.trinkets", CDs = "show.cds" }
        local parents, plain = {}, {}

        -- The group (bar) an aura is in: Items, Buffs, Combat or CDs; nil while not known. None for
        -- a Combat or Trinket Bar icon's grey placeholder, which goes with its icon (combat-bar): it
        -- has no menu and is not offered to turn off.
        function M.bar(id)
            if type(id) == "string" and id:find(" Placeholder$") then
                return nil
            end

            if not parents[id] then
                local fa = _G.ForeverAuras
                local d = fa and fa.GetData and fa.GetData(id)

                parents[id] = d and d.parent
                plain[id] = d and d.regionType ~= nil and d.regionType ~= "icon" or nil
            end

            return parents[id]
        end

        -- Whether aura `id` is one of its bar's icons, not something drawn with them (a bar's
        -- backdrop): only an icon has a tooltip, a right-click menu or a place in "Never show"
        -- (seen in the client: the Combat backdrop said "General - Combat Backdrop" over an empty
        -- place, and its right-click turned the backdrop off).
        function M.isIcon(id)
            return M.bar(id) ~= nil and not plain[id]
        end

        -- The setting of each bar's icons turned off one by one (see tier-menu).
        M.offKeys = { Buffs = "buffs.off", CDs = "cds.off", Combat = "combat.off" }

        -- The setting that turns icon `id` off on its own (nil off the Buffs and CDs bars): its
        -- owner's ("Mage - Blink": cds.off.mage), else the bar's (General ones, and any owner
        -- without a list of its own).
        function M.offKey(id)
            local base = M.offKeys[M.bar(id)]
            local owner = base and type(id) == "string" and id:match("^(.-) %- ")
            local key = owner and base .. "." .. M.list.slug(owner)

            return key and byKey[key] and key or base
        end

        -- An icon turned off on its own does not show either.
        function M.shown(id)
            local key = bars[M.bar(id)]

            if key and M.get(key) == false then
                return false
            end

            local off = M.offKey(id)

            for _, other in ipairs(off and M.get(off) or {}) do
                if other == id then
                    return false
                end
            end

            return true
        end

        -- What a "Never show" offers in the window: the icons of bar `bar` (and `owner`; the bar's own
        -- list without one) turned off, then the rest seen so far, each part by name.
        M.list.offerIcons = function(bar, owner)
            local key = M.offKeys[bar] .. (owner and ("." .. M.list.slug(owner)) or "")
            local off, rest, gone = {}, {}, {}

            for _, id in ipairs(M.get(key)) do
                off[#off + 1], gone[id] = id, true
            end

            for id, parent in pairs(parents) do
                if parent == bar and not gone[id] and not plain[id] and M.offKey(id) == key then
                    rest[#rest + 1] = id
                end
            end

            table.sort(off)
            table.sort(rest)

            for _, id in ipairs(rest) do
                off[#off + 1] = id
            end

            return off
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

        -- The settings of aura `id` as its code reads them, each by the name it knows it by (`leaf` in
        -- setting-list): what aura_env.config held when they were Custom Options. A choice from a fixed
        -- list reads as its number in the list (the default's, should the name be unknown).
        -- Worked out once per aura until something changes (a setting, a profile, a default: see
        -- `changed`), as reminders ask on every bag update; the table is shared, so read it only.
        function M.config(id)
            if configs[id] then
                return configs[id]
            end

            local out = {}

            for leaf, s in pairs(byAura[id] or {}) do
                local value = M.get(s.key)

                if s.values then
                    local index, fallback = nil, default(s)

                    for i, v in ipairs(s.values) do
                        if v == value then
                            index = i
                        elseif v == fallback and not index then
                            index = i
                        end
                    end

                    value = index or 1
                end

                out[leaf] = value
            end

            configs[id] = out

            return out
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

        -- Keeps `value` for setting `key` in `where` ("character", "account" or "profile"), for
        -- `owner` (this character, or its active profile, when nil).
        function M.set(key, value, where, owner)
            assert(byKey[key], "no setting " .. tostring(key))

            local t = layer(where, true, owner)

            if t then
                put(t, key, copy(value))
                changed()
            end
        end

        -- Keeps several settings at once, `list` being { { key, value }, ... }: one change, so
        -- everything that follows a change looks once, not once for each.
        function M.setMany(list, where, owner)
            local t = layer(where, true, owner)

            if t then
                for _, pair in ipairs(list) do
                    assert(byKey[pair[1]], "no setting " .. tostring(pair[1]))
                    put(t, pair[1], copy(pair[2]))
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

        -- Where the settings window keeps its place and size.
        function M.window()
            store.window = type(store.window) == "table" and store.window or {}

            return store.window
        end

        -- The names this character has been told are not yet played with (see untested).
        function M.told()
            local me = M.me()

            store.told = type(store.told) == "table" and store.told or {}
            store.told[me] = type(store.told[me]) == "table" and store.told[me] or {}

            return store.told[me]
        end

        -- Where the minimap button keeps its place (LibDBIcon writes it).
        function M.minimap()
            store.minimap = type(store.minimap) == "table" and store.minimap or {}

            return store.minimap
        end

        -- This character's active profile (the first the pack ships, Questing, until it picks
        -- another), and every profile's name: the pack's
        -- own first, in their order, then the player's in alphabetical order.
        -- The profile of a character that has not picked one: Hardcore on the Hardcore ruleset,
        -- else Questing.
        function M.first()
            return M.who().hardcore and "Hardcore" or M.list.profiles[1]
        end

        function M.profile()
            local mine = character()

            return mine and mine.profile or M.first()
        end

        function M.profiles()
            local names = {}

            for name in pairs(store.profiles) do
                if not shipped[name] then
                    names[#names + 1] = name
                end
            end

            table.sort(names)

            for i, name in ipairs(M.list.profiles) do
                table.insert(names, i, name)
            end

            return names
        end

        -- Whether profile `name` is one the pack ships (it cannot be removed, only emptied).
        function M.shipped(name)
            return shipped[name] == true
        end

        local function use(name)
            character(true).profile = name
            changed()
        end

        -- Profiles for a while (Ctrl+Shift+click in the minimap button's list), per character, as a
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

            print("|cff69ccf0TrapAuras:|r back to the profile " .. M.profile() .. ".")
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
            print("|cff69ccf0TrapAuras:|r the profile " .. name .. " for " .. M.duration(minutes) .. ".")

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

        -- A profile gone, and no character uses it any more; one the pack ships is only emptied, back
        -- to its defaults, and stays in use.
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

        -- Settings from the installer (make install's config.local.lua, shaped like the store, with
        -- `id` and `reset`), applied once per install: `reset` empties every layer first. Only keys of
        -- known settings are taken.
        function M.apply(given)
            if type(given) ~= "table" or given.id == nil or given.id == store.applied then
                return
            end

            if given.reset then
                store.account, store.characters, store.profiles, store.borrowed = {}, {}, {}, {}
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
            configs = {}
        end

        -- Keeps the settings in `env.saved` (Trap - Library's), then takes the installer's, when
        -- AuraSync offers some. The defaults are worked out again when the level or a profession
        -- changes.
        function M.attach(env, given)
            env.saved = type(env.saved) == "table" and env.saved or {}
            store = env.saved
            configs = {}

            for _, name in ipairs({ "account", "characters", "profiles" }) do
                store[name] = type(store[name]) == "table" and store[name] or {}
            end

            M.apply(given)

            --@debug@
            require("log").print("settings", "for", M.me(), "profile", tostring(M.profile()))
            --@end-debug@

            local watcher = CreateFrame("Frame")

            watcher:RegisterEvent("PLAYER_LEVEL_UP")
            watcher:RegisterEvent("SKILL_LINES_CHANGED")
            watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
            watcher:SetScript("OnEvent", function(_, event)
                if event == "PLAYER_ENTERING_WORLD" then
                    M.arrive()
                else
                    M.relearn()
                end
            end)
        end

        -- The character read again (a level, a profession learned or ranked up), and the pack told
        -- when a default may have changed. SKILL_LINES_CHANGED also comes with every weapon skill point
        -- in a fight: only the level and the professions' ranks count.
        function M.relearn()
            local before = M.who()

            who = nil

            local after = M.who()
            local same = before.level == after.level

            for name, rank in pairs(before.professions) do
                same = same and after.professions[name] == rank
            end

            for name in pairs(after.professions) do
                same = same and before.professions[name] ~= nil
            end

            if not same then
                changed()
            end
        end

        return M
    end,
}
