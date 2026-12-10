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

        -- The chat window named "TrapAuras" (right-click a chat tab, New Window, and name it), where
        -- the lines go so that General stays clear; nil without one.
        local function window()
            local info = type(GetChatWindowInfo) == "function" and GetChatWindowInfo

            for i = 1, info and (tonumber(NUM_CHAT_WINDOWS) or 10) or 0 do
                if info(i) == "TrapAuras" then
                    return _G["ChatFrame" .. i]
                end
            end
        end

        local hinted = false

        -- Write "[TrapAuras tag] ..." to the TrapAuras chat window and keep a copy for make logs.
        -- Without that window, one line in chat says how to make it, and the lines are only kept. Only debug builds
        -- contain this module: calls to it sit in --@debug@ blocks that a release build removes.
        function M.print(tag, ...)
            local parts = {}

            for i = 1, select("#", ...) do
                parts[i] = text((select(i, ...)))
            end

            local message = table.concat(parts, " ")

            local frame = window()

            if frame then
                frame:AddMessage("|cff9fdf9f[TrapAuras " .. tostring(tag) .. "]|r " .. message)
            elseif not hinted then
                hinted = true
                print("|cff9fdf9fTrapAuras:|r debug lines go to a chat window named TrapAuras (right-click a chat tab,"
                    .. " New Window); until there is one, only make logs shows them.")
            end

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
