-- A profession's tool is missing from your bags (left in the bank, or sold): one is enough, so the
-- reminder counts as in town everywhere with one as the number to carry, and only shows for someone with the
-- profession. Which tool and profession come from the aura's name; any of the listed items counts
-- (a better tool does the same job).
--
-- A tool used only in town (`town`: at the anvil or the workbench) is the other way round: outside
-- town it shows while you carry it, red as over the maximum, since there it only takes a bag slot; in town,
-- where you craft with it, it never shows. `also`: a second profession that uses it (engineers use
-- the blacksmith hammer too, seen in the client).
--
-- A tool with no `skill` is for a class skill the profession list does not hold (Lockpicking): the
-- aura's load alone decides who sees it (a rogue who knows Pick Lock).
return function(allstates)
    local TOOLS = {
        ["Skinning - Skinning Knife"] = { skill = 393, ids = { 7005, 12709 }, use = "skin" },
        ["Blacksmithing - Blacksmith Hammer"] = { skill = 164, also = 202, ids = { 5956 }, town = true },
        ["Fishing - Fishing Pole"] = { skill = 356, ids = { 6256, 6365, 6366, 6367, 12225, 19022, 19970 }, use = "fish" },
        ["Engineering - Arclight Spanner"] = { skill = 202, ids = { 6219 }, town = true },
        ["Engineering - Gyromatic Micro-Adjustor"] = { skill = 202, ids = { 10498 }, town = true },
        ["Rogue - Thieves' Tools"] = { ids = { 5060 }, use = "pick locks" },
        -- Runed Copper, Silver, Golden, Truesilver and Arcanite Rods; each enchant names its own.
        ["Enchanting - Runed Rod"] = { skill = 333, ids = { 6218, 6339, 11130, 11145, 16207 }, from = { 1, 100, 150, 200, 285 }, use = "enchant" },
    }
    local stock, tool = require("stock"), TOOLS[aura_env.id]
    local skills = require("skills")
    local rank = tool.skill and math.max(skills.rank(tool.skill) or 0, tool.also and skills.rank(tool.also) or 0)

    if rank and rank <= 0 then
        return stock.hide(allstates)
    end

    local enabled = require("aura-settings").config(aura_env.id).enabled

    if tool.town then
        local count, name, icon, id = stock.items(tool.ids)

        if count == 0 or stock.inTown() then
            return stock.hide(allstates)
        end

        -- None wanted: any you carry is over the maximum (the in-town rule, applied outside town).
        return stock.update(allstates, { off = enabled == false, critical = 0, town = 0, max = 0 }, count,
            true, name, icon, { itemId = id, note = "Only used in town: bank it or sell it." })
    end

    local ids = tool.ids

    -- A tool with tiers (`from`: the skill each is made at) is the best of them your rank needs.
    if tool.from then
        for i = #tool.from, 1, -1 do
            if rank >= tool.from[i] then
                ids = { tool.ids[i] }
                break
            end
        end
    end

    local th = stock.read({ enabled = enabled, rate = 1, urgent = 0, supply = 0 })
    local count, name, icon, id = stock.items(ids)

    local note = count == 0 and ("Carry one out of town: you need it to " .. tool.use .. ".") or "One is enough."

    return stock.update(allstates, th, count, true, name, icon, { itemId = id, note = note })
end
