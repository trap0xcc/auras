-- luacheck: read globals TrapAurasShort TrapAurasMailList
-- A list beside the mailbox: what the low-item reminders say you are short of that is sitting in your
-- mail (auction purchases arrive there), with how many are in the mail and how many you are short.
--
-- Click a line to take that item out of the mail: its stacks, one at a time, until you are no longer
-- short of it (a stack cannot be split, so the last one may take you over). "Take all" does the same
-- for every line. Mail that asks for payment (cash on delivery) is never counted or opened.
--
-- Under them is one button: collect the gold from every "auction successful" mail (the mails the
-- auction house sends when something of yours sold; the game marks them with a seller's invoice, so
-- no mail subject is read). It takes the money of one such mail, waits a moment, and goes on to the
-- next until none is left or the mailbox closes. Nothing else is taken or deleted.
--
-- The reminders put what they are short of in the shared table TrapAurasShort (see stock.update); this
-- aura only shows it. The aura's own icon is never visible: the panel below is the display. The mail
-- window itself is not available to aura code (ForeverAuras blocks it), so the panel follows the inbox
-- frame inside it and goes by the game's "mail opened" and "mail closed" events.
--
-- The list was seen working in the client (2026-12-05). Taking items and collecting gold are NOT
-- VERIFIED IN THE CLIENT.
local items = require("item-info")
local ROW, NAME, NUMBER = 18, 190, 70
local WIDTH = 12 + ROW + NAME + 2 * NUMBER
local panel = TrapAurasMailList or CreateFrame("Frame", "TrapAurasMailList", UIParent)

local label = require("panel").label

if panel.built ~= 2 then
    panel.built = 2

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    panel.rows = {}
    require("panel").base(panel, WIDTH)

    panel.headMail = label(panel, "GameFontDisableSmall", "TOPRIGHT", -6 - NUMBER, -6, "in mail")
    panel.headShort = label(panel, "GameFontDisableSmall", "TOPRIGHT", -6, -6, "short of")

    panel.sales = CreateFrame("Button", nil, panel)
    panel.sales:SetSize(WIDTH - 12, ROW)
    panel.sales.text = label(panel.sales, "GameFontNormalSmall", "LEFT", 0, 0)

    panel.all = CreateFrame("Button", nil, panel)
    panel.all:SetSize(WIDTH - 12, ROW)
    panel.all.text = label(panel.all, "GameFontNormalSmall", "LEFT", 0, 0, "Take all of these")
end

-- "12g 34s 56c"
local function money(copper)
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100

    return (gold > 0 and (gold .. "g ") or "") .. ((gold > 0 or silver > 0) and (silver .. "s ") or "") .. rest .. "c"
end

-- The "auction successful" mails that still hold money: how many, how much, and the last of them
-- (taking from the end leaves the positions of the others alone).
local function sales()
    local count, total, last = 0, 0, nil

    for mail = 1, (GetInboxNumItems()) or 0 do
        local _, _, _, _, coins = GetInboxHeaderInfo(mail)
        local kind = GetInboxInvoiceInfo and GetInboxInvoiceInfo(mail)

        if kind == "seller" and coins and coins > 0 then
            count, total, last = count + 1, total + coins, mail
        end
    end

    return count, total, last
end

local function row(index)
    local line = panel.rows[index]

    if not line then
        line = CreateFrame("Button", nil, panel)
        line:SetSize(WIDTH - 12, ROW)
        line:SetPoint("TOPLEFT", 6, -4 - index * ROW)

        line:SetScript("OnClick", function(self)
            --@debug@
            require("log").print("mail-list", "click", "take", tostring(self.item))
            --@end-debug@

            if self.item then
                panel.take({ [self.item] = self.need })
            end
        end)

        line.icon = line:CreateTexture(nil, "ARTWORK")
        line.icon:SetSize(ROW - 2, ROW - 2)
        line.icon:SetPoint("LEFT")

        line.text = label(line, "GameFontHighlightSmall", "LEFT", ROW + 2, 0)
        line.mail = label(line, "GameFontHighlightSmall", "RIGHT", -NUMBER, 0)
        line.short = label(line, "GameFontHighlightSmall", "RIGHT", 0, 0)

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

