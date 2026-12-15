local data = require('tools.data')
local model = require('companion.Model')
local code = require('tools.code')
local lfs = require('lfs')
local M = {}

local function semver(v)
  if type(v) ~= 'string' then return false end
  local base, build = v:match('^([^+]+)%+(.+)$')
  local core, pre = (base or v):match('^([0-9.]+)%-(.+)$')
  local a, b, c = (core or base or v):match('^(%d+)%.(%d+)%.(%d+)$')
  local function numeric(s) return s and (s == '0' or s:sub(1, 1) ~= '0') end
  local function identifiers(s, prerelease)
    if not s then return true end
    if not s:match('^[A-Za-z0-9.-]+$') or s:sub(1, 1) == '.' or s:sub(-1) == '.' or s:find('..', 1, true) then return false end
    if prerelease then
      for id in s:gmatch('[^.]+') do if id:match('^%d+$') and not numeric(id) then return false end end
    end
    return true
  end
  return numeric(a) and numeric(b) and numeric(c) and identifiers(pre, true) and identifiers(build)
end

local function names(list, path)
  local seen = {}
  model.array(list, path)
  for _, name in ipairs(list) do
    assert(type(name) == 'string' and name:match('^[a-z][a-z0-9_.-]*$'), path .. ': invalid dependency name')
    assert(not seen[name], path .. ': duplicate dependency ' .. name)
    seen[name] = true
  end
  return list
end

-- The modules TrapAuras takes from TrapKit (vendor/trapkit/lib, copied in by make kit), by name:
-- the kit has more than the pack carries, and a module of lib/ must not be found twice.
M.kit = {'chat', 'item-info', 'log', 'panel', 'player-state', 'quip-rhythm', 'rounded-panel', 'self-check', 'settings', 'settings-window', 'single-state'}

