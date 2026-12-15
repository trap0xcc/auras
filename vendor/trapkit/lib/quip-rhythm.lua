return {
    name = "quip-rhythm",
    dependencies = {},
    init = function()
        local M = {}

        -- Decide whether the NEXT click speaks, and which of `count` lines it says. About one
        -- click in `gap` (the "Quip every N uses" setting, 3 when not given) speaks: the gap between
        -- lines varies from gap-1 to gap+1 clicks, so lines never come back to back, and the first
        -- line comes within the first `gap` clicks. A gap of 0 never speaks, and a gap of 1 speaks on
        -- every click. The lines themselves are the aura's quips setting (`lines`, `line`); this
        -- module holds none.
        --
        -- Lines are dealt like a shuffled deck: every line is said once before any comes round
        -- again, and the first line of a new deck is never the one just said. So there are no
        -- repeats for a good while, which is how people expect "random" to look.
        --
        -- state is a table the caller keeps (an aura in its own aura_env); this module keeps nothing.
        --   state.say    true if the next click should speak
        --   state.index  which line (1..count) when it should
        -- random is a function like math.random; tests pass their own.
        local function draw(state, count, random)
            local deck = state.deck

            if not deck or #deck == 0 or state.deckSize ~= count then
                deck = {}

                for i = 1, count do
                    deck[i] = i
                end

                state.deck, state.deckSize = deck, count
            end

            local pick = random(#deck)

            if #deck > 1 and deck[pick] == state.last then
                pick = pick % #deck + 1
            end

            local index = table.remove(deck, pick)

            state.last = index

            return index
        end

        -- The quips of an aura's quips setting (its default is the pack's own list), one per line: blank
        -- lines go, each line is trimmed and cut to 110 characters, since a quip can go into a macro.
        function M.lines(text)
            local out = {}

            if type(text) == "string" then
                for line in text:gmatch("[^\r\n]+") do
                    line = line:match("^%s*(.-)%s*$")

                    if line ~= "" then
                        out[#out + 1] = line:sub(1, 110)
                    end
                end
            end

            return out
        end

        -- Line `index` of the setting's text. With `name`, every %s in it becomes that name.
        function M.line(text, index, name)
            local line = M.lines(text)[index]

            if line and name then
                line = line:gsub("%%s", function() return name end)
            end

            return line
        end

        -- A line may be tied to a scroll: `[Updog] %s? What's %s?` is for a scroll whose name contains
        -- Updog (any case), and for nothing else. Only an aura that passes a name uses this.
        local function tie(line)
            return line:match("^%[([^%]]+)%]%s*(.+)$")
        end

        -- The first line tied to a scroll called `name`: its index, and its text with the prefix gone
        -- and every %s replaced by the name. Nil when there is none.
        function M.tied(text, name)
            if type(name) ~= "string" then
                return nil
            end

            for index, line in ipairs(M.lines(text)) do
                local scroll, rest = tie(line)

                if scroll and name:lower():find(scroll:lower(), 1, true) then
                    return index, (rest:gsub("%%s", function() return name end))
                end
            end
        end

        -- Prepare the next click: whether it speaks and which line of the setting's `text`. No lines,
        -- or a gap of 0, never speaks. With `ties`, tied lines are never dealt (the aura says them
        -- itself, see tied); without it every line is just a line.
        function M.roll(state, text, random, gap, ties)
            local pool = {}

            for index, line in ipairs(M.lines(text)) do
                if not (ties and tie(line)) then
                    pool[#pool + 1] = index
                end
            end

            local count = #pool

            random = random or math.random
            gap = gap or 3

            if gap <= 0 or count == 0 then
                state.say, state.index = false, nil

                return
            end

            -- Clicks left until the next line, counting the one being prepared.
            state.wait = (state.wait or random(1, gap)) - 1

            if state.wait <= 0 then
                state.say, state.index = true, pool[draw(state, count, random)]
                -- A gap of 1 is every click, with no variation.
                state.wait = gap == 1 and 1 or random(math.max(1, gap - 1), gap + 1)
            else
                state.say, state.index = false, nil
            end
        end

        -- Says `line` (nothing when it is nil) in `channel`, unless the game would refuse chat sent
        -- by code: in a fight, or in a chat lockdown. Returns false then.
        function M.say(line, channel)
            local locked = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
            local send = SendChatMessage or (C_ChatInfo and C_ChatInfo.SendChatMessage)

            if InCombatLockdown() or locked then
                return false
            end

            if line and send then
                send(line, channel)
            end

            return true
        end

        return M
    end,
}
