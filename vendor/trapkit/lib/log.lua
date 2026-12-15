-- Debug lines: "[Title tag] ..." in grey, in the project's chat tab (see chat). Every call to it
-- sits in a --@debug@ block, which a release build removes, so only debug builds say anything.
--
-- A project sets, once:
--   on      false to say nothing (TrapPort's debug lines show only with DEBUG=1 or after a probe)
--   hint    true to keep the main chat window clear: without the tab, one line says how to make
--           it, and the lines go only to the sink (TrapAuras)
--   sink    the name of a global table (a saved variable) that keeps the last `limit` lines with
--           the time, for reading outside the game (TrapAuras' make logs)
return {
    name = "log",
    dependencies = { "brand", "chat" },
    -- Only debug builds need it (TrapAuras' library leaves it out of a release build).
    debugOnly = true,
    init = function(require)
        local BRAND, chat = require("brand"), require("chat")
        local M = { on = true, hint = false, limit = 500 }

        -- pcall is blocked in the aura sandbox, so restricted ("secret") values are detected up
        -- front instead of caught. issecretvalue is used only where the client provides it.
        local function text(value)
            if type(issecretvalue) == "function" and issecretvalue(value) then
                return "<restricted>"
            end

            return tostring(value)
        end

        local hinted = false

        function M.print(tag, ...)
            if not M.on then
                return
            end

            local parts = {}

            for i = 1, select("#", ...) do
                parts[i] = text((select(i, ...)))
            end

            local message = table.concat(parts, " ")
            local line = "|cff888888[" .. BRAND.title .. " " .. tostring(tag) .. "]|r " .. message

            if chat.tab() or not M.hint then
                chat.write(line)
            elseif not hinted then
                hinted = true
                chat.say("debug lines go to a chat window named " .. BRAND.title .. " (right-click a chat tab, "
                    .. "New Window); until there is one, they are only kept.")
            end

            local sink = M.sink and _G[M.sink]

            if type(sink) == "table" then
                sink[#sink + 1] = (type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or "?") .. " ["
                    .. tostring(tag) .. "] " .. message

                if #sink > M.limit then
                    table.remove(sink, 1)
                end
            end
        end

        return M
    end,
}
