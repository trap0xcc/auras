local data = require('tools.data')
local fs = require('tools.fs')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local export = require('tools.export')
local sync = require('tools.sync')
local model = require('companion.Model')
local temp = require('tests.temp')

temp(function(root)
  local auras = root .. '/auras'
  fs.mkdir(auras)
  local db = repo.native('tests/fixtures/ForeverAuras.lua')
  db.displays['My Aura']._fa_sync = {managed = true, uid = 'CCCCCCCCCCC'}
  db.displays['My Aura'].information = {saved = 'private', keep = 'custom information'}
  db.displays['My Aura'].authorMode = true
  assert(sync.import(repo.scan(auras), db.displays, {'AAAA' .. 'AAAAAAA'}) == 5)
  local r = repo.scan(auras)
  local icon = r.uids.CCCCCCCCCCC
  fs.atomic(root .. '/lib/message.lua', 'return {name="message", version="1.0.0", dependencies={}, init=function() return "standalone" end}')
  fs.atomic(icon.dir .. '/dependencies.lua', 'return {"message"}')
  local raw, refs = data.definition(icon.path, true)
  local trigger = refs[raw.triggers[1].trigger.custom]
  fs.atomic(icon.dir .. '/' .. trigger.name, 'return function() return require("message") end')
  trigger.mode = 'function+libs'                       -- this field calls require()
  fs.atomic(icon.path, repo.text(raw, refs))
  r = repo.scan(auras)
  local modules = bundle.modules(root)
  local function roundtrip(e)
    local expected = export.envelope(r, e, modules)
    local s = export.encode(expected)
    assert(s:match('^!WA:2![A-Za-z0-9()]+$'))
    local decoded = export.decode(s)
    assert(data.serialize(decoded) == data.serialize(expected))
    return decoded
  end
  local nested = roundtrip(r.uids.AAAAAAAAAAA)
  assert(nested.m == 'd' and nested.s and nested.v == 2000 and #nested.c == 4)
  assert(nested.d.parent == nil and table.concat(nested.d.controlledChildren, ',') == 'Managed Group,Unrelated')
  assert(nested.c[1].id == 'Managed Group' and nested.c[2].id == 'My Aura' and nested.c[3].id == 'Sibling')
  for _, d in ipairs(nested.c) do assert(not d._fa_sync and d.tocversion == 16001) end
  local flat = roundtrip(r.uids.BBBBBBBBBBB)
  assert(flat.v == 1421 and #flat.c == 2 and flat.d.controlledChildren == nil and flat.c[1].parent == nil)
  local single = roundtrip(r.uids.CCCCCCCCCCC)
  assert(single.v == 1421 and single.c == nil and single.d.parent == nil)
  assert(single.d.information.keep and not single.d.information.saved and not single.d.authorMode)
  -- An exported aura looks its library up in the library aura (and answers nothing without it).
  local env = setmetatable({}, {__index = _G}); env._G = env
  local fn = setfenv(assert(loadstring('return ' .. single.d.triggers[1].trigger.custom)), env)()
  assert(fn() == nil and not env.AuraSyncSaved)
  env.TrapAurasLibrary = {id = bundle.id(modules), require = function(name) return name == 'message' and 'from the library' end}
  assert(fn() == 'from the library')
  local text = single.d.triggers[1].trigger.custom
  assert(not text:find('TrapAuras:', 1, true) and not text:find('version', 1, true), 'an export carries no build markers')
  local dir = root .. '/build/exports'
  export.export(r, modules, {'External Root', 'My Aura'}, false, dir)
  assert(export.decode(data.read(dir .. '/my-aura-CCCCCCCCCCC.txt'):gsub('%s+$', '')).d.uid == icon.data.uid)
  assert(export.decode(data.read(dir .. '/external-root-AAAAAAAAAAA.txt'):gsub('%s+$', '')).d.id == 'External Root')
  assert(model.uid(single.d.uid))
  local group = r.uids.BBBBBBBBBBB
  assert(os.remove(group.path))
  fs.atomic(group.dir .. '/ref.lua', repo.text(repo.reference(group.data)))
  r = repo.scan(auras)
  local ok, msg = pcall(export.envelope, r, r.uids.AAAAAAAAAAA, modules)
  assert(not ok and msg:match('structural parent'))
end)
-- With nothing named, everything is exported: one selector per top-level definition of ours.
do
  local roots = export.roots(require('tests.shipped'))
  assert(#roots == 1 and roots[1]:match('^uid:...........$'), 'the Trap group, by UID: ' .. table.concat(roots, ','))
end
-- The same contents give the same string, however their tables were filled.
do
  local a, b = {}, {}
  for i = 1, 40 do a['k' .. i] = {i, x = i} end
  for i = 40, 1, -1 do b['k' .. i] = {x = i, i} end
  for i = 1, 30 do b['k' .. i] = nil end
  for i = 1, 30 do b['k' .. i] = {i, x = i} end
  assert(export.encode(a) == export.encode(b), 'the export string depends on how its tables were filled')
end
print('portable export and vendored codec tests passed')
