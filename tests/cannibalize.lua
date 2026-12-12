-- The real Cannibalize init code, run against a mocked game: the macro never changes, the /say goes
-- out on the press (before the release runs the macro), the rhythm advances once per click, and
-- logging is debug-only.
local data = require('tools.data')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local sandbox = require('tests.sandbox')

local modules = bundle.modules('.')
local entry
for _, e in ipairs(repo.scan('auras').entries) do
  if not e.ref and e.data.id == 'Undead - Use Cannibalize' then entry = e end
end
assert(entry, 'the Cannibalize aura is missing')

local bags, level = {[8077] = 5}, 60
local options = {quipGap = 3, cannibalizeLines = 'Om nom nom.\nDelicious flesh.\nMmm, still warm.'}   -- the aura's own config; tests below change it
local quips = {lines = {'Om nom nom.', 'Delicious flesh.', 'Mmm, still warm.'}}
local function game(debug, known)
  known = known or {}
  local def = bundle.build(entry, modules, debug)
  local printed, attrs, scripts, picks, said = {}, {}, {}, 0, {}
  local state = {combat = false}
  local btn = setmetatable({}, {__index = function() return function() end end})
  function btn:SetAttribute(k, v) attrs[k] = v end
  function btn:SetScript(name, fn) scripts[name] = fn end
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
    IsSpellKnown = function(id) return known[id] == true end,
    C_Item = {GetItemCount = function(id) return bags[id] or 0 end},
    UnitLevel = function() return level end,
    SendChatMessage = function(text, channel) said[#said + 1] = {text, channel} end,
    math = setmetatable({random = function(a, b) if b then return a end picks = picks % a + 1; return picks end}, {__index = math}),
    UIParent = {GetEffectiveScale = function() return 1 end}, RegisterStateDriver = function() end,
    aura_env = {id = def.id, config = options, region = {GetEffectiveAlpha = function() return 1 end, GetFrameLevel = function() return 1 end, IsVisible = function() return true end, GetCenter = function() return 500, 300 end, GetEffectiveScale = function() return 1 end, GetWidth = function() return 52 end, GetHeight = function() return 42 end, GetFrameStrata = function() return 'MEDIUM' end}},
  }, {__index = _G}), debug)
  env._G = env
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  return {attrs = attrs, scripts = scripts, printed = printed, state = state, named = named, said = said, known = known}
end

-- A whole click: the press (where the chat line goes out), then the release (where the macro runs).
local function click(g)
  g.scripts.PostClick(nil, 'LeftButton', true)
  g.scripts.PostClick(nil, 'LeftButton', false)
end

