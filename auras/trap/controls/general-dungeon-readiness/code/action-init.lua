-- At the dungeon door: on entering a dungeon or raid, one chat line with what the reminders are short
-- of a full stock (TrapAurasShort, see stock.update) and whether the Hearthstone is still cooling
-- down, or that all is ready. Inside, a reminder only warns when nearly out, so this is the last
-- word on a full stock. A moment after the loading screen, so the reminders have counted.
local settings, player = require("settings"), require("player-state")
local HEARTHSTONE = 6948

local function check()
    local inside, kind = IsInInstance()

    if not inside or (kind ~= "party" and kind ~= "raid") or not settings.get("readiness.summary") then
        return
    end

    local short = {}

    for _, entry in pairs(TrapAurasShort or {}) do
        if entry.id and (entry.need or 0) > 0 then
            short[#short + 1] = (C_Item.GetItemNameByID(entry.id) or ("item " .. entry.id)) .. " (" .. entry.need .. ")"
        end
    end

    table.sort(short)

    if (C_Item.GetItemCount(HEARTHSTONE) or 0) > 0 and not player.itemReady(HEARTHSTONE) then
        short[#short + 1] = "Hearthstone on cooldown"
    end

    print("|cff69ccf0TrapAuras|r: " .. (#short > 0 and ("short of " .. table.concat(short, ", ")) or "ready, fully stocked"))
end

local watcher = TrapAurasReadinessWatcher or CreateFrame("Frame", "TrapAurasReadinessWatcher")

watcher:UnregisterAllEvents()
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function()
    C_Timer.After(2, check)
end)
