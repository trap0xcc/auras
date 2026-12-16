-- A shopping list beside the auction window: everything the low-item reminders say you are below a
-- number of, each line a click that searches for the item. It is there because the auction window
-- covers the reminders themselves.
--
-- Each line has three amounts, each with what it costs: how many more reach the out-of-town minimum
-- ("To min out"), the in-town minimum ("To min town") and the maximum ("To max"), a dash where you
-- are already there. An item whose reminder is not showing (not low enough yet) is listed too, so a
-- vendor or the auction house tops it up; a column with nothing in it on any line is left out (the
-- maximum always stays). A price nobody knows says "no price" (and a total missing one ends in
-- "+ ?"). With Shift held over a line, its tooltip adds what each amount costs. Clicking one
-- searches for the item with that amount (Auctionator fills its Quantity box with it); clicking the
-- name is the smallest amount there is; clicking a total searches for everything at once. Under
-- the lines are the totals and the gold you have; a sum you cannot afford is red.
--
-- The reminders put how far each is below its numbers in the shared table TrapAurasShort (see
-- stock.update); this aura only shows it. With no reminders installed the list is empty and nothing shows. The aura's own
-- icon is never visible: the panel below is the display, a plain frame that follows the auction window.
--
-- Seen working in the client with Auctionator installed (2026-12-05, the one-amount version).
--
-- Right-click a line to ignore its item here (something the auction house never has, say): it greys
-- out, moves to the bottom, shows no amounts and is left out of the totals and the clicks, until it
-- is right-clicked again. Nothing is ignored by itself. The choice is kept in this aura's
-- aura_env.saved, which ForeverAuras keeps between sessions (seen in the client, 2026-12-08).
--
-- At a vendor the same panel sits beside the merchant window, with only the lines that vendor sells
-- (a reagent vendor: your runes, powder and feathers) at the vendor's price, and a click BUYS that
-- amount instead of searching. A total buys the whole column. Seen in the client (2026-12-06).
local tip, ui = require("restock-tip"), require("item-panel")
-- NAME is the least the name column takes; it grows to the longest name listed.
local ROW, NAME, AMOUNT, PRICE = 18, 100, 108, 76   -- an amount is a count and, right of it, a price
local PAD = ui.pad
local WIDTH = 2 * PAD + ROW + NAME + 3 * AMOUNT
-- The amounts, right to left as they are laid out: the key (the field of a line and of its entry), the
-- heading, and the name the tooltip gives it.
local COLUMNS = {
    { "max", "To max", "To the maximum" },
    { "town", "To min town", "To the in-town minimum" },
    { "out", "To min out", "To the out-of-town minimum" },
}
local panel = TrapAurasShoppingList or CreateFrame("Frame", "TrapAurasShoppingList", UIParent)

local label = ui.label

-- The items ignored on this list (see above), by id.
aura_env.saved = aura_env.saved or {}
aura_env.saved.ignored = aura_env.saved.ignored or {}
panel.ignored = aura_env.saved.ignored

