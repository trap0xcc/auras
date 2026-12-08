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

-- What an author does by hand: write source("...", "libs") for fields that call require().
local function opt_in(auras, entry, ...)
  local raw, refs = data.definition(entry.path, true)
  for _, path in ipairs({...}) do
    local t = raw
    for i = 1, #path - 1 do t = t[path[i]] end
    local ref = assert(refs[t[path[#path]]], 'not a source() field')
    local base = data.mode(ref.mode)
    ref.mode = base and base .. '+libs' or 'libs'
  end
  fs.atomic(entry.path, repo.text(raw, refs))
  return repo.scan(auras).uids[entry.data.uid]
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
      customVariables = [[{ value = require('branch').leaf.version }]]}}}}
  local db = {Test = d}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), db, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  local deps = entry.dir .. '/dependencies.lua'
  fs.atomic(deps, 'return {"branch"}\n')
  entry = opt_in(auras, entry, {'actions', 'init', 'custom'}, {'triggers', 1, 'trigger', 'custom'},
    {'triggers', 1, 'trigger', 'customVariables'})
  local old = bundle.build(entry, bundle.modules(root))
  assert(old.unknown == 'do not wrap' and old.actions.start.custom == 'aura_env.plain = true') -- not opted in
  local env = sandbox(setmetatable({count = 0}, {__index = _G})); env._G = env
  local function activate(def, value)
    local state = {value = value}
    env.aura_env = state
    setfenv(data.compile(def.actions.init.custom, 'action'), env)()
    local t = def.triggers[1].trigger
    local run = setfenv(data.compile('return ' .. t.custom, 'trigger'), env)()
    local vars = setfenv(data.compile('return ' .. t.customVariables, 'variables'), env)()
    local leaf, a, b, c = run(3, nil, 4)
    assert(a == 3 and b == nil and c == 4 and vars.value == leaf.version)
    return state, leaf
  end
  local a, aLeaf = activate(old, 1)
  local b, bLeaf = activate(old, 2)
  assert(a.callback() == 1 and b.callback() == 2 and aLeaf == bLeaf and env.count == 1 and env.require == require)
  fs.atomic(lib .. 'leaf.lua', leaf('2.0.0'))
  local newer = bundle.build(entry, bundle.modules(root))
  local c, cLeaf = activate(newer, 3)
  assert(cLeaf ~= aLeaf and cLeaf.version == '2.0.0' and aLeaf.version == '1.2.3' and env.count == 2)
  assert(c.callback() == 3 and a.callback() == 1)
  local edited = data.copy(newer)
  edited.actions.init.custom = edited.actions.init.custom:gsub('local modules =', 'local broken %% =')
  local authored = data.read(entry.path)
  for _ = 1, 2 do
    local live = {Test = edited}
    assert(sync.pull(repo.scan(auras), live, model.live(live)) == 1)
    assert(data.read(entry.path) == authored and data.read(deps) == 'return {"branch"}\n')
    assert(data.serialize(bundle.build(repo.scan(auras).uids[d.uid], bundle.modules(root))) == data.serialize(newer))
  end
  local malformed = data.copy(old)
  malformed.actions.init.custom = malformed.actions.init.custom:gsub('TrapAuras:end:1', 'TrapAuras:end:999')
  fails(function() bundle.reverse(malformed, 'fixture', true) end, 'malformed')
  fails(function() bundle.reverse(data.copy(old), 'fixture', false) end, 'already bundled')
  fs.atomic(deps, 'return {"leaf"}')
  fails(function() bundle.build(entry, bundle.modules(root)) end, 'requires undeclared module branch')
  fs.atomic(deps, 'return {"missing"}')
  fails(function() bundle.build(entry, bundle.modules(root)) end, 'missing module missing')
  fs.atomic(lib .. 'leaf.lua', "return {name='leaf',version='1.0.0',dependencies={'branch'},init=function() return {} end}")
  fails(function() bundle.modules(root) end, 'cycle')
  fs.atomic(lib .. 'leaf.lua', leaf('01.0.0'))
  fails(function() bundle.modules(root) end, 'semantic version')
