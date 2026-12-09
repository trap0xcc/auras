-- The pack's settings on the host (see docs/settings.md): config.local.lua, checked against the settings the
-- pack has (lib/setting-list.lua), for make install to hand to the game; and `make config`, which
-- writes the settings the game has saved in the same shape, to compare with config.local.lua.
local data = require('tools.data')
local fs = require('tools.fs')
local lfs = require('lfs')
local serialize = require('vendor.LibSerialize.LibSerialize')
local deflate = require('vendor.LibDeflate.LibDeflate')
local M = {}

M.library = 'Trap - Library'
local types = {text = 'string', toggle = 'boolean', number = 'number', choice = 'string', list = 'table', choices = 'table'}

-- The settings, by key. Reading the list runs no game code: its init only builds a table of plain
-- values and functions, and none of those functions is called here.
function M.list(modules)
  local m = assert(modules['setting-list'], 'missing module setting-list')
  local list = setfenv(data.evaluate(m.source, m.path).init, {ipairs = ipairs, pairs = pairs})()
  local byKey = {}
  for _, s in ipairs(list) do
    assert(types[s.type], m.path .. ': ' .. tostring(s.key) .. ': unknown type ' .. tostring(s.type))
    assert(type(s.default) == 'function', m.path .. ': ' .. s.key .. ': the default is a function of the character')
    assert(not s.key:match('^profile%f[.%z]'), m.path .. ': "profile" is the active profile of a character, not a setting')
    byKey[s.key] = s
  end
  return byKey
end

-- Checks a table shaped like the library's store (account, characters, profiles) against the
-- settings; `where` names it in a message. Returns how many values it holds.
function M.check(given, byKey, where)
  assert(type(given) == 'table', where .. ': expected a table')
  local count = 0
  local function prefix(key)
    for k in pairs(byKey) do if k:sub(1, #key + 1) == key .. '.' then return true end end
    return false
  end
  local function walk(t, at, name)
    for k, v in pairs(t) do
      assert(type(k) == 'string', where .. ': ' .. name .. ': a setting name is a string, not ' .. tostring(k))
      local key = at and at .. '.' .. k or k
      local s = byKey[key]
      if s then
        assert(type(v) == types[s.type], where .. ': ' .. name .. ': ' .. key .. ' should be a ' .. types[s.type])
        if s.values then
          local known = false
          for _, x in ipairs(s.values) do known = known or x == v end
          assert(known, where .. ': ' .. name .. ': ' .. key .. ' is one of: ' .. table.concat(s.values, '; '))
        end
        if s.type == 'number' then
          assert(v >= s.min and v <= s.max, where .. ': ' .. name .. ': ' .. key .. ' is from ' .. s.min .. ' to ' .. s.max)
        end
        if type(v) == 'table' then
          for i, x in pairs(v) do
            assert(type(i) == 'number' and i >= 1 and i <= #v and type(x) == 'string', where .. ': ' .. name .. ': ' .. key .. ' is a list of names')
          end
        end
        count = count + 1
      else
        assert(type(v) == 'table' and prefix(key), where .. ': ' .. name .. ': there is no setting ' .. key)
        walk(v, key, name)
      end
    end
  end
  for k, v in pairs(given) do
    assert(k == 'account' or k == 'characters' or k == 'profiles' or k == 'minimap' or k == 'window',
      where .. ': expected account, characters, profiles, minimap or window, not ' .. tostring(k))
    assert(type(v) == 'table', where .. ': ' .. k .. ' should be a table')
  end
  -- Where the minimap button and the window sit: plain numbers and switches, as the game saved them.
  for _, k in ipairs({'minimap', 'window'}) do
    for name, v in pairs(given[k] or {}) do
      assert(type(name) == 'string' and (type(v) == 'number' or type(v) == 'boolean'), where .. ': ' .. k .. '.' .. tostring(name) .. ' should be a number or true/false')
    end
  end
  walk(given.account or {}, nil, 'account')
  for name, values in pairs(given.characters or {}) do
    assert(type(name) == 'string' and name:find('%S'), where .. ': a character is its name, as make config writes it')
    assert(type(values) == 'table', where .. ': ' .. name .. ' should be a table')
    local rest = {}
    for k, v in pairs(values) do if k ~= 'profile' then rest[k] = v end end
    assert(values.profile == nil or type(values.profile) == 'string', where .. ': ' .. name .. ': profile is the name of a profile')
    walk(rest, nil, name)
  end
  for name, values in pairs(given.profiles or {}) do
    assert(type(name) == 'string' and type(values) == 'table', where .. ': profiles are tables by name')
    walk(values, nil, 'profile ' .. name)
  end
  return count
end

-- config.local.lua, checked (nil when there is none), and how many values it holds.
function M.read(modules, path)
  if lfs.attributes(path, 'mode') ~= 'file' then return nil, 0 end
  local given = data.evaluate(data.read(path), path)
  return given, M.check(given, M.list(modules), path)
end

-- The settings the game has saved: Trap - Library's saved data, which ForeverAuras keeps serialized,
-- compressed and encoded in `information.saved` (AuraEnvironment.lua). Only the three layers.
function M.saved(displays, uid)
  for _, d in pairs(displays) do
    if d.uid == uid then
      local text = type(d.information) == 'table' and d.information.saved
      if type(text) ~= 'string' then return {} end
      local wire = assert(deflate:DecompressDeflate(assert(deflate:DecodeForPrint(text), 'saved data: not printable')), 'saved data: not compressed')
      local ok, store = serialize:Deserialize(wire)
      assert(ok and type(store) == 'table', 'saved data: not readable')
      return {account = store.account, characters = store.characters, profiles = store.profiles,
        minimap = store.minimap, window = store.window}
    end
  end
  error(M.library .. ' is not in the game\'s saved data (install the pack, then /reload)')
end

-- make config: the saved settings to `file`, in config.local.lua's shape.
function M.export(source, savedPath, file)
  local entry = assert(source.ids[M.library], 'no ' .. M.library .. ' in the source')
  local displays = require('tools.repo').native(savedPath).displays
  local store = M.saved(displays, entry.data.uid)
  local empty = true
  for _, layer in pairs(store) do if next(layer) then empty = false end end
  fs.mkdir(file:match('^(.*)/[^/]+$'))
  fs.atomic(file, '-- The settings the game saved (make config). Compare with config.local.lua.\nreturn '
    .. data.serialize(store) .. '\n')
  io.stderr:write('Wrote ' .. file .. (empty and ' (no settings saved yet)' or '') .. '.\n'
    .. 'The game saves on /reload or logout; compare with: diff config.local.lua ' .. file .. '\n')
end
return M
