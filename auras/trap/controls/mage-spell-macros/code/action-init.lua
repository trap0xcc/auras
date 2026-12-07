-- luacheck: read globals TrapAurasSpellMacrosWatcher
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
--   * Frost Armor becomes Ice Armor once you know it (the macro is offered again when your spells
--     change, and the update icon then shows).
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
    { "ArcaneInt-Trap", "/cast Arcane Intellect" },
    { "MageArmor-Trap", "/cast Mage Armor" },
}

local function offer()
    local macros = require("bar-macro")

    for _, macro in ipairs(list) do
        macros.offer(macro[1], "#showtooltip\n" .. macro[2])
    end

    local ranks = spells.armors[1].ranks
    local best = spells.best(ranks)

    macros.offer("FrostArmor-Trap", "#showtooltip\n/cast " .. (best > 0 and ranks[best].name or "Frost Armor"))
end

local watcher = TrapAurasSpellMacrosWatcher or CreateFrame("Frame", "TrapAurasSpellMacrosWatcher")

watcher:UnregisterAllEvents()
watcher:RegisterEvent("SPELLS_CHANGED")
watcher:SetScript("OnEvent", offer)

offer()
