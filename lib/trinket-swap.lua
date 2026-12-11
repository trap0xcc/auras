-- A row of click icons that swap a ready trinket from your bags into a trinket slot whose trinket is
-- on cooldown (see the Swap Trinket auras). Whatever you wear is worn until it is on cooldown and
-- something ready can take its place.
--
-- Preferred trinkets: the setting trinkets.preference (see setting-list), names in order. A preferred trinket that lies in your bags ready to wear (off
-- cooldown, or with nothing to use) is offered first, into a slot that holds something else, whether
-- or not that something is on cooldown: so the trinkets you want to end up wearing come back on.
-- NOT VERIFIED IN THE CLIENT.
--
-- A slot is worth swapping when it is empty or its trinket has more than 30 seconds of cooldown left:
-- equipping a trinket puts 30 seconds on it, so below that waiting is faster. A spare is a trinket in
-- your bags that has something to use (the third value of its cooldown is 1) and is ready. Spare
-- number 1 goes to the slot with the longest wait, spare 2 to the other one, and so on round.
--
-- Out of combat only: trinkets cannot be changed in a fight, and cooldowns are secret there.
--
-- `cooling` and `cooldown` are for the cooldown icons of the trinkets in the bags (CDs group).
return {
    name = "trinket-swap",
    dependencies = { "item-info", "secure-attribute", "settings", "single-state" },
    init = function(require)
        local items, button, state = require("item-info"), require("secure-attribute"), require("single-state")
        local M = {}

        M.slots = { 13, 14 }
        M.equipCooldown = 30

        -- Seconds of cooldown left (0 when ready); nil when the game keeps the numbers secret.
        local function left(start, duration)
            if issecretvalue and (issecretvalue(start) or issecretvalue(duration)) then
                return nil
            end

            if not start or not duration or start <= 0 or duration <= 0 then
                return 0
            end

            return math.max(start + duration - GetTime(), 0)
        end

        local function isTrinket(id)
            local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
            local _, _, _, where = instant(id)

            return where == "INVTYPE_TRINKET"
        end

        -- The slots worth swapping, longest wait first, and the seconds until the first of them stops
        -- being worth it (nil when none will).
        function M.targets()
            local list, soon = {}, nil

            for _, slot in ipairs(M.slots) do
                local wait = math.huge

                if GetInventoryItemID("player", slot) then
                    wait = left(GetInventoryItemCooldown("player", slot))
                end

                if wait and wait > M.equipCooldown then
                    list[#list + 1] = { slot = slot, wait = wait }

                    if wait ~= math.huge and (not soon or wait - M.equipCooldown < soon) then
                        soon = wait - M.equipCooldown
                    end
                end
            end

            table.sort(list, function(a, b)
                if a.wait ~= b.wait then
                    return a.wait > b.wait
                end

                return a.slot < b.slot
            end)

            return list, soon
        end

        -- The names of the preferred trinkets, lower case, as a set (see the top of this file).
        function M.wanted()
            local set = {}

            for _, name in ipairs(require("settings").get("trinkets.preference")) do
                if type(name) == "string" and name:find("%S") then
                    set[name:gsub("^%s+", ""):gsub("%s+$", ""):lower()] = true
                end
            end

            return set
        end

        -- The ready spares in bag order (each item once), and the seconds until the next one that is
        -- still on cooldown becomes ready (nil when none is). With `wanted`, a third list: the
        -- preferred trinkets in the bags that can be worn now (ready, or with nothing to use); those are
        -- left out of the first.
        function M.spares(wanted)
            local list, seen, soon, back = {}, {}, nil, {}

            for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
                for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                    local info = C_Container.GetContainerItemInfo(bag, slot)
                    local id = info and info.itemID

                    if id and not seen[id] and isTrinket(id) then
                        local start, duration, enable = C_Container.GetContainerItemCooldown(bag, slot)
                        local usable = not (issecretvalue and issecretvalue(enable)) and (enable == 1 or enable == true)
                        local wait = usable and left(start, duration)

                        seen[id] = true

                        local name = wanted and next(wanted) and items.name(id)

                        if name and wanted[name:lower()] and (wait == 0 or not usable) then
                            back[#back + 1] = id
                        elseif wait == 0 then
                            list[#list + 1] = id
                        elseif wait and (not soon or wait < soon) then
                            soon = wait
                        end
                    end
                end
            end

            return list, soon, back
        end

        -- What the row offers, in order, as { id = , slot = }. First each preferred trinket from the
        -- bags, into a slot that holds something else (the one with the longest cooldown first, a ready
        -- one last). Then the usual: each ready spare into a slot whose trinket is on cooldown, the
        -- first spare to the longest wait, and so on round.
        function M.offers(targets, spares, back, wanted)
            local list, taken = {}, {}

            if #back > 0 then
                local slots = {}

                for _, slot in ipairs(M.slots) do
                    local worn = GetInventoryItemID("player", slot)
                    local name = worn and items.name(worn)

                    if not (name and wanted[name:lower()]) then
                        local wait = worn and left(GetInventoryItemCooldown("player", slot)) or math.huge

                        -- A cooldown the game keeps secret cannot be ranked: leave that slot alone.
                        if wait then
                            slots[#slots + 1] = { slot = slot, wait = wait }
                        end
                    end
                end

                table.sort(slots, function(a, b)
                    if a.wait ~= b.wait then
                        return a.wait > b.wait
                    end

                    return a.slot < b.slot
                end)

                for index, id in ipairs(back) do
                    if slots[index] then
                        list[#list + 1] = { id = id, slot = slots[index].slot }
                        taken[slots[index].slot] = true
                    end
                end
            end

            local open = {}

            for _, target in ipairs(targets) do
                if not taken[target.slot] then
                    open[#open + 1] = target
                end
            end

            for index, id in ipairs(spares) do
                if #open > 0 then
                    list[#list + 1] = { id = id, slot = open[(index - 1) % #open + 1].slot }
                end
            end

            return list
        end

        -- The on-use trinkets in your bags that are on cooldown, in bag order (each item once), as
        -- { id = , start = , duration = }; nil when the game keeps the numbers secret (in combat).
        function M.cooling()
            local list, seen = {}, {}

            for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
                for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                    local info = C_Container.GetContainerItemInfo(bag, slot)
                    local id = info and info.itemID

                    if id and not seen[id] and isTrinket(id) then
                        local start, duration = C_Container.GetContainerItemCooldown(bag, slot)
                        local wait = left(start, duration)

                        seen[id] = true

                        if not wait then
                            return nil
                        end

                        if wait > 0 then
                            list[#list + 1] = { id = id, start = start, duration = duration }
                        end
                    end
                end
            end

            return list
        end

        local cooled = {}

        -- Cooldown icon number `index` for the bag: the cooldown of the `index`th such trinket. While
        -- the numbers are secret the icon is left as it is (a cooldown that was showing keeps running).
        function M.cooldown(allstates, index)
            -- One look through the bags per moment serves every icon.
            local now = GetTime()

            if cooled.at ~= now then
                cooled.at, cooled.list = now, M.cooling()
            end

            local list = cooled.list

            if not list then
                return false
            end

            local item = list[index]

            if not item then
                return state.hide(allstates)
            end

            return state.show(allstates, {
                itemId = item.id, name = items.name(item.id) or false, icon = items.icon(item.id) or false,
                progressType = "timed", duration = item.duration, expirationTime = item.start + item.duration,
                autoHide = true,
            })
        end

        -- The plan is the same for every icon of the row, so it is worked out once per moment.
        local plan = {}

        function M.current()
            local now = GetTime()

            if plan.at ~= now then
                local wanted = M.wanted()
                local targets, a = M.targets()
                local spares, b, back = M.spares(wanted)
                local soon = a and b and math.min(a, b) or a or b

                plan.at, plan.offers = now, M.offers(targets, spares, back, wanted)

                -- Say when the number of offers changes (combat-bar lays their column out again),
                -- on the next frame rather than inside the trigger that asked.
                if #plan.offers ~= plan.count then
                    plan.count = #plan.offers

                    if M.onCount then
                        C_Timer.After(0, M.onCount)
                    end
                end

                -- Look again when a cooldown crosses a line that no event announces.
                if soon and plan.timer ~= now + soon then
                    plan.timer = now + soon

                    C_Timer.After(soon + 0.1, function()
                        WeakAuras.ScanEvents("TRAP_TRINKETS")
                    end)
                end
            end

            return plan
        end

        -- Icon number `index` of the row: offer number `index`, with the button `btn` (from
        -- secure-button) set to equip it into its slot. Hidden when there is no such offer, or you are
        -- in combat.
        function M.update(allstates, btn, index)
            if InCombatLockdown() then
                return state.hide(allstates)
            end

            local offer = M.current().offers[index]
            local id = offer and offer.id
            local name = id and items.name(id)

            if not name then
                button.set(btn, "macrotext", nil)

                return state.hide(allstates)
            end

            local slot = offer.slot

            button.set(btn, "macrotext", "/equipslot " .. slot .. " " .. name)

            -- The word on the button (its text, "%verb"): "equip" into an empty slot, else "swap".
            return state.show(allstates, {
                itemId = id, name = name, icon = items.icon(id) or false, slot = slot,
                verb = GetInventoryItemID("player", slot) and "swap" or "equip",
                progressType = "static", autoHide = false,
            })
        end

        return M
    end,
}
