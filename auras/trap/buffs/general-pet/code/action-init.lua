-- Closures below run later, when aura_env is some other aura's; keep this aura's own.
local env = aura_env

local DEFAULT_ICON = "Interface\\Icons\\Ability_Hunter_BeastCall"

-- The icon of a pet you own, found by the name you gave it or its species name (any case); nil when
-- you do not own it, or while the game has not loaded the pet journal yet (PET_JOURNAL_LIST_UPDATE
-- refreshes this then).
local function journalIcon(name)
    local journal = C_PetJournal

    if not (journal and journal.GetNumPets and journal.GetPetInfoByIndex) then
        return nil
    end

    local wanted = name:lower()

    for index = 1, journal.GetNumPets() do
        -- petID, speciesID, owned, customName, level, favorite, revoked, speciesName, icon
        local _, _, owned, custom, _, _, _, species, icon = journal.GetPetInfoByIndex(index)

        if owned and ((custom and custom:lower() == wanted) or (species and species:lower() == wanted)) then
            return icon
        end
    end

    return nil
end

-- What a click does and which icon to show: out of town the best familiar scroll you carry (Cat, then
-- Frog, then Rat), else the default pet from the settings if you own it (with its own icon), else a random pet.
local function pick()
    local scrolls = require("scroll-tiers")
    -- In town (resting) a familiar scroll is not spent: only a pet with no bonus is summoned there.
    -- Nor with "Use familiar scrolls" off (the Farming profile: the Cat's cast is long).
    local tier, id

    if not require("player-state").inTown() and require("settings").get("pet.familiar") ~= false then
        tier, id = scrolls.bestInBags(scrolls.familiar, UnitLevel("player"))
    end

    if tier then
        -- The third value is the scroll, for the tooltip (a pet from the journal has no item).
        return "/use item:" .. id, C_Spell.GetSpellTexture(tier.spell) or DEFAULT_ICON, id
    end

    local settings = require("settings")
    local pet = settings.get("pet.name")

    -- A pet from the journal gives no bonus: with that turned off there is nothing to summon.
    if settings.get("pet.plain") == false then
        return nil, DEFAULT_ICON
    end

    local icon = pet and pet ~= "" and journalIcon(pet)

    if icon then
        return "/summonpet " .. pet, icon
    end

    return "/randompet", DEFAULT_ICON
end

-- The same, with the macro getting you off your mount first: a pet cannot be summoned from the saddle.
local function choose()
    local macro, icon, item = pick()

    return macro and ("/dismount\n" .. macro), icon, item
end

local function refresh()
    local macro, icon, item = choose()

    env.petItem = item

    if env.region then
        env.region:SetIconSource(0)
        env.region:SetIcon(icon)
    end

    -- A secure button cannot change in combat; the next event after combat sets it.
    if env.petButton and not InCombatLockdown() then
        env.petButton:SetAttribute("macrotext", macro)
    end
end

if not InCombatLockdown() and env.region then
    env.petButton = require("secure-button").attach(
        env.region, env.petButton, {
            macro = (choose()),
            hideInCombat = true,
            -- Hovering shows the familiar scroll a click would use (and with it what it costs).
            tooltipItem = function() return env.petItem end,
        }
    )
end

if env.petWatcher then
    env.petWatcher:UnregisterAllEvents()
end

local watcher = env.petWatcher or CreateFrame("Frame")

env.petWatcher = watcher

for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PET_JOURNAL_LIST_UPDATE", "PLAYER_UPDATE_RESTING" }) do
    watcher:RegisterEvent(event)
end

watcher:SetScript("OnEvent", refresh)
require("settings").watch(env.id, refresh)
refresh()
