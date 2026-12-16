local data = require('tools.data')
local fs = require('tools.fs')
local model = require('companion.Model')
local reconcile = require('companion.Reconcile')
local deploy = require('tools.deploy')
local repo = require('tools.repo')
local temp = require('tests.temp')
local lfs = require('lfs')

local function fails(fn, pattern)
  local ok, err = pcall(fn)
  assert(not ok and tostring(err):match(pattern), tostring(err))
end

local function fixture()
  local function aura(id, ch, parent) return {id = id, uid = ch:rep(11), regionType = 'icon', parent = parent, unknown = {42}} end
  local function group(id, ch, p, children)
    local d = aura(id, ch, p)
    d.regionType, d.controlledChildren = 'group', children
    return d
  end
  local function mark(d) d._fa_sync = {managed = true, uid = d.uid}; return d end
  local displays = {
    Ext = group('Ext', 'A', nil, {'Later', 'Old', 'First', 'Remove'}),
    Old = mark(group('Old', 'B', 'Ext', {'Move Me', 'Left Alone'})),
    Remove = mark(group('Remove', 'C', 'Ext', {'Inner', 'Spare'})),
    Inner = mark(group('Inner', 'D', 'Remove', {'Nested Survivor', 'Delete Me'})),
    ['Nested Survivor'] = aura('Nested Survivor', 'E', 'Inner'),
    ['Delete Me'] = mark(aura('Delete Me', 'F', 'Inner')),
    Spare = aura('Spare', 'G', 'Remove'),
    ['Move Me'] = mark(aura('Move Me', 'H', 'Old')),
    ['Left Alone'] = aura('Left Alone', 'I', 'Old'),
    Later = aura('Later', 'J', 'Ext'),
    First = aura('First', 'K', 'Ext'),
    Adopt = aura('Adopt', 'L'),
    Duplicate = aura('Duplicate', 'M'),
  }
  displays.Duplicate._fa_sync = {managed = true, uid = displays.Adopt.uid}
  local function entry(id, ch, regionType, parent, ref)
    return {data = {id = id, uid = ch:rep(11), regionType = regionType}, parent = parent and parent:rep(11), ref = not not ref}
  end
  local p = {format = 1, complete = true, id = ('P'):rep(22), interface = 16001, internal = 90, version = 'Fixture', entries = {
    entry('Renamed', 'B', 'group', 'A'), entry('Move Updated', 'H', 'icon', 'N'), entry('Adopt', 'L', 'icon', 'B'),
    entry('Created', 'O', 'icon', 'B'), entry('Old Client Ext Name', 'A', 'group', nil, true), entry('Ref Missing', 'N', 'group', 'B', true),
  }}
  p.entries[1].data.known = 'source wins'
  p.entries[2].data.unknown = {value = 'authored'}
  return displays, p
end

