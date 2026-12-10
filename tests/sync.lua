local data = require('tools.data')
local fs = require('tools.fs')
local model = require('companion.Model')
local repo = require('tools.repo')
local sync = require('tools.sync')
local temp = require('tests.temp')

local db = repo.native('tests/fixtures/ForeverAuras.lua')
temp(function(root)
  local displays = data.copy(db.displays)
  local managedPath = root .. '/external-root/managed-group'
  assert(sync.import(repo.scan(root), displays, {'CCCCCCCCCCC'}) == 1)
  local r = repo.scan(root)
  assert(#r.entries == 3 and r.uids.AAAAAAAAAAA.ref and r.uids.BBBBBBBBBBB.ref)
  local e = r.uids.CCCCCCCCCCC
  assert(e.dir == managedPath .. '/my-aura')
  assert(data.serialize(e.data) == data.serialize(repo.clean(displays['My Aura'])))
  local previous, refs = data.definition(e.path, true)
  local init = refs[previous.actions.init.custom]
  local old = init.name
  init.name = 'my-code/start file.lua'
  fs.atomic(e.dir .. '/' .. init.name, data.read(e.dir .. '/' .. old))
  assert(os.remove(e.dir .. '/' .. old))
  previous.unknown.generic = {}
  refs[previous.unknown.generic] = {name = 'my-code/generic.lua'}
  fs.atomic(e.dir .. '/my-code/generic.lua', e.data.unknown.generic)
  fs.atomic(e.dir .. '/dependencies.lua', 'return {"example"}\n')
  fs.atomic(e.path, repo.text(previous, refs))
  local a = displays['My Aura']
  a.id, a.parent = 'New Aura', 'External Root'
  a._fa_sync = {managed = true, uid = a.uid}
  a.actions.init.custom = 'aura_env.count = 5\n'
  a.triggers[1].trigger.custom = '\n-- in-game edit\nfunction(...) return ... end'
  a.triggers[1].trigger.customIcon = nil
  a.triggers[1].untrigger.custom = ''
  -- Pull restores a missing referenced file and replaces a broken local edit.
  assert(os.remove(e.dir .. '/' .. init.name))
  fs.atomic(e.dir .. '/' .. refs[previous.triggers[1].trigger.custom].name, 'this is not Lua')
  a.unknown.generic = 'aura_env.any = false'
  displays['My Aura'], displays[a.id] = nil, a
  displays['Managed Group'].controlledChildren = {'Sibling'}
  table.insert(displays['External Root'].controlledChildren, a.id)
  local updated, _, changed, moved = sync.pull(repo.scan(root, true), displays, model.live(displays))
  assert(updated == 1 and changed > 0 and moved == 1)
  local after = repo.scan(root)
  local new = after.uids.CCCCCCCCCCC
  assert(new.dir == root .. '/external-root/new-aura' and not new.data._fa_sync and not new.data.parent)
  assert(data.serialize(new.data) == data.serialize(repo.clean(a)))
  assert(data.read(new.dir .. '/' .. init.name) == 'aura_env.count = 5\n\n')
  assert(data.read(new.dir .. '/my-code/generic.lua') == a.unknown.generic .. '\n')
  assert(data.read(new.dir .. '/code/trigger-1/customIcon.lua'):match('function'))
  assert(data.read(new.dir .. '/dependencies.lua') == 'return {"example"}\n')
  local before = data.read(new.path)
  updated, _, changed, moved = sync.pull(repo.scan(root), displays, model.live(displays))
  assert(updated == 1 and changed == 0 and moved == 0 and before == data.read(new.path))
  assert(sync.import(repo.scan(root), displays, {'External Root'}) == 4) -- upgrades refs, ignores enrolled UID
  local full = repo.scan(root)
  assert(#full.entries == 5 and not full.uids.AAAAAAAAAAA.ref and not full.uids.BBBBBBBBBBB.ref)
  displays[a.id] = nil
  table.remove(displays['External Root'].controlledChildren)
  local _, missing = sync.pull(full, displays, model.live(displays))
  assert(missing == 1 and data.read(new.path) == before)
end)

temp(function(root)
  local displays = data.copy(db.displays)
  local b = {id = 'Bad/Name', uid = 'FFFFFFFFFFF', regionType = 'icon'}
  local c = {id = 'Bad Name', uid = 'GGGGGGGGGGG', regionType = 'icon'}
  displays[b.id], displays[c.id] = b, c
  local ok, msg = pcall(sync.import, repo.scan(root), displays, {b.uid, c.uid})
  assert(not ok and msg:find('directory collision', 1, true) and not next(fs.scan(root)))
  assert(sync.import(repo.scan(root), displays, {'CCCCCCCCCCC'}) == 1)
  local e = repo.scan(root).uids.CCCCCCCCCCC
  local raw, refs = data.definition(e.path, true)
  raw.unknown.generic = raw.actions.init.custom
  fs.atomic(e.path, repo.text(raw, refs))
  local old = data.read(e.path)
  ok, msg = pcall(sync.pull, repo.scan(root), displays, model.live(displays))
  assert(not ok and msg:find('conflicting incoming contents', 1, true) and data.read(e.path) == old)
end)
temp(function(root)
  -- Another aura by the name of one already in the source, elsewhere in the tree: refused, as the
  -- game links groups by name.
  local displays = data.copy(db.displays)
  assert(sync.import(repo.scan(root), displays, {'CCCCCCCCCCC'}) == 1)
  local mine = displays['My Aura']                   -- renamed in the game since the import
  mine.id, displays['Renamed'] = 'Renamed', mine
  local children = displays[mine.parent].controlledChildren
  for i, child in ipairs(children) do if child == 'My Aura' then children[i] = 'Renamed' end end
  local twin = {id = 'My Aura', uid = 'HHHHHHHHHHH', regionType = 'icon'}
  displays['My Aura'] = twin
  local ok, msg = pcall(sync.import, repo.scan(root), displays, {twin.uid})
  assert(not ok and msg:find('display name collision', 1, true), tostring(msg))
end)
temp(function(root)
  local function interactive(confirm)
    local original, answers = io.read, {'Managed Group', '1', confirm}
    io.read = function() return table.remove(answers, 1) end
    local ok, n = pcall(sync.import, repo.scan(root), db.displays, {})
    io.read = original
    assert(ok, n)
    return n
  end
  assert(interactive('n') == 0 and not next(fs.scan(root)))
  assert(interactive('y') == 3 and repo.scan(root).uids.AAAAAAAAAAA.ref)
end)
temp(function(root)
  -- Import preserves a display stamped by a newer ForeverAuras than install supports.
  local displays = data.copy(db.displays)
  displays['Unrelated'].internalVersion = model.internal + 1
  assert(sync.import(repo.scan(root), displays, {'EEEEEEEEEEE'}) == 1)
  assert(repo.scan(root).uids.EEEEEEEEEEE.data.internalVersion == model.internal + 1)
end)
temp(function(root)
  -- A broken definition is reported with its own path, not a bare message.
  fs.atomic(root .. '/broken/aura.lua', 'return {id = "Broken", regionType = "icon", x = source("missing.lua")}\n')
  local ok, msg = pcall(repo.scan, root)
  assert(not ok and msg:find(root .. '/broken/aura.lua', 1, true) and msg:find('missing.lua', 1, true), msg)
end)
print('import and pull tests passed')

-- Pull keeps the repo's config defaults; options that exist only in the game are added.
temp(function(root)
  local displays = data.copy(db.displays)
  displays['My Aura'].config = {a = 1, b = 2}
  assert(sync.import(repo.scan(root), displays, {'CCCCCCCCCCC'}) == 1)
  local e = repo.scan(root).uids.CCCCCCCCCCC
  local previous, refs = data.definition(e.path, true)
  previous.config = {a = 10, b = 2}
  fs.atomic(e.path, repo.text(previous, refs))
  displays['My Aura'].config = {a = 99, b = 'two', c = 3}
  sync.pull(repo.scan(root), displays, model.live(displays))
  local config = repo.scan(root).uids.CCCCCCCCCCC.data.config
  assert(config.a == 10 and config.b == 'two' and config.c == 3, 'an option of another kind in the game is the game\'s: ' .. data.serialize(config))
end)

-- A field can come from a file shared by many auras: source("shared:x.lua") is shared/x.lua at the top
-- of the tree. Pull keeps the reference, and an edit made in the game lands in the shared file.
temp(function(root)
  local displays = data.copy(db.displays)
  assert(sync.import(repo.scan(root), displays, {'CCCCCCCCCCC'}) == 1)
  local e = repo.scan(root).uids.CCCCCCCCCCC
  local previous, refs = data.definition(e.path, true)
  local ref = refs[previous.triggers[1].trigger.custom]
  local code = data.read(e.dir .. '/' .. ref.name)
  assert(os.remove(e.dir .. '/' .. ref.name))
  fs.atomic(root .. '/shared/common.lua', code)
  ref.name = 'shared:common.lua'
  -- and a text can carry the pack's version: version("version %s") stays a call through a pull
  local stamp = {}
  previous.desc, refs[stamp] = stamp, {version = true, format = 'version %s'}
  displays['My Aura'].desc = 'version ' .. data.version_text()
  fs.atomic(e.path, repo.text(previous, refs))
  assert(data.read(e.path):find('desc = version("version %s")', 1, true))
  assert(data.read(e.path):find('source("shared:common.lua"', 1, true))
  local scanned = repo.scan(root)
  assert(data.serialize(scanned.uids.CCCCCCCCCCC.data) == data.serialize(repo.clean(displays['My Aura'])), 'built from the shared file')
  local a = displays['My Aura']
  a._fa_sync = {managed = true, uid = a.uid}
  local _, _, changed = sync.pull(repo.scan(root, true), displays, model.live(displays))
  assert(changed == 0 and data.read(root .. '/shared/common.lua') == code, 'an unchanged pull leaves the shared file alone')
  a.triggers[1].trigger.custom = 'function() return 42 end'
  a.desc = 'version v9.9.9'                                 -- what some other install left in the game
  sync.pull(repo.scan(root, true), displays, model.live(displays))
  assert(data.read(root .. '/shared/common.lua'):find('return 42', 1, true) and data.read(e.path):find('source("shared:common.lua"', 1, true), 'a game edit goes to the shared file')
  assert(data.read(e.path):find('desc = version("version %s")', 1, true) and repo.scan(root).uids.CCCCCCCCCCC.data.desc == 'version ' .. data.version_text(), 'the version call survives a pull')
  a.desc = 'something else entirely'                 -- not the call's shape: the game's text is kept
  sync.pull(repo.scan(root, true), displays, model.live(displays))
  assert(repo.scan(root).uids.CCCCCCCCCCC.data.desc == 'something else entirely', 'a text of another shape is not replaced by the version call')
end)
print('shared source tests passed')
