-- The class buffs on yourself that come in kinds (a hunter's aspect, a paladin's blessing and aura,
-- a shaman's weapon imbue, a warlock's Demon Skin or Armor) and a few single ones, by the aura that
-- offers each: which one is wanted now, and the macro that casts it. The macro names the spell
-- without a rank, so it casts your highest.
--
-- An entry is { name, spell }: the spell's name, also its buff's (and `also`, another buff that
-- counts, a Greater Blessing), and the id of its first rank, which IsSpellKnown answers for once
-- any rank is learned. Ids from the classic game data, not verified in the client but for Demon
-- Armor's (706, which loaded the aura before).
--
-- An aura's list:
--   choose  the setting `choice` of the aura (setting-list, in this order) picks the entry; else
--           the last one you know does (Demon Armor replaces Demon Skin)
--   any     any of the list's buffs on you will do (an aspect or a paladin aura is a stance: one at
--           a time, and one you put on for a reason is not nagged about)
--   weapon  the buff is the main hand's imbue: wanted while the weapon has none
--   self    the macro casts on yourself
--   setting a toggle (setting-list) that must be on for the buff to be offered at all
return {
    name = "class-buffs",
    dependencies = { "player-state", "settings" },
    init = function(require)
        local player, settings = require("player-state"), require("settings")
        local M = {}

        M.buffs = {
            ["Hunter - Aspect"] = { choose = true, any = true,
                { "Aspect of the Hawk", 13165 }, { "Aspect of the Monkey", 13163 }, { "Aspect of the Cheetah", 5118 },
                { "Aspect of the Pack", 13159 }, { "Aspect of the Beast", 13161 }, { "Aspect of the Wild", 20043 } },
            ["Paladin - Blessing"] = { choose = true, self = true,
                { "Blessing of Might", 19740, also = "Greater Blessing of Might" },
                { "Blessing of Wisdom", 19742, also = "Greater Blessing of Wisdom" },
                { "Blessing of Kings", 20217, also = "Greater Blessing of Kings" },
                { "Blessing of Sanctuary", 20911, also = "Greater Blessing of Sanctuary" },
                { "Blessing of Light", 19977, also = "Greater Blessing of Light" },
                { "Blessing of Salvation", 1038, also = "Greater Blessing of Salvation" } },
            ["Paladin - Aura"] = { choose = true, any = true,
                { "Devotion Aura", 465 }, { "Retribution Aura", 7294 }, { "Concentration Aura", 19746 },
                { "Sanctity Aura", 20218 }, { "Shadow Resistance Aura", 19876 }, { "Frost Resistance Aura", 19888 },
                { "Fire Resistance Aura", 19891 } },
            ["Shaman - Weapon Imbue"] = { choose = true, weapon = true,
                { "Rockbiter Weapon", 8017 }, { "Flametongue Weapon", 8024 }, { "Frostbrand Weapon", 8033 },
                { "Windfury Weapon", 8232 } },
            ["Warlock - Demon Armor"] = { { "Demon Skin", 687 }, { "Demon Armor", 706 } },
            ["Druid - Omen of Clarity"] = { { "Omen of Clarity", 16864 } },
            ["Priest - Shadowform"] = { { "Shadowform", 15473 } },
            ["Priest - Touch of Weakness"] = { { "Touch of Weakness", 2652 } },
            ["Priest - Shadowguard"] = { { "Shadowguard", 18137 } },
            -- a tanking buff (more threat): only for a paladin who tanks, by a setting
            ["Paladin - Righteous Fury"] = { setting = "righteousFury.offer", { "Righteous Fury", 25780 } },
        }

        local function up(name)
            return name and player.hasBuff(name) and not player.runningOut(name)
        end

        -- The entry aura `id` should offer now, with the macro that casts it; nil when its buff is
        -- up (and not running out) or you know no spell to cast. `choice` is the aura's setting.
        function M.wanted(id, choice)
            local list, pick = M.buffs[id], nil

            if list.setting and not settings.get(list.setting) then
                return nil
            end

            if list.choose then
                pick = list[tonumber(choice) or 1] or list[1]
                pick = IsSpellKnown(pick[2]) and pick or nil
            else
                for _, entry in ipairs(list) do
                    pick = IsSpellKnown(entry[2]) and entry or pick
                end
            end

            if not pick then
                return nil
            end

            if list.weapon then
                if player.weaponEnchant() then
                    return nil
                end
            else
                for _, entry in ipairs(list.any and list or { pick }) do
                    if up(entry[1]) or up(entry.also) then
                        return nil
                    end
                end
            end

            return pick, (list.self and "/cast [@player] " or "/cast ") .. pick[1]
        end

        return M
    end,
}
