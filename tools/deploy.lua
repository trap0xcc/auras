local data = require('tools.data')
local fs = require('tools.fs')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local model = require('companion.Model')
local reconcile = require('companion.Reconcile')
local lfs = require('lfs')
local M = {}

local alphabet = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()'
local function nonce(len)
  local f = assert(io.open('/dev/urandom', 'rb'))
  local bytes = assert(f:read(len)); f:close()
  return (bytes:gsub('.', function(c)
    local i = c:byte() % 64 + 1
    return alphabet:sub(i, i)
  end))
end

function M.target(path)
  local toc = data.read(path .. '/ForeverAuras.toc')
  local function meta(name) return toc:match('## ' .. name .. ':[ \t]*([^\r\n]+)') end
  local interface = tonumber(meta('Interface'))
  local version = meta('Version')
  local internal = tonumber(data.read(path .. '/ForeverAuras.lua'):match('local internalVersion%s*=%s*(%d+)'))
  assert(interface == model.interface and internal and internal >= model.internal
    and meta('SavedVariables') == 'ForeverAurasSaved' and version,
    'unsupported ForeverAuras installation; expected interface ' .. model.interface .. ', DB version >= ' .. model.internal)
  return version == '@project-version@' and 'Dev' or version, internal
end

-- The installer's own settings: config.local.lua at the top of the repository (gitignored), a table
-- of aura name -> the config values to force, shaped like that aura's `config`:
--     return { ["General - Surplus Mail"] = { general = { mail = { alt = "Mybank" } } } }
-- They are applied on every install, over the game's values and with RESET_CONFIG=1 too, and never
-- reach the repo's defaults or an export.
function M.overrides(source, path)
  -- beside the aura tree, so another tree (a test's) is not given this repository's settings
  path = path or ((source.root:match('^(.*)/[^/]+$') or '.') .. '/config.local.lua')
  if lfs.attributes(path, 'mode') ~= 'file' then return {} end
  local overrides = data.evaluate(data.read(path), path)
  assert(type(overrides) == 'table', path .. ': expected a table of aura name -> config values')
  -- A key must lead to a setting the aura has: a mistyped one would otherwise do nothing, silently.
  local function check(id, defaults, values, where)
    for k, v in pairs(values) do
      local here = where .. '.' .. tostring(k)
      assert(type(defaults) == 'table' and defaults[k] ~= nil, path .. ': ' .. id .. ' has no setting ' .. here)
      if type(v) == 'table' then
        check(id, defaults[k], v, here)
      else
        assert(type(v) == type(defaults[k]), path .. ': ' .. id .. ': ' .. here .. ' should be a ' .. type(defaults[k]))
      end
    end
  end
  for id, values in pairs(overrides) do
    local e = source.ids[id]
    assert(e and not e.ref, path .. ': no aura named ' .. tostring(id))
    assert(type(values) == 'table', path .. ': ' .. tostring(id) .. ': expected a table of config values')
    check(id, e.data.config, values, 'config')
  end
  return overrides
end

-- `make uids`: give every definition that has none its UID, in the source, so a new aura can be
-- committed complete (an install would assign one too, but then on whoever installs first). Returns
-- the paths written.
function M.uids(source)
  local reserved, writes, paths = {}, {}, {}
  for _, e in ipairs(source.entries) do
    if e.data.uid then reserved[e.data.uid] = true end
  end
  for _, e in ipairs(source.entries) do
    if not e.ref and not e.data.uid then
      local uid
      repeat uid = nonce(11) until not reserved[uid]
      reserved[uid] = true
      local raw = {}
      for k, v in pairs(e.template) do raw[k] = v end
      raw.uid = uid
      writes[e.path], paths[#paths + 1] = repo.text(raw, e.refs), e.path
    end
  end
  if next(writes) then fs.commit(source.root, writes) end
  return paths
end

function M.build(source, modules, installed, version, internal, debug, reset, overrides)
  overrides = overrides or M.overrides(source)
  local reserved, ids, writes = {}, {}, {}
  for _, d in pairs(installed) do reserved[d.uid] = true end
  for _, e in ipairs(source.entries) do
    ids[e] = e.data.uid
    if e.data.uid then reserved[e.data.uid] = true end
  end
  for _, e in ipairs(source.entries) do
    if not ids[e] then
      local uid
      repeat uid = nonce(11) until not reserved[uid]
      ids[e], reserved[uid] = uid, true
      local raw = {}
      for k, v in pairs(e.template) do raw[k] = v end
      raw.uid = uid
      writes[e.path] = repo.text(raw, e.refs)
    end
  end
  local deployment = {id = nonce(22), complete = true, format = model.format, version = version,
    interface = model.interface, internal = internal, entries = {}, resetConfig = reset or nil,
    -- The git commit installed (Makefile), for AuraSync to show in the game.
    commit = os.getenv('COMMIT') ~= '' and os.getenv('COMMIT') or nil}
  for _, e in ipairs(source.entries) do
    local d = bundle.build(e, modules, debug)
    -- Source-first auras are authored in the target client's current format.
    if e.ref then d = repo.reference(d) else d.internalVersion = d.internalVersion or internal end
    d.uid = ids[e]
    deployment.entries[#deployment.entries + 1] = {data = d, ref = e.ref, parent = ids[e.parent], override = overrides[e.data.id]}
  end
  local plan = reconcile.plan(installed, deployment, version)
  return deployment, writes, plan
end

local function preview(plan)
  local lines = {}
  local function add(op, id) lines[#lines + 1] = op .. ' ' .. id end
  for _, n in ipairs(plan.order) do
    local old = n.live
    if not old then add(n.managed and 'Create' or 'Create unmanaged group', n.id)
    else
      if n.managed then
        if old.id ~= n.id then add('Rename', old.id .. ' -> ' .. n.id) end
        if not model.managed(old) then add('Adopt', n.id)
        elseif reconcile.contentChanged(n) then add('Update', n.id) end
      elseif n.entry and model.managed(old) then add('Release ownership of', n.id) end
      local p = n.parent and plan.nodes[n.parent].id
      if p ~= old.parent then add('Reparent', n.id .. ' -> ' .. (p or '(root)')) end
      if n.group and data.serialize(old.controlledChildren) ~= data.serialize(n.children) then add('Set group membership for', n.id) end
    end
  end
  for _, d in ipairs(plan.deletes) do add('Delete managed', d.id) end
  io.stderr:write((#lines > 0 and table.concat(lines, '\n') or 'No changes detected.') .. '\n')
end

function M.install(source, modules, savedPath, faPath, destination, mode, debug, reset)
  local version, internal = M.target(faPath)
  local installed = {}
  if lfs.symlinkattributes(savedPath, 'mode') then
    local persisted = repo.native(savedPath)
    assert(persisted.dbVersion == internal, 'persisted ForeverAuras DB version ' .. tostring(persisted.dbVersion)
      .. ' differs from installed addon ' .. internal .. '; log in once with this addon version, then /reload')
    installed = persisted.displays
  else io.stderr:write('No persisted ForeverAuras database; preflighting against an empty collection.\n') end
  local deployment, ids, plan = M.build(source, modules, installed, version, internal, debug, reset)
  local payload = 'local _, addon = ...\naddon.deployment = ' .. data.serialize(deployment) .. '\n'
  data.compile(payload, 'Deployment.lua')
  local addonFiles = {'AuraSync.toc', 'Model.lua', 'Reconcile.lua', 'AuraSync.lua'}
  local files = {}
  for _, file in ipairs(addonFiles) do
    local text = data.read('companion/' .. file)
    if file:match('%.lua$') then data.compile(text, file) end
    files[file] = text
  end
  if mode == 'check' then return end -- read-only first-install check before the destination exists
  io.stderr:write('Debug logging in auras: ' .. (debug and 'on' or 'off') .. '\n')
  io.stderr:write('Config values set in the game: ' .. (reset and 'reset to the repo defaults' or 'kept') .. '\n')
  local forced = 0
  for _, e in ipairs(deployment.entries) do if e.override then forced = forced + 1 end end
  if forced > 0 then io.stderr:write('Settings from config.local.lua: applied to ' .. forced .. (forced == 1 and ' aura\n' or ' auras\n')) end
  io.stderr:write('Preview against persisted game state (live state may differ):\n')
  preview(plan)
  if mode == 'dry' then io.stderr:write('Dry run: no files written.\n'); return end
  files['Deployment.lua'] = payload
  for file in pairs(files) do
    local kind = lfs.symlinkattributes(destination .. '/' .. file, 'mode')
    assert(not kind or kind == 'file', 'addon destination collision: ' .. file)
  end
  fs.commit(source.root, ids)
  for _, file in ipairs(addonFiles) do fs.atomic(destination .. '/' .. file, files[file]) end
  fs.atomic(destination .. '/Deployment.lua', payload)
  io.stderr:write('Staged ' .. (deployment.commit or deployment.id) .. '.\n')
  -- What the game needs now, by the same test AuraSync applies (against the last saved state, so edits
  -- made in /fa since the last /reload are not seen here).
  local changes = #plan.deletes > 0
  for _, n in ipairs(plan.order) do changes = changes or reconcile.changed(plan, n) end
  io.stderr:write(changes and 'In the game: /reload to apply it, then /reload again to save.\n'
    or 'No aura changes: nothing to /reload for (one /reload only updates the AuraSync corner line).\n')
end
return M
