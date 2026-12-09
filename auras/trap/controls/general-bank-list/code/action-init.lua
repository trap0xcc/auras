-- A list beside the bank: what the low-item reminders say you are short of that is in your bank, with
-- two amounts, as on the shopping list: the least that makes the reminder go away, and a full stock,
-- each no more than the bank holds. Click an amount to take that many into your bags (clicking the
-- name takes the smaller one). Under each column a button takes the whole column: "Clear" and
-- "Stock up". The "to clear" column is left out when nothing listed has an amount there.
--
-- Items move one stack per step: a whole stack is picked up and put in an empty bag slot; part of a
-- stack is split off into one (as the surplus mail does, seen in the client). The next step waits
-- until the bags show the last one. It stops when everything asked for is in the bags, the bank
-- closes, the bags have no empty slot, or nothing moves after a few tries.
--
-- The reminders put what they are short of in the shared table TrapAurasShort (see stock.update); this
-- aura only shows it. The aura's own icon is never visible: the panel below is the display.
--
-- Seen in the client (2026-12-08): the bank's bag numbers (the bank itself is -1, its bags follow the
-- equipped ones) and taking items out of it from aura code, both buttons.
local items = require("item-info")
local PAD = require("panel").pad
local ROW, NAME, AMOUNT = 18, 100, 70
local panel = TrapAurasBankList or CreateFrame("Frame", "TrapAurasBankList", UIParent)

local label = require("panel").label

-- Built once (version 3: a short word under each column, no totals).
if panel.built ~= 3 then
    panel.built = 3

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    for _, old in ipairs({ panel.headLeast, panel.headFull, panel.takeLeast, panel.takeFull, panel.takeName }) do
        old:Hide()
    end

    panel.rows = {}
    require("panel").base(panel, 2 * PAD + ROW + NAME + 2 * AMOUNT)

    panel.headLeast = label(panel, "GameFontDisableSmall", "TOPRIGHT", -PAD - AMOUNT, -PAD, "to clear")
    panel.headFull = label(panel, "GameFontDisableSmall", "TOPRIGHT", -PAD, -PAD, "full stock")

    -- A button under each column that takes all of it, in the yellow of a clickable word.
    for _, name in ipairs({ "takeLeast", "takeFull" }) do
        local button = CreateFrame("Button", nil, panel)

        button:SetSize(AMOUNT, ROW)
        button.text = label(button, "GameFontNormalSmall", "TOPRIGHT", 0, 0)
        panel[name] = button
    end
end

-- The bank and its bags: the bank itself, then the bags after the ones you wear.
local function bankBags()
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

-- An empty slot in the bags you wear, or nil.
local function emptySlot()
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for where = 1, C_Container.GetContainerNumSlots(bag) or 0 do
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

-- Take `want` (item id to how many) out of the bank: see the top of this file.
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
        bag, where, size = bankStack(id)
    end

    local toBag, toSlot = emptySlot()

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
        panel.taking = { want = want }
        takeStep()
    end
end

-- One amount of a line: a button that takes that many.
local function amount(line, offset)
    local cell = CreateFrame("Button", nil, line)

    cell:SetSize(AMOUNT, ROW)
    cell:SetPoint("RIGHT", line, "RIGHT", offset, 0)
    cell.text = label(cell, "GameFontHighlightSmall", "RIGHT", 0, 0)

    cell:SetScript("OnClick", function(self)
        --@debug@
        require("log").print("bank-list", "click", tostring(line.item), tostring(self.count))
        --@end-debug@

        if line.item and self.count > 0 then
            panel.take({ [line.item] = self.count })
        end
    end)

    return cell
end

local function row(index)
    local line, new = require("panel").row(panel, index, "Button", 2 * PAD + ROW + NAME + 2 * AMOUNT, ROW)

    if new then
        line.least = amount(line, -AMOUNT)
        line.full = amount(line, 0)

        -- The name: the smaller amount (the full stock when there is nothing to clear).
        line:SetScript("OnClick", function(self)
            --@debug@
            require("log").print("bank-list", "click", "name", tostring(self.item))
            --@end-debug@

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
                    id = entry.id, least = math.min(entry.least, held[entry.id]), full = math.min(entry.need, held[entry.id]),
                }
            end
        end
    end

    if #list == 0 then
        panel:Hide()

        return
    end

    table.sort(list, function(a, b)
        local x, y = items.name(a.id) or "", items.name(b.id) or ""

        if x ~= y then
            return x < y
        end

        return a.id < b.id
    end)

    local clearing = false

    for _, entry in ipairs(list) do
        clearing = clearing or entry.least > 0
    end

    for index, entry in ipairs(list) do
        local line = row(index)

        line.item = entry.id
        line.icon:SetTexture(items.icon(entry.id) or 134400)
        line.text:SetText(items.name(entry.id) or "?")
        set(line.least, entry.least)
        set(line.full, entry.full)
        line.least:SetShown(clearing)
        line:Show()
    end

    for index = #list + 1, #panel.rows do
        panel.rows[index]:Hide()
    end

    -- The name column as wide as the longest name listed (NAME at least), as on the shopping list.
    local names = NAME

    for index = 1, #list do
        names = math.max(names, math.ceil(panel.rows[index].text:GetStringWidth()) + 6)
    end

    local width = 2 * PAD + ROW + 2 + names + (clearing and 2 or 1) * AMOUNT

    for index = 1, #list do
        panel.rows[index]:SetWidth(width - 2 * PAD)
    end

    panel.headLeast:SetShown(clearing)

    -- Under the list, a button in each column that takes all of it ("to clear" only when there is
    -- something to clear).
    local y = -PAD - (#list + 1) * ROW

    for _, b in ipairs({ { panel.takeLeast, "least", -PAD - AMOUNT, "Clear" }, { panel.takeFull, "full", -PAD, "Stock up" } }) do
        local button = b[1]

        button.column = b[2]
        button:SetShown(b[2] == "full" or clearing)
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", b[3], y)
        button.text:SetText(panel.taking and "Taking..." or b[4])
    end

    -- The last line's text is at the top of its row and about 10 high: the padding is from the text.
    panel:SetWidth(width)
    panel:SetHeight(2 * PAD + (#list + 1) * ROW + 10)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", BankFrame, "TOPRIGHT", 4, -12)
    panel:Show()
end

panel.refresh = refresh

for _, button in ipairs({ panel.takeLeast, panel.takeFull }) do
    button:SetScript("OnClick", function(self)
        --@debug@
        require("log").print("bank-list", "click", "take column", self.column)
        --@end-debug@

        local want = {}

        for _, line in ipairs(panel.rows) do
            if line:IsShown() and line.item and line[self.column].count > 0 then
                want[line.item] = line[self.column].count
            end
        end

        panel.take(want)
    end)
end

-- The reminders recount on the same bag events; look a moment later, when they have.
panel:UnregisterAllEvents()

for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED" }) do
    panel:RegisterEvent(event)
end

panel:SetScript("OnEvent", function()
    C_Timer.After(0.3, refresh)
end)

-- A changed setting or profile changes what the reminders want (seen in the client: the list kept
-- the old amounts after a profile switch); look again once they have recounted.
require("settings").watch(aura_env.id, function()
    C_Timer.After(0.3, refresh)
end)

refresh()
