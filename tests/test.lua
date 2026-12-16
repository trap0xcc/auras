-- TEST_TIMING=1 make test: where the time goes. Each "... tests passed" line closes a section, and
-- each test file is timed on its own; lines start with "timing:" and come after the run. Nothing
-- changes when it is not set.
local timing = os.getenv('TEST_TIMING') and os.getenv('TEST_TIMING') ~= ''
local report = {}
if timing then
  local clock, from, plain, load = os.clock, os.clock(), print, require
  _G.print = function(...)
    local text = table.concat({...}, ' ')
    if text:find(' passed') then
      report[#report + 1] = ('timing: %6.2fs  section %s'):format(clock() - from, text)
      from = clock()
    end
    return plain(...)
  end
  _G.require = function(name)
    if package.loaded[name] then return load(name) end
    local start = clock()
    local value = load(name)
    if name:find('^tests%.') then report[#report + 1] = ('timing: %6.2fs  file %s'):format(clock() - start, name) end
    return value
  end
end
-- No modifier key is held in any test unless it says so (click buttons ask on every click).
IsControlKeyDown, IsShiftKeyDown, IsAltKeyDown = function() return false end, function() return false end, function() return false end
local d = require('tools.data')
local function fails(f, pattern)
  local ok, err = pcall(f)
  assert(not ok and tostring(err):match(pattern), tostring(err))
end
local v = d.definition('tests/fixtures/definition/aura.lua')
assert(v.actions.init.custom == 'aura_env.count = 0') -- one trailing file newline is not code
assert(v.triggers[2].trigger.custom:find('before function', 1, true))
assert(type(assert(loadstring('return ' .. v.triggers[2].trigger.custom))()) == 'function')
local encoded = d.serialize(v)
local parsed = assert(loadstring('return ' .. encoded))()
assert(parsed.unknown[3] == 'three\nlines' and parsed.unknown['3'] == 'string' and parsed.unknown[false])
assert(encoded == d.serialize(parsed))
fails(function() d.serialize({x = function() end}) end, 'unsupported value')
local t = {}; t.self = t
fails(function() d.serialize(t) end, 'cyclic')
fails(function() d.function_expression('return function() end, 1', 'test') end, 'test')
fails(function() d.function_expression('return 1', 'test') end, 'expected anonymous')
fails(function() d.definition('tests/fixtures/definition/unsafe.lua') end, 'unsafe source path')
fails(function() d.definition('tests/fixtures/definition/sandbox.lua') end, 'os')
fails(function() d.compile(string.dump(function() end), 'fixture') end, 'binary Lua chunks')
fails(function() d.evaluate('while true do end', 'fixture') end, 'instruction limit')
fails(function() d.function_expression('return function() end or function() end', 'fixture') end, 'single anonymous')
assert(d.function_expression('return -- fixture\r function(...) repeat if true then do local s = [=[end]=] end end until true; return ... end; -- tail', 'fixture')
  :match('function.*end %-%- tail$'))
local bytes = {}; for i = 0, 255 do bytes[#bytes + 1] = string.char(i) end
local s = table.concat(bytes) .. '\000123'
assert(assert(loadstring('return ' .. d.serialize(s)))() == s)
assert(d.serialize({color = {1, 0.8, 0, 1}, ['end'] = 0.1, ['a-b'] = 2 ^ 53 + 2, list = {'x', 'y\nz'}, holes = {[1] = 1, [3] = 3}}) == [[
{
  ["a-b"] = 9007199254740994,
  color = {1, 0.8, 0, 1},
  ["end"] = 0.1,
  holes = {
    [1] = 1,
    [3] = 3,
  },
  list = {
    [1] = "x",
    [2] = "y\
z",
  },
}]], 'readable serialization format')
assert(d.serialize(15 / 7) == '2.142857142857143', 'the shortest digits that read back: ' .. d.serialize(15 / 7))
assert(d.serialize({[true] = 1, [false] = 2, [2] = 'b', [1] = 'a', x = 3}) == '{\n  [false] = 2,\n  [true] = 1,\n  [1] = "a",\n  [2] = "b",\n  x = 3,\n}',
  'keys by type, then false before true: ' .. d.serialize({[true] = 1, [false] = 2, [2] = 'b', [1] = 'a', x = 3}))
do -- a list of scalars stays on one line up to 80 columns
  local function list(n) local t = {100001} for i = 2, n do t[i] = 1000 + i end return t end
  local fits, over = d.serialize(list(13)), d.serialize(list(14))
  assert(#fits == 80 and not fits:find('\n'), #fits)
  assert(over:find('\n'), 'past 80 columns: one value a line')
end
fails(function() d.serialize(1 / 0) end, 'non%-finite')
fails(function() d.serialize(0 / 0) end, 'non%-finite')
fails(function() d.serialize({[{}] = 1}) end, 'unsupported key')
local code = require('tools.code')
-- Comments before a native function stay above `return` and round-trip exactly.
local native = '-- note\nfunction(event)\n  return true\nend'
local file = code.file(native, 'function', 'fixture')
assert(file == '-- note\nreturn function(event)\n  return true\nend\n', file)
assert(d.function_expression((file:gsub('\n$', '')), 'fixture') == native)
assert(code.file('-- vars\n{ a = 1 }', 'expression', 'fixture') == '-- vars\nreturn { a = 1 }\n')
assert(d.expression('-- vars\nreturn { a = 1 }', 'fixture') == '-- vars\n{ a = 1 }')
assert(code.file('x = 1\n', nil, 'fixture') == 'x = 1\n\n')
print('source-processing tests passed')
-- The version: "develop" unless a release build is given one.
do
  local real = os.getenv
  local function with(value) os.getenv = function(name) if name == 'VERSION' then return value end return real(name) end end
  with(nil); assert(d.version() == 'develop' and d.version_text() == 'develop', 'a checkout is not a release')
  with(''); assert(d.version() == 'develop')
  with('v1.2.3'); assert(d.version() == '1.2.3' and d.version_text() == 'v1.2.3')
  with('1.2.3-rc.1'); assert(d.version() == '1.2.3-rc.1' and d.version_text() == 'v1.2.3-rc.1')
  with('banana'); assert(not pcall(d.version), 'anything else is refused')
  with('v1.2.3rc1'); assert(not pcall(d.version), 'a suffix needs its dash')
  with('v1.2.3+build'); assert(not pcall(d.version), 'no build metadata')
  os.getenv = real
end
-- make release: what it suggests and takes.
do
  local R = require('tools.release')
  assert(R.parse('v1.2.3') and R.parse('v0.1.1-rc3')[4] == 'rc3' and R.parse('v2.3.1-alpha.1'))
  for _, bad in ipairs({'1.2.3', 'v1.2', 'v1.2.3-', 'v1.2.3+build', 'v1.2.3-.x', 'vx'}) do assert(not R.parse(bad), bad) end
  assert(select(2, R.suggest('')) == 'v0.0.1')
  local newest, s = R.suggest('v0.0.1\nv0.0.2\nv0.1.0-rc1\nv0.0.10')
  assert(newest == 'v0.1.0-rc1' and s == 'v0.0.11', 'numbers compare as numbers; a pre-release is not a release: ' .. s)
  assert(R.before(R.parse('v1.0.0-rc1'), R.parse('v1.0.0')) and not R.before(R.parse('v1.0.0'), R.parse('v1.0.0-rc1')))
end
-- make wago: the request bodies are JSON, and the version check matches wago's
do
  local W = require('tools.wago')
  assert(W.json('a"b\\c\nd\1') == '"a\\"b\\\\c\\nd\\u0001"')
  assert(W.higher(W.numbers('v1.0.6'), W.numbers('1.0.5-4')) and not W.higher(W.numbers('v0.0.3'), W.numbers('1.0.5-4')))
  assert(W.refuse(W.numbers('v0.0.5'), nil), 'below 1.0.0: refused')
  local desc = d.read('.github/wago.md')
  -- The README's Macros-Trap macro must fit in a macro: a check here so CI (and the release workflow,
  -- which runs the tests first) fails before a release could carry one that does not.
  do
    local readme, block = d.read('README.md'), nil
    for text in readme:gmatch('\n```[^\n]*\n(.-)\n```') do if text:find('TrapAurasMacros', 1, true) then block = block or text end end
    assert(block, 'README.md has no code block with the Macros-Trap macro (the one naming TrapAurasMacros)')
    assert(#block <= 255, ('the Macros-Trap macro in README.md is %d characters; a macro holds at most 255'):format(#block))
    assert(W.macro(readme) == block, 'make wago and the release notes would take another text than the README block')
  end
  assert(desc:find('@MACRO@', 1, true), '.github/wago.md has no @MACRO@ for the macro')
  assert(W.macro('x\n```\n#showtooltip\n/run TrapAurasMacros.changes()\n```\n') == '#showtooltip\n/run TrapAurasMacros.changes()', 'a macro of several lines is taken whole')
  assert(W.macro('```\nother\n```\n```\n/run TrapAurasMacros\n```') == '/run TrapAurasMacros', 'the block that names it, not the first block')
  assert(W.macro('```\n/run TrapAurasMacros ' .. ('x'):rep(260) .. '\n```') == nil, 'longer than a macro may be: refused')
  -- the page's list of what has been played is the README's
  local played = W.played(d.read('README.md'))
  assert(played and played:find('^%- Class: ') and played:find('\n%- Race: ') and not played:find('below'), 'the README\'s list, its lines only: ' .. tostring(played))
  assert(W.played('# x\n\n## Other\n\ntext\n') == nil, 'none: nil')
  local page = desc
  assert(page:find('@PLAYED@', 1, true) and page:find('@MACRO@', 1, true), 'the page has both places')
  assert(W.refuse(W.numbers('v1.0.5'), W.numbers('1.0.5-4')), 'not higher than wago: refused')
  assert(W.refuse(W.numbers('v1.0.6'), W.numbers('1.0.5-4')) == nil and W.refuse(W.numbers('v1.0.0'), nil) == nil)
end
print('version tests passed')

-- The repository's own modules are read once for every test file. A build keeps its plans per
-- modules table, so a fresh table for each file meant planning every aura again (about half the
-- run). Fixtures in temporary directories still get fresh tables. Nothing may change this one.
do
  local bundle = require('tools.bundle')
  local read, shared = bundle.modules, nil
  bundle.modules = function(root)
    if root ~= '.' then return read(root) end
    shared = shared or read(root)
    return shared
  end
end
require('tests.sync')
require('tests.bundle')
require('tests.lib')
require('tests.alerts')
require('tests.buttons')
require('tests.stock')
require('tests.comprehend')
require('tests.cannibalize')
require('tests.bandage')
require('tests.hostlog')
require('tests.deploy')
require('tests.settings')
require('tests.export')
require('tests.smoke')
require('tests.size')
if timing then
  report[#report + 1] = ('timing: %6.2fs  total'):format(os.clock())
  print(table.concat(report, '\n'))
end
