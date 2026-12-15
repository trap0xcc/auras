-- A list beside the bank: what the low-item reminders say you are short of that is in your bank, with
-- two amounts, as on the shopping list: the least that makes the reminder go away, and a full stock,
-- each no more than the bank holds. Click an amount to take that many into your bags (clicking the
-- name takes the smaller one). Under each column a button takes the whole column: "Clear" and
-- "Stock up". The "for town" column is left out when nothing listed has an amount there.
--
-- The other way, a "to bank" column: what the reminders have too many of (TrapAurasSurplus, the red
-- icons, and a tool used only in town carried out of it), to put in the bank, with "Bank all"
-- under it. Items with charges (a weapon oil) are left to the surplus mail, which counts copies.
--
-- Items move one stack per step: a whole stack is picked up and put in an empty bag slot; part of a
-- stack is split off into one (as the surplus mail does, seen in the client). The next step waits
-- until the bags show the last one. It stops when everything asked for is in the bags, the bank
-- closes, the bags have no empty slot, or nothing moves after a few tries.
--
-- The reminders put what they are short of in the shared table TrapAurasShort (see stock.update); this
-- aura only shows it. The aura's own icon is never visible: the panel below is the display.
--
-- Seen in the client (2026-12-08): taking items out of the bank from aura code, both buttons. Which bags
-- are the bank: see bankBags (2026-12-10).
local ui = require("item-panel")
local PAD = ui.pad
local ROW, NAME, AMOUNT = 18, 100, 70
local panel = TrapAurasBankList or CreateFrame("Frame", "TrapAurasBankList", UIParent)

local label = ui.label

-- Built once (version 4: a third column, what goes into the bank).
if panel.built ~= 4 then
    panel.built = 4

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    for _, old in ipairs({ panel.headLeast, panel.headFull, panel.headPut, panel.takeLeast, panel.takeFull, panel.takePut,
                           panel.takeName }) do
        old:Hide()
    end

    panel.rows = {}
    ui.base(panel, 2 * PAD + ROW + NAME + 3 * AMOUNT)

    panel.headLeast = label(panel, "GameFontDisableSmall", "TOPRIGHT", 0, 0, "for town")
    panel.headFull = label(panel, "GameFontDisableSmall", "TOPRIGHT", 0, 0, "full stock")
    panel.headPut = label(panel, "GameFontDisableSmall", "TOPRIGHT", 0, 0, "to bank")

    -- A button under each column that moves all of it, in the yellow of a clickable word.
    for _, name in ipairs({ "takeLeast", "takeFull", "takePut" }) do
        local button = CreateFrame("Button", nil, panel)

        button:SetSize(AMOUNT, ROW)
        button.text = label(button, "GameFontNormalSmall", "TOPRIGHT", 0, 0)
        panel[name] = button
    end
end

-- The bank and its bags. WoW Forever's client names them (seen in the client 2026-12-10:
-- Enum.BagIndex.CharacterBankTab_1 to _9 are 6 to 14, the first the bank's own 48 slots and the next
-- its bags; -1 is the Keyring, which takes only keys). Without those names: the bank itself (-1),
-- then the bags after the ones you wear.
local function bankBags()
    local index = Enum and Enum.BagIndex

    if index and index.CharacterBankTab_1 then
        local bags = {}

        for i = 1, 9 do
            bags[#bags + 1] = index["CharacterBankTab_" .. i]
        end

        return bags
    end

    local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
    local bags = { BANK_CONTAINER or -1 }

    for bag = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do
        bags[#bags + 1] = bag
    end

    return bags
end

-- How many of each wanted item (a set of ids) the bank holds.
local function inBank(wanted)
    local found = {}

    for _, bag in ipairs(bankBags()) do
        for where = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, where)

            if info and wanted[info.itemID] then
                found[info.itemID] = (found[info.itemID] or 0) + (info.stackCount or 1)
            end
        end
    end

    return found
end

-- A stack of item `id` in the bank that is not busy. Returns bag, slot, size.
local function bankStack(id)
    for _, bag in ipairs(bankBags()) do
        for where = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, where)

            if info and info.itemID == id and not info.isLocked then
                return bag, where, info.stackCount or 1
            end
        end
    end

    return nil
