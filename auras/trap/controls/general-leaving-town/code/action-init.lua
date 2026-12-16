-- Leaving town: one chat line with what is below the out-of-town minimum when you left, a last
-- chance before the road. The reminders list how far each is from its numbers in TrapAurasShort (see
-- stock.update); `out` is how many more reach the out-of-town minimum. This keeps what they said
-- while you were still in town, taken just after their own update (on the next frame).
local stock, settings = require("stock"), require("settings")
local short, inTown = {}, stock.inTown()

local function take()
    if not stock.inTown() then
        return
    end

    short = {}

    for _, entry in pairs(TrapAurasShort or {}) do
        if entry.id and (entry.out or 0) > 0 then
            short[#short + 1] = entry
        end
    end
end

local function changed()
    local now = stock.inTown()

    if inTown and not now and #short > 0 and settings.get("leaving.summary") then
        local names = {}

        for i, entry in ipairs(short) do
            names[i] = (C_Item.GetItemNameByID(entry.id) or ("item " .. entry.id)) .. " (" .. entry.out .. ")"
        end

        table.sort(names)
        print("|cff69ccf0TrapAuras|r: leaving town below the out-of-town minimum: " .. table.concat(names, ", "))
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
