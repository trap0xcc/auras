-- Game events by name, one handler each, on one frame: events.on("PLAYER_LOGIN", fn). A second
-- handler for the same event is an error rather than a silent replacement: two parts of a project
-- that both want an event say so in one place.
return {
    name = "events",
    dependencies = {},
    init = function()
        local M = {}
        local frame = CreateFrame("Frame")
        local handlers = {}

        function M.on(event, fn)
            assert(not handlers[event], "two handlers for " .. event)
            handlers[event] = fn
            frame:RegisterEvent(event)
        end

        -- Every event let go, for good: a project that finds it should not run (TrapPort on a
        -- character that is not a mage) stops here.
        function M.stop()
            frame:UnregisterAllEvents()
        end

        frame:SetScript("OnEvent", function(_, event, ...)
            handlers[event](...)
        end)

        return M
    end,
}
