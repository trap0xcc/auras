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
    modules[d.name] = {deps = names(d.dependencies, path), version = version, source = s, path = path}
  end
  for _, dir in ipairs({root .. '/lib', root .. '/vendor/runtime'}) do
    local mode = lfs.symlinkattributes(dir, 'mode')
    if mode then
      assert(mode == 'directory', 'expected module directory: ' .. dir)
      data.walk(dir, load)
    end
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

-- Release builds drop comment-only lines, blank lines and indentation from library code (never from
-- an aura's own authored code, which must come back unchanged when it is pulled). A module with a
-- long string keeps its indentation, since that could be part of the string.
function M.minify(text)
  local out, plain = {}, not (text:find('%[=*%[') or text:find('\\\n'))
  for line in (text .. '\n'):gmatch('(.-)\n') do
    local comment = line:match('^%s*%-%-(.?)')
    if line:match('%S') and not (comment and comment ~= '[') then
      out[#out + 1] = plain and line:match('^%s*(.-)%s*$') or line
    end
  end
  return table.concat(out, '\n')
end

local function requires(text)
  local found = {}
  for name in text:gmatch('require%(%s*["\']([^"\']+)["\']%s*%)') do found[name] = true end
  return found
end

-- Library members that nothing uses are dropped from the build. A member is a function or a
-- value defined at the module's top level (`function M.x(...)` ... `end`, or `M.x = ...`), written
-- at the library's standard indentation. It stays if the code that is built into the aura (the
-- aura's own code and the other kept members) uses it through its module (see `uses`).
-- Net change in {, ( and [ nesting over one line, ignoring brackets in strings and comments.
local function depth(line)
  local n, i, quote = 0, 1, nil
  while i <= #line do
    local c = line:sub(i, i)
    if quote then
      if c == '\\' then i = i + 1 elseif c == quote then quote = nil end
    elseif c == '"' or c == "'" then quote = c
    elseif c == '-' and line:sub(i + 1, i + 1) == '-' then break
    elseif c == '{' or c == '(' or c == '[' then n = n + 1
    elseif c == '}' or c == ')' or c == ']' then n = n - 1 end
    i = i + 1
  end
  return n
end

local function members(text)
  local lines, list, i = {}, {}, 1
  for line in (text .. '\n'):gmatch('(.-)\n') do lines[#lines + 1] = line end
  while i <= #lines do
    local fname = lines[i]:match('^        function M%.([%w_]+)%(')
    local vname = lines[i]:match('^        M%.([%w_]+) = ')
    if fname then
      local j = i
      while lines[j] ~= '        end' do j = j + 1; assert(lines[j], 'unterminated function M.' .. fname) end
      list[#list + 1] = {name = fname, first = i, last = j}
      i = j
    elseif vname then
      local j, open = i, depth(lines[i])
      while open > 0 do j = j + 1; assert(lines[j], 'unterminated M.' .. vname); open = open + depth(lines[j]) end
      list[#list + 1] = {name = vname, first = i, last = j}
      i = j
    end
    i = i + 1
  end
  return lines, list
end

local function referenced(name, text)
  return text:find('[.:]' .. name .. '%f[^%w_]') ~= nil
end

local function esc(name) return (name:gsub('%p', '%%%0')) end
-- Whether `text` uses member `member` of module `module`. `self`: the text is that module's own,
-- where a member is `M.member`. Elsewhere a module is reached through require("module"), directly or
-- through a local it was assigned to, and only `thatLocal.member` (or `:member`) counts: tiers.count
-- does not keep another library's `count`. Anything less plain (the module copied to another name,
-- passed on, indexed with [ ], or required in a way not recognised) falls back to the member's name
-- after any dot, which can only keep too much.
local seen = {}   -- how a text reaches a module, worked out once per text (emptied for each plan)
local stripped = {}   -- each text without its comments (emptied with `seen`)

-- A comment is not a use: a module's header often names its members, and that must not keep them.
-- Only library code is read this way (no library string contains `--`); an aura's own code is
-- taken as it is, since a string there could.
local function uncommented(text)
  stripped[text] = stripped[text] or text:gsub('%-%-%[%[.-%]%]', ''):gsub('%-%-[^\n]*', '')
  return stripped[text]
end

local function reach(text, module)
  local byModule = seen[text] or {}
  seen[text] = byModule
  if byModule[module] then return byModule[module] end
  local call = 'require%(%s*["\']' .. esc(module) .. '["\']%s*%)'
  local total = select(2, text:gsub(call, ''))
  local how = {call = call, total = total, aliases = {}, plain = true}
  byModule[module] = how
  if total == 0 then return how end
  local accounted = select(2, text:gsub(call .. '%s*[.:]', ''))
  for names, values in text:gmatch('local%s+([%w_,%s]-)%s*=%s*([^\n]+)') do
    local ns, vs = {}, {}
    for n in names:gmatch('[%w_]+') do ns[#ns + 1] = n end
    for v in (values .. ','):gmatch('%s*(.-)%s*,') do vs[#vs + 1] = v end
    if #ns == #vs then
      for n, v in ipairs(vs) do
        if v:match('^' .. call .. '$') then how.aliases[#how.aliases + 1] = ns[n]; accounted = accounted + 1 end
      end
    end
  end
  -- Required some other way, or a local used as a value (copied, passed on, indexed): not plain.
  how.plain = accounted == total
  for _, alias in ipairs(how.aliases) do
    local bare = 0
    for at in text:gmatch('%f[%w_]' .. alias .. '%f[^%w_]%s*([^%s]?)') do
      if at ~= '.' and at ~= ':' then bare = bare + 1 end
    end
    if bare > 1 then how.plain = false end
  end
  return how
end

local function uses(text, module, member, self)
  -- Most members are not named in most texts at all: settle those cheaply.
  if not text:find(member, 1, true) then return false end
  text = uncommented(text)
  local tail = '[.:]' .. member .. '%f[^%w_]'
  if self then return text:find('%f[%w_]M' .. tail) ~= nil end
  local how = reach(text, module)
  if how.total == 0 then return false end
  if not how.plain then return referenced(member, text) end
  if text:find(how.call .. tail) then return true end
  for _, alias in ipairs(how.aliases) do
    if text:find('%f[%w_]' .. alias .. tail) then return true end
  end
  return false
end

-- After pruning, a module's own locals (at the standard indentation) that only the dropped members
-- used are dropped too: a `local function`, or a `local x = ...` whose value has no side effect (a
-- require, a table, a literal). Then a module that requires nothing more takes no `require`. So a
-- built module leaves nothing unused behind (wago.io's code review reports every unused local).
local function used(name, text)
  text = uncommented(text)
  for at in text:gmatch('()%f[%w_]' .. name .. '%f[^%w_]') do
    -- not a field (`x.name`), nor a table key or an assignment (`name = `), which read nothing
    if not text:sub(at - 1, at - 1):match('[.:]') and not text:find('^%s*=[^=]', at + #name) then return true end
  end
  return false
end

local function plain(expr)
  expr = expr:gsub('%b{}', '{}'):gsub('%b()', '()'):gsub('%b""', '""'):gsub("%b''", "''")
  for part in (expr .. ','):gmatch('%s*(.-)%s*,') do
    if not (part:match('^require%(%)[%.%w_]*$') or part == '{}' or part:match('^%-?%d[%d%.]*$')
        or part == '""' or part == "''" or part == 'nil' or part == 'true' or part == 'false'
        or part == 'math.huge' or part == 'setmetatable()') then
      return false
    end
  end
  return true
end

local function tidy(text)
  local changed = true
  while changed do
    changed = false
    local lines = {}
    for line in (text .. '\n'):gmatch('(.-)\n') do lines[#lines + 1] = line end
    local i = 1
    while i <= #lines and not changed do
      local fname = lines[i]:match('^        local function ([%w_]+)%(')
      local names, expr = lines[i]:match('^        local ([%w_, ]+) = (.*)$')
      local bare = lines[i]:match('^        local ([%w_]+)%s*$')
      local last, ok
      -- some names of a one-line `local a, b = x, y` unused: drop just those
      if names and names:find(',') and depth(lines[i]) == 0 and plain(expr) then
        local list, exprs = {}, {}
        for name in names:gmatch('[%w_]+') do list[#list + 1] = name end
        for part in (expr:gsub('%b()', function(x) return (x:gsub(',', '\1')) end) .. ','):gmatch('%s*(.-)%s*,') do exprs[#exprs + 1] = part:gsub('\1', ',') end
        if #list == #exprs then
          local rest = {}
          for n, line in ipairs(lines) do if n ~= i then rest[#rest + 1] = line end end
          local other = table.concat(rest, '\n')
          local keptNames, keptExprs = {}, {}
          for k, name in ipairs(list) do
            if used(name, other) then keptNames[#keptNames + 1], keptExprs[#keptExprs + 1] = name, exprs[k] end
          end
          if #keptNames > 0 and #keptNames < #list then
            lines[i] = '        local ' .. table.concat(keptNames, ', ') .. ' = ' .. table.concat(keptExprs, ', ')
            text, changed = table.concat(lines, '\n'), true
            break
          end
        end
      end
      if fname then
        last = i
        while lines[last] ~= '        end' do last = last + 1; if not lines[last] then break end end
        names, ok = fname, lines[last] ~= nil
      elseif bare then
        names, last, ok = bare, i, true
      elseif names and names ~= 'M' then
        last = i
        local open = depth(lines[i])
        while open > 0 and lines[last + 1] do last = last + 1; open = open + depth(lines[last]); expr = expr .. '\n' .. lines[last] end
        ok = open == 0 and plain(expr)
      end
      if ok then
        local rest = {}
        for n, line in ipairs(lines) do if n < i or n > last then rest[#rest + 1] = line end end
        local other = table.concat(rest, '\n')
        local any = false
        for name in names:gmatch('[%w_]+') do any = any or used(name, other) end
        if not any then text, changed = other, true end
      end
      i = (last or i) + 1
    end
  end
  if not text:gsub('init = function%(require%)', ''):find('require%(') then
    text = text:gsub('init = function%(require%)', 'init = function()')
  end
  return text
end

local function prune(sources, own)
  seen, stripped = {}, {[own] = own}
  local parsed, keep = {}, {}
  for name, text in pairs(sources) do
    local lines, list = members(text)
    parsed[name] = {lines = lines, list = list}
    keep[name] = {}
    for _, member in ipairs(list) do keep[name][member] = true end
  end
  local function render(name, skipping)
    local info, out, drop = parsed[name], {}, {}
    for _, member in ipairs(info.list) do
      if not keep[name][member] or member == skipping then
        for n = member.first, member.last do drop[n] = true end
      end
    end
    for n, line in ipairs(info.lines) do if not drop[n] then out[#out + 1] = line end end
    return table.concat(out, '\n')
  end
  local changed = true
  while changed do
    changed = false
    local text = {own}
    for name in pairs(sources) do text[#text + 1] = render(name) end
    for name, info in pairs(parsed) do
      for _, member in ipairs(info.list) do
        if keep[name][member] then
          local used = uses(own, name, member.name, false)
          for other in pairs(sources) do
            used = used or uses(render(other, other == name and member or nil), name, member.name, other == name)
          end
          if not used then
            keep[name][member], changed = nil, true
          end
        end
      end
    end
  end
  local out = {}
  for name in pairs(sources) do out[name] = tidy(render(name)) end
  return out
end

local function hash(text)
  local h = 5381
  for i = 1, #text do h = (h * 33 + text:byte(i)) % 4294967296 end
  return ('%08x'):format(h)
end

-- What an aura's fields use: the modules they require (debug code removed in release builds) with
-- unused members pruned. Planned once per aura from all of its fields together, so every field
-- gets the same pruned modules; the key carries a hash of the pruned code so that auras that use
-- different parts of a module never share one running instance.
local function planNow(modules, declared, path, debug, own)
  for _, name in ipairs(declared) do assert(modules[name], path .. ': missing module ' .. name) end
  local allowed = set(declared)
  local closure, sources = {}, {}
  local function include(name)
    if closure[name] or not modules[name] then return end
    closure[name] = modules[name]
    sources[name] = debug and modules[name].source or M.strip(modules[name].source)
    -- The descriptor's own bookkeeping (name, version, dependencies) is not part of what runs.
    local init = sources[name]:find('init%s*=%s*function')
    local header = sources[name]:sub(1, init - 1)
      :gsub('name%s*=%s*["\'][^"\'\n]*["\']%s*,', ''):gsub('version%s*=%s*["\'][^"\'\n]*["\']%s*,', '')
      :gsub('dependencies%s*=%s*{[^}\n]*}%s*,', '')
    sources[name] = header .. sources[name]:sub(init)
    local declared = set(modules[name].deps)
    for dep in pairs(requires(sources[name])) do
      assert(declared[dep], path .. ': module ' .. name .. ' requires undeclared module ' .. dep)
      include(dep)
    end
  end
  for name in pairs(requires(own)) do
    assert(allowed[name], path .. ': requires undeclared module ' .. name .. ' (add it to dependencies.lua)')
    include(name)
  end
  -- Pruning can leave a module unused; rebuild the set until it settles.
  for _ = 1, 8 do
    sources = prune(sources, own)
    local used = {}
    local function walk(source)
      for dep in pairs(requires(source)) do
        if closure[dep] and not used[dep] then used[dep] = true; walk(sources[dep]) end
      end
    end
    walk(own)
    local settled = true
    for name in pairs(closure) do
      if not used[name] then closure[name], sources[name], settled = nil, nil, false end
    end
    if settled then break end
  end
  if not debug then
    for name, source in pairs(sources) do sources[name] = M.minify(source) end
  end
  return {closure = closure, sources = sources, allowed = allowed, debug = debug == true}
end

-- Planning is the slow part of a build (pruning renders every module over and over), and one run
-- builds the same aura several times (validate, size, export, the tests), so a plan is kept for
-- the modules, dependencies, build kind and code it was made from. Nothing changes a plan.
local plans = setmetatable({}, {__mode = 'k'})
local function plan(modules, declared, path, debug, own)
  local known = plans[modules] or {}
  plans[modules] = known
  local key = table.concat(declared, ',') .. '\0' .. tostring(debug == true) .. '\0' .. own
  known[key] = known[key] or planNow(modules, declared, path, debug, own)
  return known[key]
end

-- The bootstrap for one field: the planned modules that field can reach.
local function loader(plan, own)
  local reach = {}
  local function walk(source)
    for dep in pairs(requires(source)) do
      if plan.closure[dep] and not reach[dep] then reach[dep] = true; walk(plan.sources[dep]) end
    end
  end
  walk(own)
  -- An instance is named by the code it runs and the instances it was given (and by debug or
  -- release), so auras that use different parts of a module, or different builds, never share one.
  local keys = {}
  local function keyOf(name)
    if not keys[name] then
      local parts = {plan.sources[name], plan.debug and 'debug' or ''}
      for _, dep in ipairs(data.keys(requires(plan.sources[name]))) do
        if plan.closure[dep] then parts[#parts + 1] = keyOf(dep) end
      end
      keys[name] = name .. '#' .. hash(table.concat(parts, '\n'))
    end
    return keys[name]
  end
  local lines = {'local require = (function()\n  local modules = {\n'}
  for _, name in ipairs(data.keys(reach)) do
    local key = keyOf(name)
    lines[#lines + 1] = ('    [%q] = {key = %q, make = function()\n%s\n    end},\n')
      :format(name, key, plan.sources[name])
  end
  lines[#lines + 1] = '  }\n  local build = {debug = ' .. tostring(plan.debug) .. '}\n'
  lines[#lines + 1] = [=[
  -- Instances are shared by every aura on the screen. Nothing here can catch an error (pcall is
  -- blocked in the aura sandbox): a failing initializer raises and publishes nothing.
  local ready = _G.TrapAurasModules
  if not ready then
    ready = {}
    _G.TrapAurasModules = ready
  end
  local function get(name)
    local m = modules[name]
    if ready[m.key] == nil then
      ready[m.key] = m.make().init(get, build)
    end
    return ready[m.key]
  end
  return get
end)()
]=]
  local text = table.concat(lines)
  return plan.debug and text or M.minify(text) .. '\n'
end

local prefix = '--[=[TrapAuras:bundle:'
local authored = '\n--[=[TrapAuras:authored:1]=]\n'
local ending = '\n--[=[TrapAuras:end:1]=]'
local shells = {
  chunk = {'\nlocal require = (function()\n', '', ''},
  ['function'] = {'\n(function()\nlocal require = (function()\n', 'return (\n', '\n)\nend)()'},
  expression = {'\n(function()\nlocal require = (function()\n', 'return (\n', '\n)\nend)()'},
}

local function wrap(s, mode, bootstrap, path, clean)
  local shell = shells[mode]
  local begin = mode == 'chunk' and '' or '(function()\n'
  if clean then
    -- An export has nothing to pull back, so it carries no markers.
    local result = begin .. bootstrap .. shell[2] .. s .. shell[3]
    code.check(result, mode, path)
    return result
  end
  local result = prefix .. '1:' .. mode .. ']=]\n' .. begin .. bootstrap .. authored .. shell[2] .. s .. ending .. shell[3]
  M.unwrap(result, mode, path) -- reserve the exact delimiters, not arbitrary comments
  code.check(result, mode, path)
  return result
end

function M.unwrap(s, mode, path)
  assert(type(s) == 'string', path .. ': custom code must be a string')
  if s:sub(1, #prefix) ~= prefix and not s:find('\n' .. prefix, 1, true) then return s, false end
  local header = prefix .. '1:' .. mode .. ']=]'
  local shell = shells[mode]
  local a, b = s:find(authored, 1, true)
  local tail = ending .. shell[3]
  local first = header .. shell[1]
  local why = s:sub(1, #first) ~= first and 'bad header or shell (starts ' .. string.format('%q', s:sub(1, #first + 20)) .. '); the in-game code editor re-indents saved code, so run make install to restore it, then pull without opening this field in the editor'
    or not a and 'authored marker missing'
    or a <= #first and 'authored marker too early'
    or s:sub(-#tail) ~= tail and 'bad tail (ends ' .. string.format('%q', s:sub(-#tail - 20)) .. ')'
    or s:find(prefix, #first + 1, true) and 'second bundle marker'
    or s:find(authored, b + 1, true) and 'second authored marker'
    or s:find(ending, 1, true) ~= #s - #tail + 1 and 'end marker misplaced'
  assert(not why, path .. ': malformed/unsupported TrapAuras bundle: ' .. tostring(why))
  assert(s:sub(a - 7, a - 1) == 'end)()\n' and s:sub(b + 1, b + #shell[2]) == shell[2],
    path .. ': malformed TrapAuras wrapper')
  local original = s:sub(b + #shell[2] + 1, -#tail - 1)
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

-- Only fields written source(..., "libs") get the loader; every other field stays exactly
-- as authored, even in an aura that declares dependencies.
function M.build(entry, modules, debug, clean)
  local d = require('tools.repo').clean(entry.data)
  -- Every aura and group says where it comes from and which version it is: the URL box of its
  -- Information tab, and the version the import window and the debug log show.
  d.url, d.semver = d.url or data.url, data.version()
  M.reverse(d, entry.path, false)
  local deps = M.dependencies(entry)
  local flagged, count = {}, 0
  local function mark(template, copy)
    for k, v in pairs(template) do
      local ref = entry.refs[v]
      if ref then
        if ref.libs then flagged[copy] = flagged[copy] or {}; flagged[copy][k] = true; count = count + 1 end
      elseif type(v) == 'table' then mark(v, copy[k]) end
    end
  end
  mark(entry.template, d)
  -- A clean build (an export) also drops debug blocks and comments from fields without libraries.
  local function tidy()
    if clean and not debug then
      code.visit(d, function(t, k)
        if not (flagged[t] and flagged[t][k]) then t[k] = M.minify(M.strip(t[k])) end
      end)
    end
  end
  if #deps == 0 then
    assert(count == 0, entry.path .. ': a "libs" source needs a dependencies.lua')
    code.visit(d, function(t, k, field)
      assert(next(requires(t[k])) == nil, entry.path .. ':' .. field .. ': calls require() but declares no dependencies')
    end)
    tidy()
    return d
  end
  local texts = {}
  code.visit(d, function(t, k, field)
    if flagged[t] and flagged[t][k] then
      texts[#texts + 1] = debug and t[k] or M.strip(t[k])
    else
      assert(next(requires(t[k])) == nil, entry.path .. ':' .. field .. ': calls require() but is not written source(..., "libs")')
    end
  end)
  local built = plan(modules, deps, entry.path, debug, table.concat(texts, '\n'))
  local wrapped = 0
  code.visit(d, function(t, k, field, mode)
    if flagged[t] and flagged[t][k] then
      local authored = debug and t[k] or M.strip(t[k])
      local source = clean and not debug and M.minify(authored) or authored
      -- A field whose only require() calls were in debug blocks needs no loader in a release build:
      -- it is emitted as authored, so logging costs a release nothing.
      if next(requires(authored)) == nil then
        t[k] = source
      else
        t[k] = wrap(source, mode, loader(built, authored), entry.path .. ':' .. field, clean)
      end
      wrapped = wrapped + 1
    end
  end)
  assert(wrapped == count, entry.path .. ': "libs" only applies to executable code fields')
  tidy()
  return d
end
return M
