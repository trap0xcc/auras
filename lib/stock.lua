-- The thresholds of a "low on X" reminder, kept in one place (the reminder's settings, see
-- lib/setting-list.lua) and used for the logic, the red colour and the text alike. They are counted in
-- hours of play, from how many you use in an hour, and in whole stacks:
--
--   rate      how many you use in an hour of play
--   urgent    the out-of-town minimum: out of town, show the icon when you have less than this many hours of supply (0: only when you have none, -1: never)
--   supply    the in-town minimum: in town (resting, or at a mailbox, vendor, auction house or bank), show it when you have less than this many hours of supply (same 0 and -1)
--   maximum   hours of supply above which the icon turns red in town (-1: follow the in-town minimum, see below)
--   grace     levels (or skill points) the previous tier still counts (see tiers); true with "Always count lower tiers"
--
-- From these: `critical` (items, the out-of-town minimum: show below it), `town` (items, the in-town
-- minimum: show below it) and `max` (the maximum), the in-town minimum rounded up to whole stacks of
-- the item shown, above which the icon turns red and the extra is the surplus. A `maximum` the
-- player set is rate x maximum hours instead (not scaled by "In-town minimum, times"), never below
-- the in-town minimum, still rounded up to whole stacks. (There is no red maximum while the in-town
-- minimum is off, unless a maximum is set.)
--
-- Each of the three can be given as a number of items instead (`urgentQuantity`, `supplyQuantity`,
-- `maximumQuantity`; below 0, the default, is not set). One that is set is used as typed, in place of
-- its hours: not scaled, and the maximum not rounded to stacks (still never below the in-town minimum).
-- 0 turns a minimum off, as -1 hours does.
return {
    name = "stock",
    dependencies = { "item-info", "player-state", "restock-tip", "single-state", "tiers" },
    init = function(require)
        local items = require("item-info")
        local state = require("single-state")
        local tip = require("restock-tip")
        local M = {}

        -- `max`: the in-town minimum, or the maximum the player set (never below it), in whole
        -- stacks of the item (a stack of 1 until the game has told us the size). Off with the
        -- in-town minimum, unless a maximum is set.
        local function fit(th)
            if not th.rate then
                return
            end

            local stack = th.stack and th.stack > 1 and th.stack or 1

            if th.maximumQuantity >= 0 then
                -- A number of items typed in: used as typed, not rounded to stacks.
                th.max = math.max(th.town, th.maximumQuantity)
            elseif th.maximum < 0 then
                th.max = th.town == 0 and math.huge or math.ceil(th.town / stack) * stack
            else
                th.max = math.ceil(math.max(th.town, math.ceil(th.rate * th.maximum)) / stack) * stack
            end
        end

        -- The thresholds from an aura's config, with defaults for anything missing. `id`: the item that
        -- is counted, when the caller already knows it, so that `max` is in whole stacks of it.
        function M.read(config, id)
            config = config or {}
            local th = { stack = id and items.stack(id) or nil }

            -- "Enabled": a reminder turned off shows nothing and asks for nothing (see M.update).
            th.off = config.enabled == false
            th.rate = tonumber(config.rate) or 2
            th.urgent = tonumber(config.urgent) or 1
            th.supply = tonumber(config.supply) or 4
            -- Below 0 (the default, -1): the maximum follows the in-town minimum.
            th.maximum = tonumber(config.maximum) or -1
            th.grace = tonumber(config.grace) or 6
            -- "Tier to stock", on the reminders that have it (see tiers.stocked); nil elsewhere.
            th.tier = tonumber(config.tier)

            -- "Always count lower tiers": every tier you can use counts (see tiers).
            if config.allTiers == true then
                th.grace = true
            end

            -- 0 hours gives a count of one (the icon shows only when you have none); below 0 (-1)
            -- turns it off, and nothing is ever below 0.
            -- "In-town minimum, times" scales the in-town minimum of every reminder at once (1: as
            -- set), and so the maximum that follows it, but not a maximum the player set.
            th.critical = th.urgent < 0 and 0 or math.max(1, math.ceil(th.rate * th.urgent))
            th.town = th.supply < 0 and 0 or math.max(1, math.ceil(th.rate * th.supply * (tonumber(config.scale) or 1)))

            -- A number of items typed in for a threshold stands in for its hours (below 0, the
            -- default: not set, the hours count). 0 is off, as -1 hours is; "In-town minimum,
            -- times" does not scale a quantity.
            local out, town = tonumber(config.urgentQuantity) or -1, tonumber(config.supplyQuantity) or -1

            -- (For the maximum, 0 is not a number of items to keep: it counts as not set.)
            th.maximumQuantity = tonumber(config.maximumQuantity) or -1
            th.maximumQuantity = th.maximumQuantity >= 1 and math.floor(th.maximumQuantity) or -1
            th.critical = out >= 0 and math.floor(out) or th.critical
            th.town = town >= 0 and math.floor(town) or th.town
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

        -- Whether to show the icon, and whether you are over the maximum (it turns red).
        function M.evaluate(th, count, resting)
            local show = count < th.critical
                or (resting and (count < th.town or count > th.max))

            return show and true or false, count > th.max
        end

        -- The counts that need no reminder, both ends included: "(5-20)" in town, "(3-20)" out of it
        -- (below the critical count it shows); one number when both ends are the same.
        function M.range(th, resting)
            local low = resting and th.town or th.critical

            if th.max == math.huge then
                return "(" .. low .. "+)"
            end

            if low >= th.max then
                return "(" .. low .. ")"
            end

            return "(" .. low .. "-" .. th.max .. ")"
        end

        -- Whether two entries (flat tables of numbers) differ.
        local function differ(a, b)
            if (a == nil) ~= (b == nil) then
                return true
            end

            for key, value in pairs(a or {}) do
                if b[key] ~= value then
                    return true
                end
            end

            for key in pairs(b or {}) do
                if a[key] == nil then
                    return true
                end
            end

            return false
        end

        -- Keep reminder `allstates`'s entry in the shared table `global`: what the reminders are below
        -- their numbers by, for the shopping list beside the auction window (General - Shopping List, in
        -- TrapAurasShort); what is over the maximum (red, in town), for the surplus mail (General -
        -- Surplus Mail, in TrapAurasSurplus); and each one's row of the stock overview
        -- (TrapAurasStock). One entry per reminder, keyed by its state table (a weak key, so a
        -- reminder that goes away takes its entry with it).
        local function list(global, allstates, entry)
            local entries = _G[global]

            if not entries then
                entries = setmetatable({}, { __mode = "k" })
                _G[global] = entries
            end

            -- The stock overview redraws when a row changed, whatever made the reminder count
            -- again (bags, a spell or a recipe learned, a level): it watches this number.
            if global == "TrapAurasStock" and differ(entries[allstates], entry) then
                _G.TrapAurasStockVersion = (_G.TrapAurasStockVersion or 0) + 1
            end

            entries[allstates] = entry
        end

        -- In town, for the reminders (player-state.inTown: not the sleeping bag's rest).
        function M.inTown()
            return require("player-state").inTown()
        end

        -- Hide the reminder (nothing to remind about, or the item cannot be used by you).
        function M.hide(allstates)
            list("TrapAurasShort", allstates, nil)
            list("TrapAurasSurplus", allstates, nil)
            list("TrapAurasStock", allstates, nil)

            return state.hide(allstates)
        end

        -- Whether a mailbox, vendor, auction house or bank window is open. That counts as being in
        -- town: a mailbox or a bank is often a few yards outside the resting area (Gadgetzan), and
        -- there a reminder that went away when you stepped out (and the mail, shopping and bank lists
        -- it feeds) should come back.
        -- One watcher for the pack, kept in the shared table TrapAurasShopping: it looks when such a
        -- window shows or hides (its OnShow and OnHide), when one opens, and every half second while
        -- one is open, and sends TRAP_SHOPPING when that changes, which the reminders listen for.
        -- (The mail-closed event was seen not to arrive, so the windows themselves are looked at.)
        function M.shopping()
            local shared = _G.TrapAurasShopping

            if not shared and CreateFrame then
                shared = { on = false }
                _G.TrapAurasShopping = shared

                -- Only a real frame: ForeverAuras hands aura code a function in place of some
                -- (MailFrame is one; seen in the client: indexing it errored).
                local function visible(frame)
                    return type(frame) == "table" and frame.IsVisible and frame:IsVisible() and true or false
                end

                -- The windows, by name: the auction house's loads only when first opened.
                local NAMES = { "InboxFrame", "SendMailFrame", "MerchantFrame", "AuctionHouseFrame", "AuctionFrame", "BankFrame" }
                local hooked, polling = {}, false
                local look

                -- Each window says when it shows or hides (its OnShow and OnHide, hooked once it
                -- exists), so the reminders hear at once (seen in the client: waiting for a timer,
                -- the lists came and went late).
                local function hook()
                    for _, name in ipairs(NAMES) do
                        local frame = _G[name]

                        if type(frame) == "table" and frame.HookScript and not hooked[name] then
                            hooked[name] = true
                            frame:HookScript("OnShow", function()
                                look()
                            end)
                            -- And again on the next frame: while a window closes, the frames
                            -- inside it can still say they are visible (seen in the client: the
                            -- mail list stayed a quarter second after Esc closed MailFrame, which
                            -- aura code cannot hook, until the next look).
                            frame:HookScript("OnHide", function()
                                look()
                                C_Timer.After(0, look)
                            end)
                        end
                    end
                end

                look = function()
                    hook()

                    local open = false

                    for _, name in ipairs(NAMES) do
                        open = open or visible(_G[name])
                    end

                    if open ~= shared.on then
                        shared.on = open
                        WeakAuras.ScanEvents("TRAP_SHOPPING")
                    end

                    -- Still looked at twice a second while one is open, in case a window hides
                    -- without its OnHide (the mail-closed event was seen not to arrive).
                    if open and not polling then
                        polling = true
                        C_Timer.After(0.5, function()
                            polling = false
                            look()
                        end)
                    end
                end

                local watcher = CreateFrame("Frame")

                for _, event in ipairs({ "MAIL_SHOW", "MERCHANT_SHOW", "AUCTION_HOUSE_SHOW", "BANKFRAME_OPENED" }) do
                    watcher:RegisterEvent(event)
                end

                -- The event comes as the window opens: look on the next frame, when it shows.
                watcher:SetScript("OnEvent", function()
                    C_Timer.After(0, look)
                end)
            end

            return shared and shared.on or false
        end

        -- Keep a trigger state updater's single state current; returns true when it changed. The state
        -- carries `range`, the text under the count ("%range" in the aura's text), so the aura needs no
        -- custom text function. `extra` carries:
        --   itemId  the item the hover tooltip is about (without one the reminder hides)
        --   note    lines under that tooltip (every tier of the line, see tiers.describe)
        --   stack   how many count as one stack, when that is not the item's own stack size
        --   made    true for an item you make yourself: it stays off the shopping list
        function M.update(allstates, th, count, resting, name, icon, extra)
            if th.off then
                return M.hide(allstates)
            end

            -- No item to name: nothing of the line is open to you yet (a mana potion at level 1), so
            -- there is nothing to remind about, and no tooltip could say what the icon means.
            local itemId = extra and extra.itemId

            if not itemId then
                return M.hide(allstates)
            end

            tip.install()

            th.stack = extra.stack or items.stack(itemId) or th.stack
            fit(th)

            resting = resting or M.shopping()

            local show, over = M.evaluate(th, count, resting)
            local want = th.max == math.huge and th.town or th.max
            local need = math.max(0, want - count)

            -- `need` is up to the maximum, which the lists offer whether or not the reminder shows, so a
            -- vendor or the auction house tops up what is not yet low enough to remind about.
            -- The shopping and mail lists count items. A reminder that counts charges (`extra.stack`
            -- says how many one item has: a weapon oil's five) is short of that many fewer items.
            -- Neither list takes what you make yourself (conjured food and water): that is not bought,
            -- and cannot be mailed.
            local per = extra.stack or 1
            -- How many of the item are in the bank, as of the last visit (GetItemCount's second
            -- argument), in whole items counted the way the reminder counts (charges, for an oil). The
            -- shopping list leaves those out; the bank list takes them out.
            local counted, uses = C_Item and C_Item.GetItemCount, extra.stack ~= nil or nil
            local banked = counted and math.floor(math.max(0, (counted(itemId, true, uses) or 0) - (counted(itemId, false, uses) or 0)) / per) or 0

            -- Every reminder's count and lines, shown or not, for the stock overview.
            list("TrapAurasStock", allstates, {
                id = itemId, count = count, critical = th.critical, town = th.town, max = th.max, per = per,
            })

            -- `out`, `town` and `need`: how many more reach the out-of-town minimum, the in-town
            -- minimum and the maximum (0 where already there), the lists' three columns.
            list("TrapAurasShort", allstates, need > 0 and not extra.made and {
                id = itemId, need = math.ceil(need / per), banked = banked,
                out = math.ceil(math.min(math.max(0, th.critical - count), need) / per),
                town = math.ceil(math.min(math.max(0, th.town - count), need) / per),
            } or nil)

            if not show then
                list("TrapAurasSurplus", allstates, nil)

                return state.hide(allstates)
            end

            local tooMany = over and count - th.max or 0

            list("TrapAurasSurplus", allstates, tooMany > 0 and not extra.made
                and { id = itemId, extra = tooMany, per = per } or nil)

            -- A reminder with a "Tier to stock" setting counted its line just now (tiers.last): the
            -- line goes in the state, for its right-click menu (tier-menu).
            local tiers = require("tiers")
            local line = th.tier and tiers.last

            tiers.last = nil

            return state.show(allstates, {
                tierLine = line and line.tiers or false, tierValue = line and line.value or false,
                tierTop = line and line.top or false,
                stacks = count, over = over, resting = resting, name = name or false, icon = icon or false,
                range = M.range(th, resting),
                itemId = itemId, note = extra.note or false,
                need = need, banked = banked,
                -- how many of the count one item is (a weapon oil's five charges), for prices
                per = per,
                -- what the maximum is, for pricing a tier you have not started on
                want = want,
            })
        end
        -- A reminder for items of fixed ids, for a character of at least `level` (nil: any).
        function M.fixed(allstates, config, ids, level)
            local th = M.read(config)

            if level and UnitLevel("player") < level then
                return state.hide(allstates)
            end

            local count, name, icon, id = M.items(ids)

            return M.update(allstates, th, count, M.inTown(), name, icon, { itemId = id })
        end

        return M
    end,
}
