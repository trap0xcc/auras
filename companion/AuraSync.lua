local _, addon = ...
local model, reconcile = addon.model, addon.reconcile
local dirty, resumePending, refreshRequired = {}, false, false
local function say(text) print('AuraSync: ' .. text) end
-- Debug builds of the log library append here; make logs reads it back from disk.
-- Saved variables load after this file runs and replace the table, if one was saved.
TrapAurasLog = TrapAurasLog or {}
-- The settings of make install's config.local.lua, with the deployment's id and whether to reset
-- first, for Trap - Library to take once when it starts (lib/settings.lua reads this global).
if type(addon.deployment) == 'table' and (type(addon.deployment.settings) == 'table' or addon.deployment.resetConfig) then
  local given = addon.deployment.settings or {}
  AuraSyncSettings = {id = addon.deployment.id, reset = addon.deployment.resetConfig == true,
    account = given.account, characters = given.characters, profiles = given.profiles,
    minimap = given.minimap, window = given.window}
end
local function state()
  if type(AuraSyncSaved) ~= 'table' then AuraSyncSaved = {} end
  return AuraSyncSaved
end

-- One line in the top left corner: the commit of the deployment that is loaded, and whether a /reload
-- is still due. A deployment applied in this session is only written to the saved variables by the
-- next /reload (or logout); one applied in an earlier session is already saved. A newer `make
-- install` cannot be seen until the next /reload, which is when the game reads addon files.
local status
local function show(text)
  local deployment = addon.deployment
  if type(deployment) ~= 'table' then return end
  if not status then
    status = UIParent:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
    status:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 4, -4)
  end
  -- An uninstall (make uninstall) installs no commit: it says so instead.
  local what = deployment.uninstall and '' or ' ' .. tostring(deployment.commit or deployment.id)
  status:SetText('AuraSync' .. what .. ': ' .. text)
end

-- What the corner says once the deployment is applied: an uninstall says that it uninstalled.
local function done(text)
  return type(addon.deployment) == 'table' and addon.deployment.uninstall and '|cff40ff40uninstalled|r'
    .. (text:find('/reload', 1, true) and ', |cffffd000/reload to save|r' or '') or text
end

local function checkClient()
  local fa, db = ForeverAuras, ForeverAurasSaved
  assert(type(fa) == 'table' and type(fa.IsLibsOK) == 'function' and fa.IsLibsOK(), 'ForeverAuras or its libraries are unavailable')
  local want = type(addon.deployment) == 'table' and addon.deployment.internal
  assert(fa.BuildInfo == model.interface and type(fa.InternalVersion) == 'function' and fa.InternalVersion() == want
    and type(db) == 'table' and db.dbVersion == want, 'ForeverAuras DB version differs from the staged deployment; run make install again')
  for _, method in ipairs({'Add', 'Rename', 'Delete', 'GetData', 'IsPaused', 'Toggle', 'IsLoginFinished', 'IsOptionsOpen', 'IsImporting'}) do
    assert(type(fa[method]) == 'function', 'missing ForeverAuras API: ' .. method)
  end
  assert(fa.IsLoginFinished(), 'ForeverAuras login has not finished')
  assert(not InCombatLockdown() and not fa.IsOptionsOpen() and not fa.IsImporting(), 'leave combat and close /fa before retrying')
  return fa, db.displays
end

