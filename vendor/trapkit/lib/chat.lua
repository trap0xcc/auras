-- The project's own chat lines: in its chat tab, a chat window named for the project (brand.title),
-- while it exists, else in the main chat window. Making the tab is chat-window's, which a project
-- that only writes (TrapAuras) does not carry.
return {
    name = "chat",
    dependencies = { "brand" },
    init = function(require)
        local BRAND = require("brand")
        local M = {}

        -- The tab (found by its name, so it lasts across sessions), or nil. Where NUM_CHAT_WINDOWS
        -- cannot be read (it has not been seen missing; TrapAuras guarded it), the client's 10.
        function M.tab()
            local info = type(GetChatWindowInfo) == "function"

            for i = 1, info and (tonumber(NUM_CHAT_WINDOWS) or 10) or 0 do
                local name, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(i)

                if name == BRAND.title and (shown or docked) then
                    return _G["ChatFrame" .. i]
                end
            end
        end

        -- A line in the tab when there is one, else in the main chat window.
        function M.write(text, r, g, b)
            local tab = M.tab()

            if tab then
                tab:AddMessage(text, r, g, b)
            else
                print(text)
            end
        end

        -- One line with the project's coloured name before it.
        function M.say(text)
            M.write(BRAND.color .. BRAND.title .. ":|r " .. text)
        end

        return M
    end,
}
