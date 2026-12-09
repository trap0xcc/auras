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
  status:SetText('AuraSync ' .. tostring(deployment.commit or deployment.id) .. ': ' .. text)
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
  show(unchanged and '|cff40ff40up to date|r' or 'applied, |cffffd000/reload to save|r')
  return saved.lastResult
end

local frame = CreateFrame('Frame')
frame:RegisterEvent('PLAYER_LOGIN')
frame:SetScript('OnEvent', function(self)
  self:UnregisterEvent('PLAYER_LOGIN')
  if type(addon.deployment) == 'table' and addon.deployment.id ~= nil and addon.deployment.id == state().lastAppliedDeployment then
    show('|cff40ff40saved|r')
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