-- How many of each wanted item are attached to mail that costs nothing to open.
local function inMail(wanted)
    local found = {}

    for mail = 1, (GetInboxNumItems()) or 0 do
        -- packageIcon, stationeryIcon, sender, subject, money, cashOnDelivery, ...
        local _, _, _, _, _, cod = GetInboxHeaderInfo(mail)

        if not cod or cod <= 0 then
            for slot = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
                -- name, itemID, texture, count, ...
                local _, id, _, count = GetInboxItem(mail, slot)

                if id and wanted[id] then
                    found[id] = (found[id] or 0) + (count or 1)
                end
            end
        end
    end

    return found
end

-- Whether the mailbox is open on its inbox. The game's "mail closed" event was seen not to arrive in
-- the client, so the inbox frame's own visibility decides whenever that frame exists.
local function mailOpen()
    if InboxFrame and InboxFrame.IsVisible then
        return InboxFrame:IsVisible() and true or false
    end

    return panel.open == true
end

local function refresh()
    local list = {}

    panel.open = mailOpen()

    if panel.open then
        local wanted = {}

        for _, entry in pairs(TrapAurasShort or {}) do
            wanted[entry.id] = entry.need
        end

        for id, count in pairs(inMail(wanted)) do
            list[#list + 1] = { id = id, mail = count, short = wanted[id] }
        end
    end

    local sold, gold = 0, 0

    if panel.open then
        sold, gold = sales()
    end

    if #list == 0 and sold == 0 then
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

    for index, entry in ipairs(list) do
        local line = row(index)

        line.item, line.need = entry.id, entry.short
        line.icon:SetTexture(items.icon(entry.id) or 134400)
        line.text:SetText(items.name(entry.id) or "?")
        line.mail:SetText(entry.mail .. "x")
        line.short:SetText(entry.short .. "x")
        line:Show()
    end

    for index = #list + 1, #panel.rows do
        panel.rows[index]:Hide()
    end

    -- The headings only when there are item lines; the button for the sales under them.
    local lines = #list > 0 and #list + 1 or 0

    if #list > 0 then
        panel.headMail:Show()
        panel.headShort:Show()
    else
        panel.headMail:Hide()
        panel.headShort:Hide()
    end

    -- "Take all" when there is more than one line to take.
    if #list > 1 then
        panel.all:ClearAllPoints()
        panel.all:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6 - lines * ROW)
        panel.all:Show()
        lines = lines + 1
    else
        panel.all:Hide()
    end

    if sold > 0 then
        panel.sales:ClearAllPoints()
        panel.sales:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6 - lines * ROW)
        panel.sales.text:SetText((panel.collecting and "Collecting " or "Collect ") .. sold .. (sold == 1 and " auction sale: " or " auction sales: ") .. money(gold))
        panel.sales:Show()
        lines = lines + 1
    else
        panel.sales:Hide()
    end

    panel:SetHeight(12 + lines * ROW)
    panel:ClearAllPoints()

    if InboxFrame then
        panel:SetPoint("TOPLEFT", InboxFrame, "TOPRIGHT", 4, -12)
    else
        panel:SetPoint("LEFT", UIParent, "LEFT", 400, 100)
    end

    panel:Show()
end

-- Take the money of one sale, then look again a moment later; stop when none is left, the mailbox
-- closed, or the same amount is still there after a few tries (the game did not let us).
local function collect()
    local count, total, last = sales()

    if not panel.open or count == 0 or (panel.stuck or 0) >= 3 then
        panel.collecting, panel.stuck, panel.before = false, nil, nil
        refresh()

        return
    end

    panel.stuck = panel.before == total and (panel.stuck or 0) + 1 or 0
    panel.before = total
    TakeInboxMoney(last)
    C_Timer.After(0.5, collect)
