-- Every aura's own code, run against a game that answers almost nothing: each init action and each
-- custom trigger of every aura, for a spread of characters (level 1, 20 and 60; with and without
-- mana; no professions, all of them, a profession at rank 1; in town and out). Nothing may raise.
-- The mock answers a few calls with plain values and every other game function with nil, so this
-- catches code that cannot cope with an empty answer, not a missing guard around a missing function.
local bundle, data = require('tools.bundle'), require('tools.data')
local sandbox = require('tests.sandbox')
local source, modules = require('tests.shipped'), bundle.modules('.')

local characters = {
  {level = 1, class = 'MAGE', skills = {}},
  {level = 1, class = 'WARRIOR', skills = {}},
  {level = 20, class = 'MAGE', skills = {}},
  {level = 60, class = 'ROGUE', skills = {}},
  {level = 60, class = 'MAGE', skills = {[202] = 300, [186] = 300, [129] = 300, [185] = 300, [356] = 300}, knows = true},
  {level = 60, class = 'MAGE', skills = {[202] = 1, [186] = 1}},
}

-- A widget whose every method exists: it makes more widgets, measures 1, and otherwise answers nothing.
local function widget()
  local w = {}
  return setmetatable(w, {__index = function(_, key)
    if type(key) ~= 'string' or not key:match('^%u') then return nil end
    if key:match('^Create') then return function() return widget() end end
    if key:match('Level$') or key:match('Width$') or key:match('Height$') or key:match('Scale$') or key == 'NumLines' then
      return function() return 1 end
    end
    return function() end
  end})
end

-- A table of game functions that all exist and answer nothing, except the ones given.
local function api(known)
  return setmetatable(known or {}, {__index = function(_, key)
    if type(key) == 'string' then return function() end end
  end})
end

local function game(who, resting)
  local skills = {}
  for id, rank in pairs(who.skills) do skills[#skills + 1] = {id, rank} end
  local env
  env = sandbox(setmetatable({
    UnitLevel = function() return who.level end, IsResting = function() return resting end,
    UnitClass = function() return who.class, who.class end,
    InCombatLockdown = function() return false end, IsSpellKnown = function() return who.knows == true end,
    GetTime = function() return 1000 end,
    GetProfessions = function() local t = {}; for i = 1, #skills do t[i] = i end; return unpack(t) end,
    GetProfessionInfo = function(i) return 'skill', 1, skills[i][2], 300, 0, 0, skills[i][1] end,
    C_Item = api({GetItemCount = function() return 0 end}),
    C_Container = api({GetContainerNumSlots = function() return 0 end}),
    C_UnitAuras = api(), C_Spell = api(), C_Timer = api(), C_TradeSkillUI = api(), C_PetJournal = api(),
    C_ChatInfo = api(), AuraUtil = api(), Auctionator = nil,
    CreateFrame = function() return widget() end, UIParent = widget(), GameTooltip = widget(),
    WeakAuras = api(), ForeverAuras = api(),
  }, {__index = function(_, key)
    local real = _G[key]
    if real ~= nil then return real end
    -- Any other game function (named for what it does) exists and answers nothing; the game's
    -- frames and tables, and the pack's own globals, do not exist.
    if type(key) == 'string' then
      for _, verb in ipairs({'Get', 'Is', 'Unit', 'Has', 'Can', 'Set', 'Use', 'Pickup', 'Clear', 'Send', 'Cursor',
        'In', 'Split', 'Click', 'Take', 'Check', 'Register', 'Unregister', 'Play', 'Summon'}) do
        if key:match('^' .. verb .. '%u') and not key:match('Frame$') then return function() end end
      end
    end
  end}))
  env._G = env
  return env
end

-- Every aura that has code. TEST_SHARD=i/n (tests/test.lua runs eight) takes every n-th of them from
-- the i-th, so the shares together are the whole; unset, all. Each is run for every character and
-- place, and built once for all twelve runs (what is run is read, never changed).
local shard, shards = (os.getenv('TEST_SHARD') or '1/1'):match('^(%d+)/(%d+)$')
local all, mine = {}, {}
for _, e in ipairs(source.entries) do
  if not e.ref and e.data.regionType ~= 'group' and e.data.regionType ~= 'dynamicgroup' then all[#all + 1] = e end
end
for index, e in ipairs(all) do
  if (index - 1) % tonumber(shards) + 1 == tonumber(shard) then mine[#mine + 1] = e end
end
assert(#mine > 0, 'no aura in the shard ' .. tostring(os.getenv('TEST_SHARD')))
local built = {}
local runs, failures = 0, {}
for _, who in ipairs(characters) do
  for _, resting in ipairs({false, true}) do
    for _, e in ipairs(mine) do
      built[e] = built[e] or bundle.build(e, modules, false)
      local d = built[e]
      local env = game(who, resting)
      env.aura_env = {id = d.id, config = data.copy(d.config or {}), region = widget(), saved = nil}
      local function try(what, fn)
        runs = runs + 1
        local ok, err = pcall(fn)
        if not ok then
          failures[#failures + 1] = ('%s, %s (level %d %s, %s): %s'):format(d.id, what, who.level, who.class,
            resting and 'in town' or 'out of town', tostring(err))
        end
      end
      if d.actions and d.actions.init and d.actions.init.do_custom and d.actions.init.custom then
        try('init', function() setfenv(data.compile(d.actions.init.custom, 'init'), env)() end)
      end
      for n, t in ipairs(d.triggers) do
        if t.trigger.type == 'custom' and t.trigger.custom then
          try('trigger ' .. n, function()
            local fn = setfenv(data.compile('return ' .. t.trigger.custom, 'trigger'), env)()
            local states = {}
            for _, event in ipairs({'PLAYER_ENTERING_WORLD', 'BAG_UPDATE_DELAYED', 'OPTIONS'}) do fn(states, event) end
          end)
        end
      end
    end
  end
end
assert(runs > 2000 * #mine / #all, 'the smoke test ran too little: ' .. runs)
assert(#failures == 0, #failures .. ' failures, the first:\n' .. table.concat(failures, '\n', 1, math.min(#failures, 12)))
print('smoke tests passed (' .. runs .. ' runs)')
