-- Native data and explicit source inclusion. Lua 5.1, matching the client grammar.
local M = {}
local lfs = require('lfs')

local function read(path)
  local f, err = io.open(path, 'rb')
  assert(f, err)
  local s = f:read('*a')
  f:close()
  return s
end
M.read = read

local function compile(s, name)
  assert(s:byte(1) ~= 27, name .. ': binary Lua chunks are not allowed')
  local fn, err = loadstring(s, '@' .. name)
  assert(fn, err)
  return fn
end
M.compile = compile

-- Skip Lua whitespace and comments without interpreting the code.
local function skip(s, i)
  while true do
    local _, e = s:find('^%s+', i)
    if e then i = e + 1
    elseif s:sub(i, i + 1) == '--' then
      local equals = s:match('^%-%-%[(=*)%[', i)
      if equals then
        local start = i + 4 + #equals
        local a, b = s:find(']' .. equals .. ']', start, true)
        assert(a, 'unterminated long comment')
        i = b + 1
      else
        i = (s:find('[\r\n]', i) or #s) + 1
      end
    else return i end
  end
end

-- Split leading comments/whitespace from the code that follows them.
function M.leading(s)
  local i = skip(s, 1)
  return s:sub(1, i - 1), s:sub(i)
end

-- Comments before `return` belong to the native code, so a file such as
-- "-- note\nreturn function() end" maps to "-- note\nfunction() end".
function M.function_expression(s, name)
  compile(s, name)
  local i = skip(s, 1)
  local lead = s:sub(1, i - 1)
  assert(s:sub(i, i + 5) == 'return' and not s:sub(i + 6, i + 6):match('[%w_]'), name .. ': expected return function')
  local start = i + 6
  if s:sub(start, start) == ' ' then start = start + 1 end
  i = skip(s, start)
  assert(s:sub(i, i + 7) == 'function' and not s:sub(i + 8, i + 8):match('[%w_]'), name .. ': expected anonymous function')
  local depth = 0
  repeat
    i = skip(s, i)
    local c = s:sub(i, i)
    assert(c ~= '', name .. ': expected anonymous function')
    local keyword = s:match('^([%a_][%w_]*)', i)
    local long = s:match('^%[(=*)%[', i)
    if keyword then
      if keyword == 'function' or keyword == 'if' or keyword == 'do' or keyword == 'repeat' then depth = depth + 1 end
      if keyword == 'end' or keyword == 'until' then depth = depth - 1 end
      i = i + #keyword
    elseif long then
      local _, last = s:find(']' .. long .. ']', i + #long + 2, true)
      i = last + 1
    elseif c == '"' or c == "'" then
      i = i + 1
      while s:sub(i, i) ~= c do i = i + (s:sub(i, i) == '\\' and 2 or 1) end
      i = i + 1
    else i = i + 1 end
  until depth == 0
  local tail = skip(s, i)
  local expr = lead .. s:sub(start)
  if s:sub(tail, tail) == ';' then
    expr = lead .. s:sub(start, tail - 1) .. s:sub(tail + 1)
    tail = skip(s, tail + 1)
  end
  assert(tail > #s, name .. ': expected a single anonymous function')
  return expr
end

function M.expression(s, name)
  local i = skip(s, 1)
  assert(s:sub(i, i + 5) == 'return' and not s:sub(i + 6, i + 6):match('[%w_]'), name .. ': expected return expression')
  local expr = s:sub(i + 6)
  if expr:sub(1, 1) == ' ' then expr = expr:sub(2) end
  compile('return (' .. expr .. '\n)', name)
  return s:sub(1, i - 1) .. expr
end

function M.source_path(dir, path, allowMissing)
  assert(type(path) == 'string' and path ~= '' and path:sub(1, 1) ~= '/' and not path:find('[%c\\]'), 'unsafe source path')
  assert(not path:find('//', 1, true) and path:sub(-1) ~= '/', 'unsafe source path: ' .. path)
  local p = dir
  local final = dir .. '/' .. path
  for component in path:gmatch('[^/]+') do
    assert(component ~= '.' and component ~= '..', 'unsafe source path: ' .. path)
    p = p .. '/' .. component
    local kind = lfs.symlinkattributes(p, 'mode')
    assert((not kind and allowMissing) or kind == (p == final and 'file' or 'directory'),
      'missing file, invalid type or symlink in source path: ' .. path)
  end
  return p
end

function M.evaluate(s, path, env)
  local fn = setfenv(compile(s, path), env or {})
  -- A configuration is data, not a long-running program.
  local hook, mask, count = debug.gethook()
  debug.sethook(function() error(path .. ': configuration instruction limit exceeded', 0) end, '', 10000000)
  local ok, value = pcall(fn)
  if hook then debug.sethook(hook, mask, count) else debug.sethook() end
  if not ok then error(value, 0) end
  return value
end

-- A source() mode is nil (a statement chunk), "function" or "expression", optionally
-- with "+libs" (or just "libs" for a chunk): the field calls require() and gets the
-- lookup of the library aura. "library" is the init of the library aura itself, which gets every
-- module. Returns the base mode, whether the lookup is wanted and whether it is the library.
function M.mode(mode)
  if mode == nil then return nil, false end
  if mode == 'libs' then return nil, true end
  if mode == 'library' then return nil, false, true end
  local base = mode:match('^(%a+)%+libs$')
  local libs = base ~= nil
  base = base or mode
  assert(base == 'function' or base == 'expression', 'unsupported source mode: ' .. tostring(mode))
  return base, libs
end

-- The version of the pack. A release is built with one, given in the environment (VERSION=v1.2.3,
-- which the release workflow takes from the git tag). Everything else is what the file VERSION at the
-- top of the repository says, which is "develop": a build from a checkout is not a release. Modules
-- take it (unless a vendored one states its own), and a definition can put it in a text with
-- version("%s"), which gives "v1.2.3" or "develop". A pre-release suffix is kept (v1.2.3-rc1);
-- build metadata (+x) is not taken, as make release and the release workflow do not take it.
function M.version()
  local given = os.getenv('VERSION')
  local v = (given and given ~= '' and given or read('VERSION')):match('^%s*(.-)%s*$')
  local number = v:match('^v?(%d+%.%d+%.%d+)$') or v:match('^v?(%d+%.%d+%.%d+%-%w[%w.-]*)$')
  assert(number or v == 'develop', 'version: expected one like v1.2.3 or v1.2.3-rc1, or "develop", not ' .. v)
  return number or v
end

-- Where the pack lives. Every built aura and group carries it in its `url` field (the URL box of its
-- Information tab), with the version in `semver` (see bundle.build).
M.url = 'https://github.com/trap0xcc/auras'

-- The version as it is shown.
function M.version_text()
  local v = M.version()
  return v == 'develop' and v or 'v' .. v
end

-- A source name "shared:x.lua" is the file shared/x.lua at the top of the aura tree, for code that many
-- auras carry unchanged. The top is the directory above the outermost definition.
M.shared = 'shared:'
function M.tree_root(dir)
  local parent = dir:match('^(.*)/[^/]+$')
  while parent do
    local inside = false
    for name in pairs(M.definition_names) do
      if lfs.attributes(parent .. '/' .. name, 'mode') == 'file' then inside = true end
    end
    if not inside then return parent end
    parent = parent:match('^(.*)/[^/]+$')
  end
  return '.'   -- the definitions start in the working directory itself
end
function M.ref_path(dir, name, allowMissing)
  if name:sub(1, #M.shared) == M.shared then
    return M.source_path(M.tree_root(dir), 'shared/' .. name:sub(#M.shared + 1), allowMissing)
  end
  return M.source_path(dir, name, allowMissing)
end

function M.definition(path, record)
  local dir = assert(path:match('^(.*)/[^/]+$'))
  local refs = {}
  local function version(format)
    assert(format == nil or (type(format) == 'string' and select(2, format:gsub('%%s', '')) == 1 and not format:gsub('%%s', ''):find('%%')),
      'version() takes a text with one %s')
    if record then
      local token = {}
      refs[token] = {version = true, format = format}
      return token
    end
    return (format or '%s'):format(M.version_text())
  end
  local value = M.evaluate(read(path), path, {version = version, source = function(name, mode)
    local base, libs, library = M.mode(mode)
    local p = M.ref_path(dir, name, record == 'pull')
    assert(not M.definition_names[p:match('[^/]+$')] and p:match('[^/]+$') ~= 'dependencies.lua', 'reserved source filename: ' .. p)
    if record then
      local token = {}
      refs[token] = {name = name, mode = mode, libs = libs, library = library}
      return token
    end
    -- Files end with one newline that native code strings don't carry.
    local s = read(p):gsub('\n$', '')
    if base == 'function' then return M.function_expression(s, p) end
    if base == 'expression' then return M.expression(s, p) end
    compile(s, p)
    return s
  end})
  assert(type(value) == 'table', path .. ': expected a table')
  return value, refs
end

M.definition_names = {['aura.lua'] = true, ['group.lua'] = true, ['ref.lua'] = true}

function M.keys(value)
  local keys = {}
  for k in pairs(value) do
    local kt = type(k)
    assert(kt == 'string' or kt == 'number' or kt == 'boolean', 'unsupported key: ' .. kt)
    keys[#keys + 1] = k
  end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == 'boolean' then return a == false and b == true end
    return a < b
  end)
  return keys
end

local keywords = {}
for word in ([[and break do else elseif end false for function if in local nil
  not or repeat return then true until while]]):gmatch('%a+') do keywords[word] = true end

-- Shortest decimal form that reads back as exactly the same number.
local function number(value)
  assert(value == value and value ~= math.huge and value ~= -math.huge, 'non-finite number')
  for digits = 14, 16 do
    local s = string.format('%.' .. digits .. 'g', value)
    if tonumber(s) == value then return s end
  end
  return string.format('%.17g', value)
end

local function serialize(value, indent, seen, refs)
  local ref = refs and refs[value]
  if ref and ref.version then
    return 'version(' .. (ref.format and string.format('%q', ref.format) or '') .. ')'
  end
  if ref then
    return 'source(' .. string.format('%q', ref.name) .. (ref.mode and ', ' .. string.format('%q', ref.mode) or '') .. ')'
  end
  local t = type(value)
  if t == 'string' then return string.format('%q', value) end
  if t == 'boolean' then return tostring(value) end
  if t == 'number' then return number(value) end
  assert(t == 'table', 'unsupported value: ' .. t)
  assert(not seen[value], 'shared or cyclic table')
  seen[value] = true
  local keys = M.keys(value)
  if #keys == 0 then return '{}' end
  -- A short array of scalars stays on one line, e.g. colors.
  if #keys == #value and keys[#keys] == #keys then
    local items = {}
    for i = 1, #value do
      local v = value[i]
      if v == nil or type(v) == 'table' or (type(v) == 'string' and v:find('[\r\n]')) then items = nil; break end
      items[i] = serialize(v, 0, seen)
    end
    local line = items and '{' .. table.concat(items, ', ') .. '}'
    if line and indent + #line <= 80 then return line end
  end
  local out = {'{\n'}
  for _, k in ipairs(keys) do
    local key = type(k) == 'string' and k:match('^[%a_][%w_]*$') and not keywords[k] and k
      or '[' .. serialize(k, 0, seen) .. ']'
    out[#out + 1] = string.rep(' ', indent + 2) .. key .. ' = ' .. serialize(value[k], indent + 2, seen, refs) .. ',\n'
  end
  out[#out + 1] = string.rep(' ', indent) .. '}'
  return table.concat(out)
end
function M.serialize(value, refs) return serialize(value, 0, {}, refs) end
function M.copy(value)
  if type(value) ~= 'table' then return value end
  local out = {}
  for k, v in pairs(value) do out[k] = M.copy(v) end
  return out
end

function M.walk(root, callback)
  local names = {}
  for name in lfs.dir(root) do if name ~= '.' and name ~= '..' then names[#names + 1] = name end end
  table.sort(names)
  for _, name in ipairs(names) do
    local path = root .. '/' .. name
    local a = assert(lfs.symlinkattributes(path))
    assert(a.mode ~= 'link', 'symlinks are not supported: ' .. path)
    if a.mode == 'directory' then M.walk(path, callback)
    elseif a.mode == 'file' then callback(path, name) end
  end
end
return M
