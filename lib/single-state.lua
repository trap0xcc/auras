-- Reminder auras keep exactly one state, under the key "". These two calls change it only when
-- something is different, and say whether they did (what a trigger state updater returns).
return {
    name = "single-state",
    dependencies = {},
    init = function(require)
        local M = {}

        -- Show the state with these fields. Returns true when anything changed. A field cannot be
        -- left out to clear it (an absent key means "leave as is"): give false instead.
        function M.show(allstates, fields)
            local state = allstates[""]
            local same = state and state.show

            for key, value in pairs(fields) do
                same = same and state[key] == value
            end

            if same then
                return false
            end

            state = state or {}
            allstates[""] = state

            for key, value in pairs(fields) do
                state[key] = value
            end

            state.show, state.changed = true, true

            return true
        end

        -- Hide the state. Returns true when it was showing.
        function M.hide(allstates)
            local state = allstates[""]

            if state and state.show then
                state.show, state.changed = false, true

                return true
            end

            return false
        end

        return M
    end,
}