end

-- A stack of item `id` in your bags that is not busy. Returns bag, slot, size.
local function bagStack(id)
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for where = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, where)

            if info and info.itemID == id and not info.isLocked then
                return bag, where, info.stackCount or 1
            end
        end
    end

    return nil
end

-- An empty slot in the bank or its bags that takes anything (not a profession bag).
local function bankEmpty()
    local plain = require("player-state").plainBag

    for _, bag in ipairs(bankBags()) do
        for where = 1, plain(bag) and C_Container.GetContainerNumSlots(bag) or 0 do
            if not C_Container.GetContainerItemInfo(bag, where) then
                return bag, where
            end
        end
    end

    return nil
end

local function bankOpen()
    return BankFrame and BankFrame:IsVisible() and true or false
end

-- Move `want` (item id to how many) out of the bank, or into it: see the top of this file. The job
-- says where a stack comes from (`from(id)`: bag, slot, size) and where it goes (`to()`: bag, slot).
local function takeStep()
    local job = panel.taking

    if not job then
        return
    end

    -- The last move has not shown up in the bags yet: look again a moment later (and give up after a
    -- few seconds, as when the game did not let us).
    local moved = job.held and C_Item.GetItemCount(job.held) or nil

    if job.held and moved == job.before and bankOpen() then
        job.waited = (job.waited or 0) + 1

        if job.waited < 8 then
            C_Timer.After(0.3, takeStep)

            return
        end

        job.stuck = (job.stuck or 0) + 1
    end

    job.held, job.waited = nil, nil

    local id, count

    for each, left in pairs(job.want) do
        if not id and left > 0 then
            id, count = each, left
        end
    end

    local bag, where, size

    if id then
        bag, where, size = job.from(id)
    end

    local toBag, toSlot = job.to()

    if not (id and bag and toBag and bankOpen()) or (job.stuck or 0) >= 3 then
        panel.taking = nil
        panel.refresh()

        return
    end

    local take = math.min(size, count)

    if take < size then
        C_Container.SplitContainerItem(bag, where, take)
    else
        C_Container.PickupContainerItem(bag, where)
    end

    C_Container.PickupContainerItem(toBag, toSlot)
    job.want[id] = count - take
    job.held, job.before = id, C_Item.GetItemCount(id)
    C_Timer.After(0.3, takeStep)
end

panel.take = function(want)
    if not panel.taking and next(want) then
        panel.taking = { want = want, from = bankStack, to = require("player-state").emptySlot }
        takeStep()
    end
end

panel.put = function(want)
    if not panel.taking and next(want) then
        panel.taking = { want = want, from = bagStack, to = bankEmpty }
        takeStep()
    end
end

-- One amount of a line: a button that takes that many (or, for the "to bank" column, puts them in).
local function amount(line, put)
    local cell = CreateFrame("Button", nil, line)

    cell:SetSize(AMOUNT, ROW)
    cell.text = label(cell, "GameFontHighlightSmall", "RIGHT", 0, 0)

    cell:SetScript("OnClick", function(self)
        --@debug@
        require("log").print("bank-list", "click", tostring(line.item), tostring(self.count), put and "put" or "take")
        --@end-debug@

        if line.item and self.count > 0 then
            (put and panel.put or panel.take)({ [line.item] = self.count })
        end
    end)

    return cell
end

local function row(index)
    local line, new = ui.row(panel, index, "Button", 2 * PAD + ROW + NAME + 3 * AMOUNT, ROW)

    if new then
        line.least = amount(line)
        line.full = amount(line)
        line.put = amount(line, true)

        -- The name: the smaller amount (the full stock when there is nothing to clear), or what
        -- goes into the bank.
        line:SetScript("OnClick", function(self)
            --@debug@
            require("log").print("bank-list", "click", "name", tostring(self.item))
            --@end-debug@

            if self.item and self.put.count > 0 then
                return panel.put({ [self.item] = self.put.count })
            end

            local count = self.least.count > 0 and self.least.count or self.full.count

            if self.item and count > 0 then
                panel.take({ [self.item] = count })
            end
        end)
    end

    return line
end

