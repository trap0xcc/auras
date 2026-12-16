-- Surplus mail: on the mailbox's Send Mail tab, a panel listing what the low-item reminders say you
-- carry above the maximum (a reminder that is red in town), and one button that puts it into the mail you
-- are writing: the surplus of each item is attached (a stack is split when only part of it is
-- surplus; an item with charges, like a weapon oil, goes as whole items whose charges add up to it).
-- You type who it goes to and press Send yourself: nothing is written into the "To" or subject
-- boxes, because text put there by aura code makes the game refuse to send the mail (checked in the
-- client, 2026-12-05), and the clipboard is forbidden to aura code too.
-- The game fills the subject with the first item's name by itself.
--
-- The reminders put their surplus in the shared table TrapAurasSurplus (see stock.update). The aura's
-- own icon is never visible; the panel below is the display, beside the game's send-mail frame.
local ui, player = require("item-panel"), require("player-state")
local ROW, NAME, NUMBER = 18, 200, 60
local PAD = ui.pad
local WIDTH = 2 * PAD + ROW + NAME + NUMBER
local panel = TrapAurasSurplusMail or CreateFrame("Frame", "TrapAurasSurplusMail", UIParent)

local label = ui.label

if panel.built ~= 1 then
    panel.built = 1
    panel.rows = {}
    ui.base(panel, WIDTH)

    panel.head = label(panel, "GameFontDisableSmall", "TOPRIGHT", -PAD, -PAD, "surplus")

    panel.go = CreateFrame("Button", nil, panel)
    panel.go:SetSize(WIDTH - 2 * PAD, ROW)
    panel.go.text = label(panel.go, "GameFontNormalSmall", "LEFT", 0, 0)
end

-- A child of the Send Mail tab, so the game hides the panel in the same frame as that window
-- (seen in the client: closing the mailbox has no event that arrives, and the panel stayed until the
-- half-second look below, up to half a second after Esc). The look still keeps its lines current.
if type(SendMailFrame) == "table" and panel:GetParent() ~= SendMailFrame then
    panel:SetParent(SendMailFrame)
    panel:SetFrameStrata("HIGH")
end

local function sending()
    return SendMailFrame and SendMailFrame.IsVisible and SendMailFrame:IsVisible() and true or false
end

-- A bag slot whose item is already in the mail being written (the game locks it until the mail is
-- sent or the item is taken out again).
local function locked(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)

    return info ~= nil and info.isLocked == true
end

-- How many of item `id` are already attached.
local function attached(id)
    local count = 0

    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
        for where = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, where)

            if info and info.itemID == id and info.isLocked then
                count = count + (info.stackCount or 1)
            end
        end
    end

    return count
end

