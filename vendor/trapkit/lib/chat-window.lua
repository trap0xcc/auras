-- The project's chat tab (see chat): made with `make`, saying which message groups it shows; the
-- client's chat settings keep it from then on. Each chat function is checked first: one a client
-- lacks is named in chat rather than raising an error.
return {
    name = "chat-window",
    dependencies = { "brand", "chat" },
    init = function(require)
        local BRAND, chat = require("brand"), require("chat")
        local M = {}

        -- The tab brought to the front of its dock, where what happens next is said.
        function M.show()
            local tab = chat.tab()

            if tab and FCF_SelectDockFrame then
                FCF_SelectDockFrame(tab)
            end
        end

        local function missing()
            for _, name in ipairs({ "FCF_OpenNewWindow", "ChatFrame_RemoveAllMessageGroups", "ChatFrame_AddMessageGroup",
                                    "GetChatWindowInfo" }) do
                if not _G[name] then
                    return name
                end
            end
        end

        -- Takes `channel` off `tab`: the window's own RemoveChannel, and RemoveChatWindowChannel for
        -- the saved settings, whichever the client has.
        local function removeChannel(tab, channel)
            if tab.RemoveChannel then
                tab:RemoveChannel(channel)
            end

            if RemoveChatWindowChannel then
                RemoveChatWindowChannel(tab:GetID(), channel)
            end
        end

        -- Makes the tab, or sets an existing one again: exactly the message `groups` ("SYSTEM",
        -- "WHISPER"...), none of the `channels` (by name), and `note` said in it once made. Returns
        -- the tab, or nil (and says why) when it could not be made.
        function M.make(groups, channels, note)
            local gone = missing()

            if gone then
                chat.say("this client has no " .. gone .. ", so the chat tab cannot be made.")
                return
            end

            local tab = chat.tab() or FCF_OpenNewWindow(BRAND.title)

            if not tab then
                chat.say("no free chat window for the tab: close one and try again.")
                return
            end

            ChatFrame_RemoveAllMessageGroups(tab)

            for _, group in ipairs(groups) do
                ChatFrame_AddMessageGroup(tab, group)
            end

            for _, channel in ipairs(channels or {}) do
                removeChannel(tab, channel)
            end

            if note then
                chat.say(note)
            end

            return tab
        end

        -- At login: a tab made by an earlier version gets the `groups` added since, those it shows
        -- already (the window's messageTypeList) left alone, so none is added twice.
        function M.update(groups)
            local tab = chat.tab()

            if not (tab and tab.messageTypeList and ChatFrame_AddMessageGroup) then
                return
            end

            local has = {}

            for _, group in ipairs(tab.messageTypeList) do
                has[group] = true
            end

            for _, group in ipairs(groups) do
                if not has[group] then
                    ChatFrame_AddMessageGroup(tab, group)
                end
            end
        end

        return M
    end,
}
