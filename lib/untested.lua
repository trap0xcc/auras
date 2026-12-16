-- A notice, once per character, naming its class, race and professions that the pack has not yet
-- been played with in the client: their auras are in development, and may be wrong or missing. Each
-- name is told once, when OK is clicked (seen in the client: a /reload before that, and it never
-- came again); a profession learned later is told then.
return {
    name = "untested",
    dependencies = { "aura-settings", "settings", "settings-window" },
    init = function(require)
        local settings = require("settings")
        local M = {}

        -- What has been played with in the client (2026-12-10). Add a name here once it has, and to
        -- "Supported classes, races and professions" in the README (a test holds the two the same).
        M.tested = {
            classes = { MAGE = true },
            races = { Scourge = true },
            professions = { Engineering = true, Mining = true, Fishing = true, ["First Aid"] = true, Cooking = true },
        }

        -- The names of `who`'s class, race and professions not yet played with, in that order.
        function M.names(who)
            local out = {}

            if who.class and not M.tested.classes[who.class] then
                out[#out + 1] = who.class:sub(1, 1) .. who.class:sub(2):lower()
            end

            if who.race and not M.tested.races[who.race] then
                out[#out + 1] = settings.list.raceName(who.race)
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

        -- The names this character has not been told, so the notice is due.
        local function due()
            local told, new = require("aura-settings").told(), {}

            for _, name in ipairs(M.names(settings.who())) do
                if not told[name] then
                    new[#new + 1] = name
                end
            end

            return new
        end

        -- Whether the notice is up or about to be, until OK is clicked.
        function M.pending()
            return #due() > 0
        end

        -- `fn`, once OK has been clicked (the first-run tour waits so as not to open beside it).
        local after = {}

        function M.whenTold(fn)
            after[#after + 1] = fn
        end

        -- The names last shown, so a later look shows the notice again only when they changed.
        local shown

        -- Shows the notice for what this character has not been told yet (`again`: even when it is
        -- what was shown last). OK tells them.
        function M.check(again)
            local told, new = require("aura-settings").told(), due()
            local list = table.concat(new, ", ")

            if #new == 0 or (list == shown and not again) then
                return
            end

            shown = list
            require("settings-window").confirm("TrapAuras has not been played with as " .. list
                .. " yet. Those auras are in development: some may be wrong or missing.", "OK", function()
                    for _, name in ipairs(new) do
                        told[name] = true
                    end

                    local waiting = after

                    after = {}

                    for _, fn in ipairs(waiting) do
                        fn()
                    end
                end, true)
        end

        -- On the frame after the library starts, and again whenever the settings hear the
        -- character changed (the professions come a moment after the login, or one is learned):
        -- no waiting on a timer (seen in the client: five seconds felt like forever).
        function M.install()
            C_Timer.After(0, function()
                M.check(true)
            end)
            settings.watch("untested", M.check)
        end

        return M
    end,
}