end)
temp(function(root)
  -- The debug flag is fixed at build time and reaches modules as `build`.
  fs.atomic(root .. '/lib/probe.lua',
    "return {name = 'probe', version = '1.0.0', dependencies = {}, init = function(require, build) return {debug = build.debug} end}")
  local auras = root .. '/auras'
  local d = {id = 'Probe', uid = 'BBBBBBBBBBB', regionType = 'icon',
    actions = {init = {custom = "aura_env.probe = require('probe')"}}}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), {Probe = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"probe"}\n')
  entry = opt_in(auras, entry, {'actions', 'init', 'custom'})
  local modules = bundle.modules(root)
  local env = sandbox(setmetatable({}, {__index = _G})); env._G = env
  local function run(def)
    env.aura_env = {}
    setfenv(data.compile(def.actions.init.custom, 'action'), env)()
    return env.aura_env.probe
  end
  local release, debug = run(bundle.build(entry, modules)), run(bundle.build(entry, modules, true))
  assert(release.debug == false and debug.debug == true and release ~= debug)
  assert(run(bundle.build(entry, modules, true)) == debug) -- same flag still shares one instance
  local live = {Probe = bundle.build(entry, modules, true)}
  bundle.reverse(live.Probe, 'fixture', true) -- reversal ignores the flag
  assert(live.Probe.actions.init.custom == "aura_env.probe = require('probe')")
end)
temp(function(root)
  -- A failing initializer raises, publishes nothing, and a later request retries.
  fs.atomic(root .. '/lib/flaky.lua',
    "return {name = 'flaky', version = '1.0.0', dependencies = {}, init = function() if broken then error('boom') end return {ok = true} end}")
  local auras = root .. '/auras'
  local d = {id = 'Flaky', uid = 'CCCCCCCCCCC', regionType = 'icon',
    actions = {init = {custom = "aura_env.flaky = require('flaky')"}}}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), {Flaky = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"flaky"}\n')
  entry = opt_in(auras, entry, {'actions', 'init', 'custom'})
  local code = bundle.build(entry, bundle.modules(root)).actions.init.custom
  local env = sandbox(setmetatable({aura_env = {}, broken = true}, {__index = _G})); env._G = env
  local ok, err = pcall(setfenv(data.compile(code, 'action'), env))
  assert(not ok and tostring(err):find('boom', 1, true))
  env.broken = false
  setfenv(data.compile(code, 'action'), env)()
  assert(env.aura_env.flaky.ok == true)
end)
temp(function(root)
  -- Only fields marked "libs" get the loader, and a mark that cannot take effect is an error.
  fs.atomic(root .. '/lib/probe.lua', "return {name = 'probe', version = '1.0.0', dependencies = {}, init = function() return {} end}")
  local auras = root .. '/auras'
  local d = {id = 'Rules', uid = 'DDDDDDDDDDD', regionType = 'icon',
    actions = {init = {custom = "aura_env.p = require('probe')"}, start = {custom = 'aura_env.plain = true'}},
    triggers = {{trigger = {custom = 'function() return true end'}}}}
  fs.mkdir(auras)
  assert(sync.import(repo.scan(auras), {Rules = d}, {d.uid}) == 1)
  local entry = repo.scan(auras).uids[d.uid]
  local flagged = opt_in(auras, entry, {'actions', 'init', 'custom'})
  fails(function() bundle.build(flagged, bundle.modules(root)) end, 'needs a dependencies.lua')
  fs.atomic(entry.dir .. '/dependencies.lua', 'return {"probe"}\n')
  flagged = repo.scan(auras).uids[d.uid]
  local built = bundle.build(flagged, bundle.modules(root))
  assert(built.actions.init.custom:find('TrapAuras:bundle', 1, true))
  assert(built.actions.start.custom == 'aura_env.plain = true')
  assert(built.triggers[1].trigger.custom == 'function() return true end')
  local raw, refs = data.definition(flagged.path, true)
  local token = {}
  refs[token] = {name = 'x.lua', mode = 'libs', libs = true}
  raw.unknown = token
  fs.atomic(flagged.dir .. '/x.lua', 'return 1\n')
  fs.atomic(flagged.path, repo.text(raw, refs))
  fails(function() bundle.build(repo.scan(auras).uids[d.uid], bundle.modules(root)) end, 'executable code fields')
end)
print('dependency and reversible bundle tests passed')