-- The copies of a charged item (a weapon oil) to send for `extra` surplus charges: whole items only,
-- fullest first, each taken if its charges still fit in what is left. 6 surplus charges with oils of 5,
-- 5, 5 and 1 charges is the 5 and the 1. `per` is what a copy with no "Charges" line holds.
local function chargedCopies(id, extra, per)
    local copies = player.copies(id)

    for _, copy in ipairs(copies) do
        copy.charges = copy.charges or per
    end

    table.sort(copies, function(a, b)
        if a.charges ~= b.charges then
            return a.charges > b.charges
        end

        if a.bag ~= b.bag then
            return a.bag < b.bag
        end

        return a.slot < b.slot
    end)

    local picked = {}

    -- What is already in the mail counts toward the surplus, so a second click adds nothing.
    for _, copy in ipairs(copies) do
        copy.locked = locked(copy.bag, copy.slot)

        if copy.locked then
            extra = extra - copy.charges
        end
    end

    for _, copy in ipairs(copies) do
        if not copy.locked and copy.charges <= extra then
            picked[#picked + 1] = copy
            extra = extra - copy.charges
        end
    end

    return picked
end

-- What to send: each surplus item you actually carry, as { id = , count = (items), ... }, by name.
local function surplus()
    local list = {}

    for _, entry in pairs(TrapAurasSurplus or {}) do
        local per = entry.per or 1

        if per > 1 then
            local copies = chargedCopies(entry.id, entry.extra, per)

            if #copies > 0 then
                list[#list + 1] = { id = entry.id, count = #copies, charges = entry.extra, per = per }
            end
        else
            local count = math.min(entry.extra, C_Item.GetItemCount(entry.id) or 0) - attached(entry.id)

            if count > 0 then
                list[#list + 1] = { id = entry.id, count = count }
            end
        end
    end

    ui.sort(list)

    return list
end

local function row(index)
    local line, new = ui.row(panel, index, "Frame", WIDTH, ROW)

    if new then
        line.count = label(line, "GameFontHighlightSmall", "RIGHT", 0, 0)
    end

    return line
end

local function refresh()
    local list = sending() and surplus() or {}

    if #list == 0 then
        panel:Hide()

        return
    end

    ui.show(panel, list, row, function(line, entry)
        line.count:SetText(entry.count .. "x")
    end)

    panel.go:ClearAllPoints()
    panel.go:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD - (#list + 1) * ROW)
    panel.go.text:SetText(panel.job and "Putting them in the mail..."
        or "Put these in the mail")

    -- The button's text sits in the middle of its row, 4 above the row's foot: the padding is from the text.
    panel:SetHeight(2 * PAD + (#list + 2) * ROW - 4)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", SendMailFrame, "TOPRIGHT", 4, -12)
    panel:Show()
end

-- The first empty attachment slot of the mail being written, or nil when it is full.
local function freeSlot()
    for slot = 1, ATTACHMENTS_MAX_SEND or 12 do
        if not GetSendMailItem(slot) then
            return slot
        end
    end

    return nil
end

-- A stack of item `id` in the bags that is not busy: one no bigger than `most` if there is one (it can
-- go in whole), else any (it must be split). Returns bag, slot, size.
local function stackOf(id, most)
    local anyBag, anySlot, anySize

    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
        for where = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, where)

            if info and info.itemID == id and not info.isLocked then
                local size = info.stackCount or 1

                if size <= most then
                    return bag, where, size
                end

                anyBag, anySlot, anySize = anyBag or bag, anySlot or where, anySize or size
            end
        end
    end

    return anyBag, anySlot, anySize
end

local function finish()
    -- Done (or the mail is full, or the tab was left). The name and Send are the player's.
    panel.job = nil
    refresh()
end

-- One thing per step, then a look a moment later. `job.list` is what is still to attach, `job.sent`
-- how many items of each went in.
--
-- A part of a stack cannot be dropped on the mail directly (the game then attaches the whole stack):
-- it is first split off into an empty bag slot, and that new stack is attached on a later step. With
-- no empty slot, a stack that would have to be split is left out.
local function step()
    local job = panel.job

    if not job then
        return
    end

    -- Whatever the last step picked up should be in the mail by now; if it is still on the cursor
    -- the game refused it (soulbound, say): put it back and leave that item out.
    if job.held and CursorHasItem() then
        ClearCursor()

        if job.list[1] and job.list[1].id == job.held.id then
            table.remove(job.list, 1)
        end
    elseif job.held then
        if not job.sent[job.held.id] then
            job.order[#job.order + 1] = job.held.id
        end

        job.sent[job.held.id] = (job.sent[job.held.id] or 0) + job.held.count
    end

    job.held = nil

    local entry, slot = job.list[1], freeSlot()

    if not sending() or not entry or not slot then
        return finish(job)
    end

    local function attach(bag, where, count)
        C_Container.PickupContainerItem(bag, where)
        ClickSendMailItemButton(slot)
        job.held = { id = entry.id, count = count }
    end

    if entry.per then
        -- Charged items go whole: the next copy whose charges fit in what is left.
        local copy = chargedCopies(entry.id, entry.charges, entry.per)[1]

        if copy then
            attach(copy.bag, copy.slot, 1)
            entry.charges = entry.charges - copy.charges
        else
            table.remove(job.list, 1)
        end
    elseif job.split then
        -- The part split off on an earlier step: attach it once it has landed in its slot.
        local info = C_Container.GetContainerItemInfo(job.split.bag, job.split.slot)

        if info and info.itemID == entry.id and (info.stackCount or 1) == job.split.count and not info.isLocked then
            attach(job.split.bag, job.split.slot, job.split.count)
            entry.count = entry.count - job.split.count
            job.split = nil
        else
            job.split.tries = (job.split.tries or 0) + 1

            if job.split.tries >= 5 then
                job.split = nil
                entry.count = 0
            end
        end

        if entry.count <= 0 then
            table.remove(job.list, 1)
        end
    else
        local bag, where, size = stackOf(entry.id, entry.count)

        if not bag then
            -- None left (used or moved meanwhile): leave that item out.
            table.remove(job.list, 1)
        elseif size <= entry.count then
            attach(bag, where, size)
            entry.count = entry.count - size

            if entry.count <= 0 then
                table.remove(job.list, 1)
            end
        else
            local toBag, toSlot = player.emptySlot()

            if toBag then
                C_Container.SplitContainerItem(bag, where, entry.count)
                C_Container.PickupContainerItem(toBag, toSlot)
                job.split = { bag = toBag, slot = toSlot, count = entry.count }
            else
                table.remove(job.list, 1)
            end
        end
    end

    C_Timer.After(0.4, step)
end

panel.go:SetScript("OnClick", function()
    --@debug@
    require("log").print("surplus-mail", "click", "put surplus in the mail")
    --@end-debug@

    -- Not while something is already on the cursor: it would go into the mail instead.
    if panel.job or not sending() or CursorHasItem() then
        return
    end

    panel.job = { list = surplus(), sent = {}, order = {} }
    refresh()
    step()

end)

panel:UnregisterAllEvents()

for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "BAG_UPDATE_DELAYED", "MAIL_SEND_INFO_UPDATE", "MAIL_SEND_SUCCESS" }) do
    panel:RegisterEvent(event)
end

panel:SetScript("OnEvent", function()
    C_Timer.After(0, refresh)
end)

-- The Send Mail tab opening and closing has no event of its own: look twice a second while the mail
-- window could be up. (The watcher is its own frame so that it runs while the panel is hidden.)
panel.watch = panel.watch or CreateFrame("Frame")

panel.watch:SetScript("OnUpdate", function(self, elapsed)
    self.waited = (self.waited or 0) + elapsed

    if self.waited >= 0.5 then
        self.waited = 0

        -- Every time while the tab is up (not only when it opens), so the list cannot go stale.
        if not panel.job and (sending() or panel:IsShown()) then
            refresh()
        end
    end
end)

-- A changed setting or profile changes what the reminders want (seen in the client: the list kept
-- the old amounts after a profile switch); look again once they have recounted.
require("settings").watch(aura_env.id, function()
    C_Timer.After(0, refresh)
end)

-- Opening the Send Mail tab has no event, so the window says so itself (seen in the client: the
-- half-second look left the list up to that long late). Hooked once; it calls the newest refresh.
panel.refresh = refresh

if type(SendMailFrame) == "table" and SendMailFrame.HookScript and not panel.hooked then
    panel.hooked = true
    SendMailFrame:HookScript("OnShow", function()
        if not panel.job then
            panel.refresh()
        end
    end)
end

refresh()
