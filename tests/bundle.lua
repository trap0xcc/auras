local data = require('tools.data')
local fs = require('tools.fs')
local model = require('companion.Model')
local repo = require('tools.repo')
local sync = require('tools.sync')
local bundle = require('tools.bundle')
local temp = require('tests.temp')
local sandbox = require('tests.sandbox')
local function fails(fn, pattern)
  local ok, err = pcall(fn)
  assert(not ok and tostring(err):match(pattern), tostring(err))
end

-- What an author does by hand: write source("...", "libs") for fields that call require(), or
-- source("...", "library") for the library aura's init.
local function opt_in(auras, entry, mode, ...)
  local raw, refs = data.definition(entry.path, true)
  for _, path in ipairs({...}) do
    local t = raw
    for i = 1, #path - 1 do t = t[path[i]] end
    local ref = assert(refs[t[path[#path]]], 'not a source() field')
    local base = data.mode(ref.mode)
    ref.mode = mode == 'library' and 'library' or base and base .. '+libs' or 'libs'
  end
  fs.atomic(entry.path, repo.text(raw, refs))
  return repo.scan(auras).uids[entry.data.uid]
end

-- A fixture library aura in `auras`, built with the modules of `root`.
local function libraryAura(auras)
  local d = {id = 'Lib', uid = 'LLLLLLLLLLL', regionType = 'icon', actions = {init = {custom = '-- the library'}}}
  assert(sync.import(repo.scan(auras), {Lib = d}, {d.uid}) == 1)
  return opt_in(auras, repo.scan(auras).uids[d.uid], 'library', {'actions', 'init', 'custom'})
end

-- A game environment with the blocked names and its own _G, and no library yet.
local function game(extra)
  local env = sandbox(setmetatable(extra or {}, {__index = _G}), false, false)
  env.sent, env.printed, env.timers = {}, {}, {}
  env.WeakAuras = {ScanEvents = function(event) env.sent[#env.sent + 1] = event end}
  env.print = function(...) env.printed[#env.printed + 1] = table.concat({...}, ' ') end
  env.C_Timer = {After = function(s, fn) env.timers[#env.timers + 1] = {s, fn} end}
  return env
end
local function run(text, env, own)
  env.aura_env = own
  return setfenv(data.compile(text, 'action'), env)()
end

temp(function(root)
  local lib = root .. '/lib/'
  local function leaf(version)
    return ([=[local value = %q
return {name = 'leaf', version = %q, dependencies = {}, init = function()
  count = count + 1
  return {version = value}
end}]=]):format(version, version)
  end
  fs.atomic(lib .. 'leaf.lua', leaf('1.2.3'))
  fs.atomic(lib .. 'branch.lua', [[return {name = 'branch', version = '1.0.0-rc.1+fixture', dependencies = {'leaf'}, init = function(require)
    return {leaf = require('leaf'), state = function(state) return state.value end}
  end}]])
  local auras = root .. '/auras'
  local d = {id = 'Test', uid = 'AAAAAAAAAAA', regionType = 'icon', unknown = 'do not wrap',
    actions = {init = {custom = [[local lib = require('branch')
local state = aura_env
state.callback = function() return lib.state(state), lib.leaf end]]},
      start = {custom = 'aura_env.plain = true'}},
    triggers = {{trigger = {custom = [[function(a, ...) return require('branch').leaf, a, ... end]],
      customVariables = [[{ value = 1 }]]}}}}
  fs.mkdir(auras)
  local library = libraryAura(auras)
  assert(sync.import(repo.scan(auras), {Test = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  local deps = entry.dir .. '/dependencies.lua'
  fs.atomic(deps, 'return {"branch"}\n')
  entry = opt_in(auras, entry, 'libs', {'actions', 'init', 'custom'}, {'triggers', 1, 'trigger', 'custom'})
  local modules = bundle.modules(root)
  local lib1, old = bundle.build(library, modules), bundle.build(entry, modules)
  assert(old.unknown == 'do not wrap' and old.actions.start.custom == 'aura_env.plain = true') -- not opted in
  assert(old.triggers[1].trigger.customVariables == '{ value = 1 }')
  local function trigger(def, env) return run('return ' .. def.triggers[1].trigger.custom, env, {}) end

  -- An aura whose init runs before the library's waits; the library runs it, with the aura's own
  -- aura_env, before it is published, then tells every trigger it is there.
  local env = game({count = 0})
  local a = {value = 1}
  run(old.actions.init.custom, env, a)
  assert(a.callback == nil and #env.TrapAurasWaiting == 1 and env.TrapAurasLibrary == nil)
  assert(trigger(old, env)(3) == nil, 'no library: the trigger answers nothing')
  run(lib1.actions.init.custom, env, {value = 'the library'})
  assert(a.callback() == 1 and env.TrapAurasWaiting == nil and env.TrapAurasLibrary and env.sent[1] == 'TRAP_LIBRARY')
  local aLeaf, x, y, z = trigger(old, env)(3, nil, 4)
  assert(x == 3 and y == nil and z == 4 and aLeaf.version == '1.2.3')
  -- One that runs after it starts at once, and the two share one instance of each module.
  local b = {value = 2}
  run(old.actions.init.custom, env, b)
  assert(b.callback() == 2 and select(2, b.callback()) == aLeaf and env.count == 1 and env.require == require)
  -- Nothing waited for ten seconds and found no library, so no message.
  assert(#env.timers == 1 and #env.printed == 0)
  env.timers[1][2]()
  assert(#env.printed == 0)

  -- No library at all: the aura stays quiet and one line in chat says why.
  local missing = game({count = 0})
  run(old.actions.init.custom, missing, {value = 1})
  run(old.actions.init.custom, missing, {value = 2})
  assert(#missing.timers == 1 and missing.timers[1][1] == 10)
  missing.timers[1][2]()
  assert(#missing.printed == 1 and missing.printed[1]:find('Trap - Library aura is missing', 1, true))

  -- A waiting aura whose init fails does not stop the others or the library; its error comes later.
  local broken = game({count = 0})
  local started = false
  broken.TrapAurasWaiting = {{bundle.id(modules), function() error('first fails') end},
    {bundle.id(modules), function(get) started = get('leaf').version == '1.2.3' end}}
  run(lib1.actions.init.custom, broken, {})
  assert(started and broken.TrapAurasLibrary and broken.sent[1] == 'TRAP_LIBRARY' and #broken.timers == 1)
  fails(broken.timers[1][2], 'first fails')

  -- Built with another library: the aura does not run, and the library says so once.
  fs.atomic(lib .. 'leaf.lua', leaf('2.0.0'))
  local newer = bundle.build(entry, bundle.modules(root))
  assert(bundle.id(bundle.modules(root)) ~= bundle.id(modules))
  local c = {value = 3}
  run(newer.actions.init.custom, env, c)
  run(newer.actions.init.custom, env, {value = 4})
  assert(c.callback == nil and #env.printed == 1 and env.printed[1]:find('another version', 1, true))
  assert(trigger(newer, env)() == nil)
  -- ... and with the library it was built with, it does.
  local fresh = game({count = 0})
  run(bundle.build(library, bundle.modules(root)).actions.init.custom, fresh, {})
  run(newer.actions.init.custom, fresh, c)
  assert(select(2, c.callback()).version == '2.0.0')

  -- Pull takes back only the authored code, whatever happened to the generated part.
  local edited, editedLib = data.copy(newer), bundle.build(library, bundle.modules(root))
  edited.actions.init.custom = edited.actions.init.custom:gsub('local trapId =', 'local broken %% =')
  editedLib.actions.init.custom = editedLib.actions.init.custom:gsub('local modules =', 'local broken %% =')
  local authored, authoredLib = data.read(entry.path), data.read(library.path)
  for _ = 1, 2 do
    local live = {Test = edited, Lib = editedLib}
    assert(sync.pull(repo.scan(auras), live, model.live(live)) == 2)
    assert(data.read(entry.path) == authored and data.read(deps) == 'return {"branch"}\n')
    assert(data.read(library.path) == authoredLib and data.read(library.dir .. '/code/action-init.lua') == '-- the library\n')
    assert(data.serialize(bundle.build(repo.scan(auras).uids[d.uid], bundle.modules(root))) == data.serialize(newer))
  end
  -- A field built before the library aura (bundle:1) still comes back.
  local v1 = {actions = {init = {custom = '--[=[TrapAuras:bundle:1:chunk]=]\nlocal require = (function()\n  return 1\nend)()\n'
    .. '--[=[TrapAuras:authored:1]=]\naura_env.x = 1\n--[=[TrapAuras:end:1]=]'}},
    triggers = {{trigger = {custom = '--[=[TrapAuras:bundle:1:function]=]\n(function()\nlocal require = (function()\n  return 1\nend)()\n'
    .. '--[=[TrapAuras:authored:1]=]\nreturn (\nfunction() return 2 end\n--[=[TrapAuras:end:1]=]\n)\nend)()'}}}}
  bundle.reverse(v1, 'fixture', true)
  assert(v1.actions.init.custom == 'aura_env.x = 1' and v1.triggers[1].trigger.custom == 'function() return 2 end')
  local malformed = data.copy(old)
  malformed.actions.init.custom = malformed.actions.init.custom:gsub('TrapAuras:end:1', 'TrapAuras:end:999')
  fails(function() bundle.reverse(malformed, 'fixture', true) end, 'malformed')
  local retailed = data.copy(old)
  retailed.actions.init.custom = retailed.actions.init.custom .. '\n'
  fails(function() bundle.reverse(retailed, 'fixture', true) end, 'bad tail')
  for _, marker in ipairs({'--[=[TrapAuras:authored:1]=]', '--[=[TrapAuras:bundle:2:chunk]=]'}) do
    local twice = data.copy(old)
    twice.actions.init.custom = twice.actions.init.custom:gsub('%-%-%[=%[TrapAuras:authored:1%]=%]\n', function(m) return m .. 'x = 1\n' .. marker .. '\n' end, 1)
    fails(function() bundle.reverse(twice, 'fixture', true) end, marker:find('authored', 1, true) and 'second authored marker' or 'second bundle marker')
  end
  fails(function() bundle.reverse(data.copy(old), 'fixture', false) end, 'already bundled')
  fs.atomic(deps, 'return {"leaf"}')
  fails(function() bundle.build(entry, bundle.modules(root)) end, 'requires undeclared module branch')
  fs.atomic(deps, 'return {"missing"}')
  fails(function() bundle.build(entry, bundle.modules(root)) end, 'missing module missing')
  fs.atomic(deps, 'return {"branch"}')
  entry = opt_in(auras, repo.scan(auras).uids[d.uid], 'libs', {'triggers', 1, 'trigger', 'customVariables'})
  fails(function() bundle.build(entry, bundle.modules(root)) end, 'statement and function code')
  fs.atomic(lib .. 'leaf.lua', "return {name='leaf',version='1.0.0',dependencies={'branch'},init=function() return {} end}")
  fails(function() bundle.modules(root) end, 'cycle')
  fs.atomic(lib .. 'leaf.lua', leaf('01.0.0'))
  fails(function() bundle.modules(root) end, 'semantic version')
  fs.atomic(lib .. 'leaf.lua', leaf('1.0.0-01'))
  fails(function() bundle.modules(root) end, 'semantic version')    -- nor in a pre-release number
end)
temp(function(root)
  -- The debug flag is fixed when the library is built and reaches modules as `build`; a debug-only
  -- module is in the debug library only. The id is the same for both.
  fs.atomic(root .. '/lib/probe.lua',
    "return {name = 'probe', version = '1.0.0', dependencies = {}, init = function(require, build) return {debug = build.debug} end}")
  fs.atomic(root .. '/lib/noisy.lua', "return {name = 'noisy', dependencies = {}, debugOnly = true, init = function() return {} end}")
  local auras = root .. '/auras'
  fs.mkdir(auras)
  local library = libraryAura(auras)
  local modules = bundle.modules(root)
  local function probe(debug)
    local text = bundle.build(library, modules, debug).actions.init.custom
    local env = game()
    run(text, env, {})
    return env.TrapAurasLibrary.require('probe'), text
  end
  local release, releaseText = probe(false)
  local debug, debugText = probe(true)
  assert(release.debug == false and debug.debug == true)
  assert(not releaseText:find('noisy', 1, true) and debugText:find('["noisy"]', 1, true) and not debugText:find('debugOnly', 1, true))
  local id, without = bundle.id(modules), {}
  for name, m in pairs(modules) do if name ~= 'noisy' then without[name] = m end end
  assert(bundle.id(without) == id and releaseText:find(id, 1, true) and debugText:find(id, 1, true), 'one id for both builds; a debug-only module is no part of it')
  local live = {Lib = bundle.build(library, modules, true)}
  bundle.reverse(live.Lib, 'fixture', true) -- reversal ignores the flag
  assert(live.Lib.actions.init.custom == '-- the library')
  -- The library's own code can use its modules (it runs before the waiting auras start); only ones
  -- that exist.
  fs.atomic(library.dir .. '/code/action-init.lua', "aura_env.probe = require('probe')\n")
  local env = game()
  local started
  env.TrapAurasWaiting = {{bundle.id(modules), function() started = env.TrapAurasLibrary end}}
  local own = {}
  run(bundle.build(repo.scan(auras).uids['LLLLLLLLLLL'], modules).actions.init.custom, env, own)
  assert(own.probe.debug == false and started == nil and env.TrapAurasLibrary, 'its own code first, then the waiting, then published')
  fs.atomic(library.dir .. '/code/action-init.lua', "local x = require('nope')\n")
  fails(function() bundle.build(repo.scan(auras).uids['LLLLLLLLLLL'], modules) end, 'missing module nope')
end)
temp(function(root)
  -- A failing initializer raises, publishes nothing, and a later request retries.
  fs.atomic(root .. '/lib/flaky.lua',
    "return {name = 'flaky', version = '1.0.0', dependencies = {}, init = function() if broken then error('boom') end return {ok = true} end}")
  local auras = root .. '/auras'
  local d = {id = 'Flaky', uid = 'CCCCCCCCCCC', regionType = 'icon',
    actions = {init = {custom = "aura_env.flaky = require('flaky')"}}}
  fs.mkdir(auras)
  local library = libraryAura(auras)
  assert(sync.import(repo.scan(auras), {Flaky = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"flaky"}\n')
  entry = opt_in(auras, entry, 'libs', {'actions', 'init', 'custom'})
  local modules = bundle.modules(root)
  local code = bundle.build(entry, modules).actions.init.custom
  local env = game({broken = true})
  run(bundle.build(library, modules).actions.init.custom, env, {})
  local own = {}
  local ok, err = pcall(run, code, env, own)
  assert(not ok and tostring(err):find('boom', 1, true))
  env.broken = false
  run(code, env, own)
  assert(own.flaky.ok == true)
end)
temp(function(root)
  -- Only fields marked "libs" get the lookup, and a mark that cannot take effect is an error.
  fs.atomic(root .. '/lib/probe.lua', "return {name = 'probe', version = '1.0.0', dependencies = {}, init = function() return {} end}")
  local auras = root .. '/auras'
  local d = {id = 'Rules', uid = 'DDDDDDDDDDD', regionType = 'icon',
    actions = {init = {custom = "aura_env.p = require('probe')"}, start = {custom = 'aura_env.plain = true'}},
    triggers = {{trigger = {custom = 'function() return true end'}}}}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), {Rules = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  local flagged = opt_in(auras, entry, 'libs', {'actions', 'init', 'custom'})
  fails(function() bundle.build(flagged, bundle.modules(root)) end, 'needs a dependencies.lua')
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"probe"}\n')
  flagged = repo.scan(auras).uids[d.uid]
  local built = bundle.build(flagged, bundle.modules(root))
  assert(built.actions.init.custom:find('TrapAuras:bundle:2:chunk', 1, true))
  assert(built.actions.start.custom == 'aura_env.plain = true')
  assert(built.triggers[1].trigger.custom == 'function() return true end')
  -- The aura's own aura_env is kept for a later run only where the code uses it.
  assert(built.actions.init.custom:find('local aura_env=aura_env', 1, true))
  local raw, refs = data.definition(flagged.path, true)
  local token = {}
  refs[token] = {name = 'x.lua', mode = 'libs', libs = true}
  raw.unknown = token
  fs.atomic(flagged.dir .. '/x.lua', 'return 1\n')
  fs.atomic(flagged.path, repo.text(raw, refs))
  fails(function() bundle.build(repo.scan(auras).uids[d.uid], bundle.modules(root)) end, 'executable code fields')
end)
print('dependency and reversible bundle tests passed')

-- Release builds: debug blocks are removed, and the log module is left out of the library.
do
  local modules = bundle.modules('.')
  assert(bundle.strip('a\n--@debug@\nb\n--@end-debug@\nc') == 'a\nc')
  fails(function() bundle.strip('--@debug@\nx') end, 'unterminated')
  fails(function() bundle.strip('--@end-debug@') end, 'without')
  fails(function() bundle.strip('--@debug@\n--@debug@\n--@end-debug@\n--@end-debug@') end, 'nested')
  -- Minifying drops comments and the space tokens do not need, keeps a newline where there was
  -- one, and keeps strings exactly.
  assert(bundle.minify('a\n  -- note\n--[[ long\n  comment ]]\nb') == 'a\nb', 'comments go')
  assert(bundle.minify('local x = f( a , "  -- s" ) -- c\n  return x .. 1 .. y - -z') == 'local x=f(a,"  -- s")\nreturn x..1 ..y- -z')
  assert(bundle.minify("t = {[ [[\n  a]] ] = 'q\\'' , 1.5e3, .5, 0x1F}") == "t={[ [[\n  a]]]='q\\'',1.5e3,.5,0x1F}")
  local function entry(id) for _, e in ipairs(require('tests.shipped').entries) do if not e.ref and e.data.id == id then return e end end end
  local camp = entry('General - Camp Item')
  local function field(def) return def.triggers[3].trigger.custom end
  local release, debug = field(bundle.build(camp, modules, false)), field(bundle.build(camp, modules, true))
  assert(not release:find('log', 1, true) and not release:find('@debug@', 1, true), 'no logging code in a release build')
  assert(debug:find('require("log")', 1, true), 'a debug build keeps it')
  local library = entry('Trap - Library')
  local releaseLib, debugLib = bundle.build(library, modules, false).actions.init.custom, bundle.build(library, modules, true).actions.init.custom
  assert(not releaseLib:find('["log"]', 1, true) and not releaseLib:find('TrapAurasLog', 1, true) and debugLib:find('["log"]', 1, true))
  -- macro-item requires only the log, in debug blocks: in a release build it takes no require
  local tip = releaseLib:sub(releaseLib:find('["macro-item"]', 1, true), -1)
  assert(tip:match('^[^\n]*\n[^\n]*\n([^\n]*)') == 'init=function()', 'macro-item takes no require: ' .. tip:sub(1, 80))
  -- The library carries every module: none is left for an aura to carry.
  for name, m in pairs(modules) do
    assert(debugLib:find(('[%q] = function()'):format(name), 1, true), 'the library lacks ' .. name)
    assert(m.debugOnly or releaseLib:find(('[%q]='):format(name), 1, true) or releaseLib:find(('[%q] = function()'):format(name), 1, true), 'the release library lacks ' .. name)
  end
  -- Every built aura says where it comes from and which version it is (its Information tab and the
  -- import window show them); neither is source, so a pull drops them again.
  local pots = bundle.build(entry('General - Pots'), modules, false)
  assert(pots.url == data.url and pots.semver == data.version(), 'a built aura carries the pack\'s address and version')
  local back = repo.clean({id = 'x', url = data.url, semver = '1.2.3'})
  assert(back.url == nil and back.semver == nil, 'and they do not come back into the source')
  assert(repo.clean({id = 'x', url = 'https://example.com/mine'}).url == 'https://example.com/mine', 'an address of your own is kept')
end

-- No release build of any aura carries logging or debug markers; debug builds still do for the ones that log.
do
  local modules = bundle.modules('.')
  local code = require('tools.code')
  local logged = 0
  for _, e in ipairs(require('tests.shipped').entries) do
    if not e.ref then
      local function scan(debug, check)
        code.visit(bundle.build(e, modules, debug), function(t, k) check(t[k]) end)
      end
      scan(false, function(text)
        assert(not text:find('TrapAurasLog', 1, true) and not text:find('log.print', 1, true) and not text:find('@debug@', 1, true)
          and not text:find('@end-debug@', 1, true) and not text:find('["log"]', 1, true), e.data.id .. ': logging in a release build')
      end)
      scan(true, function(text) if text:find('["log"]', 1, true) then logged = logged + 1 end end)
    end
  end
  assert(logged == 1, 'the debug library must include the log module')
end

-- Pulling from a release install must not delete the repo's debug blocks.
temp(function(root)
  fs.atomic(root .. '/lib/probe.lua', "return {name = 'probe', version = '1.0.0', dependencies = {}, init = function() return {} end}")
  local auras = root .. '/auras'
  local source = "aura_env.probe = require('probe')\n--@debug@\naura_env.debugging = true\n--@end-debug@\n"
  local d = {id = 'Dbg', uid = 'DDDDDDDDDDD', regionType = 'icon', actions = {init = {custom = source}}}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), {Dbg = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"probe"}\n')
  entry = opt_in(auras, entry, 'libs', {'actions', 'init', 'custom'})
  local file = entry.dir .. '/' .. 'code/action-init.lua'
  local before = data.read(file)
  assert(before:find('@debug@', 1, true))
  local live = bundle.build(entry, bundle.modules(root), false)      -- a DEBUG=0 install
  assert(not live.actions.init.custom:find('debugging', 1, true))
  live.uid, live.id = d.uid, 'Dbg'
  local displays = {Dbg = live}
  sync.pull(repo.scan(auras), displays, model.live(displays))
  assert(data.read(file) == before, 'the debug block was pulled away')
  live = bundle.build(repo.scan(auras).uids[d.uid], bundle.modules(root), true) -- a debug install pulls as before
  live.uid, live.id = d.uid, 'Dbg'
  displays = {Dbg = live}
  sync.pull(repo.scan(auras), displays, model.live(displays))
  assert(data.read(file) == before)
end)

-- A "libs" field whose only require() is in a debug block needs no lookup in a release build.
temp(function(root)
  fs.atomic(root .. '/lib/probe.lua', "return {name = 'probe', version = '1.0.0', dependencies = {}, init = function() return {} end}")
  local auras = root .. '/auras'
  local d = {id = 'Quiet', uid = 'QQQQQQQQQQQ', regionType = 'icon',
    actions = {init = {custom = "--@debug@\naura_env.p = require('probe')\n--@end-debug@\naura_env.x = 1\n"}}}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), {Quiet = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"probe"}\n')
  entry = opt_in(auras, entry, 'libs', {'actions', 'init', 'custom'})
  local modules = bundle.modules(root)
  local release, debug = bundle.build(entry, modules, false).actions.init.custom, bundle.build(entry, modules, true).actions.init.custom
  assert(not release:find('TrapAuras:bundle', 1, true) and release:find('aura_env.x = 1', 1, true), release)
  assert(debug:find('TrapAuras:bundle', 1, true), 'a debug build has the lookup')
end)

-- Every module of the library initialises (no missing member at load time), release and debug, in a
-- game that answers everything with something.
do
  local modules = bundle.modules('.')
  local library
  for _, e in ipairs(require('tests.shipped').entries) do if not e.ref and e.data.id == 'Trap - Library' then library = e end end
  local hole = {}
  hole.__index = function() return setmetatable({}, hole) end
  hole.__call = function() return setmetatable({}, hole) end
  local checked = 0
  for _, debug in ipairs({false, true}) do
    local env = sandbox(setmetatable({}, {__index = function(_, name)
      local v = _G[name]
      if v ~= nil or name:match('^TrapAuras') then return v end
      return setmetatable({}, hole)
    end}), debug, false)
    env.WeakAuras = {ScanEvents = function() end}
    setfenv(data.compile(bundle.build(library, modules, debug).actions.init.custom, 'Trap - Library'), env)()
    for name, m in pairs(modules) do
      if debug or not m.debugOnly then env.TrapAurasLibrary.require(name); checked = checked + 1 end
    end
  end
  assert(checked > 50, 'modules initialised: ' .. checked)
end

-- A trigger that uses the library is run again when the library comes up (its init can come after
-- the aura's): every one lists TRAP_LIBRARY in its events, unless it runs on every frame anyway.
do
  local listed = 0
  for _, e in ipairs(require('tests.shipped').entries) do
    for _, ref in pairs(not e.ref and e.refs or {}) do
      if ref.libs and data.mode(ref.mode) == 'function' then
        for i, t in ipairs(e.template.triggers or {}) do
          if t.trigger and e.refs[t.trigger.custom] == ref and t.trigger.check ~= 'update' then
            local events = ' ' .. (t.trigger.events or '') .. ' '
            assert(events:find(' TRAP_LIBRARY ', 1, true), e.data.id .. ': trigger ' .. i .. ' uses the library but does not list TRAP_LIBRARY')
            listed = listed + 1
          end
        end
      end
    end
  end
  assert(listed > 60, listed)
end

-- A debug library says how many auras it started that had loaded before it (make logs shows it).
do
  local printed, ran = {}, false
  local env = setmetatable({print = function(...) printed[#printed + 1] = table.concat({...}, ' ') end,
    TrapAurasWaiting = {{bundle.id(bundle.modules('.')), function() ran = true end}}}, {__index = _G})
  sandbox(env, true)
  assert(ran and table.concat(printed, '\n'):find('started 1 auras that loaded before it', 1, true), table.concat(printed, '\n'))
end
