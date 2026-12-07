-- luacheck: read globals ForeverAuras
-- A setting that two auras need lives on one of them (the reminder), and the other reads it here by that
-- aura's name: pick it once in that aura's Custom Options tab. An aura's own `aura_env.config` only
-- holds its own options, so another's is read through ForeverAuras.GetData, which copies the whole aura. That is slow,
-- so the answer is kept for a couple of seconds (and a new answer is picked up on the next
-- event after that, for instance when the options screen closes).
--
-- The cache is shared by all auras on purpose: it only mirrors the group's saved settings.
return {
    name = "group-config",
    dependencies = {},
    init = function()
        local M = {}

        M.group = "Trap"
        M.keep = 2

        local cache, stamp = {}, {}

        -- Option groups (collapsible sections of an aura's Custom Options) keep their values in a table of
        -- their own, `config.imbue.hand`, or `config.imbue.stock.rate` in a group inside a group; this moves
        -- them all up to the top, so a section is only a way to lay the options out.
        function M.flatten(config)
            local flat = {}

            local function lift(from)
                for key, value in pairs(from or {}) do
                    if type(value) == "table" then
                        lift(value)
                    else
                        flat[key] = value
                    end
                end
            end

            lift(config)

            return flat
        end

        -- The config table of the Trap group, or (usually) of another aura by name (an empty table if
        -- it cannot be read).
        function M.read(name)
            name = name or M.group

            local now = GetTime()

            if cache[name] and stamp[name] and now - stamp[name] < M.keep then
                return cache[name]
            end

            local data = ForeverAuras and ForeverAuras.GetData(name)

            cache[name] = data and data.config and M.flatten(data.config) or cache[name] or {}
            stamp[name] = now

            return cache[name]
        end

        return M
    end,
}
