-- Your rank in a profession or secondary skill, by the game's skill line id.
--
-- Read from the game's profession list (GetProfessions and GetProfessionInfo, which give the skill line
-- id; verified in the client). If the game has no such list, `rank` answers nil and a reminder that needs
-- a rank stays hidden; what you carry and can use is still found without one (craft-tiers).
return {
    name = "skills",
    dependencies = {},
    init = function(require)
        local M = {}

        M.names = {
            [129] = "First Aid",
            [164] = "Blacksmithing",
            [165] = "Leatherworking",
            [171] = "Alchemy",
            [182] = "Herbalism",
            [185] = "Cooking",
            [186] = "Mining",
            [197] = "Tailoring",
            [202] = "Engineering",
            [333] = "Enchanting",
            [356] = "Fishing",
            [393] = "Skinning",
        }

        -- The rank, 0 when you do not have the skill, nil when the game has no profession list.
        function M.rank(id)
            if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then
                return nil
            end

            -- GetProfessions answers up to six list positions (some of them nil).
            local list = { GetProfessions() }

            for i = 1, 6 do
                if list[i] then
                    local _, _, rank, _, _, _, line = GetProfessionInfo(list[i])

                    if line == id then
                        return tonumber(rank) or 0
                    end
                end
            end

            return 0
        end

        return M
    end,
}
