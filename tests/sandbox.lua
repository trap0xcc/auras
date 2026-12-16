-- ForeverAuras (AuraEnvironment.lua) answers these names with a function that
-- does nothing and returns nothing, so code relying on them silently breaks.
local blocked = {'pcall', 'xpcall', 'setfenv', 'getfenv', 'loadstring', 'securecall'}

-- The built Trap - Library init, built and compiled once per build kind (debug or release): the smoke
-- test makes thousands of environments, and compiling 236 KB for each took most of its time. The
-- function is given each environment in turn (setfenv) and run before the next is made.
local built = {}
local function library(debug)
  debug = debug == true
  if not built[debug] then
    local repo, bundle = require('tools.repo'), require('tools.bundle')
    for _, e in ipairs(repo.scan('auras').entries) do
      if not e.ref and e.data.id == 'Trap - Library' then
        built[debug] = require('tools.data').compile(
          bundle.build(e, bundle.modules('.'), debug).actions.init.custom, 'Trap - Library')
      end
    end
  end
  return assert(built[debug], 'Trap - Library is missing')
end

-- A game environment for built aura code, as the client has it: the blocked names, what the code
-- writes to _G kept in the environment itself (shared by every aura run in it), and the library aura
-- already loaded, in a debug build when `debug` is true (`load` false leaves it out). Module code then
-- runs in this environment, so it sees the test's mocks.
return function(env, debug, load)
  for _, name in ipairs(blocked) do env[name] = function() end end
  if rawget(env, '_G') == nil then env._G = env end
  if env.WeakAuras == nil then env.WeakAuras = {ScanEvents = function() end} end
  -- The game's clock and timers, standing still, unless a test brings its own.
  if env.GetTime == nil then env.GetTime = function() return 0 end end
  if env.C_Timer == nil then env.C_Timer = {After = function() end} end
  -- Who is playing, for the settings (a test that cares sets its own).
  local character = {
    UnitName = function() return 'Tester' end,
    UnitClass = function() return 'Mage', 'MAGE' end, UnitRace = function() return 'Undead', 'Scourge' end,
    UnitLevel = function() return 45 end, UnitFactionGroup = function() return 'Horde' end,
  }
  for name, fn in pairs(character) do if env[name] == nil then env[name] = fn end end
  -- The TrapAuras chat window, shown, where a debug build's lines go (TrapKit's log): it hands them
  -- to the test's print, as chat did, unless a test brings its own windows.
  if rawget(env, 'GetChatWindowInfo') == nil then
    env.GetChatWindowInfo = function(i) if i == 1 then return 'TrapAuras', 14, 1, 1, 1, 1, true end end
    env.ChatFrame1 = {AddMessage = function(_, text) env.print(text) end}
  end
  if load ~= false then
    -- The library's own part (settings, the minimap button and window) runs with its own aura_env and
    -- frames that take any call, whatever the test mocks; the test's come back after.
    local own, frames = rawget(env, 'aura_env'), rawget(env, 'CreateFrame')
    local quiet = {}
    quiet.__index = function() return function() return setmetatable({}, quiet) end end
    env.aura_env = {id = 'Trap - Library'}
    env.CreateFrame = function() return setmetatable({}, quiet) end
    setfenv(library(debug), env)()
    env.TrapAurasLibraryEnv = env.aura_env
    -- An account already shown round, so a test that runs the timers does not open the tour
    -- (tests/settings.lua tests it).
    env.aura_env.saved.welcomed = true
    env.aura_env, env.CreateFrame = own, frames
    -- Many tests set an aura's values in aura_env.config, by the names its code reads (each
    -- setting's `leaf`), as when they were Custom Options; aura-settings.config gives those over the
    -- settings. Each must be a setting of that aura, and a choice a number within its list, so
    -- a test cannot set what the aura has no setting for. (tests/settings.lua checks the settings
    -- themselves, and the smoke test runs every aura without this.)
    local S = env.TrapAurasLibrary.require('aura-settings')
    local real = S.config
    local byAura = {}
    for _, entry in ipairs(env.TrapAurasLibrary.require('settings').list) do
      for _, aura in ipairs(entry.auras or {}) do
        byAura[aura] = byAura[aura] or {}
        byAura[aura][entry.leaf] = entry
      end
    end
    S.config = function(id)
      local out, given = {}, env.aura_env and env.aura_env.config
      for k, v in pairs(real(id)) do out[k] = v end   -- the library's table is shared: a copy
      local function lift(t)
        for k, v in pairs(t) do
          if type(v) == 'table' then lift(v)
          else
            local entry = byAura[id] and byAura[id][k]
            assert(entry, tostring(id) .. ' has no setting its code reads as ' .. tostring(k))
            assert(not entry.values or (type(v) == 'number' and entry.values[v]), entry.key .. ': ' .. tostring(v) .. ' is not in its list')
            out[k] = v
          end
        end
      end
      -- only to the aura the test runs as (its code may also read another aura's, by name)
      if type(given) == 'table' and id == env.aura_env.id then lift(given) end
      return out
    end
  end
  return env
end
