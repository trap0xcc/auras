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
local function game(debug, known, extra)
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
  local mocks = {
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
  }
  for k, v in pairs(extra or {}) do mocks[k] = v end
  if extra and extra.region == false then mocks.aura_env.region = nil end
  if mocks.region then for k, v in pairs(mocks.region) do mocks.aura_env.region[k] = v end mocks.region = nil end
  env = sandbox(setmetatable(mocks, {__index = _G}), debug)
  env._G = env
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  return {aura = env.aura_env, attrs = attrs, scripts = scripts, printed = printed, state = state, named = named, said = said, known = known}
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
  assert(entry.data.triggers.disjunctive == 'all' and #entry.data.conditions == 1, 'and nothing else looks at it')
  -- Lit by mana through its one native condition (trigger 1, a hidden percent); health is the curve glow below
  local mana = entry.data.conditions[1].check
  assert(mana.variable == 'percentpower' and mana.trigger == 1 and mana.value == '60' and mana.op == '<=', 'lit at 60% mana, natively')
  assert(entry.data.triggers[1].trigger.event == 'Power', 'trigger 1 is the Power one')
end

-- Lit by health through a step curve on a copy of the icon (lib/curve-glow.lua). The percent is secret,
-- so the test passes an opaque sentinel through and fails on any comparison, arithmetic or tostring.
do
  local secret = setmetatable({}, {__lt = error, __le = error, __eq = error, __add = error, __concat = error, __tostring = error})
  local function mocks(extra)
    local m = {made = 0, points = {}, alphas = {}, calls = {}, hooks = {}, glows = {}}
    local region = {}
    function region:CreateTexture(_, layer, _, sub)
      m.made = m.made + 1
      local glow = {layer = layer, sub = sub}
      function glow:SetAllPoints(to) self.anchor = to end
      function glow:SetAlpha(a) m.alphas[#m.alphas + 1] = a end
      function glow:SetTexture(t) self.file = t end
      function glow:SetTexCoord(...) self.coords = {...} end
      m.glows[#m.glows + 1] = glow
      return glow
    end
    function region:HookScript(name, fn) m.hooks[name] = fn end
    m.region = region
    m.api = {
      C_CurveUtil = {CreateCurve = function()
        local c = {}
        function c:SetType(t) m.curveType = t end
        function c:AddPoint(x, y) m.points[#m.points + 1] = {x, y} end
        return c
      end},
      Enum = {LuaCurveType = {Step = 'step'}},
      UnitHealthPercent = function(unit, predicted, curve) m.calls[#m.calls + 1] = {unit, predicted, curve}; return secret end,
      issecretvalue = function(v) return rawequal(v, secret) end,
      region = region,
    }
    for k, v in pairs(extra or {}) do m.api[k] = v end
    return m
  end

  -- The picture is the aura's own (132278, zoom 0.2): nothing depends on a field of the region
  local m = mocks()
  local g = game(false, nil, m.api)
  local glow = m.glows[1]
  assert(m.made == 1 and glow.anchor == g.aura.region and glow.layer == 'OVERLAY' and glow.sub == 7, 'one glow copy, over the whole region')
  assert(glow.file == 132278 and math.abs(glow.coords[1] - 0.1) < 1e-9 and math.abs(glow.coords[2] - 0.9) < 1e-9, 'the aura\'s picture and zoom')
  assert(m.curveType == 'step' and m.points[1][1] == 0 and m.points[1][2] == 1 and m.points[2][1] > 0.5 and m.points[2][1] < 0.51 and m.points[2][2] == 0, 'a step: lit to half health, dark above')
  assert(m.alphas[#m.alphas] == secret and #m.calls == 1 and m.calls[1][1] == 'player' and m.calls[1][2] == false and m.calls[1][3] ~= nil, 'its alpha is the curve answer, unread')
  -- The trigger and the show refresh it, without making another texture or curve
  assert(m.hooks.OnShow, 'refreshed when shown')
  m.hooks.OnShow(g.aura.region)
  g.aura.glowRefresh()
  assert(m.made == 1 and #m.points == 2 and #m.calls == 3 and m.alphas[#m.alphas] == secret, 'a refresh makes nothing new')
  assert(entry.data.triggers[3].trigger.events:find('UNIT_HEALTH:player', 1, true), 'and the trigger runs on health')

  -- No region when the init runs: made when a refresh finds one
  m = mocks({region = false})
  g = game(false, nil, m.api)
  assert(m.made == 0 and g.aura.glowRefresh, 'nothing to draw on yet, and no error')
  g.aura.region = m.region
  g.aura.glowRefresh()
  assert(m.made == 1 and m.glows[1].file == 132278 and m.alphas[#m.alphas] == secret, 'made on the first refresh with a region')

  -- A debug build says what it found, once, and never reads the secret answer
  local shown = {}
  m = mocks({print = function(...) shown[#shown + 1] = table.concat({...}, ' ') end})
  game(true, nil, m.api)
  local said = 0
  for _, line in ipairs(shown) do if line:find('curve-glow', 1, true) then said = said + 1 end end
  assert(said <= 1, 'one line per load')

  -- With the game's functions missing nothing errors and the glow stays hidden
  for _, missing in ipairs({'C_CurveUtil', 'Enum', 'UnitHealthPercent'}) do
    m = mocks({[missing] = false})
    game(false, nil, m.api)
    assert(#m.alphas > 0 and m.alphas[#m.alphas] == 0, 'hidden without ' .. missing)
  end
  -- Without a texture function on the region nothing is made and nothing errors
  m = mocks()
  m.region.CreateTexture = nil
  game(false, nil, m.api)
  assert(m.made == 0)
end
print('cannibalize aura tests passed')
