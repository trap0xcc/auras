-- Which buffs an aura's reminder is for, and whether it still wants one: shared:buff-wanted asks it
-- from every such trigger, so the names are here once and not in each aura's copy of the trigger.
return {
    name = "buff-wanted",
    dependencies = { "player-state" },
    init = function(require)
        local player = require("player-state")
        local M = {}

        -- The buffs of the auras that use shared:buff-wanted; any will do.
        local WANTED = {
            ["Druid - Mark of the Wild"] = { "Mark of the Wild", "Gift of the Wild" },
            ["Druid - Thorns"] = { "Thorns" },
            ["Hunter - Trueshot Aura"] = { "Trueshot Aura" },
            ["Priest - Power Word: Fortitude"] = { "Power Word: Fortitude", "Prayer of Fortitude" },
            ["Priest - Inner Fire"] = { "Inner Fire" },
            ["Shaman - Lightning Shield"] = { "Lightning Shield" },
            ["Warlock - Demon Armor"] = { "Demon Armor" },
            ["General - Stat Food"] = { "Well Fed" },
        }

        -- Whether aura `id` wants its buff: none of its buffs is on you, or the one on you is running out.
        function M.wanted(id)
            for _, name in ipairs(WANTED[id]) do
                if player.hasBuff(name) and not player.runningOut(name) then
                    return false
                end
            end

            return true
        end

        return M
    end,
}
