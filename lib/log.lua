return {
    name = "log",
    dependencies = {},
    -- Only debug builds carry it: every call to it is in a --@debug@ block.
    debugOnly = true,
    init = function()
        local M = { limit = 500 }

        -- pcall is blocked in the aura sandbox, so restricted ("secret")
        -- values are detected up front instead of caught. issecretvalue is
        -- used only where the client provides it.
        local function text(value)
            if type(issecretvalue) == "function" and issecretvalue(value) then
                return "<restricted>"
            end

            return tostring(value)
        end

        -- Print "[TrapAuras tag] ..." to chat and keep a copy for make logs. Only debug builds
        -- contain this module: calls to it sit in --@debug@ blocks that a release build removes.
        function M.print(tag, ...)
            local parts = {}

            for i = 1, select("#", ...) do
                parts[i] = text((select(i, ...)))
            end

            local message = table.concat(parts, " ")

            print("|cff9fdf9f[TrapAuras " .. tostring(tag) .. "]|r " .. message)

            -- TrapAurasLog is a saved variable that AuraSync creates; without it nothing is stored.
            local sink = TrapAurasLog

            if type(sink) == "table" then
                local stamp = type(date) == "function"
                    and date("%Y-%m-%d %H:%M:%S") or "?"

                sink[#sink + 1] = stamp .. " [" .. tostring(tag) .. "] " .. message

                if #sink > M.limit then
                    table.remove(sink, 1)
                end
            end
        end

        return M
    end,
}
