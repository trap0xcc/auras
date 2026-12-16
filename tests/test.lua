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

-- The test files, each run in a Lua process of its own, all at once (in the order given here, the
-- slowest first). The smoke test is cut into one share for each character, run as TEST_SHARD=i/n.
local parts = {}
for i = 1, 6 do parts[#parts + 1] = {name = 'smoke', shard = i .. '/6'} end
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
-- output of those that failed. TEST_JOBS processes at a time, as many as there are processors by
-- default.
local function run()
  local lfs = require('lfs')
  -- A test file added and not listed above would never run: every file here is a part or a helper.
  local known = {test = true, sandbox = true, temp = true, shipped = true}
  for _, part in ipairs(parts) do known[part.name] = true end
  for file in lfs.dir('tests') do
    local name = file:match('^(.+)%.lua$')
    assert(not name or known[name], 'tests/' .. file .. ' is not in the list of parts in tests/test.lua')
  end
  local first = -1
  while arg[first - 1] do first = first - 1 end
  local lua = arg[first]
  local dir = os.tmpname()
  os.remove(dir); assert(lfs.mkdir(dir))
  local jobs = tonumber(os.getenv('TEST_JOBS')) or tonumber(io.popen('nproc'):read('*a')) or 1
  local list = assert(io.open(dir .. '/list', 'w'))
  for i, part in ipairs(parts) do
    local script = ('%s/%d'):format(dir, i)
    local f = assert(io.open(script .. '.sh', 'w'))
    f:write(('TEST_SHARD=%s %s tests/test.lua %s >%s.out 2>&1\necho $? >%s.rc\n'):format(part.shard or '1/1', lua,
      part.name, script, script))
    f:close()
    list:write(script, '.sh\n')
  end
  list:close()
  local start = os.time()
  os.execute(("xargs -P %d -n1 sh < '%s/list'"):format(jobs, dir))
  local failed = {}
  for i, part in ipairs(parts) do
    local script = ('%s/%d'):format(dir, i)
    local function read(ext) local f = io.open(script .. ext) local s = f and f:read('*a') or '' if f then f:close() end return s end
    local label = part.name .. (part.shard and ' ' .. part.shard or '')
    if tonumber(read('.rc')) == 0 then
      print('ok   ' .. label)
      if timing then
        for line in read('.out'):gmatch('timing:[^\n]*') do print((line:gsub('^timing: ', 'timing: ' .. label .. ' ', 1))) end
      end
    else
      failed[#failed + 1] = label
      print('FAIL ' .. label .. '\n' .. read('.out'))
    end
  end
  assert(os.execute("rm -rf -- '" .. dir .. "'") == 0)
  if timing then print(('timing: %d seconds on the clock, %d processes at a time'):format(os.time() - start, jobs)) end
  if #failed > 0 then
    print(('%d of %d test parts failed: %s'):format(#failed, #parts, table.concat(failed, ', ')))
    os.exit(1)
  end
end

if arg[1] then work(arg[1]) else run() end