-- Stub the linked indexes and the group side effects of the pinned APIs.
local function mock(displays)
  local uidToID, calls = {}, {}
  for id, d in pairs(displays) do uidToID[d.uid] = id end
  local api = {versionString = 'Fixture', BuildInfo = 16001,
    ready = false, IsLibsOK = function() return true end, InternalVersion = function() return 90 end,
    IsImporting = function() return false end, IsOptionsOpen = function() return false end}
  api.IsPaused = function() return api.paused or false end
  api.Toggle = function() api.paused = not api.paused; api.toggles = (api.toggles or 0) + 1 end
  api.IsLoginFinished = function() return api.ready end
  api.GetData = function(id) return displays[id] end
  api.Add = function(d)
    calls[#calls + 1] = 'add ' .. d.id
    if api.failBefore == d.id then api.failBefore = nil; return end -- PreAdd may fail without throwing
    assert(not uidToID[d.uid] or uidToID[d.uid] == d.id, 'stale UID index')
    assert(not d.parent or displays[d.parent], 'missing runtime parent')
    for _, id in ipairs(d.controlledChildren or {}) do assert(displays[id], 'missing runtime child') end
    displays[d.id], uidToID[d.uid] = d, d.id
    if api.failAfter == d.id then api.failAfter = nil; error('mock failure after Add ' .. d.id) end
  end
  api.Rename = function(d, id)
    assert(not displays[id])
    calls[#calls + 1] = 'rename ' .. d.id
    local old = d.id
    if d.parent then
      local children = displays[d.parent].controlledChildren
      for i, name in ipairs(children) do if name == old then children[i] = id end end
    end
    for _, child in ipairs(d.controlledChildren or {}) do displays[child].parent = id end
    displays[old], displays[id], uidToID[d.uid], d.id = nil, d, id, id
    api.Add(d)
  end
  api.Delete = function(d)
    assert(model.managed(d))
    assert(not d.controlledChildren or #d.controlledChildren == 0, 'never let Delete handle children')
    calls[#calls + 1] = 'delete ' .. d.id
    if d.parent then
      local children = displays[d.parent].controlledChildren
      for i, id in ipairs(children) do if id == d.id then table.remove(children, i); break end end
      if api.failDelete == d.id then api.failDelete = nil; error('mock failure after unlink') end
      api.Add(displays[d.parent])
    end
    displays[d.id], uidToID[d.uid] = nil, nil
  end
  return api, calls
end

local function boot(api, displays, p, saved)
  local addon = {model = model, reconcile = reconcile, deployment = p}
  local frame = {events = {}, scripts = {}}
  function frame:RegisterEvent(event) self.events[event] = true end
  function frame:UnregisterEvent(event) self.events[event] = nil end
  function frame:SetScript(event, handler) self.scripts[event] = handler end
  local log, cvars = {}, {}
  -- the game's reload: ctl.reloads counts ReloadUI; ctl.frames holds each frame made but the first
  -- (the event frame); any method a test does not look at does nothing
  local ctl = {reloads = 0, frames = {}, combat = false}
  local function widget()
    local w = {scripts = {}, shown = true}
    function w:SetText(text) self.text = text end
    function w:SetScript(event, handler) self.scripts[event] = handler end
    function w:Hide() self.shown = false end
    function w:CreateTexture() return widget() end
    function w:CreateFontString() return widget() end
    return setmetatable(w, {__index = function() return function() end end})
  end
  -- The status line in the corner (see `show` in AuraSync.lua): its text is kept in env.status.
  local status = {}
  function status:SetPoint() end
  function status:SetText(text) status.text = text end
  local env = setmetatable({ForeverAuras = api, ForeverAurasSaved = {dbVersion = 90, displays = displays},
    AuraSyncSaved = saved, CreateFrame = function(kind, _, _, template)
      if kind == 'Frame' and not template and not ctl.event then ctl.event = true; return frame end
      local w = widget(); w.template = template; ctl.frames[#ctl.frames + 1] = w; return w
    end, status = status,
    UIParent = {CreateFontString = function() return status end},
    SlashCmdList = {}, InCombatLockdown = function() return ctl.combat end, ctl = ctl,
    ReloadUI = function() ctl.reloads = ctl.reloads + 1 end,
    print = function(s) log[#log + 1] = s end, cvars = cvars,
    SetCVar = function(name, value) cvars[name] = value end}, {__index = _G})
  setfenv(assert(loadfile('companion/AuraSync.lua')), env)('AuraSync', addon)
  assert(frame.events.PLAYER_LOGIN)
  frame.scripts.OnEvent(frame, 'PLAYER_LOGIN')
  return env, frame, log
end

local displays, p = fixture()
local api, calls = mock(displays)
local saved = {}
local env, frame
api.failAfter = 'Created'
env, frame = boot(api, displays, p, saved)
assert(type(env.TrapAurasLog) == 'table') -- the saved variable make logs reads
assert(env.cvars.scriptErrors == '1', 'Lua errors are shown at login')
frame.scripts.OnUpdate(frame, 0.5)
assert(#calls == 0 and frame.scripts.OnUpdate ~= nil)
api.ready = true
frame.scripts.OnUpdate(frame, 0.5)
assert(not frame.scripts.OnUpdate and not saved.lastAppliedDeployment and saved.lastError:match('mock failure') and saved.lastError:match('Completed'))
assert(env.status.text:find('failed', 1, true), 'the corner says it failed: ' .. tostring(env.status.text))
model.live(displays)
env.SlashCmdList.AURASYNC('retry')
assert(saved.lastAppliedDeployment == p.id and not saved.lastError and not api.IsPaused() and api.toggles == 4)
assert(env.status.text:find('/reload to save', 1, true), 'applied this session: one more /reload saves it')
do   -- the next session, with the same deployment: already applied and saved
  local again = boot(api, displays, p, saved)
  assert(again.status.text:find('saved', 1, true) and not again.status.text:find('reload', 1, true), tostring(again.status.text))
  -- a new deployment that changes nothing (installed twice): up to date, no second /reload asked for
  local same = {}
  for k, v in pairs(p) do same[k] = v end
  same.id = 'SameAgain00SameAgain00'
  local s2 = {}
  local fresh, f2 = boot(api, displays, same, s2)
  f2.scripts.OnUpdate(f2, 0.5)
  assert(fresh.status.text:find('up to date', 1, true), tostring(fresh.status.text) .. ' ' .. tostring(s2.lastError))
  -- an uninstall says so, and no commit: once applied, and once saved
  local gone = {}
  for k, v in pairs(same) do gone[k] = v end
  gone.id, gone.uninstall, gone.commit = 'Uninstall00Uninstall00', true, 'abc1234'
  local s3 = {}
  local un, f3 = boot(api, displays, gone, s3)
  f3.scripts.OnUpdate(f3, 0.5)
  assert(un.status.text == 'AuraSync: |cff40ff40uninstalled|r', tostring(un.status.text))
  un = boot(api, displays, gone, s3)
  assert(un.status.text == 'AuraSync: |cff40ff40uninstalled|r', 'saved: still just uninstalled: ' .. tostring(un.status.text))
end
-- make install RELOAD=1: a window with Reload once a change has applied, ReloadUI only on its click
-- (the game blocks ReloadUI from a timer), and a close button that leaves it for later
do
  local function try(flag, setup)
    local live, dep = fixture()
    local a = mock(live)
    a.ready = true
    dep.reload = flag
    local sv = {}
    local e, f = boot(a, live, dep, sv)
    if setup then setup(e, a, dep) end
    f.scripts.OnUpdate(f, 0.1)
    return e, f, dep, sv, live, a
  end
  local function find(e, template)
    for _, w in ipairs(e.ctl.frames) do if w.template == template then return w end end
  end
  local e, _, dep, sv, live1, api1 = try(true)
  local panel, reload, close = e.ctl.frames[1], find(e, 'UIPanelButtonTemplate'), find(e, 'UIPanelCloseButton')
  assert(#e.ctl.frames == 3 and reload.text == 'Reload' and close and e.ctl.reloads == 0)
  assert(e.status.text:find('/reload to save', 1, true))
  close.scripts.OnClick()
  assert(not panel.shown and e.ctl.reloads == 0, 'closing it does not reload')
  reload.scripts.OnClick()
  assert(e.ctl.reloads == 1, 'Reload reloads')
  e.SlashCmdList.AURASYNC('retry')
  assert(#e.ctl.frames == 3, 'a retry makes no second window')
  -- the second load: applied already, so no window
  local again = boot(api1, live1, dep, sv)
  assert(#again.ctl.frames == 0 and again.status.text:find('saved', 1, true))
  -- without the flag, or failed, or with nothing to change, or without ReloadUI: no window
  e = try(nil)
  assert(#e.ctl.frames == 0 and e.status.text:find('/reload to save', 1, true))
  e = try(true, function(_, a) a.failAfter = 'Created' end)
  assert(#e.ctl.frames == 0 and e.status.text:find('failed', 1, true))
  local live2, dep2 = fixture()
  local a2 = mock(live2)
  a2.ready = true
  local _, f0 = boot(a2, live2, dep2, {})
  f0.scripts.OnUpdate(f0, 0.1)
  dep2.id, dep2.reload = ('U'):rep(22), true
  local e2, f2 = boot(a2, live2, dep2, {})
  f2.scripts.OnUpdate(f2, 0.1)
  assert(e2.status.text:find('up to date', 1, true) and #e2.ctl.frames == 0)
  e = try(true, function(env) env.ReloadUI = nil end)
  assert(#e.ctl.frames == 0 and e.status.text:find('/reload to save', 1, true))
end
assert(not displays.Old and not displays.Remove and not displays.Inner and not displays['Delete Me'])
assert(table.concat(displays.Ext.controlledChildren, ',') == 'Later,First,Nested Survivor,Spare,Renamed')
assert(table.concat(displays.Renamed.controlledChildren, ',') == 'Left Alone,Ref Missing,Adopt,Created')
assert(displays['Move Updated'].parent == 'Ref Missing' and model.managed(displays['Move Updated']))
assert(not model.managed(displays.Ext) and not model.managed(displays['Ref Missing']) and not model.managed(displays.Duplicate))
assert(displays['Nested Survivor'].unknown[1] == 42 and displays.Ext.unknown[1] == 42 and displays.Renamed.known == 'source wins')
local n = #calls
displays.Renamed.known = 'later edit'
env, frame = boot(api, displays, p, saved)
env.SlashCmdList.AURASYNC('retry')
assert(not frame.scripts.OnUpdate and #calls == n and displays.Renamed.known == 'later edit')
p.id = ('Q'):rep(22)
frame = select(2, boot(api, displays, p, saved))
frame.scripts.OnUpdate(frame, 0.1)
assert(saved.lastAppliedDeployment == p.id and displays.Renamed.known == 'source wins')
local previous = p.id
p.id, p.complete = ('R'):rep(22), false
env, frame = boot(api, displays, p, saved)
n = #calls
frame.scripts.OnUpdate(frame, 0.1)
assert(saved.lastAppliedDeployment == previous and #calls == n and saved.lastError:match('full desired set'))
p.complete, p.entries = true, {}
env.SlashCmdList.AURASYNC('retry')
assert(saved.lastAppliedDeployment == p.id and not displays.Renamed and displays['Left Alone'] and displays.Duplicate and displays['Ref Missing'])
local partial, p3 = fixture()
local api3 = mock(partial)
api3.ready, api3.failDelete = true, 'Delete Me'
local save3 = {}
local env3, frame3 = boot(api3, partial, p3, save3)
frame3.scripts.OnUpdate(frame3, 0.1)
assert(not save3.lastAppliedDeployment and save3.lastError:match('after unlink'))
model.live(partial)
env3.SlashCmdList.AURASYNC('retry')
assert(save3.lastAppliedDeployment == p3.id and not partial['Delete Me'])

local db2, p2 = fixture()
local api2 = mock(db2)
api2.ready = true
local saved2 = {}
local _, startup = boot(api2, db2, p2, saved2)
startup.scripts.OnUpdate(startup, 0.1)
assert(saved2.lastAppliedDeployment == p2.id and saved.lastAppliedDeployment == p.id)

-- A static group replaced by a dynamic group of the same name and a new UID:
-- managed children move in, unmanaged children survive, the old group goes.
do
  local live, _ = fixture()
  local function entry(id, ch, regionType, parent, ref)
    return {data = {id = id, uid = ch:rep(11), regionType = regionType, grow = regionType == 'dynamicgroup' and 'GRID' or nil},
      parent = parent and parent:rep(11), ref = not not ref}
  end
  local swap = {format = 1, complete = true, id = ('P'):rep(22), interface = 16001, internal = 90, version = 'Fixture', entries = {
    entry('Ext', 'A', 'group', nil, true), entry('Old', 'Z', 'dynamicgroup', 'A'), entry('Move Me', 'H', 'icon', 'Z')}}
  local api = mock(live)
  local plan = reconcile.plan(live, swap, 'Fixture')
  reconcile.apply(api, live, plan, function() end, {})
  assert(live.Old.uid == ('Z'):rep(11) and live.Old.regionType == 'dynamicgroup' and model.managed(live.Old))
  assert(live['Move Me'].parent == 'Old' and table.concat(live.Old.controlledChildren, ',') == 'Move Me')
  assert(live['Left Alone'].parent == 'Ext' and not live['Left Alone'].managed) -- unmanaged child rehomed, kept
  for id in pairs(live) do assert(not id:find('AuraSync pending', 1, true), 'temporary name left behind: ' .. id) end
  model.live(live)
end

-- A managed group with children moved under a newly created static group.
do
  local live = fixture()
  local function entry(id, ch, regionType, parent, ref)
    return {data = {id = id, uid = ch:rep(11), regionType = regionType}, parent = parent and parent:rep(11), ref = not not ref}
  end
  local nest = {format = 1, complete = true, id = ('P'):rep(22), interface = 16001, internal = 90, version = 'Fixture', entries = {
    entry('Ext', 'A', 'group', nil, true), entry('Wrapper', 'W', 'group'), entry('Old', 'B', 'group', 'W'), entry('Move Me', 'H', 'icon', 'B')}}
  local api = mock(live)
  reconcile.apply(api, live, reconcile.plan(live, nest, 'Fixture'), function() end, {})
  assert(live.Old.parent == 'Wrapper' and table.concat(live.Wrapper.controlledChildren, ',') == 'Old')
  assert(live['Move Me'].parent == 'Old' and table.concat(live.Old.controlledChildren, ','):find('Move Me', 1, true))
  for _, id in ipairs(live.Ext.controlledChildren) do assert(id ~= 'Old', 'old parent still lists the moved group') end
  assert(model.managed(live.Wrapper) and model.managed(live.Old))
  model.live(live)
end

local snapshot, raw = fixture()
local function bad(modify, pattern)
  local candidate = data.copy(raw)
  modify(candidate)
  local before = data.serialize(snapshot)
  fails(function() reconcile.plan(snapshot, candidate, 'Fixture') end, pattern)
  assert(before == data.serialize(snapshot))
end
bad(function(c) c.entries[1].data.id = 'Duplicate' end, 'name collision')
bad(function(c) c.entries[1].data.uid = c.entries[2].data.uid end, 'incompatible')
bad(function(c) c.entries[4].data.uid = c.entries[2].data.uid end, 'duplicate desired UID')
bad(function(c) c.entries[1].parent = 'NNNNNNNNNNN' end, 'cycle')
bad(function(c) c.entries[1].parent = 'XXXXXXXXXXX' end, 'desired parent')
bad(function(c) c.entries[4].data.id = c.entries[2].data.id end, 'duplicate desired name')
bad(function(c) c.entries[4].data.regionType = 'made-up' end, 'unsupported regionType')
bad(function(c) c.version = 'not compatible' end, 'incompatible ForeverAuras version')
bad(function(c) c.entries = nil end, 'expected array')
bad(function(c) c.entries[1].data.triggers = 'not a table' end, 'expected table in triggers')
bad(function(c) c.entries[4].data.internalVersion = model.internal + 1 end, 'newer than the target client')
bad(function(c) c.internal = model.internal - 1 end, 'incompatible ForeverAuras version')
local newer = data.copy(raw)
newer.internal, newer.entries[4].data.internalVersion = model.internal + 1, model.internal + 1
reconcile.plan(snapshot, newer, 'Fixture') -- a newer client and its definitions are accepted
local duplicate = data.copy(snapshot)
duplicate.First.uid = duplicate.Later.uid
fails(function() reconcile.plan(duplicate, raw, 'Fixture') end, 'duplicate installed UID')
local swapped = {X = {id = 'X', uid = ('X'):rep(11), regionType = 'group', controlledChildren = {'Y'}},
  Y = {id = 'Y', uid = ('Y'):rep(11), regionType = 'group', controlledChildren = {}, parent = 'X'}}
raw.entries = {{data = {id = 'Y', uid = swapped.X.uid, regionType = 'group'}, parent = swapped.Y.uid, ref = false},
  {data = {id = 'X', uid = swapped.Y.uid, regionType = 'group'}, ref = false}}
local swapAPI = mock(swapped)
reconcile.apply(swapAPI, swapped, reconcile.plan(swapped, raw, 'Fixture'), function() end, {})
assert(swapped.X.uid == ('Y'):rep(11) and swapped.Y.parent == 'X' and swapped.X.controlledChildren[1] == 'Y')

-- `config` in the repo is a default: install keeps values set in the game unless it is a reset.
for _, reset in ipairs({false, true}) do
  local uid = ('C'):rep(11)
  local live = {Cfg = {id = 'Cfg', uid = uid, regionType = 'icon', _fa_sync = {managed = true, uid = uid},
    config = {a = 5, b = 1, gone = 3, nested = {1}}, information = {saved = 'remembered'}}}
  local want = {format = model.format, complete = true, id = ('R'):rep(22), interface = model.interface,
    internal = model.internal, version = 'Fixture', resetConfig = reset or nil,
    entries = {{ref = false, data = {id = 'Cfg', uid = uid, regionType = 'icon',
      config = {a = 10, b = 'x', c = 7, nested = {2}}}}}}
  reconcile.apply(mock(live), live, reconcile.plan(live, want, 'Fixture'), function() end, {})
  local c = live.Cfg.config
  -- What the aura remembers for the player (aura_env.saved) is kept the same way.
  assert((live.Cfg.information and live.Cfg.information.saved) == (not reset and 'remembered' or nil), 'saved data: ' .. tostring(live.Cfg.information and live.Cfg.information.saved))
  if reset then assert(c.a == 10 and c.b == 'x' and c.c == 7 and c.nested[1] == 2 and c.gone == nil)
  else assert(c.a == 5 and c.b == 'x' and c.c == 7 and c.nested[1] == 1 and c.gone == nil) end
  -- With nothing else different, a kept value is not an update.
  local again = reconcile.plan(live, want, 'Fixture')
  assert(reset or not reconcile.contentChanged(again.nodes[uid]))
end

temp(function(root)
  local auras, fa, dest = root .. '/auras', root .. '/fake ForeverAuras', root .. '/fake AuraSync'
  local savedPath = root .. '/fake SavedVariables/ForeverAuras.lua'
  fs.atomic(fa .. '/ForeverAuras.toc', '## Interface: 16001\n## Version: Fixture\n## SavedVariables: ForeverAurasSaved\n')
  fs.atomic(fa .. '/ForeverAuras.lua', 'local internalVersion = 91\n') -- newer than the reviewed 90
  fs.atomic(savedPath, 'ForeverAurasSaved = {dbVersion = 91, displays = {}}\n')
  local original = data.read(savedPath)
  local path = auras .. '/fixture/aura.lua'
  local sourceText = 'return {id="Fixture", regionType="icon", actions={init={custom=source("x.lua")}}}\n'
  fs.atomic(path, sourceText)
  fs.atomic(auras .. '/fixture/x.lua', 'aura_env.one = true')
  deploy.install(repo.scan(auras), {}, savedPath, fa, dest, 'check')
  deploy.install(repo.scan(auras), {}, savedPath, fa, dest, 'dry')
  assert(data.read(path) == sourceText and not lfs.attributes(dest) and data.read(savedPath) == original)
  deploy.install(repo.scan(auras), {}, savedPath, fa, dest)
  local source = repo.scan(auras)
  local uid = source.entries[1].data.uid
  assert(model.uid(uid) and data.read(path):match('source%(') and data.read(savedPath) == original)
  local addon = {}
  assert(loadfile(dest .. '/Deployment.lua'))('AuraSync', addon)
  assert(addon.deployment.entries[1].data.uid == uid and addon.deployment.entries[1].data.actions.init.custom == 'aura_env.one = true')
  assert(addon.deployment.internal == 91 and addon.deployment.entries[1].data.internalVersion == 91)
  local before = addon.deployment.id
  deploy.install(source, {}, savedPath, fa, dest)
  assert(loadfile(dest .. '/Deployment.lua'))('AuraSync', addon)
  assert(addon.deployment.id ~= before and addon.deployment.entries[1].data.uid == uid and data.read(savedPath) == original)
  assert(addon.deployment.reload == nil, 'no RELOAD: the deployment does not ask AuraSync to reload')
  deploy.install(source, {}, savedPath, fa, dest, nil, true, false, nil, true)
  assert(loadfile(dest .. '/Deployment.lua'))('AuraSync', addon)
  assert(addon.deployment.reload == true, 'RELOAD=1: the flag is staged')
  -- make uninstall: a complete deployment of nothing, the source and the saved state untouched
  local sourceNow = data.read(path)
  fs.atomic(root .. '/config.local.lua', 'return {}\n')
  deploy.install(source, {}, savedPath, fa, dest, nil, true, true, true)
  assert(loadfile(dest .. '/Deployment.lua'))('AuraSync', addon)
  assert(addon.deployment.complete == true and #addon.deployment.entries == 0 and addon.deployment.settings == nil
    and addon.deployment.resetConfig == true and addon.deployment.uninstall == true, 'nothing in it, no settings to hand over, and a reset')
  assert(data.read(path) == sourceNow and data.read(savedPath) == original)
end)
print('deployment and mocked ForeverAuras lifecycle tests passed')

-- config.local.lua: read at install, checked against the settings (a wrong name or kind stops the
-- install), absent by default, and handed to the game in the deployment.
temp(function(root)
  local source, modules = repo.scan('auras'), require('tools.bundle').modules('.')
  assert(deploy.settings(source, modules, root .. '/none.lua') == nil, 'no file: no settings')
  local path = root .. '/config.local.lua'
  fs.atomic(path, [[return {
    account = { pet = { name = "Mini Diablo" }, trinkets = { preference = { "A", "B" } } },
    characters = { ["Trap Doomhowl"] = { profile = "Farming", mount = { skip = { "Brown Horse" } } } },
    profiles = { Farming = { pet = { plain = false } } },
  }]])
  local given, n = deploy.settings(source, modules, path)
  assert(n == 4 and given.account.pet.name == 'Mini Diablo' and given.characters['Trap Doomhowl'].profile == 'Farming')
  local function refused(text, why)
    fs.atomic(path, text)
    local ok, err = pcall(deploy.settings, source, modules, path)
    assert(not ok and tostring(err):find(why, 1, true), tostring(err))
  end
  refused('return { account = { pet = { nam = "x" } } }', 'there is no setting pet.nam')
  refused('return { account = { pet = { name = 1 } } }', 'pet.name should be a string')
  refused('return { account = { trinkets = { preference = "x" } } }', 'trinkets.preference should be a table')
  refused('return { account = { trinkets = { preference = { 1 } } } }', 'is a list of names')
  refused('return { everyone = {} }', 'expected account, characters, profiles, minimap or window')
  refused('return { minimap = { minimapPos = "x" } }', 'minimap.minimapPos should be a number or true/false')
  fs.atomic(path, 'return { minimap = { minimapPos = 215, hide = false }, window = { x = 1, y = 2, w = 700, h = 600 } }')
  assert(deploy.settings(source, modules, path).minimap.minimapPos == 215, 'the button and window places are taken')
  refused('return { characters = { [" "] = {} } }', 'a character is its name')
  -- the committed example is valid as it stands
  assert(deploy.settings(source, modules, 'config.local.example.lua').account.pet.name == 'Mini Diablo')
  -- and the deployment carries them (or nothing)
  fs.mkdir(root .. '/empty')
  local fixture = repo.scan(root .. '/empty')
  local deployment = deploy.build(fixture, modules, {}, 'Fixture', 91, false, true, {account = {pet = {name = 'X'}}})
  assert(deployment.settings.account.pet.name == 'X' and deployment.resetConfig == true)
  assert(deploy.build(fixture, modules, {}, 'Fixture', 91, false, false, false).settings == nil)
end)

-- make config: the settings Trap - Library saved (serialized, compressed and encoded by ForeverAuras),
-- written back in config.local.lua's shape.
temp(function(root)
  local serialize = require('vendor.LibSerialize.LibSerialize')
  local deflate = require('vendor.LibDeflate.LibDeflate')
  local settings = require('tools.settings')
  local store = {account = {pet = {name = 'Mini Diablo'}}, characters = {['Trap Doomhowl'] = {profile = 'Farming'}}, profiles = {}, minimap = {minimapPos = 215}, applied = 'x'}
  local text = deflate:EncodeForPrint(deflate:CompressDeflate(serialize:Serialize(store), {level = 1}))
  local source = repo.scan('auras')
  local uid = source.ids['Trap - Library'].data.uid
  local savedPath = root .. '/ForeverAuras.lua'
  fs.atomic(savedPath, 'ForeverAurasSaved = {dbVersion = 91, displays = {["Trap - Library"] = {id = "Trap - Library", regionType = "icon", uid = '
    .. ('%q'):format(uid) .. ', information = {saved = ' .. ('%q'):format(text) .. '}}}}\n')
  settings.export(source, savedPath, root .. '/build/config.lua')
  local back = data.evaluate(data.read(root .. '/build/config.lua'), 'config.lua')
  assert(back.account.pet.name == 'Mini Diablo' and back.characters['Trap Doomhowl'].profile == 'Farming' and back.minimap.minimapPos == 215 and back.applied == nil)
  settings.check(back, settings.list(require('tools.bundle').modules('.')), 'config.lua')
end)
print('local settings tests passed')

-- AuraSync makes the TrapAuras chat window a debug build writes to, when there is none, and keeps its
-- text at size 10; an existing one is used as it is.
do
  local function login(windows, chat, held)
    local frame = {scripts = {}}
    function frame:RegisterEvent() end
    function frame:UnregisterEvent() end
    function frame:SetScript(event, handler) self.scripts[event] = handler end
    local made, sized = {}, {}
    local env = setmetatable({CreateFrame = function() return frame end, SlashCmdList = {}, print = function() end,
      UIParent = {CreateFontString = function() return setmetatable({}, {__index = function() return function() end end}) end},
      AuraSyncSaved = {}}, {__index = _G})
    env._G = env
    if chat then
      env.NUM_CHAT_WINDOWS = 10
      env.GetChatWindowInfo = function(i) return windows[i] end
      local function lines(window)
        window.max = held or 128
        function window:GetMaxLines() return self.max end
        function window:SetMaxLines(n) self.max, self.set = n, (self.set or 0) + 1 end
        return window
      end
      env.FCF_OpenNewWindow = function(name)
        windows[#windows + 1] = name
        local window = lines({name = name})
        env['ChatFrame' .. #windows] = window
        made[#made + 1] = window
        return window
      end
      env.FCF_SetChatWindowFontSize = function(_, window, size) sized[#sized + 1] = {window, size} end
      for i, name in ipairs(windows) do env['ChatFrame' .. i] = lines({name = name}) end
    end
    setfenv(assert(loadfile('companion/AuraSync.lua')), env)('AuraSync', {deployment = {id = 'D', settings = {}}})
    env.AuraSyncSaved.lastAppliedDeployment = 'D'          -- already applied: login only shows "saved"
    frame.scripts.OnEvent(frame, 'PLAYER_LOGIN')
    return made, sized, env
  end
  local made, sized = login({'General', 'Combat Log'}, true)
  assert(#made == 1 and made[1].name == 'TrapAuras' and sized[1][1] == made[1] and sized[1][2] == 10, 'none: made, at size 10')
  assert(made[1].max == 5000, 'and it holds 5,000 lines')
  local windows = {'General', 'Combat Log', 'TrapAuras'}
  made, sized = login(windows, true)
  assert(#made == 0 and #windows == 3 and sized[1][1].name == 'TrapAuras' and sized[1][2] == 10, 'one already: used as it is, at size 10')
  local window = sized[1][1]
  assert(window.max == 5000 and window.set == 1, '5,000 lines: ' .. tostring(window.max))
  local _, _, again = login(windows, true, 5000)
  assert(again.ChatFrame3.max == 5000 and again.ChatFrame3.set == nil, 'already holding 5,000: left alone (setting it would empty it)')
  made, sized = login({}, false)
  assert(#made == 0 and #sized == 0, 'a client without the chat functions: nothing done')
end
