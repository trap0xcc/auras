-- Bar macros for a mage's spells, so the bars never need a new rank dragged onto them: a /cast
-- with no rank casts the best rank you know. Made by the line in the README (see bar-macro).
--
--   * Instant spells you press to react (Counterspell, Frost Nova, Cone of Cold, Ice
--     Barrier, Ice Block, Blink, Cold Snap) start with /stopcasting, so a cast in progress gives way to them instead
--     of the instant waiting behind it. A press while the instant is on cooldown still stops the
--     cast.
--   * Ice Block and Counterspell take you off your mount first, so they work in the saddle.
--   * Polymorph and Counterspell go to the enemy under the mouse, else to your target.
--   * Ice Block is a toggle: pressed while in the block, it ends it (the cast that follows then
--     fails quietly, as Ice Block is on cooldown).
--   * Frost Nova is always rank 1 (the snare is the same; it costs less mana).
--   * Arcane Intellect goes to the friend under the mouse, else your friendly target, else you (one
--     with no mana gets nothing, and the press says so), at
--     the best rank they can take (a rank goes on no one more than 10 levels below it, and the game
--     does not lower it by itself): see below.
--   * Frost Armor becomes Ice Armor once you know it: the macro clicks a button that casts the one
--     this character knows, so its text is the same for every character (macros are account-wide,
--     and a text that followed the character was rewritten whenever another logged in).
--
-- NOT YET SEEN IN THE CLIENT; written from how Classic macros behave.
local spells = require("mage-spells")
local stop = "/stopcasting\n"
local list = {
    { "Frostbolt-Trap", "/cast Frostbolt" },
    { "Fireball-Trap", "/cast Fireball" },
    { "Scorch-Trap", "/cast Scorch" },
    { "ArcMissiles-Trap", "/cast Arcane Missiles" },
    { "Frostfire-Trap", "/cast Frostfire Bolt" },
    { "Flamestrike-Trap", "/cast Flamestrike" },
    { "Blizzard-Trap", "/cast Blizzard" },
    { "ArcExplode-Trap", "/cast Arcane Explosion" },
    { "FireBlast-Trap", "/cast Fire Blast" },
    { "FrostNova-Trap", stop .. "/cast Frost Nova(Rank 1)" },
    { "ConeOfCold-Trap", stop .. "/cast Cone of Cold" },
    { "IceBarrier-Trap", stop .. "/cast Ice Barrier" },
    { "IceBlock-Trap", "/dismount\n" .. stop .. "/cancelaura Ice Block\n/cast Ice Block" },
    { "Blink-Trap", stop .. "/cast Blink" },
    { "ColdSnap-Trap", stop .. "/cast Cold Snap" },
    { "IceLance-Trap", "/cast Ice Lance" },
    { "Counter-Trap", "/dismount\n" .. stop .. "/cast [@mouseover,harm,nodead][] Counterspell" },
    { "Poly-Trap", "/cast [@mouseover,harm,nodead][] Polymorph" },
    { "AmplifyMag-Trap", "/cast Amplify Magic" },
    { "DampenMag-Trap", "/cast Dampen Magic" },
    { "FrostWard-Trap", "/cast Frost Ward" },
    { "FireWard-Trap", "/cast Fire Ward" },
    { "MageArmor-Trap", "/cast Mage Armor" },
}

local armor = _G.TrapAurasFrostArmor or CreateFrame("Button", "TrapAurasFrostArmor", UIParent, "SecureActionButtonTemplate")

if not armor.trapReady then
    armor.trapReady = true
    armor:RegisterForClicks("AnyUp", "AnyDown")
    armor:SetAttribute("useOnKeyDown", false)
    armor:SetAttribute("type", "spell")
end

armor:SetScript("PostClick", function(self, mouse, down)
    --@debug@
    require("log").print("spell-macros", "click", tostring(mouse), down and "down" or "up", tostring(self:GetAttribute("spell")))
    --@end-debug@
end)

local function offer()
    local macros = require("bar-macro")

    for _, macro in ipairs(list) do
        macros.offer(macro[1], "#showtooltip\n" .. macro[2])
    end

    macros.offer("FrostArmor-Trap", "#showtooltip\n/click TrapAurasFrostArmor")

    -- The armor this character knows (a button cannot change in a fight: after it, again).
    if not InCombatLockdown() then
        local ranks = spells.armors[1].ranks
        local best = spells.best(ranks)
        local name = best > 0 and ranks[best].name or "Frost Armor"

        armor:SetAttribute("spell", name)
        macros.show("TrapAurasFrostArmor", name, true, true)
    end
end

local watcher = TrapAurasSpellMacrosWatcher or CreateFrame("Frame", "TrapAurasSpellMacrosWatcher")

watcher:UnregisterAllEvents()
watcher:RegisterEvent("SPELLS_CHANGED")
watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
watcher:SetScript("OnEvent", offer)

offer()