end

-- Take wanted items out of the mail. `short` maps an item id to how many you are short of it. One
-- attachment (a whole stack) per step, from the last mail back, until each item's shortfall is covered,
-- none is left, the mailbox closes, or nothing moves after a few tries (full bags, or the game did not
-- let us). How much came out is read from the mail itself, not assumed.
--
-- After each take the next waits until the mail shows it gone: the inbox is updated a moment after
-- the take, and a step that looked before then counted nothing taken and took another stack, and
-- another (seen in the client 2026-12-06: every small stack of feathers came out, far past the
-- shortfall).
local function takeStep()
    local job = panel.taking

    if not job then
        return
    end

    local now = inMail(job.short)
    local total, target = 0, nil

    for _, count in pairs(now) do
        total = total + count
    end

    -- The last take has not shown up in the mail yet: look again a moment later (and give up after
    -- a few seconds, as when the game did not let us).
    if job.waiting and total == job.before and panel.open then
        job.waited = (job.waited or 0) + 1

        if job.waited < 8 then
            C_Timer.After(0.5, takeStep)

            return
        end
    end

    job.waiting, job.waited = nil, nil

    if panel.open and (job.stuck or 0) < 3 then
        for mail = (GetInboxNumItems()) or 0, 1, -1 do
            local _, _, _, _, _, cod = GetInboxHeaderInfo(mail)

            if not target and (not cod or cod <= 0) then
                for slot = 1, ATTACHMENTS_MAX_RECEIVE or 16 do
                    local _, id = GetInboxItem(mail, slot)
                    local taken = id and job.start[id] and (job.start[id] - (now[id] or 0))

                    if not target and taken and taken < job.short[id] then
                        target = { mail, slot }
                    end
                end
            end
        end
    end

    if not target then
        panel.taking = nil
        refresh()

        return
    end

    job.stuck = job.before == total and (job.stuck or 0) + 1 or 0
    job.before, job.waiting = total, true
    TakeInboxItem(target[1], target[2])
    C_Timer.After(0.5, takeStep)
end

panel.take = function(short)
    if panel.taking or panel.collecting then
        return
    end

    panel.taking = { short = short, start = inMail(short) }
    takeStep()
end

panel.all:SetScript("OnClick", function()
    --@debug@
    require("log").print("mail-list", "click", "take all")
    --@end-debug@

    local short = {}

    for _, line in ipairs(panel.rows) do
        if line:IsShown() and line.item then
            short[line.item] = line.need
        end
    end

    panel.take(short)
end)

panel.sales:SetScript("OnClick", function()
    --@debug@
    require("log").print("mail-list", "click", "collect auction sales")
    --@end-debug@

    if not panel.collecting and not panel.taking then
        panel.collecting, panel.stuck, panel.before = true, nil, nil
        collect()
    end
end)

-- The reminders recount on the same bag events; look a moment later, when they have.
panel:UnregisterAllEvents()

for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "BAG_UPDATE_DELAYED" }) do
    panel:RegisterEvent(event)
end

panel:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        panel.open = true
    elseif event == "MAIL_CLOSED" then
        panel.open = false
    end

    C_Timer.After(0.3, refresh)
end)

-- Switching between the Inbox and Send Mail tabs, and closing the mailbox, have no event that can
-- be relied on: look twice a second, and bring the panel in line with what is on the screen. (The
-- watcher is its own frame so that it runs while the panel is hidden; seen in the client, a panel
-- that only watched itself never came back after a visit to the Send Mail tab.)
panel:SetScript("OnUpdate", nil)
panel.watch = panel.watch or CreateFrame("Frame")

panel.watch:SetScript("OnUpdate", function(self, elapsed)
    self.waited = (self.waited or 0) + elapsed

    if self.waited >= 0.5 then
        self.waited = 0

        if mailOpen() or panel:IsShown() then
            refresh()
        end
    end
end)

refresh()
