-- luacheck: globals _G
-- luacheck: read globals AuctionHouseFrame AuctionFrame SendMailFrame
-- The thresholds of a "low on X" reminder, kept in one place (the aura's own config, shown in its
-- Custom Options tab) and used for the logic, the red colour and the text alike. They are counted in
-- hours of play, from how many you use in an hour, and in whole stacks:
--
--   rate      how many you use in an hour of play
--   urgent    out of town, show the icon when you have this many hours of supply or less (0: only when you have none, -1: never)
--   supply    in town (resting), show it when you have less than this many hours of supply (0: only when you have none, -1: never)
--   grace     levels (or skill points) the previous tier still counts (see tiers); true with "Always count lower tiers"
--
-- From these: `critical` (items, show at or below), `town` (items, show below) and `max`, the town
-- stock rounded up to whole stacks of the item shown, above which the icon turns red (there is no
-- red maximum while the in-town warning is off).
return {
    name = "stock",
    dependencies = { "item-info", "restock-tip", "single-state" },
    init = function(require)
        local items = require("item-info")
        local state = require("single-state")
        local tip = require("restock-tip")
        local M = {}

        -- `max`: the town stock in whole stacks of the item (a stack of 1 until the game has told us the
        -- size). Off with the in-town warning.
        local function fit(th)
            if not th.rate then
                return
            end

            local stack = th.stack and th.stack > 1 and th.stack or 1

            th.max = th.supply < 0 and math.huge or math.ceil(th.town / stack) * stack
        end

        -- The thresholds from an aura's config, with defaults for anything missing. `id`: the item that
        -- is counted, when the caller already knows it, so that `max` is in whole stacks of it.
        function M.read(config, id)
            local th = { stack = id and items.stack(id) or nil }

            -- Option groups (and groups inside groups) keep their values a level down; read them as if they
            -- were at the top.
            local flat = {}

            local function lift(from)
                for name, value in pairs(from or {}) do
                    if type(value) == "table" then
                        lift(value)
                    else
                        flat[name] = value
                    end
                end
            end

            lift(config)
            config = flat

            th.rate = tonumber(config.rate) or 2
            th.urgent = tonumber(config.urgent) or 1
            th.supply = tonumber(config.supply) or 4
            th.grace = tonumber(config.grace) or 6
            -- "Tier to stock", on the reminders that have it (see tiers.stocked); nil elsewhere.
            th.tier = tonumber(config.tier)

            -- "Always count lower tiers": every tier you can use counts (see tiers).
            if config.allTiers == true then
                th.grace = true
            end

            -- 0 hours warns only when you have none; below 0 (-1) turns that warning off. Nothing is
            -- ever at or below -1, or below 0.
            th.critical = th.urgent < 0 and -1 or math.ceil(th.rate * th.urgent)
            th.town = th.supply < 0 and 0 or math.max(1, math.ceil(th.rate * th.supply))
            fit(th)

            return th
        end

        -- Total of several item ids, plus the first one's name and icon (nil while the game has not
        -- loaded it).
        function M.items(ids)
            local total = 0

            for _, id in ipairs(ids) do
                total = total + (C_Item.GetItemCount(id) or 0)
            end

            return total, items.name(ids[1]), items.icon(ids[1]), ids[1]
        end

        -- Whether to show the icon, and whether you have too many (it turns red).
        function M.evaluate(th, count, resting)
            local show = count <= th.critical
                or (resting and (count < th.town or count > th.max))

            return show and true or false, count > th.max
        end

        -- The counts that need no reminder, both ends included: "(5-20)" in town, "(3-20)" out of it
        -- (at the critical count it shows); one number when both ends are the same.
        function M.range(th, resting)
            local low = resting and th.town or th.critical + 1

            if th.max == math.huge then
                return "(" .. low .. "+)"
            end

            if low >= th.max then
                return "(" .. low .. ")"
            end

            return "(" .. low .. "-" .. th.max .. ")"
        end

        -- Hide the reminder (nothing to remind about, or the item cannot be used by you).
        -- What every reminder is short of, for the shopping list beside the auction window (General -
        -- Shopping List): one entry per reminder that is showing and short, keyed by its state table
        -- (a weak key, so a reminder that goes away takes its entry with it).
        local function short(allstates, entry)
            local list = _G.TrapAurasShort

            if not list then
                list = setmetatable({}, { __mode = "k" })
                _G.TrapAurasShort = list
            end

            list[allstates] = entry
        end

        -- The other way round: what a reminder has too many of (it is red, in town), for the surplus
        -- mail (General - Surplus Mail). Same shape and keying.
        local function surplus(allstates, entry)
            local list = _G.TrapAurasSurplus

            if not list then
                list = setmetatable({}, { __mode = "k" })
                _G.TrapAurasSurplus = list
            end

            list[allstates] = entry
        end

        function M.hide(allstates)
            short(allstates, nil)
            surplus(allstates, nil)

            return state.hide(allstates)
        end

        -- Keep a trigger state updater's single state current; returns true when it changed. The state
        -- carries `range`, the text under the count ("%range" in the aura's text), so the aura needs no
        -- custom text function. `extra` may carry:
        --   itemId  the hover tooltip is then that item's own tooltip
        --   note    lines under that tooltip (every tier of the line, see tiers.describe)
        --   stack   how many count as one stack, when that is not the item's own stack size
        --   made    true for an item you make yourself: it stays off the shopping list
        -- Whether a mailbox, vendor or auction house window is open. That counts as being in town: a
        -- mailbox is often a few yards outside the resting area, and there a reminder that went
        -- away when you stepped out (and the mail and shopping lists it feeds) should come back.
        -- One watcher for the pack, kept in the shared table TrapAurasShopping: it looks when such a
        -- window opens and then every half second while one is open, and sends TRAP_SHOPPING when
        -- that changes, which the reminders listen for. (The mail-closed event was seen not to
        -- arrive, so the windows themselves are looked at.)
        function M.shopping()
            local shared = _G.TrapAurasShopping

            if not shared and CreateFrame then
                shared = { on = false }
                _G.TrapAurasShopping = shared

                local function visible(frame)
                    return frame and frame.IsVisible and frame:IsVisible() and true or false
                end

                local function look()
                    local open = visible(InboxFrame) or visible(SendMailFrame) or visible(MerchantFrame)
                        or visible(AuctionHouseFrame) or visible(AuctionFrame)

                    if open ~= shared.on then
                        shared.on = open
                        WeakAuras.ScanEvents("TRAP_SHOPPING")
                    end

                    if open then
                        C_Timer.After(0.5, look)
                    end
                end

                local watcher = CreateFrame("Frame")

                for _, event in ipairs({ "MAIL_SHOW", "MERCHANT_SHOW", "AUCTION_HOUSE_SHOW" }) do
                    watcher:RegisterEvent(event)
                end

                watcher:SetScript("OnEvent", function()
                    C_Timer.After(0.2, look)
                end)
            end

            return shared and shared.on or false
        end

        function M.update(allstates, th, count, resting, name, icon, extra)
            -- No item to name: nothing of the line is open to you yet (a mana potion at level 1), so
            -- there is nothing to remind about, and no tooltip could say what the icon means.
            if not (extra and extra.itemId) then
                return M.hide(allstates)
            end

            tip.install()

            th.stack = extra and (extra.stack or extra.itemId and items.stack(extra.itemId)) or th.stack
            fit(th)

            resting = resting or M.shopping()

            local show, over = M.evaluate(th, count, resting)

            if not show then
                return M.hide(allstates)
            end

            local need = math.max(0, (th.max == math.huge and th.town or th.max) - count)
            local itemId = extra and extra.itemId

            -- `least` is what it takes for the reminder to go away where you are (up to the town stock
            -- in town, past the warning level elsewhere); `need` is a full stock.
            local least = math.max(1, (resting and th.town or th.critical + 1) - count)

            -- Not what you make yourself (conjured food and water): that is not bought.
            -- The shopping and mail lists count items. A reminder that counts charges (`extra.stack`
            -- says how many one item has: a weapon oil's five) is short of that many fewer items.
            local per = extra and extra.stack or 1

            short(allstates, itemId and need > 0 and not extra.made and {
                id = itemId, need = math.ceil(need / per), least = math.ceil(math.min(least, need) / per),
            } or nil)

            -- Too many: how far above the most you want (never what you make yourself, which cannot
            -- be mailed).
            -- `extra` is in the reminder's own count; `per` says how many of that one item is (a weapon
            -- oil's five charges), so the surplus mail can pick whole items that add up to it.
            local tooMany = over and th.max ~= math.huge and count - th.max or 0

            surplus(allstates, itemId and tooMany > 0 and not extra.made and { id = itemId, extra = tooMany, per = per } or nil)

            return state.show(allstates, {
                stacks = count, over = over, resting = resting, name = name or false, icon = icon or false,
                range = M.range(th, resting),
                itemId = extra and extra.itemId or false, note = extra and extra.note or false,
                need = need,
                -- how many of the count one item is (a weapon oil's five charges), for prices
                per = per,
                -- what a full town stock is, for pricing a tier you have not started on
                want = th.max == math.huge and th.town or th.max,
            })
        end

        -- A reminder for items of fixed ids, for a character of at least `level` (nil: any).
        function M.fixed(allstates, config, ids, level)
            local th = M.read(config)

            if level and UnitLevel("player") < level then
                return state.hide(allstates)
            end

            local count, name, icon, id = M.items(ids)

            return M.update(allstates, th, count, IsResting(), name, icon, { itemId = id })
        end

        return M
    end,
}
