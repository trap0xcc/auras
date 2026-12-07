-- luacheck: read globals AuctionHouseFrame AuctionFrame TrapAurasShort TrapAurasShoppingList
-- A shopping list beside the auction window: everything the low-item reminders say you are short of,
-- each line a click that searches for the item. It is there because the auction window covers the
-- reminders themselves.
--
-- Each line has two amounts, each with what it costs: the least that makes the reminder go away, and a
-- full stock. Clicking one searches for the item with that amount (Auctionator fills its Quantity box
-- with it); clicking the name is the smaller amount; clicking a total searches for everything at once. Under the lines are the two totals and the gold you have; a sum you cannot afford is red.
--
-- The reminders put what they are short of in the shared table TrapAurasShort (see stock.update); this
-- aura only shows it. With no reminders installed the list is empty and nothing shows. The aura's own
-- icon is never visible: the panel below is the display, a plain frame that follows the auction window.
--
-- Seen working in the client with Auctionator installed (2026-12-05, the one-amount version).
--
-- At a vendor the same panel sits beside the merchant window, with only the lines that vendor sells
-- (a reagent vendor: your runes, powder and feathers) at the vendor's price, and a click BUYS that
-- amount instead of searching. A total buys the whole column. Seen in the client (2026-12-06).
local tip, items = require("restock-tip"), require("item-info")
local ROW, NAME, AMOUNT, PRICE = 18, 170, 125, 88   -- an amount is a count and, right of it, a price
local WIDTH = 12 + ROW + NAME + 2 * AMOUNT
local panel = TrapAurasShoppingList or CreateFrame("Frame", "TrapAurasShoppingList", UIParent)

local label = require("panel").label

-- Built once (version 4: two amounts per line, counts and prices in columns, totals that click).
if panel.built ~= 5 then
    panel.built = 5

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    for _, old in ipairs({ panel.headLeast, panel.headFull, panel.sumLeast, panel.sumFull, panel.sumName, panel.gold, panel.goldName }) do
        old:Hide()
    end

    panel.rows = {}
    require("panel").base(panel, WIDTH)

    -- No title: the column headings say what the numbers are.
    if panel.title then
        panel.title:SetText("")
    end

    panel.headLeast = label(panel, "GameFontDisableSmall", "TOPRIGHT", -6 - AMOUNT, -6, "to clear")
    panel.headFull = label(panel, "GameFontDisableSmall", "TOPRIGHT", -6, -6, "full stock")
    -- The two totals are buttons: a click searches for every item on the list at once, with the
    -- amounts of that column (Auctionator makes one shopping list of them).
    local function total(column)
        local cell = CreateFrame("Button", nil, panel)

        cell:SetSize(AMOUNT, ROW)
        cell.text = label(cell, "GameFontHighlightSmall", "RIGHT", 0, 0)

        cell:SetScript("OnClick", function()
            --@debug@
            require("log").print("shopping-list", "click", "search all", column)
            --@end-debug@

            local wanted = {}

            for _, line in ipairs(panel.rows) do
                if line:IsShown() and line.item then
                    wanted[#wanted + 1] = { id = line.item, quantity = line[column].count }
                end
            end

            panel.search(wanted)
        end)

        return cell
    end

    panel.sumLeast = total("least")
    panel.sumFull = total("full")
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

-- One of the two amounts of a line: a button that searches for the line's item with its amount.
local function amount(line, offset)
    local cell = CreateFrame("Button", nil, line)

    cell:SetSize(AMOUNT, ROW)
    cell:SetPoint("RIGHT", line, "RIGHT", offset, 0)
    -- Two columns, each right-aligned, so the counts line up and so do the prices.
    cell.qty = label(cell, "GameFontHighlightSmall", "RIGHT", -PRICE, 0)
    cell.text = label(cell, "GameFontHighlightSmall", "RIGHT", 0, 0)

    cell:SetScript("OnClick", function(self)
        --@debug@
        require("log").print("shopping-list", "click", tostring(line.item), tostring(self.count))
        --@end-debug@

        if line.item then
            search({ { id = line.item, quantity = self.count } })
        end
    end)

    return cell
end

local function row(index)
    local line = panel.rows[index]

    if not line then
        line = CreateFrame("Button", nil, panel)
        line:SetSize(WIDTH - 12, ROW)
        line:SetPoint("TOPLEFT", 6, -4 - index * ROW)

        line.icon = line:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(ROW - 2, ROW - 2)
        line.icon:SetPoint("LEFT")

        line.text = label(line, "GameFontHighlightSmall", "LEFT", ROW + 2, 0)
        line.least = amount(line, -AMOUNT)
        line.full = amount(line, 0)

        -- A click on the name is a click on the smaller amount.
        line:SetScript("OnClick", function(self)
            --@debug@
            require("log").print("shopping-list", "click", "name", tostring(self.item))
            --@end-debug@

            if self.item then
                search({ { id = self.item, quantity = self.least.count } })
            end
        end)

        line:SetScript("OnEnter", function(self)
            if self.item then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:" .. self.item .. ":0:0:0:0:0:0:0")
                GameTooltip:Show()
            end
        end)

        line:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        panel.rows[index] = line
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

-- The count, and what that many cost when a price addon knows.
local function priced(cell, count, price, gold)
    local cost = price and price > 0 and price * count or nil

    cell.count = count
    cell.qty:SetText(count .. "x")
    cell.text:SetText(cost and tip.money(cost) or "")
    tint(cell.text, cost or 0, gold)

    return cost or 0
end

local function refresh()
    local sold = selling()
    local window = sold and MerchantFrame or auction()
    local list = {}

    panel.selling = sold

    if window then
        for _, entry in pairs(TrapAurasShort or {}) do
            -- At a vendor, only what it sells.
            if not sold or sold[entry.id] then
                list[#list + 1] = entry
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

    local least, full = 0, 0
    local gold = GetMoney and GetMoney() or 0

    for index, entry in ipairs(list) do
        local line = row(index)
        local price = sold and sold[entry.id].price or tip.price(entry.id)

        line.item = entry.id
        line.icon:SetTexture(items.icon(entry.id) or 134400)
        line.text:SetText(items.name(entry.id) or "?")
        least = least + priced(line.least, entry.least or entry.need, price, gold)
        full = full + priced(line.full, entry.need, price, gold)
        line:Show()
    end

    for index = #list + 1, #panel.rows do
        panel.rows[index]:Hide()
    end

    -- The totals, then the gold you have, under the lines.
    local y = -6 - (#list + 1) * ROW

    for _, s in ipairs({ panel.sumName, panel.sumLeast, panel.sumFull, panel.goldName, panel.gold }) do
        s:ClearAllPoints()
    end

    panel.sumName:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, y)
    panel.sumLeast:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6 - AMOUNT, y)
    panel.sumFull:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, y)
    panel.goldName:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, y - ROW)
    panel.gold:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, y - ROW)
    panel.sumLeast.text:SetText(least > 0 and tip.money(least) or "")
    panel.sumFull.text:SetText(full > 0 and tip.money(full) or "")
    tint(panel.sumLeast.text, least, gold)
    tint(panel.sumFull.text, full, gold)
    panel.gold:SetText(tip.money(gold))

    panel:SetHeight(12 + (#list + 3) * ROW)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", window, "TOPRIGHT", 4, -12)
    panel:Show()
end

-- The reminders recount on the same events; look a moment later, when they have.
panel:UnregisterAllEvents()

for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_MONEY",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE" }) do
    panel:RegisterEvent(event)
end

panel:SetScript("OnEvent", function()
    C_Timer.After(0.3, refresh)
end)

refresh()
