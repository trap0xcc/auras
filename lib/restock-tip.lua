-- A reminder's tooltip also lists every tier of its line, each with its auction price when a price
-- addon knows it. Holding Shift multiplies the price lines by the number you are below the maximum
-- by (the aura's maximum, else its in-town minimum: what topping off takes), the way Shift multiplies
-- by the stack size on an item in your bags: a price addon's "Vendor x1" and "Auction x1" lines
-- become "Vendor x10" and "Auction x10" with the totals (a line with no price yet, "unknown", just
-- gets the new multiplier). If no such lines are there, lines of our own are added.
--
-- Vendor prices come from GetItemInfo. Auction prices come from the Auctionator, TSM or Auctioneer
-- interface if one is installed, and are left out otherwise (seen in the client with Auctionator; the
-- other two are written from their documentation). The tooltip hook is TooltipDataProcessor where it
-- exists, or the OnTooltipSetItem script.
--
-- Shift-click on a reminder's icon puts its item's link in the chat box (M.link). M.search searches the
-- auction house for an item, for the shopping list.
--
-- Auras do not call this directly: stock.update puts `need` and `itemId` in the aura's state,
-- and the one tooltip hook, installed on the first update, reads them from whatever aura (or
-- aura button) owns the tooltip. The hook calls through a shared table so that a newer version
-- of this module replaces the behaviour instead of adding a second hook.
return {
    name = "restock-tip",
    dependencies = { "log", "tiers" },
    init = function(require)
        local M = {}

        -- The state of the aura that owns the tooltip, if it has something to top off.
        local function ownerState(tooltip, any)
            local owner = tooltip.GetOwner and tooltip:GetOwner()

            -- This runs for every item tooltip in the game, whoever owns it; a frame that addons may
            -- not touch cannot be an aura's.
            if not owner or (owner.IsForbidden and owner:IsForbidden()) then
                return nil
            end

            local region = owner.trapRegion or owner
            local state = region and region.state

            if type(state) == "table" and state.itemId and (any or (state.need or 0) > 0) then
                return state
            end

            return nil
        end

        -- GetItemInfo's results for an item, or nothing while the client has not loaded it.
        local function itemInfo(id)
            local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo

            if get then
                return get(id)
            end
        end

        -- Copper per item from an installed price addon, or nil.
        local function auctionPrice(id)
            if Auctionator and Auctionator.API and Auctionator.API.v1
                and Auctionator.API.v1.GetAuctionPriceByItemID then
                return Auctionator.API.v1.GetAuctionPriceByItemID("TrapAuras", id)
            end

            if TSM_API and TSM_API.GetCustomPriceValue then
                return TSM_API.GetCustomPriceValue("DBMarket", "i:" .. id)
            end

            -- Auctioneer prices by item link.
            if AucAdvanced and AucAdvanced.API and AucAdvanced.API.GetMarketValue then
                local _, link = itemInfo(id)

                return link and AucAdvanced.API.GetMarketValue(link) or nil
            end

            return nil
        end

        local function vendorPrice(id)
            local price = select(11, itemInfo(id))

            return price and price > 0 and price or nil
        end

        -- Coins the way a price addon writes them: "1 g 05 s 07 c" with the game's coin icons, left
        -- out where the amount is smaller (35 copper is just "35 c").
        local function coins(copper)
            local gold = math.floor(copper / 10000)
            local silver = math.floor(copper % 10000 / 100)
            local rest = copper % 100
            local out = {}

            if gold > 0 then
                out[#out + 1] = gold .. "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
            end

            if gold > 0 or silver > 0 then
                out[#out + 1] = (gold > 0 and string.format("%02d", silver) or silver)
                    .. "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
            end

            out[#out + 1] = ((gold > 0 or silver > 0) and string.format("%02d", rest) or rest)
                .. "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

            return table.concat(out, " ")
        end

        -- "Vendor x10": the word keeps the line's colour, the multiplier is the light blue a price
        -- addon uses for it.
        local function label(word, need)
            return word .. " |cffa0b4ffx" .. need .. "|r"
        end

        -- Turn the "Vendor" and "Auction" lines a price addon put on the tooltip into totals for
        -- `need` items. Returns whether it found any.
        local function rewrite(tooltip, need, vendor, auction)
            local name = tooltip.GetName and tooltip:GetName() or "GameTooltip"
            local found = false

            for i = 1, tooltip:NumLines() do
                local left, right = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
                local text = left and left:GetText()
                local word = text and text:match("^(%a+)")

                if (word == "Vendor" or word == "Auction") and right then
                    local unit = word == "Vendor" and vendor or auction

                    left:SetText(label(word, need))

                    -- Without a price ("unknown") the line keeps its text, now for the right amount.
                    if unit then
                        right:SetText(coins(unit * need))
                        right:SetTextColor(1, 1, 1)
                    end

                    found = true
                end
            end

            return found
        end

        -- The prices of `need` of item `id` on `tooltip`: a price addon's Vendor and Auction lines
        -- rewritten as totals ("Vendor x7"), or lines of our own when it has none.
        function M.totals(tooltip, id, need)
            local vendor, auction = vendorPrice(id), auctionPrice(id)

            if not rewrite(tooltip, need, vendor, auction) then
                if vendor then
                    tooltip:AddDoubleLine(label("Vendor", need), coins(vendor * need), 1, 0.82, 0, 1, 1, 1)
                end

                if auction then
                    tooltip:AddDoubleLine(label("Auction", need), coins(auction * need), 1, 0.82, 0, 1, 1, 1)
                end
            end

            tooltip:Show()
        end

        -- For the shopping list (General - Shopping List) and the tier menu: a price addon's price of
        -- one item, or nil; and coins as text, the one way the pack writes money (the mail list's
        -- auction sales too).
        M.price, M.money = auctionPrice, coins

        -- Whether the auction house window is open, in either of the forms the game has had.
        local function atAuctionHouse()
            return (AuctionFrame and AuctionFrame.IsShown and AuctionFrame:IsShown())
                or (AuctionHouseFrame and AuctionHouseFrame.IsShown and AuctionHouseFrame:IsShown()) or false
        end

        -- Search the auction house for several items at once: `wanted` is a list of { id = , quantity = }.
        -- Through Auctionator if it is installed (seen working in the client; a quantity fills the
        -- Quantity box of its buy screen, and several items become one shopping list), else the game's
        -- own browse box, which takes one name (the first). For the shopping list beside the auction
        -- window. Every call is checked for first, so a missing one does nothing.
        function M.searchAll(wanted)
            if not atAuctionHouse() then
                return false
            end

            local terms, names = {}, {}

            for _, want in ipairs(wanted) do
                local name = itemInfo(want.id)

                if name then
                    names[#names + 1] = name
                    terms[#terms + 1] = { searchString = name, isExact = true,
                        quantity = want.quantity and want.quantity > 0 and want.quantity or nil }
                end
            end

            if #names == 0 then
                return false
            end

            local auctionator = Auctionator and Auctionator.API and Auctionator.API.v1

            if auctionator and auctionator.MultiSearchAdvanced then
                auctionator.MultiSearchAdvanced("TrapAuras", terms)
            elseif auctionator and auctionator.MultiSearchExact then
                auctionator.MultiSearchExact("TrapAuras", names)
            elseif BrowseName and AuctionFrameBrowse_Search then
                BrowseName:SetText(names[1])
                AuctionFrameBrowse_Search()
            -- The game's newer window is only searched, never driven further: opening its buy screen
            -- from addon code was tried in the client (2026-12-05), and the game then refused the
            -- purchase ("tried to call the protected function StartCommoditiesPurchase").
            elseif AuctionHouseFrame and AuctionHouseFrame.SearchBar and AuctionHouseFrame.SearchBar.SearchBox then
                AuctionHouseFrame.SearchBar.SearchBox:SetText(names[1])

                if AuctionHouseFrame.SearchBar.StartSearch then
                    AuctionHouseFrame.SearchBar:StartSearch()
                end
            else
                return false
            end

            return true
        end

        -- Put item `id`'s link in chat, as a Shift-click on an item in your bags does: into the chat box
        -- that is already open, else into a new one (selected, so it can be copied or sent).
        function M.link(id)
            local name, link = itemInfo(id)

            if not name then
                return false
            end

            local text = link or name
            local box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()

            if box and ChatEdit_InsertLink then
                ChatEdit_InsertLink(text)

                return true
            end

            if ChatFrame_OpenChat then
                ChatFrame_OpenChat(text)
                box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()

                if box and box.HighlightText then
                    box:HighlightText()
                end

                return true
            end

            return false
        end

        -- Shift-click on a reminder's icon links its item in chat (see M.link). The icon is given the
        -- click the first time its tooltip shows, which is before anyone can click it. An icon under
        -- a click button is left alone: the button takes its clicks. A right-click goes to the icon's
        -- `trapRightClick` when it has one (tier-menu): one handler serves both, whichever came first.
        local function clickable(tooltip)
            local owner = tooltip.GetOwner and tooltip:GetOwner()

            if not owner or owner.trapRegion or owner.trapSearch or not owner.SetScript then
                return
            end

            owner.trapSearch = true

            owner:SetScript("OnMouseUp", function(self, button)
                local state = self.state

                --@debug@
                require("log").print("restock-tip", "click", tostring(button), IsShiftKeyDown() and "shift" or "plain",
                    type(state) == "table" and tostring(state.itemId) or "no item")
                --@end-debug@
                if button == "RightButton" and self.trapRightClick then
                    return self.trapRightClick(self)
                end

                -- Shift alone: with Ctrl as well the click belongs to General - Hiding.
                if IsShiftKeyDown() and not IsControlKeyDown() and type(state) == "table" and state.itemId then
                    M.link(state.itemId)
                end
            end)
        end

        -- Add what counts to the tooltip, and the multiplied prices when Shift is down.
        function M.decorate(tooltip)
            local state = ownerState(tooltip, true)

            if not state then
                return
            end

            clickable(tooltip)

            -- Every tier of the line, always (not only with Shift): one line each, with the auction
            -- price of one beside it when a price addon knows it. With Shift the price is for as many
            -- as you are below the maximum by (the maximum is the in-town minimum when none is set; with
            -- none to buy, the whole maximum), so the tiers can be compared by what stocking them would
            -- cost.
            if state.note then
                local shift = IsShiftKeyDown()
                -- (in whole items: a reminder that counts charges says how many one item has)
                local many = math.ceil(((state.need or 0) > 0 and state.need or state.want or 0) / (state.per or 1))

                for line in state.note:gmatch("[^\n]+") do
                    local text, id = line:match("^(.-)\t(%d+)$")
                    local price = id and auctionPrice(tonumber(id))

                    if not price or price <= 0 then
                        tooltip:AddLine(text or line, 0.7, 0.7, 0.7)
                    elseif shift and many > 0 then
                        tooltip:AddDoubleLine(text, coins(price * many) .. " |cffa0b4ffx" .. many .. "|r", 0.7, 0.7, 0.7, 1, 1, 1)
                    else
                        tooltip:AddDoubleLine(text, coins(price), 0.7, 0.7, 0.7, 1, 1, 1)
                    end
                end

                -- What waits in the bank (as of the last visit), which the shopping list leaves out.
                if (state.banked or 0) > 0 then
                    tooltip:AddLine(state.banked .. " in the bank", 0.4, 0.8, 1)
                end

                -- A reminder with a "Tier to stock" setting takes a right-click for it, any item
                -- reminder one to turn it off, and one with a kind to choose has that in the same
                -- menu (tier-menu).
                local owner = tooltip.GetOwner and tooltip:GetOwner()
                local region = owner and (owner.trapRegion or owner)
                local off = region and region.trapTurnOff

                -- A tier to choose only while more than one is open (tier-menu shows none otherwise).
                local tiers = require("tiers")
                local choose = state.tierLine
                    and tiers.choiceTier(state.tierLine, state.tierValue, 1) ~= tiers.choiceTier(state.tierLine, state.tierValue, 2)

                local kind = region and region.trapKindName

                if choose or kind then
                    tooltip:AddLine("Right-click: " .. (choose and "pick the tier to stock" or "choose " .. kind:lower())
                        .. (choose and kind and (", " .. kind:lower()) or "") .. (off and ", or turn it off" or ""), 0.3, 0.75, 1)
                elseif off then
                    tooltip:AddLine("Right-click: turn this item reminder off", 0.3, 0.75, 1)
                end

                -- Hiding for a while (General - Hiding), while its switch is there.
                if _G.TrapAurasSwitch then
                    tooltip:AddLine("Ctrl+Shift+click: hide for a while", 0.3, 0.75, 1)
                end


                -- secure-button and tier-menu skip their own hint lines then.
                _G.TrapAurasHinted = true

                tooltip:Show()
            end

            -- An item with several uses (a weapon oil has five charges): what one use costs, since
            -- the price addon's line is for the whole item.
            if (state.charges or 0) > 1 then
                local price = auctionPrice(state.itemId)

                if price and price > 0 then
                    tooltip:AddDoubleLine("Auction, per charge |cffa0b4ff(" .. state.charges .. ")|r",
                        coins(math.floor(price / state.charges + 0.5)), 1, 0.82, 0, 1, 1, 1)
                    tooltip:Show()
                end
            end

            if not IsShiftKeyDown() or (state.need or 0) <= 0 then
                return
            end

            local need, id = math.ceil(state.need / (state.per or 1)), state.itemId

            -- The price addon's lines may be added after this runs, so look after everything has.
            local function apply()
                if not ownerState(tooltip) then
                    tooltip:Show()

                    return
                end

                M.totals(tooltip, id, need)
            end

            if C_Timer and C_Timer.After then
                C_Timer.After(0, apply)
            else
                apply()
            end
        end

        -- Hook the item tooltip once and redraw it when Shift changes while it is up.
        function M.install()
            -- Nothing to hook outside the game.
            if type(CreateFrame) ~= "function" or not GameTooltip then
                return
            end

            local shared = _G.TrapAurasRestockTip

            if shared then
                shared.decorate = M.decorate

                return
            end

            shared = { decorate = M.decorate }
            _G.TrapAurasRestockTip = shared

            local function decorate(tooltip)
                shared.decorate(tooltip or GameTooltip)
            end

            if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
                TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, decorate)
            elseif GameTooltip and GameTooltip.HookScript then
                GameTooltip:HookScript("OnTooltipSetItem", decorate)
            end

            local frame = CreateFrame("Frame")

            frame:RegisterEvent("MODIFIER_STATE_CHANGED")
            frame:SetScript("OnEvent", function()
                if GameTooltip:IsShown() and ownerState(GameTooltip) then
                    local _, link = GameTooltip:GetItem()

                    if link then
                        GameTooltip:SetHyperlink(link)
                    end
                end
            end)
        end

        return M
    end,
}
