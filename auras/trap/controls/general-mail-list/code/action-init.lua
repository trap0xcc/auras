-- A list beside the mailbox: what the low-item reminders say you are below a number of that is sitting
-- in your mail (auction purchases arrive there), with how many are in the mail and how many more
-- reach each number: the out-of-town minimum ("To min out"), the in-town minimum ("To min town") and
-- the maximum ("To max"), a dash where you are already there.
--
-- Click a line to take that item out of the mail: its stacks, one at a time, until you are at the
-- maximum (a stack cannot be split, so the last one may take you over). "Take all" does the same
-- for every line. Mail that asks for payment (cash on delivery) is never counted or opened.
--
-- Under them is one button: collect the gold from every "auction successful" mail (the mails the
-- auction house sends when something of yours sold; the game marks them with a seller's invoice, so
-- no mail subject is read). It takes the money of one such mail, waits a moment, and goes on to the
-- next until none is left or the mailbox closes. Nothing else is taken or deleted.
--
-- The reminders put how far each is below its numbers in the shared table TrapAurasShort (see
-- stock.update); this aura only shows it. The aura's own icon is never visible: the panel below is the display. The mail
-- window itself is not available to aura code (ForeverAuras blocks it), so the panel follows the inbox
-- frame inside it and goes by the game's "mail opened" and "mail closed" events.
--
-- The list was seen working in the client (2026-12-05). Taking items and collecting gold are NOT
-- VERIFIED IN THE CLIENT.
local ui = require("item-panel")
local ROW, NAME, NUMBER = 18, 140, 66
local PAD = ui.pad
local WIDTH = 2 * PAD + ROW + NAME + 4 * NUMBER
-- The numbers right to left: the key (the field of a line), the heading.
local COLUMNS = { { "max", "To max" }, { "town", "To min town" }, { "out", "To min out" }, { "mail", "in mail" } }
local panel = TrapAurasMailList or CreateFrame("Frame", "TrapAurasMailList", UIParent)

local label = ui.label

if panel.built ~= 3 then
    panel.built = 3

    for _, old in ipairs(panel.rows or {}) do
        old:Hide()
    end

    for _, old in ipairs({ panel.headMail, panel.headShort }) do
        old:Hide()
    end

    panel.rows = {}
    ui.base(panel, WIDTH)

    panel.heads = {}

    for i, column in ipairs(COLUMNS) do
        panel.heads[column[1]] = label(panel, "GameFontDisableSmall", "TOPRIGHT", -PAD - (i - 1) * NUMBER, -PAD, column[2])
    end

    panel.sales = CreateFrame("Button", nil, panel)
    panel.sales:SetSize(WIDTH - 2 * PAD, ROW)
    panel.sales.text = label(panel.sales, "GameFontNormalSmall", "LEFT", 0, 0)

    panel.all = CreateFrame("Button", nil, panel)
    panel.all:SetSize(WIDTH - 2 * PAD, ROW)
    panel.all.text = label(panel.all, "GameFontNormalSmall", "LEFT", 0, 0, "Take all of these")
end

-- A child of the inbox, so the game hides the panel in the same frame as that window
-- (seen in the client: closing the mailbox has no event that arrives, and the panel stayed until the
-- half-second look below, up to half a second after Esc). The look still keeps its lines current.
if type(InboxFrame) == "table" and panel:GetParent() ~= InboxFrame then
    panel:SetParent(InboxFrame)
    panel:SetFrameStrata("HIGH")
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
    local line, new = ui.row(panel, index, "Button", WIDTH, ROW)

    if new then
        line:SetScript("OnClick", function(self)
            --@debug@
            require("log").print("mail-list", "click", "take", tostring(self.item))
            --@end-debug@

            if self.item then
                panel.take({ [self.item] = self.need })
            end
        end)

        for i, column in ipairs(COLUMNS) do
            line[column[1]] = label(line, "GameFontHighlightSmall", "RIGHT", -(i - 1) * NUMBER, 0)
        end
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
            wanted[entry.id] = entry
        end

        for id, count in pairs(inMail(wanted)) do
            list[#list + 1] = { id = id, mail = count, out = wanted[id].out, town = wanted[id].town, max = wanted[id].need }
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

    ui.sort(list)
    ui.show(panel, list, row, function(line, entry)
        line.item, line.need = entry.id, entry.max

        for _, column in ipairs(COLUMNS) do
            local count = entry[column[1]]

            line[column[1]]:SetText(count > 0 and (count .. "x") or "|cff808080-|r")
        end
    end)

    -- The headings only when there are item lines; the button for the sales under them.
    local lines = #list > 0 and #list + 1 or 0

    for _, head in pairs(panel.heads) do
        head:SetShown(#list > 0)
    end

    -- "Take all" when there is more than one line to take.
    if #list > 1 then
        panel.all:ClearAllPoints()
        panel.all:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD - lines * ROW)
        panel.all:Show()
        lines = lines + 1
    else
        panel.all:Hide()
    end

    if sold > 0 then
        panel.sales:ClearAllPoints()
        panel.sales:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD - lines * ROW)
        panel.sales.text:SetText((panel.collecting and "Collecting " or "Collect ") .. sold .. (sold == 1 and " auction sale: " or " auction sales: ") .. require("restock-tip").money(gold))
        panel.sales:Show()
        lines = lines + 1
    else
        panel.sales:Hide()
    end

    -- The last line's text sits in the middle of its row, 4 above the row's foot: the padding is from the text.
    panel:SetHeight(2 * PAD + lines * ROW - 4)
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

-- Take wanted items out of the mail. `short` maps an item id to how many more reach the maximum. One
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

-- The reminders recount on the same bag events; look on the next frame, when they have.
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

    C_Timer.After(0, refresh)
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

-- A changed setting or profile changes what the reminders want (seen in the client: the list kept
-- the old amounts after a profile switch); look again once they have recounted.
require("settings").watch(aura_env.id, function()
    C_Timer.After(0, refresh)
end)

-- Opening the Inbox tab has no event, so the window says so itself (seen in the client: the
-- half-second look left the list up to that long late). Hooked once; it calls the newest refresh.
panel.refresh = refresh

if type(InboxFrame) == "table" and InboxFrame.HookScript and not panel.hooked then
    panel.hooked = true
    InboxFrame:HookScript("OnShow", function()
        panel.refresh()
    end)
end

refresh()