-- make install RELOAD=1: once changes are applied, the game's own dialog asks to reload, so the
-- second /reload is one click; its X in the top right corner or Escape leaves it for later. The game
-- blocks ReloadUI from a timer (ADDON_ACTION_BLOCKED, "tried to call the protected function
-- 'Reload()'", seen in the client); a click is a hardware event. The dialog's own close button drew
-- as a "_" (seen in the client), so it has a plain X of the game's close-button template instead,
-- shown with it and hidden with it (the dialog frames are shared by every popup).
local asked
local function offerReload(deployment)
  if deployment.reload ~= true or asked or type(ReloadUI) ~= 'function'
    or type(StaticPopupDialogs) ~= 'table' or type(StaticPopup_Show) ~= 'function' then return end
  asked = true
  StaticPopupDialogs.AURASYNC_RELOAD = {text = 'AuraSync applied changes.\nReload to save them?',
    button1 = 'Reload', OnAccept = function() ReloadUI() end,
    OnShow = function(self)
      self.auraSyncClose = self.auraSyncClose or CreateFrame('Button', nil, self, 'UIPanelCloseButton')
      self.auraSyncClose:ClearAllPoints()
      self.auraSyncClose:SetPoint('TOPRIGHT', self, 'TOPRIGHT', -2, -2)
      self.auraSyncClose:Show()
    end,
    OnHide = function(self)
      if self.auraSyncClose then self.auraSyncClose:Hide() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3}
  StaticPopup_Show('AURASYNC_RELOAD')
end

local function attempt()
  local saved, deployment = state(), addon.deployment
  if type(deployment) == 'table' and type(deployment.id) == 'string' and deployment.id == saved.lastAppliedDeployment then
    return 'already applied'
  end
  local counts, completed, unchanged = {}, {}, false
  local ok, err = pcall(function()
    local fa, displays = checkClient()
    local plan = reconcile.plan(displays, deployment, fa.versionString)
    local changed = refreshRequired or next(dirty) or #plan.deletes > 0
    for _, n in ipairs(plan.order) do changed = changed or reconcile.changed(plan, n) end
    if not changed then unchanged = true; return end
    -- Add recompiles trigger definitions but does not replace already active
    -- event registrations by itself. The pinned public Toggle/Resume does.
    if not resumePending or not fa.IsPaused() then
      assert(not fa.IsPaused(), 'ForeverAuras is paused; resume it before retrying')
      resumePending, refreshRequired = true, true
      fa.Toggle()
      assert(fa.IsPaused(), 'could not pause ForeverAuras')
    end
    local applied, applyError = pcall(reconcile.apply, fa, displays, plan, function(kind, text)
      counts[kind] = (counts[kind] or 0) + 1
      completed[#completed + 1] = kind .. ' ' .. text
    end, dirty)
    local resumed, resumeError = pcall(function()
      model.live(displays)
      if fa.IsPaused() then fa.Toggle() end
      assert(not fa.IsPaused(), 'could not resume ForeverAuras')
    end)
    resumePending, refreshRequired = fa.IsPaused(), not resumed
    if not resumed then error((applied and '' or tostring(applyError) .. '; ') .. 'resume failed: ' .. tostring(resumeError), 0) end
    if not applied then error(applyError, 0) end
    dirty = {}
  end)
  if not ok then
    saved.lastResult = 'Failed: ' .. tostring(err)
    saved.lastError = saved.lastResult .. (#completed > 0 and '\nCompleted before failure: ' .. table.concat(completed, '; ') or '')
    say(saved.lastResult .. ' (' .. #completed .. ' operations completed; /aurasync errors or retry)')
    show('|cffff4040failed|r (/aurasync errors)')
    return saved.lastResult
  end
  local summary = {}
  for _, k in ipairs({'created', 'adopted', 'updated', 'renamed', 'reparented', 'released', 'deleted'}) do
    summary[#summary + 1] = (counts[k] or 0) .. ' ' .. k
  end
  saved.lastAppliedDeployment = deployment.id
  saved.lastResult, saved.lastError = 'Applied: ' .. table.concat(summary, ', '), nil
  say(saved.lastResult)
  -- Nothing changed: there is nothing for another /reload to save.
  show(done(unchanged and '|cff40ff40up to date|r' or 'applied, |cffffd000/reload to save|r'))
  if not unchanged then offerReload(deployment) end
  return saved.lastResult
end

-- A debug build of the pack writes its lines to a chat window named TrapAuras (lib/log.lua), so that
-- General stays clear. Make that window when there is none, keep its text at size 10, and let it hold
-- 5,000 lines so a busy session does not scroll the start away. The game does not keep a window's
-- line limit, so it is set at every login; setting it empties the window, so only when it is lower.
local DEBUG_WINDOW, DEBUG_FONT_SIZE, DEBUG_LINES = 'TrapAuras', 10, 5000

local function debugWindow()
  if type(GetChatWindowInfo) ~= 'function' then return end
  local function find()
    for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
      if GetChatWindowInfo(i) == DEBUG_WINDOW then return _G['ChatFrame' .. i] end
    end
  end
  local window = find()
  if not window and type(FCF_OpenNewWindow) == 'function' then
    window = FCF_OpenNewWindow(DEBUG_WINDOW) or find()
  end
  if window and type(FCF_SetChatWindowFontSize) == 'function' then
    FCF_SetChatWindowFontSize(nil, window, DEBUG_FONT_SIZE)
  end
  if window and type(window.SetMaxLines) == 'function' and type(window.GetMaxLines) == 'function'
    and (tonumber(window:GetMaxLines()) or 0) < DEBUG_LINES then
    window:SetMaxLines(DEBUG_LINES)
  end
end

-- Show every Lua error in the game's error window, so a playtest does not miss one. The game keeps
-- this setting, so a player who turns it off again needs to turn it off after each login.
local function luaErrors()
  if type(SetCVar) == 'function' then SetCVar('scriptErrors', '1') end
end

local frame = CreateFrame('Frame')
frame:RegisterEvent('PLAYER_LOGIN')
frame:SetScript('OnEvent', function(self, event)
  self:UnregisterEvent('PLAYER_LOGIN')
  debugWindow()
  luaErrors()
  if type(addon.deployment) == 'table' and addon.deployment.id ~= nil and addon.deployment.id == state().lastAppliedDeployment then
    show(done('|cff40ff40saved|r'))
    return
  end
  show('applying...')
  local elapsed = 0
  -- Login is asynchronous in the pinned version and has no public completion
  -- event. Check only during startup, then stop; retry is always explicit.
  self:SetScript('OnUpdate', function(f, delta)
    elapsed = elapsed + delta
    local fa = ForeverAuras
    if not fa or type(fa.IsLoginFinished) ~= 'function' or fa.IsLoginFinished() or elapsed >= 30 then
      f:SetScript('OnUpdate', nil)
      attempt()
    end
  end)
end)

SLASH_AURASYNC1 = '/aurasync'
SlashCmdList.AURASYNC = function(msg)
  local command = msg:match('^%s*(%S+)') or 'help'
  local saved = state()
  if command == 'retry' then
    frame:SetScript('OnUpdate', nil)
    local result = attempt()
    if result == 'already applied' then say(result) end
  elseif command == 'status' then
    say('staged ' .. tostring(type(addon.deployment) == 'table' and addon.deployment.id or 'none')
      .. ', applied ' .. tostring(saved.lastAppliedDeployment or 'none') .. '. ' .. (saved.lastResult or 'No result.'))
  elseif command == 'errors' then
    say(saved.lastError or 'No recorded errors.')
  elseif command == 'list' then
    local ids = {}
    for _, d in pairs(ForeverAurasSaved and ForeverAurasSaved.displays or {}) do
      if model.managed(d) then ids[#ids + 1] = d.id .. ' [' .. d.uid .. ']' end
    end
    table.sort(ids)
    say(#ids > 0 and table.concat(ids, ', ') or 'No managed auras.')
  else say('/aurasync status | list | errors | retry | help') end
end