function M.modules(root)
  local modules = {}
  local function load(path, file)
    if not file:match('%.lua$') then return end
    local s = data.read(path)
    local d = data.evaluate(s, path)
    assert(type(d) == 'table' and type(d.init) == 'function', path .. ': expected module descriptor with init function')
    names({d.name or false}, path)
    assert(d.name == file:sub(1, -5), path .. ': module name must match filename')
    -- One version for the whole pack (the VERSION file); only a vendored module states its own.
    local version = d.version or data.version()
    assert(version == 'develop' or semver(version), path .. ': invalid semantic version')
    assert(not modules[d.name], 'duplicate module: ' .. d.name)
    local declared = {}
    for _, dep in ipairs(d.dependencies or {}) do declared[dep] = true end
    for dep in s:gmatch('require%(%s*["\']([^"\']+)["\']%s*%)') do
      assert(declared[dep], path .. ': requires undeclared module ' .. dep)
    end
    -- A module marked debugOnly (the log) is left out of a release build.
    modules[d.name] = {deps = names(d.dependencies, path), version = version, source = s, path = path, debugOnly = d.debugOnly == true}
  end
  for _, dir in ipairs({root .. '/lib', root .. '/vendor/runtime'}) do
    local mode = lfs.symlinkattributes(dir, 'mode')
    if mode then
      assert(mode == 'directory', 'expected module directory: ' .. dir)
      data.walk(dir, load)
    end
  end
  -- A root without the kit (a test's) has none of it; one needed is then a missing module below.
  local kit = root .. '/vendor/trapkit/lib/'
  for _, name in ipairs(lfs.attributes(kit, 'mode') and M.kit or {}) do
    assert(lfs.attributes(kit .. name .. '.lua', 'mode') == 'file', 'no TrapKit module ' .. kit .. name .. '.lua (make kit)')
    load(kit .. name .. '.lua', name .. '.lua')
  end
  local resolving = {}
  local function resolve(name, path)
    local m = assert(modules[name], path .. ': missing module ' .. name)
    if m.key then return m.key end
    assert(not resolving[name], 'module dependency cycle at ' .. name)
    resolving[name] = true
    local deps, ordered = {}, {}
    for _, dep in ipairs(m.deps) do ordered[#ordered + 1] = dep end
    table.sort(ordered)
    for _, dep in ipairs(ordered) do deps[#deps + 1] = resolve(dep, m.path) end
    resolving[name] = nil
    m.key = name .. '@' .. m.version .. (#deps > 0 and '(' .. table.concat(deps, ',') .. ')' or '')
    return m.key
  end
  for _, name in ipairs(data.keys(modules)) do resolve(name, root) end
  return modules
end

local function set(list)
  local out = {}
  for _, name in ipairs(list) do out[name] = true end
  return out
end

-- Debug-only code sits between a `--@debug@` line and a `--@end-debug@` line. A release build
-- removes those blocks (and with them anything only they used, such as the log module).
function M.strip(text)
  local out, inside = {}, false
  for line in (text .. '\n'):gmatch('(.-)\n') do
    local marker = line:match('^%s*%-%-@(%S+)@%s*$')
    if marker == 'debug' then
      assert(not inside, 'nested --@debug@ block')
      inside = true
    elseif marker == 'end-debug' then
      assert(inside, '--@end-debug@ without --@debug@')
      inside = false
    elseif not inside then
      out[#out + 1] = line
    end
  end
  assert(not inside, 'unterminated --@debug@ block')
  -- A handler whose body was only a log is left empty: it then takes no parameters, so nothing
  -- in the build is unused.
  return (table.concat(out, '\n'):gsub('function%(([%w_,%s]*)%)(%s*)%f[%w]end%f[^%w]', 'function()%2end'))
end

-- Release builds minify library code, and an export an aura's own code too (never an install, whose
-- authored code must come back unchanged when it is pulled). It reads the Lua token by token: the
-- comments go, and the space between two tokens shrinks to what keeps them apart, or to one newline
-- where there was one, so the lines stay as written. Strings are kept exactly.
local function token(text, i)
  local c = text:sub(i, i)
  if c == '"' or c == "'" then
    local j = i + 1
    while text:sub(j, j) ~= c do
      assert(j <= #text and text:sub(j, j) ~= '\n', 'unfinished string')
      j = j + (text:sub(j, j) == '\\' and 2 or 1)
    end
    return j
  end
  local level = text:match('^%[(=*)%[', i)
  if level then return (assert(select(2, text:find(']' .. level .. ']', i, true)), 'unfinished long string')) end
  return select(2, text:find('^[%a_][%w_]*', i))
    or select(2, text:find('^0[xX]%x+', i))
    or select(2, text:find('^%d*%.?%d+[eE][%+%-]?%d+', i)) or select(2, text:find('^%d+%.?%d*', i))
    or select(2, text:find('^%.%d+', i))
    or select(2, text:find('^%.%.%.?', i)) or select(2, text:find('^[=~<>]=', i))
    or i
end

function M.minify(text)
  local out, i, gap = {}, 1, nil
  while i <= #text do
    local space = select(2, text:find('^%s+', i))
    local long = text:match('^%-%-%[(=*)%[', i)
    local stop = space
      or long and assert(select(2, text:find(']' .. long .. ']', i, true)), 'unfinished long comment')
      or text:sub(i, i + 1) == '--' and (text:find('\n', i, true) or #text + 1) - 1
    if stop then
      gap = (gap == '\n' or text:sub(i, stop):find('\n')) and '\n' or ' '
      i = stop + 1
    else
      local e = token(text, i)
      -- Whether the previous token and this one would run together without a space.
      local p, b = out[#out] or '', text:sub(i, i)
      local a = p:sub(-1)
      local join = p:match('^[%a_]') and b:match('[%w_]') or p:match('^%.?%d') and b:match('[%w_.]')
        or a == '.' and b == '.' or a == '-' and b == '-' or a == '[' and b:match('[%[=]')
      if gap and #out > 0 and (gap == '\n' or join) then
        out[#out + 1] = gap
      end
      out[#out + 1], i, gap = text:sub(i, e), e + 1, nil
    end
  end
  return table.concat(out)
end

local function requires(text)
  local found = {}
  for name in text:gmatch('require%(%s*["\']([^"\']+)["\']%s*%)') do found[name] = true end
  return found
end

local function hash(text)
  local h = 5381
  for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
  return ('%08x'):format(h)
end

-- All library code lives in one aura, Trap - Library (its init is written source(..., "library")).
-- Its init carries every module and publishes them as _G.TrapAurasLibrary; every other aura's code
-- that calls require() gets a few lines that look the library up (see `shells`).
--
-- One module as the library carries it: the descriptor's own bookkeeping (name, version,
-- dependencies) is not part of what runs, and a release build has no debug blocks and is minified.
local function carried(m, debug)
  local s = debug and m.source or M.strip(m.source)
  local init = s:find('init%s*=%s*function')
  local header = s:sub(1, init - 1)
    :gsub('name%s*=%s*["\'][^"\'\n]*["\']%s*,', ''):gsub('version%s*=%s*["\'][^"\'\n]*["\']%s*,', '')
    :gsub('dependencies%s*=%s*{[^}\n]*}%s*,', ''):gsub('debugOnly%s*=%s*true%s*,', '')
  s = header .. s:sub(init)
  -- A module whose only require() calls were in debug blocks takes no require (nothing unused).
  if not s:gsub('init%s*=%s*function%(require', ''):find('require%(') then
    s = s:gsub('init%s*=%s*function%(require,%s*', 'init = function(_, '):gsub('init%s*=%s*function%(require%)', 'init = function()')
  end
  return debug and s or M.minify(s)
end

-- The library's id: a hash of the release library, the same for a debug build of it. An aura works
-- only with the library it was built with; any change to a module changes the id.
local ids = setmetatable({}, {__mode = 'k'})
function M.id(modules)
  if not ids[modules] then
    local parts = {}
    for _, name in ipairs(data.keys(modules)) do
      if not modules[name].debugOnly then parts[#parts + 1] = name .. '\n' .. carried(modules[name], false) end
    end
    ids[modules] = hash(table.concat(parts, '\n'))
  end
  return ids[modules]
end

-- What a built field looks like. Generated code goes before the authored marker and after the end
-- marker, never between them, so `make pull` takes exactly the authored code back. The first
-- argument of each is the generated head (it differs per build); the rest is fixed.
--
-- An aura's init can run before the library's (the order is the game's, not the names'): its code
-- then waits in _G.TrapAurasWaiting, and the library runs it. Its own aura_env is kept for that
-- later run, when the game's aura_env is the library's.
local shells = {
  chunk = {
    head = 'local function trapStart(require)\n',
    tail = [=[
end
local trapLibrary = _G.TrapAurasLibrary
if trapLibrary then
  trapLibrary.start(trapId, trapStart)
else
  local waiting = _G.TrapAurasWaiting or {}
  _G.TrapAurasWaiting = waiting
  waiting[#waiting + 1] = {trapId, trapStart}
  if #waiting == 1 and C_Timer then
    C_Timer.After(10, function()
      if not _G.TrapAurasLibrary then
        print("|cffff8000TrapAuras:|r the Trap - Library aura is missing or turned off, so the pack shows nothing. Import the whole pack again.")
      end
    end)
  end
end]=],
  },
  -- A trigger (or other function) answers nothing until its library is there.
  ['function'] = {
    head = [=[
local function trapLibrary()
  local lib = _G.TrapAurasLibrary
  return lib and lib.id == trapId and lib
end
local function require(name)
  return trapLibrary().require(name)
end
local run = (
]=],
    tail = [=[
)
return function(...)
  if trapLibrary() then
    return run(...)
  end
end
end)()]=],
  },
  -- The library's own code (its init, the authored part) comes between the two: it can require
  -- modules, and it runs before the auras that waited are started.
  library = {
    head = [=[
}
local made = {}
local function require(name)
  if made[name] == nil then
    made[name] = modules[name]().init(require, trapBuild)
  end
  return made[name]
end
local warned = false
local function start(wanted, run)
  if wanted == trapId then
    run(require)
  elseif not warned then
    warned = true
    print("|cffff8000TrapAuras:|r some auras were built for another version of the Trap - Library aura. Import the whole pack again.")
  end
end
]=],
    tail = [=[
-- The auras whose init ran first. Triggers see the library only after they have all started, and
-- TRAP_LIBRARY (in the events of every trigger that uses the library) brings them up to date. One
-- that fails must not stop the others: each starts in a coroutine, which catches its error (pcall is
-- blocked), and the error is raised again on its own a moment later.
local waiting = _G.TrapAurasWaiting or {}
_G.TrapAurasWaiting = nil
for _, w in ipairs(waiting) do
  local ok, err = coroutine.resume(coroutine.create(start), w[1], w[2])
  if not ok then
    C_Timer.After(0, function()
      error(err, 0)
    end)
  end
end
if trapBuild.debug and #waiting > 0 then
  require("log").print("library", "started", #waiting, "auras that loaded before it")
end
_G.TrapAurasLibrary = {id = trapId, require = require, start = start}
WeakAuras.ScanEvents("TRAP_LIBRARY")]=],
  },
}

local prefix = '--[=[TrapAuras:bundle:'
local authored = '\n--[=[TrapAuras:authored:1]=]\n'
local ending = '\n--[=[TrapAuras:end:1]=]\n'

-- The generated head of a field: the library's id, and for the library its modules.
local function head(kind, modules, debug, own)
  local lines = {('local trapId = %q\n'):format(M.id(modules))}
  if kind == 'chunk' and own:gsub('%-%-[^\n]*', ''):find('%f[%w_]aura_env%f[^%w_]') then
    lines[#lines + 1] = 'local aura_env = aura_env\n'
  elseif kind == 'function' then
    lines[1] = '(function()\n' .. lines[1]
  elseif kind == 'library' then
    lines[#lines + 1] = ('local trapBuild = {debug = %s, version = %q}\nlocal modules = {\n'):format(tostring(debug == true), data.version_text())
    for _, name in ipairs(data.keys(modules)) do
      if debug or not modules[name].debugOnly then
        lines[#lines + 1] = ('  [%q] = function()\n%s\n  end,\n'):format(name, carried(modules[name], debug))
      end
    end
  end
  local text = table.concat(lines) .. shells[kind].head
  return debug and text or M.minify(text) .. '\n'
end

local function wrap(s, kind, generated, path, clean)
  local shell = shells[kind]
  local mode = kind == 'library' and 'chunk' or kind
  -- An export (clean) has no markers to find again, so its fixed part is minified like the rest.
  local result = clean and generated .. s .. '\n' .. M.minify(shell.tail)
    or prefix .. '2:' .. kind .. ']=]\n' .. generated .. authored:sub(2) .. s .. ending .. shell.tail
  if not clean then M.unwrap(result, mode, path) end -- reserve the exact delimiters, not arbitrary comments
  code.check(result, mode, path)
  return result
end

-- Fields built before the library aura (bundle:1) are still read back, so a pull from a game that
-- was installed earlier keeps working.
local old = {
  chunk = {'\nlocal require = (function()\n', '', ''},
  ['function'] = {'\n(function()\nlocal require = (function()\n', 'return (\n', '\n)\nend)()'},
  expression = {'\n(function()\nlocal require = (function()\n', 'return (\n', '\n)\nend)()'},
}

function M.unwrap(s, mode, path)
  assert(type(s) == 'string', path .. ': custom code must be a string')
  if s:sub(1, #prefix) ~= prefix and not s:find('\n' .. prefix, 1, true) then return s, false end
  local version, kind = s:match('^%-%-%[=%[TrapAuras:bundle:(%d):([%w]+)%]=%]')
  local fixed = version == '2' and shells[kind] and shells[kind].tail or version == '1' and old[mode] and old[mode][3]
  local a, b = s:find(authored, 1, true)
  local e = s:find(version == '1' and ending:sub(1, -2) or ending, 1, true)
  local why = not version and 'bad header (starts ' .. string.format('%q', s:sub(1, 40)) .. '); the in-game code editor re-indents saved code, so run make install to restore it, then pull without opening this field in the editor'
    or (version == '1' and kind ~= mode or version == '2' and (kind == 'library' and 'chunk' or kind) ~= mode or not fixed) and 'unsupported bundle kind ' .. tostring(kind) .. ' for a ' .. tostring(mode) .. ' field'
    or not a and 'authored marker missing'
    or not e or e < b and 'end marker missing or misplaced'
    or s:find(prefix, 2, true) and 'second bundle marker'
    or s:find(authored, b + 1, true) and 'second authored marker'
    or s:sub(#s - #fixed + 1) ~= fixed and 'bad tail (ends ' .. string.format('%q', s:sub(-#fixed - 20)) .. ')'
    or s:sub(e):len() ~= (version == '1' and #ending - 1 or #ending) + #fixed and 'end marker misplaced'
  assert(not why, path .. ': malformed/unsupported TrapAuras bundle: ' .. tostring(why))
  local original = s:sub(b + 1, e - 1)
  if version == '1' then
    local shell, header = old[mode], prefix .. '1:' .. mode .. ']=]'
    assert(s:sub(1, #header + #shell[1]) == header .. shell[1] and original:sub(1, #shell[2]) == shell[2],
      path .. ': malformed TrapAuras wrapper')
    original = original:sub(#shell[2] + 1)
  end
  code.check(original, mode, path)
  return original, true
end

function M.reverse(d, path, allow)
  code.visit(d, function(t, k, field, mode)
    local original, bundled = M.unwrap(t[k], mode, path .. ':' .. field)
    if bundled then
      assert((type(allow) == 'function' and allow()) or allow == true,
        path .. ': already bundled; restore the original source and its dependencies instead')
      t[k] = original
    end
  end)
end

function M.dependencies(entry)
  local p = entry.dir .. '/dependencies.lua'
  local mode = lfs.symlinkattributes(p, 'mode')
  if not mode then return {} end
  assert(mode == 'file' and not entry.ref, p .. ': only managed definitions can declare dependencies')
  return names(data.evaluate(data.read(p), p), p)
end

-- Whether an aura's built code carries generated parts: it uses the library, or it is the library.
function M.bundled(entry)
  if #M.dependencies(entry) > 0 then return true end
  for _, ref in pairs(entry.refs or {}) do if ref.library then return true end end
  return false
end

-- Only fields written source(..., "libs") get the lookup (and the one written "library" the library);
-- every other field stays exactly as authored, even in an aura that declares dependencies.
function M.build(entry, modules, debug, clean)
  local d = require('tools.repo').clean(entry.data)
  -- Every aura and group says where it comes from and which version it is: the URL box of its
  -- Information tab, and the version the import window and the debug log show.
  d.url, d.semver = d.url or data.url, data.version()
  M.reverse(d, entry.path, false)
  local deps = M.dependencies(entry)
  for _, name in ipairs(deps) do assert(modules[name], entry.path .. ': missing module ' .. name) end
  local allowed = set(deps)
  local flagged, count, libs = {}, 0, false
  local function mark(template, copy)
    for k, v in pairs(template) do
      local ref = entry.refs[v]
      if ref then
        local kind = ref.library and 'library' or ref.libs and 'libs'
        if kind then flagged[copy] = flagged[copy] or {}; flagged[copy][k] = kind; count = count + 1 end
        libs = libs or kind == 'libs'
      elseif type(v) == 'table' then mark(v, copy[k]) end
    end
  end
  mark(entry.template, d)
  assert(not libs or #deps > 0, entry.path .. ': a "libs" source needs a dependencies.lua')
  local wrapped = 0
  code.visit(d, function(t, k, field, mode)
    local kind = flagged[t] and flagged[t][k]
    local authoredText = debug and t[k] or M.strip(t[k])
    local source = clean and not debug and M.minify(authoredText) or authoredText
    local path = entry.path .. ':' .. field
    if kind == 'library' then
      assert(mode == 'chunk', path .. ': "library" is for an init action')
      for name in pairs(requires(authoredText)) do assert(modules[name], path .. ': missing module ' .. name) end
      t[k] = wrap(source, 'library', head('library', modules, debug, authoredText), path, clean)
      wrapped = wrapped + 1
    elseif kind == 'libs' then
      assert(mode == 'chunk' or mode == 'function', path .. ': "libs" only applies to statement and function code')
      for name in pairs(requires(t[k])) do
        assert(allowed[name], path .. ': requires undeclared module ' .. name .. ' (add it to dependencies.lua)')
      end
      -- A field whose only require() calls were in debug blocks needs no lookup in a release build:
      -- it is emitted as authored, so logging costs a release nothing.
      if next(requires(authoredText)) == nil then
        t[k] = source
      else
        t[k] = wrap(source, mode, head(mode, modules, debug, authoredText), path, clean)
      end
      wrapped = wrapped + 1
    else
      assert(next(requires(t[k])) == nil, path .. ': calls require() but is not written source(..., "libs")')
      -- A clean build (an export) also drops debug blocks and comments from fields without libraries.
      if clean and not debug then t[k] = M.minify(M.strip(t[k])) end
    end
  end)
  assert(wrapped == count, entry.path .. ': "libs" and "library" only apply to executable code fields')
  return d
end
return M