local macro = '/cast Cannibalize\n/use item:8077'
for _, debug in ipairs({true, false}) do
  local g = game(debug)
  assert(g.attrs.type == 'macro' and g.attrs.macrotext == macro, tostring(g.attrs.macrotext))
  -- The first click speaks, on the press; the macro is exactly the original and never changes.
  g.scripts.PostClick(nil, 'LeftButton', true)
  assert(#g.said == 1 and g.said[1][1] == quips.lines[1] and g.said[1][2] == 'SAY')
  g.scripts.PostClick(nil, 'LeftButton', false)
  assert(#g.said == 1, 'the release must not speak')
  -- The next click is quiet, the one after speaks again with the next line.
  click(g); assert(#g.said == 1)
  click(g); assert(#g.said == 2 and g.said[2][1] ~= g.said[1][1], 'the same line must not repeat')
  assert(g.attrs.macrotext == macro, 'the macro must never change')
  -- In combat nothing is said (the game refuses chat sent by code there) and nothing secure is touched.
  g.state.combat = true
  local before = #g.said
  click(g); click(g); click(g)
  assert(g.attrs.macrotext == macro and #g.said == before, 'no chat line in a fight')
  if debug then
    local text = table.concat(g.printed, '\n')
    assert(text:find('click LeftButton down ' .. quips.lines[1], 1, true) and text:find('(quiet)', 1, true), text)
  else
    assert(#g.printed == 0, 'a release build must not print')
  end
end
-- The drink in the macro: conjured water first, then the strongest bought drink you can use.
bags = {[1205] = 4, [2288] = 9}
local g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:2288', 'conjured water first, even when a bought drink gives more: ' .. g.attrs.macrotext)
bags = {[1205] = 4, [159] = 9}
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:1205', 'no conjured water: the strongest bought drink (Melon Juice): ' .. g.attrs.macrotext)
level, bags = 10, {[1645] = 2, [2288] = 1}
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:2288', 'Moonberry Juice needs level 35')
level, bags = 60, {}
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize', 'no water in the bags: just the cast')
bags[5350], bags[3772] = 20, 5
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:3772', g.attrs.macrotext)
-- The buttons a macro of the user's own clicks use the same things, directly; its first line says the quip.
do
  local before = #g.said
  g.named.TrapAurasCannibalizeSay.OnClick(nil, 'LeftButton')
  assert(#g.said == before + 1, 'the macro speaks when a quip is due')
  g.named.TrapAurasCannibalizeSay.OnClick(nil, 'LeftButton')
  assert(#g.said == before + 1, 'and is quiet the next time')
end
assert(g.named.TrapAurasCannibalizeFirst.attrs.type == 'item' and g.named.TrapAurasCannibalizeFirst.attrs.item == 'item:3772' and g.named.TrapAurasCannibalizeSecond.attrs.item == nil)
bags[8078] = 1                                    -- pick up one Sparkling Water: it is now the best you carry
g.scripts.OnEvent()
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:8078', g.attrs.macrotext)
bags[8078] = 0
g.state.combat = true
bags[8077] = 3
g.scripts.OnEvent()
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:8078', 'a secure button cannot change in combat')
g.state.combat = false
g.scripts.OnEvent()
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:8077', 'picked up out of combat')
-- "Also consume": water (default), food, both or nothing; conjured first, buff food only when asked.
level = 60
options.also = 2
bags = {[8077] = 5, [4599] = 3, [8076] = 2}       -- water, Cured Ham Steak, Conjured Sweet Roll
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:8076', 'food only, conjured first: ' .. g.attrs.macrotext)
bags = {[4599] = 3, [2287] = 9}                   -- Cured Ham Steak and Haunch of Meat
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:4599', 'the strongest plain food: ' .. g.attrs.macrotext)
bags = {[21072] = 4}                              -- Smoked Sagefish, a buff food
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize', 'buff food is not eaten unless asked: ' .. g.attrs.macrotext)
options.buffFood = true
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:21072', 'buff food when the option is on: ' .. g.attrs.macrotext)
bags[2287] = 1
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:2287', 'but plain food first')
options.also, options.buffFood = 3, false
bags = {[8077] = 5, [4599] = 3}
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:4599\n/use item:8077', 'food and water: ' .. g.attrs.macrotext)
assert(g.named.TrapAurasCannibalizeFirst.attrs.item == 'item:4599' and g.named.TrapAurasCannibalizeSecond.attrs.item == 'item:8077', 'in the order of the option')
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:4599\n/use item:8077', 'food then water: ' .. g.attrs.macrotext)
options.also = 5
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:8077\n/use item:4599', 'water then food: ' .. g.attrs.macrotext)
bags = {[4599] = 3}
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize\n/use item:4599', 'water then food with no water: ' .. g.attrs.macrotext)
bags = {[8077] = 5, [4599] = 3}
options.also = 4
g = game(true)
assert(g.attrs.macrotext == '/cast Cannibalize', 'nothing with it')
options.also = nil
bags = {}
-- A damage-over-time debuff (any damage cancels the channel) hides the icon, so its grey
-- placeholder shows (see tests/stock.lua).
do
  local dot = entry.data.triggers[4].trigger
  assert(dot.type == 'aura2' and dot.debuffType == 'HARMFUL' and dot.matchesShowOn == 'showOnMissing', 'the icon shows only with no DoT on you')
  -- (combined as every Combat spell icon's, with this one too: code/trigger-logic.lua)
  local logic = setfenv(data.compile('return ' .. entry.data.triggers.customTriggerLogic, 'logic'), {})()
  assert(not logic({true, false, true, false, true}) and logic({true, false, true, true, true})
    and #entry.data.conditions == 1, 'and nothing else looks at it')
end
print('cannibalize aura tests passed')
