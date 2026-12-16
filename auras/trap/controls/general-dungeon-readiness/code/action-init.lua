-- At the dungeon door: on entering a dungeon or raid, one chat line with what the reminders
-- ask for at their out-of-town minimum (`least` in TrapAurasShort, see stock.update; not the
-- town stock, which you are no longer in) and whether the Hearthstone is still cooling down, or that
-- all is ready. A moment after the loading screen, so the reminders have counted.
local settings, player = require("settings"), require("player-state")
local HEARTHSTONE = 6948

local function check()
    local inside, kind = IsInInstance()

    if not inside or (kind ~= "party" and kind ~= "raid") or not settings.get("readiness.summary") then
        return
    end

    local short = {}

    for _, entry in pairs(TrapAurasShort or {}) do
        if entry.id and (entry.least or 0) > 0 then
            short[#short + 1] = (C_Item.GetItemNameByID(entry.id) or ("item " .. entry.id)) .. " (" .. entry.least .. ")"
        end
    end

    table.sort(short)

    if (C_Item.GetItemCount(HEARTHSTONE) or 0) > 0 and not player.itemReady(HEARTHSTONE) then
        short[#short + 1] = "Hearthstone on cooldown"
    end

    print("|cff69ccf0TrapAuras|r: " .. (#short > 0 and ("short of " .. table.concat(short, ", ")) or "ready, nothing below its out-of-town minimum"))
end

local watcher = TrapAurasReadinessWatcher or CreateFrame("Frame", "TrapAurasReadinessWatcher")

watcher:UnregisterAllEvents()
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function()
    C_Timer.After(2, check)
end)
