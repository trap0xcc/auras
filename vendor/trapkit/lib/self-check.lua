-- For a bug report: /click <brand.global>SelfCheck prints the project's version, the game's version
-- and build (and what the project's `about()` adds: TrapAuras' ForeverAuras version), and each
-- optional game function the project calls that this client lacks. The project guards every one of
-- them, so a missing one is a feature that stays quiet, not an error; this says which.
--
-- The project sets, once: `apis` (every optional game function it calls, by its path from _G:
-- "C_Item.GetItemInfo"), and optionally `about` (a function returning more of the first line).
return {
    name = "self-check",
    dependencies = { "brand", "chat", "log" },
    init = function(require)
        local BRAND, chat = require("brand"), require("chat")
        local M = { apis = {} }

        -- The APIs of M.apis this client lacks, in order.
        function M.missing()
            local out = {}

            for _, path in ipairs(M.apis) do
                local value = _G

                for part in path:gmatch("[^.]+") do
                    value = type(value) == "table" and value[part] or nil
                end

                if value == nil then
                    out[#out + 1] = path
                end
            end

            return out
        end

        -- The report, one line each.
        function M.report()
            local version, build = GetBuildInfo()
            local missing = M.missing()

            return {
                BRAND.title .. " " .. tostring(BRAND.version or "?") .. ", game " .. tostring(version) .. " ("
                    .. tostring(build) .. ")" .. (M.about and M.about() or ""),
                #missing == 0 and ("Every game function " .. BRAND.title .. " uses is here.")
                    or ("Missing: " .. table.concat(missing, ", ")),
            }
        end

        -- The button /click <global>SelfCheck presses (not a secure one: it only prints).
        function M.install()
            local name = BRAND.global .. "SelfCheck"
            local button = _G[name] or CreateFrame("Button", name, UIParent)

            button:SetScript("OnClick", function()
                --@debug@
                require("log").print("self-check", "click")
                --@end-debug@
                for _, line in ipairs(M.report()) do
                    chat.say(line)
                end
            end)
        end

        return M
    end,
}
