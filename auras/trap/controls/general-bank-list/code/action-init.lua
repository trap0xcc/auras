-- A list beside the bank: what the low-item reminders say you are below a number of that is in your
-- bank, with three amounts, as on the shopping list: how many more reach the out-of-town minimum
-- ("To min out"), the in-town minimum ("To min town") and the maximum ("To max"), each no more than
-- the bank holds. Click an amount to take that many into your bags (clicking the name takes the
-- smallest there is). Under each column a button of the same name takes the whole column. A column
-- with nothing in it on any line is left out.
--
-- The other way, a "surplus" column: what the reminders have over the maximum (TrapAurasSurplus, the
-- red icons, and a tool used only in town carried out of it), to put in the bank, with "Bank all"
-- under it. Items with charges (a weapon oil) are left to the surplus mail, which counts copies.
--
-- Items move one stack per step: a whole stack is picked up and put in an empty bag slot; part of a
-- stack is split off into one (as the surplus mail does, seen in the client). The next step waits
-- until the bags show the last one. It stops when everything asked for is in the bags, the bank
-- closes, the bags have no empty slot, or nothing moves after a few tries.
--
-- The reminders put how far each is below its numbers in the shared table TrapAurasShort (see
-- stock.update); this aura only shows it. The aura's own icon is never visible: the panel below is the display.
--
-- Seen in the client (2026-12-08): taking items out of the bank from aura code, both buttons. Which bags
-- are the bank: see bankBags (2026-12-10).
local ui = require("item-panel")
local PAD = ui.pad
local ROW, NAME, AMOUNT = 18, 100, 72
-- The columns, right to left as they are laid out: the key (the field of a line), its heading, and the
-- word on the button under it.
local COLUMNS = {
    { "put", "surplus", "Bank all" },
    { "max", "To max", "To max" },
    { "town", "To min town", "To min town" },
    { "out", "To min out", "To min out" },
}
local WIDTH = 2 * PAD + ROW + NAME + 4 * AMOUNT
local panel = TrapAurasBankList or CreateFrame("Frame", "TrapAurasBankList", UIParent)

local label = ui.label

-- Built once (version 5: three amounts).
if panel.built ~= 5 then
    panel.built = 5

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    for _, old in ipairs({ panel.headLeast, panel.headFull, panel.headPut, panel.takeLeast, panel.takeFull, panel.takePut,
                           panel.takeName }) do
        old:Hide()
    end

    for _, group in ipairs({ panel.heads or {}, panel.takes or {} }) do
        for _, old in pairs(group) do
            old:Hide()
        end
    end

    panel.rows = {}
    ui.base(panel, WIDTH)
    panel.heads, panel.takes = {}, {}

    for _, column in ipairs(COLUMNS) do
        panel.heads[column[1]] = label(panel, "GameFontDisableSmall", "TOPRIGHT", 0, 0, column[2])

        -- A button under each column that moves all of it, in the yellow of a clickable word.
        local button = CreateFrame("Button", nil, panel)

        button:SetSize(AMOUNT, ROW)
        button.text = label(button, "GameFontNormalSmall", "TOPRIGHT", 0, 0)
        panel.takes[column[1]] = button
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
    local line, new = ui.row(panel, index, "Button", WIDTH, ROW)

    if new then
        line.out = amount(line)
        line.town = amount(line)
        line.max = amount(line)
        line.put = amount(line, true)

        -- The name: the smallest amount there is, or what goes into the bank.
        line:SetScript("OnClick", function(self)
            --@debug@
            require("log").print("bank-list", "click", "name", tostring(self.item))
            --@end-debug@

            if self.item and self.put.count > 0 then
                return panel.put({ [self.item] = self.put.count })
            end

            local count = self.out.count > 0 and self.out.count or self.town.count > 0 and self.town.count or self.max.count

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
                    id = entry.id, out = math.min(entry.out, held[entry.id]), town = math.min(entry.town, held[entry.id]),
                    max = math.min(entry.need, held[entry.id]), put = 0,
                }
            end
        end

        -- Over the maximum, in whole items you carry (not charges: see the top).
        for _, entry in pairs(TrapAurasSurplus or {}) do
            local count = (entry.per or 1) == 1 and math.min(entry.extra, C_Item.GetItemCount(entry.id) or 0) or 0

            if count > 0 then
                list[#list + 1] = { id = entry.id, out = 0, town = 0, max = 0, put = count }
            end
        end
    end

    if #list == 0 then
        panel:Hide()

        return
    end

    ui.sort(list)

    -- The columns with something in them, right to left.
    local has = {}

    for _, entry in ipairs(list) do
        for _, column in ipairs(COLUMNS) do
            has[column[1]] = has[column[1]] or entry[column[1]] > 0
        end
    end

    local columns, offset = {}, 0

    for _, column in ipairs(COLUMNS) do
        if has[column[1]] then
            columns[column[1]], offset = -offset, offset + AMOUNT
        end
    end

    ui.show(panel, list, row, function(line, entry)
        line.item = entry.id

        for _, column in ipairs(COLUMNS) do
            local key = column[1]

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

    for _, column in ipairs(COLUMNS) do
        local key = column[1]
        local head, button, x = panel.heads[key], panel.takes[key], columns[key]

        head:SetShown(x ~= nil)
        button:SetShown(x ~= nil)

        if x then
            head:ClearAllPoints()
            head:SetPoint("TOPRIGHT", panel, "TOPRIGHT", x - PAD, -PAD)
            button.column = key
            button:ClearAllPoints()
            button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", x - PAD, y)
            button.text:SetText(panel.taking and "Moving..." or column[3])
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

for _, button in pairs(panel.takes) do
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
