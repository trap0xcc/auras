-- make lint: luacheck over the code a release build carries, the same kind of review wago.io runs on
-- an upload. Every aura is built as `make export` builds it (debug code removed),
-- each of its code fields is written to a file of its own, and luacheck reads them all.
--
-- Not reported: reading a global luacheck does not know (the game's API is all such globals, so
-- wago's list of them decides, not ours), and lines over 120 characters (rows of item data).
-- Everything else fails: unused locals and arguments, globals set, shadowing, syntax errors.
--
-- `-- luacheck:` comments in the code are ignored, as wago.io ignores them (seen 2026-12-07):
-- the review here must not look cleaner than wago's. Wago also reports reading `_G` and game or
-- addon globals missing from its list for WoW Forever (AuctionHouseFrame, Auctionator,
-- issecretvalue...); those are known and accepted, and not checked here.
local lfs = require('lfs')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local code = require('tools.code')

local modules = bundle.modules('.')
local dir = os.tmpname()
os.remove(dir)
assert(lfs.mkdir(dir))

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
      local name = ('%s/%04d %s %s'):format(dir, n, e.data.id:gsub('[^%w]+', '-'), path:gsub('[^%w]+', '-'))
      local f = assert(io.open(name .. '.lua', 'w'))
      f:write(text, '\n')
      f:close()
    end)
  end
end

local function clean(status) return status == 0 or status == true end
local ok = clean(os.execute(("luacheck --codes --no-color --quiet --std lua51 --globals aura_env WeakAuras --ignore 113 631 -- '%s'"):format(dir)))
os.execute(("rm -rf -- '%s'"):format(dir))
-- The tooling too, for what is plainly a mistake (an unused local, argument or value). Shadowing
-- and line length are left alone: the tools reuse short names on purpose.
local tools = clean(os.execute('luacheck --codes --no-color --quiet --std lua51 --no-max-line-length --ignore 421 431 432 542 -- tools'))
-- And the tests, the same way, except that their mocks take arguments they do not use (212) and
-- they set and read the game's globals, as the code under test does (111 112 113 122).
local tests = clean(os.execute('luacheck --codes --no-color --quiet --std lua51 --no-max-line-length --ignore 421 431 432 542 212 111 112 113 122 -- tests'))
if not ok then io.stderr:write('lint: luacheck found the problems above (' .. n .. ' code fields read)\n') end
if not tools then io.stderr:write('lint: luacheck found the problems above in tools/\n') end
if not tests then io.stderr:write('lint: luacheck found the problems above in tests/\n') end
if not (ok and tools and tests) then os.exit(1) end
print('lint: ' .. n .. ' code fields, tools/ and tests/, nothing to report')
