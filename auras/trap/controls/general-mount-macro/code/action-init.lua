-- A mount macro for your bars and keybinds: a press mounts you on a random mount you can use where
-- you are, and a press while mounted gets you off. A new mount is drawn each time you get off,
-- dealt like a shuffled deck (as the quips are): every mount comes up once before any comes round
-- again, and never the same one twice in a row.
-- On WoW Forever every mount runs at the speed your riding gives (no mount spell carries a speed in
-- the game data, build 1.60.1, and seen in the client 2026-12-06), so any usable mount will do.
--
-- The setting mount.only names one to use whenever it can be used instead of drawing, and
-- mount.skip the mounts never drawn (see setting-list).
--
-- The macro clicks a hidden button that casts the mount's spell, set out of combat (see
-- bar-macro for how the macro is made). NOT YET SEEN IN THE CLIENT.
local env = aura_env
local button = _G.TrapAurasMount or CreateFrame("Button", "TrapAurasMount", UIParent, "SecureActionButtonTemplate")

if not button.trapReady then
    button.trapReady = true
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "spell")
end

button:SetScript("PostClick", function(self, mouse, down)
    --@debug@
    require("log").print("mount-macro", "click", tostring(mouse), down and "down" or "up", tostring(self.trapSpell))
    --@end-debug@
end)

-- The mounts you have collected and can use here, but those left out: their names. The one the
-- settings name alone, when it is among them.
local function usable()
    local settings = require("settings")
    local wanted, skip, list = settings.get("mount.only"), {}, {}

    for _, name in ipairs(settings.get("mount.skip")) do
        skip[name] = true
    end

    wanted = type(wanted) == "string" and wanted:match("^%s*(.-)%s*$"):lower() or ""

    for _, id in ipairs(C_MountJournal and C_MountJournal.GetMountIDs() or {}) do
        local name, spell, _, _, isUsable, _, _, _, _, _, collected = C_MountJournal.GetMountInfoByID(id)

        if collected and isUsable and spell then
            if wanted ~= "" and name and name:lower() == wanted then
                return { name }
            end

            if not skip[name] then
                list[#list + 1] = name
            end
        end
    end

    return list
end

local function draw(_, event)
    if InCombatLockdown() or (IsMounted and IsMounted()) then
        return
    end

    local list = usable()

    -- Nowhere to ride here (indoors, a cave): keep the mount there is. Seen in the client
    -- 2026-12-06: a draw indoors left nothing set, and every press did nothing until the next zone.
    if #list == 0 then
        return
    end

    local here, deck = {}, button.trapDeck or {}

    for _, name in ipairs(list) do
        here[name] = true
    end

    -- Only what can be used here stays in the deck; an empty deck is dealt again from everything,
    -- with the mount just ridden left out when there is another.
    for i = #deck, 1, -1 do
        if not here[deck[i]] then
            table.remove(deck, i)
        end
    end

    if #deck == 0 then
        for _, name in ipairs(list) do
            if name ~= button.trapSpell or #list == 1 then
                deck[#deck + 1] = name
            end
        end
    end

    button.trapDeck = deck

    local spell = #deck > 0 and table.remove(deck, math.random(#deck)) or nil

    if button.trapSpell ~= spell then
        button.trapSpell = spell
        button:SetAttribute("spell", spell)

        --@debug@
        require("log").print("mount-macro", "set", tostring(spell), #list .. " to draw from")
        --@end-debug@
    end

    require("bar-macro").show("TrapAurasMount", spell, event == "UPDATE_MACROS", true)
end

-- On a press, before the mount is cast: if none is set, or the one set cannot be used here, draw
-- one now (a button may change out of combat, and this runs before its action).
button:SetScript("PreClick", function(self)
    --@debug@
    require("log").print("mount-macro", "press", tostring(self.trapSpell))
    --@end-debug@

    if InCombatLockdown() or (IsMounted and IsMounted()) then
        return
    end

    for _, name in ipairs(usable()) do
        if name == self.trapSpell then
            return
        end
    end

    draw()
end)

require("bar-macro").offer("Mount-Trap", "#showtooltip\n/dismount [mounted]\n/click [nomounted] TrapAurasMount")

local watcher = _G.TrapAurasMountWatcher or CreateFrame("Frame", "TrapAurasMountWatcher")

watcher:UnregisterAllEvents()

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_REGEN_ENABLED",
    "ZONE_CHANGED_NEW_AREA", "NEW_MOUNT_ADDED", "UPDATE_MACROS" }) do
    if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
        watcher:RegisterEvent(event)
    end
end

watcher:SetScript("OnEvent", draw)
require("settings").watch(env.id, function()
    draw()
end)

draw()