-- Release builds: debug blocks are removed, a module only they used is left out, and library members
-- nothing uses are pruned from each field.
do
  local repo, modules = require('tools.repo'), bundle.modules('.')
  assert(bundle.strip('a\n--@debug@\nb\n--@end-debug@\nc') == 'a\nc')
  fails(function() bundle.strip('--@debug@\nx') end, 'unterminated')
  fails(function() bundle.strip('--@end-debug@') end, 'without')
  local function entry(id) for _, e in ipairs(repo.scan('auras').entries) do if not e.ref and e.data.id == id then return e end end end
  local camp = entry('General - Camp Item')
  local function field(def) return def.triggers[3].trigger.custom end
  local release, debug = field(bundle.build(camp, modules, false)), field(bundle.build(camp, modules, true))
  assert(not release:find('TrapAurasLog', 1, true) and not release:find('log.print', 1, true) and not release:find('@debug@', 1, true)
    and not release:find('["log"]', 1, true), 'no logging code in a release build')
  assert(debug:find('TrapAurasLog', 1, true) and debug:find('["log"]', 1, true), 'a debug build keeps it')
  assert(#release < #debug)
  -- Unused members are pruned: nothing in Pots calls potion-tiers' own grace or active (only its tests do).
  local pots = bundle.build(entry('General - Pots'), modules, false)
  local trigger = pots.triggers[1].trigger.custom
  assert(trigger:find('function M.count', 1, true) and trigger:find('function M.update', 1, true))
  assert(not trigger:find('return tiers.grace(level, maxGrace, 60)', 1, true), 'unused member left in')
  assert(not trigger:find('M.categories', 1, true) and not trigger:find('food-tiers', 1, true), 'unused module left in')
  -- Every built aura says where it comes from and which version it is (its Information tab and the
  -- import window show them); neither is source, so a pull drops them again.
  local d = require('tools.data')
  assert(pots.url == d.url and pots.semver == d.version(), 'a built aura carries the pack\'s address and version')
  local back = repo.clean({id = 'x', url = d.url, semver = '1.2.3'})
  assert(back.url == nil and back.semver == nil, 'and they do not come back into the source')
  assert(repo.clean({id = 'x', url = 'https://example.com/mine'}).url == 'https://example.com/mine', 'an address of your own is kept')
  -- A member is kept for uses through its own module, not for the same name in another: the trinket
  -- icon calls action-icon's `item` only, and nothing there asks either library's `itemReady`.
  local trinket = bundle.build(entry('General - Use Trinket 1'), modules, false).triggers[3].trigger.custom
  assert(trinket:find('function M.item(', 1, true) and not trinket:find('function M.itemReady', 1, true), 'a member only another member of the same name would use')
  -- ... and the elixir icons do not carry consumable-lines' `count` just because tiers has one too.
  local elixir = bundle.build(entry('General - Elixir 1'), modules, false).triggers[1].trigger.custom
  assert(elixir:find('function M.offers', 1, true) and not elixir:find('function M.count(line', 1, true), 'a name shared with another library')
  -- A comment is not a use: restock-tip's header names M.search, yet only the shopping list searches.
  assert(trigger:find('function M.install', 1, true) and not trigger:find('function M.search', 1, true), 'a member only a comment names')
  local list = bundle.build(entry('General - Shopping List'), modules, false).actions.init.custom
  assert(list:find('function M.searchAll', 1, true), 'a member that is called is kept')
  -- That reading of library code assumes no library string holds `--`; one that did would be cut
  -- short with the comments, and the module would no longer compile.
  for name, m in pairs(modules) do
    local bare = m.source:gsub('%-%-%[%[.-%]%]', ''):gsub('%-%-[^\n]*', '')
    assert(loadstring(bare, name), 'lib/' .. name .. '.lua: a string holds "--", which the pruner reads as a comment')
  end
end

-- No release build of any aura carries logging or debug markers; debug builds still do for the ones that log.
do
  local repo, modules = require('tools.repo'), bundle.modules('.')
  local code = require('tools.code')
  local logged = 0
  for _, e in ipairs(repo.scan('auras').entries) do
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
  assert(logged > 0, 'debug builds must still include the log module')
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
  entry = opt_in(auras, entry, {'actions', 'init', 'custom'})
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

-- Every module a built field can reach initialises (no missing member at load time), release and debug.
do
  local repo, modules = require('tools.repo'), bundle.modules('.')
  local code = require('tools.code')
  local hole = {}
  hole.__index = function() return setmetatable({}, hole) end
  hole.__call = function() return setmetatable({}, hole) end
  local checked = 0
  for _, e in ipairs(repo.scan('auras').entries) do
    if not e.ref then
      for _, debug in ipairs({false, true}) do
        code.visit(bundle.build(e, modules, debug), function(t, k)
          local text = t[k]
          local a = text:find('local require = (function()', 1, true)
          local b = text:find('\n--[=[TrapAuras:authored:1]=]', 1, true)
          if a and b then
            local boot = text:sub(a, b - 1)
            local env = sandbox(setmetatable({}, {__index = function(_, name)
              local v = _G[name]
              if v ~= nil or name == 'TrapAurasModules' or name == 'TrapAurasLog' then return v end
              return setmetatable({}, hole)
            end}))
            env._G = env
            local get = setfenv(data.compile(boot .. '\nreturn require', e.data.id), env)()
            for name in boot:gmatch('%["([%w%-]+)"%] = {key') do
              local ok = env._G.TrapAurasModules and true
              -- A field may only ask for the modules it declared, so init the ones the field itself requires.
            end
            for name in text:sub(b):gmatch('require%(%s*["\']([^"\']+)["\']%s*%)') do get(name) end
            checked = checked + 1
          end
        end)
      end
    end
  end
  assert(checked > 100, 'fields initialised: ' .. checked)
end
