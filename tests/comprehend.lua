-- The real Comprehend Scroll aura code, run against a mocked game: its macro, the /say
-- line, re-rolling after a click, the combat guard and debug-only logging.
local data = require('tools.data')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local sandbox = require('tests.sandbox')

local entry
for _, e in ipairs(repo.scan('auras').entries) do
  if not e.ref and e.data.id == 'Mage - Comprehend Scrolls' then entry = e end
end
assert(entry, 'the Comprehend Scroll aura is missing')
local modules = bundle.modules('.')

local function game(debug, scrolls, scrollName, config)
  local def = bundle.build(entry, modules, debug)
  local printed, attrs, scripts, picks = {}, {}, {}, 0
  local state = {combat = false}
  local btn = setmetatable({}, {__index = function() return function() end end})
  function btn:SetAttribute(k, v) attrs[k] = v end
  function btn:SetScript(name, fn) scripts[name] = fn end
  local region = {GetEffectiveAlpha = function() return 1 end, GetFrameLevel = function() return 1 end, IsVisible = function() return true end, GetCenter = function() return 500, 300 end, GetEffectiveScale = function() return 1 end, GetWidth = function() return 52 end, GetHeight = function() return 42 end, GetFrameStrata = function() return 'MEDIUM' end}
  -- A named button (for a /click line of the user's own macro) is a frame of its own.
  local named, env = {}
  local function frame(_, name)
    if not name then return btn end
    local f = setmetatable({attrs = {}}, {__index = function() return function() end end})
    function f:SetAttribute(k, v) assert(not state.combat, 'a secure button is not changed in combat'); self.attrs[k] = v end
    function f:SetScript(n, fn) self[n] = fn end
    named[name], env[name] = f, f
    return f
  end
  env = sandbox(setmetatable({
    print = function(...) printed[#printed + 1] = table.concat({...}, ' ') end,
    InCombatLockdown = function() return state.combat end,
    CreateFrame = frame,
    RegisterStateDriver = function() end,
    UIParent = {GetEffectiveScale = function() return 1 end},
    C_Container = {
      GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end,
      GetContainerItemInfo = function(bag, slot)
        if scrolls and bag == 0 and slot == 3 then return {iconFileID = 237446, itemID = 99} end
      end,
    },
    C_Item = {GetItemNameByID = function() return scrollName or 'Scroll: Test' end},
    math = setmetatable({random = function(a, b) if b then return a end picks = picks % a + 1; return picks end}, {__index = math}),
    aura_env = {id = def.id, config = setmetatable(config or {}, {__index = data.copy(def.config)}), region = region},
  }, {__index = _G}), debug)
  env._G = env
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local trigger = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), env)()
  return {env = env, trigger = trigger, attrs = attrs, scripts = scripts, printed = printed, state = state, named = named}
end

for _, debug in ipairs({true, false}) do
  local g = game(debug, true)
  assert(g.attrs['*type*'] == 'macro' and type(g.scripts.PostClick) == 'function')
  assert(g.trigger() == true and g.env.aura_env.scroll.name == 'Scroll: Test')
  -- The first click speaks: the cast and the item first, the meme last.
  assert(g.attrs['*macrotext*'] == '/cast Comprehend Scroll\n/use Scroll: Test\n/say I know some of these words.',
    tostring(g.attrs['*macrotext*']))
  local firstMacro = g.attrs['*macrotext*']
  -- The button a macro of the user's own clicks uses the same scroll, directly.
  local own = g.named.TrapAurasComprehendScroll
  assert(own.attrs.type == 'item' and own.attrs.item == 'item:99' and own.attrs.useOnKeyDown == false and own.attrs.macrotext == nil)
  -- The next click is quiet: just the cast and the item.
  g.scripts.PostClick(nil, 'LeftButton', true)
  assert(g.attrs['*macrotext*'] == '/cast Comprehend Scroll\n/use Scroll: Test', tostring(g.attrs['*macrotext*']))
  -- Then it speaks again, with the scroll's name in the line.
  g.scripts.PostClick(nil, 'LeftButton', true)
  assert(g.attrs['*macrotext*']:match('^/cast Comprehend Scroll\n/use Scroll: Test\n/say ') and g.attrs['*macrotext*'] ~= firstMacro,
    'it speaks again, with a different line: ' .. g.attrs['*macrotext*'])
  -- In combat the secure button is left alone.
  g.state.combat = true
  local before = g.attrs['*macrotext*']
  assert(g.trigger() == true)
  g.scripts.PostClick(nil, 'LeftButton', true)
  assert(g.attrs['*macrotext*'] == before)
  if debug then
    local text = table.concat(g.printed, '\n')
    assert(text:find('click LeftButton down Scroll: Test (spoke)', 1, true)
      and text:find('click LeftButton down Scroll: Test (quiet)', 1, true)
      and text:find('macro not updated for Scroll: Test', 1, true), text)
  else
    assert(#g.printed == 0, 'a release build must not print')
  end
end

-- A quip tied to a scroll by name ([Updog] ...) is the one said every time for that scroll, with the
-- prefix gone and the name (without "Scroll:") in both places; another scroll never says it.
do
  local g = game(false, true, 'Scroll: Updog', {quipGap = 1})
  g.trigger()
  for _ = 1, 8 do
    assert(g.attrs['*macrotext*'] == "/cast Comprehend Scroll\n/use Scroll: Updog\n/say Updog? What's Updog?", g.attrs['*macrotext*'])
    g.scripts.PostClick(nil, 'LeftButton', true)
  end
  local own = game(false, true, 'Scroll: Updog', {quipGap = 1, comprehendLines = 'Hmm.\n[Updog] %s? What\'s %s?'})
  own.trigger()
  assert(own.attrs['*macrotext*']:find("Updog? What's Updog?", 1, true), 'the line is the setting, so it can be edited')
  local deleted = game(false, true, 'Scroll: Updog', {quipGap = 1, comprehendLines = 'Hmm.'})
  deleted.trigger()
  assert(deleted.attrs['*macrotext*']:match('/say Hmm%.$'), 'deleted: an ordinary line')
  local other = game(false, true, 'Scroll: Test', {quipGap = 1})
  other.trigger()
  for _ = 1, 40 do
    assert(not other.attrs['*macrotext*']:find("What's", 1, true), 'another scroll never says it')
    other.scripts.PostClick(nil, 'LeftButton', true)
  end
end

-- No scroll in the bags: the trigger is off and the macro is cleared.
local g = game(false, false)
g.trigger()
assert(g.attrs['*macrotext*'] == nil)
print('comprehend scroll aura tests passed')
