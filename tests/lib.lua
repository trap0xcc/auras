-- Library modules against mocked WoW APIs; this is not a client test.
local data = require('tools.data')
local bundle = require('tools.bundle')
local sandbox = require('tests.sandbox')
local modules = bundle.modules('.')

local printed, created, bindings = {}, {}, {}
local secret = {}
local inCombat = false
local drivers = {}
local held, scanned = {}, {}
local env = sandbox(setmetatable({
  date = function() return '2026-12-01 10:00:00' end,
  issecretvalue = function(v) return v == secret end,
  print = function(...) printed[#printed + 1] = table.concat({...}, ' ') end,
  -- the TrapAuras chat window, shown, where debug lines go (TrapKit's log)
  GetChatWindowInfo = function(i) return i == 3 and 'TrapAuras' or 'General', 14, 1, 1, 1, 1, true end,
  ChatFrame3 = {AddMessage = function(_, text) printed[#printed + 1] = text end},
  CreateFrame = function(kind, name, parent, template)
    local f = {name = name, calls = {}}
    setmetatable(f, {__index = function(self, method)
      return function(_, ...) self.calls[#self.calls + 1] = {method, ...}; return self end
    end})
    f.GetName = function() return name end
    created[#created + 1] = {kind, name, parent, template}
    return f
  end,
  UIParent = {GetEffectiveScale = function() return 1 end},
  InCombatLockdown = function() return inCombat end,
  IsControlKeyDown = function() return held.ctrl end, IsShiftKeyDown = function() return held.shift end, IsAltKeyDown = function() return held.alt end,
  WeakAuras = {ScanEvents = function(event) scanned[#scanned + 1] = event end},
  RegisterStateDriver = function(frame, state, values) drivers[#drivers + 1] = {frame, state, values} end,
  SetOverrideBindingClick = function(owner, priority, key, target, button)
    bindings[#bindings + 1] = {owner, priority, key, target, button}
  end,
}, {__index = _G}), false, false)

-- Load a module exactly as the bundle does: a descriptor, then init(require, build).
local function load(name, debug, cache)
  cache = cache or {}
  if cache[name] then return cache[name] end
  assert(modules[name], 'lib/' .. name .. '.lua is not discovered')
  local source = debug and modules[name].source or bundle.strip(modules[name].source)
  local descriptor = data.evaluate(source, name)
  local m = setfenv(descriptor.init, env)(function(dep)
    assert(modules[name].deps[1] == dep or #modules[name].deps > 1, 'undeclared ' .. dep)
    return load(dep, debug, cache)
  end, {debug = debug})
  cache[name] = m
  return m
end

local function frame() local f = env.CreateFrame('Frame'); f.GetFrameLevel = function() return 3 end; created[#created] = nil; return f end
-- A region the button can follow: where it is, how big, and whether it is showing.
local function region(center)
  local r = frame()
  r.visible, r.center = true, center or {500, 300}
  r.IsVisible = function(self) return self.visible end
  r.GetCenter = function(self) return self.center[1], self.center[2] end
  r.GetEffectiveScale = function() return 1 end
  r.alpha = 1
  r.GetEffectiveAlpha = function(self) return self.alpha end
  r.GetWidth = function() return 52 end
  r.GetHeight = function() return 42 end
  r.GetFrameStrata = function() return 'MEDIUM' end
  return r
end
local function calls(btn, method)
  local out = {}
  for _, c in ipairs(btn.calls) do if c[1] == method then out[#out + 1] = c end end
  return out
end

-- log: tagged output, never errors. Only debug builds contain it (see tests/bundle.lua).
local debug = load('log', true)
debug.hint, debug.sink = true, 'TrapAurasLog' -- as the library aura sets them
debug.print('tag', 'a', 1, nil, true)
assert(#printed == 1 and printed[1]:find('[TrapAuras tag]', 1, true) and printed[1]:find('a 1 nil true', 1, true))
debug.print('tag', secret)
assert(#printed == 2 and printed[2]:find('<restricted>', 1, true))
env.issecretvalue = nil -- clients without the API still print normally
debug.print('tag', 'plain')
assert(#printed == 3 and printed[3]:find('plain', 1, true))

-- Without a TrapAuras chat window the lines stay out of chat: one hint says how to make the window.
do
  local window, frame = env.GetChatWindowInfo, env.ChatFrame3
  env.GetChatWindowInfo = function() return 'General' end
  local before = #printed
  debug.print('tag', 'unseen'); debug.print('tag', 'unseen again')
  assert(#printed == before + 1 and printed[#printed]:find('chat window named TrapAuras', 1, true), 'one hint, and no line in General')
  env.GetChatWindowInfo = window
  debug.print('tag', 'seen')
  assert(#printed == before + 2 and printed[#printed]:find('seen', 1, true) and env.ChatFrame3 == frame, 'the window, once there is one')
end

-- A plain copy also goes to TrapAurasLog (when AuraSync provides it); a missing table is not an error.
do
  env.TrapAurasLog = nil
  debug.print('tag', 'no sink') -- AuraSync not installed: must not error
  env.TrapAurasLog = {}
  debug.print('tag', 'hello', 7)
  assert(#env.TrapAurasLog == 1 and env.TrapAurasLog[1] == '2026-12-01 10:00:00 [tag] hello 7')
  debug.limit = 3
  for i = 1, 5 do debug.print('tag', 'n' .. i) end
  assert(#env.TrapAurasLog == 3 and env.TrapAurasLog[1]:find('n3', 1, true) and env.TrapAurasLog[3]:find('n5', 1, true))
  env.TrapAurasLog, printed = nil, {}
end

-- secure-button: a correct, reusable macro button; click logging only when debugging.
for _, mode in ipairs({false, true}) do
  printed, created = {}, {}
  local M, r = load('secure-button', mode), region()
  local btn = M.attach(r, nil, {macro = '/cast Test'})
  -- The button lives on the screen, never inside the aura: a secure child would make the
  -- aura's region protected, and ForeverAuras could not show, hide or move it in combat.
  assert(#created == 2 and created[1][1] == 'Button' and created[1][3] == env.UIParent
    and created[1][4] == 'SecureActionButtonTemplate' and created[2][1] == 'Frame' and #bindings == 0)
  assert(#calls(btn, 'SetAllPoints') == 0 and btn.trapRegion == r)
  local attrs = {}
  for _, c in ipairs(calls(btn, 'SetAttribute')) do attrs[c[2]] = c[3] end
  assert(attrs.type == 'macro' and attrs.macrotext == '/cast Test' and attrs.useOnKeyDown == false)
  -- A second init reuses the aura's own button and its timer, and updates the macro.
  assert(M.attach(r, btn, {macro = '/cast Other'}) == btn and #created == 2)
  local post = calls(btn, 'SetScript')
  local handler = post[#post][3]
  if mode then
    assert(type(handler) == 'function' and #printed == 2 and printed[2]:find('reused', 1, true))
    handler(btn, 'LeftButton', true)
    assert(printed[3]:find('click LeftButton down /cast Other', 1, true))
  else
    assert(type(handler) == 'function' and #printed == 0)
    handler(btn, 'LeftButton', true)
    assert(#printed == 0, 'a release build prints nothing')
  end
end
-- Ctrl+Shift+click sends the aura away instead of running the action (see General - Hiding).
do
  local M, r = load('secure-button', false), region()
  r.id = 'Some Aura'
  local pressed, after = 0, 0
  local btn = M.attach(r, nil, {macro = '/cast Test', onPress = function() pressed = pressed + 1 end, postClick = function() after = after + 1 end})
  local attrs = {}
  for _, c in ipairs(calls(btn, 'SetAttribute')) do attrs[c[2]] = c[3] end
  assert(attrs['ctrl-shift-type*'] == 'away', 'the secure click does nothing with Ctrl+Shift held')
  local post = calls(btn, 'SetScript'); local click = post[#post][3]
  click(btn, 'LeftButton', true); click(btn, 'LeftButton', false)
  assert(pressed == 1 and after == 1 and env.TrapAurasAway == nil, 'a plain click is a plain click')
  held.ctrl, held.shift = true, true
  click(btn, 'LeftButton', true); click(btn, 'LeftButton', false)
  assert(env.TrapAurasAway == nil and pressed == 1, 'without the switch nothing is sent away (nothing could bring it back), and nothing else happens')
  env.TrapAurasSwitch = true
  inCombat = true; click(btn, 'LeftButton', true); click(btn, 'LeftButton', false); inCombat = false
  assert(env.TrapAurasAway == nil, 'not in a fight: the button could not be hidden with its icon')
  click(btn, 'LeftButton', true)
  assert(env.TrapAurasAway == nil, 'not on the press')
  click(btn, 'LeftButton', false)
  assert(env.TrapAurasAway['Some Aura'] == true and scanned[#scanned] == 'TRAP_CHILL' and pressed == 1 and after == 1, 'sent away on the release, and nothing else happens')
  held.alt = true; env.TrapAurasAway = nil
  click(btn, 'LeftButton', true); click(btn, 'LeftButton', false)
  assert(env.TrapAurasAway == nil and pressed == 2, 'with Alt too it is an ordinary click')
  held.ctrl, held.shift, held.alt = nil, nil, nil; env.TrapAurasAway = nil; env.TrapAurasSwitch = nil
  assert(attrs.type2 == nil and not btn.trapMenuRight, 'outside Buffs both clicks run the action')
end
-- On a Buffs icon a right-click opens the icon's menu and runs nothing; a left-click still does.
do
  local M, r = load('secure-button', false), region()
  r.id = 'Mage - Arcane Intellect'
  env.ForeverAuras = {GetData = function(id) return id == 'Mage - Arcane Intellect' and {parent = 'Buffs'} or nil end}
  local pressed, menus = 0, 0
  r.trapRightClick = function() menus = menus + 1 end
  local btn = M.attach(r, nil, {macro = '/cast Arcane Intellect', onPress = function() pressed = pressed + 1 end})
  local attrs = {}
  for _, c in ipairs(calls(btn, 'SetAttribute')) do attrs[c[2]] = c[3] end
  assert(attrs.type2 == 'menu' and attrs.type == 'macro', 'a right-click has no action; a left-click casts')
  local post = calls(btn, 'SetScript'); local click = post[#post][3]
  click(btn, 'RightButton', true); click(btn, 'RightButton', false)
  assert(menus == 1 and pressed == 0, 'the menu, once per click, and nothing else')
  click(btn, 'LeftButton', true)
  assert(pressed == 1 and menus == 1, 'a left-click is the action')
  -- the same on the Combat bar and an item reminder; not on a control
  for parent, menu in pairs({Combat = true, Items = true, ['Trinket Bar'] = true, Trinkets = true, Controls = false}) do
    env.ForeverAuras = {GetData = function() return {parent = parent} end}
    local r2 = region(); r2.id = 'Some ' .. parent
    local b = M.attach(r2, nil, {macro = '/cast X'})
    local set = {}
    for _, c in ipairs(calls(b, 'SetAttribute')) do set[c[2]] = c[3] end
    assert((set.type2 == 'menu') == menu and (b.trapMenuRight == true) == menu, parent)
  end
  env.ForeverAuras = nil
end
-- The button is placed over the region, follows it, and holds still in combat.
do
  local M, r = load('secure-button', false), region({500, 300})
  local btn = M.attach(r, nil, {macro = '/cast Test'})
  local function lastPoint()
    local pts = calls(btn, 'SetPoint'); local c = pts[#pts]
    return c and c[2], c and c[3], c and c[4], c and c[5], c and c[6], #pts
  end
  local anchor, to, rel, x, y, n = lastPoint()
  assert(anchor == 'CENTER' and to == env.UIParent and rel == 'BOTTOMLEFT' and x == 500 and y == 300)
  local size = calls(btn, 'SetSize'); assert(size[#size][2] == 52 and size[#size][3] == 42)
  local level = calls(btn, 'SetFrameLevel'); assert(level[#level][2] == 8, 'above its icon (level 3)')
  local tick = calls(btn.trapWatcher, 'SetScript')[1][3]                 -- the watcher's OnUpdate
  r.center = {600, 350}
  tick(nil, 0.1)                                                          -- too soon: nothing yet
  assert(select(6, lastPoint()) == n)
  tick(nil, 0.2)                                                          -- the timer fires
  x, y = select(4, lastPoint()); assert(x == 600 and y == 350)
  -- In combat nothing changes; afterwards the button catches up.
  n = select(6, lastPoint()); inCombat = true; r.center = {700, 400}
  tick(nil, 1)
  assert(select(6, lastPoint()) == n)
  inCombat = false; tick(nil, 1)
  x, y = select(4, lastPoint()); assert(x == 700 and y == 400)
  -- A hidden region hides the button (out of combat).
  local hides = #calls(btn, 'Hide'); r.visible = false; tick(nil, 1)
  assert(#calls(btn, 'Hide') == hides + 1)
  -- Showing again brings it back, if it was hidden.
  btn.IsShown = function() return false end; r.visible = true; local shows = #calls(btn, 'Show'); tick(nil, 1)
  assert(#calls(btn, 'Show') == shows + 1)
  -- A re-added aura has a new region; the same button follows that one.
  local r2 = region({100, 120}); local created_before = #created
  assert(M.attach(r2, btn, {macro = '/cast Test'}) == btn and #created == created_before and btn.trapRegion == r2)
  x, y = select(4, lastPoint()); assert(x == 100 and y == 120)
  -- A Combat icon with a placeholder (combat-bar sets trapPlace): the button sits over the
  -- placeholder, so it stays while the icon hides (it cannot be used) and goes when the placeholder
  -- does (no place); it keeps the icon's strata, above the placeholder's.
  local place = region({140, 160}); place.GetFrameStrata = function() return 'LOW' end
  r2.trapPlace = function() return place end
  r2.visible = false; tick(nil, 1)
  x, y = select(4, lastPoint()); assert(x == 140 and y == 160, 'over the placeholder while the icon hides')
  local strata = calls(btn, 'SetFrameStrata'); assert(strata[#strata][2] == 'MEDIUM', 'in the icon\'s strata')
  btn.IsShown = function() return true end; hides = #calls(btn, 'Hide'); place.visible = false; tick(nil, 1)
  assert(#calls(btn, 'Hide') == hides + 1, 'gone with the placeholder')
  local shown, onEnter = {}, nil
  for _, c in ipairs(calls(btn, 'SetScript')) do if c[2] == 'OnEnter' then onEnter = c[3] end end
  local tip = env.GameTooltip
  env.GameTooltip = {SetOwner = function() end, SetSpellByID = function() end, AddLine = function() end, Show = function() shown[#shown + 1] = 'show' end}
  r2.states = {[3] = {spellId = 11958}}
  onEnter(btn)
  assert(#shown == 0, 'no tooltip with neither showing')
  place.visible = true; onEnter(btn)
  assert(#shown == 1, 'the icon\'s tooltip over its placeholder')
  env.GameTooltip = tip
end
-- hideInCombat: the button is a child of one shared frame that the game hides in combat. The driver
-- is never on a button (the game re-applies it several times a second, which would show a button
-- that `follow` had just hidden).
do
  local M, r = load('secure-button', false), region()
  local plain = M.attach(r, nil, {macro = 'x'})
  assert(#drivers == 0 and created[#created - 1][3] == env.UIParent, 'a plain button sits on UIParent')
  local hidden = M.attach(r, nil, {macro = 'x', hideInCombat = true})
  local hider = env.TrapAurasCombatHiderV1
  assert(hider and #drivers == 1 and drivers[1][1] == hider and drivers[1][2] == 'visibility' and drivers[1][3] == '[combat] hide; show')
  assert(created[#created - 1][3] == hider, 'the button is a child of the hider')
  local other = M.attach(region(), nil, {macro = 'y', hideInCombat = true})
  assert(#drivers == 1 and created[#created - 1][3] == hider, 'one hider for every such button')
  for _, b in ipairs({plain, hidden, other}) do assert(b ~= hider) end
end
-- The chill switch: a button hidden with its icon comes back at the start of combat (the last moment
-- it can), but only if the pack was chilling; a button that hides in combat does not listen at all.
do
  local M, r = load('secure-button', false), region({40, 60})
  r.visible = false
  local btn = M.attach(r, nil, {macro = 'x'})
  local function script(frame)
    local found
    for _, c in ipairs(calls(frame, 'SetScript')) do if c[2] == 'OnEvent' then found = c[3] end end
    return found
  end
  local onEvent = script(btn.trapWatcher)
  assert(onEvent and calls(btn.trapWatcher, 'RegisterEvent')[1][2] == 'PLAYER_REGEN_DISABLED')
  local function shows() return #calls(btn, 'SetPoint') end   -- placed (the mock always says it is shown)
  local before = shows()
  env.GetTime = function() return 50 end
  onEvent(); assert(shows() == before + 1, 'combat starts: the button is put over its hidden icon, which may come up during the fight')
  local x, y = unpack(calls(btn, 'SetPoint')[#calls(btn, 'SetPoint')], 5)
  assert(x == 40 and y == 60, 'over the icon\'s place')
  env.TrapAurasChillUntil = 900; onEvent(); assert(shows() == before + 2, 'chilling: the same, since combat ends the chill')
  inCombat = true; onEvent(); assert(shows() == before + 2, 'never in combat'); inCombat = false
  r.id = 'Away Aura'; env.TrapAurasChillUntil, env.TrapAurasAway = 900, {['Away Aura'] = true}
  local placed = shows(); onEvent(); assert(shows() == placed, 'an aura that was sent away does not get its button back')
  env.TrapAurasAway = nil
  env.TrapAurasOffBar = {['Away Aura'] = true}
  onEvent(); assert(shows() == placed, 'nor one the Combat bar keeps off: its old place may be another icon\'s')
  env.TrapAurasOffBar = nil
  env.TrapAurasChillUntil = nil  env.TrapAurasChillUntil, env.TrapAurasChillEnded = nil, nil
  local hidden = M.attach(region(), nil, {macro = 'x', hideInCombat = true})
  assert(not script(hidden.trapWatcher) and #calls(hidden.trapWatcher, 'RegisterEvent') == 0)
end
-- Key-down buttons and non-macro actions: attributes are applied as given.
do
  local M, region = load('secure-button', false), region()
  local down = M.attach(region, nil, {macro = '/use X', onKeyDown = true})
  local clicks, attrs = calls(down, 'RegisterForClicks'), {}
  for _, c in ipairs(calls(down, 'SetAttribute')) do attrs[c[2]] = c[3] end
  assert(#clicks == 1 and clicks[1][2] == 'AnyDown' and clicks[1][3] == nil and attrs.useOnKeyDown == true)
  local item = M.attach(region, nil, {attributes = {type = 'item', item = 'Scroll', ['target-slot'] = 16}})
  attrs = {}
  for _, c in ipairs(calls(item, 'SetAttribute')) do attrs[c[2]] = c[3] end
  assert(attrs.type == 'item' and attrs.item == 'Scroll' and attrs['target-slot'] == 16
    and attrs.macrotext == nil and attrs.useOnKeyDown == false)
  local left = M.attach(region, nil, {attributes = {type1 = 'macro', macrotext1 = '/cast Y'}}) -- attributes are applied verbatim
  attrs = {}
  for _, c in ipairs(calls(left, 'SetAttribute')) do attrs[c[2]] = c[3] end
  assert(attrs.type1 == 'macro' and attrs.macrotext1 == '/cast Y' and attrs.type == nil)
end
-- label and postClick: logs describe a runtime macro; postClick runs after each click.
do
  printed = {}
  local M, region = load('secure-button', true), region()
  local seen = {}
  local btn = M.attach(region, nil, {label = function() return 'Scroll: Test' end,
    postClick = function(button, down) seen[#seen + 1] = {button, down} end})
  local handlers = calls(btn, 'SetScript')
  local handler = handlers[#handlers][3]
  assert(type(handler) == 'function' and printed[1]:find('created Scroll: Test', 1, true))
  -- The action runs on release, so the follow-up runs on release only, not on the press.
  handler(btn, 'LeftButton', true)
  assert(printed[2]:find('click LeftButton down Scroll: Test', 1, true) and #seen == 0)
  handler(btn, 'LeftButton', false)
  assert(printed[3]:find('click LeftButton up Scroll: Test', 1, true) and #seen == 1 and seen[1][1] == 'LeftButton' and seen[1][2] == false)
  -- With onKeyDown the action runs on the press, so that is when it follows up.
  local K = load('secure-button', true)
  local kbtn = K.attach(region, nil, {onKeyDown = true, postClick = function(b, d) seen[#seen + 1] = {'key', d} end})
  local kh = calls(kbtn, 'SetScript'); kh = kh[#kh][3]
  kh(kbtn, 'LeftButton', false); assert(#seen == 1)
  kh(kbtn, 'LeftButton', true); assert(#seen == 2 and seen[2][1] == 'key' and seen[2][2] == true)
  -- In a release build the hook still runs, and nothing is printed.
  printed = {}
  local R = load('secure-button', false)
  local btn2 = R.attach(region, nil, {postClick = function() seen[#seen + 1] = 'release' end})
  local h2 = calls(btn2, 'SetScript'); h2 = h2[#h2][3]
  h2(btn2, 'LeftButton', false)
  assert(#printed == 0 and seen[#seen] == 'release')
end

-- quip-rhythm: about one click in three speaks, never twice in a row, gaps of 2 to 4 clicks.
do
  local R = load('quip-rhythm', false)
  local seed = 12345
  local function random(a, b)                                  -- a small deterministic generator
    seed = (seed * 1103515245 + 12345) % 2147483648
    local r = seed / 2147483648
    if not a then return r end
    if not b then return 1 + math.floor(r * a) end
    return a + math.floor(r * (b - a + 1))
  end
  local state, says, last, first = {}, 0, nil, nil
  local gaps = {}
  for click = 1, 6000 do
    R.roll(state, ('line\n'):rep(24), random)
    if state.say then
      says = says + 1
      assert(state.index >= 1 and state.index <= 24)
      if last then gaps[click - last] = (gaps[click - last] or 0) + 1 else first = click end
      last = click
    else
      assert(state.index == nil)
    end
  end
  assert(first <= 3, 'the first line should come within three clicks')
  assert(says / 6000 > 0.3 and says / 6000 < 0.37, 'about one click in three, got ' .. says / 6000)
  for gap in pairs(gaps) do assert(gap >= 2 and gap <= 4, 'gap of ' .. gap .. ' clicks') end
  assert(gaps[2] and gaps[3] and gaps[4], 'the gap should vary')
  -- Lines are dealt like a shuffled deck: all 24 before any repeats, none twice in a row.
  local deal, dealt = {}, {}
  for _ = 1, 3000 do
    R.roll(deal, ('line\n'):rep(24), random)
    if deal.say then dealt[#dealt + 1] = deal.index end
  end
  assert(#dealt >= 24 * 10)
  for start = 1, #dealt - 23, 24 do
    local seen, count = {}, 0
    for i = start, start + 23 do
      assert(not seen[dealt[i]], 'a line came back before the others had a turn: ' .. dealt[i])
      seen[dealt[i]], count = true, count + 1
    end
    assert(count == 24)
  end
  for i = 2, #dealt do assert(dealt[i] ~= dealt[i - 1], 'the same line twice in a row') end
  -- The state is the caller's: two auras do not share a rhythm.
  local a, b = {}, {}
  R.roll(a, ('line\n'):rep(5), function(x, y) return y and x or 1 end); R.roll(b, ('line\n'):rep(5), function(x, y) return y and (y) or 1 end)
  assert(a.say == true and b.say == false)
end

-- Re-adding an aura loses its aura_env (so `existing` is nil) but must not stack a second button.
do
  local M = load('secure-button', false)
  local first, second = region(), region()
  first.id, second.id = 'Mage - Armor', 'Mage - Armor'
  env.TrapAurasButtonsV1 = nil
  local before = #created
  local a = M.attach(first, nil, {macro = 'x'})
  local b = M.attach(second, nil, {macro = 'y'})            -- a new region for the same aura, no `existing`
  assert(a == b and #created == before + 2, 'one button (and its timer) per aura, not one per re-add: ' .. (#created - before))
  assert(b.trapRegion == second, 'it follows the new region')
  local other = region(); other.id = 'Int'
  assert(M.attach(other, nil, {macro = 'z'}) ~= a, 'another aura gets its own button')
end

-- Hover: the button covers the icon, so it shows the item's tooltip itself.
do
  local M, r = load('secure-button', false), region()
  local shown = {}
  env.GameTooltip = {SetOwner = function() shown[#shown + 1] = 'owner' end,
    SetHyperlink = function(_, link) shown[#shown + 1] = link end,
    Show = function() shown[#shown + 1] = 'show' end, Hide = function() shown[#shown + 1] = 'hide' end}
  r.state = {itemId = 8077}
  local btn = M.attach(r, nil, {macro = 'x'})
  local handlers = {}
  for _, c in ipairs(calls(btn, 'SetScript')) do handlers[c[2]] = c[3] end
  handlers.OnEnter(btn)
  assert(table.concat(shown, ',') == 'owner,item:8077:0:0:0:0:0:0:0,show', table.concat(shown, ','))
  handlers.OnLeave(btn)
  assert(shown[#shown] == 'hide')
  -- A note of the aura's own goes under the item's tooltip (what a click does).
  do
    local added
    env.GameTooltip.AddLine = function(_, text) added = text end
    local noted = M.attach(region(), nil, {macro = 'x', tooltipItem = function() return 99 end, tooltipNote = function() return 'Click to comprehend Scroll: Test' end})
    local h = {}
    for _, c in ipairs(calls(noted, 'SetScript')) do h[c[2]] = c[3] end
    shown = {}; h.OnEnter(noted)
    assert(shown[2] == 'item:99:0:0:0:0:0:0:0' and added == 'Click to comprehend Scroll: Test' and shown[#shown] == 'show', table.concat(shown, ','))
    env.GameTooltip.AddLine = nil
  end
  -- The first active trigger is often one of the game's own and names no item: the item is then taken
  -- from whichever trigger's state has one.
  shown = {}
  r.state, r.states = {name = 'Health'}, {[1] = {name = 'Health'}, [3] = {itemId = 3772}}
  handlers.OnEnter(btn)
  assert(shown[2] == 'item:3772:0:0:0:0:0:0:0', 'found in another trigger\'s state: ' .. table.concat(shown, ','))
  -- but a state that says it has no item (false) is not given another trigger's
  shown = {}
  r.state, r.states = {itemId = false}, {[2] = {itemId = 3928}, [3] = {itemId = false}}
  handlers.OnEnter(btn)
  assert(shown[2] ~= 'item:3928:0:0:0:0:0:0:0', 'no item: not the cooldown trigger\'s: ' .. table.concat(shown, ','))
  r.state, r.states = {itemId = 8077}, nil
  shown = {}
  r.alpha = 0; handlers.OnEnter(btn)
  assert(#shown == 0, 'no tooltip over a faded-out icon')
  r.alpha = 0.5; r.visible = false; handlers.OnEnter(btn)
  assert(#shown == 0, 'nor over a hidden one')
  r.visible = true
  local secret = {}; env.issecretvalue = function(v) return v == secret end; r.alpha = secret
  handlers.OnEnter(btn)
  assert(#shown == 3, 'a secret alpha cannot be read: show it')
  env.issecretvalue = nil; r.alpha = 1; shown = {}
  local fixed = M.attach(r, nil, {macro = 'x', tooltipItem = function() return 5513 end})
  handlers = {}
  for _, c in ipairs(calls(fixed, 'SetScript')) do handlers[c[2]] = c[3] end
  handlers.OnEnter(fixed)
  assert(shown[2] == 'item:5513:0:0:0:0:0:0:0', 'an explicit item wins over the state')
  -- A spell: from the option, or from the aura's state.
  env.GameTooltip.SetSpellByID = function(_, id) shown[#shown + 1] = 'spell:' .. id end
  shown = {}
  local spellBtn = M.attach(r, nil, {macro = 'x', tooltipSpell = function() return 10157 end})
  handlers = {}
  for _, c in ipairs(calls(spellBtn, 'SetScript')) do handlers[c[2]] = c[3] end
  r.state = {}
  handlers.OnEnter(spellBtn)
  assert(shown[2] == 'spell:10157', table.concat(shown, ','))
  r.state = {spellId = 7302}
  shown = {}
  local stateBtn = M.attach(r, nil, {macro = 'x'})
  handlers = {}
  for _, c in ipairs(calls(stateBtn, 'SetScript')) do handlers[c[2]] = c[3] end
  handlers.OnEnter(stateBtn)
  assert(shown[2] == 'spell:7302', 'the spell in the aura state')
  -- No item known: nothing is shown.
  r.state = nil
  shown = {}
  local plain = M.attach(r, nil, {macro = 'x'})
  handlers = {}
  for _, c in ipairs(calls(plain, 'SetScript')) do handlers[c[2]] = c[3] end
  handlers.OnEnter(plain)
  assert(#shown == 0)
end

-- Shift+click links the icon's item in chat instead of running the action, once per click (into the
-- chat box being typed in, else a new one); with Alt held too it is an ordinary click.
do
  local M, r = load('secure-button', false), region()
  r.state = {itemId = 8077}
  local pressed, linked = 0, {}
  local btn = M.attach(r, nil, {macro = '/cast Test', onPress = function() pressed = pressed + 1 end})
  local click = calls(btn, 'SetScript'); click = click[#click][3]
  local was = {rawget(env, 'C_Item'), rawget(env, 'ChatFrame_OpenChat'), rawget(env, 'ChatEdit_InsertLink')}
  env.C_Item = {GetItemInfo = function(id) return 'Water', 'link:' .. id end}
  env.ChatFrame_OpenChat = function(link) linked[#linked + 1] = link end
  held.shift = true
  click(btn, 'LeftButton', true); click(btn, 'LeftButton', false)
  assert(#linked == 1 and linked[1] == 'link:8077' and pressed == 0, 'the link, once, and not the action')
  env.ChatEdit_InsertLink = function(link) linked[#linked + 1] = 'into ' .. link; return true end
  click(btn, 'LeftButton', true); click(btn, 'LeftButton', false)
  assert(#linked == 2 and linked[2] == 'into link:8077', 'into the chat box being typed in')
  held.alt = true
  click(btn, 'LeftButton', true); click(btn, 'LeftButton', false)
  assert(#linked == 2 and pressed == 1, 'Shift+Alt: an ordinary click')
  held.shift, held.alt = nil, nil
  env.C_Item, env.ChatFrame_OpenChat, env.ChatEdit_InsertLink = was[1], was[2], was[3]
end

-- attachTo: only out of combat, and only once the aura has its region.
do
  local M = load('secure-button', false)
  local aura = {region = region()}
  inCombat = true; M.attachTo(aura, 'button', {macro = 'x'}); inCombat = false
  assert(aura.button == nil, 'not in combat')
  M.attachTo(aura, 'button', {macro = 'x'})
  assert(aura.button and aura.button.trapRegion == aura.region)
  local bare = {}
  M.attachTo(bare, 'button', {macro = 'x'})
  assert(bare.button == nil, 'no region yet: nothing')
end

-- onPress: runs on the press (before a release-action runs), and a button with only onPress still hooks clicks.
do
  local M, r = load('secure-button', false), region()
  local events = {}
  local btn = M.attach(r, nil, {macro = 'x', onPress = function(button) events[#events + 1] = 'press ' .. button end,
    postClick = function() events[#events + 1] = 'after' end})
  local h = calls(btn, 'SetScript'); h = h[#h][3]
  h(btn, 'LeftButton', true); h(btn, 'LeftButton', false)
  assert(table.concat(events, ',') == 'press LeftButton,after', table.concat(events, ','))
  local only = M.attach(r, nil, {macro = 'x', onPress = function() events[#events + 1] = 'only' end})
  local h2 = calls(only, 'SetScript'); h2 = h2[#h2][3]
  assert(type(h2) == 'function'); h2(only, 'LeftButton', true); assert(events[#events] == 'only')
end

-- The quips are the default of each aura's quips setting (the one place they are kept): every line
-- fits in a macro, and about half the Comprehend lines use the scroll's name.
do
  local R = load('quip-rhythm', false)
  local function setting(id, key)
    for _, entry in ipairs(load('setting-list', false)) do
      for _, aura in ipairs(entry.auras or {}) do
        if aura == id and entry.leaf == key then
          assert(entry.type == 'text' and entry.lines, id .. ': the quips are a setting of lines')
          return entry.default()
        end
      end
    end
    error(id .. ' has no setting ' .. key)
  end
  local scroll, cannibal = setting('Mage - Comprehend Scrolls', 'comprehendLines'), setting('Undead - Use Cannibalize', 'cannibalizeLines')
  local lines = R.lines(scroll)
  assert(#lines >= 10 and R.line(scroll, 1, 'X') == 'I know some of these words.')
  local with_name, named = nil, 0
  for i, line in ipairs(lines) do
    assert(#line <= 110 and not line:find('%%[^s]'), 'bad line ' .. i)
    if line:find('%%s') then with_name = with_name or i; named = named + 1 end
  end
  assert(R.line(scroll, with_name, 'Detect Magic'):find('Detect Magic', 1, true))
  assert(not R.line(scroll, with_name, '100%'):find('%%s'))   -- a % in the name is safe
  assert(named / #lines >= 0.4 and named / #lines <= 0.6, 'about half the lines should use the name')
  local state = {}
  R.roll(state, scroll, function(x, y) return y and x or 1 end)       -- first roll: wait 1, so it speaks line 1
  assert(state.say and state.index == 1)
  assert(scroll:find("This scroll says 'do not read aloud'", 1, true) and scroll:find('allowed to comprehend this much', 1, true))
  for _, line in ipairs(R.lines(cannibal)) do
    assert(not line:find('%%') and #('/say ' .. line .. '\n/cast Cannibalize\n/use item:8077') < 255, 'unusable line: ' .. line)
  end
  assert(#R.lines(cannibal) >= 10)
end
print('library module tests passed')

-- quip-rhythm gap: 1 speaks on every click (seen in the client: it used to skip every other one), a
-- wider gap speaks less often, and 0 never speaks.
do
  local R = load('quip-rhythm', false)
  local state = {}
  for _, r in ipairs({function(a, b) return b or a end, function(a, b) return b and a or 1 end}) do
    for _ = 1, 6 do R.roll(state, 'one\ntwo\nthree', r, 1); assert(state.say == true, 'a gap of 1 speaks on every click') end
  end
  local function rate(gap)
    local state, says = {}, 0
    for _ = 1, 3000 do
      R.roll(state, ('line\n'):rep(24), math.random, gap)
      if state.say then says = says + 1 end
    end
    return says / 3000
  end
  assert(rate(0) == 0, 'a gap of 0 turns quips off')
  local six = rate(6)
  assert(six < 0.25 and six > 0.1, 'a wider gap speaks less often: ' .. six)
end

-- The quips setting: one per line, trimmed and cut; an empty one never speaks.
do
  local R = load('quip-rhythm', false)
  local list = R.lines('  first one  \n\n\r\nsecond\n' .. ('x'):rep(300))
  assert(#list == 3 and list[1] == 'first one' and list[2] == 'second' and #list[3] == 110, 'blank lines go, lines are trimmed and cut')
  assert(#R.lines(nil) == 0 and #R.lines('') == 0 and #R.lines('   \n  ') == 0)
  assert(R.line('one\ntwo', 2) == 'two' and R.line('one', 2) == nil and R.line('About %s, I suppose', 1, 'Frost Armor') == 'About Frost Armor, I suppose')
  local state, seen = {}, {}
  for _ = 1, 40 do
    R.roll(state, 'one\ntwo', function(m, hi) return hi and (m == 1 and 1 or m) or 1 end, 1)
    if state.say then seen[state.index] = true end
  end
  assert(seen[1] and seen[2] and not seen[3], 'every line is dealt')
  local fewer = {}
  R.roll(fewer, 'a\nb\nc', function(a, b) return b and a or 1 end, 1)       -- deals line 1; 2 and 3 are left
  R.roll(fewer, 'only', function(a, b) return b and a or 1 end, 1)
  assert(fewer.say and fewer.index == 1, 'the lines changed: a new deck of them')
  for _, empty in ipairs({'', '  \n '}) do
    local quiet = {}
    for _ = 1, 20 do R.roll(quiet, empty, math.random, 1); assert(not quiet.say, 'no lines: never speaks') end
  end
end

-- A quip tied to a scroll by name: `[Name] line`. Said every time for that scroll, never dealt for
-- another, its prefix stripped and every %s replaced. Without `ties` (Cannibalize, bombs) it is a line.
do
  local R = load('quip-rhythm', false)
  local text = 'one\n[Updog] %s? What\'s %s?\ntwo\nthree'
  local index, said = R.tied(text, 'Updog')
  assert(index == 2 and said == "Updog? What's Updog?", tostring(said))
  index, said = R.tied(text, 'Scroll of UPDOG II')
  assert(index == 2 and said == "Scroll of UPDOG II? What's Scroll of UPDOG II?", 'a name that contains it, in any case')
  assert(R.tied(text, 'Detect Magic') == nil and R.tied(text, nil) == nil, 'never for another scroll')
  assert(R.tied('one\ntwo', 'Updog') == nil and R.tied('', 'Updog') == nil, 'deleting the line brings back the ordinary quips')
  assert(R.tied('[Updog]\n[] x\n[Up', 'Updog') == nil, 'a tie needs a name and a line')
  local state, seen = {}, {}
  for _ = 1, 60 do
    R.roll(state, text, function(m, hi) return hi and m or 1 end, 1, true)
    assert(state.say and state.index ~= 2, 'the deck never deals a tied line')
    seen[state.index] = true
  end
  assert(seen[1] and seen[3] and seen[4], 'the others are all dealt, by their own index')
  local plain = {}
  for _ = 1, 60 do
    R.roll(plain, text, function(m, hi) return hi and m or 1 end, 1)
    seen[plain.index] = plain.say and (seen[plain.index] or plain.index == 2) or seen[plain.index]
  end
  assert(seen[2], 'without ties it is an ordinary line')
  local only = {}
  R.roll(only, '[Updog] %s', math.random, 1, true)
  assert(not only.say, 'nothing but tied lines: nothing to deal')
end

-- secure-attribute: sets an attribute out of combat only, and tolerates a button that does not exist yet.
do
  local A = load('secure-attribute', false)
  local seen = {}
  local btn = {SetAttribute = function(_, k, v) seen[#seen + 1] = {k, v} end}
  inCombat = false
  A.set(btn, 'macrotext', '/cast X'); A.set(nil, 'macrotext', 'y'); A.set(btn, 'item', nil)
  assert(#seen == 2 and seen[1][2] == '/cast X' and seen[2][1] == 'item' and seen[2][2] == nil)
  inCombat = true
  A.set(btn, 'macrotext', '/cast Z')
  assert(#seen == 2, 'nothing changes in combat')
  inCombat = false
end

-- A module is shared by every aura, so its code never touches aura_env (that would be whichever aura
-- happened to run it first). Nothing hides it from them, so this is the guard.
do
  local lfs = require('lfs')
  for _, dir in ipairs({'lib', 'vendor/trapkit/lib'}) do
    for name in lfs.dir(dir) do
      if name:match('%.lua$') then
        local f = assert(io.open(dir .. '/' .. name)); local s = f:read('*a'); f:close()
        local code = s:gsub('%-%-%[%[.-%]%]', ''):gsub('%-%-[^\n]*', '')
        assert(not code:find('aura_env', 1, true), dir .. '/' .. name .. ' uses aura_env: pass the aura\'s state in instead')
      end
    end
  end
end