-- Arcane Intellect: the macro clicks a button that casts it at the rank your target can take. The
-- button is set out of combat whenever your target, your spells or a level change; in combat it keeps
-- the rank and unit it had (a secure button cannot change there).
local intellect = _G.TrapAurasArcaneInt
    or CreateFrame("Button", "TrapAurasArcaneInt", UIParent, "SecureActionButtonTemplate")

if not intellect.trapReady then
    intellect.trapReady = true
    intellect:RegisterForClicks("AnyUp", "AnyDown")
    intellect:SetAttribute("useOnKeyDown", false)
    intellect:SetAttribute("type", "spell")
end

intellect:SetScript("PostClick", function(self)
    --@debug@
    require("log").print("spell-macros", "click", tostring(self:GetAttribute("spell")), "on", tostring(self:GetAttribute("unit")))
    --@end-debug@
end)

-- Whether `unit` already has Arcane Intellect (or Arcane Brilliance) with more than five minutes
-- left: then a cast is wasted. The time left of another unit's buff may be a secret value; then the
-- buff being there is taken as enough. Nil when this client cannot say.
local function buffed(unit)
    local find = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName

    if not find then
        return nil
    end

    for _, name in ipairs({ "Arcane Intellect", "Arcane Brilliance" }) do
        local aura = find(unit, name, "HELPFUL")

        if aura then
            local ends = aura.expirationTime

            if (issecretvalue and issecretvalue(ends)) or not ends or ends == 0 or ends - GetTime() > 300 then
                return true
            end
        end
    end

    return false
end

-- `force` (Shift held on the press): no refusing; it is cast on whoever was picked.
local function aim(force)
    if InCombatLockdown() then
        return
    end

    -- Who it is for: a living friend you may buff under the mouse first, as the other macros
    -- look, else such a target, else you. One with no mana (a warrior, a rogue, a beast pet), or one
    -- whose Arcane Intellect has more than five minutes left, gets nothing, and nor do you: the
    -- button is left empty, and the press says why (aim returns who, and why), unless Shift is held.
    local unit = "player"

    for _, who in ipairs({ "mouseover", "target" }) do
        if unit == "player" and UnitExists(who) and UnitCanAssist("player", who) and not UnitIsUnit(who, "player")
            and not UnitIsDeadOrGhost(who) then
            unit = who
        end
    end

    -- Who has no mana is told by class (a warrior or rogue) or kind (a beast: hunter pets): another
    -- unit's mana is a secret value here, which code may not compare (seen in the client 2026-12-07:
    -- "attempt to compare a secret number value", on changing target).
    local _, class = UnitClass(unit)
    local noMana = UnitIsPlayer(unit) and (class == "WARRIOR" or class == "ROGUE")
        or not UnitIsPlayer(unit) and UnitCreatureType(unit) == "Beast"

    local why = not force and ((unit ~= "player" and noMana and "has no mana for Arcane Intellect")
        or (buffed(unit) and "already has Arcane Intellect"))

    if why then
        if intellect:GetAttribute("spell") ~= nil then
            intellect:SetAttribute("spell", nil)
        end

        return unit, why
    end

    local level = UnitLevel(unit)

    if issecretvalue and issecretvalue(level) then
        level = nil
    end

    -- A target of unknown level (shown as ??) is far above you: your best rank.
    if not level or level <= 0 then
        level = UnitLevel("player") + 10
    end

    local rank = spells.bestFor(spells.intellect, level)
    local spell = rank > 0 and ("Arcane Intellect(Rank " .. rank .. ")") or nil

    if intellect:GetAttribute("spell") ~= spell or intellect:GetAttribute("unit") ~= unit then
        intellect:SetAttribute("spell", spell)
        intellect:SetAttribute("unit", unit)

        --@debug@
        require("log").print("spell-macros", "Arcane Intellect", tostring(spell), "on", unit, "level", level)
        --@end-debug@
    end
end

local aimer = _G.TrapAurasArcaneIntWatcher or CreateFrame("Frame", "TrapAurasArcaneIntWatcher")

aimer:UnregisterAllEvents()

for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "SPELLS_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
    "PLAYER_ENTERING_WORLD", "UNIT_LEVEL" }) do
    aimer:RegisterEvent(event)
end

aimer:SetScript("OnEvent", aim)
aim()

-- On the press, before the cast: look again, since the mouse moves on and off people with no event
-- worth following (out of combat; a button cannot change in a fight).
intellect:SetScript("PreClick", function()
    --@debug@
    require("log").print("spell-macros", "press Arcane Intellect")
    --@end-debug@

    local refused, why = aim(IsShiftKeyDown())

    if refused and UIErrorsFrame then
        UIErrorsFrame:AddMessage((refused == "player" and "You" or UnitName(refused) or "That target") .. " " .. why
            :gsub("%f[%a]has%f[%A]", refused == "player" and "have" or "has", 1), 1, 0.1, 0.1)
    end
end)

require("bar-macro").offer("ArcaneInt-Trap", "#showtooltip Arcane Intellect\n/click TrapAurasArcaneInt")
