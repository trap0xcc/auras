-- Leaving town: one chat line with what the reminders were still asking for when you left, a last
-- chance before the road. The reminders list what they are short of in TrapAurasShort (see
-- stock.update); `least` is what would quiet a reminder. Once you are out of town they count
-- against the lower out-of-town line, so this keeps what they said while you were still in town,
-- taken just after their own update (on the next frame).
local stock, settings = require("stock"), require("settings")
local short, inTown = {}, stock.inTown()

local function take()
    if not stock.inTown() then
        return
    end

    short = {}

    for _, entry in pairs(TrapAurasShort or {}) do
        if entry.id and (entry.least or 0) > 0 then
            short[#short + 1] = entry
        end
    end
end

local function changed()
    local now = stock.inTown()

    if inTown and not now and #short > 0 and settings.get("leaving.summary") then
        local names = {}

        for i, entry in ipairs(short) do
            names[i] = (C_Item.GetItemNameByID(entry.id) or ("item " .. entry.id)) .. " (" .. entry.least .. ")"
        end

        table.sort(names)
        print("|cff69ccf0TrapAuras|r: leaving town short of " .. table.concat(names, ", "))
    end

    inTown = now

    if now then
        C_Timer.After(0, take)
    end
end

local watcher = TrapAurasLeavingWatcher or CreateFrame("Frame", "TrapAurasLeavingWatcher")

watcher:UnregisterAllEvents()

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", changed)
changed()
