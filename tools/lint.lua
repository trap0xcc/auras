-- make lint: luacheck over the code a release build carries, the same kind of review wago.io runs on
-- an upload. Every aura is built as `make export` builds it (debug code removed),
-- each of its code fields is written to a file of its own, and luacheck reads them all.
--
-- Reading a global is allowed only for the names in tools/lint-globals.lua (the game's API, the
-- addons the pack looks for, the pack's own shared globals), so a misspelt function fails here
-- rather than in play. Not reported: lines over 120 characters (rows of item data). Everything
-- else fails: unused locals and arguments, globals set, shadowing, syntax errors.
--
-- `-- luacheck:` comments in the code are ignored, as wago.io ignores them (seen 2026-12-07):
-- the review here must not look cleaner than wago's. Wago also reports reading `_G` and game or
-- addon globals missing from its list for WoW Forever (AuctionHouseFrame, Auctionator,
-- issecretvalue...); those are known and accepted, and not checked here.
--
-- It runs luacheck in many processes at once (tools/jobs.lua; JOBS of them): luacheck reads each file
-- by itself, so the answer is that of one run over all of them. The tooling and tests start first, and
-- are read while the auras are built.
local lfs = require('lfs')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local code = require('tools.code')
local jobs = require('tools.jobs')

local count = jobs.count()
-- What is reviewed, each as {command, what it reads, how many files}, the biggest files first.
local function luacheck(options, target) return 'luacheck --codes --no-color --quiet --std lua51 ' .. options .. " -- '" .. target .. "'" end
local own = {}
-- The tooling, for what is plainly a mistake (an unused local, argument or value). Shadowing and line
-- length are left alone: the tools reuse short names on purpose. And the tests, the same way, except
-- that their mocks take arguments they do not use (212) and they set and read the game's globals, as
-- the code under test does (111 112 113 122). Each file is a run of its own: one process for all of
-- tests/ took longer than everything else together.
for _, root in ipairs({{'tests', '421 431 432 542 212 111 112 113 122'}, {'tools', '421 431 432 542'}}) do
  local files = {}
  for path in pairs(require('tools.fs').scan(root[1])) do
    if path:match('%.lua$') then files[#files + 1] = {path, lfs.attributes(path, 'size')} end
  end
  table.sort(files, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  for _, file in ipairs(files) do
    own[#own + 1] = {luacheck('--no-max-line-length --ignore ' .. root[2], file[1]), file[1], 1}
  end
end
local function commands(list) local out = {} for i, run in ipairs(list) do out[i] = run[1] end return out end
local waitOwn = jobs.start(commands(own), count)

local modules = bundle.modules('.')
local dir = os.tmpname()
os.remove(dir)
assert(lfs.mkdir(dir))
-- The code fields are shared out over a folder for each processor, and luacheck runs on each.
local perChunk = {}
for i = 1, count do assert(lfs.mkdir(dir .. '/' .. i)); perChunk[i] = 0 end

local n = 0
for _, e in ipairs(repo.scan('auras').entries) do
  if not e.ref then
    local d = bundle.build(e, modules, false, true)
    code.visit(d, function(t, key, path, mode)
      local text = t[key]
      -- A function or expression field is the value of a chunk, as the game loads it.
      if mode ~= 'chunk' then text = 'return ' .. text end
      -- luacheck 1.x cannot be told to ignore its comments, so they are taken out here.
      text = text:gsub('%-%-%s*luacheck:[^\n]*', '--')
      n = n + 1
      local chunk = n % count + 1
      perChunk[chunk] = perChunk[chunk] + 1
      local name = ('%s/%d/%04d %s %s'):format(dir, chunk, n, e.data.id:gsub('[^%w]+', '-'), path:gsub('[^%w]+', '-'))
      local f = assert(io.open(name .. '.lua', 'w'))
      f:write(text, '\n')
      f:close()
    end)
  end
end

-- The allowed globals go in through a config file, as a command line of a hundred names would.
local config = dir .. '/luacheckrc'
local rc = assert(io.open(config, 'w'))
rc:write('read_globals = {\n')
for _, name in ipairs(dofile('tools/lint-globals.lua')) do rc:write(('  %q,\n'):format(name)) end
rc:write('}\n')
rc:close()
local built = {}
for i = 1, count do
  built[i] = {luacheck(("--config '%s' --globals aura_env WeakAuras --ignore 631"):format(config), dir .. '/' .. i),
    'the built code', perChunk[i]}
end
local resultsBuilt = jobs.run(commands(built), count)
local resultsOwn = waitOwn()
os.execute(("rm -rf -- '%s'"):format(dir))
-- Nothing is said of a clean run; the warnings of the others are shown, and each run must have read
-- every file it was given.
local ok = true
for _, set in ipairs({{own, resultsOwn}, {built, resultsBuilt}}) do
  for i, result in ipairs(set[2]) do
    local read = tonumber(result.output:match('in (%d+) files?'))
    if result.status ~= 0 then
      ok = false
      io.stderr:write(result.output)
      io.stderr:write('lint: luacheck found the problems above in ', set[1][i][2], '\n')
    end
    assert(not ok or read == set[1][i][3], 'luacheck read ' .. tostring(read) .. ' of the ' .. set[1][i][3] .. ' files of ' .. set[1][i][2])
  end
end
if not ok then os.exit(1) end
print('lint: ' .. n .. ' code fields, tools/ and tests/, nothing to report')
