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

        -- An icon turned off on its own does not show either.
        function M.shown(id)
            local key = bars[M.bar(id)]

            if key and settings.get(key) == false then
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
