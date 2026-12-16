-- The pack's own side of the settings (TrapKit's `settings` keeps the values, see docs/settings.md):
-- which bar an aura is on and whether it shows there, the icons turned off one by one, each aura's
-- settings as its code reads them, and what each character has been told.
return {
    name = "aura-settings",
    dependencies = { "settings" },
    init = function(require)
        local settings = require("settings")
        local list = settings.list
        local M = {}
        local byKey, byAura = {}, {}

        for _, s in ipairs(list) do
            byKey[s.key] = s

            for _, id in ipairs(s.auras or {}) do
                byAura[id] = byAura[id] or {}
                byAura[id][s.leaf] = s
            end
        end

        -- Whether aura `id` may show by its bar's setting (setting-list's "show." keys): its group is
        -- its parent in ForeverAuras' data. Asked from each aura's own trigger (shared:not-chilling),
        -- where GetData answers (it fails outside an aura's run, see conjured). An aura whose group is
        -- not known (yet) shows.
        -- The swap offers (Trinkets) go with the Trinket Bar.
        local bars = { Items = "show.items", Buffs = "show.buffs", Combat = "show.combat", ["Trinket Bar"] = "show.trinkets",
                       Trinkets = "show.trinkets", CDs = "show.cds" }
        local parents, plain = {}, {}

        -- What a combat bar's right-click menu turns off (tier-menu): the bar's Show setting and its
        -- name, by the group an icon is in. The swap offers go with the Trinket Bar.
        M.barOff = { Combat = { "show.combat", "combat bar" }, ["Trinket Bar"] = { "show.trinkets", "trinket bar" },
                     Trinkets = { "show.trinkets", "trinket bar" } }

        -- The group (bar) an aura is in: Items, Buffs, Combat or CDs; nil while not known. None for
        -- a Combat or Trinket Bar icon's grey placeholder, which goes with its icon (combat-bar): it
        -- has no menu and is not offered to turn off. `cached` only answers what was found already
        -- (outside an aura's run, where GetData does not answer).
        function M.bar(id, cached)
            if type(id) == "string" and id:find(" Placeholder$") then
                return nil
            end

            if not parents[id] and not cached then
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
            local key = owner and base .. "." .. list.slug(owner)

            return key and byKey[key] and key or base
        end

        -- Icons hidden until this character reaches a level (tier-menu's "Hide until level..."):
        -- setting hide.untilLevel, a list of "<aura id>@<level>".
        local UNTIL = "hide.untilLevel"

        local function entry(text)
            local id, level = tostring(text):match("^(.*)@(%d+)$")

            return id, tonumber(level)
        end

        -- The level aura `id` is hidden until, nil when it is not (or the level is reached).
        function M.untilLevel(id)
            for _, text in ipairs(settings.get(UNTIL)) do
                local other, level = entry(text)

                if other == id and level > settings.who().level then
                    return level
                end
            end
        end

        -- Hides aura `id` until `level` (nil: shows it again now), kept where the list comes from
        -- (this character while it is the default), as a right-click keeps a choice.
        function M.hideUntil(id, level)
            local kept, from = settings.get(UNTIL)
            local out = {}

            for _, text in ipairs(kept) do
                if entry(text) ~= id then
                    out[#out + 1] = text
                end
            end

            if level then
                out[#out + 1] = id .. "@" .. level
            end

            settings.set(UNTIL, out, from == "default" and "character" or from)
        end

        -- What the window lists: the icons hidden until a level, as kept.
        list.hiddenUntil = function()
            return settings.get(UNTIL)
        end

        -- An entry of this character's whose level is reached goes (it no longer keeps the icon off
        -- either way, see untilLevel). Looked at after every change, and so on a level-up, which the
        -- settings hear of with the new level.
        settings.watch("aura-settings", function()
            local mine = settings.stored(UNTIL, "character")

            if type(mine) ~= "table" then
                return
            end

            local left = {}

            for _, text in ipairs(mine) do
                local _, level = entry(text)

                if not level or level > settings.who().level then
                    left[#left + 1] = text
                end
            end

            if #left < #mine then
                if #left > 0 then
                    settings.set(UNTIL, left, "character")
                else
                    settings.clear(UNTIL, "character")
                end
            end
        end)

        -- The classes and races an aura's name can be for ("Rogue - Thistle Teas", "Undead - ...").
        local CLASSES = { DRUID = true, HUNTER = true, MAGE = true, PALADIN = true, PRIEST = true, ROGUE = true,
                          SHAMAN = true, WARLOCK = true, WARRIOR = true }
        local RACES = { Scourge = true, Troll = true, Orc = true, Tauren = true, Dwarf = true, Gnome = true,
                        NightElf = true, Human = true }

        -- Whether aura `id` is for this character by its name: a class's or race's aura for that
        -- class or race only, anything else (General, a profession) for anyone. The load
        -- conditions say the same, but were not enough on their own (seen in the client: a mage
        -- was shown a rogue's Thistle Teas and a warrior's Rage Potions).
        function M.mine(id)
            local owner = type(id) == "string" and id:match("^(.-) %- ")

            if not owner then
                return true
            end

            local who, race = settings.who(), list.raceToken and list.raceToken(owner)

            if CLASSES[owner:upper()] then
                return owner:upper() == who.class
            end

            if race and RACES[race] then
                return race == who.race
            end

            return true
        end

        -- An icon turned off on its own does not show either, nor one hidden until a level, nor
        -- another class's or race's.
        function M.shown(id)
            -- (asked first: it notes the aura's group, which the window's lists go by)
            local key = bars[M.bar(id)]

            if not M.mine(id) then
                return false
            end

            if key and settings.get(key) == false then
                return false
            end

            if M.untilLevel(id) then
                return false
            end

            -- An item reminder turned off (its Enabled, setting-list's `reminder`): its code need
            -- not ask (the mana gem's and Flint and Tinder's do not).
            local enabled = byAura[id] and byAura[id].enabled

            if enabled and settings.get(enabled.key) == false then
                return false
            end

            local off = M.offKey(id)

            for _, other in ipairs(off and settings.get(off) or {}) do
                if other == id then
                    return false
                end
            end

            return true
        end

        -- What a "Never show" offers in the window: the icons of bar `bar` (and `owner`; the bar's own
        -- list without one) turned off, then the rest seen so far, each part by name.
        list.offerIcons = function(bar, owner)
            local key = M.offKeys[bar] .. (owner and ("." .. list.slug(owner)) or "")
            local off, rest, gone = {}, {}, {}

            for _, id in ipairs(settings.get(key)) do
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

        -- The settings of aura `id` as its code reads them, each by the name it knows it by (`leaf` in
        -- setting-list): what aura_env.config held when they were Custom Options. A choice from a fixed
        -- list reads as its number in the list (the default's, should the name be unknown).
        -- Worked out once per aura until something changes (a setting, a profile, a default: the
        -- settings' `generation` moves on), as reminders ask on every bag update; the table is
        -- shared, so read it only.
        local configs, generation = {}, nil

        function M.config(id)
            if generation ~= settings.generation then
                configs, generation = {}, settings.generation
            end

            if configs[id] then
                return configs[id]
            end

            local out = {}

            for leaf, s in pairs(byAura[id] or {}) do
                local value = settings.get(s.key)

                if s.values then
                    -- The default under the profile in use, as settings works it out.
                    local who = settings.who()

                    who.profile = settings.profile()

                    local index, fallback = nil, s.default(who)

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

        -- The names this character has been told are not yet played with (see untested).
        function M.told()
            local told, me = settings.place("told"), settings.me()

            told[me] = type(told[me]) == "table" and told[me] or {}

            return told[me]
        end

        return M
    end,
}
