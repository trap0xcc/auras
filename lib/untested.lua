-- A notice, once per character, naming its class, race and professions that the pack has not yet
-- been played with in the client: their auras are in development, and may be wrong or missing. Each
-- name is told once; a profession learned later is told then.
return {
    name = "untested",
    dependencies = { "settings", "settings-window" },
    init = function(require)
        local settings = require("settings")
        local M = {}

        -- What has been played with in the client (2026-12-10). Add a name here once it has, and to
        -- "What has been played" in the README (a test holds the two the same).
        M.tested = {
            classes = { MAGE = true },
            races = { Scourge = true },
            professions = { Engineering = true, Mining = true, Fishing = true, ["First Aid"] = true, Cooking = true },
        }

        -- The game's race tokens that are not the race's name.
        local RACES = { Scourge = "Undead", NightElf = "Night Elf" }

        -- The names of `who`'s class, race and professions not yet played with, in that order.
        function M.names(who)
            local out = {}

            if who.class and not M.tested.classes[who.class] then
                out[#out + 1] = who.class:sub(1, 1) .. who.class:sub(2):lower()
            end

            if who.race and not M.tested.races[who.race] then
                out[#out + 1] = RACES[who.race] or who.race
            end

            local professions = {}

            for name in pairs(who.professions or {}) do
                if not M.tested.professions[name] then
                    professions[#professions + 1] = name
                end
            end

            table.sort(professions)

            for _, name in ipairs(professions) do
                out[#out + 1] = name
            end

            return out
        end

        -- Shows the notice for what this character has not been told yet.
        function M.check()
            local told, new = settings.told(), {}

            for _, name in ipairs(M.names(settings.who())) do
                if not told[name] then
                    told[name] = true
                    new[#new + 1] = name
                end
            end

            if #new > 0 then
                require("settings-window").confirm("TrapAuras has not been played with as " .. table.concat(new, ", ")
                    .. " yet. Those auras are in development: some may be wrong or missing.", "OK", function() end, true)
            end
        end

        -- After the login has settled (the professions come a moment later), and from then on
        -- whenever the settings hear the character changed (a profession learned).
        function M.install()
            C_Timer.After(5, function()
                M.check()
                settings.watch("untested", M.check)
            end)
        end

        return M
    end,
}
