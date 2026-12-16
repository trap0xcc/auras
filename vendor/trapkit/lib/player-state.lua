-- Questions about the player that reminder auras ask: "do I have this buff?" (and "is it running
-- out?") and "is this item ready to use?".
--
-- Buffs are found by name with C_UnitAuras.GetAuraDataBySpellName (AuraUtil.FindAuraByName where
-- that is missing) and by spell id with C_UnitAuras.GetPlayerAuraBySpellID (UnitAura is not
-- available to aura code). Item cooldowns use the first of C_Container.GetItemCooldown, C_Item.GetItemCooldown or
-- GetItemCooldown that exists. If none exists an item counts as ready, so an aura errs on the side
-- of showing.
return {
    name = "player-state",
    dependencies = { "brand" },
    init = function(require)
        local BRAND = require("brand")
        local M = {}

        -- The hidden tooltip read for an item's lines (see slotHasLine), named for the project.
        local SCAN = BRAND.global .. "ScanTip"

        -- In combat the game hands addons cooldown numbers as "secret" values that cannot be compared.
        -- Treat those as ready; the aura's own native cooldown trigger covers what we cannot read.
        local function secret(value)
            return issecretvalue ~= nil and issecretvalue(value)
        end

        -- The player's helpful buff named `name`: the game's aura data, nil without it. C_UnitAuras
        -- first: AuraUtil.FindAuraByName, the game's own Lua, can fail inside (seen in the client
        -- 2026-12-11: "attempt to call a nil value" in AuraUtil.lua, on a mount's COMPANION_UPDATE).
        -- Where only AuraUtil is there, its count comes back as `applications`.
        local function named(name)
            if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
                return C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")
            end

            if AuraUtil and AuraUtil.FindAuraByName then
                local found, _, count = AuraUtil.FindAuraByName(name, "player", "HELPFUL")

                if found then
                    return { applications = count }
                end
            end
        end

        -- Whether the player has a helpful buff of this name. Verified in the client: aura code has no
        -- UnitAura (calling it is "attempt to call a nil value"). UnitAura is still used where it exists.
        function M.hasBuff(name)
            if UnitAura then
                for i = 1, 40 do
                    local buff = UnitAura("player", i, "HELPFUL")

                    if not buff then
                        return false
                    end

                    -- A name the game keeps secret cannot be compared.
                    if not secret(buff) and buff == name then
                        return true
                    end
                end

                return false
            end

            return named(name) ~= nil
        end

        -- Whether you are in town: resting in an inn or a city. The Cozy Sleeping Bag rests you too
        -- (seen in the client: IsResting true, with a buff named Resting that an inn does not give),
        -- so while that buff is on, the answer from before it is kept: a bag unrolled in the wild is
        -- not town, one unrolled in an inn still is. The buff comes about half a second after the rest
        -- (seen in the client 2026-12-09), so a rest counts as town at once, and when the buff follows
        -- within a few seconds that rest was the bag's, and the answer from before it comes back.
        -- (After a reload in the bag, until it is rolled up, the bag counts as the wild.)
        local town, before, began = false, false, nil

        function M.inTown()
            local resting = IsResting() and true or false

            if M.hasBuff("Resting") then
                -- Whatever asked looks again (the project's `restless()`: TrapAuras' reminders): it
                -- counted that moment as town.
                if began and GetTime() - began < 5 then
                    town = before

                    if M.restless then
                        C_Timer.After(0, M.restless)
                    end
                end

                began = nil

                return resting and town
            end

            if resting and not town then
                town, before, began = true, false, GetTime()
            elseif not resting then
                town, began = false, nil
            end

            return town
        end

        -- How many stacks of buff `name` you have (1 for one that does not stack, or a count the game
        -- keeps secret), nil without it.
        function M.buffStacks(name)
            local found = named(name)

            if found then
                local count = found.applications

                return not secret(count) and (tonumber(count) or 0) > 0 and count or 1
            end
        end

        -- The imbue on the main hand weapon: whether there is one, and its enchant id (nil if the game does
        -- not say). Verified in the client: GetWeaponEnchantInfo answers (has, milliseconds left, charges,
        -- enchant id) for the main hand. It reports the imbue only, not an oil beside it. (A mage's off hand
        -- holds an orb or shield, which take neither.)
        function M.weaponEnchant()
            if not GetWeaponEnchantInfo then
                return false, nil
            end

            local has, _, _, id = GetWeaponEnchantInfo()

            return has and true or false, id
        end

        -- What kind of weapon is in an inventory slot (16: main hand): "staff", "dagger" or "sword", else the
        -- game's own weapon type name, or nil when the slot is empty or holds no weapon. NOT VERIFIED IN THE
        -- CLIENT: reads the item's class and subclass through GetItemInfoInstant.
        local kinds = { [7] = "sword", [8] = "sword", [10] = "staff", [15] = "dagger" }

        function M.weaponKind(slot)
            local id = GetInventoryItemID and GetInventoryItemID("player", slot)
            local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

            if not id or not instant then
                return nil
            end

            local _, _, subtype, _, _, class, subclass = instant(id)

            if class ~= 2 then
                return nil
            end

            return kinds[subclass] or subtype
        end

        -- Whether the tooltip of an equipped item (an inventory slot, 16 for the main hand) has a line
        -- that matches the Lua pattern. For what the game's own enchant call does not report, such as
        -- an oil that sits beside an imbue. NOT VERIFIED IN THE CLIENT: reads the lines of a hidden
        -- tooltip the way weapon-buff addons do.
        function M.slotHasLine(slot, pattern)
            local name = SCAN
            local tip = _G[name]

            if not tip then
                tip = CreateFrame("GameTooltip", name, nil, "GameTooltipTemplate")
            end

            tip:SetOwner(UIParent, "ANCHOR_NONE")
            tip:ClearLines()
            tip:SetInventoryItem("player", slot)

            for i = 1, tip:NumLines() do
                local line = _G[name .. "TextLeft" .. i]
                local text = line and line:GetText()

                if text and not secret(text) and text:find(pattern) then
                    return true
                end
            end

            return false
        end

        -- When the item's cooldown started and how long it is (0, 0 when it is ready or unknown).
        function M.itemCooldown(id)
            local get = (C_Container and C_Container.GetItemCooldown)
                or (C_Item and C_Item.GetItemCooldown)
                or GetItemCooldown

            if not get then
                return 0, 0
            end

            local start, duration = get(id)

            if type(start) == "table" then
                start, duration = start.startTime, start.duration
            end

            if secret(start) or secret(duration) then
                return 0, 0
            end

            return start or 0, duration or 0
        end

        -- Whether you have the buff of this spell id.
        function M.hasSpell(id)
            return C_UnitAuras.GetPlayerAuraBySpellID(id) ~= nil
        end

        -- Whether your buff `buff` (spell id or name) has at most `early()` percent of its duration
        -- left, `early` being the project's to set (nothing or 0: never). False without the buff, for
        -- one that never ends, and for a secret time. No event says when it crosses that line: a timer
        -- does, calling the project's `crossed()` (only the latest per buff counts, so a refresh moves
        -- it), so whatever asked can ask again.
        local crossing = {}

        function M.runningOut(buff)
            local found

            if type(buff) == "number" then
                found = C_UnitAuras.GetPlayerAuraBySpellID(buff)
            else
                found = named(buff)
            end

            local duration, ends = found and found.duration, found and found.expirationTime

            if secret(duration) or secret(ends) or type(duration) ~= "number" or type(ends) ~= "number"
                or duration <= 0 or ends <= 0 then
                return false
            end

            local share = (tonumber(M.early and M.early()) or 0) / 100

            if share <= 0 then
                return false
            end

            local line, now = ends - share * duration, GetTime()

            if now >= line then
                return true
            end

            if crossing[buff] ~= line then
                crossing[buff] = line

                C_Timer.After(line - now + 0.1, function()
                    if crossing[buff] == line then
                        crossing[buff] = nil

                        if M.crossed then
                            M.crossed()
                        end
                    end
                end)
            end

            return false
        end

        -- The tooltip text of your buff with this spell id, lines joined by newlines: nil without the
        -- buff, "" when the text cannot be read (a client without the call, or a hidden value). For
        -- buffs whose effect is only written in their tooltip ("Camp Benefits" lists what the camp
        -- gave). Read from a hidden tooltip, in English.
        function M.buffText(id)
            local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)

            if not aura then
                return nil
            end

            local name = SCAN
            local tip = _G[name]

            if not tip then
                tip = CreateFrame("GameTooltip", name, nil, "GameTooltipTemplate")
            end

            local instance = aura.auraInstanceID

            if not tip.SetUnitBuffByAuraInstanceID or not instance or secret(instance) then
                return ""
            end

            tip:SetOwner(UIParent, "ANCHOR_NONE")
            tip:ClearLines()
            tip:SetUnitBuffByAuraInstanceID("player", instance)

            local lines = {}

            for i = 1, tip:NumLines() do
                local line = _G[name .. "TextLeft" .. i]
                local text = line and line:GetText()

                if text and not secret(text) then
                    lines[#lines + 1] = text
                end
            end

            return table.concat(lines, "\n")
        end

        -- The item worn in an equipment slot (13 and 14 are the trinkets) if it has something to use,
        -- else nil. The game says so with the third value of the slot's cooldown: 1 for an item with
        -- a use, 0 for one without. A value the game keeps secret cannot be compared and counts as
        -- usable (the aura's own cooldown trigger still decides whether it shows).
        function M.onUse(slot)
            local id = GetInventoryItemID("player", slot)

            if not id then
                return nil
            end

            local _, _, enable = GetInventoryItemCooldown("player", slot)

            if secret(enable) or enable == 1 or enable == true then
                return id
            end

            return nil
        end

        -- An empty slot in the bags you wear (bag, slot), or nil: where a split stack is put down.
        -- Whether bag `bag` takes anything: not a profession bag (a reagent, herb or soul bag takes
        -- only its own kind; seen in the client: "That item doesn't go in that container"), nor the
        -- reagent bag. A
        -- client that does not say is taken at its word that any bag does.
        function M.plainBag(bag)
            -- The reagent bag takes only reagents, yet says it is a plain bag (seen in the client
            -- 2026-12-10: bag type 0).
            local index = Enum and Enum.BagIndex

            if index and bag == index.ReagentBag then
                return false
            end

            if not C_Container.GetContainerNumFreeSlots then
                return true
            end

            local _, kind = C_Container.GetContainerNumFreeSlots(bag)

            return kind == nil or kind == 0
        end

        function M.emptySlot()
            for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
                for slot = 1, M.plainBag(bag) and C_Container.GetContainerNumSlots(bag) or 0 do
                    if not C_Container.GetContainerItemInfo(bag, slot) then
                        return bag, slot
                    end
                end
            end

            return nil
        end

        -- Every copy of item `id` in your bags, as { bag = , slot = , charges = }. An item with
        -- charges (a weapon oil) says "3 Charges" in its tooltip; `charges` is nil for a copy that
        -- says nothing. Read from a hidden tooltip, in English, like slotHasLine.
        function M.copies(id)
            local name = SCAN
            local tip = _G[name]

            if not tip then
                tip = CreateFrame("GameTooltip", name, nil, "GameTooltipTemplate")
            end

            local list = {}

            for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
                for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                    local info = C_Container.GetContainerItemInfo(bag, slot)

                    if info and info.itemID == id then
                        local charges

                        tip:SetOwner(UIParent, "ANCHOR_NONE")
                        tip:ClearLines()
                        tip:SetBagItem(bag, slot)

                        for i = 1, tip:NumLines() do
                            local line = _G[name .. "TextLeft" .. i]
                            local text = line and line:GetText()
                            local count = text and not secret(text) and text:match("^(%d+) Charges?$")

                            if count then
                                charges = tonumber(count)
                            end
                        end

                        list[#list + 1] = { bag = bag, slot = slot, charges = charges }
                    end
                end
            end

            return list
        end

        -- Where in your bags the copy of item `id` with the fewest charges left is: bag and slot, or nil
        -- when you carry none. A copy that says nothing counts as full, so a started one is found first.
        function M.fewestCharges(id)
            local best, least

            for _, copy in ipairs(M.copies(id)) do
                local charges = copy.charges or math.huge

                if not least or charges < least then
                    best, least = copy, charges
                end
            end

            if best then
                return best.bag, best.slot
            end

            return nil
        end

        -- Whether the item is off cooldown.
        function M.itemReady(id)
            local start, duration = M.itemCooldown(id)

            return duration == 0 or start == 0
        end

        return M
    end,
}
