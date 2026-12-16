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

-- A build of a shipped aura (tests/shipped.lua) is made once for each way of building it, and every
-- later ask gets a copy: the same files and modules always build the same. Fixtures in temporary
-- directories are built every time, as tests change them between builds.
do
  local bundle, data = require('tools.bundle'), require('tools.data')
  local build, kept, ours = bundle.build, {}, nil
  bundle.build = function(entry, modules, debug, clean)
    if not ours then
      ours = {}
      for _, e in ipairs(require('tests.shipped').entries) do ours[e] = true end
    end
    if not ours[entry] then return build(entry, modules, debug, clean) end
    local byModules = kept[modules] or {}
    kept[modules] = byModules
    local key = tostring(debug) .. tostring(clean)
    byModules[entry] = byModules[entry] or {}
    byModules[entry][key] = byModules[entry][key] or build(entry, modules, debug, clean)
    return data.copy(byModules[entry][key])
  end
end

-- The test files, each run in a Lua process of its own, all at once (in the order given here, the
-- slowest first). The smoke test is cut into eight shares of the auras, run as TEST_SHARD=i/n.
local parts = {}
for i = 1, 8 do parts[#parts + 1] = {name = 'smoke', shard = i .. '/8'} end
for _, name in ipairs({'bundle', 'stock', 'size', 'settings', 'deploy', 'buttons', 'comprehend', 'cannibalize',
  'bandage', 'export', 'alerts', 'sync', 'lib', 'hostlog', 'source'}) do
  parts[#parts + 1] = {name = name}
end

-- One part: `lua tests/test.lua name`, the way each process below is started; it prints what the
-- test prints and fails with its error.
local function work(name)
  require('tests.' .. name)
  if timing then
    report[#report + 1] = ('timing: %6.2fs  total'):format(os.clock())
    print(table.concat(report, '\n'))
  end
end

-- All of them: buffer each one's output, then print in order which passed (one line) and the whole
-- output of those that failed. JOBS processes at a time, as many as there are processors by
-- default (tools/jobs.lua).
local function run()
  local lfs, jobs = require('lfs'), require('tools.jobs')
  -- A test file added and not listed above would never run: every file here is a part or a helper.
  local known = {test = true, sandbox = true, temp = true, shipped = true}
  for _, part in ipairs(parts) do known[part.name] = true end
  for file in lfs.dir('tests') do
    local name = file:match('^(.+)%.lua$')
    assert(not name or known[name], 'tests/' .. file .. ' is not in the list of parts in tests/test.lua')
  end
  local first = -1
  while arg[first - 1] do first = first - 1 end
  local commands = {}
  for i, part in ipairs(parts) do
    commands[i] = ('TEST_SHARD=%s %s tests/test.lua %s'):format(part.shard or '1/1', arg[first], part.name)
  end
  local start, count = os.time(), jobs.count()
  local results, failed = jobs.run(commands, count), {}
  for i, part in ipairs(parts) do
    local label = part.name .. (part.shard and ' ' .. part.shard or '')
    if results[i].status == 0 then
      print('ok   ' .. label)
      if timing then
        for line in results[i].output:gmatch('timing:[^\n]*') do print((line:gsub('^timing: ', 'timing: ' .. label .. ' ', 1))) end
      end
    else
      failed[#failed + 1] = label
      print('FAIL ' .. label .. '\n' .. results[i].output)
    end
  end
  if timing then print(('timing: %d seconds on the clock, %d processes at a time'):format(os.time() - start, count)) end
  if #failed > 0 then
    print(('%d of %d test parts failed: %s'):format(#failed, #parts, table.concat(failed, ', ')))
    os.exit(1)
  end
end

if arg[1] then work(arg[1]) else run() end