-- Built once (version 8: three amounts).
if panel.built ~= 8 then
    panel.built = 8

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    for _, old in ipairs({ panel.headLeast, panel.headFull, panel.sumLeast, panel.sumFull, panel.sumName, panel.gold, panel.goldName }) do
        old:Hide()
    end

    for _, group in ipairs({ panel.heads or {}, panel.sums or {} }) do
        for _, old in pairs(group) do
            old:Hide()
        end
    end

    panel.rows = {}
    ui.base(panel, WIDTH)

    -- No title: the column headings say what the numbers are.
    if panel.title then
        panel.title:SetText("")
    end

    -- Each heading centred over its column (the count and the price under it), placed by refresh.
    panel.heads = {}

    for _, column in ipairs(COLUMNS) do
        panel.heads[column[1]] = label(panel, "GameFontDisableSmall", "TOP", 0, 0, column[2])
    end

    -- The totals are buttons: a click searches for every item on the list at once, with the
    -- amounts of that column (Auctionator makes one shopping list of them).
    local function total(column)
        local cell = CreateFrame("Button", nil, panel)

        cell:SetSize(AMOUNT, ROW)
        -- At the top of its row, like the "Total" beside it, so the two share a baseline.
        cell.text = label(cell, "GameFontHighlightSmall", "TOPRIGHT", 0, 0)

        cell:SetScript("OnClick", function()
            --@debug@
            require("log").print("shopping-list", "click", "search all", column)
            --@end-debug@

            local wanted = {}

            for _, line in ipairs(panel.rows) do
                if line:IsShown() and line.item and line[column].count > 0 then
                    wanted[#wanted + 1] = { id = line.item, quantity = line[column].count }
                end
            end

            panel.search(wanted)
        end)

        return cell
    end

    panel.sums = {}

    for _, column in ipairs(COLUMNS) do
        panel.sums[column[1]] = total(column[1])
    end

    panel.sumName = label(panel, "GameFontNormalSmall", "TOPLEFT", 0, 0, "Total")
    panel.gold = label(panel, "GameFontHighlightSmall", "TOPRIGHT", 0, 0)
    panel.goldName = label(panel, "GameFontNormalSmall", "TOPLEFT", 0, 0, "You have")

    if panel.total then
        panel.total:SetText("")
    end
end

-- One search at a time: a second one started while Auctionator is still on the first can leave its
-- window waiting, so clicks within two seconds of a search are ignored. `wanted` is a list of
-- { id = , quantity = }.
--
-- At a vendor it buys them instead (see `selling`), and the two seconds keep a double click from
-- buying twice before the bags have been counted again.
local function search(wanted)
    local now = GetTime()

    if #wanted > 0 and now - (panel.searched or 0) >= 2 then
        panel.searched = now

        if panel.selling then
            for _, want in ipairs(wanted) do
                panel.buy(want.id, want.quantity)
            end
        else
            tip.searchAll(wanted)
        end
    end
end

-- What the open vendor sells, by item: its place in the vendor's list, the price of one, how many
-- come in one purchase, the most one purchase may hold, and how many are left (nil: no limit).
-- Nil while no vendor window is open.
local function selling()
    if not (MerchantFrame and MerchantFrame:IsShown() and GetMerchantNumItems) then
        return nil
    end

    local sold = {}

    for index = 1, GetMerchantNumItems() or 0 do
        local id = GetMerchantItemID and GetMerchantItemID(index)
        local price, bundle, left

        if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
            local info = C_MerchantFrame.GetItemInfo(index)

            price, bundle, left = info and info.price, info and info.stackCount, info and info.numAvailable
        elseif GetMerchantItemInfo then
            local _

            _, _, price, bundle, left = GetMerchantItemInfo(index)
        end

        if id and price and not sold[id] then
            bundle = bundle and bundle > 0 and bundle or 1
            sold[id] = {
                index = index, price = price / bundle, bundle = bundle,
                most = GetMerchantItemMaxStack and GetMerchantItemMaxStack(index) or 1,
                left = left and left >= 0 and left or nil,
            }
        end
    end

    return sold
end

-- Buy `count` of an item from the open vendor: in purchases no larger than the vendor allows, or,
-- where it sells several at a time (five waters), enough of those to reach the count.
panel.buy = function(id, count)
    local offer = panel.selling and panel.selling[id]

    if not offer or not BuyMerchantItem then
        return
    end

    if offer.left then
        count = math.min(count, offer.left * offer.bundle)
    end

    if offer.bundle > 1 then
        for _ = 1, math.ceil(count / offer.bundle) do
            BuyMerchantItem(offer.index, 1)
        end

        return
    end

    while count > 0 do
        local n = math.min(count, math.max(1, offer.most))

        BuyMerchantItem(offer.index, n)
        count = count - n
    end
end

panel.search = search

-- The auction window, in either of the forms the game has had, while it is open.
local function auction()
    return (AuctionFrame and AuctionFrame:IsShown() and AuctionFrame)
        or (AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame) or nil
end

-- One of the three amounts of a line: a button that searches for the line's item with its amount
-- (placed by refresh).
local function amount(line)
    local cell = CreateFrame("Button", nil, line)

    cell:SetSize(AMOUNT, ROW)
    -- Two columns, each right-aligned, so the counts line up and so do the prices.
    cell.qty = label(cell, "GameFontHighlightSmall", "RIGHT", -PRICE, 0)
    cell.text = label(cell, "GameFontHighlightSmall", "RIGHT", 0, 0)

    cell:SetScript("OnClick", function(self)
        --@debug@
        require("log").print("shopping-list", "click", tostring(line.item), tostring(self.count))
        --@end-debug@

        if line.item and self.count > 0 then
            search({ { id = line.item, quantity = self.count } })
        end
    end)

    return cell
end

-- Under a line's item tooltip: with Shift, what each of its amounts costs; the right-click.
local function describe(line)
    if not panel.ignored[line.item] then
        if IsShiftKeyDown() then
            for i = #COLUMNS, 1, -1 do
                local count = line[COLUMNS[i][1]].count

                if count > 0 then
                    GameTooltip:AddDoubleLine(COLUMNS[i][3] .. " |cffa0b4ffx" .. count .. "|r",
                        line.price and tip.money(line.price * count) or "no price", 1, 0.82, 0, 1, 1, 1)
                end
            end
        else
            GameTooltip:AddLine("Shift: what these amounts cost", 0.5, 0.5, 0.5)
        end
    end

    GameTooltip:AddLine(panel.ignored[line.item] and "Right-click: track it again"
        or "Right-click: ignore it on this list", 0.4, 0.8, 1)
end

local function row(index)
    local line, new = ui.row(panel, index, "Button", WIDTH, ROW, describe)

    if new then
        for _, column in ipairs(COLUMNS) do
            line[column[1]] = amount(line)
        end

        -- A click on the name is a click on the smallest amount there is. A right-click ignores the item, or stops ignoring it.
        line:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        line:SetScript("OnClick", function(self, button)
            --@debug@
            require("log").print("shopping-list", "click", "name", tostring(self.item), tostring(button))
            --@end-debug@

            if self.item and button == "RightButton" then
                panel.ignored[self.item] = not panel.ignored[self.item] or nil
                panel.refresh()
            elseif self.item and not panel.ignored[self.item] then
                local count = self.out.count > 0 and self.out.count or self.town.count > 0 and self.town.count or self.max.count

                search({ { id = self.item, quantity = count } })
            end
        end)
    end

    return line
end

-- White, or red for a sum that is more than the gold you have.
local function tint(text, cost, gold)
    if cost > gold then
        text:SetTextColor(1, 0.25, 0.25)
    else
        text:SetTextColor(1, 1, 1)
    end
end

-- The count, and what that many cost: "no price" when neither the vendor nor a price addon knows
-- it, and a dash for a count of none (an empty cell on an ignored line). Returns the cost (0 when unknown) and whether it was
-- unknown.
local function priced(cell, count, price, gold, ignored)
    local cost = count > 0 and price and price * count or 0

    cell.count = count
    cell.qty:SetText(count > 0 and (count .. "x") or ignored and "" or "|cff808080-|r")
    cell.text:SetText(count == 0 and "" or price and tip.money(cost) or "|cff808080no price|r")
    tint(cell.text, cost, gold)

    return cost, count > 0 and not price
end

-- A column's total; "+ ?" after it when a price in it is unknown.
local function sum(cell, cost, unknown, gold)
    local text = cost > 0 and tip.money(cost) or ""

    if unknown then
        text = text .. (cost > 0 and " |cff808080+ ?|r" or "|cff808080no price|r")
    end

    cell.text:SetText(text)
    tint(cell.text, cost, gold)
end

local function refresh()
    local sold = selling()
    local window = sold and MerchantFrame or auction()
    local list = {}

    panel.selling = sold

    if window then
        for _, entry in pairs(TrapAurasShort or {}) do
            -- What is in the bank is not to buy; at a vendor, only what it sells.
            local banked = entry.banked or 0

            if entry.need > banked and (not sold or sold[entry.id]) then
                list[#list + 1] = {
                    id = entry.id, max = entry.need - banked, out = math.max(0, entry.out - banked),
                    town = math.max(0, entry.town - banked),
                }
            end
        end
    end

    if #list == 0 then
        panel:Hide()

        return
    end

    -- Ignored items last, each part by name.
    ui.sort(list, function(entry)
        return panel.ignored[entry.id]
    end)

    -- A column of an amount only when something on the list has one there (the maximum always).
    local has = { max = true }

    for _, entry in ipairs(list) do
        for _, key in ipairs({ "out", "town" }) do
            has[key] = has[key] or (entry[key] > 0 and not panel.ignored[entry.id])
        end
    end

    local at, offset = {}, 0

    for _, column in ipairs(COLUMNS) do
        if has[column[1]] then
            at[column[1]], offset = offset, offset + AMOUNT
        end
    end

    local totals = { out = 0, town = 0, max = 0 }
    local unknowns = { out = false, town = false, max = false }
    local gold = GetMoney and GetMoney() or 0

    ui.show(panel, list, row, function(line, entry)
        local price = sold and sold[entry.id].price or tip.price(entry.id)

        price = price and price > 0 and price or nil

        local ignored = panel.ignored[entry.id] or false

        line.price = price

        line.item = entry.id
        line.icon:SetDesaturated(ignored)

        if ignored then
            line.text:SetTextColor(0.5, 0.5, 0.5)
        else
            line.text:SetTextColor(1, 1, 1)
        end

        for _, column in ipairs(COLUMNS) do
            local key = column[1]
            local cell = line[key]

            cell:SetShown(at[key] ~= nil)
            cell:ClearAllPoints()
            cell:SetPoint("RIGHT", line, "RIGHT", -(at[key] or 0), 0)

            local cost, unknown = priced(cell, ignored and 0 or entry[key], price, gold, ignored)

            totals[key], unknowns[key] = totals[key] + cost, unknowns[key] or unknown
        end
    end)

    -- The name column as wide as the longest name listed (and NAME at least); the name starts
    -- ROW + 2 in.
    local width = ui.fit(panel, #list, NAME, ROW + 2 + offset)

    -- The totals, then the gold you have, under the lines.
    local y = -PAD - (#list + 1) * ROW

    for _, s in ipairs({ panel.sumName, panel.goldName, panel.gold }) do
        s:ClearAllPoints()
    end

    panel.sumName:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
    panel.goldName:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - ROW)
    panel.gold:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, y - ROW)
    panel.gold:SetText(tip.money(gold))

    for _, column in ipairs(COLUMNS) do
        local key = column[1]
        local x = at[key]

        panel.heads[key]:SetShown(x ~= nil)
        panel.sums[key]:SetShown(x ~= nil)

        if x then
            panel.heads[key]:ClearAllPoints()
            panel.heads[key]:SetPoint("TOP", panel, "TOPRIGHT", -PAD - x - AMOUNT / 2, -PAD)
            panel.sums[key]:ClearAllPoints()
            panel.sums[key]:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD - x, y)
            sum(panel.sums[key], totals[key], unknowns[key], gold)
        end
    end

    -- The gold line's text is at the top of its row and about 10 high: the padding is from the text.
    panel:SetWidth(width)
    panel:SetHeight(2 * PAD + (#list + 2) * ROW + 10)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", window, "TOPRIGHT", 4, -12)
    panel:Show()
end

panel.refresh = refresh

-- The reminders recount on the same events; look on the next frame, when they have.
panel:UnregisterAllEvents()

for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_MONEY",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "MODIFIER_STATE_CHANGED" }) do
    panel:RegisterEvent(event)
end

panel:SetScript("OnEvent", function(_, event)
    -- Shift pressed or let go over a line: show its tooltip again, with or without the amounts.
    if event == "MODIFIER_STATE_CHANGED" then
        local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()

        if owner and owner.item and owner:GetParent() == panel then
            owner:GetScript("OnEnter")(owner)
        end

        return
    end

    C_Timer.After(0, refresh)
end)

-- A changed setting or profile changes what the reminders want (seen in the client: the list kept
-- the old amounts after a profile switch); look again once they have recounted.
require("settings").watch(aura_env.id, function()
    C_Timer.After(0, refresh)
end)

refresh()