local function set(cell, count)
    cell.count = count
    cell.text:SetText(count > 0 and (count .. "x") or "")
end

local function refresh()
    local list, open = {}, bankOpen()

    if open then
        local wanted = {}

        for _, entry in pairs(TrapAurasShort or {}) do
            wanted[entry.id] = true
        end

        local held = inBank(wanted)

        for _, entry in pairs(TrapAurasShort or {}) do
            if held[entry.id] then
                list[#list + 1] = {
                    id = entry.id, least = math.min(entry.least, held[entry.id]), full = math.min(entry.need, held[entry.id]), put = 0,
                }
            end
        end

        -- Too many, in whole items you carry (not charges: see the top).
        for _, entry in pairs(TrapAurasSurplus or {}) do
            local count = (entry.per or 1) == 1 and math.min(entry.extra, C_Item.GetItemCount(entry.id) or 0) or 0

            if count > 0 then
                list[#list + 1] = { id = entry.id, least = 0, full = 0, put = count }
            end
        end
    end

    if #list == 0 then
        panel:Hide()

        return
    end

    ui.sort(list)

    -- The columns with something in them, right to left: to bank, full stock, for town.
    local has = {}

    for _, entry in ipairs(list) do
        for _, key in ipairs({ "least", "full", "put" }) do
            has[key] = has[key] or entry[key] > 0
        end
    end

    local columns, offset = {}, 0

    for _, key in ipairs({ "put", "full", "least" }) do
        if has[key] then
            columns[key], offset = -offset, offset + AMOUNT
        end
    end

    ui.show(panel, list, row, function(line, entry)
        line.item = entry.id

        for _, key in ipairs({ "least", "full", "put" }) do
            set(line[key], entry[key])
            line[key]:SetShown(columns[key] ~= nil)
            line[key]:ClearAllPoints()
            line[key]:SetPoint("RIGHT", line, "RIGHT", columns[key] or 0, 0)
        end
    end)

    -- The name column as wide as the longest name listed (NAME at least), as on the shopping list.
    local width = ui.fit(panel, #list, NAME, ROW + 2 + offset)

    -- Over each column its word, under it a button that moves all of it.
    local y = -PAD - (#list + 1) * ROW

    for _, b in ipairs({ { panel.headLeast, panel.takeLeast, "least", "Clear" }, { panel.headFull, panel.takeFull, "full", "Stock up" },
                         { panel.headPut, panel.takePut, "put", "Bank all" } }) do
        local head, button, x = b[1], b[2], columns[b[3]]

        head:SetShown(x ~= nil)
        button:SetShown(x ~= nil)

        if x then
            head:ClearAllPoints()
            head:SetPoint("TOPRIGHT", panel, "TOPRIGHT", x - PAD, -PAD)
            button.column = b[3]
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", x - PAD, y)
            button.text:SetText(panel.taking and "Moving..." or b[4])
        end
    end

    -- The last line's text is at the top of its row and about 10 high: the padding is from the text.
    panel:SetWidth(width)
    panel:SetHeight(2 * PAD + (#list + 1) * ROW + 10)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", BankFrame, "TOPRIGHT", 4, -12)
    panel:Show()
end

panel.refresh = refresh

for _, button in ipairs({ panel.takeLeast, panel.takeFull, panel.takePut }) do
    button:SetScript("OnClick", function(self)
        --@debug@
        require("log").print("bank-list", "click", "column", self.column)
        --@end-debug@

        local want = {}

        for _, line in ipairs(panel.rows) do
            if line:IsShown() and line.item and line[self.column].count > 0 then
                want[line.item] = line[self.column].count
            end
        end

        (self.column == "put" and panel.put or panel.take)(want)
    end)
end

-- The reminders recount on the same bag events; look on the next frame, when they have.
panel:UnregisterAllEvents()

for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED" }) do
    panel:RegisterEvent(event)
end

panel:SetScript("OnEvent", function()
    C_Timer.After(0, refresh)
end)

-- A changed setting or profile changes what the reminders want (seen in the client: the list kept
-- the old amounts after a profile switch); look again once they have recounted.
require("settings").watch(aura_env.id, function()
    C_Timer.After(0, refresh)
end)

refresh()
