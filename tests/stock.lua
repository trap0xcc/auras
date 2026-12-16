-- potion-tiers and stock, then the real Pots aura against a mocked game.
local data = require('tools.data')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local sandbox = require('tests.sandbox')

local modules = bundle.modules('.')
-- The repository is read once: scanning it parses every definition, and these tests look auras up
-- hundreds of times. Nothing here may change what was read (checked at the end).
local auras = require('tests.shipped')
local function load(name, env, cache)
  cache = cache or {}
  env = env or setmetatable({C_Item = {GetItemCount = function() return 0 end}}, {__index = _G})
  if cache[name] then return cache[name] end
  local d = data.evaluate(modules[name].source, name)
  cache[name] = setfenv(d.init, env)(function(dep) return load(dep, env, cache) end, {debug = false})
  return cache[name]
end

-- The fixed list of names of the setting an aura's code knows as `leaf` (setting-list).
local function listed(leaf)
  for _, entry in ipairs(load('setting-list')) do
    if entry.leaf == leaf and entry.values then return entry.values end
  end
  error('no setting with a list called ' .. leaf)
end

-- Set a value in a test's aura_env.config (read over the settings, see tests/sandbox.lua): where an
-- earlier test set it in a section, there; else at the top.
local function set(config, key, v)
  local function find(t)
    for k, inner in pairs(t) do
      if k == key and type(inner) ~= 'table' then t[k] = v; return true end
      if type(inner) == 'table' and find(inner) then return true end
    end
    return false
  end
  if not find(config) then config[key] = v end
  return true
end

-- Grace: most levels at the bottom, none by 60.
local items = {}
local env = setmetatable({C_Item = {GetItemCount = function(id) return items[id] or 0 end, GetItemIconByID = function(id) return id == 1710 and 134835 or 134400 end}}, {__index = _G})
local T = load('potion-tiers', env)
local TT = load('tiers', env)
do -- a drink or a food counts from the very level it opens at
  local D, F = load('drinks', env), load('foods', env)
  items[18300], items[8932] = 1, 1                 -- Hyjal Nectar (55), Alterac Swiss (45)
  assert(D.pick(55) == 18300 and D.pick(54) == nil, 'a drink at its level')
  assert(F.pick(45) == 8932 and F.pick(44) == nil, 'a food at its level')
  items[18300], items[8932] = nil, nil
end
for level, want in pairs({[1] = 6, [3] = 6, [12] = 5, [20] = 4, [35] = 3, [40] = 2, [49] = 1, [60] = 0, [70] = 0}) do
  assert(TT.grace(level, 6, 60) == want, 'grace(' .. level .. ') = ' .. TT.grace(level, 6, 60))
end
assert(TT.grace(20, 0, 60) == 0)

-- Which tiers count at a level.
local function names(line, level, grace)
  local out = {}
  for _, t in ipairs(TT.active(T.lines[line], level, grace or 6, 60)) do out[#out + 1] = t.name end
  return table.concat(out, ',')
end
assert(names('healing', 1) == 'Minor Healing Potion')
assert(names('healing', 5) == 'Minor Healing Potion,Lesser Healing Potion')            -- Lesser opened at 3, grace 6
assert(names('healing', 9) == 'Lesser Healing Potion')                                -- Minor's grace is over
assert(names('healing', 13) == 'Lesser Healing Potion,Healing Potion')                -- Healing opened at 12, grace 5
assert(names('healing', 17) == 'Healing Potion')
assert(names('healing', 21) == 'Healing Potion,Greater Healing Potion')
assert(names('healing', 24) == 'Healing Potion,Greater Healing Potion')
assert(names('healing', 26) == 'Greater Healing Potion')
assert(names('healing', 36) == 'Greater Healing Potion,Superior Healing Potion')
assert(names('healing', 43) == 'Superior Healing Potion')                             -- Major needs 45
assert(names('healing', 46) == 'Superior Healing Potion,Major Healing Potion')
assert(names('healing', 47) == 'Major Healing Potion')                                -- two levels of grace at 45
assert(names('healing', 60) == 'Major Healing Potion')                                -- only the top tier at 60
assert(names('mana', 22) == 'Lesser Mana Potion,Mana Potion')
assert(names('mana', 60) == 'Major Mana Potion')
-- The tooltip note lists every tier: the one wanted, the others that count, and the rest (grey when
-- you cannot use them yet).
do
  local note = TT.describe(T.lines.healing, 43, 6, 60)
  local lines = {}
  for line in note:gmatch('[^\n]+') do lines[#lines + 1] = line end
  assert(lines[1] == 'Tiers (> wanted, + also counts):' and #lines == #T.lines.healing + 1, note)
  assert(note:find('\n> Superior Healing Potion (level 35)', 1, true), 'the best you can use is the one wanted: ' .. note)
  assert(note:find('\n   Minor Healing Potion (level 1)', 1, true), 'a tier that no longer counts is listed plainly')
  assert(note:find('\n|cff808080   Major Healing Potion (level 45)|r', 1, true), 'a tier you cannot use yet is grey')
  assert(TT.describe(T.lines.healing, 36, 6, 60):find('\n+ Greater Healing Potion (level 21)', 1, true), 'the previous tier, while its grace lasts, also counts')
  assert(not TT.describe(T.lines.healing, 0, 6, 60):find('\n[>+]'), 'nothing counts before the first tier opens')
end
assert(names('healing', 21, 0) == 'Greater Healing Potion')                           -- no grace configured
assert(TT.text({name = 'X', level = 5, ids = {1}, bonus = '+1', minutes = 0}) == 'X (level 5): +1', 'no duration: none written')
do -- an item joins the tier of the highest staple level it reaches, that level included
  local around = TT.around({{1, 10}, {5, 20}}, {{30, 5}, {31, 4}})
  assert(table.concat(around[2].ids, ',') == '20,30' and table.concat(around[1].ids, ',') == '10,31')
end
-- "Three tiers lower" with six tiers open: three below the best, not the first
assert(select(2, TT.stocked(T.lines.healing, 60, 6, 60, 4)) == 'Healing Potion')

-- Counting adds every id of every tier that counts, and reports the best tier's name and icon.
items[929], items[1710], items[223914], items[3928] = 3, 4, 1, 100
local total, name, icon = T.count('healing', 21, 6)
assert(total == 8 and name == 'Greater Healing Potion' and icon == 134835)           -- 3 Healing + 4 + 1 Greater; Superior not usable yet
local _, _, unknown = T.count('healing', 36, 6)
assert(unknown == 134833, 'an unloaded item gets its tier\'s own icon (Superior Healing Potion), never the question mark: ' .. tostring(unknown))

-- stock: the three numbers drive everything.
local S = load('stock')
local r = S.read({rate = 2, urgent = 1, supply = 2.5})
assert(r.critical == 2 and r.town == 5 and r.max == 5 and r.grace == 6, 'the red maximum is the town stock (a stack of 1 until the size is known)')
local th = {critical = 2, town = 5, max = 20, grace = 6}                        -- hand-built: the counts themselves
do -- "Enabled" off: the reminder shows nothing and asks the lists for nothing
  local off = S.read({rate = 2, urgent = 1, supply = 4, enabled = false})
  assert(off.off and not S.read({rate = 2}).off, 'off only when turned off')
  local states = {}
  S.update(states, off, 0, true, 'Potion', 1, {itemId = 929})
  assert(states[''] == nil or not states[''].show, 'nothing shows')
  for _, entry in pairs(_G.TrapAurasShort or {}) do assert(entry.id ~= 929, 'nothing on the shopping list') end
end
assert(S.read({rate = '3', urgent = 1}).critical == 3 and S.read(nil).max == 8, 'defaults: 2 an hour, 4 hours in town')
assert(S.read(nil).critical == 2 and S.read(nil).grace == 6, 'defaults: an hour out of town, six levels of grace')
local function ev(count, resting) local show, over = S.evaluate(th, count, resting); return show, over end
assert(select(1, ev(1, false)) == true and select(1, ev(2, false)) == false)           -- out of town: only below critical
assert(select(1, ev(4, true)) == true and select(1, ev(5, true)) == false)             -- in town: below the minimum
assert(select(1, ev(21, true)) == true and select(2, ev(21, true)) == true)            -- in town: over the max, red
assert(select(1, ev(21, false)) == false)                                              -- out of town, too many: quiet
assert(select(1, ev(20, true)) == false and select(2, ev(20, true)) == false)          -- at the max: neither shown nor red
assert(S.range(th, false) == '(2-20)' and S.range(th, true) == '(5-20)')               -- both ends are counts that need no reminder
assert(S.range({critical = 2, town = 10, max = 10}, true) == '(10)')                   -- same ends: one number
do -- -1 hours turns a warning off, 0 warns only when you have none
  local none = S.read({rate = 2, urgent = 0, supply = 0})
  assert(none.critical == 1 and none.town == 1)
  assert(select(1, S.evaluate(none, 0, false)) == true and select(1, S.evaluate(none, 1, false)) == false, 'out of town: only at none')
  assert(select(1, S.evaluate(none, 0, true)) == true and select(1, S.evaluate(none, 1, true)) == false, 'in town: only at none')
  local off = S.read({rate = 2, urgent = -1, supply = -1})
  assert(off.critical == 0 and off.town == 0 and off.max == math.huge)
  assert(select(1, S.evaluate(off, 0, false)) == false and select(1, S.evaluate(off, 0, true)) == false, 'nothing is low when both warnings are off')
  assert(select(1, S.evaluate(off, 500, true)) == false, 'with the in-town warning off nothing is too many')
  assert(S.range(off, true) == '(0+)')
  local only = S.read({rate = 2, urgent = -1, supply = 5})
  assert(select(1, S.evaluate(only, 0, false)) == false and select(1, S.evaluate(only, 9, true)) == true, 'only the town warning')
  -- no town stock: a reminder that shows out of town has nothing to top up, and asks the lists for nothing
  local states = {}
  S.update(states, S.read({rate = 2, urgent = 1, supply = -1}), 0, false, 'x', 1, {itemId = 1})
  assert(states[''].show and states[''].need == 0 and _G.TrapAurasShort[states] == nil, 'no town stock: nothing to buy')
end
do -- below an out-of-town minimum above the in-town minimum: the lists never ask for more than the maximum
  local states = {}
  S.update(states, S.read({rate = 2, urgent = 4, supply = 1}), 1, false, 'x', 1, {itemId = 1})   -- the out-of-town minimum is 8, the maximum 2
  local entry = _G.TrapAurasShort[states]
  assert(states[''].show and entry.need == 1 and entry.out == 1 and entry.town == 1, 'never more than the maximum: ' .. tostring(entry and entry.out))
end
do -- a reminder for fixed items starts at the very level it is for
  local level = 12
  local Sf = load('stock', setmetatable({UnitLevel = function() return level end, IsResting = function() return false end,
    C_Item = {GetItemCount = function() return 0 end}}, {__index = _G}))
  local states = {}
  Sf.fixed(states, {}, {17056}, 12)
  assert(states[''] and states[''].show, 'at its level')
  level = 11; Sf.fixed(states, {}, {17056}, 12)
  assert(not states[''].show, 'a level below')
end
do -- the line a reminder with a "Tier to stock" counted goes to its state, and only to that one
  local cache = {}
  local St = load('stock', nil, cache)
  local line = {tiers = {}, value = 1, top = 60}
  local tiered = S.read({rate = 2, tier = 2})
  local first, second = {}, {}
  load('tiers', nil, cache).last = line
  St.update(first, tiered, 0, false, 'x', 1, {itemId = 1})
  St.update(second, tiered, 0, false, 'x', 1, {itemId = 1})
  assert(first[''].tierLine == line.tiers and second[''].tierLine == false, 'a line counted once is handed on once')
end
do -- the maximum is whole stacks of the item shown
  local cfg = {rate = 1, urgent = 1, supply = 2}
  local t, shown = S.read(cfg), {}
  _G.GetItemInfo = function() return 'x', 'l', 1, 1, 1, 't', 's', 5 end
  S.update(shown, t, 1, true, 'n', 1, {itemId = 17})
  assert(t.max == 5 and shown[''].range == '(2-5)', 'rounded up to a stack of 5; the state carries the text')
  assert(S.read(cfg, 17).max == 5 and S.read(cfg).max == 2, 'a caller that knows the item can ask for whole stacks up front')
  _G.GetItemInfo = nil
end

-- update(): one state, changed only when something did.
local all = {}
assert(S.update(all, th, 3, false, 'x', 1) == false and all[''] == nil)                -- hidden: nothing to do
assert(S.update(all, th, 1, false, 'x', 1, {itemId = 1}) == true and all[''].show and all[''].stacks == 1 and all[''].over == false)
assert(S.update(all, th, 1, false, 'x', 1, {itemId = 1}) == false)                                   -- unchanged
assert(S.update(all, th, 2, true, 'x', 1, {itemId = 1}) == true and all[''].resting == true)         -- walking into town changes it
assert(S.update(all, th, 30, true, 'x', 1, {itemId = 1}) == true and all[''].over == true)
assert(S.update(all, th, 12, false, 'x', 1, {itemId = 1}) == true and all[''].show == false and all[''].changed)
assert(S.update(all, th, 12, false, 'x', 1, {itemId = 1}) == false, 'hidden again: no change')
-- With no item to name there is nothing to remind about (a mana potion at level 1: no tier is open
-- yet, and the icon would have no tooltip to say what it is).
do
  local none = {}
  assert(S.update(none, th, 0, false, nil, nil, {}) == false and none[''] == nil, 'no item: hidden, even at a count of 0')
  assert(S.update(none, th, 0, false, 'x', 1, {itemId = 1}) == true and none[''].show)
  assert(S.update(none, th, 0, false, nil, nil, {}) == true and none[''].show == false, 'and it goes when the item does')
end

-- The real Pots aura, built for release, against a mocked game.
local entry
for _, e in ipairs(auras.entries) do if not e.ref and e.data.id == 'General - Pots' then entry = e end end
assert(entry, 'Pots is missing')
local def = bundle.build(entry, modules, false)
local state = {level = 30, resting = false}
local owned = {}
local game = sandbox(setmetatable({
  UnitLevel = function() return state.level end,
  IsResting = function() return state.resting end,
  C_Item = {GetItemCount = function(id) return owned[id] or 0 end, GetItemIconByID = function() return 134835 end},
  aura_env = {id = 'General - Pots', config = {rate = 2, urgent = 1, supply = 10, grace = 6}},
}, {__index = _G}))
game._G = game
local potions = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), game)()
assert(def.customText == nil, 'the text comes from the state (%range), not from a custom text function')
local variables = setfenv(data.compile('return ' .. def.triggers[1].trigger.customVariables, 'variables'), game)()
assert(variables.over == 'bool')
owned[1710] = 3                                                                        -- level 30: Greater Healing is the best tier
local states = {}
assert(potions(states) == false and states[''] == nil)                                 -- 3 is not below critical, out of town
game.TrapAurasShopping = {on = true}
assert(potions(states) == true and states[''].show and states[''].resting, 'at a mailbox, vendor or auction house: the town stock, out of town too')
game.TrapAurasShopping = nil; states = {}
state.resting = true
assert(potions(states) == true and states[''].stacks == 3 and states[''].icon == 134835)
assert(states[''].range == '(20)')
owned[1710] = 21
assert(potions(states) == true and states[''].over == true)                            -- too many
-- The numbers are the aura's own config: change them and everything follows.
game.aura_env.config.supply = 10.5
assert(potions(states) == true and states[''].show == false)                         -- 21 is exactly the stock now: no reminder
owned[1710] = 20
assert(potions(states) == true and states[''].show and states[''].range == '(21)')    -- one short: the text follows the config
owned[1710] = 21
-- The old tier counts while its grace lasts, then stops.
owned[1710], owned[929], state.level = 0, 4, 22                                        -- Healing is a tier below Greater (opened at 20, grace 4)
assert(potions(states) == true and states[''].stacks == 4 and states[''].show)
state.level = 25
assert(potions(states) == true and states[''].show and states[''].stacks == 0)           -- the 4 Healing potions no longer count: restock

-- An aura's settings with nothing set, as its code reads them (aura-settings.config).
local function defaults(id)
  return sandbox(setmetatable({}, {__index = _G})).TrapAurasLibrary.require('aura-settings').config(id)
end

-- Every aura that uses stock behaves the same from its own settings: the text, the colour and
-- the logic all come from the three numbers.
local checked, ran, ranges = 0, 0, 0
local function rangeText(d)
  for _, sub in ipairs(d.subRegions or {}) do
    if sub.type == 'subtext' and type(sub.text_text) == 'string' and sub.text_text:find('%range', 1, true) then return true end
  end
  return false
end
local waterSpell = {}
for _, rank in ipairs(load('mage-spells', env).water) do
  for _, id in ipairs(rank.spells) do waterSpell[id] = true end
end
for _, e in ipairs(auras.entries) do
  local d = not e.ref and e.data
  local t = d and d.triggers and d.triggers[1] and d.triggers[1].trigger
  assert(not d or not d.customText or not rangeText(d), (d and d.id or '') .. ': a custom text and %range together')
  -- (A reminder whose numbers are fixed, the mining pick, has a test of its own.)
  if t and t.custom_type == 'stateupdate' and rangeText(d) and defaults(d.id).rate then
    local def = bundle.build(e, modules, false)
    assert(d.iconSource == -1, d.id .. ': the icon comes from the trigger state, so iconSource must be -1 (a manual icon would ignore the item)')
    local cfg = defaults(d.id)
    assert(cfg.rate and cfg.urgent and cfg.supply, d.id .. ': a reminder has its stock settings')
    assert(cfg.rate > 0 and cfg.urgent <= cfg.supply, d.id .. ': hours out of order')
    -- The counts follow from the hours; the stack size is not known in this mock (a stack of 1).
    local c = {critical = cfg.urgent < 0 and 0 or math.max(1, math.ceil(cfg.rate * cfg.urgent)),
      town = cfg.supply < 0 and 0 or math.max(1, math.ceil(cfg.rate * cfg.supply))}
    local unit = d.id == 'General - Weapon Oils' and 5 or 1          -- an oil is 5 charges
    c.max = math.ceil(c.town / unit) * unit
    assert(c.critical <= c.town and c.town <= c.max + 1, d.id .. ': thresholds out of order')
    local shown, resting = {}, false
    local game = sandbox(setmetatable({
      UnitLevel = function() return 60 end, IsResting = function() return resting end,
      -- Only the first id asked about holds the stack (an aura may count several ids of one item).
      C_Item = {GetItemCount = function(id) shown.first = shown.first or id; return id == shown.first and shown.count or 0 end, GetItemIconByID = function() return 1 end,
        GetItemNameByID = function() return 'x' end},
      -- You know every spell except conjured water (so the evocation scroll is still worth it).
      IsSpellKnown = function(id) return not waterSpell[id] end, IsPlayerSpell = function() return true end,
      GetTime = function() return 0 end,
      ForeverAuras = {GetData = function() return {config = {stat = 4}} end},
      aura_env = {id = d.id, config = cfg},
    }, {__index = _G}))
    game._G = game
    local trigger = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), game)()
    assert(d.customText == nil and def.customText == nil, d.id .. ': no custom text function')
    local last
    local function run(count, rest)
      shown.count, shown.first, resting = count, nil, rest
      local states = {}
      trigger(states)
      last = states['']
      return states[''] and states[''].show or false
    end
    -- The text under the count is in the state whenever the reminder shows.
    if not t.custom:find('aura_env.bandage', 1, true) and run(0, false) then
      ranges = ranges + 1
      local want = c.critical >= c.max and '(' .. c.max .. ')' or '(' .. c.critical .. '-' .. c.max .. ')'
      assert(last.range == want, d.id .. ' ' .. tostring(last.range) .. ' ~= ' .. want)
      assert(run(0, true) and last.range == (c.town == c.max and '(' .. c.max .. ')' or '(' .. c.town .. '-' .. c.max .. ')'), d.id .. ' in town ' .. tostring(last.range))
    end
    if t.custom:find('stock.items', 1, true) and not t.custom:find('aura_env.bandage', 1, true) then
      ran = ran + 1
      assert(c.critical == 0 or (run(c.critical - 1, false) and not run(c.critical, false)), d.id .. ': out of town')
      assert(run(c.town - 1, true) and not run(c.town, true) and run(c.max + 1, true) and not run(c.max, true), d.id .. ': in town')
    end
    checked = checked + 1
  end
end
assert(ran >= 3, 'item-count auras exercised: ' .. ran)
assert(ranges >= 10, 'range texts checked: ' .. ranges)
assert(checked >= 4, 'expected converted stock auras, found ' .. checked)

-- Buff food: the dropdown choice picks the stat; the level picks the tiers.
local F = load('food-tiers', env)
local function foods(choice, level, grace)
  local out = {}
  for _, t in ipairs(F.active(choice, level, grace or 6)) do out[#out + 1] = t.level end
  return table.concat(out, ',')
end
local STAMINA, SPELL = 1, 4
assert(F.categories[SPELL].name == 'Spell Damage' and F.categories[STAMINA].name == 'Stamina')
assert(foods(SPELL, 12) == '5,10')            -- Smoked Sagefish opened at 10; Rainbow Fin keeps counting (grace 5)
assert(foods(SPELL, 15) == '10')
assert(foods(SPELL, 4) == '')                  -- nothing usable yet: the first tier opens at 5
assert(foods(STAMINA, 15) == '5,15' and foods(STAMINA, 20) == '15')  -- Goblin Deviled Clams at 15
assert(foods(99, 20) == foods(STAMINA, 20) and foods(nil, 20) == foods(STAMINA, 20), 'a stat not in the list: the first')
assert(foods(STAMINA, 36) == '25,35' and foods(STAMINA, 60) == '45')  -- Spider Sausage at 35
items[21072], items[5095], items[17222] = 3, 2, 9
local n = F.count(SPELL, 12, 6)
assert(n == 5, n)
assert(F.count(STAMINA, 36, 6) >= 9)
do -- the setting's list is the library's, in its order (the code reads the number)
  local values = listed('stat')
  assert(#values == #F.categories, 'food.stat')
  for i, category in ipairs(F.categories) do assert(values[i] == category.name, 'food.stat: value ' .. i) end
end

-- Skill-gated lines: bombs, dummies, camp items. The rank decides what counts.
local skillList = {}
local skillIds = {['First Aid'] = 129, Blacksmithing = 164, Leatherworking = 165, Alchemy = 171, Herbalism = 182, Cooking = 185,
  Mining = 186, Tailoring = 197, Engineering = 202, Enchanting = 333, Fishing = 356, Skinning = 393}
-- The game's profession list, from the rows of skillList ({name, isHeader, rank}).
local sk = setmetatable({
  GetProfessions = function()
    local out = {}
    for i, r in ipairs(skillList) do if not r[2] and #out < 6 then out[#out + 1] = i end end
    return unpack(out)
  end,
  GetProfessionInfo = function(i) local r = skillList[i]; return r[1], 0, r[3], 300, 0, 0, skillIds[r[1]] end}, {__index = env})
sk.C_Item = env.C_Item
local K = load('skills', sk)
local CT = load('craft-tiers', sk)
skillList = {{'Professions', true}, {'Engineering', false, 190}, {'Cooking', false, 40}, {'Fishing', false, 0}}
assert(K.rank(202) == 190 and K.rank(185) == 40 and K.rank(129) == 0, 'a skill you lack reads as 0')
do
  local was = skillList
  skillList = {{'Engineering', false, nil}}
  assert(K.rank(202) == 0, 'a profession the game gives no rank for: 0')
  skillList = was
end
assert(load('skills', setmetatable({}, {__index = env})).rank(202) == nil, 'no skill list: unknown')
local function tn(line, rank, grace)
  local out = {}
  for _, t in ipairs(load('tiers', sk).active(line.tiers, rank, grace or 40, 300)) do out[#out + 1] = t.name end
  return table.concat(out, ',')
end
assert(not CT.usable(CT.lines.bombs, nil) and not CT.usable(CT.lines.bombs, 29) and CT.usable(CT.lines.bombs, 30), 'an unknown rank is not usable')
assert(tn(CT.lines.bombs, 30) == 'Rough Copper Bomb')
assert(tn(CT.campfire, 250, 100) == 'Expert Campfire Kit', tn(CT.campfire, 250, 100))
assert(tn(CT.campfire, 250, true) == 'Basic Campfire Kit,Journeyman Campfire Kit,Expert Campfire Kit', 'always count lower tiers')
assert(tn(CT.campfire, 153, true) == 'Basic Campfire Kit,Journeyman Campfire Kit')
assert(load('stock', sk).read({grace = 40, allTiers = true}).grace == true)
assert(load('stock', sk).read({grace = 40, allTiers = false}).grace == 40)
assert(load('stock', sk).read({rate = 2.5, urgent = 1.5, supply = 3}).town == 8, 'a part item in town rounds up (7.5 is 8)')
assert(load('stock', sk).read({rate = 2.5, urgent = 1.5, supply = 3}).critical == 4, 'and out of town (3.75 is 4)')
assert(tn(CT.lines.bombs, 190) == 'Big Bronze Bomb,Iron Grenade,Big Iron Bomb')  -- grace 15 at 190, 17 at 175
assert(tn(CT.lines.bombs, 205) == 'Big Iron Bomb,Mithril Frag Bomb')
do -- bombs: the best one by stun (default), damage or blast radius
  local function names(line) local o = {} for _, t in ipairs(line.tiers) do o[#o + 1] = t.name end return table.concat(o, ',') end
  assert(names(CT.bombs(1)) == 'Rough Copper Bomb,Large Copper Bomb,Small Bronze Bomb,Big Bronze Bomb,Iron Grenade,Big Iron Bomb,The Big One', names(CT.bombs(1)))
  assert(names(CT.bombs(2)) == 'Rough Copper Bomb,Large Copper Bomb,Small Bronze Bomb,Big Bronze Bomb,Iron Grenade,Big Iron Bomb,Mithril Frag Bomb,The Big One,Thorium Grenade,Dark Iron Bomb', 'by damage: ' .. names(CT.bombs(2)))
  assert(names(CT.bombs(3)) == 'Rough Copper Bomb,Large Copper Bomb,Big Bronze Bomb,Big Iron Bomb,Mithril Frag Bomb,The Big One', 'by blast radius: ' .. names(CT.bombs(3)))
  assert(names(CT.bombs(nil)) == names(CT.bombs(1)) and names(CT.bombs(9)) == names(CT.bombs(1)), 'stun is the default')
  assert(CT.bombs(2) == CT.bombs(2), 'the same table for the same choice, so a reminder\'s state does not change every time')
  local MS = load('mage-spells', sk)
  assert(MS.armor(99) == MS.armors[1] and MS.armor(nil) == MS.armors[1], 'an armor not in the list: the first')
  assert(tn(CT.bombs(3), 221, 0) == 'Mithril Frag Bomb' and tn(CT.bombs(2), 300, 0) == 'Dark Iron Bomb' and tn(CT.bombs(3), 300, 0) == 'The Big One')
  assert(tn(CT.bombs(1), 221, 0) == 'Big Iron Bomb', 'at 221 the longest stun is the Big Iron Bomb, not the Mithril Frag Bomb: ' .. tn(CT.bombs(1), 221, 0))
  assert(tn(CT.bombs(2), 221, 0) == 'Mithril Frag Bomb')
  assert(tn(CT.bombs(1), 230, 0) == 'The Big One')
  local focus = listed('focus')
  assert(table.concat(focus, '|') == 'Longest stun|Most damage|Largest blast radius', 'bombs.focus: the order of craft-tiers.bombs')
end
assert(tn(CT.lines.dummies, 190) == 'Target Dummy,Advanced Target Dummy' and tn(CT.lines.dummies, 200) == 'Advanced Target Dummy')
assert(tn(CT.lines.dummies, 300) == 'Masterwork Target Dummy')
local fishing = CT.campLine(7)
assert(fishing.name == 'Fishing' and not CT.usable(fishing, 0) and CT.usable(fishing, 20), 'Fishing is the seventh choice')
do -- a choice is a profession's camp items, in skill order, each saying what it gives
  local names = {}
  for i, tier in ipairs(fishing.tiers) do names[i] = tier.name .. ' ' .. tier.level end
  assert(table.concat(names, ', ') == 'Fish Bowl 20, Fishing Rack 140, Fishing Hut 300', table.concat(names, ', '))
  for _, line in ipairs(CT.camp) do
    for i, tier in ipairs(line.tiers) do
      assert(tier.bonus and tier.bonus ~= '', tier.name .. ': what it gives')
      assert(i == 1 or tier.level > line.tiers[i - 1].level, line.name .. ': in skill order')
    end
  end
  local note = load('tiers', sk).describe(fishing.tiers, 150, 0, 300)
  assert(note:find('Fishing Rack (skill 140): +8% stats + fish', 1, true), note)
  assert(CT.isFishBowl(279967) and not CT.isFishBowl(279965), 'the Fish Bowl alone')
end
assert(CT.campfire.name == 'Campfire' and CT.usable(CT.campfire, 1) and not CT.usable(CT.campfire, 0))
assert(CT.campLine(999).name == 'Fishing' and CT.campLine(nil).name == 'Fishing', 'an unknown choice: Fishing')
do -- "Tier to stock": Lowest asks for the Fish Bowl at Fishing 225, and the Rack you carry still counts
  local T = load('tiers', sk)
  local _, name = T.counted(CT.campLine(7).tiers, 225, 0, 300, 5)
  assert(name == 'Fish Bowl', tostring(name))
  assert(select(2, T.counted(CT.campLine(7).tiers, 225, 0, 300, 1)) == 'Fishing Rack', 'best: the Rack')
  assert(T.counted(CT.campLine(7).tiers, 10, 0, 300, 5) == 0, 'nothing usable: 0, as count gives')
  assert(select(2, T.stocked(CT.campLine(7).tiers, 300, 0, 300, nil)) == 'Fishing Rack', 'no choice given: one tier lower')
end
for _, line in ipairs(CT.camp) do assert(line.name ~= 'Campfire', 'a campfire is not a choice') end
for _, line in ipairs({CT.campfire, unpack(CT.camp)}) do
  assert(K.names[line.skill], line.name .. ': unknown skill ' .. line.skill)
end
do
  -- each choice is the profession, then its camp items: "Fishing: Fish Bowl, Fishing Rack, Fishing Hut"
  local values = listed('camp')
  assert(#values == #CT.camp, 'camp.item')
  for i, v in ipairs(values) do
    local names = {}
    for j, tier in ipairs(CT.campLine(i).tiers) do names[j] = tier.name end
    assert(v == CT.campLine(i).name .. ': ' .. table.concat(names, ', '), 'camp.item: value ' .. i)
  end
end

-- The real skill-gated auras against a mocked game.
local function built(id)
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.data.id == id then return bundle.build(e, modules, false), e.data end
  end
  error('missing aura ' .. id)
end
local counts = {}
local function skillGame(config)
  local g = sandbox(setmetatable({
    GetProfessions = sk.GetProfessions, GetProfessionInfo = sk.GetProfessionInfo,
    IsResting = function() return false end, UnitLevel = function() return 60 end,
    C_Item = {GetItemCount = function(id) return counts[id] or 0 end, GetItemIconByID = function() return 7 end,
      GetItemNameByID = function() return 'item' end},
    GetTime = function() return 0 end,
    ForeverAuras = {GetData = function() return {config = {camp = 1, stat = 4}} end},
    aura_env = {config = config},
  }, {__index = _G}))
  g._G = g
  return g
end
-- The aura's first trigger, run as that aura (its id says whose settings it reads).
local function trigger(def, g)
  g.aura_env.id = def.id
  return setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()
end
for _, id in ipairs({'Engineering - Bombs', 'Engineering - Target Dummies', 'General - Camp Items'}) do
  local def, d = built(id)
  local g = skillGame(data.copy(d.config)); g.aura_env.id = d.id
  -- Fishing chosen, as its default would follow the professions below
  g.TrapAurasLibrary.require('settings').set('camp.item', listed('camp')[7], 'account')
  local run = trigger(def, g)
  counts = {}
  skillList = {{'Engineering', false, 0}, {'Cooking', false, 0}, {'Fishing', false, 0}}
  local states = {}
  run(states)
  assert(states[''] == nil or not states[''].show, id .. ': shown without the skill')
  skillList = {{'Engineering', false, 300}, {'Cooking', false, 300}, {'Fishing', false, 300}}
  g.TrapAurasLibrary.require('settings').relearn()   -- as SKILL_LINES_CHANGED does in the game
  run(states)
  assert(states[''] and states[''].show and states[''].stacks == 0, id .. ': empty stock must remind')
  assert(type(states[''].tierLine) == 'table' and states[''].tierValue == 300, id .. ': its line in the state, for the right-click menu')
  counts[4394], counts[10586], counts[16005], counts[16023], counts[279966], counts[279981] = 9, 9, 9, 9, 9, 9   -- 279966: the Fishing Hut, the best at 300
  assert(set(g.aura_env.config, 'rate', 2))
  run(states)
  assert(states[''].show == false, id .. ': stocked, out of town')
  g.GetProfessions, g.GetProfessionInfo = nil, nil -- no profession list at all: unknown rank, nothing to offer
  counts = {}
  states = {}
  run(states)
  assert(states[''] == nil, id .. ': an unreadable skill hides the reminder')
end

-- Level- and spell-gated auras against a mocked game.
local known, level, mouse, attrs = {}, 60, nil, {}
local clock, getCalls, groupStat, groupImbue, groupOil = 0, 0, 4, 2, 1
local function worldGame(config, debug)
  local g = sandbox(setmetatable({
    UnitLevel = function() return level end, IsResting = function() return false end,
    InCombatLockdown = function() return false end, IsSwimming = function() return nil end,
    IsSpellKnown = function(id) return known[id] == true end,
    C_Item = {GetItemCount = function(id) return counts[id] or 0 end, GetItemIconByID = function() return 7 end,
      GetItemNameByID = function() return 'item' end},
    GetTime = function() return clock end,
    ForeverAuras = {GetData = function() getCalls = getCalls + 1; return {config = {stat = groupStat, imbue = {imbue = groupImbue}, oil = {oil = groupOil}}} end},
    aura_env = {config = config, button = {EnableMouse = function(_, on) mouse = on end, SetAttribute = function(_, k, v) attrs[k] = v end}},
  }, {__index = _G}), debug)
  g._G = g
  return g
end
local function shows(id, setup)
  local def, d = built(id)
  local g = worldGame(data.copy(d.config)); g.aura_env.id = d.id
  g.aura_env.id = id
  local run = trigger(def, g)
  counts, known, level = {}, {}, 60
  if setup then setup(g.aura_env.config) end
  local states = {}
  run(states)
  return states[''] and states[''].show and states[''] or nil, g, run, states
end
-- The buff icons offer only out of town (shared:out-of-town): the trigger is false in an inn or a city.
do
  local def = built('General - Camp Item')
  local custom
  for _, t in ipairs(def.triggers) do
    local c = type(t) == 'table' and t.trigger and t.trigger.custom
    if type(c) == 'string' and c:find('inTown', 1, true) then custom = c end
  end
  local g = worldGame({}); g.aura_env.id = def.id
  local resting = false
  g.IsResting = function() return resting end
  local out = setfenv(data.compile('return ' .. assert(custom, 'no out-of-town trigger'), 'out-of-town'), g)()
  assert(out() == true, 'in the wild')
  resting = true; assert(out() == false, 'in town')
end
-- familiar scrolls: Rat 5, Frog 16, Cat 25, the previous one counting for a while
assert(not shows('Mage - Familiar Scrolls', function() level = 4 end))
level = 10
local st = shows('Mage - Familiar Scrolls', function() level = 10 end)
assert(st and st.stacks == 0, 'level 10 can use a Rat scroll; none in the bags is a reminder')
counts[275069] = 9
local _, _, run, scrolls = shows('Mage - Familiar Scrolls', function() level = 18; counts[275069] = 9 end)
assert(scrolls[''] == nil, 'at 18 the 9 Rat scrolls still count (grace): nothing to remind')
level, counts[277483] = 20, 0
run(scrolls)
assert(scrolls[''].show and scrolls[''].stacks == 0, 'at 20 only Frog counts (the 9 Rat scrolls do not)')
-- imbue: the dropdown picks the line
assert(not shows('Mage - Imbue Scrolls', function() level = 15 end), 'Imbue Frost opens at 16')
assert(shows('Mage - Imbue Scrolls', function() level = 16 end))
local _, _, _, s2 = shows('Mage - Imbue Scrolls', function(c) level = 16; assert(set(c, 'imbue', 1)) end)
assert(s2[''] and s2[''].show, 'Lesser Flame (5) is usable at 16 with none: remind')
-- evocation: stops once a good enough water is known
assert(shows('Mage - Evocation Scrolls', function() known[6127] = true end), 'Spring Water (rank 4) is not enough to stop')
assert(not shows('Mage - Evocation Scrolls', function() known[10138] = true end), 'Mineral Water (rank 5) is')
-- rune auras need a spell that uses them
assert(not shows('Mage - Portal Runes') and not shows('Mage - Teleport Runes'))
assert(shows('Mage - Portal Runes', function() known[10059] = true end))
assert(shows('Mage - Teleport Runes', function() known[3561] = true end))
assert(not shows('Mage - Portal Runes', function() known[3561] = true end), 'a teleport spell does not make you need portal runes')
-- conjured food and water follow the best rank you know; the button only takes clicks when there is room
assert(not shows('Mage - Conjured Water'))
local w = shows('Mage - Conjured Water', function() known[5504], known[10138] = true, true end)
assert(w and w.stacks == 0 and mouse == true)
local _, _, runw, sw = shows('Mage - Conjured Water', function() known[10138] = true; counts[8077] = 3; counts[5350] = 100 end)
assert(sw[''].stacks == 3, 'only the best rank counts, not Conjured Water')
assert(attrs.macrotext == '/cast Conjure Water(Rank 5)', 'the click casts the rank by number: ' .. tostring(attrs.macrotext))
counts[8077] = 80
runw(sw)
assert(mouse == false and not sw[''].show, 'at the limit no click is offered')
-- A rank just trained makes 2 a cast and 2 more a level: the one before is conjured until the new one makes 8.
do
  local function both() known[6127], known[10138] = true, true end
  local st = shows('Mage - Conjured Water', function() both(); level = 41; counts[3772], counts[8077] = 5, 2 end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 4)' and st.itemId == 3772, 'level 41: Mineral Water makes 4, so Spring Water is conjured')
  assert(st.stacks == 7, 'the rank conjured and the better one both count')
  assert(st.note:find('> Conjured Spring Water (level 30): a cast makes 20', 1, true) and st.note:find('+ Conjured Mineral Water (level 40): a cast makes 4', 1, true), st.note)
  assert(st.note:find('   Conjured Purified Water (level 20): not trained', 1, true) and st.note:find('|cff808080   Conjured Sparkling Water (level 50)', 1, true), st.note)
  -- a better water you cannot drink yet (another mage's) does not count
  st = shows('Mage - Conjured Water', function() both(); level = 41; counts[3772], counts[8077], counts[8078] = 5, 2, 20 end)
  assert(st.stacks == 7, 'Sparkling Water (level 50) at 41 does not count: ' .. tostring(st.stacks))
  st = shows('Mage - Conjured Water', function() both(); level = 43; counts[3772], counts[8077] = 5, 2 end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 5)' and st.stacks == 2, 'level 43: it makes 8, so the new rank, and the old water no longer counts')
  shows('Mage - Conjured Water', function(c) both(); level = 41; assert(set(c, 'least', 1)) end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 5)', '"Switch rank at" 1: always the newest')
  shows('Mage - Conjured Water', function() known[5504] = true; level = 4 end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 1)', 'nothing makes 8 yet: the one that makes the most')
  -- "Tier to stock": the rank "Switch rank at" picks is the best; a lower choice is a rank you know
  -- below it (level 47 knows ranks 1 to 5, Mineral Water the best; Sparkling Water is for level 50).
  local function upTo5() for _, s in ipairs({5504, 5505, 5506, 6127, 10138}) do known[s] = true end; level = 47 end
  st = shows('Mage - Conjured Water', function(c) upTo5(); counts[3772], counts[8077], counts[8078] = 1, 2, 4; assert(set(c, 'tier', 2)) end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 4)' and st.itemId == 3772, 'one tier lower: Spring Water: ' .. tostring(attrs.macrotext))
  assert(st.stacks == 3, 'the rank asked for and the better ones count, not Sparkling Water before 50: ' .. st.stacks)
  assert(st.note:find('> Conjured Spring Water', 1, true), st.note)
  assert(type(st.tierLine) == 'table' and #st.tierLine == 5 and st.tierLine[5].name == 'Conjured Mineral Water' and st.tierValue == 47,
    'its line in the state, for the right-click menu: the ranks you know up to the best')
  local TT = load('tiers', env)
  assert(TT.choiceTier(st.tierLine, st.tierValue, 1) == 5 and TT.choiceTier(st.tierLine, st.tierValue, 5) == 1, 'the menu names Mineral Water best, Conjured Water lowest')
  shows('Mage - Conjured Water', function(c) upTo5(); assert(set(c, 'tier', 5)) end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 1)', 'lowest: the first rank you know')
  shows('Mage - Conjured Water', function(c) upTo5(); assert(set(c, 'tier', 1)) end)
  assert(attrs.macrotext == '/cast Conjure Water(Rank 5)', 'best: as before')
  shows('Mage - Conjured Food', function(c) known[990], known[6129], known[10144] = true, true, true; level = 47; assert(set(c, 'tier', 3)) end)
  assert(attrs.macrotext == '/cast Conjure Food(Rank 3)', 'two tiers lower, of the food ranks you know: Rye: ' .. tostring(attrs.macrotext))
  assert(defaults('Mage - Conjured Water').tier == 1 and defaults('Mage - Conjured Food').tier == 1 and defaults('Mage - Mana Gems').tier == 1, 'the best by default')
  st = shows('Mage - Conjured Food', function() known[10145], known[10144] = true, true; level = 54 end)
  assert(attrs.macrotext == '/cast Conjure Food(Rank 5)' and st.itemId == 8075, 'Sweet Roll makes 6 at 54 (2.25 a level): Sourdough still')
  local M = load('conjured', env)
  assert(M.makes(M.kinds.water.ranks[7], 60) == 10 and M.makes(M.kinds.water.ranks[8], 60) == 20 and M.makes(M.kinds.food.ranks[6], 60) == 20 and M.makes(M.kinds.water.ranks[1], 60) == 20)
  items[8077], items[8078] = 2, 20
  local was = rawget(env, 'IsSpellKnown'); env.IsSpellKnown = function() return false end
  assert(M.stock('water', {rank = 5}, 50) == 22 and M.stock('water', {rank = 5}, 49) == 2, 'a rank counts from the very level it opens at')
  local _, note = M.stock('water', {rank = 5}, 49)
  local _, untrained = note:gsub('not trained', '')
  assert(untrained == 5, 'only a rank you could have learned is "not trained": ' .. untrained)
  assert(M.least == 8, 'switch rank at 8 by default')
  env.IsSpellKnown, items[8077], items[8078] = was, nil, nil
end
assert(not shows('Mage - Conjured Food'))
assert(shows('Mage - Conjured Food', function() known[587] = true end))
-- Hovering shows the standard tooltip of the item that counts (the best tier).
local fam = shows('Mage - Familiar Scrolls', function() level = 18 end)
assert(fam.itemId == 277483 and fam.tooltip == nil, 'standard item tooltip: ' .. tostring(fam.tooltip))
local feather = shows('General - Light Feathers')
assert(feather.itemId == 17056 and feather.tooltip == nil)
assert(not shows('General - Light Feathers', function() level = 11 end), 'not before Slow Fall can be learned (level 12)')
-- A priest needs them for Levitate: only once it is known, at any level.
do
  local _, d = built('General - Light Feathers')
  assert(d.load.use_class == false and d.load.class.multi.MAGE and d.load.class.multi.PRIEST and not d.load.class.multi.ROGUE, 'mages and priests')
  local function priest(setup)
    local def = built('General - Light Feathers')
    local g = worldGame(data.copy(d.config)); g.aura_env.id = def.id
    g.UnitClass = function() return 'Priest', 'PRIEST' end
    local run = trigger(def, g)
    counts, known, level = {}, {}, 60
    setup()
    local states = {}
    run(states)
    return states[''] and states[''].show and states[''] or nil
  end
  assert(not priest(function() end), 'a priest without Levitate: nothing')
  local st = priest(function() known[1706] = true; level = 34 end)
  assert(st and st.itemId == 17056, 'a priest with Levitate is reminded')
end
-- Infernal Stones: a warlock who knows Inferno (the load), one an hour.
do
  local _, d = built('Warlock - Infernal Stones')
  assert(d.load.use_spellknown and d.load.spellknown == 1122 and d.load.class.single == 'WARLOCK', 'once Inferno is known')
  local st = shows('Warlock - Infernal Stones')
  assert(st and st.itemId == 5565 and st.stacks == 0, 'none carried: a reminder')
  assert(not shows('Warlock - Infernal Stones', function() counts[5565] = 2 end), 'two hours of stones is enough out of town')
  assert(defaults('Warlock - Infernal Stones').rate == 1)
end
-- The food stat is one setting (food.stat), read by Buff Food and by the Stat Food buff.
do
  assert(defaults('General - Buff Food').stat == 4, 'Spell Damage by default')
  -- Buff Food counts the food of its stat (4 = Spell Damage: Smoked Sagefish at 10).
  local low = shows('General - Buff Food', function() level = 12; counts[21072] = 0 end)
  assert(low and low.stacks == 0, 'no spell damage food: remind')
  local _, gl, runl, sl = shows('General - Buff Food', function() level = 12; counts[21072] = 1 end)
  assert(sl[''] and sl[''].stacks == 1, 'counted its stat: ' .. tostring(sl[''] and sl[''].stacks))
  assert(set(gl.aura_env.config, 'stat', 1))                               -- Stamina: no Sagefish in that list
  runl(sl)
  assert(sl[''].stacks == 0, 'changing the stat changes what is counted')

  -- Food: the best food you carry for the stat, nothing when there is none.
  local def, d = built('General - Stat Food')
  local macros = {}
  local g = worldGame({}); g.aura_env.id = def.id
  g.aura_env.button = {SetAttribute = function(_, k, v) macros[#macros + 1] = tostring(k) .. '=' .. tostring(v) end}
  local run = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)()
  counts, level, groupStat, clock = {}, 12, 4, 100
  local states = {}
  run(states)
  assert(states[''] == nil and macros[#macros] == 'macrotext=nil', 'no food: nothing shows')
  counts[21072], counts[5095] = 2, 9
  clock = 110
  assert(run(states) == true and states[''].show and states[''].itemId == 21072, 'Smoked Sagefish (level 10) beats Rainbow Fin (level 5)')
  assert(macros[#macros] == 'macrotext=/use item', 'the macro uses the food\'s name')
  assert(run(states) == false, 'nothing changed')
  level = 8
  assert(run(states) == true and states[''].itemId == 5095, 'at level 8 only the Albacore is usable')
  counts[5095] = 0
  assert(run(states) == true and states[''].show == false and macros[#macros] == 'macrotext=nil', 'eaten the last one: stop')
  assert(d.triggers[1].trigger.type == 'custom' and def.triggers[1].trigger.events:find('TRAP_BUFF_EARLY', 1, true) and d.iconSource == 3, 'Well Fed missing or running out (shared:buff-wanted), the food\'s icon')
end
-- Camp Item: no campfire nearby -> a campfire kit; campfire nearby -> your camp item, else any other you
-- carry; nothing when the items are on cooldown (and Camp Benefits hides it through its own trigger).
do
  local def = built('General - Camp Item')
  local buffs, ready = {}, true
  local macros = {}
  local g = worldGame({camp = 1}); g.aura_env.id = 'General - Camp Item'
  g.aura_env.campButton = {SetAttribute = function(_, k, v) macros[#macros + 1] = tostring(k) .. '=' .. tostring(v) end}
  g.UnitAura = function(unit, i)
    local names = {}
    for name in pairs(buffs) do names[#names + 1] = name end
    table.sort(names)
    return names[i]
  end
  g.C_Container = {GetItemCooldown = function(id) return ready[id] == false and 100 or 0, ready[id] == false and 15 or 0 end}
  g.math = setmetatable({random = function(n) return n end}, {__index = math})   -- always the last candidate
  local run = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)()
  local function go(camp, setup)
    g.aura_env.config = {campfire = {camp = camp}}
    g.aura_env.campPick = nil
    buffs, ready, counts = {}, {}, {}
    setup()
    local states = {}
    run(states)
    return states[''] and states[''].show and states[''].itemId or nil
  end
  local KIT, BASIC, BOWL, ANVIL, LODE = 279961, 279981, 279967, 279988, 279960
  local FISH, ANV = 7, 0
  for i, line in ipairs(load('craft-tiers', sk).camp) do if line.name == 'Blacksmithing' then ANV = i end end
  assert(not go(FISH, function() end), 'nothing carried: nothing to do')
  -- 1. No campfire nearby: the best kit you carry (whatever else you carry).
  assert(go(FISH, function() counts[BASIC], counts[KIT] = 3, 2 end) == KIT, 'the best kit')
  assert(macros[#macros] == 'macrotext=/use item')
  assert(go(FISH, function() counts[KIT] = 1; ready[KIT] = false end) == nil, 'the kit is on cooldown')
  assert(not go(FISH, function() counts[BOWL] = 1 end), 'camp items but no kit: nothing to put down yet')
  -- 3. A campfire is nearby: the camp item you chose.
  assert(go(FISH, function() counts[KIT], counts[BOWL] = 1, 1; buffs['Campfire Nearby'] = true end) == BOWL, 'the chosen item')
  -- 5. Not carried: any other camp item you carry; the same one while it stays usable.
  local other = go(FISH, function() counts[ANVIL], counts[LODE] = 1, 1; buffs['Campfire Nearby'] = true end)
  assert(other == ANVIL or other == LODE, 'another camp item')
  assert(go(ANV, function() counts[ANVIL], counts[BOWL] = 1, 1; buffs['Campfire Nearby'] = true end) == ANVIL, 'the chosen one wins over others')
  -- 6. All on cooldown: nothing.
  assert(not go(FISH, function() counts[BOWL], counts[ANVIL] = 1, 1; ready[BOWL], ready[ANVIL] = false, false; buffs['Campfire Nearby'] = true end))
  -- The Fish Bowl does not stack with Blessing of Kings: another item is offered instead.
  assert(go(FISH, function() counts[BOWL], counts[ANVIL] = 1, 1; buffs['Campfire Nearby'], buffs['Blessing of Kings'] = true, true end) == ANVIL)
  assert(not go(FISH, function() counts[BOWL] = 1; buffs['Campfire Nearby'], buffs['Blessing of Kings'] = true, true end), 'only the bowl, blocked')
  assert(macros[#macros] == 'macrotext=nil')
end

-- Sleeping Bag: offered while carried, ready and Well-Rested is short of three stacks.
do
  local def = built('General - Sleeping Bag')
  local stacks, ready, macros = nil, true, {}
  local g = worldGame({}); g.aura_env.id = 'General - Sleeping Bag'
  g.aura_env.button = {SetAttribute = function(_, k, v) macros[#macros + 1] = tostring(k) .. '=' .. tostring(v) end}
  g.AuraUtil = {FindAuraByName = function(name) if name == 'Well-Rested' and stacks then return name, 1, stacks end end}
  g.C_Container = {GetItemCooldown = function() return ready and 0 or 100, ready and 0 or 15 end}
  g.IsInInstance = function() return false, 'none' end
  local run = setfenv(data.compile('return ' .. def.triggers[2].trigger.custom, 'trigger'), g)()
  local function go() local st = {}; run(st); return st[''] and st[''].show end
  -- only by a campfire, when asked
  counts = {[211527] = 1}
  g.TrapAurasLibrary.require('settings').set('sleeping.campfire', true, 'account')
  assert(not go(), 'no campfire')
  g.TrapAurasLibrary.require('settings').set('sleeping.campfire', false, 'account')
  counts = {}
  assert(not go(), 'not carried')
  counts[211527] = 1
  assert(go() and macros[#macros]:find('^macrotext=/use '), 'carried, ready, no buff: offered')
  stacks = 2; assert(go(), 'two stacks: still')
  stacks = 3; assert(not go() and macros[#macros] == 'macrotext=nil', 'three: done')
  stacks, ready = nil, false; assert(not go(), 'on cooldown')
  stacks, ready = nil, true; g.IsInInstance = function() return true, 'party' end
  assert(not go() and macros[#macros] == 'macrotext=nil', 'inside a dungeon: hidden')
  g.IsInInstance = function() return true, 'pvp' end; assert(go(), 'a battleground is not a dungeon')
  g.IsInInstance = function() return false, 'none' end
end

-- No Sleeping Bag: only for a character that has carried it, then whenever it is not in the bags.
do
  local def = built('General - No Sleeping Bag')
  local g = worldGame({}); g.aura_env.id = 'General - No Sleeping Bag'
  local run = trigger(def, g)
  local function go() local st = {}; run(st); return st[''] and st[''].show end
  counts = {}
  assert(not go(), 'never carried: nothing')
  counts[211527] = 1; assert(not go(), 'carried: nothing to say')
  counts = {}; assert(go(), 'gone since: a reminder')
  g.TrapAurasLibrary.require('settings').set('stock.sleepingBag.enabled', false, 'account')
  assert(not go(), 'turned off')
end
print('stock and potion tier tests passed')

-- Buffs row order: Blink at the left end, the rest in the group's order.
do
  local group
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.data.id == 'Buffs' then group = e end
  end
  assert(group and group.data.sort == 'custom', 'Buffs must sort by its own function')
  local sort = setfenv(data.compile('return ' .. bundle.build(group, modules, false).customSort, 'sort'), {})()
  local ids = {'General - Stat Food', 'Mage - Use Blink', 'General - Pet', 'Mage - Arcane Intellect'}
  local items = {}
  for i, id in ipairs(ids) do items[i] = {id = id, dataIndex = i} end
  table.sort(items, sort)
  local order = {}
  for i, item in ipairs(items) do order[i] = item.id end
  assert(table.concat(order, ',') == 'Mage - Use Blink,General - Stat Food,General - Pet,Mage - Arcane Intellect', table.concat(order, ','))
  for _, e in ipairs(auras.entries) do
    assert(e.ref or (e.data.id ~= 'General - Swiftness Pot' and e.data.id ~= 'General - Swim Speed Pot'),
      e.data.id .. ': gone, the Combat bar\'s Swiftness place does its job')
  end
end

-- CDs are laid out like Items (centred column, left centre anchor, no change from the start). A
-- centred vertical grid builds each column from the bottom up, so sorting the longest remaining
-- first puts the shortest remaining at the top.
for _, e in ipairs(auras.entries) do
  if not e.ref and e.data.id == 'CDs' then
    assert(e.data.sort == 'descending' and e.data.gridType == 'VR' and e.data.selfPoint == 'LEFT',
      'CDs: centred column, longest remaining at the bottom')
  end
end

-- Find Minerals only for miners; the Pet aura follows the scroll you carry, then the default pet.
do
  -- Find Minerals has no code in its triggers: it loads only for someone who knows the spell (a miner).
  do
    local _, d = built('Mining - Find Minerals')
    assert(d.load.use_spellknown and d.load.spellknown == 2580 and #d.triggers == 2 and d.triggers[1].trigger.type == 'aura2' and d.triggers[2].trigger.events == 'TRAP_CHILL TRAP_LIBRARY')
    -- Find Herbs is its twin for herbalists; one tracking at a time, so either one on hides both.
    local _, h = built('Herbalism - Find Herbs')
    assert(h.load.use_spellknown and h.load.spellknown == 2383 and #h.triggers == 2 and h.triggers[1].trigger.type == 'aura2')
    for _, t in ipairs({d.triggers[1].trigger, h.triggers[1].trigger}) do
      local names = table.concat(t.auranames, ',')
      assert(t.matchesShowOn == 'showOnMissing' and names:find('Find Minerals', 1, true) and names:find('Find Herbs', 1, true), names)
    end
  end

  local pet = built('General - Pet')
  local macro, icon, scripts = nil, nil, {}
  local btn = setmetatable({SetAttribute = function(_, k, v) if k == 'macrotext' then macro = v end end,
    SetScript = function(_, n, f) scripts[n] = f end}, {__index = function() return function() end end})
  local petResting = false
  local game = sandbox(setmetatable({
    IsResting = function() return petResting end,
    CreateFrame = function() return btn end, UIParent = {GetEffectiveScale = function() return 1 end}, RegisterStateDriver = function() end,
    InCombatLockdown = function() return false end, UnitLevel = function() return level end,
    C_Item = {GetItemCount = function(id) return counts[id] or 0 end},
    C_Spell = {GetSpellTexture = function(id) return 'spell' .. id end},
    C_PetJournal = {GetNumPets = function() return 2 end, GetPetInfoByIndex = function(i)
      if i == 1 then return 'g1', 1, true, 'Sparky', 5, false, false, 'Mini Diablo', 'icon_diablo' end
      return 'g2', 2, false, nil, 1, false, false, 'Cat', 'icon_cat'
    end},
    aura_env = {id = 'General - Pet', region = setmetatable({SetIcon = function(_, i) icon = i end, GetFrameLevel = function() return 1 end,
      IsVisible = function() return true end}, {__index = function() return function() end end})},
  }, {__index = _G}))
  game._G = game
  local S = game.TrapAurasLibrary.require('settings')
  local init = data.compile(pet.actions.init.custom, 'init')
  counts, level = {}, 60
  setfenv(init, game)()
  assert(macro == '/dismount\n/randompet' and icon:find('Ability_Hunter_BeastCall'), 'no scroll, no default pet: a random pet, a pet icon')
  S.set('pet.name', 'Mini Diablo', 'character')
  scripts.OnEvent()
  assert(macro == '/dismount\n/summonpet Mini Diablo' and icon == 'icon_diablo', 'the default pet from the settings, with its own icon')
  S.set('pet.name', 'mini diablo', 'character'); scripts.OnEvent()
  assert(macro == '/dismount\n/summonpet mini diablo' and icon == 'icon_diablo', 'any case')
  S.set('pet.name', 'Sparky', 'character'); scripts.OnEvent()
  assert(macro == '/dismount\n/summonpet Sparky' and icon == 'icon_diablo', 'the name you gave it')
  S.set('pet.name', 'Cat', 'character'); scripts.OnEvent()
  assert(macro == '/dismount\n/randompet' and icon:find('Ability_Hunter_BeastCall'), 'a pet you do not own: a random pet')
  S.set('pet.name', 'Nothing Like It', 'character'); scripts.OnEvent()
  assert(macro == '/dismount\n/randompet', 'not a pet at all: a random pet')
  S.set('pet.name', 'Mini Diablo', 'character'); scripts.OnEvent()
  S.set('pet.plain', false, 'character'); scripts.OnEvent()
  assert(macro == nil, 'pets with no bonus switched off: nothing to summon')
  counts[277483] = 1; scripts.OnEvent()
  assert(macro == '/dismount\n/use item:277483', 'a familiar scroll still works (it has a bonus)')
  counts[277483] = nil; S.clear('pet.plain', 'character'); scripts.OnEvent()
  -- In town a familiar scroll is not spent: the click summons a plain pet there.
  counts[277483], petResting = 1, true; scripts.OnEvent()
  assert(macro == '/dismount\n/summonpet Mini Diablo' and icon == 'icon_diablo', 'resting: the default pet, not the scroll')
  petResting = false; scripts.OnEvent()
  assert(macro == '/dismount\n/use item:277483', 'out of town again: the scroll')
  -- "Use familiar scrolls" off (the Farming profile): a plain pet, never the scroll's long cast.
  S.set('pet.familiar', false, 'character'); scripts.OnEvent()
  assert(macro == '/dismount\n/summonpet Mini Diablo' and icon == 'icon_diablo', 'familiar scrolls off: the default pet, not the scroll')
  S.clear('pet.familiar', 'character'); scripts.OnEvent()
  counts[277483] = nil; scripts.OnEvent()
  counts[277483] = 1                            -- a Frog scroll
  scripts.OnEvent()
  assert(macro == '/dismount\n/use item:277483' and icon == 'spell1302285', 'a familiar scroll comes first, with its own icon')
  counts[277493] = 1
  scripts.OnEvent()
  assert(macro == '/dismount\n/use item:277493' and icon == 'spell1302303', 'Cat beats Frog')
  level = 20
  scripts.OnEvent()
  assert(macro == '/dismount\n/use item:277483', 'at level 20 the Cat scroll is not usable yet')
end

-- Imbue Scroll with Spell crit chosen: Precision opens at level 46, never before.
do
  local crit
  for i, line in ipairs(load('scroll-tiers', env).imbues) do if line.name:find('Spell crit', 1, true) then crit = i end end
  assert(crit and not shows('Mage - Imbue Scrolls', function(c) level = 45; assert(set(c, 'imbue', crit)) end), 'level 45 cannot use Precision')
  local st = shows('Mage - Imbue Scrolls', function(c) level = 46; assert(set(c, 'imbue', crit)) end)
  assert(st and st.stacks == 0 and st.itemId == 277502, 'level 46: remind for Scroll of Imbue Precision')
end

-- The Imbue choice says which scrolls each choice uses and the level that opens them.
do
  local ST, labels, values = load('scroll-tiers', env), {}, listed('imbue')
  for i, line in ipairs(ST.imbues) do
    local scrolls = {}
    for n, tier in ipairs(ST.imbueLine(i).tiers) do scrolls[n] = tier.name:gsub('^Scroll of Imbue ', '') .. ' ' .. tier.level end
    labels[i] = line.name .. ': ' .. table.concat(scrolls, ', ')
  end
  assert(#values == #labels)
  for i, v in ipairs(labels) do assert(values[i] == v, 'imbue value ' .. i) end
  assert(labels[6] == 'Spell crit (staff): Precision 46' and #values[1] <= 62)
end

-- An item the game has not loaded gets requested, and meanwhile the aura keeps its own icon.
do
  local asked = {}
  local e2 = setmetatable({C_Item = {GetItemCount = function() return 0 end, GetItemIconByID = function() return 134400 end,
    RequestLoadItemDataByID = function(id) asked[#asked + 1] = id end}}, {__index = _G})
  local T2 = load('potion-tiers', e2)
  local _, _, icon = T2.count('mana', 50, 6)
  assert(icon == 134856 and asked[#asked] == 13444, 'Major Mana Potion is requested, and its own icon stands in: ' .. tostring(icon))
  local _, _, superior = T2.count('mana', 41, 6)
  assert(superior == 134854, 'level 41 shows the Superior Mana Potion icon, not the fixed Greater one: ' .. tostring(superior))
  local S2 = load('stock', e2)
  local _, _, icon2 = S2.items({17056})
  assert(icon2 == nil and asked[#asked] == 17056)
end

-- Mana Gems: the best gem you have learned, only while you do not carry one.
do
  local def = built('Mage - Mana Gems')
  local g = worldGame({}); g.aura_env.id = def.id
  local macro
  g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then macro = v end end}
  local run = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()
  local states = {}
  counts, known, level = {}, {}, 60
  run(states)
  assert(states[''] == nil and macro == nil, 'no gem spell learned: nothing')
  known[759], known[3552] = true, true
  assert(run(states) == true and states[''].itemId == 5513 and macro == '/cast Conjure Mana Jade', 'Jade is the best learned: ' .. tostring(macro))
  counts[5513] = 1
  assert(run(states) == true and states[''].show == false and macro == nil, 'carrying it: no reminder')
  known[10053] = true                                   -- learn Citrine; the Jade in the bag no longer matters
  counts[5513] = 0
  assert(run(states) == true and states[''].itemId == 8007 and macro == '/cast Conjure Mana Citrine')
  -- "Tier to stock": one lower asks for the Jade; the Citrine you carry, better, still does
  g.aura_env.config = {tier = 2}
  level = 48
  assert(run(states) == true and states[''].itemId == 5513 and macro == '/cast Conjure Mana Jade', 'one lower: Jade: ' .. tostring(macro))
  assert(type(states[''].tierLine) == 'table' and #states[''].tierLine == 3 and states[''].tierValue == 48, 'its line in the state, for the right-click menu')
  g.aura_env.config = {tier = 5}
  assert(run(states) == true and macro == '/cast Conjure Mana Agate', 'lowest: Agate')
  counts[8007] = 1
  assert(run(states) == true and states[''].show == false and macro == nil, 'a better gem carried will do')
  level = 60
end

-- Healthstones: the best stone you have learned to create, only while you carry none of it or better.
do
  local def = built('Warlock - Healthstones')
  assert(def.load.use_spellknown and def.load.spellknown == 6201 and def.load.class.single == 'WARLOCK', 'loads with Minor')
  local g = worldGame({}); g.aura_env.id = def.id
  local macro
  g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then macro = v end end}
  local run = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()
  local states = {}
  counts, known = {}, {}
  run(states)
  assert(states[''] == nil and macro == nil, 'no Create Healthstone learned: nothing')
  known[6201], known[6202] = true, true
  assert(run(states) == true and states[''].itemId == 5511 and macro == '/cast Create Healthstone (Lesser)()', 'Lesser: ' .. tostring(macro))
  counts[19007] = 1                                     -- a Lesser Healthstone of the talent
  assert(run(states) == true and states[''].show == false and macro == nil, 'carrying it: no reminder')
  counts[19007], counts[5512] = 0, 1                    -- only a Minor one: a worse stone does not count
  assert(run(states) == true and states[''].itemId == 5511)
  known[5699] = true
  assert(run(states) == true and macro == '/cast Create Healthstone', 'the plain rank has no parentheses: ' .. tostring(macro))
  counts[9421] = 1                                      -- another warlock's Major
  assert(run(states) == true and states[''].show == false, 'a better stone carried will do')
end

-- Imbue:the scroll of the imbue you prefer (chosen on the Imbue Scroll reminder) unless the main hand already
-- has it; another scroll that suits the weapon in your hands stands in when you do not carry it.
do
  local def = built('Mage - Imbue')
  assert(defaults('Mage - Imbue').imbue == 2, 'the buff reads the preferred imbue (Frost damage by default)')
  local g = worldGame({}); g.aura_env.id = def.id
  local attr, enchant, weapon = {}, {false}, 10          -- 10: a staff; 15: a dagger; 7: a sword
  g.aura_env.button = {SetAttribute = function(_, k, v) attr[k] = v end}
  g.GetWeaponEnchantInfo = function() return enchant[1], 100, 0, enchant[2] end
  g.GetInventoryItemID = function() return weapon and 4242 or nil end
  g.C_Item.GetItemInfoInstant = function() return 4242, 'Weapon', 'Weapon', 'INVTYPE', 1, 2, weapon end
  local chosen = 2                                          -- Frost damage (staff)
  local run = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()
  local function go(setup)
    counts, level, clock = {}, 60, clock + 10
    enchant, weapon = {false}, 10
    g.aura_env.config = {imbue = {imbue = chosen}}   -- the values sit in the option group
    setup()
    local states = {}
    run(states)
    return states[''] and states[''].show and states[''].itemId or nil, states['']
  end
  assert(not go(function() end), 'no scroll carried')
  assert(go(function() counts[277485], counts[277501] = 2, 1 end) == 277501, 'Greater Frost is the best usable at 60')
  assert(attr.item == 'Scroll of Imbue Greater Frost' and attr['target-slot'] == 16)
  assert(go(function() counts[277485] = 2; level = 20 end) == 277485, 'at 20 only the first Frost scroll is usable')
  assert(not go(function() counts[277485] = 1; enchant = {true, 8709} end), 'already frost imbued')
  assert(go(function() counts[277485] = 1; enchant = {true, 8700} end) == 277485, 'another imbue (Lesser Flame) is replaced by the preferred one')
  assert(not go(function() counts[277485] = 1; enchant = {true, nil} end), 'an enchant with no id: assume it is the one')
  assert(not go(function() counts[277485] = 1; weapon = nil end), 'no weapon in hand')
  -- You prefer Fire (staff) but carry only Frost: it stands in on a bare weapon, never over another imbue.
  chosen = 1
  assert(go(function() counts[277485] = 1 end) == 277485 and attr.item == 'Scroll of Imbue Frost', 'a stand-in for the preferred imbue')
  assert(not go(function() counts[277485] = 1; enchant = {true, 8700} end), 'a stand-in does not replace another imbue')
  assert(go(function() counts[277497] = 1; counts[277485] = 1 end) == 277497, 'the preferred one first when carried')
  -- A dagger in your hands: the staff scroll does not suit it, a dagger scroll does.
  chosen = 2
  assert(not go(function() counts[277485] = 1; weapon = 15 end), 'a staff imbue does not go on a dagger')
  assert(go(function() counts[277485] = 1; counts[275067] = 1; weapon = 15 end) == 275067 and attr.item == 'Scroll of Imbue Chillknife', 'a dagger scroll for the dagger')
  assert(not go(function() counts[275067] = 1; counts[277485] = 1; weapon = 15; enchant = {true, 8709} end), 'but not over an imbue it already has')
  -- Preferring a dagger imbue while holding a staff offers nothing that does not suit it.
  chosen = 11
  assert(not go(function() counts[277498] = 1 end), 'a dagger scroll does not go on a staff')
  assert(go(function() counts[277498] = 1; counts[277485] = 1 end) == 277485, 'the staff scroll suits the staff')
  assert(def.iconSource == -1)
end

-- Shift over a reminder's tooltip: the price lines times what it takes to top off.
do
  local shift, hooks, onEvent, queued = true, 0, nil, {}
  local owner = {state = {itemId = 17056, need = 7}}
  local fonts, added, shown = {}, {}, 0
  local function font(text) local f = {text = text}; function f:GetText() return self.text end; function f:SetText(t) self.text = t end; function f:SetTextColor(r, g, b) self.color = r .. g .. b end; return f end
  local g
  local tooltip
  tooltip = {HookScript = function(_, name, fn) hooks = hooks + 1; tooltip.hooked = fn end,
    GetName = function() return 'GameTooltip' end, NumLines = function() return #fonts end,
    GetOwner = function() return owner end,
    AddLine = function(_, text) added[#added + 1] = text end,
    AddDoubleLine = function(_, a, b) added[#added + 1] = a .. '=' .. b end,
    Show = function() shown = shown + 1 end,
    IsShown = function() return true end, GetItem = function() return 'Light Feather', 'link' end,
    SetHyperlink = function(_, link) added[#added + 1] = 'redraw ' .. link end}
  local frame = {RegisterEvent = function() end, SetScript = function(_, _, fn) onEvent = fn end}
  g = setmetatable({GameTooltip = tooltip, IsShiftKeyDown = function() return shift end,
    CreateFrame = function() return frame end,
    C_Timer = {After = function(_, fn) queued[#queued + 1] = fn end},
    GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 7 end}, {__index = _G})
  g._G = g
  local function priceLines()
    g.GameTooltipTextLeft1, g.GameTooltipTextRight1 = font('Light Feather'), font('')
    g.GameTooltipTextLeft2, g.GameTooltipTextRight2 = font('Vendor x1'), font('7c')
    g.GameTooltipTextLeft3, g.GameTooltipTextRight3 = font('Auction x1'), font('24c')
    fonts = {1, 2, 3}
  end
  local function fire() tooltip.hooked(tooltip); for _, fn in ipairs(queued) do fn() end; queued = {} end
  local R = load('restock-tip', g)
  R.install(); R.install()
  assert(hooks == 1, 'the tooltip is hooked once')
  -- A price addon's lines become totals for what is needed, like "x11" for a stack in the bags.
  priceLines()
  g.Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function() return 24 end}}}
  fire()
  assert(g.GameTooltipTextLeft2.text == 'Vendor |cffa0b4ffx7|r' and g.GameTooltipTextRight2.text == '49|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t', g.GameTooltipTextRight2.text)
  assert(g.GameTooltipTextRight2.color == '111', 'amounts are white')
  assert(g.GameTooltipTextLeft3.text == 'Auction |cffa0b4ffx7|r' and g.GameTooltipTextRight3.text:find('1|TInterface\\MoneyFrame\\UI%-SilverIcon:0:0:2:0|t 68|T'), g.GameTooltipTextRight3.text)
  assert(#added == 0 and shown > 0, 'nothing is added when the addon already has the lines')
  -- No price lines: ours are added.
  fonts = {}
  fire()
  assert(added[1]:find('^Vendor |cffa0b4ffx7|r='), table.concat(added, '|'))
  added = {}
  -- an item that sells for nothing has no vendor line
  g.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 0 end
  fire()
  assert(added[1] and not table.concat(added, '|'):find('Vendor'), 'no sell price: ' .. table.concat(added, '|'))
  g.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 7 end
  -- topped off before the totals are written (they wait a moment): none are
  added = {}
  tooltip.hooked(tooltip); owner.state.need = 0
  for _, fn in ipairs(queued) do fn() end; queued = {}
  assert(#added == 0, 'nothing short any more: ' .. table.concat(added, '|'))
  owner.state.need = 7
  -- A line with no price ("unknown") keeps its text and gets the right multiplier, with no extra block.
  priceLines(); g.Auctionator = nil
  g.GameTooltipTextRight3.text = 'unknown'
  fire()
  assert(g.GameTooltipTextLeft3.text == 'Auction |cffa0b4ffx7|r' and g.GameTooltipTextRight3.text == 'unknown' and #added == 0)
  g.Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function() return 24 end}}}
  priceLines(); shift = false
  fire()
  assert(g.GameTooltipTextLeft2.text == 'Vendor x1' and #added == 0, 'only while Shift is held')
  shift, owner.state.need = true, 0
  fire()
  assert(g.GameTooltipTextLeft2.text == 'Vendor x1', 'nothing to top off')
  owner = {trapRegion = {state = {itemId = 17056, need = 2}}}   -- a click button over the icon
  fire()
  assert(g.GameTooltipTextLeft2.text == 'Vendor |cffa0b4ffx2|r', 'the button reaches its region\'s state')
  added = {}
  onEvent()
  assert(added[1] == 'redraw link', 'pressing or releasing Shift redraws the tooltip')
  -- The tier list: one line per tier, with the auction price of one beside it; with Shift, the price of
  -- as many as you are short (a full town stock when you are short of none).
  do
    local prices = {[101] = 250, [102] = 12000}
    g.Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(_, id) return prices[id] end}}}
    local note = 'Tiers (> wanted, + also counts):\n   Small (level 1)\t101\n> Big (level 20)\t102\n|cff808080   Huge (level 40)|r\t103'
    owner = {state = {itemId = 102, need = 3, want = 8, note = note}}
    fonts, added, shift = {}, {}, false
    tooltip.hooked(tooltip)
    assert(added[1] == 'Tiers (> wanted, + also counts):' and added[2] == '   Small (level 1)=2|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t 50|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t', table.concat(added, ' / '))
    assert(added[3]:find('^> Big %(level 20%)=1|TInterface\\MoneyFrame\\UI%-GoldIcon') and added[4] == '|cff808080   Huge (level 40)|r', 'a price beside each tier that has one; no tab or id shown: ' .. added[3] .. ' / ' .. added[4])
    added, shift = {}, true
    tooltip.hooked(tooltip)
    assert(added[2]:find('^   Small %(level 1%)=7|T') and added[2]:find('x3|r$'), 'with Shift: for the three you are short: ' .. added[2])
    owner.state.need = 0; added = {}
    tooltip.hooked(tooltip)
    assert(added[2]:find('^   Small %(level 1%)=20|T') and added[2]:find('x8|r$'), 'short of none: for a full town stock: ' .. added[2])
    owner.state.want = 0; added = {}
    tooltip.hooked(tooltip)
    assert(added[2]:find('^   Small %(level 1%)=2|T') and not added[2]:find('x0'), 'no stock to keep: the price of one: ' .. added[2])
    owner.state.want = 8
    owner.state.need, owner.state.per = 8, 5; added = {}
    tooltip.hooked(tooltip)
    assert(added[2]:find('x2|r$'), 'counted in charges, five to an item: 8 charges short is 2 items to buy: ' .. added[2])
    owner.state.per = nil
    -- Auctioneer is asked by item link
    g.Auctionator = nil
    g.AucAdvanced = {API = {GetMarketValue = function(link) return link == 'link:101' and 99 or nil end}}
    g.GetItemInfo = function(id) return 'name', 'link:' .. id end
    added, shift = {}, false
    tooltip.hooked(tooltip)
    assert(added[2]:find('^   Small %(level 1%)=99|T') and added[3] == '> Big (level 20)', table.concat(added, ' / '))
    -- Shift-click on a reminder's icon links its item in chat (a new chat box with the link selected, or
    -- the one already open). The icon gets the click the first time its tooltip shows. No tooltip line
    -- says so, and the auction house is not involved (the shopping list is for that).
    do
      local scripts, chat, highlighted = {}, nil, false
      local open, inserted, searched = false, nil, nil
      g.GetItemInfo = function(id) return 'Item ' .. id, 'link:' .. id end
      owner = {state = {itemId = 102, need = 3, note = 'Tiers:\n> Big (level 20)\t102'}, SetScript = function(_, name, fn) scripts[name] = fn end}
      g.IsControlKeyDown = function() return false end
      g.ChatFrame_OpenChat = function(text) chat = text; open = true end
      g.ChatEdit_GetActiveWindow = function() return open and {HighlightText = function() highlighted = true end} or nil end
      g.ChatEdit_InsertLink = function(text) inserted = text end
      added, shift = {}, false
      tooltip.hooked(tooltip)
      assert(type(scripts.OnMouseUp) == 'function' and not table.concat(added, ' / '):find('Shift%-click'), table.concat(added, ' / '))
      scripts.OnMouseUp(owner); assert(chat == nil, 'a plain click does nothing')
      local right = 0
      owner.trapRightClick = function() right = right + 1 end
      scripts.OnMouseUp(owner, 'LeftButton'); assert(right == 0, 'a left click is not the tier menu\'s')
      scripts.OnMouseUp(owner, 'RightButton')
      assert(right == 1 and chat == nil, 'a right-click goes to the icon\'s own (the tier menu), a left one does not')
      owner.trapRightClick = nil
      shift = true; scripts.OnMouseUp(owner)
      assert(chat == 'link:102' and highlighted and inserted == nil, 'the item link, selected, in a new chat box')
      scripts.OnMouseUp(owner)
      assert(inserted == 'link:102', 'a chat box that is already open gets the link added')
      g.AuctionFrame = {IsShown = function() return true end}
      g.BrowseName = {SetText = function(_, text) searched = text end}
      g.AuctionFrameBrowse_Search = function() end
      inserted = nil; scripts.OnMouseUp(owner)
      assert(searched == nil and inserted == 'link:102', 'the same at the auction house: no search')
      assert(R.searchAll({{id = 102}}) == true and searched == 'Item 102', 'the search itself is for the shopping list')
      do
        local was, terms = g.Auctionator, nil
        g.Auctionator = {API = {v1 = {MultiSearchAdvanced = function(_, t) terms = t end}}}
        assert(R.searchAll({{id = 102, quantity = 0}}) == true and terms[1].quantity == nil and terms[1].isExact, 'no amount: none asked for')
        g.Auctionator = was
      end
      assert(R.money(10507):find('^1|T[^ ]+ 05|T[^ ]+ 07|T'), 'with gold, silver and copper take two digits: ' .. R.money(10507))
      assert(R.money(507):find('^5|T[^ ]+ 07|T') and R.money(7):find('^7|T'), 'without gold, silver takes one digit; copper two after silver, one alone: ' .. R.money(507))
      assert(R.money(10005):find('^1|T[^ ]+ 00|T[^ ]+ 05|T'), 'gold and no silver: the silver is written all the same: ' .. R.money(10005))
      g.IsControlKeyDown = function() return true end; inserted = nil
      scripts.OnMouseUp(owner); assert(inserted == nil, 'Ctrl+Shift+click is the Hiding aura\'s')
      -- an icon under a click button is not given the click
      owner = {trapRegion = {state = {itemId = 102}}, SetScript = function() error('must not be set') end}
      tooltip.hooked(tooltip)
      g.AuctionFrame, g.BrowseName, g.AuctionFrameBrowse_Search, g.ChatFrame_OpenChat, g.IsControlKeyDown, g.ChatEdit_InsertLink, g.ChatEdit_GetActiveWindow = nil, nil, nil, nil, nil, nil, nil
      g.GetItemInfo = function(id) return 'name', 'link:' .. id end
    end
    -- an item with several uses: one more line with what a single use costs
    g.AucAdvanced = nil
    g.Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function() return 1008 end}}}
    owner = {state = {itemId = 20750, charges = 5}}
    added, shift = {}, false
    tooltip.hooked(tooltip)
    assert(#added == 1 and added[1]:find('^Auction, per charge |cffa0b4ff%(5%)|r=2|T[^ ]+ 02|T'), 'a fifth of the price, to the nearest copper: ' .. table.concat(added, ' / '))
    owner.state.charges = 1; added = {}
    tooltip.hooked(tooltip); assert(#added == 0, 'a single-use item gets no such line')
    g.Auctionator = nil
    g.AucAdvanced, queued, shift = nil, {}, true
    g.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 7 end
  end
  -- stock.update puts what the tooltip needs in the state.
  local S3 = load('stock', setmetatable({C_Item = {}}, {__index = _G}))
  local all = {}
  S3.update(all, {critical = 4, town = 11, max = 20, grace = 6}, 3, false, 'Light Feather', 1, {itemId = 17056})
  assert(all[''].need == 17 and all[''].want == 20 and all[''].itemId == 17056)
  S3.update(all, {critical = 4, town = 11, max = 30, grace = 6}, 3, false, 'Light Feather', 1, {itemId = 17056})
  assert(all[''].need == 27, 'changing the maximum changes what it takes to top off')
end

-- Mining Pick: one pick, wherever you are (none is a reminder, more than one shows red), that only
-- miners see; its only setting is whether it is on.
do
  local def, d = built('Mining - Mining Picks')
  assert(#def.triggers == 2 and def.triggers[1].trigger.custom_type == 'stateupdate' and d.iconSource == -1)
  local function run(setup, config)
    local g = worldGame(config or data.copy(d.config))
    g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
    local trig = trigger(def, g)
    counts, known, level, clock = {}, {}, 60, clock + 10
    setup()
    local states = {}
    trig(states)
    return states[''] and states[''].show and states[''] or nil, g
  end
  skillList = {{'Engineering', false, 100}}
  assert(not run(function() end), 'not a miner: never shows')
  skillList = {{'Mining', false, 1}}
  local st = run(function() end)
  assert(st and st.stacks == 0, 'a miner with no pick is reminded')
  assert(not run(function() counts[2901] = 1 end), 'one pick is enough')
  local two = run(function() counts[2901] = 2 end)
  assert(two and two.over, 'two are too many, out of town too: red')
  assert(not run(function() end, {enabled = false}), 'turned off: nothing')
  local c = defaults(d.id)
  assert(c.enabled == false and c.rate == nil and c.urgent == nil and c.supply == nil, 'no numbers to set; off for one who is no miner')
end

-- Plain food and water, for everyone: any food or drink of your level counts, the vendor's one is
-- named when you carry none, and a mage who can conjure has the conjured reminders instead.
do
  local st = shows('General - Food', function() level = 1 end)
  assert(st and st.stacks == 0 and st.itemId == 4540 and st.note:find('level 1', 1, true), 'level 1 with no food: Tough Hunk of Bread is named')
  st = shows('General - Food', function() level = 1; counts[117], counts[4536] = 3, 2 end)
  assert(st and st.stacks == 5 and st.itemId == 4540, 'anything of the level counts, but the bread a vendor sells is what is shown')
  assert(not shows('General - Food', function() level = 1; counts[4540] = 20 end), 'two hours of bread is enough out of town')
  st = shows('General - Food', function() level = 20; counts[4540] = 40 end)
  assert(st and st.stacks == 0 and st.itemId == 4542, 'level 20: level 1 bread no longer counts, Moist Cornbread is wanted')
  st = shows('General - Food', function() level = 60; counts[22895] = 4 end)
  assert(st and st.stacks == 4 and st.note:find('level 45', 1, true) and not st.note:find('level 55', 1, true), 'a food above the last vendor bread counts in the top tier')
  assert(not shows('General - Food', function() level = 10; known[587] = true end), 'a mage who can conjure food has Conjured Food instead')
  st = shows('General - Water', function() level = 1 end)
  assert(st and st.stacks == 0 and st.itemId == 159, 'level 1 with no water: Refreshing Spring Water is named')
  st = shows('General - Water', function() level = 60; counts[8766], counts[18300] = 3, 2 end)
  assert(st and st.stacks == 5 and st.itemId == 8766, 'Hyjal Nectar counts with Morning Glory Dew')
  assert(not shows('General - Water', function() level = 10; known[5504] = true end), 'a mage who can conjure water has Conjured Water instead')
  local _, wd = built('General - Water')
  local _, fd = built('General - Food')
  assert(wd.load.use_class == false and wd.load.class.multi.MAGE and not wd.load.class.multi.WARRIOR, 'water only for classes with mana')
  assert(not fd.load.use_class and fd.load.use_class ~= false, 'food for every class')
end

-- Icons are wider than tall: crop them to fit instead of squashing them.
for _, e in ipairs(auras.entries) do
  if not e.ref and e.data.regionType == 'icon' and e.data.width ~= e.data.height then
    assert(e.data.keepAspectRatio == true, e.data.id .. ': a rectangular icon must crop, not stretch')
  end
end

-- Evocation's line: where about 85% of what it gives would be used, in Power trigger steps.
do
  local M = load('mage-spells', env)
  assert(M.evocationLine(2000, 10) == 45, '1,200 mana is 60% of 2,000: light at 45')
  assert(M.evocationLine(2000, 10, 0.95) == 40, 'a larger share lights it later')
  assert(M.evocationLine(1000, 10) == 20, 'it gives more than the bar holds: the lowest line')
  assert(M.evocationLine(6000, 10) == 65, 'it gives little of a big bar: the highest line')
  assert(M.evocationLine(nil, 10) == 40 and M.evocationLine(2000, nil) == 40 and M.evocationLine(0, 10) == 40, 'unreadable: the old line')
end

-- Armor: the armor you chose, its best learned rank, only while its buff is missing.
do
  local def, d = built('Mage - Armor')
  local M = load('mage-spells', env)
  local values = listed('armor')
  for i, v in ipairs(values) do assert(v:sub(1, #M.armor(i).name + 2) == M.armor(i).name .. ': ', v) end
  assert(#values == #M.armors and defaults(d.id).armor == 1)
  local g = worldGame({armor = 1}); g.aura_env.id = def.id
  local macro
  g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then macro = v end end}
  local buffs = {}
  g.AuraUtil = {FindAuraByName = function(name) return buffs[name] and {} or nil end}   -- aura code has no UnitAura in the client
  g.C_Spell = {GetSpellTexture = function(id) return 'tex' .. id end}
  local run = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()
  local function go(cfg, setup)
    g.aura_env.config = {mage = {armor = cfg}}
    known, buffs, macro = {}, {}, nil
    setup()
    local states = {}
    run(states)
    return states[''] and states[''].show and states[''] or nil
  end
  assert(not go(1, function() end), 'no armor learned: nothing')
  local st = go(1, function() known[168], known[7300], known[7302] = true, true, true end)
  assert(st.spellId == 7302 and macro == '/cast Ice Armor' and st.icon == 'tex7302', 'Ice Armor replaces Frost Armor')
  assert(go(1, function() known[168], known[7300] = true, true end).spellId == 7300 and macro == '/cast Frost Armor', 'Frost Armor rank 2')
  assert(not go(1, function() known[7302] = true; buffs['Ice Armor'] = true end), 'the buff is up')
  assert(go(1, function() known[7302] = true; buffs['Mage Armor'] = true end), 'another armor is up: still not the chosen one')
  assert(not go(2, function() known[7302] = true end), 'Mage Armor chosen but not learned')
  assert(go(2, function() known[6117], known[22782] = true, true end).spellId == 22782 and macro == '/cast Mage Armor')
  assert(go(3, function() known[428741] = true end).spellId == 428741 and macro == '/cast Molten Armor')
end

-- The other classes' buffs on yourself (class-buffs): a chosen aspect, blessing, aura or weapon imbue,
-- the best of Demon Skin and Demon Armor, and the single ones; each only while its buff is wanted.
do
  local CB = load('class-buffs', env)
  local entries = load('setting-list')
  for id, list in pairs(CB.buffs) do
    local def, d = built(id)
    assert(def.triggers[1].trigger.custom:find('require("class-buffs").wanted(aura_env.id', 1, true), id .. ': the class-buff trigger first')
    assert(d.actions.init.custom:find('attachTo', 1, true), id .. ': a click button')
    local setting
    for _, s in ipairs(entries) do if s.auras and s.auras[1] == id then setting = s end end
    assert((setting ~= nil) == (list.choose == true), id .. ': a setting exactly when there is a choice')
    if setting then
      assert(setting.leaf == 'choice' and #setting.values == #list, id .. ': one value per spell')
      for i, v in ipairs(setting.values) do assert(v:sub(1, #list[i][1] + 2) == list[i][1] .. ': ', v) end
    else
      assert(d.load.use_spellknown == true and d.load.spellknown == list[1][2], id .. ': loads once its first spell is known')
    end
  end
  local function default(key, who)
    for _, s in ipairs(entries) do if s.key == key then return (s.default(who)) end end
  end
  assert(default('aspect.kind', {level = 9}):find('^Aspect of the Monkey') and default('aspect.kind', {level = 10}):find('^Aspect of the Hawk'))
  assert(default('weaponImbue.kind', {level = 29}):find('^Rockbiter') and default('weaponImbue.kind', {level = 30}):find('^Windfury'))

  local buffs, enchanted, macro = {}, false, nil
  local function go(id, cfg, setup)
    local def = built(id)
    local g = worldGame({choice = cfg}); g.aura_env.id = id
    g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then macro = v end end}
    g.AuraUtil = {FindAuraByName = function(name) return buffs[name] and {} or nil end}
    g.C_Spell = {GetSpellTexture = function(sid) return 'tex' .. sid end}
    g.GetWeaponEnchantInfo = function() return enchanted end
    known, buffs, enchanted, macro = {}, {}, false, 'unset'
    setup(g)
    local states = {}
    setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()(states)
    return states[''] and states[''].show and states[''] or nil
  end
  assert(not go('Hunter - Aspect', 1, function() known[13163] = true end) and macro == nil, 'Hawk chosen, not learned: nothing to cast')
  local st = go('Hunter - Aspect', 1, function() known[13163], known[13165] = true, true end)
  assert(st.spellId == 13165 and st.icon == 'tex13165' and macro == '/cast Aspect of the Hawk', 'no aspect on: the chosen one')
  assert(not go('Hunter - Aspect', 1, function() known[13165] = true; buffs['Aspect of the Cheetah'] = true end), 'another aspect on: leave it')
  assert(go('Paladin - Blessing', 2, function() known[19742] = true; buffs['Blessing of Might'] = true end).spellId == 19742
    and macro == '/cast [@player] Blessing of Wisdom', 'another blessing is not the chosen one; cast on yourself')
  assert(not go('Paladin - Blessing', 2, function() known[19742] = true; buffs['Greater Blessing of Wisdom'] = true end), 'a Greater Blessing counts')
  assert(not go('Paladin - Aura', 1, function() known[465] = true; buffs['Retribution Aura'] = true end), 'any aura on will do')
  assert(go('Paladin - Aura', 1, function() known[465] = true end).spellId == 465 and macro == '/cast Devotion Aura')
  assert(go('Shaman - Weapon Imbue', 4, function() known[8232] = true end).spellId == 8232 and macro == '/cast Windfury Weapon', 'no imbue on')
  assert(not go('Shaman - Weapon Imbue', 4, function() known[8232] = true; enchanted = true end) and macro == nil, 'the main hand has one')
  assert(go('Warlock - Demon Armor', nil, function() known[687] = true end).spellId == 687 and macro == '/cast Demon Skin', 'before Demon Armor')
  assert(go('Warlock - Demon Armor', nil, function() known[687], known[706] = true, true; buffs['Demon Skin'] = true end).spellId == 706,
    'Demon Armor replaces Demon Skin')
  assert(not go('Warlock - Demon Armor', nil, function() known[687], known[706] = true, true; buffs['Demon Armor'] = true end))
  assert(go('Priest - Shadowform', nil, function() known[15473] = true end).spellId == 15473 and macro == '/cast Shadowform')
  assert(not go('Priest - Shadowguard', nil, function() known[18137] = true; buffs.Shadowguard = true end))
  -- Righteous Fury only for a paladin who tanks, by a setting that is off by default.
  local function tanks(g) g.TrapAurasLibrary.require('settings').set('righteousFury.offer', true, 'character') end
  assert(not go('Paladin - Righteous Fury', nil, function() known[25780] = true end) and macro == nil, 'off by default: nothing to cast')
  assert(go('Paladin - Righteous Fury', nil, function(g) tanks(g); known[25780] = true end).spellId == 25780 and macro == '/cast Righteous Fury', 'on: offered')
  assert(not go('Paladin - Righteous Fury', nil, function(g) tanks(g); known[25780] = true; buffs['Righteous Fury'] = true end), 'on and up')
end

-- A debug build of Camp Item says why it is hidden (make logs), once per change.
do
  local printed = {}
  local entry
  for _, e in ipairs(auras.entries) do if not e.ref and e.data.id == 'General - Camp Item' then entry = e end end
  local def = bundle.build(entry, modules, true)
  local g = worldGame({camp = 1}, true); g.aura_env.id = 'General - Camp Item'
  g.print = function(...) printed[#printed + 1] = table.concat({...}, ' ') end
  g.date = function() return '2026-12-02 00:00:00' end
  g.UnitAura = function() return nil end
  g.C_Container = {GetItemCooldown = function() return 0, 0, 1 end}
  g.TrapAurasLog = {}
  g.aura_env.campButton = {SetAttribute = function() end}
  local run = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)()
  counts = {}
  local states = {}
  run(states); run(states)
  assert(#printed == 1 and printed[1]:find('hidden: no campfire nearby and no campfire kit', 1, true), table.concat(printed, '|'))
  counts[279981] = 1
  run(states)
  assert(printed[2]:find('offer 279981', 1, true), printed[2])
end

-- Combat and Trinket Bar icons, each a pair at one place. The icon: trigger 1 is the game's own
-- Health or Power trigger (secret amounts never reach our code), trigger 2 the game's own cooldown
-- trigger, shown when ready (the game works it out, so it holds in combat, where the numbers are
-- secret to code), trigger 3 shows while you have the item or know the spell and sets the click,
-- trigger 4 is "not chilling". Behind it, its placeholder: grey, the same cooldown trigger shown
-- always, whose swipe it draws, and "not chilling"; it shows whenever the icon has a place.
do
  local equipped = {}
  local function run(id, setup)
    local def = built(id)
    local g = worldGame({}); g.aura_env.id = def.id
    local macro
    g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then macro = v end end}
    g.C_Item.IsEquippedItem = function(i) return equipped[i] == true end
    local trigger = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)()
    counts, known, level, clock = {}, {}, 60, 100
    cooldown, equipped = {0, 0}, {}
    setup(g)
    local states = {}
    trigger(states)
    return states[''] and states[''].show and states[''], macro
  end
  local items = {['General - Use Health Potion'] = 3928, ['General - Use Mana Potion'] = 3928,
    ['General - Use Free Action Potion'] = 3928, ['General - Use Limited Invulnerability Potion'] = 3928,
    ['General - Use Swiftness Potion'] = 3928,
    ['Rogue - Use Thistle Tea'] = 7676,
    ['Warrior - Use Rage Potion'] = 3928,
    ['General - Use Bandage'] = true, ['Mage - Use Mana Gem'] = 5514, ['Mage - Use Evocation Scroll'] = 213564,
    ['General - Use Healthstone'] = 5512}
  -- No condition reads a cooldown (onCooldown compares the timer, a secret value in combat:
  -- "Condition Custom Test" errors on every icon, seen in the client), nor anything but the line.
  local function reads(check, variable)
    if check.variable == variable then return true end
    for _, sub in ipairs(check.checks or {}) do if reads(sub, variable) then return true end end
    return false
  end
  local function layout(id, low, native)
    local def = built(id)
    local t = def.triggers
    local trinket = id:find('Trinket', 1, true) ~= nil
    assert(#t >= 4 and t[1].trigger.type == 'unit' and t[1].trigger.event == low, id .. ': the game\'s ' .. low .. ' trigger first')
    -- the bandage's cooldown is a debuff, Recently Bandaged: an aura trigger, shown while missing
    local debuff = t[2].trigger.type == 'aura2'
    assert((debuff and t[2].trigger.matchesShowOn == 'showOnMissing' and t[2].trigger.auranames[1] == 'Recently Bandaged'
        or not debuff and t[2].trigger.event == native and t[2].trigger.genericShowOn == 'showOnReady')
      and t.disjunctive == 'all' and t.activeTriggerMode == 3,
      id .. ': the game\'s cooldown trigger hides the icon while it cools down; ours is the active one (picture, tooltip)')
    -- Cannibalize's DoT list: hidden while one is on you
    for i = 3, #t - 1 do
      assert(t[i].trigger.type ~= 'aura2' or t[i].trigger.matchesShowOn == 'showOnMissing', id .. ': trigger ' .. i .. ' hides it')
    end
    assert(t[3].trigger.type == 'custom' and not t[3].trigger.events:find('COOLDOWN', 1, true)
      and not t[3].trigger.events:find('FA_REGEN_CHECK', 1, true), id .. ': the custom trigger never reads a cooldown')
    assert((t[3].trigger.customVariables ~= nil) == trinket, id .. ': only a trinket declares a variable (always)')
    assert(t[#t].trigger.events == 'TRAP_CHILL TRAP_LIBRARY', id .. ': not chilling last')
    assert(def.alpha == 0.5 and def.desaturate == false and def.frameStrata == 1, id .. ': in colour, half lit, in the group\'s strata')
    -- Two looks: half lit, and fully lit on the line, a check of its own (seen in the client: inside
    -- an AND the secret percent never lit). A trinket also: an always lit trinket, whenever shown.
    assert(#def.conditions == (trinket and 2 or 1), id)
    for i, c in ipairs(def.conditions) do
      assert(not reads(c.check, 'onCooldown') and not reads(c.check, 'available') and #c.changes == 1
        and c.changes[1].property == 'alpha' and c.changes[1].value == 1, id .. ': condition ' .. i .. ' only lights it')
    end
    local l = def.conditions[1].check
    -- The Swiftness Potion is for running: fully lit while you move (its trigger 4), not when low.
    if id == 'General - Use Swiftness Potion' then
      assert(not l.checks and l.trigger == 4 and l.variable == 'moving' and l.value == 1, id .. ': moving: fully lit')
      assert(t[4].trigger.customVariables and t[4].trigger.events:find('PLAYER_STARTED_MOVING PLAYER_STOPPED_MOVING', 1, true), id .. ': the moving trigger')
    else
      assert(not l.checks and l.trigger == 1 and l.variable == (low == 'Health' and 'percenthealth' or 'percentpower') and l.op == '<=', id .. ': low: fully lit')
    end
    assert(not trinket or (def.conditions[2].check.trigger == 3 and def.conditions[2].check.variable == 'always'
      and def.conditions[2].check.value == 1 and l.value == '50'), id .. ': always lit, or below half health')
    -- The placeholder: the same place, size and loading; grey, in the strata below the icon's
    -- (LOW: under it whatever the names, and over the backdrop's BACKGROUND), no conditions, no code
    -- but "not chilling", and the icon's cooldown shown always as its swipe.
    local p, pd = built(id .. ' Placeholder')
    local _, d = built(id)
    local pt = p.triggers
    for _, key in ipairs({'xOffset', 'yOffset', 'width', 'height', 'zoom', 'load', 'inverse', 'displayIcon'}) do
      assert(data.serialize(pd[key]) == data.serialize(d[key]), id .. ' Placeholder: the icon\'s ' .. key)
    end
    assert(p.alpha == 0.2 and p.desaturate == true and next(p.conditions) == nil and p.frameStrata == 3,
      id .. ' Placeholder: grey and dim, behind the icon, always')
    -- A potion's, the gem's and the bandage's placeholder also has a trigger for its picture.
    local potion = id:find('Potion', 1, true) ~= nil or id:find('Mana Gem', 1, true) ~= nil or id:find('Bandage', 1, true) ~= nil
      or id:find('Thistle Tea', 1, true) ~= nil
    assert(not p.actions.init.custom and #pt == (potion and 3 or 2) and pt.disjunctive == 'all'
      and pt[#pt].trigger.events == 'TRAP_CHILL TRAP_LIBRARY', id .. ' Placeholder: no code but not chilling')
    local cd = data.copy(t[2].trigger)
    if debuff then cd.matchesShowOn = 'showAlways' else cd.genericShowOn = 'showAlways' end
    -- The bandage's debuff is secret in combat, so its swipe is our own timer (tests/bandage.lua).
    local swipe = debuff and pt[1].trigger.custom:find('bandage-timer', 1, true) and t[4].trigger.custom:find('bandage-timer', 1, true)
      or data.serialize(pt[1].trigger) == data.serialize(cd)
    assert(swipe and p.progressSource[1] == 1 and p.progressSource[2] == 'expirationTime',
      id .. ' Placeholder: the icon\'s cooldown trigger, shown always, gives the swipe')
    return def, p
  end
  for _, action in ipairs(load('setting-list', env).combat) do
    local id = action[2]
    local spell = not items[id] and action[3]
    local def, p = layout(id, built(id).triggers[1].trigger.event,
      spell and 'Cooldown Progress (Spell)' or 'Cooldown Progress (Item)')
    local t = def.triggers[2].trigger
    if spell then
      assert(t.spellName == spell and t.use_ignoreSpellKnown and def.iconSource == 2 and p.iconSource == 1, id .. ': its spell\'s cooldown, known or not, and its picture')
      assert(def.triggers[3].trigger.custom:find('action-icon', 1, true), id .. ': the shared spell trigger')
      assert(def.triggers[3].trigger.events:find('UNIT_POWER_FREQUENT:player', 1, true), id .. ': re-checked when mana changes')
    else
      -- the cooldown trigger names one item of the kind (the mana potion's is a healing potion), so
      -- an item place's placeholder takes its picture from a trigger of its own
      local potion = id:find('Potion', 1, true) ~= nil or id == 'Mage - Use Mana Gem' or id == 'General - Use Bandage'
        or id == 'Rogue - Use Thistle Tea'
      assert((t.type == 'aura2' or t.itemName == items[id] and t.use_itemName) and def.iconSource == -1
        and p.iconSource == (potion and 2 or 0), id .. ': the shared cooldown of its kind; the picture of what you carry')
      assert(not potion or p.triggers[2].trigger.custom:find('require', 1, true), id .. ' Placeholder: its picture comes from the library')
    end
  end
  for id, slot in pairs({['General - Use Trinket 1'] = 13, ['General - Use Trinket 2'] = 14}) do
    local def, p = layout(id, 'Health', 'Cooldown Progress (Equipment Slot)')
    local t = def.triggers[2].trigger
    assert(t.itemSlot == slot and t.use_itemSlot and not t.itemName and def.iconSource == -1 and p.iconSource == 1, id .. ': by equipment slot')
  end
  -- Every placeholder stands behind an icon.
  for _, e in ipairs(auras.entries) do
    local icon = e.data.id:match('^(.*) Placeholder$')
    if icon then assert(pcall(built, icon), e.data.id .. ': no icon') end
  end
  local st, macro = run('General - Use Health Potion', function() counts[13446], counts[3928] = 4, 9; level = 43 end)
  assert(st and st.itemId == 3928 and st.stacks == 9 and macro == '/use [@player] item:3928', 'the best healing potion at your level (Major needs 45)')
  st, macro = run('General - Use Health Potion', function() level = 43 end)
  assert(not st and macro == nil, 'nothing carried: hidden (the placeholder shows), no click')
  st = run('General - Use Health Potion', function() counts[3928] = 2; cooldown = {90, 120} end)
  assert(st, 'the cooldown is not this trigger\'s business')
  st, macro = run('General - Use Bandage', function() end)
  assert(not st and macro == nil, 'no bandage carried: hidden')
  do -- the last potion used up: the button is cleared, so a click cannot try what is gone
    local def = built('General - Use Health Potion')
    local g = worldGame({}); g.aura_env.id = def.id
    local set = 'never'
    g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then set = v end end}
    local trigger = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)()
    counts, known, level, clock = {[3928] = 1}, {}, 43, 100
    local states = {}
    trigger(states)
    assert(set == '/use [@player] item:3928', tostring(set))
    counts[3928] = nil
    trigger(states)
    assert(set == nil and not states[''].show and states[''].changed, 'none left: the macro cleared, the icon hidden')
  end
  st = run('General - Use Mana Potion', function() counts[13444] = 1 end)
  assert(st and st.itemId == 13444)
  -- Free Action and Limited Invulnerability: the potion's own items (potion-tiers.fixed), whenever carried
  st, macro = run('General - Use Free Action Potion', function() counts[287976] = 2 end)
  assert(st and st.itemId == 287976 and macro == '/use [@player] item:287976', 'the Free Action Potion carried')
  st, macro = run('General - Use Free Action Potion', function() counts[13446] = 2 end)
  assert(not st and macro == nil, 'none carried: hidden, no click')
  st, macro = run('General - Use Limited Invulnerability Potion', function() counts[3387] = 1 end)
  assert(st and st.itemId == 3387 and macro == '/use [@player] item:3387', 'the Limited Invulnerability Potion carried')
  st, macro = run('General - Use Swiftness Potion', function() counts[2459] = 1 end)
  assert(st and st.itemId == 2459 and macro == '/use [@player] item:2459', 'the Swiftness Potion carried')
  st = run('General - Use Swiftness Potion', function() end)
  assert(not st, 'no Swiftness Potion: hidden')
  -- A rogue's Thistle Tea, kept with the fixed potions though its cooldown is its own
  st, macro = run('Rogue - Use Thistle Tea', function() counts[7676] = 3 end)
  assert(st and st.itemId == 7676 and macro == '/use [@player] item:7676', 'the Thistle Tea carried')
  st = run('Rogue - Use Thistle Tea', function() end)
  assert(not st, 'no Thistle Tea: hidden')
  -- A warrior's rage potions: the best of the line carried that the level allows, on the potion cooldown
  st, macro = run('Warrior - Use Rage Potion', function() counts[5631], counts[5633], counts[13442] = 1, 2, 3; level = 40 end)
  assert(st and st.itemId == 5633 and macro == '/use [@player] item:5633', 'the Great Rage Potion (Mighty needs 46)')
  st = run('Warrior - Use Rage Potion', function() counts[13442] = 3; level = 40 end)
  assert(not st, 'only a Mighty Rage Potion below 46: hidden')
  -- In water the Swiftness place drinks the Swim Speed Potion (IsSwimming, which its init watches),
  -- decided out of combat only: the button cannot change in a fight, so the icon keeps what the
  -- button does.
  do -- lit while moving: the game's PLAYER_STARTED_MOVING and PLAYER_STOPPED_MOVING, else IsPlayerMoving where there is one
    local def = built('General - Use Swiftness Potion')
    local g = worldGame({}); g.aura_env.id = def.id
    local moving = function() return true end
    g.IsPlayerMoving = function() return moving() end
    local trigger = setfenv(data.compile('return ' .. def.triggers[4].trigger.custom, 'trigger'), g)()
    local states = {}
    trigger(states, 'PLAYER_ENTERING_WORLD')
    assert(states[''].show and states[''].moving == true, 'moving at login: lit')
    trigger(states, 'PLAYER_STOPPED_MOVING')
    assert(states[''].show and states[''].moving == false, 'standing: dimmed, still shown')
    trigger(states, 'PLAYER_STARTED_MOVING')
    assert(states[''].moving == true, 'moving again: lit')
    g.IsPlayerMoving = nil
    trigger(states, 'TRAP_LIBRARY')
    assert(states[''].show and states[''].moving == false, 'no IsPlayerMoving: dimmed, nothing breaks')
    g.IsPlayerMoving, moving = function() return moving() end, function() return 'secret' end
    g.issecretvalue = function(v) return v == 'secret' end
    trigger(states, 'TRAP_LIBRARY')
    assert(states[''].moving == false, 'a secret answer: dimmed')
  end
  do -- the place sees water itself: its init asks IsSwimming twice a second and says when it changes
    local def = built('General - Use Swiftness Potion')
    local swimming, tick, sent, cancelled = nil, nil, {}, 0
    local function stub() return setmetatable({}, {__index = function() return function() end end}) end
    local g = sandbox(setmetatable({
      IsSwimming = function() return swimming end, InCombatLockdown = function() return false end,
      CreateFrame = stub, UIParent = stub(), RegisterStateDriver = function() end,
      C_Timer = {After = function() end, NewTicker = function(seconds, fn)
        assert(seconds == 0.5); tick = fn
        return {Cancel = function() cancelled = cancelled + 1 end}
      end},
      aura_env = {id = def.id, region = stub()},
    }, {__index = _G}))
    g._G = g
    g.WeakAuras.ScanEvents = function(event, value) sent[#sent + 1] = {event, value} end
    setfenv(data.compile(def.actions.init.custom, 'init'), g)()
    assert(tick, 'a ticker')
    tick()
    assert(#sent == 0, 'no change, nothing said')
    swimming = 1
    tick()
    assert(#sent == 1 and sent[1][1] == 'FA_SWIMMING_CHANGED' and sent[1][2] == 1, 'into water: said once')
    tick()
    assert(#sent == 1, 'still swimming: nothing more')
    setfenv(data.compile(def.actions.init.custom, 'init'), g)()
    assert(cancelled == 1, 'loaded again: the old ticker stops')
  end
  st, macro = run('General - Use Swiftness Potion', function(g) g.IsSwimming = function() return 1 end; counts[2459], counts[6372] = 1, 1 end)
  assert(st and st.itemId == 6372 and macro == '/use [@player] item:6372', 'swimming: the Swim Speed Potion')
  st, macro = run('General - Use Swiftness Potion', function(g) g.IsSwimming = function() return nil end; counts[6372] = 1 end)
  assert(not st and macro == nil, 'on land with only a Swim Speed Potion: hidden')
  do
    local def = built('General - Use Swiftness Potion')
    local events = ' ' .. def.triggers[3].trigger.events .. ' '
    assert(events:find(' FA_SWIMMING_CHANGED ', 1, true) and events:find(' PLAYER_REGEN_ENABLED ', 1, true), 'asked again on swimming and after a fight')
    local p = built('General - Use Swiftness Potion Placeholder')
    events = ' ' .. p.triggers[2].trigger.events .. ' '
    assert(events:find(' FA_SWIMMING_CHANGED ', 1, true) and events:find(' PLAYER_REGEN_ENABLED ', 1, true), 'its placeholder too')
    local g = worldGame({}); g.aura_env.id = def.id
    local set
    g.aura_env.button = {SetAttribute = function(_, k, v) if k == 'macrotext' then set = v end end}
    local swimming, fight = false, false
    g.IsSwimming = function() return swimming end
    g.InCombatLockdown = function() return fight end
    local trigger = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)()
    counts, known, level, clock = {[2459] = 1, [6372] = 1}, {}, 60, 100
    local states = {}
    trigger(states)
    assert(states[''].itemId == 2459 and set == '/use [@player] item:2459', 'on land: Swiftness')
    swimming, fight = true, true
    trigger(states)
    assert(states[''].itemId == 2459 and set == '/use [@player] item:2459', 'into water in a fight: still Swiftness')
    fight = false
    trigger(states)
    assert(states[''].itemId == 6372 and set == '/use [@player] item:6372', 'the fight over: Swim Speed')
  end
  -- A potion's placeholder shows the same picture as its icon: the best tier carried, and with none
  -- the tier the reminder shows (best usable), never one fixed potion.
  local function behind(id, setup)
    local def = built(id .. ' Placeholder')
    local g = worldGame({}); g.aura_env.id = def.id
    g.C_Item.GetItemIconByID = function(i) return 'i' .. i end
    counts, known, level = {}, {}, 45
    g.GetProfessions = function() return nil, nil, nil, nil, 1 end
    g.GetProfessionInfo = function() return 'First Aid', nil, 140, 300, nil, nil, 129 end
    setup(g)
    local states = {}
    setfenv(data.compile('return ' .. def.triggers[2].trigger.custom, 'trigger'), g)()(states)
    assert(states[''].show, 'always shown: it only gives the picture')
    return states[''].icon
  end
  assert(behind('General - Use Mana Potion', function() counts[3385] = 10 end) == 'i3385', 'the Lesser Mana Potion carried')
  assert(behind('General - Use Health Potion', function() counts[858] = 10 end) == 'i858', 'the Lesser Healing Potion carried')
  assert(behind('General - Use Mana Potion', function() end) == 'i13443', 'none carried: the tier the reminder shows at 45')
  assert(behind('General - Use Health Potion', function() end) == 'i13446', 'none carried: the best healing tier at 45')
  assert(behind('General - Use Free Action Potion', function() counts[287976] = 1 end) == 'i287976', 'the one carried')
  assert(behind('General - Use Free Action Potion', function() end) == 'i5634', 'none carried: the first of its items')
  assert(behind('General - Use Limited Invulnerability Potion', function() end) == 'i3387')
  assert(behind('General - Use Swiftness Potion', function() end) == 'i2459')
  assert(behind('General - Use Swiftness Potion', function(g) g.IsSwimming = function() return 1 end end) == 'i6372', 'swimming: the Swim Speed Potion')
  assert(behind('Rogue - Use Thistle Tea', function() end) == 'i7676', 'none carried: the Thistle Tea')
  assert(behind('Warrior - Use Rage Potion', function() counts[5631] = 1 end) == 'i5631', 'the Rage Potion carried')
  assert(behind('Warrior - Use Rage Potion', function() end) == 'i5633', 'none carried: the best rage tier at 45')
  -- The gem's and the bandage's the same: the best carried, else what the live icon or reminder would show.
  assert(behind('Mage - Use Mana Gem', function() known[759], known[3552] = true, true; counts[5513] = 1 end) == 'i5513', 'the Mana Jade carried')
  assert(behind('Mage - Use Mana Gem', function() known[759], known[3552] = true, true; counts[5514] = 1 end) == 'i5514', 'only an Agate carried: the lower one')
  assert(behind('Mage - Use Mana Gem', function() known[759], known[3552] = true, true end) == 'i5513', 'none carried: the best gem learned')
  assert(behind('Mage - Use Mana Gem', function() end) == 'i5514', 'none learned: the first')
  assert(behind('General - Use Bandage', function() counts[2581] = 3 end) == 'i2581', 'the Heavy Linen Bandage carried')
  assert(behind('General - Use Bandage', function() end) == 'i6451', 'none carried: the tier the reminder shows at 140 (Heavy Silk)')
  st = run('Mage - Use Mana Gem', function() known[3552] = true; counts[5513] = 1 end)
  assert(st and st.itemId == 5513, 'the best learned gem, when carried')
  st, macro = run('Mage - Use Mana Gem', function() known[759], known[3552] = true, true end)
  assert(not st and macro == nil, 'no gem: hidden')
  st = run('Mage - Use Mana Gem', function() known[759], known[3552] = true, true; counts[5514] = 1 end)
  assert(st and st.itemId == 5514, 'no gem of the best rank: a lower one you carry')
  -- the Evocation Scroll: whenever carried, at any level, with or without conjured water
  st, macro = run('Mage - Use Evocation Scroll', function() level = 1 end)
  assert(not st and macro == nil, 'no scroll: hidden (grey placeholder), no click')
  st, macro = run('Mage - Use Evocation Scroll', function() level = 1; counts[213564] = 2 end)
  assert(st and st.itemId == 213564 and st.stacks == 2 and macro == '/use [@player] item:213564', 'carried: shown, a click reads it')
  st = run('Mage - Use Evocation Scroll', function() known[10138] = true; counts[213564] = 1 end)
  assert(st, 'Conjured Mineral Water known: still offered')
  -- the Healthstone: the best carried, any class, whatever rank its warlock knew (the talent's too)
  st, macro = run('General - Use Healthstone', function() end)
  assert(not st and macro == nil, 'no stone: hidden, no click')
  st, macro = run('General - Use Healthstone', function() counts[5512], counts[19009] = 1, 1 end)
  assert(st and st.itemId == 19009 and macro == '/use [@player] item:19009', 'the improved Healthstone over the Minor one')
  -- Trinkets: whatever is worn in slot 13 or 14, if it has a use; without one hidden.
  local function wear(g, slot, id, enable)
    g.GetInventoryItemID = function(_, s) return s == slot and id or nil end
    g.GetInventoryItemCooldown = function(_, s) if s == slot then return cooldown[1], cooldown[2], enable end return 0, 0, 0 end
  end
  st, macro = run('General - Use Trinket 1', function(g) wear(g, 14, 276895, 1) end)
  assert(not st and macro == nil, 'nothing in slot 13: hidden')
  st, macro = run('General - Use Trinket 1', function(g) wear(g, 13, 11111, 0) end)
  assert(not st and macro == nil, 'a trinket with nothing to use: hidden')
  st, macro = run('General - Use Trinket 1', function(g) wear(g, 13, 276895, 1) end)
  assert(st and st.itemId == 276895 and st.always == false and macro == '/use item:276895', 'the trinket worn in slot 13, not always lit by default')
  st, macro = run('General - Use Trinket 2', function(g) wear(g, 14, 999, 1) end)
  assert(st and st.itemId == 999 and macro == '/use item:999', 'any trinket, not a fixed one')
  do
    local hidden = {}
    st = run('General - Use Trinket 2', function(g) wear(g, 14, 999, hidden); g.issecretvalue = function(v) return v == hidden end end)
    assert(st and st.itemId == 999, 'a secret answer is never compared')
  end
  -- Ice Block: loads for any mage (an untrained spell shows its placeholder), and a button with a fixed macro.
  do
    local def, d = built('Mage - Use Ice Block')
    assert(not d.load.use_spellknown and d.load.use_class and d.load.class.single == 'MAGE', 'loads for any mage')
    assert(def.actions.init.custom:find('/cast Ice Block', 1, true))
    local unknown = {}
    local g = worldGame({}); g.aura_env.id = d.id
    g.IsSpellKnown = function(spell) return not unknown[spell] end
    local run2, states = setfenv(data.compile('return ' .. def.triggers[3].trigger.custom, 'trigger'), g)(), {}
    run2(states)
    assert(states[''].show and states[''].spellId == 11958, 'known: shown')
    unknown[11958] = true; run2(states)
    assert(not states[''].show, 'not trained: hidden')
    -- Mana: C_Spell.IsSpellUsable's second answer (noMana) hides it; a secret or missing answer
    -- counts as enough, and the trigger hears mana change.
    unknown[11958] = nil
    local usable, short, hidden = true, false, {}
    g.C_Spell = {IsSpellUsable = function(spell) assert(spell == 11958); return usable, short end}
    run2(states)
    assert(states[''].show, 'known, with the mana: shown')
    usable, short = false, true; run2(states)
    assert(not states[''].show, 'too little mana: hidden (the placeholder shows)')
    usable, short = hidden, hidden
    g.issecretvalue = function(v) return v == hidden end
    run2(states)
    assert(states[''].show, 'a secret answer counts as usable, and is never compared')
    usable, short = false, true; g.C_Spell = {}; run2(states)
    assert(states[''].show, 'no IsSpellUsable: usable')
    assert((' ' .. def.triggers[3].trigger.events .. ' '):find(' UNIT_POWER_FREQUENT:player ', 1, true), 'mana changes re-check')
  end
  assert(not pcall(built, 'Use Kiss of the Spider'), 'removed')
end

-- The Evocation Scroll has no option: it stops being worth stocking once Conjured Mineral Water is trained.
do
  local M = load('mage-spells', env)
  local rank
  for i, w in ipairs(M.water) do if w.name == 'Conjured Mineral Water' then rank = i end end
  assert(rank == 5, 'Mineral Water is rank 5')
  local _, d = built('Mage - Evocation Scrolls')
  local c = defaults(d.id)
  assert(c.rate and c.urgent and c.supply and c.grace == nil, 'the three hours settings, no tiers')
end

-- Cooldown auras show the icon of what started the cooldown.
do
  local names = {[2136] = 'Fire Blast', [400640] = 'Ice Lance', [133] = 'Fireball'}
  local icons = {[2136] = 'FB', [400640] = 'IL', [133] = 'FBALL'}
  local genv = setmetatable({
    C_Spell = {GetSpellName = function(id) return names[id] end, GetSpellTexture = function(id) return icons[id] end},
    C_Item = {GetItemSpell = function(id) return 'x', id == 5 and 111 or id == 6 and 222 or nil end,
      GetItemIconByID = function(id) return 'item' .. id end, GetItemNameByID = function() return 'n' end},
  }, {__index = _G})
  local C = load('cooldown-cause', genv)
  local all, env = {}, {}
  C.spell(all, env, 'PLAYER_ENTERING_WORLD', nil, nil, 2136, {'Ice Lance'})
  assert(all[''].show and all[''].icon == 'FB', 'its own icon to begin with')
  C.spell(all, env, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 400640, 2136, {'Ice Lance'})
  assert(all[''].icon == 'IL', 'the spell that shares the cooldown started it')
  do -- a /reload: a fresh aura_env with the same saved data still knows what started it
    local again = {}
    C.spell(again, {saved = env.saved}, 'PLAYER_ENTERING_WORLD', nil, nil, 2136, {'Ice Lance'})
    assert(again[''].icon == 'IL' and again[''].spellId == 400640, 'kept over a /reload')
  end
  C.spell(all, env, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 133, 2136, {'Ice Lance'})
  assert(all[''].icon == 'IL', 'an unrelated cast changes nothing')
  C.spell(all, env, 'UNIT_SPELLCAST_SUCCEEDED', 'target', 2136, 2136, {'Ice Lance'})
  assert(all[''].icon == 'IL', 'only your own casts')
  C.spell(all, env, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 2136, 2136, {'Ice Lance'})
  assert(all[''].icon == 'FB' and all[''].spellId == 2136, 'and back to its own, its id for the tooltip')
  local items, ienv = {}, {}
  C.item(items, ienv, 'PLAYER_ENTERING_WORLD', nil, nil, {5, 6})
  assert(items[''].icon == 'item5')
  C.item(items, ienv, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 222, {5, 6})
  assert(items[''].icon == 'item6' and items[''].itemId == 6, 'the item whose spell you cast, its id for the tooltip')
  -- The item-to-spell lookups are made once, not on every cast; any other event asks again.
  local asked = 0
  local real = genv.C_Item.GetItemSpell
  genv.C_Item.GetItemSpell = function(id) asked = asked + 1; return real(id) end
  for _ = 1, 5 do C.item(items, ienv, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 111, {5, 6}) end
  assert(asked == 0 and items[''].icon == 'item5', 'cached from the first cast')
  C.item(items, ienv, 'GET_ITEM_INFO_RECEIVED', nil, nil, {5, 6})
  C.item(items, ienv, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 222, {5, 6})
  assert(asked == 2 and items[''].icon == 'item6', 'asked again after another event')
  -- two candidates with the same spell: the first one listed
  genv.C_Item.GetItemSpell = function(id) return 'x', (id == 5 or id == 7) and 111 or nil end
  C.item(items, ienv, 'GET_ITEM_INFO_RECEIVED', nil, nil, {5, 7})
  C.item(items, ienv, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 111, {5, 7})
  assert(items[''].icon == 'item5', 'the first of two with one spell')
  -- nothing used yet: the one you carry, else the first listed
  local carrying = {}
  genv.C_Item.GetItemCount = function(id) return carrying[id] or 0 end
  local fresh = {}
  C.item(fresh, {}, 'PLAYER_ENTERING_WORLD', nil, nil, {5, 6})
  assert(fresh[''].itemId == 5, 'none carried: the first listed')
  carrying[6] = 2
  C.item(fresh, {}, 'PLAYER_ENTERING_WORLD', nil, nil, {5, 6})
  assert(fresh[''].itemId == 6, 'the one you carry')
  genv.C_Item.GetItemCount = nil
  -- a spell id the game keeps secret is never looked at
  genv.issecretvalue = function(v) return v == 400640 end
  C.spell(all, env, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 400640, 2136, {'Ice Lance'})
  assert(all[''].icon == 'FB', 'a secret cast: the icon stays')
  genv.issecretvalue = nil
  genv.C_Spell.GetSpellName = nil
  C.spell(all, env, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 400640, 2136, {'Ice Lance'})
  assert(all[''].icon == 'FB', 'without the spell-name call the icon just stays its own')
  for _, id in ipairs({'Mage - Fire Blast', 'Engineering - Bomb', 'General - Potion', 'Mage - Mana Gem'}) do
    local def = built(id)
    assert(def.iconSource == -1 and def.triggers[2].trigger.type == 'custom' and def.triggers.activeTriggerMode == 2
      and def.progressSource[1] == 1 and def.progressSource[2] == 'expirationTime',
      id .. ': the cause trigger is the active one (icon, tooltip), the swipe the game trigger\'s timer')
  end
  do -- dynamite shares the bombs' cooldown: a throw of it names it (seen in the client: Heavy Dynamite
     -- showed as the Big Iron Bomb thrown before)
    local def = built('Engineering - Bomb')
    local g = worldGame({}); g.aura_env.id = def.id
    g.C_Item.GetItemSpell = function(id) return 'x', id == 4378 and 4061 or id == 4394 and 4069 or nil end
    local run, st = setfenv(data.compile('return ' .. def.triggers[2].trigger.custom, 'trigger'), g)(), {}
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 4069)
    assert(st[''].itemId == 4394, 'a Big Iron Bomb')
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 4061)
    assert(st[''].itemId == 4378, 'then Heavy Dynamite: ' .. tostring(st[''].itemId))
  end
  do -- a rejuvenation potion shares the potions' cooldown (seen in the client: a Minor Rejuvenation
     -- Potion showed as the Lesser Mana Potion carried)
    local def = built('General - Potion')
    local g = worldGame({}); g.aura_env.id = def.id
    g.C_Item.GetItemSpell = function(id) return 'x', id == 2456 and 2370 or nil end
    local run, st = setfenv(data.compile('return ' .. def.triggers[2].trigger.custom, 'trigger'), g)(), {}
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 2370)
    assert(st[''].itemId == 2456, 'a Minor Rejuvenation Potion: ' .. tostring(st[''].itemId))
  end
  do -- a potion or explosive no list names is found in the bags by its spell, if of a listed kind
    counts = {}
    local potions = load('potion-tiers').all()
    local crafts = load('craft-tiers').lines
    local kinds = {[90001] = {0, 1}, [90002] = {7, 2}, [1251] = {0, 7}}   -- a potion, a dynamite, a bandage
    for _, id in ipairs(potions) do kinds[id] = {0, 1} end
    for _, id in ipairs(crafts.dynamite) do kinds[id] = {7, 2} end
    for _, tier in ipairs(crafts.bombs.tiers) do kinds[tier.ids[1]] = {7, 2} end
    local spells = {[90001] = 9001, [90002] = 9002, [1251] = 9003, [potions[1]] = 9100}
    local function game(id, bags)
      local def = built(id)
      local g = worldGame({}); g.aura_env.id = def.id
      g.NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
      local scans = 0
      g.C_Container = {
        GetContainerNumSlots = function(bag) if bag == 0 then scans = scans + 1 end return bags[bag] and #bags[bag] or 0 end,
        GetContainerItemInfo = function(bag, slot) local item = bags[bag] and bags[bag][slot] return item and {itemID = item} end,
      }
      g.C_Item.GetItemSpell = function(item) return 'x', spells[item] end
      g.C_Item.GetItemInfoInstant = function(item) local k = kinds[item] or {} return item, 'T', 'S', '', 1, k[1], k[2] end
      local run = setfenv(data.compile('return ' .. def.triggers[2].trigger.custom, 'trigger'), g)()
      return run, g, function() return scans end
    end
    -- in the reagent bag (5) too
    local run, g, scans = game('General - Potion', {[0] = {1251}, [5] = {90001}})
    local st = {}
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9001)
    assert(st[''].itemId == 90001, 'an unlisted potion is named: ' .. tostring(st[''].itemId))
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9003)
    assert(st[''].itemId == 90001, 'a bandage is not a potion')
    do -- kept over a /reload
      local again = {}
      local fresh = setfenv(data.compile('return ' .. built('General - Potion').triggers[2].trigger.custom, 'trigger'),
        setmetatable({aura_env = {saved = g.aura_env.saved}}, {__index = g}))()
      fresh(again, 'PLAYER_ENTERING_WORLD')
      assert(again[''].itemId == 90001, 'the unlisted potion is remembered')
    end
    -- each spell is looked up once: a spell that is no item's (Frostbolt) scans the bags once
    local before = scans()
    for _ = 1, 3 do run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 116) end
    for _ = 1, 3 do run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9001) end
    assert(scans() == before + 1, 'one scan for a new spell, none for a known one: ' .. scans() - before)
    run(st, 'BAG_UPDATE_DELAYED')
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 116)
    assert(scans() == before + 2, 'asked again once your bags change')
    -- a listed potion needs no scan
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9100)
    assert(st[''].itemId == potions[1] and scans() == before + 2, 'a listed potion from the list alone')
    -- a secret spell id is never looked at
    g.issecretvalue = function(v) return v == 9001 end
    run(st, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9001)
    assert(st[''].itemId == potions[1] and scans() == before + 2, 'a secret cast changes nothing')
    g.issecretvalue = nil
    -- the Bomb icon: an unlisted dynamite is named, a potion is not
    local brun = game('Engineering - Bomb', {[1] = {90001, 90002}})
    local bst = {}
    brun(bst, 'PLAYER_ENTERING_WORLD')
    local first = bst[''].itemId
    assert(first == crafts.bombs.tiers[1].ids[1], 'nothing used, none carried: the first listed')
    brun(bst, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9001)
    assert(bst[''].itemId == first, 'a potion is not a bomb')
    brun(bst, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9002)
    assert(bst[''].itemId == 90002, 'an unlisted dynamite is named: ' .. tostring(bst[''].itemId))
    -- the Mana Gem icon names only its gems
    local grun = game('Mage - Mana Gem', {[0] = {90001}})
    local gst = {}
    grun(gst, 'UNIT_SPELLCAST_SUCCEEDED', 'player', nil, 9001)
    assert(gst[''].itemId ~= 90001, 'the gem icon looks at no bag')
  end
end

-- Every aura file is written the way a pull writes it (sorted keys, short lists inline), so a pull
-- after an install shows no diff for formatting alone.
for _, e in ipairs(auras.entries) do
  if not e.ref then
    local raw, refs = data.definition(e.path, true)
    assert(repo.text(raw, refs) == data.read(e.path), e.path .. ': not in the canonical form a pull writes; run make pull and commit it')
  end
end

-- Weapon oils: a reminder by level (like potions) and a buff that puts the best oil you carry on a bare weapon.
do
  local O = load('oil-tiers', env)
  local TTo = load('tiers', env)
  local function best(choice, level, grace)
    local out = {}
    for _, t in ipairs(TTo.active(O.line(choice), level, grace, 60)) do out[#out + 1] = t.name end
    return table.concat(out, ',')
  end
  assert(best(1, 4, 6) == '' and best(1, 5, 6) == 'Minor Wizard Oil')
  assert(best(1, 43, 6) == 'Wizard Oil', 'Brilliant needs 45: ' .. best(1, 43, 6))
  assert(best(1, 46, 6) == 'Wizard Oil,Brilliant Wizard Oil')
  assert(best(2, 43, 6) == 'Lesser Mana Oil', 'Brilliant Mana Oil needs 45: ' .. best(2, 43, 6))
  items[20745] = 1                                   -- a Minor Mana Oil, and no Wizard Oil
  assert(select(2, O.pick(1, 43)) == 20745 and select(3, O.pick(1, 43)) == false and select(3, O.pick(2, 43)) == true, 'whether it is of the line you prefer')
  items[20745] = nil
  assert(O.line(nil) == O.lines.wizard and O.line(2) == O.lines.mana and O.line(3) == O.lines.blessed)
  assert(best(3, 49, 6) == '' and best(3, 50, 6) == 'Blessed Wizard Oil', 'Blessed Wizard Oil opens at 50')
  -- the reminder
  local rdef, rd = built('General - Weapon Oils')
  local oils = listed('oil')
  assert(#oils == #O.focus and oils[3] == O.focus[3] and defaults(rd.id).oil == 1, 'one oil setting, read by the reminder')
  local g = worldGame(data.copy(rd.config)); g.aura_env.id = rd.id
  local run = trigger(rdef, g)
  counts, known, level = {}, {}, 43
  local states = {}
  run(states)
  assert(states[''] and states[''].show and states[''].name == 'Wizard Oil' and states[''].stacks == 0, 'no oil: remind')
  assert(states[''].note and states[''].note:find('\n> Wizard Oil (level 40)', 1, true) and states[''].note:find('|cff808080   Brilliant Wizard Oil (level 45)|r', 1, true), states[''].note)
  counts[20750] = 20
  run(states)
  assert(states[''].show == false, 'plenty of oil: nothing to remind')
  -- charges, not items: an oil with 1 charge left counts as 1, and a stack is the 5 charges of one oil
  local usesArg
  g.C_Item.GetItemCount = function(id, bank, uses) usesArg = uses; return counts[id] or 0 end
  counts[20750] = 1
  run(states)
  assert(usesArg == true, 'the count asks for charges')
  assert(states[''].show and states[''].stacks == 1 and states[''].need == 9, 'town stock 8 charges, rounded to whole oils: 10, so 9 short: ' .. tostring(states[''].need))
  assert(O.unit(1) == 5 and O.unit(2) == 5 and O.unit(3) == nil)
  level = 4; counts = {}
  run(states)
  assert(not states[''].show, 'no oil opens before level 5')
  -- the buff
  local bdef = built('General - Oil')
  assert(bdef.id == 'General - Oil' and defaults('General - Oil').oil == 1, 'and by the buff')
  local lines, weapon = {}, 5000
  local bg = worldGame({}); bg.aura_env.id = bdef.id
  bg.GetInventoryItemID = function() return weapon end
  -- the hidden tooltip reads the weapon (`lines`) or a bag slot (`bagLines[slot]`); `bagItems[slot]` is
  -- the item in each slot of the one bag
  local bagItems, bagLines, reading = {}, {}, nil
  bg.CreateFrame = function()
    local tip = {SetOwner = function() end, ClearLines = function() end,
      SetInventoryItem = function() reading = lines end,
      SetBagItem = function(_, _, slot) reading = bagLines[slot] or {} end,
      NumLines = function() return #reading end}
    return tip
  end
  bg.UIParent = {}
  bg.C_Container = {GetContainerNumSlots = function(bag) return bag == 0 and 6 or 0 end,
    GetContainerItemInfo = function(_, slot) return bagItems[slot] and {itemID = bagItems[slot]} end}
  setmetatable(bg, {__index = function(_, k)
    local n = k:match('^TrapAurasScanTipTextLeft(%d+)$')
    if n then return {GetText = function() return reading[tonumber(n)] end} end
    return _G[k]
  end})
  local macro = {}
  bg.aura_env.button = {SetAttribute = function(_, k, v) macro[k] = v end}
  local brun = trigger(bdef, bg)
  counts, known, level = {[20750] = 1, [20744] = 3}, {}, 43
  lines = {'Spine of the Devourer', 'Baleflame (60 min)'}
  local s = {}
  brun(s)
  assert(s[''] and s[''].show and s[''].itemId == 20750, 'the best oil you can use')
  assert(macro.item == 'item:20750' and macro['target-slot'] == 16, 'the exact oil goes straight onto the main hand')
  -- A started oil is used up before a full one: the click goes to the bag slot with the fewest charges.
  bagItems = {[2] = 20750, [3] = 20744, [5] = 20750, [6] = 20750}
  bagLines = {[2] = {'Wizard Oil', 'Use: ...'}, [5] = {'Wizard Oil', '2 Charges'}, [6] = {'Wizard Oil', '4 Charges'}}
  brun(s)
  assert(macro.item == '0 5' and macro['target-slot'] == 16, 'the Wizard Oil with 2 charges left, not the full one or the one with 4: ' .. tostring(macro.item))
  bagLines[5] = {'Wizard Oil', '1 Charge'}; bagLines[6] = nil
  clock = clock + 10; brun(s)
  assert(macro.item == '0 5', 'one charge left reads "1 Charge"')
  bagItems, bagLines = {}, {}
  clock = clock + 10; brun(s)
  assert(macro.item == 'item:20750', 'not found in the bags (not loaded yet): by item id, as before')
  lines = {'Spine', 'Minor Wizard Oil (30 min)', 'Baleflame (60 min)'}
  brun(s)
  assert(s[''].show == false and macro.item == nil, 'an oil is already on the weapon (an imbue does not count)')
  lines = {}; weapon = nil
  brun(s)
  assert(s[''].show == false, 'no weapon in hand')
  -- The preferred oil first; another oil when you do not carry it (never the undead-only Blessed one unless chosen).
  weapon, lines = 5000, {'Spine'}
  bg.aura_env.config = {oil = {oil = 2}}                            -- Mana Oil preferred
  counts, level = {[20750] = 1}, 43
  brun(s)
  assert(s[''].show and s[''].itemId == 20750, 'no Mana Oil carried: the Wizard Oil stands in')
  counts[20747] = 1
  clock = clock + 10
  brun(s)
  assert(s[''].itemId == 20747, 'the preferred Mana Oil first')
  bg.aura_env.config = {oil = {oil = 1}}
  counts, clock = {[23123] = 5}, clock + 10
  level = 60
  brun(s)
  assert(s[''].show == false, 'Blessed Wizard Oil is not a stand-in')
  bg.aura_env.config = {oil = {oil = 3}}
  clock = clock + 10
  brun(s)
  assert(s[''].show and s[''].itemId == 23123, 'but it is offered when chosen')
end


-- The self-check: versions, and the game functions this client lacks; printed by /click TrapAurasSelfCheck.
do
  local printed, frames = {}, {}
  local e = sandbox(setmetatable({
    GetBuildInfo = function() return '1.60.1', '71139' end,
    C_AddOns = {GetAddOnMetadata = function(name, key) return name == 'ForeverAuras' and key == 'Version' and '1.4.0' or nil end},
    C_Spell = {GetSpellName = function() end}, C_Item = {}, AuraUtil = {FindAuraByName = function() end},
    CreateFrame = function(_, name) local f = {scripts = {}}; function f:SetScript(n, fn) self.scripts[n] = fn end; frames[name] = f; return f end,
    UIParent = {}, print = function(text) printed[#printed + 1] = text end,
  }, {__index = _G}))
  e._G = e
  -- As the library aura sets it up (the kit's module, with the pack's list of functions).
  local S = e.TrapAurasLibrary.require('self-check')
  local missing = table.concat(S.missing(), ',')
  assert(not missing:find('C_Spell.GetSpellName', 1, true) and not missing:find('AuraUtil', 1, true), 'what is there is not missing: ' .. missing)
  assert(missing:find('C_Item.GetItemSpell', 1, true) and missing:find('TooltipDataProcessor.AddTooltipPostCall', 1, true), 'a missing function, and a missing namespace')
  local lines = S.report()
  assert(lines[1]:find('game 1.60.1 (71139), ForeverAuras 1.4.0', 1, true), lines[1])
  assert(lines[2]:find('^Missing: AuraUtil') == nil and lines[2]:find('^Missing: '), lines[2])
  S.install()
  frames.TrapAurasSelfCheck.scripts.OnClick()
  local ours = {}
  for _, text in ipairs(printed) do if text:find('^|cff69ccf0TrapAuras:|r ') then ours[#ours + 1] = text end end
  assert(#ours == 2 and ours[1]:find('ForeverAuras 1.4.0', 1, true) and ours[2]:find('Missing: ', 1, true), 'a click prints both lines')
end

-- Leaving town: one chat line with what is below the out-of-town minimum, said once, on the way out.
do
  local def = built('General - Leaving Town')
  local said, resting, frames, later = {}, true, {}, {}
  local env
  env = sandbox(setmetatable({
    UIParent = {}, IsResting = function() return resting end, InCombatLockdown = function() return false end,
    CreateFrame = function(_, name)
      local f = {scripts = {}}
      function f:RegisterEvent() end
      function f:UnregisterAllEvents() end
      function f:SetScript(n, fn) self.scripts[n] = fn end
      frames[#frames + 1] = f
      if name then env[name] = f end
      return f
    end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = {GetItemNameByID = function(id) return 'Item ' .. id end},
    print = function(text) said[#said + 1] = text end,
    aura_env = {id = 'General - Leaving Town'},
  }, {__index = _G}))
  env._G = env
  env.TrapAurasShort = {[{}] = {id = 118, need = 6, out = 4, town = 5}, [{}] = {id = 858, need = 2, out = 0, town = 2}}
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local function flush() local run = later; later = {}; for _, fn in ipairs(run) do fn() end end
  local onEvent = env.TrapAurasLeavingWatcher.scripts.OnEvent
  flush()                                                     -- in town: what the reminders say is kept
  resting = false; onEvent(nil, 'PLAYER_UPDATE_RESTING')
  assert(#said == 1 and said[1]:find('leaving town below the out%-of%-town minimum: Item 118 %(4%)$'), 'out of town: one line, only what is below the out-of-town minimum: ' .. tostring(said[1]))
  onEvent(nil, 'BAG_UPDATE_DELAYED')
  assert(#said == 1, 'said once, not again out of town')
  resting = true; onEvent(nil, 'PLAYER_UPDATE_RESTING')
  env.TrapAurasShort = {}; flush()                            -- stocked up in town
  resting = false; onEvent(nil, 'PLAYER_UPDATE_RESTING')
  assert(#said == 1, 'nothing short: nothing said')
  resting = true; onEvent(nil, 'PLAYER_UPDATE_RESTING')
  env.TrapAurasShort = {[{}] = {id = 118, need = 6, out = 4, town = 5}}; flush()
  env.TrapAurasLibrary.require('settings').set('leaving.summary', false, 'account')
  resting = false; onEvent(nil, 'PLAYER_UPDATE_RESTING')
  assert(#said == 1, 'turned off: nothing said')
end
-- Dungeon readiness: entering a dungeon or raid, one line with what is below its out-of-town minimum and the Hearthstone.
do
  local def = built('General - Dungeon Readiness')
  local said, later, inside, kind, hearth, cooling = {}, {}, false, 'none', 1, false
  local env
  env = sandbox(setmetatable({
    UIParent = {}, InCombatLockdown = function() return false end,
    IsInInstance = function() return inside, kind end,
    CreateFrame = function(_, name)
      local f = {scripts = {}}
      function f:RegisterEvent() end
      function f:UnregisterAllEvents() end
      function f:SetScript(n, fn) self.scripts[n] = fn end
      if name then env[name] = f end
      return f
    end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = {GetItemNameByID = function(id) return 'Item ' .. id end, GetItemCount = function(id) return id == 6948 and hearth or 0 end},
    C_Container = {GetItemCooldown = function() if cooling then return 100, 3600 end return 0, 0 end},
    print = function(text) said[#said + 1] = text end,
    aura_env = {id = 'General - Dungeon Readiness'},
  }, {__index = _G}))
  env._G = env
  env.TrapAurasShort = {[{}] = {id = 118, need = 6, out = 2, town = 0}, [{}] = {id = 858, need = 3, out = 0, town = 0}}
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local onEvent = env.TrapAurasReadinessWatcher.scripts.OnEvent
  local function zone(i, k) inside, kind = i, k; onEvent(nil, 'PLAYER_ENTERING_WORLD'); local run = later; later = {}; for _, fn in ipairs(run) do fn() end end
  zone(false, 'none')
  assert(#said == 0, 'outside: nothing')
  zone(true, 'pvp')
  assert(#said == 0, 'a battleground is not a dungeon')
  zone(true, 'party')
  assert(said[1] and said[1]:find('short of Item 118 %(2%)$'), 'a dungeon: what is below its out-of-town minimum, not the full stock: ' .. tostring(said[1]))
  cooling = true; zone(true, 'raid')
  assert(said[2]:find('short of Item 118 %(2%), Hearthstone on cooldown$'), 'a raid, and the Hearthstone: ' .. tostring(said[2]))
  env.TrapAurasShort, cooling = {}, false; zone(true, 'party')
  assert(said[3]:find('ready, nothing below its out%-of%-town minimum$'), 'all ready: ' .. tostring(said[3]))
  env.TrapAurasLibrary.require('settings').set('readiness.summary', false, 'account')
  zone(true, 'party')
  assert(#said == 3, 'turned off: nothing said')
end
-- "In-town minimum, times": one factor on every reminder's in-town minimum; the out-of-town minimum is left alone.
do
  local S = load('stock')
  local one, two = S.read({rate = 3, urgent = 1, supply = 4}), S.read({rate = 3, urgent = 1, supply = 4, scale = 2})
  assert(one.town == 12 and two.town == 24, 'twice the in-town minimum: ' .. two.town)
  assert(one.critical == two.critical, 'the out-of-town minimum is not scaled')
  assert(S.read({rate = 3, supply = 4, scale = 0.25}).town == 3 and S.read({rate = 3, supply = -1, scale = 2}).town == 0, 'a quarter; and off stays off')
  assert(defaults('General - Pots').scale == 1 and defaults('General - Weapon Oils').scale == 1, 'every reminder with stock numbers reads it')
  assert(defaults('Mining - Mining Picks').scale == nil, 'not one whose numbers are fixed (a single pick)')
end

-- The maximum: unset it follows the in-town minimum (scaled, in whole stacks); set, it is hours x rate
-- in whole stacks, not scaled, and never below the in-town minimum.
do
  local S = load('stock')
  local base = {rate = 3, urgent = 1, supply = 4}
  local function read(extra, stack)
    local c = {}
    for k, v in pairs(base) do c[k] = v end
    for k, v in pairs(extra) do c[k] = v end
    local th = S.read(c)
    th.stack = stack
    S.update({}, th, 0, true, 'Pot', 1, {itemId = 929, stack = stack})
    return th
  end
  assert(S.read(base).maximum == -1 and S.read(base).max == 12, 'unset: follows the in-town minimum')
  assert(S.read({rate = 3, urgent = 1, supply = 4, scale = 2}).max == 24, 'and its scale')
  assert(S.read({rate = 3, supply = 4, maximum = 10}).max == 30, 'set: hours x rate')
  assert(S.read({rate = 3, supply = 4, maximum = 10, scale = 2}).max == 30, 'the scale does not touch a maximum that is set')
  assert(S.read({rate = 3, supply = 4, maximum = 1}).max == 12, 'never below the in-town minimum')
  assert(S.read({rate = 3, supply = 4, maximum = 1, scale = 2}).max == 24, '... which is the scaled one')
  assert(S.read({rate = 3, supply = -1, maximum = 10}).max == 30 and S.read({rate = 3, supply = -1}).max == math.huge,
    'set with the in-town minimum off: still a maximum')
  assert(read({maximum = 10}, 20).max == 40, 'rounded up to whole stacks of the item shown')
  assert(read({}, 20).max == 20, 'the same unset')
  assert(defaults('General - Pots').maximum == -1 and defaults('Mining - Mining Picks').maximum == nil, 'unset by default')
end

-- A number of items typed in for a threshold stands in for its hours: used as typed, not scaled, 0 turns a
-- minimum off, and unset (-1, the default) the hours count.
do
  local S = load('stock')
  local base = {rate = 3, urgent = 1, supply = 4, scale = 2}
  local function read(extra)
    local c = {}
    for k, v in pairs(base) do c[k] = v end
    for k, v in pairs(extra) do c[k] = v end
    return S.read(c)
  end
  local th = read({})
  assert(th.critical == 3 and th.town == 24 and th.max == 24, 'unset: the hours')
  th = read({urgentQuantity = -1, supplyQuantity = -1, maximumQuantity = -1})
  assert(th.critical == 3 and th.town == 24 and th.max == 24, 'unset as -1: the same')
  th = read({urgentQuantity = 5})
  assert(th.critical == 5 and th.town == 24, 'the out-of-town minimum in items')
  th = read({supplyQuantity = 7})
  assert(th.town == 7 and th.max == 7, 'the in-town minimum in items, not scaled, and the maximum follows it')
  th = read({supplyQuantity = 7, urgent = 99})
  assert(th.critical == 297 and th.town == 7, 'the other threshold keeps its hours')
  th = read({urgentQuantity = 0, supplyQuantity = 0})
  assert(th.critical == 0 and th.town == 0 and th.max == math.huge, '0 turns both minimums off')
  th = read({maximumQuantity = 50})
  assert(th.max == 50 and th.town == 24, 'the maximum in items')
  th = read({maximumQuantity = 10})
  assert(th.max == 24, 'never below the in-town minimum')
  th = read({maximumQuantity = 50, maximum = 3})
  assert(th.max == 50, 'items win over hours')
  th = read({maximumQuantity = 0})
  assert(th.max == 24, '0 is not a maximum: not set')
  th = read({maximumQuantity = 33})
  th.stack = 20
  S.update({}, th, 0, true, 'Pot', 1, {itemId = 929, stack = 20})
  assert(th.max == 33, 'not rounded to stacks')
  local defaults_ = defaults('General - Pots')
  assert(defaults_.urgentQuantity == -1 and defaults_.supplyQuantity == -1 and defaults_.maximumQuantity == -1, 'unset by default')
  assert(defaults('Mining - Mining Picks').supplyQuantity == nil, 'not on a reminder with fixed numbers')
end

-- The stock overview: every stock reminder's count and lines, recorded at its update and shown as a
-- table with the crossed lines marked; a reminder with nothing to count has no row.
do
  local S = load('stock')
  local states, gone = {}, {}
  S.update(states, S.read({rate = 2, urgent = 1, supply = 4}), 1, false, 'Minor Healing Potion', 1, {itemId = 118})
  local entry = _G.TrapAurasStock[states]
  assert(entry and entry.id == 118 and entry.count == 1 and entry.critical == 2 and entry.town == 8, 'recorded, shown or not')
  S.update(gone, S.read({rate = 2, urgent = 1, supply = 4}), 0, false, 'x', 1, {itemId = 2})
  S.hide(gone)
  assert(_G.TrapAurasStock[gone] == nil, 'a hidden reminder (off, or no item) takes its row away')
  -- a changed row bumps the version the overview watches; the same row again does not
  local v = _G.TrapAurasStockVersion
  S.update(states, S.read({rate = 2, urgent = 1, supply = 4}), 1, false, 'Minor Healing Potion', 1, {itemId = 118})
  assert(_G.TrapAurasStockVersion == v, 'nothing changed: the same version')
  S.update(states, S.read({rate = 2, urgent = 1, supply = 4}), 3, false, 'Minor Healing Potion', 1, {itemId = 118})
  assert(_G.TrapAurasStockVersion == v + 1, 'a new count: a new version')
  -- the panel, against frames that keep what is set on them
  local function frame()
    local f = {shown = false, scripts = {}}
    return setmetatable(f, {__index = function(_, k)
      if k == 'Show' then return function(self) self.shown = true end end
      if k == 'Hide' then return function(self) self.shown = false end end
      if k == 'IsShown' then return function(self) return self.shown end end
      if k == 'SetShown' then return function(self, v) self.shown = v and true or false end end
      if k == 'SetText' then return function(self, t) self.text = t end end
      if k == 'GetText' then return function(self) return self.text or '' end end
      if k == 'SetScript' then return function(self, n, fn) self.scripts[n] = fn end end
      if k == 'CreateFontString' or k == 'CreateTexture' then return function() return frame() end end
      if k == 'GetStringWidth' then return function() return 40 end end
      if k == 'SetWidth' then return function(self, w) self.width = w end end
      if k == 'SetWordWrap' then return function(self, v) self.wraps = v end end
      return function() end
    end})
  end
  local named = {}
  local e = setmetatable({CreateFrame = function(_, name) local f = frame(); if name then named[name] = f end; return f end, UIParent = frame(), UISpecialFrames = {},
    C_Timer = {After = function(_, fn) fn() end}, C_Item = {GetItemNameByID = function(id) return 'Item ' .. id end,
    GetItemIconByID = function() return 1 end, GetItemCount = function() return 0 end}}, {__index = _G})
  e._G = e
  e.TrapAurasStock = {[{}] = {id = 118, count = 1, critical = 2, town = 8, max = 10},
    [{}] = {id = 159, count = 30, critical = 4, town = 20, max = 25}, [{}] = {id = 858, count = 5, critical = 0, town = 0, max = math.huge},
    [{}] = {id = 999, count = 3, critical = 1, town = 6, max = 8}}
  local O = load('stock-overview', e)
  O.toggle()
  local panel = named.TrapAurasStockOverview
  assert(panel and panel.shown, 'a click opens it')
  local function cells(i) local c = panel.rows[i].cells; return c[1].label.text, c[2].label.text, c[3].label.text, c[4].label.text end
  -- those that alert first (Item 118 at its warning, Item 999 short of town), then the rest by name
  local order = {}
  for i = 1, 4 do order[i] = panel.rows[i].item end
  assert(table.concat(order, ',') == '118,999,159,858', 'alerts first: ' .. table.concat(order, ','))
  local have, warn, town, max = cells(1)
  assert(have == 1 and warn:find('ff4040', 1, true) and town:find('ffd000', 1, true) and max:find('80c0ff', 1, true), 'at the warning, short of town, below the max (blue)')
  have, warn, town, max = cells(3)
  assert(have == 30 and warn == '4' and town == '20' and max:find('ff4040', 1, true), 'stocked, and too many')
  _, warn, town, max = cells(4)
  assert(warn == 'off' and town == 'off' and max == 'off', 'lines turned off')
  assert(not panel.empty.shown, 'rows, so no empty note')
  local name = panel.rows[1].text
  assert(name.width and name.width >= 140 and name.wraps == false, 'a name has a fixed width and is cut short, not wrapped: ' .. tostring(name.width))
  -- hovering a line's number: the item, how many it takes to reach it, and with Shift what that costs
  local tip, totals, shift = {}, nil, false
  e.GameTooltip = {SetOwner = function() end, Show = function() end, Hide = function() end, NumLines = function() return 0 end,
    SetHyperlink = function(_, link) tip = {link}; totals = nil end, AddLine = function(_, text) tip[#tip + 1] = text end,
    AddDoubleLine = function(_, left) totals = left:match('^(%a+) |cffa0b4ffx(%d+)|r$') and (left:match('^%a+') .. 'x' .. left:match('x(%d+)')) end}
  e.IsShiftKeyDown = function() return shift end
  e.Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function() return 100 end}}}   -- an auction price, to be totalled
  local first = panel.rows[1].cells
  first[2].scripts.OnEnter(first[2])
  assert(tip[1]:find('item:118', 1, true) and tip[2] == '1 more to reach the out-of-town minimum' and totals == nil, 'Min out: 1 of 2, so 1 more; no prices without Shift: ' .. tostring(tip[2]))
  shift = true; first[3].scripts.OnEnter(first[3])
  assert(tip[2] == '7 more to reach the in-town minimum' and totals == 'Auctionx7', 'Min town, with Shift: the price of 7: ' .. tostring(totals))
  first[4].scripts.OnEnter(first[4])
  assert(tip[2] == '9 to the maximum' and totals == 'Auctionx9', 'Max: 9 to fill it')
  local over = panel.rows[3].cells
  totals = nil; over[4].scripts.OnEnter(over[4])
  assert(tip[2] == '5 over the maximum' and totals == nil, 'over the maximum: how many over, nothing to buy')
  assert(first[1].scripts.OnEnter == nil, 'Have takes no hover of its own')
  -- the filter: any part of the name, any case; nothing matching says so
  panel.search:SetText('ITEM 15'); panel.search.scripts.OnTextChanged(panel.search)
  assert(panel.rows[1].item == 159 and not panel.rows[2].shown, 'only Item 159 matches "ITEM 15"')
  panel.search:SetText('zzz'); panel.search.scripts.OnTextChanged(panel.search)
  assert(panel.empty.shown and panel.empty.text == 'Nothing matches.', 'nothing matches: the note says so')
  panel.search:SetText('rune'); panel.search.scripts.OnTextChanged(panel.search)
  panel.clear.scripts.OnClick(panel.clear)
  assert(panel.search.text == '' and panel.rows[4].shown, 'Clear empties the box: every row again')
  e.TrapAurasStock = {}; O.refresh()
  assert(panel.empty.shown and not panel.rows[1].shown, 'nothing recorded: the note, no rows')
  -- open, it redraws when a row changed for any reason (a recipe learned), not only on a bag change
  e.TrapAurasStock = {[{}] = {id = 118, count = 1, critical = 2, town = 8, max = 10}}
  e.TrapAurasStockVersion = (e.TrapAurasStockVersion or 0) + 1
  panel.scripts.OnUpdate(panel, 0.3)
  assert(panel.rows[1].item == 118 and not panel.rows[2].shown, 'redrawn on its own: ' .. tostring(panel.rows[2].shown))
  O.toggle()
  assert(not panel.shown, 'a second click closes it')
  O.toggle(); panel.close.scripts.OnClick(panel.close)
  assert(not panel.shown, 'and so does its close button')
  assert(e.UISpecialFrames[1] == 'TrapAurasStockOverview', 'Escape closes it')
  -- a changed setting (a tier, say) is shown once the reminders have recounted, without a bag change
  local later = {}
  local g = setmetatable({CreateFrame = function(_, name) local fr = frame(); if name then named[name] = fr end; return fr end,
    UIParent = frame(), UISpecialFrames = {}, C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = e.C_Item}, {__index = _G})
  sandbox(g)
  g.TrapAurasStock = {[{}] = {id = 118, count = 9, critical = 2, town = 8, max = 10}}
  local L = g.TrapAurasLibrary
  L.require('stock-overview').toggle()
  local live = named.TrapAurasStockOverview
  assert(live.rows[1].cells[3].label.text == '8', 'stocked to start with')
  g.TrapAurasStock = {[{}] = {id = 118, count = 9, critical = 2, town = 12, max = 15}}   -- what the reminder recounts
  L.require('settings').set('stock.healingPotions.tier', 'One tier lower', 'account')
  for _, fn in ipairs(later) do fn() end
  assert(live.rows[1].cells[3].label.text:find('12', 1, true) and live.rows[1].cells[3].label.text:find('ffd000', 1, true), 'refreshed after the change: ' .. tostring(live.rows[1].cells[3].label.text))
end

-- The bank counts: a reminder says how many wait in the bank, and the shopping list leaves them out.
do
  local banks, carried = {[118] = 5}, {[118] = 1}
  local e = setmetatable({C_Item = {GetItemCount = function(id, bank) return (carried[id] or 0) + (bank and banks[id] or 0) end,
    GetItemIconByID = function() return 1 end, GetItemNameByID = function() return 'x' end}, IsResting = function() return true end}, {__index = _G})
  local S = load('stock', e)
  local states = {}
  S.update(states, S.read({rate = 2, urgent = 1, supply = 4}), 1, true, 'Minor Healing Potion', 1, {itemId = 118})
  assert(states[''].banked == 5, 'the state says 5 in the bank: ' .. tostring(states[''].banked))
  local entry = (rawget(e, 'TrapAurasShort') or _G.TrapAurasShort)[states]
  assert(entry and entry.need == 7 and entry.banked == 5, 'the shared entry keeps its need, and says what is banked')
  -- an oil counts charges: 10 banked charges of a 5-charge oil are 2 oils
  e.C_Item.GetItemCount = function(id, bank, uses) assert(uses, 'charges'); return bank and 12 or 2 end
  S.update(states, S.read({rate = 2, urgent = 1, supply = 4}), 2, true, 'Wizard Oil', 1, {itemId = 20750, stack = 5})
  assert(states[''].banked == 2, 'in whole oils: ' .. tostring(states[''].banked))
end
-- A rogue's poisons: a buff for each hand that offers the poison chosen for it (else any you carry),
-- and a reminder for each hand, the off hand's quiet when both hands use the same poison.
do
  local P = load('poison-tiers', env)
  assert(table.concat(listed('poison'), ',') == table.concat(P.focus, ','), 'the dropdown is the module\'s list')
  assert(('Instant Poison II (30 min)'):find(P.tooltip) and ('Crippling Poison (30 min)'):find(P.tooltip)
    and not ('Minor Wizard Oil (30 min)'):find(P.tooltip) and not ('Poison Spit'):find(P.tooltip), 'the tooltip line of a poison on a weapon')
  -- a rogue is a class the pack has not been played as: that notice is told already
  local function told(g)
    local lib = g.TrapAurasLibrary.require
    for _, name in ipairs(lib('untested').names(lib('settings').who())) do lib('aura-settings').told()[name] = true end
  end
  for _, hand in ipairs({'Main Hand', 'Off Hand'}) do
    local bdef = built('Rogue - ' .. hand .. ' Poison')
    local lines, worn = {}, {}
    local bg = worldGame({}); bg.aura_env.id = bdef.id
    bg.GetInventoryItemID = function(_, slot) return worn[slot] end
    local reading
    bg.CreateFrame = function()
      return {SetOwner = function() end, ClearLines = function() end, NumLines = function() return #reading end,
        SetInventoryItem = function(_, _, slot) reading = lines[slot] or {} end}
    end
    bg.UIParent = {}
    bg.UnitClass = function() return 'Rogue', 'ROGUE' end
    setmetatable(bg, {__index = function(_, k)
      local n = k:match('^TrapAurasScanTipTextLeft(%d+)$')
      if n then return {GetText = function() return reading[tonumber(n)] end} end
      return _G[k]
    end})
    local macro = {}
    bg.aura_env.button = {SetAttribute = function(_, k, v) macro[k] = v end}
    local run, s = trigger(bdef, bg), {}
    local slot = hand == 'Main Hand' and 16 or 17
    counts, level, worn = {[6949] = 5, [3775] = 5}, 30, {[16] = 1, [17] = 2}
    run(s)
    told(bg)
    assert(s[''] and s[''].show and s[''].itemId == 6949 and macro['target-slot'] == slot and macro.item == 'item:6949', hand .. ': Instant Poison II onto its own hand')
    lines[slot] = {'Dagger', 'Crippling Poison (30 min)'}
    run(s)
    assert(s[''].show == false and macro.item == nil, hand .. ': a poison is on it already')
    lines[slot], worn[slot] = nil, nil
    run(s)
    assert(s[''].show == false, hand .. ': nothing in that hand')
    worn[slot] = 1
    bg.TrapAurasLibrary.require('settings').set(hand == 'Main Hand' and 'poison.mainHand' or 'poison.offHand', P.focus[3], 'account')
    clock = clock + 10; run(s)
    assert(s[''].show and s[''].itemId == 3775, hand .. ': the chosen Crippling Poison first')
    counts = {[6949] = 5}
    clock = clock + 10; run(s)
    assert(s[''].show and s[''].itemId == 6949, hand .. ': none carried, so another poison stands in')
    bg.TrapAurasLibrary.require('settings').set('poison.offer', false, 'account')
    clock = clock + 10; run(s)
    assert(s[''].show == false, hand .. ': offers turned off')
    bg.TrapAurasLibrary.require('settings').set('poison.offer', true, 'account')
    level = 19
    clock = clock + 10; run(s)
    assert(s[''].show == false, hand .. ': no poison before 20')
    level = 45
    bg.UnitClass = function() return 'Mage', 'MAGE' end
    clock = clock + 10; run(s)
    assert(s[''].show == false and macro.item == nil, hand .. ': no poison icon for a mage')
  end
  -- the reminders
  local mdef, md = built('Rogue - Main Hand Poisons')
  local odef, od = built('Rogue - Off Hand Poisons')
  local mg, og = worldGame(data.copy(md.config)), worldGame(data.copy(od.config))
  local mrun, orun, ms, os_ = trigger(mdef, mg), trigger(odef, og), {}, {}
  mg.UnitClass = function() return 'Rogue', 'ROGUE' end
  og.UnitClass = mg.UnitClass
  counts, level = {}, 30
  mrun(ms); orun(os_)
  told(mg); told(og)
  assert(ms[''] and ms[''].show and ms[''].name == 'Instant Poison II', 'none carried: remind')
  assert(not (os_[''] and os_[''].show), 'the same poison in both hands: only the main hand reminds')
  og.TrapAurasLibrary.require('settings').set('poison.offHand', P.focus[2], 'account')
  clock = clock + 10; orun(os_)
  assert(os_[''] and os_[''].show and os_[''].name == 'Deadly Poison', 'Deadly Poison in the off hand: its own reminder')
  -- a mage at 45 is reminded of no poison, and nothing of it reaches the shopping and leaving-town lists
  mg.UnitClass = function() return 'Mage', 'MAGE' end
  og.UnitClass = mg.UnitClass
  level = 45
  clock = clock + 10; mrun(ms); orun(os_)
  assert(not (ms[''] and ms[''].show) and not (os_[''] and os_[''].show), 'no poison reminder for a mage')
  assert(mg.TrapAurasShort[ms] == nil and og.TrapAurasShort[os_] == nil, 'a mage is not short of poisons')
end
-- A hunter's ammo: arrows for a bow or crossbow, bullets for a gun, nothing without either.
do
  local def, d = built('Hunter - Ammo')
  local g = worldGame(data.copy(d.config)); g.aura_env.id = d.id
  local ranged
  g.GetInventoryItemID = function(_, slot) return slot == 18 and ranged or nil end
  g.C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 2, id end   -- the id is the subclass
  local run, s = trigger(def, g), {}
  counts, level = {}, 30
  ranged = 2; run(s)
  assert(s[''] and s[''].show and s[''].name == 'Razor Arrow', 'a bow: arrows')
  ranged = 18; clock = clock + 10; run(s)
  assert(s[''].show and s[''].name == 'Razor Arrow', 'a crossbow: arrows')
  ranged = 3; clock = clock + 10; run(s)
  assert(s[''].show and s[''].name == 'Solid Shot', 'a gun: bullets')
  counts[3033] = 2000; clock = clock + 10; run(s)
  assert(s[''].show == false, 'plenty of bullets')
  for _, other in ipairs({16, 19}) do                                -- thrown, wand
    ranged = other; clock = clock + 10; run(s)
    assert(not s[''].show, 'a thrown weapon or wand takes no ammo: ' .. other)
  end
  ranged = nil; clock = clock + 10; run(s)
  assert(not s[''].show, 'no ranged weapon')
end
-- Weapon stones: a sharpening stone for a bladed weapon, a weightstone for a blunt one, by the weapon
-- in your hands; the buff puts one on a hand with nothing temporary on it.
do
  local def, d = built('General - Weapon Stones')
  local g = worldGame(data.copy(d.config)); g.aura_env.id = d.id
  local main, off
  g.GetInventoryItemID = function(_, slot) return slot == 16 and main or slot == 17 and off or nil end
  g.UnitClass = function() return 'Warrior', 'WARRIOR' end           -- the reminder starts on for a warrior
  g.C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 2, id end   -- the id is the subclass
  local run, s = trigger(def, g), {}
  counts, level = {}, 30
  main = 7; run(s)
  assert(s[''] and s[''].show and s[''].name == 'Solid Sharpening Stone', 'a sword: sharpening stones')
  main = 4; clock = clock + 10; run(s)
  assert(s[''].show and s[''].name == 'Solid Weightstone', 'a mace: weightstones')
  counts[7965] = 40; clock = clock + 10; run(s)
  assert(s[''].show == false, 'plenty of weightstones')
  main, off = 13, 15; clock = clock + 10; run(s)
  assert(s[''].show and s[''].name == 'Solid Sharpening Stone', 'a fist weapon takes none: the off hand dagger decides')
  main, off = 20, nil; clock = clock + 10; run(s)
  assert(not s[''].show, 'a fishing pole takes no stone')
  level, main, counts = 50, 10, {}; clock = clock + 10; run(s)
  assert(s[''].show and s[''].name == 'Elemental Sharpening Stone', 'Elemental tops both lines')
  -- the buff
  local bdef = built('General - Stone')
  local bg = worldGame({}); bg.aura_env.id = bdef.id
  bg.GetInventoryItemID = g.GetInventoryItemID
  bg.C_Item.GetItemInfoInstant = g.C_Item.GetItemInfoInstant
  local lines, reading = {}, nil
  bg.CreateFrame = function()
    return {SetOwner = function() end, ClearLines = function() end,
      SetInventoryItem = function(_, _, slot) reading = lines[slot] or {} end, NumLines = function() return #reading end}
  end
  bg.UIParent = {}
  setmetatable(bg, {__index = function(_, k)
    local n = k:match('^TrapAurasScanTipTextLeft(%d+)$')
    if n then return {GetText = function() return reading[tonumber(n)] end} end
    return _G[k]
  end})
  local macro = {}
  bg.aura_env.button = {SetAttribute = function(_, k, v) macro[k] = v end}
  local brun, b = trigger(bdef, bg), {}
  counts, level, main, off = {[7964] = 3, [3241] = 2}, 30, 7, 4
  brun(b)
  assert(b[''] and b[''].show and b[''].itemId == 7964 and macro.item == 'item:7964' and macro['target-slot'] == 16, 'a bare sword: the sharpening stone')
  lines[16] = {'Sword', 'Sharpened (+6 Damage) (30 min)'}
  clock = clock + 10; brun(b)
  assert(b[''].show and b[''].itemId == 3241 and macro['target-slot'] == 17, 'then the bare off hand mace: a weightstone')
  lines[17] = {'Mace', 'Instant Poison (30 min)'}
  clock = clock + 10; brun(b)
  assert(b[''].show == false and macro.item == nil, 'a poison is not replaced')
  lines, counts = {}, {}
  clock = clock + 10; brun(b)
  assert(b[''].show == false, 'no stone carried')
end
-- Hunter - Pet: call a missing pet, revive a dead one; nothing while mounted or flying.
do
  local def = built('Hunter - Pet')
  local g = worldGame({}); g.aura_env.id = def.id
  local pet, mounted, taxi, macro = 'out', false, false, {}
  g.aura_env.button = {SetAttribute = function(_, k, v) macro[k] = v end}
  g.UnitExists = function() return pet ~= 'none' end
  g.UnitIsDead = function() return pet == 'dead' end
  g.IsMounted = function() return mounted end
  g.UnitOnTaxi = function() return taxi end
  local run, s = trigger(def, g), {}
  run(s)
  assert(not (s[''] and s[''].show) and macro.macrotext == nil, 'the pet is out')
  pet = 'none'; run(s)
  assert(s[''] and s[''].show and s[''].name == 'Call' and macro.macrotext == '/cast Call Pet', 'no pet: call it')
  pet = 'dead'; run(s)
  assert(s[''].show and s[''].name == 'Revive' and macro.macrotext == '/cast Revive Pet', 'a dead pet: revive it')
  mounted = true; run(s)
  assert(s[''].show == false and macro.macrotext == nil, 'not while mounted')
  mounted, taxi, pet = false, true, 'none'; run(s)
  assert(s[''].show == false, 'not on a flight path')
end
-- Profession tools: like the mining pick, one tool that only those with the profession see.
do
  for _, c in ipairs({{'Skinning - Skinning Knife', 'Skinning', 7005, 12709}, {'Fishing - Fishing Pole', 'Fishing', 6256, 19970}}) do
    local id, prof, tool, better = c[1], c[2], c[3], c[4]
    local def, d = built(id)
    local function run(setup, config)
      local g = worldGame(config or data.copy(d.config))
      g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
      local trig = trigger(def, g)
      counts, known, level, clock = {}, {}, 60, clock + 10
      setup()
      local states = {}
      trig(states)
      return states[''] and states[''].show and states[''] or nil
    end
    skillList = {{prof == 'Mining' and 'Cooking' or 'Mining', false, 100}}
    assert(not run(function() end, {enabled = true}), id .. ': without the profession, never, even turned on')
    skillList = {{prof, false, 0}}
    assert(not run(function() end, {enabled = true}), id .. ': rank 0 is not having it')
    skillList = {{prof, false, 1}}
    if prof == 'Fishing' then assert(not run(function() end), id .. ': off by default, since many with Fishing never fish') end
    local on = {enabled = true}
    local st = run(function() end, on)
    assert(st and st.stacks == 0, id .. ': with the profession and no tool, a reminder')
    assert(st.note:find('Carry one out of town', 1, true), id .. ': the tooltip says why')
    assert(not run(function() counts[tool] = 1 end, on), id .. ': one is enough')
    if better then assert(not run(function() counts[better] = 1 end, on), id .. ': a better tool counts') end
  end
  -- Tools used only in town: shown outside town while you carry one (red, to bank or sell), never in town.
  for _, c in ipairs({{'Blacksmithing - Blacksmith Hammer', 'Blacksmithing', 5956}, {'Engineering - Arclight Spanner', 'Engineering', 6219},
      {'Engineering - Gyromatic Micro-Adjustor', 'Engineering', 10498}}) do
    local id, prof, tool = c[1], c[2], c[3]
    local def, d = built(id)
    local function run(carried, resting)
      local g = worldGame(data.copy(d.config))
      g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
      g.IsResting = function() return resting end
      local trig = trigger(def, g)
      counts, known, level, clock = {[tool] = carried}, {}, 60, clock + 10
      local states = {}
      trig(states)
      return states[''] and states[''].show and states[''] or nil
    end
    skillList = {{prof, false, 100}}
    local st = run(1, false)
    assert(st and st.over and st.note:find('bank it', 1, true), id .. ': carried outside town, red, with a word on why')
    assert(not run(0, false), id .. ': none carried, nothing')
    assert(not run(1, true), id .. ': in town, where you craft with it, nothing')
  end
  skillList = {{'Engineering', false, 100}}
  local def, d = built('Blacksmithing - Blacksmith Hammer')
  local g = worldGame(data.copy(d.config))
  g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
  local trig, states = trigger(def, g), {}
  counts, known, level, clock = {[5956] = 1}, {}, 60, clock + 10
  trig(states)
  assert(states[''] and states[''].show, 'an engineer uses the hammer too')
  -- Thieves' Tools: Lockpicking is no profession, so the load (a rogue who knows Pick Lock) decides.
  def, d = built("Rogue - Thieves' Tools")
  assert(d.load.use_class and d.load.class.single == 'ROGUE' and d.load.use_spellknown and d.load.spellknown == 1804, 'a rogue with Pick Lock')
  skillList = {}
  g = worldGame({enabled = true})
  g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
  trig, states = trigger(def, g), {}
  counts, known, level, clock = {}, {}, 60, clock + 10
  trig(states)
  assert(states[''] and states[''].show and states[''].note:find('pick locks', 1, true), 'none carried: a reminder, without any profession')
  counts[5060], clock, states = 1, clock + 10, {}
  trig(states)
  assert(not (states[''] and states[''].show), 'one is enough')
  -- Runed Rod: the best rod your Enchanting skill needs, and only that one.
  def = built('Enchanting - Runed Rod')
  local function rod(rank, carried)
    skillList = {{'Enchanting', false, rank}}
    g = worldGame({enabled = true})
    g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
    trig, states = trigger(def, g), {}
    counts, known, level, clock = carried, {}, 60, clock + 10
    trig(states)
    return states[''] and states[''].show and states[''] or nil
  end
  local st = rod(1, {})
  assert(st and st.itemId == 6218, 'a new enchanter: the Runed Copper Rod')
  assert(not rod(1, {[6218] = 1}), 'carried: nothing')
  st = rod(160, {[6218] = 1, [6339] = 1})
  assert(st and st.itemId == 11130 and st.stacks == 0, 'at 160 the Golden Rod, whatever lower rods you carry')
  assert(not rod(160, {[11130] = 1}), 'the Golden Rod carried: nothing')
  assert(rod(300, {[11145] = 1}).itemId == 16207, 'at 285 and above the Arcanite Rod')
  assert(not rod(0, {}), 'no Enchanting: nothing')
  assert(defaults('Enchanting - Runed Rod').enabled == false, 'off by default for one who is no enchanter')
end
-- Fishing lures: tiers by the Fishing skill, only while you have a pole with you.
do
  local def, d = built('Fishing - Lures')
  local pole
  local function run(rank, setup)
    skillList = {{'Fishing', false, rank}}
    local g = worldGame(data.copy(d.config)); g.aura_env.id = d.id
    g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
    g.GetInventoryItemID = function(_, slot) return slot == 16 and pole or nil end
    local trig = trigger(def, g)
    counts, known, level, clock, pole = {[6256] = 1}, {}, 47, clock + 10, nil
    if setup then setup() end
    local states = {}
    trig(states)
    return states[''] and states[''].show and states[''] or nil
  end
  assert(not run(0), 'without Fishing, nothing')
  assert(not run(150, function() counts = {} end), 'no pole with you: nothing')
  local st = run(150)
  assert(st and st.stacks == 0 and st.name == 'Aquadynamic Fish Attractor', 'skill 150, a pole in the bags and no lure: the best tier')
  assert(st.note:find('> Aquadynamic Fish Attractor (skill 100): +100 Fishing, 5 min', 1, true), st.note)
  assert(run(150, function() counts = {}; pole = 19970 end), 'a pole in the hand counts as carried')
  assert(run(60).name == 'Nightcrawlers', 'skill 60: Nightcrawlers')
  assert(run(10).name == 'Shiny Bauble', 'skill 10: the Shiny Bauble')
  assert(not run(150, function() counts[6533] = 12 end), 'plenty of lures: nothing')
  assert(not run(110, function() counts[6532] = 6; counts[7307] = 6 end), 'the +75 lures, a tier below, count for a while (grace)')
  assert(run(150, function() counts[6532] = 6; counts[7307] = 6 end), 'then no longer')
end
-- The lure buff: the best lure you carry, onto the equipped fishing pole while it has none.
do
  local def = built('Fishing - Lure')
  local pole, enchanted = 6256, false
  local g = worldGame({}); g.aura_env.id = def.id
  g.GetProfessions, g.GetProfessionInfo = sk.GetProfessions, sk.GetProfessionInfo
  g.GetInventoryItemID = function(_, slot) return slot == 16 and pole or nil end
  g.GetWeaponEnchantInfo = function() return enchanted, enchanted and 600000 or nil end
  local run = trigger(def, g)
  local function show(setup)
    skillList = {{'Fishing', false, 150}}
    counts, known, level, clock, attrs = {[6530] = 3, [6533] = 1}, {}, 47, clock + 10, {}
    pole, enchanted = 6256, false
    if setup then setup() end
    local s = {}
    run(s)
    return s[''] and s[''].show and s[''] or nil
  end
  local s = show()
  assert(s and s.itemId == 6533, 'the best lure you carry')
  assert(attrs.item == 'item:6533' and attrs['target-slot'] == 16, 'onto the main hand, where the pole is')
  assert(show(function() skillList = {{'Fishing', false, 60}} end).itemId == 6530, 'one your skill can use')
  assert(not show(function() enchanted = true end) and attrs.item == nil, 'a lure is on the pole already')
  assert(not show(function() pole = 5000 end), 'no fishing pole in hand')
  assert(not show(function() counts = {} end), 'no lure carried')
  assert(not show(function() skillList = {} end), 'no Fishing')
end
-- Every setting is listed in the window: a section, a heading, a label and what it does; no key twice;
-- each aura that reads one reads it once, by one name.
do
  local seen, byAura = {}, {}
  for _, s in ipairs(load('setting-list')) do
    assert(not seen[s.key], 'twice: ' .. s.key)
    seen[s.key] = true
    assert(s.section and s.group and s.name and s.desc and type(s.default) == 'function', s.key .. ': section, group, name, desc, default')
    for _, id in ipairs(s.auras or {}) do
      assert(auras.ids[id], s.key .. ': no aura named ' .. id)
      byAura[id] = byAura[id] or {}
      assert(s.leaf and not byAura[id][s.leaf], id .. ': two settings named ' .. tostring(s.leaf))
      byAura[id][s.leaf] = true
    end
  end
  -- every aura that reads its own settings has some (Stat Food reads Buff Food's, by name)
  for _, e in ipairs(auras.entries) do
    local text = ''
    for _, f in ipairs({'action-init', 'trigger-1/custom', 'trigger-3/custom'}) do
      local h = io.open(e.dir .. '/code/' .. f .. '.lua')
      if h then text = text .. h:read('*a'); h:close() end
    end
    if not e.ref and (text:find('aura-settings").config(aura_env.id)', 1, true) or text:find('aura-settings").config(env.id)', 1, true)) then
      assert(byAura[e.data.id], e.data.id .. ' reads settings it has none of')
    end
  end
end

-- Pet reminder: with "Summon pets with no bonus" off it only shows when you carry a familiar scroll.
do
  local def = built('General - Pet')
  local summoned, scrolls = '', {}
  -- A game with the setting pet.plain on (its default) or off.
  local function withPlain(on)
    local g = worldGame({}); g.aura_env.id = def.id
    local S = g.TrapAurasLibrary.require('settings')
    assert(select(1, S.get('pet.plain')) == true and select(2, S.get('pet.plain')) == 'default', 'on by default')
    if not on then S.set('pet.plain', false, 'character') end
    return g
  end
  local function shown(on)
    local g = withPlain(on)
    g.C_UnitAuras = {GetPlayerAuraBySpellID = function() return nil end}
    g.C_Item.GetItemCount = function(id) return scrolls[id] or 0 end
    g.C_PetJournal = {GetSummonedPetGUID = function() return summoned end}
    return setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()()
  end
  assert(shown(true) == true, 'no scroll, no pet out: remind (pets with no bonus on)')
  local off = false
  assert(shown(off) == false, 'nothing with a bonus to summon: nothing to remind')
  scrolls[277483] = 1
  assert(shown(off) == true, 'a familiar scroll is always worth a reminder')
  -- A pet is already out (it gives no bonus): a familiar scroll in the bags still shows the reminder.
  summoned = 'Pet-0-1234'
  assert(shown(true) == true, 'a pet with no bonus is out but a scroll would give one')
  assert(shown(off) == true)
  scrolls = {}
  assert(shown(true) == false, 'a pet is out and no scroll: nothing to remind')
  -- In town (resting): a reminder for a plain pet only, never for the scroll, and none at all with
  -- "Summon pets with no bonus" off.
  local function inTown(on)
    local g = withPlain(on)
    g.IsResting = function() return true end
    g.C_UnitAuras = {GetPlayerAuraBySpellID = function() return nil end}
    g.C_Item.GetItemCount = function(id) return scrolls[id] or 0 end
    g.C_PetJournal = {GetSummonedPetGUID = function() return summoned end}
    return setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()()
  end
  summoned, scrolls = '', {}
  assert(inTown(true) == true, 'resting with no pet out: remind to summon one')
  assert(inTown(off) == false, 'resting with pets with no bonus off: nothing')
  scrolls[277483] = 1
  assert(inTown(off) == false, 'a scroll is not a reason to remind in town')
  summoned = 'Pet-0-1234'
  assert(inTown(true) == false, 'resting with a pet out: nothing, scroll or not')
  assert(#def.triggers == 2 and def.triggers[2].trigger.events == 'TRAP_CHILL TRAP_LIBRARY', 'no "not resting" trigger any more (only the pet and the chill switch)')
end

-- Arcane Intellect: wanted when it is missing, a lower rank than the best you have learned, or running out.
do
  local def = built('Mage - Arcane Intellect')
  assert(def.triggers[1].trigger.custom_type == 'stateupdate' and def.triggers[2].trigger.events == 'PLAYER_UPDATE_RESTING UNIT_AURA:player TRAP_LIBRARY', 'the out-of-town condition stays')
  assert(def.triggers[1].trigger.events:find(' TRAP_BUFF_EARLY ', 1, true), 'looks again when the buff starts to run out')
  local up, byName = {}, false
  local function wanted(setup)
    local g = worldGame({}); g.aura_env.id = def.id
    g.C_UnitAuras = {GetPlayerAuraBySpellID = function(id) return up[id] and (type(up[id]) == 'table' and up[id] or {}) or nil end}
    g.UnitAura = function(unit, i) if byName and i == 1 then return 'Arcane Intellect' end end
    g.C_Spell = {GetSpellTexture = function(id) return 'tex' .. id end}
    known, up, byName = {}, {}, false
    setup()
    local states = {}
    setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()(states)
    return states[''] and states[''].show and states[''] or nil
  end
  assert(not wanted(function() end), 'no rank learned: nothing to cast')
  local st = wanted(function() known[1459], known[1460], known[1461] = true, true, true end)
  assert(st and st.spellId == 1461 and st.icon == 'tex1461', 'missing: remind with the best rank')
  assert(wanted(function() known[1459], known[1460], known[1461] = true, true, true; up[1459] = true end), 'rank 1 is up, rank 3 is learned: cast it again')
  assert(not wanted(function() known[1459], known[1460], known[1461] = true, true, true; up[1461] = true end), 'the best rank is up')
  assert(not wanted(function() known[1459], known[1460] = true, true; up[1460] = true end), 'the best rank you have is up')
  assert(not wanted(function() known[1459], known[1460], known[1461] = true, true, true; byName = true end), 'some Arcane Intellect is up and no rank is recognised: do not nag')
  clock = 1000
  assert(wanted(function() known[1459], known[1460], known[1461] = true, true, true; up[1461] = {duration = 1800, expirationTime = 1050} end),
    'the best rank is up with 50 s of 30 minutes left: running out, cast it again')
  assert(not wanted(function() known[1459], known[1460], known[1461] = true, true, true; up[1461] = {duration = 1800, expirationTime = 1100} end),
    '100 s left: not yet')
end

-- Buffs that remind early: every trigger that asks whether a buff is running out (or offers an item
-- whose bonus is) lists TRAP_BUFF_EARLY, the event its timer sends; these are the ones, each class
-- buff of shared:buff-wanted has its names in buff-wanted (of shared:class-buff, in class-buffs), and
-- the rest stay as they were.
do
  local early = {'Druid - Mark of the Wild', 'Druid - Thorns', 'Hunter - Trueshot Aura', 'Priest - Power Word: Fortitude',
    'Priest - Inner Fire', 'Shaman - Lightning Shield', 'Warlock - Demon Armor', 'General - Stat Food',
    'Mage - Arcane Intellect', 'Mage - Armor', 'General - Flask', 'General - Elixir 1', 'General - Elixir 2',
    'General - Elixir 3', 'General - Elixir 4', 'General - Scroll 1', 'General - Scroll 2', 'General - Scroll 3',
    'General - Scroll 4', 'Hunter - Aspect', 'Paladin - Blessing', 'Paladin - Aura', 'Druid - Omen of Clarity',
    'Priest - Shadowform', 'Priest - Touch of Weakness', 'Priest - Shadowguard', 'Paladin - Righteous Fury'}
  local expect, found = {}, {}
  for _, id in ipairs(early) do expect[id] = true end
  local P = worldGame({}).TrapAurasLibrary.require('buff-wanted')
  local CB = worldGame({}).TrapAurasLibrary.require('class-buffs')
  for _, e in ipairs(auras.entries) do
    if not e.ref then
      local def = built(e.data.id)
      for i, t in ipairs(def.triggers or {}) do
        local code = type(t.trigger and t.trigger.custom) == 'string' and t.trigger.custom or ''
        -- a class buff of class-buffs asks there, but a weapon imbue is not a buff that runs out
        local classBuff = code:find('require("class-buffs").wanted(aura_env.id', 1, true)
        if classBuff then assert(CB.buffs[def.id], def.id .. ': not in class-buffs') end
        if code:find('runningOut', 1, true) or code:find('.wanted(aura_env.id)', 1, true) or code:find('bonusUp', 1, true)
            or code:find('lines.offers', 1, true) or classBuff and not CB.buffs[def.id].weapon then
          found[def.id] = true
          assert((' ' .. t.trigger.events .. ' '):find(' TRAP_BUFF_EARLY ', 1, true), def.id .. ': trigger ' .. i .. ' does not list TRAP_BUFF_EARLY')
          if code:find('.wanted(aura_env.id)', 1, true) then
            assert(t.trigger.type == 'custom' and t.trigger.custom_type == 'status' and i == 1, def.id .. ': the buff trigger is the first')
            assert(type(P.wanted(def.id)) == 'boolean', def.id .. ': its buffs are in buff-wanted')
          end
        end
      end
    end
  end
  for id in pairs(expect) do assert(found[id], id .. ': reminds early') end
  for id in pairs(found) do assert(expect[id], id .. ': reminds early, not in the list') end
end

-- Names say who an aura is for, and its load conditions agree: "Mage - " loads for mages only,
-- "Undead - " for the undead race only, "General - " for anyone. "Engineering - " and "Mining - "
-- are for anyone with that profession (their own triggers hide them without it; there is no load
-- condition for a profession). "Trap - " is the pack's own machinery (the library), for anyone. The
-- root group is "Trap".
do
  local roots = 0
  for _, e in ipairs(auras.entries) do
    if not e.ref then
      local d, load = e.data, e.data.load or {}
      if d.regionType == 'group' or d.regionType == 'dynamicgroup' then
        if not e.parent then roots = roots + 1; assert(d.id == 'Trap', 'the root group is Trap, not ' .. d.id) end
      else
        -- A class's or a race's aura is named for it and loads only for it; the rest are General,
        -- Trap, or a profession's.
        local CLASS = {Mage = 'MAGE', Priest = 'PRIEST', Rogue = 'ROGUE', Warrior = 'WARRIOR', Warlock = 'WARLOCK', Hunter = 'HUNTER', Druid = 'DRUID', Paladin = 'PALADIN', Shaman = 'SHAMAN'}
        local RACE = {Undead = 'Scourge', Troll = 'Troll', Tauren = 'Tauren', Dwarf = 'Dwarf', Gnome = 'Gnome', ['Night Elf'] = 'NightElf', Human = 'Human', Orc = 'Orc'}
        local PROFESSION = {Engineering = true, Mining = true, Herbalism = true, Skinning = true, Blacksmithing = true, Fishing = true, Enchanting = true}
        local kind = d.id:match('^(.-) %- %S')
        assert(kind == 'General' or kind == 'Trap' or PROFESSION[kind] or CLASS[kind] or RACE[kind],
          d.id .. ': name must start with a class, a race, "General - ", a profession, or "Trap - "')
        local class = load.use_class == true and load.class and load.class.single
        local race = load.use_race == true and load.race and load.race.single
        assert(class == (CLASS[kind] or nil) or (CLASS[kind] == nil and not class), d.id .. ': the class load condition must match the name')
        assert(race == (RACE[kind] or nil) or (RACE[kind] == nil and not race), d.id .. ': the race load condition must match the name')
      end
    end
  end
  assert(roots == 1)
end

-- Bandages: the recipe is looked up once (and again when spells or the First Aid window change), and a
-- click crafts what the trigger worked out: enough to reach the maximum while below the town stock.
do
  local def, d = built('General - Bandages')
  local scripts, asked, crafted, mouse = {}, 0, nil, nil
  local btn = setmetatable({SetScript = function(_, n, f) scripts[n] = f end, EnableMouse = function(_, on) mouse = on end},
    {__index = function() return function() end end})
  local g = worldGame(data.copy(d.config)); g.aura_env.id = d.id
  g.CreateFrame = function() return btn end
  g.aura_env.region = setmetatable({GetFrameLevel = function() return 1 end}, {__index = function() return function() end end})
  g.aura_env.button = nil
  g.C_TradeSkillUI = {
    GetRecipeInfo = function(spell) asked = asked + 1; return {learned = spell == 3276 or spell == 3275} end,
    OpenTradeSkill = function() end,
    CraftRecipe = function(spell, n) crafted = {spell, n} end,
  }
  g.C_Item.GetItemInfo = function() return 'x', 'l', 1, 1, 1, 't', 's', 20 end       -- a stack of 20
  local firstAid = 60
  g.GetProfessions = function() return nil, nil, nil, nil, 1 end
  g.GetProfessionInfo = function() return 'First Aid', nil, firstAid, 300, nil, nil, 129 end
  setfenv(data.compile(def.actions.init.custom, 'init'), g)()
  local run = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'trigger'), g)()
  local cfg = defaults(d.id)
  local town = math.ceil(cfg.rate * cfg.supply)
  local max = math.ceil(town / 20) * 20
  counts, level = {[2581] = 4}, 60
  local states = {}
  run(states, 'PLAYER_ENTERING_WORLD')
  assert(g.aura_env.bandageID == 2581 and asked > 0, 'the best learned recipe: Heavy Linen')
  assert(g.aura_env.bandageNeed == max - 4 and mouse == true, 'below the town stock: a click fills up to the maximum')
  local before = asked
  for _ = 1, 10 do run(states, 'BAG_UPDATE_DELAYED') end
  assert(asked == before, 'bag changes do not ask about recipes again')
  run(states, 'SPELLS_CHANGED')
  assert(asked > before, 'a spell change does')
  local menu = 0
  g.aura_env.region.trapRightClick = function() menu = menu + 1 end
  scripts.OnClick(btn, 'RightButton')
  assert(menu == 1 and crafted == nil, 'a right-click opens the tier menu, and crafts nothing')
  scripts.OnClick(btn, 'LeftButton')
  assert(crafted and crafted[1] == 3276 and crafted[2] == max - 4, 'the click crafts that many')
  counts[2581], crafted = town, nil
  run(states, 'BAG_UPDATE_DELAYED')
  scripts.OnClick(btn, 'LeftButton')
  assert(g.aura_env.bandageNeed == 0 and crafted == nil and mouse == false, 'stocked: nothing to craft')
  -- tiers: the tooltip lists them, the best is capped at the best recipe learned, and before the First
  -- Aid window has opened the skill alone decides
  assert(states[''].itemId == 2581 and states[''].note and states[''].note:find('Heavy Runecloth Bandage', 1, true), 'the tiers in the tooltip')
  firstAid = 225
  run(states, 'SKILL_LINES_CHANGED')
  assert(states[''].itemId == 2581, 'skill 225 but Heavy Linen the best recipe learned: Heavy Linen asked for, not an untrained one')
  g.aura_env.bandageID = nil
  g.C_TradeSkillUI.GetRecipeInfo = function() return nil end
  run(states, 'SKILL_LINES_CHANGED')
  assert(states[''].itemId == 14530 and g.aura_env.bandageNeed == 0, 'no recipe list yet: the best the skill can use, and no crafting')
  firstAid = 0
  run(states, 'SKILL_LINES_CHANGED')
  assert(not states[''].show, 'no First Aid: no bandage reminder')
  assert(defaults(d.id).tier == 1 and defaults(d.id).grace, 'Tier to stock and grace, like any tiered reminder')
  -- the init action no longer carries the stock libraries
  local release = bundle.build(auras.dirs and (function() for _, e in ipairs(auras.entries) do if not e.ref and e.data.id == 'General - Bandages' then return e end end end)(), modules, false, true)
  assert(not release.actions.init.custom:find('restock', 1, true), 'the init action brings no libraries')
end

-- An aura's Custom Options tab holds only the card; its settings are in lib/setting-list.lua, and it
-- has no options or config of its own.
for _, e in ipairs(auras.entries) do
  assert(e.ref or next(e.data.config or {}) == nil, e.data.id .. ': a setting belongs in lib/setting-list.lua, not in config')
  for i, top in ipairs(not e.ref and e.data.authorOptions or {}) do
    -- The card comes first: the pack's name, version and author and where it lives, the same text on every aura (so the
    -- merged view shows it once), and its version is the modules' version.
    if i == 1 then
      assert(top.type == 'description' and top.text == '|cff69ccf0TrapAuras|r' and top.fontSize == 'large', e.data.id .. ': the card\'s title is the first option')
    elseif i == 2 then
      assert(modules.stock.version == data.version() and data.read(e.path):find('text = version("|cff9d9d9d%s   by|r trap0xCC")', 1, true), e.data.id .. ': the version is not typed here, it comes from the VERSION file')
      assert(top.type == 'description' and top.text == '|cff9d9d9d' .. data.version_text() .. '   by|r trap0xCC' and top.fontSize == 'small', e.data.id .. ': then its version and author line')
    end
    if i == 3 then assert(top.type == 'description' and top.text == '|cff9d9d9dgithub.com/trap0xcc/auras|r' and top.fontSize == 'small', e.data.id .. ': then where the pack lives') end
    if i == 4 then assert(top.type == 'description' and top.text == '|cff9d9d9dSettings: the Trap button on the minimap, or a macro with /click TrapAurasSettings|r', e.data.id .. ': then where the settings are') end
    assert(i <= 4, e.data.id .. ': only the card (a setting belongs in lib/setting-list.lua)')
  end
end

-- Hiding: an event starts it for some minutes, combat or the clock ends it, and every other
-- aura has a last trigger that is false while it lasts (and true when the flag was never set).
do
  local def = built('General - Hiding')
  local now, later, sent = 100, {}, {}
  local fighting = false
  local place
  local env = sandbox(setmetatable({
    GetTime = function() return now end,
    C_Timer = {After = function(delay, fn) later[#later + 1] = {now + delay, fn} end},
    WeakAuras = {ScanEvents = function(event) sent[#sent + 1] = event end},
    tonumber = tonumber, pairs = pairs, InCombatLockdown = function() return fighting end,
    IsInInstance = function() return place ~= nil, place or 'none' end,
  }, {__index = _G}))
  env._G = env
  local chill = setfenv(data.compile('return ' .. def.triggers[1].trigger.custom, 'chill'), env)()
  -- the typed form: /click DaddyChill 10 clicks a named button, whose "mouse button" is the minutes
  local made, click = {}, nil
  env.UIParent = {}
  env.CreateFrame = function(kind, name, parent) made[#made + 1] = {kind, name, parent}; return {SetScript = function(_, script, fn) if script == 'OnClick' then click = fn end end} end
  env.aura_env = {id = 'Engineering - Bombs', region = {EnableMouse = function() end, SetScript = function() end}}
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local sliders = {}
  env.TrapAurasLibrary.require('settings-window').slider = function(m, text, fn) sliders[#sliders + 1] = {m, text, fn} end
  assert(def.actions.init.do_custom and made[1][1] == 'Button' and made[1][2] == 'DaddyChill' and made[1][3] == env.UIParent)
  local got = {}
  env.WeakAuras.ScanEvents = function(event, minutes) got = {event, minutes} end
  click(nil, '10'); assert(got[1] == 'DADDYCHILL' and got[2] == 10)
  click(nil, 'LeftButton'); assert(got[1] == 'DADDYCHILL' and got[2] == nil, 'no number: the default')
  env.WeakAuras.ScanEvents = function(event) sent[#sent + 1] = event end
  assert(def.triggers[1].trigger.events == 'PLAYER_ENTERING_WORLD PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED MODIFIER_STATE_CHANGED ZONE_CHANGED_NEW_AREA DADDYCHILL DADDYCHILL_TIME TRAP_CHILL TRAP_LIBRARY' and not def.load.use_combat)
  local n = 0
  -- One spelling per set of events: two triggers that listen for the same events list them in the
  -- same order (the order means nothing to the game, and equal text is smaller in an export).
  local spelled = {}
  for _, e in ipairs(auras.entries) do
    for _, t in ipairs(not e.ref and e.data.triggers or {}) do
      local words = {}
      for word in (t.trigger.events or ''):gmatch('%S+') do words[#words + 1] = word end
      table.sort(words)
      local key = table.concat(words, ' ')
      spelled[key] = spelled[key] or t.trigger.events or ''
      assert(spelled[key] == (t.trigger.events or ''), e.data.id .. ': events in another order than elsewhere: ' .. tostring(spelled[key]))
    end
  end
  for _, e in ipairs(auras.entries) do
    local kind = e.path:match('/trap/([%w-]+)/[^/]+/aura%.lua$')
    if not e.ref and kind and e.data.id ~= 'General - Hiding' then
      local b = bundle.build(e, modules, false)
      local last = b.triggers[#b.triggers].trigger
      assert(last.events == 'TRAP_CHILL TRAP_LIBRARY' and last.custom_type == 'status' and b.triggers.disjunctive == 'all', e.data.id .. ': the last trigger is "not chilling", and all triggers are needed')
      assert(#last.custom < 1500 and not last.custom:find('TrapAuras:bundle', 1, true), e.data.id .. ': the chill trigger carries no library code')
      n = n + 1
    end
  end
  -- every aura but the groups, the library and Hiding itself
  local every = 0
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.path:match('/trap/[%w-]+/[^/]+/aura%.lua$') and e.data.id ~= 'General - Hiding' then every = every + 1 end
  end
  assert(n == every and n > 100, n .. ' of ' .. every)
  local _, anyData = built('Engineering - Bombs')
  local reader = setfenv(data.compile('return ' .. bundle.build((function()
    for _, e in ipairs(auras.entries) do if not e.ref and e.data.id == 'Engineering - Bombs' then return e end end
  end)(), modules, false).triggers[#anyData.triggers].trigger.custom, 'reader'), env)()
  local all = {}
  local library = env.TrapAurasLibrary
  library.require('settings').set('stock.bombs.enabled', true, 'character')  -- shown by its settings (an engineer's)
  env.TrapAurasLibrary = nil
  assert(reader() == false, 'no Trap - Library (yet): nothing shows, not even an icon whose code waits for it')
  env.TrapAurasLibrary = library
  assert(reader() == true and chill(all, 'OPTIONS') == false and env.TrapAurasHidden == nil, 'nothing set: reminders work as usual')
  -- Nothing shows on screen: what is hidden goes to TrapAurasHidden, for the minimap button's tooltip.
  local function H() return env.TrapAurasHidden or {} end
  assert(chill(all, 'DADDYCHILL', '10') == true and env.TrapAurasHidden ~= nil and H().expirationTime == 700)
  assert(env.TrapAurasChillUntil == 700 and sent[#sent] == 'TRAP_CHILL' and reader() == false, 'ten minutes of chill')
  now = 300
  assert(chill(all, 'DADDYCHILL', '10') == true and H().expirationTime == 900, 'asked for again: the clock and the swipe both start over (the swipe used to keep the first start)')
  now = 400
  assert(chill(all, 'PLAYER_REGEN_DISABLED') == true and env.TrapAurasHidden == nil and env.TrapAurasChillUntil == nil and reader() == true, 'combat ends it')
  assert(chill(all, 'PLAYER_REGEN_DISABLED') == false, 'and combat without chill changes nothing')
  chill(all, 'DADDYCHILL'); assert(env.TrapAurasChillUntil == 700 and env.TrapAurasHidden ~= nil, 'five minutes when no number is given')
  chill(all, 'DADDYCHILL', 0); assert(env.TrapAurasChillUntil == nil and env.TrapAurasHidden == nil and reader() == true, '0 stops it')
  chill(all, 'DADDYCHILL', 1); local ends = env.TrapAurasChillUntil
  now = ends; assert(reader() == true, 'over at the very moment it ends')
  now = ends + 1; local count = #sent
  for _, t in ipairs(later) do t[2]() end
  assert(env.TrapAurasChillUntil == nil and #sent == count + 1 and reader() == true, 'the clock ends it and tells the reminders; stale timers do nothing')
  -- One aura at a time: Ctrl+Shift+click sends it away until the switch is stopped.
  assert(env.TrapAurasIcons['Engineering - Bombs'] == env.aura_env.region, 'each aura lists its icon for the switch')
  env.TrapAurasAway = {['Engineering - Bombs'] = true, ['Mage - Blink'] = true}
  assert(reader() == false, 'an aura that was sent away stays hidden')
  env.aura_env.id = 'General - Pots'; assert(reader() == true, 'the others are not touched'); env.aura_env.id = 'Engineering - Bombs'
  all = {}
  assert(chill(all, 'TRAP_CHILL') == true and env.TrapAurasHidden ~= nil and H().stacks == 2 and H().chilling == false, 'the switch shows how many are away')
  assert(H().expirationTime == now + 300, 'on a clock of the default five minutes')
  assert(chill(all, 'PLAYER_REGEN_DISABLED') == true and env.TrapAurasHidden ~= nil and reader() == false, 'combat does not bring them back')
  chill(all, 'DADDYCHILL', 3)
  assert(H().stacks == 0 and H().chilling == true and env.TrapAurasAway == nil, 'a chill on top takes them in: the count goes, and everything returns together when it ends')
  chill(all, 'DADDYCHILL', 0)
  assert(env.TrapAurasAway == nil and env.TrapAurasHidden == nil and reader() == true, 'stopping the switch brings everything back')
  -- The clock of the auras sent away: each one sent starts it afresh, and when it runs out they return.
  do
    local was = env.aura_env.id
    env.aura_env.id, env.aura_env.config = 'General - Hiding', {general = {chill = {minutes = 2}}}
    later = {}
    env.TrapAurasAway = {['Engineering - Bombs'] = true}; chill(all, 'TRAP_CHILL')
    assert(H().expirationTime == now + 120, 'the Minutes option sets how long')
    local first = now
    now = now + 60
    env.TrapAurasAway['Mage - Blink'] = true; chill(all, 'TRAP_CHILL')
    assert(H().stacks == 2 and H().expirationTime == now + 120, 'another one sent away: the clock starts over')
    later[1][2]()
    assert(env.TrapAurasAway ~= nil, 'the first clock is stale and does nothing')
    now = now + 121; later[2][2](); chill(all, 'TRAP_CHILL')
    assert(env.TrapAurasAway == nil and env.TrapAurasHidden == nil and reader() == true and first, 'time is up: everything is back')
    env.aura_env.id, env.aura_env.config = was, nil
  end
  -- The first one hidden waits for the time slider: its time (OK, or untouched) hides it and holds
  -- for the rest of that hiding; Escape hides nothing; once everything is back the next hiding
  -- starts from the option again.
  do
    local was = env.aura_env.id
    env.aura_env.id = 'General - Hiding'
    sliders, later = {}, {}
    env.WeakAuras.ScanEvents = function(event, m) sent[#sent + 1] = event; chill(all, event, m) end
    env.aura_env.sendAway('Engineering - Bombs')
    assert(#sliders == 1 and sliders[1][1] == 5 and sliders[1][2] == 'Hide for' and env.TrapAurasAway == nil, 'the slider first, nothing hidden yet')
    sliders[1][3](30)
    assert(env.TrapAurasAway['Engineering - Bombs'] and H().expirationTime == now + 1800, 'hidden for the slider\'s time')
    env.aura_env.sendAway('Mage - Blink')
    assert(#sliders == 1 and H().stacks == 2 and H().expirationTime == now + 1800, 'the next one: at once, the same time')
    chill(all, 'DADDYCHILL', 0)
    env.aura_env.sendAway('Engineering - Bombs')
    assert(#sliders == 2 and sliders[2][1] == 5 and env.TrapAurasAway == nil, 'all back, then again: the slider, from the option')
    -- Escape: the slider's accept is never called, so nothing is hidden
    assert(env.TrapAurasHidden == nil)
    sliders[2][3](5)
    assert(H().expirationTime == now + 300)
    chill(all, 'DADDYCHILL', 0)
    env.WeakAuras.ScanEvents = function(event) sent[#sent + 1] = event end
    env.aura_env.id = was
  end
  -- In a fight: a chill cannot start; stopping ends the chill at once, and the auras that were sent
  -- away return when the fight is over (their click buttons cannot be shown before).
  fighting = true
  assert(chill(all, 'DADDYCHILL', 5) == false and env.TrapAurasChillUntil == nil, 'no chill starts in a fight')
  fighting = false
  env.TrapAurasAway = {['Engineering - Bombs'] = true}; chill(all, 'TRAP_CHILL')
  fighting = true
  chill(all, 'DADDYCHILL', 0)
  assert(env.TrapAurasChillUntil == nil and env.TrapAurasAway and env.TrapAurasHidden ~= nil and H().stacks == 1, 'stopped in a fight: the chill ends, the hidden aura waits')
  fighting = false
  chill(all, 'PLAYER_REGEN_ENABLED')
  assert(env.TrapAurasAway == nil and env.TrapAurasHidden == nil and reader() == true, 'and comes back after the fight')
  assert(chill(all, 'PLAYER_REGEN_ENABLED') == false, 'the end of any other fight changes nothing')
  -- Walking into a dungeon or raid ends a chill (and only the walking in: being inside does not stop one
  -- started there).
  chill(all, 'DADDYCHILL', 5); assert(env.TrapAurasChillUntil)
  assert(chill(all, 'ZONE_CHANGED_NEW_AREA') == false and env.TrapAurasChillUntil, 'another zone outdoors: still chilling')
  place = 'party'
  assert(chill(all, 'PLAYER_ENTERING_WORLD') == true and env.TrapAurasChillUntil == nil and env.TrapAurasHidden == nil and sent[#sent] == 'TRAP_CHILL', 'into a dungeon: the chill is over')
  chill(all, 'DADDYCHILL', 5)
  assert(chill(all, 'ZONE_CHANGED_NEW_AREA') == false and env.TrapAurasChillUntil, 'already inside: a chill started there stays')
  place = nil; chill(all, 'PLAYER_ENTERING_WORLD'); place = 'raid'; chill(all, 'PLAYER_ENTERING_WORLD')
  assert(env.TrapAurasChillUntil == nil, 'into a raid as well')
  place = 'pvp'; chill(all, 'DADDYCHILL', 5); place = nil; chill(all, 'PLAYER_ENTERING_WORLD'); place = 'pvp'; chill(all, 'PLAYER_ENTERING_WORLD')
  assert(env.TrapAurasChillUntil, 'a battleground is not a dungeon'); place = nil
  chill(all, 'DADDYCHILL', 0)
  -- While Ctrl and Shift are held the icons take the click; letting go puts them back as they were.
  do
    local icon = {mouse = false}
    function icon:IsMouseEnabled() return self.mouse end
    function icon:EnableMouse(on) self.mouse = on end
    function icon:GetScript() return self.up end
    function icon:SetScript(_, fn) self.up = fn end
    env.TrapAurasIcons = {['Mage - Blink'] = icon}
    env.pairs = pairs
    local mods = {}
    env.IsControlKeyDown, env.IsShiftKeyDown, env.IsAltKeyDown = function() return mods.ctrl end, function() return mods.shift end, function() return mods.alt end
    setfenv(data.compile(def.actions.init.custom, 'init'), env)()
    assert(type(env.aura_env.armIcons) == 'function')
    mods.ctrl = true
    assert(chill(all, 'MODIFIER_STATE_CHANGED') == false and icon.mouse == false, 'Ctrl alone does nothing')
    mods.shift = true; chill(all, 'MODIFIER_STATE_CHANGED')
    assert(icon.mouse == true and type(icon.up) == 'function', 'both held: the icon takes the mouse')
    assert(env.TrapAurasSwitch == true, 'the switch says it exists')
    fighting = true; icon.up(); fighting = false
    assert(env.TrapAurasAway == nil, 'not in a fight')
    env.TrapAurasHidden = nil; local before = #sliders; icon.up(); assert(#sliders == before + 1, 'the first one: the slider'); sliders[#sliders][3](5)
    assert(env.TrapAurasAway['Mage - Blink'] == true and sent[#sent] == 'TRAP_CHILL', 'the click sends that aura away, once the slider has a time, and tells the auras')
    mods.shift = nil; env.TrapAurasAway = nil; icon.up()      -- the keys were let go unseen: an ordinary click
    assert(env.TrapAurasAway == nil and icon.mouse == false and icon.up == nil, 'a click without the keys puts the icons back')
    mods.shift = true; chill(all, 'MODIFIER_STATE_CHANGED'); icon.up()
    mods.shift = nil; chill(all, 'MODIFIER_STATE_CHANGED')
    assert(icon.mouse == false and icon.up == nil, 'released: as it was')
    env.TrapAurasAway = nil
  end
end

-- The trinket cooldown icons: the game's cooldown for whatever is worn in that slot.
for id, slot in pairs({['General - Trinket 1'] = 13, ['General - Trinket 2'] = 14}) do
  local t = built(id).triggers
  assert(#t == 2 and t.disjunctive == 'all' and t[1].trigger.event == 'Cooldown Progress (Equipment Slot)' and t[1].trigger.itemSlot == slot and t[1].trigger.genericShowOn == 'showOnCooldown', id)
  assert(t[2].trigger.events == 'TRAP_CHILL TRAP_LIBRARY', id)
end

-- Every native trigger names a trigger that this ForeverAuras has (a wrong name is not an error in the
-- game: the trigger is simply ignored, so the aura shows all the time with a question mark).
do
  local known = {}
  for _, e in ipairs(auras.entries) do
    if not e.ref then
      for _, t in ipairs(e.data.triggers or {}) do
        local trigger = t.trigger
        if trigger.type == 'item' or trigger.type == 'spell' or trigger.type == 'unit' then known[trigger.event] = e.data.id end
      end
    end
  end
  local real = {['Cooldown Progress (Item)'] = true, ['Cooldown Progress (Spell)'] = true, ['Cooldown Progress (Equipment Slot)'] = true,
    ['Health'] = true, ['Power'] = true, ['Conditions'] = true, ['Item Count'] = true}
  for event, id in pairs(known) do assert(real[event], id .. ': "' .. tostring(event) .. '" is not a trigger name checked against the ForeverAuras source') end
end

-- Swap Trinket row: one icon per ready on-use trinket in the bags, shown while a worn trinket has more
-- than 30 seconds of cooldown left; a click equips it into that slot. Out of combat only.
do
  local now, combat, timers, sent = 1000, false, {}, {}
  local worn = {[13] = {id = 501, cd = {0, 0, 1}}, [14] = {id = 502, cd = {0, 0, 1}}}
  local bags = {}                                   -- [slot] = {id, start, duration, enable}
  local kinds = {[501] = 'INVTYPE_TRINKET', [502] = 'INVTYPE_TRINKET', [601] = 'INVTYPE_TRINKET', [602] = 'INVTYPE_TRINKET', [603] = 'INVTYPE_TRINKET', [700] = 'INVTYPE_FINGER'}
  local macro = {}
  local env = setmetatable({
    GetTime = function() return now end,
    InCombatLockdown = function() return combat end,
    GetInventoryItemID = function(_, slot) return worn[slot] and worn[slot].id end,
    GetInventoryItemCooldown = function(_, slot) return unpack(worn[slot].cd) end,
    C_Container = {
      GetContainerNumSlots = function(bag) return bag == 0 and 8 or 0 end,
      GetContainerItemInfo = function(_, slot) return bags[slot] and {itemID = bags[slot][1]} end,
      GetContainerItemCooldown = function(_, slot) return bags[slot][2], bags[slot][3], bags[slot][4] end,
    },
    C_Item = {
      GetItemInfoInstant = function(id) return id, 'Armor', 'Misc', kinds[id], 9 end,
      GetItemNameByID = function(id) return 'Trinket ' .. id end, GetItemIconByID = function(id) return id end,
      GetItemInfo = function(id) return 'Trinket ' .. id end, GetItemCount = function() return 1 end,
    },
    GetItemInfo = function(id) return 'Trinket ' .. id end, GetItemIcon = function(id) return id end,
    C_Timer = {After = function(delay, fn) timers[#timers + 1] = {delay, fn} end},
    WeakAuras = {ScanEvents = function(event) sent[#sent + 1] = event end},
    -- who is playing, for the settings
    UnitName = function() return 'Tester' end,
    UnitClass = function() return 'Mage', 'MAGE' end, UnitRace = function() return 'Undead', 'Scourge' end,
    UnitLevel = function() return 45 end, UnitFactionGroup = function() return 'Horde' end,
  }, {__index = _G})
  local T = load('trinket-swap', env)
  local verbs = {}
  local function row()
    local out = {}
    for i = 1, 4 do
      local all = {}
      T.update(all, {SetAttribute = function(_, k, v) if k == 'macrotext' then macro[i] = v end end}, i)
      out[i] = all[''] and all[''].show and all[''].itemId or '-'
      verbs[i] = all[''] and all[''].verb
    end
    return table.concat(out, ',')
  end
  local function tick() now = now + 1 end           -- the plan is worked out once per moment
  bags[1], bags[2], bags[3] = {601, 0, 0, 1}, {700, 0, 0, 1}, {602, 0, 0, 0}
  assert(row() == '-,-,-,-', 'both worn trinkets are ready: nothing to swap')
  tick(); worn[13].cd = {now - 10, 120, 1}          -- used ten seconds ago: 110 left
  assert(row() == '601,-,-,-', 'the ready on-use spare; not the ring, not the trinket with nothing to use: ' .. row())
  assert(macro[1] == '/equipslot 13 Trinket 601' and verbs[1] == 'swap', tostring(macro[1]))
  assert(#timers == 1 and math.abs(timers[1][1] - 80.1) < 0.001, 'look again when 30 seconds are left: ' .. tostring(timers[1] and timers[1][1]))
  tick(); bags[4] = {603, 0, 0, 1}; worn[14].cd = {now - 100, 300, 1}   -- 200 left: the longer wait
  assert(row() == '601,603,-,-' and macro[1] == '/equipslot 14 Trinket 601' and macro[2] == '/equipslot 13 Trinket 603', 'the first spare goes to the slot with the longest wait, the second to the other: ' .. row())
  tick(); bags[4] = {603, now - 5, 60, 1}           -- that spare is itself on cooldown
  assert(row() == '601,-,-,-' and macro[2] == nil, 'a spare on cooldown is not offered, and its button is cleared')
  tick(); worn[13].cd, worn[14].cd = {now - 95, 120, 1}, {now - 280, 300, 1}   -- 25 and 20 left
  assert(row() == '-,-,-,-' and macro[1] == nil, 'under 30 seconds left, waiting is faster than the 30 seconds equipping costs')
  tick(); worn[13].cd, worn[14].cd = {now - 90, 120, 1}, {now - 270, 300, 1}   -- exactly 30 left in each
  assert(row() == '-,-,-,-', 'exactly 30 seconds left: not worth it either')
  tick(); worn[13].cd, worn[14].cd = {now - 20, 120, 1}, {now - 200, 300, 1}   -- 100 left in each
  assert(row() == '601,-,-,-' and macro[1] == '/equipslot 13 Trinket 601', 'the same wait in both: the first slot first')
  do -- the next spare to come off cooldown says when to look again
    local was4, was5 = bags[4], bags[5]
    kinds[604] = 'INVTYPE_TRINKET'
    bags[4], bags[5] = {603, now - 10, 60, 1}, {604, now - 40, 60, 1}           -- 50 and 20 left
    local _, soon = T.spares()
    assert(math.abs(soon - 20) < 0.001, 'the sooner of the two: ' .. tostring(soon))
    bags[4], bags[5] = was4, was5
    worn[13].cd, worn[14].cd = {now - 95, 120, 1}, {now - 280, 300, 1}   -- back as before: 25 and 20 left
  end
  do -- the look again comes at the first line crossed: a worn trinket's 30 seconds, or a spare's end
    local was4 = bags[4]
    worn[13].cd, worn[14].cd = {now - 10, 120, 1}, {now - 250, 300, 1}   -- 110 and 50 left
    local _, soon = T.targets()
    assert(math.abs(soon - 20) < 0.001, 'the slot nearer its 30 seconds: ' .. tostring(soon))
    tick(); bags[4] = {603, now - 50, 60, 1}                              -- a spare ready in 10
    timers = {}; row()
    assert(math.abs(timers[1][1] - 10.1) < 0.001, 'the spare comes first: ' .. tostring(timers[1] and timers[1][1]))
    -- a spare whose cooldown has run out (the numbers still given), and one the game says has a use with true
    tick(); bags[4] = {603, now - 100, 60, true}
    assert(row() == '601,603,-,-', 'both are ready: ' .. row())
    bags[4] = was4
    worn[13].cd, worn[14].cd = {now - 95, 120, 1}, {now - 280, 300, 1}   -- back as before: 25 and 20 left
  end
  tick(); worn[13] = nil
  assert(row() == '601,-,-,-' and macro[1] == '/equipslot 13 Trinket 601', 'an empty slot is worth filling')
  assert(verbs[1] == 'equip', 'and its button says equip')
  tick(); worn[13] = {id = 501, cd = {now - 10, 120, 1}}; combat = true
  assert(row() == '-,-,-,-', 'never in combat')
  combat = false
  do
    local hidden = {}
    env.issecretvalue = function(v) return v == hidden end
    tick(); worn[13].cd = {hidden, hidden, 1}
    assert(row() == '-,-,-,-', 'a secret cooldown is never compared: no swap offered')
    env.issecretvalue = nil
  end
  -- Preferred trinkets (the setting trinkets.preference): one that lies in the bags ready to wear is
  -- offered first, into a slot that holds something else, even when nothing is on cooldown.
  do
    local cache, prefer = {}, {}
    local P = load('trinket-swap', env, cache)
    local function want(i, name)
      prefer[i] = name
      cache.settings.set('trinkets.preference', prefer, 'account')
    end
    local function offered()
      local out = {}
      for i = 1, 4 do
        local all = {}
        P.update(all, {SetAttribute = function(_, k, v) if k == 'macrotext' then macro[i] = v end end}, i)
        out[i] = all[''] and all[''].show and (all[''].itemId .. '>' .. all[''].slot) or '-'
      end
      return table.concat(out, ',')
    end
    now = now + 10
    worn[13], worn[14] = {id = 501, cd = {0, 0, 1}}, {id = 502, cd = {0, 0, 1}}
    bags = {{601, 0, 0, 1}, {603, 0, 0, 1}, {602, 0, 0, 0}}
    assert(offered() == '-,-,-,-', 'no preference and nothing on cooldown: nothing is offered')
    now = now + 10; want(1, ' trinket 603 ')   -- any case, spaces around it ignored
    assert(offered() == '603>13,-,-,-' and macro[1] == '/equipslot 13 Trinket 603', 'a preferred trinket in the bags is offered although nothing is on cooldown: ' .. offered())
    now = now + 10; worn[14].cd = {now - 10, 120, 1}
    assert(offered() == '603>14,-,-,-', 'it takes the slot with the cooldown; the ordinary spare waits, the other slot being ready: ' .. offered())
    now = now + 10; worn[14].cd = {0, 0, 1}; bags[2] = {603, now - 5, 60, 1}
    assert(offered() == '-,-,-,-', 'a preferred trinket that is itself on cooldown waits')
    now = now + 10; bags[2] = {603, 0, 0, 1}; want(2, 'Trinket 602')
    assert(offered() == '603>13,602>14,-,-', 'two preferred trinkets take the two slots (one with nothing to use counts as ready): ' .. offered())
    now = now + 10; worn[13] = {id = 603, cd = {0, 0, 1}}; bags[2] = {501, 0, 0, 1}
    assert(offered() == '602>14,-,-,-', 'a slot that already holds a preferred trinket is left alone: ' .. offered())
    now = now + 10; worn[14] = {id = 602, cd = {0, 0, 0}}; bags[3] = {502, 0, 0, 1}
    assert(offered() == '-,-,-,-', 'both preferred trinkets worn and ready: nothing to offer')
    now = now + 10; worn[13].cd = {now - 10, 120, 1}
    assert(offered():find('^601>13'), 'and the usual rotation still works on a preferred trinket that is on cooldown: ' .. offered())
  end
  -- Bag cooldown icons: the trinkets in the bags that are on cooldown, in bag order, as timed states.
  do
    local function cds()
      local out = {}
      for i = 1, 4 do
        local all = {}
        T.cooldown(all, i)
        out[i] = all[''] and all[''].show and (all[''].itemId .. '@' .. all[''].expirationTime) or '-'
      end
      return table.concat(out, ',')
    end
    tick(); bags = {{601, 0, 0, 1}, {700, now - 5, 60, 1}, {603, now - 5, 60, 1}, {602, now - 20, 300, 1}}
    assert(cds() == '603@' .. (now + 55) .. ',602@' .. (now + 280) .. ',-,-', 'trinkets on cooldown only (not the ring, not the ready one): ' .. cds())
    local all = {}
    T.cooldown(all, 1); assert(all[''].progressType == 'timed' and all[''].duration == 60 and all[''].autoHide == true)
    local hidden = {}
    env.issecretvalue = function(v) return v == hidden end
    tick(); bags[3] = {603, hidden, hidden, 1}
    assert(T.cooldown(all, 1) == false and all[''].show and all[''].itemId == 603, 'secret numbers (combat): the icon is left running')
    env.issecretvalue = nil
    for i = 1, 4 do
      local _, d = built('General - Bag Trinket ' .. i)
      assert(d.triggers[1].trigger.custom_type == 'stateupdate' and d.subRegions[3].border_color[3] == 0 and not d.load.use_combat, 'a CD icon like the others (black border), loaded in combat too')
    end
    bags = {}
  end
  -- the auras: four icons in a row of their own, loaded out of combat, each with a click button
  for i = 1, 4 do
    local def, d = built('General - Swap Trinket ' .. i)
    assert(d.load.use_combat == false and d.triggers[1].trigger.events:find('TRAP_TRINKETS', 1, true) and d.triggers.activeTriggerMode == 1)
    assert(def.actions.init.custom:find('hideInCombat', 1, true), 'its button is hidden in combat')
    -- they are not worn: smaller than the Combat icons, with the word "swap" (or "equip", %verb), in the same black border
    -- and white text as every other icon
    assert(d.width == 40 and d.height == 32 and d.subRegions[2].border_color[1] + d.subRegions[2].border_color[2] + d.subRegions[2].border_color[3] == 0 and d.subRegions[3].text_text == '%verb' and d.subRegions[3].text_color[1] == 1 and d.subRegions[3].text_color[3] == 1, 'a spare is smaller and says swap, coloured like the rest')
  end
end

-- No panels behind Items, Buffs and CDs: a panel round a dynamic group was always the box of its whole
-- grid (an empty strip beside a short row), whether ForeverAuras' group border or one of ours (seen in
-- the client 2026-12-07). Only Combat, whose places are fixed, has one.
for _, g in ipairs({'items', 'buffs', 'cds', 'combat'}) do
  assert(data.definition('auras/trap/' .. g .. '/group.lua').border == false, g .. ': no group border')
end

-- The Combat backdrop: the eight fixed icon places on a rounded panel (see rounded-panel); its
-- square texture is left clear.
do
  local _, bg = built('General - Combat Backdrop')
  assert(bg.regionType == 'texture' and bg.color[4] == 0 and bg.frameStrata == 2)
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.path:find('/combat/', 1, true) and e.data.regionType == 'icon' then
      local d = e.data
      assert(math.abs(d.xOffset - bg.xOffset) + d.width / 2 <= bg.width / 2 and math.abs(d.yOffset - bg.yOffset) + d.height / 2 <= bg.height / 2, d.id .. ' is inside the backdrop')
    end
  end
  -- It draws a darker well where each icon sits, so an empty place still reads as a button's place,
  -- with dividers darker still between them (a line lighter than the wells glows around a dim icon).
  local def = built('General - Combat Backdrop')
  local drawn = {}
  local region = {CreateTexture = function()
    local t = {}
    function t:SetTexture() end
    function t:SetVertexColor(r, g, b, alpha) self.dark, self.alpha = r + g + b == 0, alpha end
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    drawn[#drawn + 1] = t
    return t
  end}
  local panelFrame
  local benv = sandbox(setmetatable({aura_env = {region = region}, CreateFrame = function()
    local p = {pieces = 0}
    function p:SetPoint() end
    function p:SetFrameLevel(l) self.level = l end
    function p:CreateTexture()
      self.pieces = self.pieces + 1
      return setmetatable({}, {__index = function() return function() end end})
    end
    panelFrame = p
    return p
  end}, {__index = _G}))
  local run = setfenv(data.compile(def.actions.init.custom, 'init'), benv)
  run(); run()
  assert(panelFrame and panelFrame.pieces == 7 and region.trapPanelFrame == panelFrame, 'the rounded panel, made once, under the wells')
  -- the wells and lines are counted on the region itself (the panel draws on its own frame)
  assert(#drawn == 16 and #region.trapWells == 8 and #region.trapLines == 8, 'eight wells and eight dividers, made once however often the code runs: ' .. #drawn)
  local at = {}
  for _, well in ipairs(region.trapWells) do
    at[(well.x + well.w / 2) .. ',' .. (well.y - well.h / 2)] = true   -- placed by its top-left corner
    assert(well.dark and well.alpha > 0 and well.alpha < 0.6, 'a well is a darker shade of the panel, not a solid block')
  end
  for _, line in ipairs(region.trapLines) do
    assert(line.dark and line.alpha > region.trapWells[1].alpha and math.min(line.w, line.h) == 1, 'a divider is one pixel and darker than the wells')
  end
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.path:find('/combat/', 1, true) and e.data.regionType == 'icon' then
      local d = e.data
      assert(at[(d.xOffset - bg.xOffset) .. ',' .. (d.yOffset - bg.yOffset)], d.id .. ' sits on a well')
      assert(region.trapWells[1].w == d.width and region.trapWells[1].h == d.height, 'a well is the size of its icon')
    end
  end
end

-- Elixirs, scrolls and flasks: six reminders that each stock one elixir or scroll line, four Elixir and
-- four Scroll buff icons that offer whatever you carry, and a reminder and an icon for the flask.
do
  local CL = load('consumable-lines')
  -- A dropdown of a kind as the library reads a choice back: "None", then its lines.
  local function labelsOf(kind)
    local out = {'None'}
    while CL.line(kind, #out + 1) do out[#out + 1] = CL.line(kind, #out + 1).label end
    return out
  end
  local where, seen = {}, {}
  for _, kind in ipairs(CL.kinds) do
    local labels = labelsOf(kind)
    assert(labels[1] == 'None' and #labels > 1 and CL.line(kind, 1) == nil and CL.line(kind, nil) == nil and CL.line(kind, 2).label == labels[2])
    for i, label in ipairs(labels) do where[label] = i end
  end
  for _, line in ipairs(CL.lines) do
    assert(#line.tiers > 0 and not seen[line.label] and where[line.label] and CL.line(line.kind, where[line.label]) == line, line.label); seen[line.label] = true
    assert(line.label:find(line.kind == 'scroll' and '^Scroll' or line.kind == 'flask' and '^Flask' or '^Elixir'), line.label)
    for _, tier in ipairs(line.tiers) do
      assert(tier.level >= 1 and tier.level <= 60 and #tier.ids > 0 and #tier.spells > 0, line.label)
      assert(type(tier.bonus) == 'string' and tier.minutes > 0 and (line.kind == 'flask' or tier.bonus:find('^%+%d')), line.label .. ': every elixir and scroll says what it gives and for how long')
      for _, id in ipairs(tier.ids) do assert(not seen[id], 'item ' .. id .. ' is in two lines'); seen[id] = true end
    end
  end
  local spell, flask = where['Elixir: spell power (Arcane)'], where['Flask of Supreme Power (spell damage)']
  assert(spell == 2 and flask == 2 and where['Scroll of Intellect (not with intellect elixirs or Arcane Intellect)'] == 2, 'the first line of each kind keeps its place: a saved choice is a position')
  -- the reminders: one pool of six for elixirs and scrolls alike, each with a section of its own and a
  -- dropdown of every elixir and scroll line; the flask has its own pair
  local pool = {}
  local either = labelsOf('either')
  for i, label in ipairs(either) do pool[label] = i end
  assert(either[1] == 'None' and pool['Elixir: spell power (Arcane)'] == 2 and pool['Scroll of Intellect (not with intellect elixirs or Arcane Intellect)'] and not pool['Flask of Supreme Power (spell damage)'], 'elixirs and scrolls, no flasks')
  assert(CL.chosen({line = pool['Scroll of Spirit (not with spirit elixirs)']}).label == 'Scroll of Spirit (not with spirit elixirs)' and CL.chosen({flask = flask}).label:find('^Flask') and CL.chosen({line = 1}) == nil)
  local stocks = {'Elixir: spell power (Arcane)', 'Elixir: mana regeneration (Mageblood)', 'Elixir: health (Fortitude)', 'Elixir: armor (Defense; not with Scroll of Protection)', 'Scroll of Spirit (not with spirit elixirs)', 'Scroll of Stamina'}
  for n, label in ipairs(stocks) do
    local _, d = built('General - Elixirs and Scrolls ' .. n)
    local c = defaults(d.id)
    assert(c.line == pool[label] and table.concat(listed('line'), '|') == table.concat(either, '|'), 'reminder ' .. n .. ' stocks ' .. label)
    -- how far below the best each stocks by default: the cheap ones stock the best, the arcane elixirs two lower
    assert(c.tier == ({3, 2, 1, 2, 1, 1})[n], 'reminder ' .. n .. ' tier default')
  end
  for _, id in ipairs({'General - Flasks', 'General - Flask'}) do
    local _, d = built(id)
    assert(defaults(d.id).flask == flask and table.concat(listed('flask'), '|') == table.concat(labelsOf('flask'), '|'), id)
  end
  -- the Elixir and Scroll icons offer whatever you carry, and have no options
  for n = 1, 4 do
    for _, id in ipairs({'General - Elixir ' .. n, 'General - Scroll ' .. n}) do
      local _, bd = built(id)
      assert(#bd.authorOptions == 0 and next(bd.config) == nil, id .. ' has no options')
    end
  end
  local intellect
  spell, intellect = pool['Elixir: spell power (Arcane)'], pool['Elixir: intellect (not with Scroll of Intellect or Arcane Intellect)']
  -- the reminder
  local st, g, run, states = shows('General - Elixirs and Scrolls 1', function(config) level = 30; config.tier = 1 end)   -- stocking the best tier
  assert(st == nil, 'out of town nothing warns by default (warn at -1)')
  g.IsResting = function() return true end
  run(states)
  assert(states[''].show and states[''].stacks == 0 and states[''].itemId == 250342, 'in town: stock the best elixir of the line for your level (Lesser Arcane at 30)')
  assert(states[''].note:find('\n> item (level 25)', 1, true) and states[''].note:find('(level 37): +20 spell damage, 30 min|r', 1, true), states[''].note)
  counts[217398] = 4
  run(states); assert(not states[''].show, 'the other Lesser Arcane Elixir counts too')
  counts = {}; level = 47
  run(states); assert(states[''].show and states[''].itemId == 13454, 'Greater Arcane at 47')
  g.aura_env.config.line = 1
  run(states); assert(not states[''].show, 'None: the reminder is off')
  -- "Tier to stock": two tiers lower by default for this line, and anything better that you carry still counts
  do
    local _, d = built('General - Elixirs and Scrolls 1')
    assert(defaults(d.id).tier == 3 and table.concat(listed('tier'), '|') == 'Best I can use|One tier lower|Two tiers lower|Three tiers lower|Lowest')
    local function stocked(choice, lvl, carried)
      counts, level = carried or {}, lvl
      g.aura_env.config.line, g.aura_env.config.tier = spell, choice
      run(states)
      return states[''] and states[''].show and states[''].itemId or '-', states[''] and states[''].stacks
    end
    assert(stocked(1, 47) == 13454, 'best: Greater Arcane at 47')
    assert(stocked(2, 47) == 9155, 'one lower: Arcane Elixir')
    assert(states[''].note:find('\n> item (level 37): +20 spell damage, 30 min\t9155', 1, true) and states[''].note:find('\n+ item (level 47): +35 spell damage, 60 min', 1, true) and states[''].note:find('\n   item (level 1): +5 spell damage, 30 min', 1, true),
      'the note marks the tier stocked, the better one that also counts, and lists the rest: ' .. states[''].note)
    assert(stocked(3, 47) == 250342, 'two lower: Lesser Arcane')
    assert(stocked(4, 47) == 247754 and stocked(5, 47) == 247754, 'three lower, and lowest: Minor Arcane')
    assert(stocked(2, 10) == 247754 and stocked(4, 30) == 247754, 'never below the first tier')
    assert(stocked(nil, 47) == 250342, 'nothing set: the default, two lower')
    assert(stocked(2, 47, {[13454] = 4}) == '-', 'a better tier that you carry counts toward the stock')
    assert(stocked(2, 47, {[9155] = 4}) == '-' and stocked(2, 47, {[9155] = 2, [13454] = 2}) == '-', 'so does the stocked tier, alone or mixed')
    local item, have = stocked(2, 47, {[247754] = 4})
    assert(item == 9155 and have == 0, 'a tier two below the stocked one does not (grace aside)')
    g.aura_env.config.tier = 1; counts = {}
  end
  -- intellect: the strongest you can use, although a weaker one needs a higher level
  g.aura_env.config.line = intellect; level = 50
  run(states); assert(states[''].itemId == 9179, 'Greater Intellect (25, level 37) over Elixir of Intellect (10, level 45)')
  -- the buff icons: Elixir 1 to 3 show the first, second and third elixir you carry and can use whose
  -- bonus is not on you, in the order of the lines, whatever the reminders are set to stock
  local buffs, used = {}, {}
  local icons = {}
  for n = 1, 3 do
    local bdef, bd = built('General - Elixir ' .. n)
    local bg = worldGame({}); bg.aura_env.id = bdef.id
    bg.C_UnitAuras = {GetPlayerAuraBySpellID = function(id) return buffs[id] end}
    bg.GetTime = function() return clock end
    bg.aura_env.button = {SetAttribute = function(_, k, v) if k == 'item' then used[n] = v end end}
    icons[n] = trigger(bdef, bg)
    assert(bd.load.use_combat == false and bd.triggers[2].trigger.events == 'PLAYER_UPDATE_RESTING UNIT_AURA:player TRAP_LIBRARY' and bdef.actions.init.custom:find('hideInCombat', 1, true), 'out of combat, out of town, with a click button')
  end
  local function row()
    clock = (clock or 0) + 1                            -- the offers are worked out once per moment
    local out = {}
    for n = 1, 3 do
      local b = {}
      icons[n](b)
      out[n] = b[''] and b[''].show and b[''].itemId or '-'
    end
    return table.concat(out, ',')
  end
  counts, level = {}, 47
  assert(row() == '-,-,-' and used[1] == nil, 'nothing carried: nothing to offer')
  counts[9155] = 3
  assert(row() == '9155,-,-' and used[1] == 'item:9155', 'an elixir you carry is offered: ' .. row())
  counts[13454] = 1
  assert(row() == '13454,-,-', 'the best of a line that you carry')
  counts[250339], counts[1711] = 2, 5                   -- a Minor Mageblood too, and a scroll (another kind)
  assert(row() == '13454,250339,-' and used[2] == 'item:250339', 'one icon per line you carry something of, scrolls not among the elixirs: ' .. row())
  buffs[1245244] = {}                                   -- a weaker arcane elixir is still on you
  assert(row() == '250339,-,-' and used[2] == nil, 'a line whose bonus is up drops out, and the others move up')
  buffs[1245244] = {duration = 1800, expirationTime = clock + 20}
  assert(row() == '13454,250339,-', 'its bonus running out (3% of 30 minutes is 54 s): offered again')
  buffs = {[17628] = {}}                                -- a flask is another line
  assert(row() == '13454,250339,-', 'another line does not count')
  counts = {[9179] = 1}; buffs = {[10157] = {}}         -- an intellect elixir under Arcane Intellect
  assert(row() == '-,-,-', 'not offered under Arcane Intellect')
  buffs = {[10157] = {duration = 1800, expirationTime = clock + 5}}
  assert(row() == '-,-,-', 'nor under one running out: that is its own reminder')
  buffs = {}
  assert(row() == '9179,-,-')
  -- conflicts: nothing is offered whose bonus is already there from the other kind or from a class buff,
  -- and of an elixir and a scroll of one family that you both carry, only the elixir is offered
  do
    local sdef = built('General - Scroll 1')
    local sg = worldGame({}); sg.aura_env.id = sdef.id
    sg.C_UnitAuras = {GetPlayerAuraBySpellID = function(id) return buffs[id] end}
    sg.GetTime = function() return clock end
    sg.aura_env.button = {SetAttribute = function() end}
    local srun = trigger(sdef, sg)
    local function scroll() clock = clock + 1; local b = {}; srun(b); return b[''] and b[''].show and b[''].itemId or '-' end
    counts, buffs, level = {[1711] = 2}, {}, 30          -- Scroll of Stamina II
    assert(scroll() == 1711, 'a looted scroll is offered')
    buffs = {[8100] = {}}; assert(scroll() == '-', 'not when its own buff is up')
    buffs = {[1244] = {}}; assert(scroll() == '-', 'not under Power Word: Fortitude')
    buffs = {[2378] = {}}; assert(scroll() == 1711, 'the health elixir is a different bonus')
    -- a camp's benefits are one buff whose tooltip says what it gave
    local campText = {'Camp Benefits', 'Gained the following camp benefits:', 'Sharpening Wheel: Strength increased by 20.'}
    local shownFor
    sg.TrapAurasScanTip = {SetOwner = function() end, ClearLines = function() end, NumLines = function() return #campText end,
      SetUnitBuffByAuraInstanceID = function(_, unit, instance) shownFor = unit .. instance end}
    for i = 1, 4 do sg['TrapAurasScanTipTextLeft' .. i] = {GetText = function() return campText[i] end} end
    buffs = {[1229741] = {auraInstanceID = 7}}
    assert(scroll() == 1711 and shownFor == 'player7', 'a camp without stamina: the scroll is still offered')
    campText[4] = 'First Aid Kit: Stamina increased by 34.'
    assert(scroll() == '-', 'not while the camp gives more stamina (First Aid Kit, 34 against the scroll\'s 8)')
    campText[4] = 'First Aid Kit: Stamina increased by 6.'
    assert(scroll() == 1711, 'a weaker camp: the scroll would replace it, so it is offered')
    campText[4] = 'First Aid Kit: Stamina increased by 8.'
    assert(scroll() == '-', 'the same amount: nothing to gain')
    buffs = {[1229741] = {}}; assert(scroll() == 1711, 'a buff whose tooltip cannot be read hides nothing')
    counts, buffs = {[1712] = 1}, {[1250974] = {}}        -- Scroll of Spirit II, with the Minor Spirit elixir on you
    assert(scroll() == '-', 'not when the elixir of the same stat is up')
    buffs = {[14752] = {}}; assert(scroll() == '-', 'not under Divine Spirit')
    buffs = {}; assert(scroll() == 1712)
    counts[250345] = 1                                    -- and an Elixir of Lesser Spirit in the bags
    assert(scroll() == '-' and row():find('250345', 1, true), 'carrying both: the elixir is offered, the scroll is not')
  end
  counts, buffs = {}, {}
  -- the elixir and the scroll of one stat replace each other: either one is "the bonus is up"
  do
    local up = {}
    local env2 = setmetatable({C_UnitAuras = {GetPlayerAuraBySpellID = function(id) return up[id] end}}, {__index = _G})
    local C2 = load('consumable-lines', env2)
    local function line(kind, label) return C2.line(kind, where[label]) end
    up[8112] = {}                                       -- Scroll of Spirit's buff
    assert(C2.bonusUp(line('scroll', 'Scroll of Spirit (not with spirit elixirs)')) and C2.bonusUp(line('elixir', 'Elixir: spirit (not with Scroll of Spirit)')), 'a spirit scroll counts for the spirit elixir')
    assert(not C2.bonusUp(line('elixir', 'Elixir: mana regeneration (Mageblood)')), 'mana regeneration is another bonus')
    up = {[8099] = {}}                                  -- Scroll of Stamina's buff
    assert(C2.bonusUp(line('scroll', 'Scroll of Stamina')) and not C2.bonusUp(line('elixir', 'Elixir: health (Fortitude)')), 'stamina and health are different bonuses')
    up = {[673] = {}}                                   -- Elixir of Minor Defense
    assert(C2.bonusUp(line('scroll', 'Scroll of Protection (armor; not with Defense elixirs)')), 'an armor elixir counts for the armor scroll')
  end
  -- the Flask icon still follows its own choice: nothing is offered for a flask you did not pick
  do
    local fdef, fd = built('General - Flask')
    local fg = worldGame(data.copy(fd.config)); fg.aura_env.id = fd.id
    local fused
    fg.C_UnitAuras = {GetPlayerAuraBySpellID = function() return nil end}
    fg.aura_env.button = {SetAttribute = function(_, k, v) if k == 'item' then fused = v end end}
    local frun = trigger(fdef, fg)
    counts, level = {[13510] = 1}, 60                   -- Flask of the Titans carried, Supreme Power chosen
    local f = {}
    frun(f); assert(f[''] == nil and fused == nil, 'a flask that was not chosen is not offered')
    counts[13512] = 1
    frun(f); assert(f[''].show and f[''].itemId == 13512 and fused == 'item:13512')
    fg.aura_env.config.flask = 1
    frun(f); assert(not f[''].show, 'None: off')
    counts = {}
  end
  -- a flask needs level 50; a scroll pair is off until a scroll is chosen
  do
    local _, fg, frun, fstates = shows('General - Flasks', function() level = 49 end)
    fg.IsResting = function() return true end
    frun(fstates); assert(not (fstates[''] and fstates[''].show), 'a flask needs level 50')
    level = 50; frun(fstates); assert(fstates[''].show and fstates[''].itemId == 13512)
    local _, sg, srun, sstates = shows('General - Elixirs and Scrolls 5', function() level = 30 end)
    sg.IsResting = function() return true end
    sg.aura_env.config.line = 1
    srun(sstates); assert(not (sstates[''] and sstates[''].show), 'nothing chosen: off')
    sg.aura_env.config.line = pool['Scroll of Stamina']
    srun(sstates); assert(sstates[''].show and sstates[''].itemId == 1711, 'the scroll reminders stock the best by default: Scroll of Stamina II at level 30')
    sg.aura_env.config.tier = 2
    srun(sstates); assert(sstates[''].itemId == 1180, 'Scroll of Stamina (I) when stocking one tier lower')
  end
end

-- Buff Food below the level of its stat's first food: nothing to remind about (not a bare "0").
assert(not shows('General - Buff Food', function() level = 3 end), 'no buff food opens before level 5')

-- Mana reminders load only for the classes that have mana (the one class condition on General auras).
for _, id in ipairs({'General - Mana Pots', 'General - Use Mana Potion'}) do
  local _, d = built(id)
  local classes = {}
  for class, on in pairs(d.load.class.multi) do if on then classes[#classes + 1] = class end end
  table.sort(classes)
  assert(d.load.use_class == false and table.concat(classes, ',') == 'DRUID,HUNTER,MAGE,PALADIN,PRIEST,SHAMAN,WARLOCK', id .. ': ' .. table.concat(classes, ','))
end
-- What an aura remembers for its player never reaches the source.
do
  local cleaned = repo.clean({id = 'x', information = {saved = 'abc', other = 1}})
  assert(cleaned.information.saved == nil and cleaned.information.other == 1)
end

-- The Combat backdrop is one flat colour: a tiny white texture stretched with plain clamping (clamping
-- "to black" fades it toward the edges, which read as a gradient in the client).
do
  local _, bg = built('General - Combat Backdrop')
  assert(bg.textureWrapMode == 'CLAMP' and bg.texture == 'Interface\\Buttons\\WHITE8X8')
end

-- Every icon aura whose first trigger cannot name an icon by itself has a stand-in, so the list in /fa
-- shows a picture and not a question mark.
for _, e in ipairs(auras.entries) do
  if not e.ref and e.data.regionType == 'icon' then
    local first = e.data.triggers[1].trigger
    local names = first.type == 'item' or first.type == 'spell' or first.type == 'aura2'
    assert(names or (e.data.displayIcon ~= nil and e.data.displayIcon ~= ''), e.data.id .. ': no icon for the /fa list (set displayIcon)')
  end
end

-- A Combat aura's own icon (displayIcon) is the one /fa lists, its first trigger naming none: each
-- action has its own, an item's from the repository's tables where they know it, and no two
-- actions share one. PENDING still have Ice Block's (135841), copied from its aura: their spell's
-- icon is not in the repository; fill it in from game data (make gamedata) and take it off here.
do
  local ICE_BLOCK = 135841
  local PENDING = {}
  for _, id in ipairs({
    'Druid - Use Barkskin', 'Druid - Use Dash', 'Druid - Use Frenzied Regeneration', 'Druid - Use Innervate',
    "Druid - Use Nature's Swiftness", 'Hunter - Use Deterrence', 'Hunter - Use Disengage',
    'Hunter - Use Feign Death', 'Hunter - Use Rapid Fire', 'Paladin - Use Blessing of Protection',
    'Paladin - Use Divine Protection', 'Paladin - Use Divine Shield', 'Paladin - Use Hammer of Justice',
    'Paladin - Use Lay on Hands', 'Priest - Use Desperate Prayer', 'Priest - Use Fade',
    'Priest - Use Inner Focus', 'Priest - Use Power Word: Shield', 'Priest - Use Psychic Scream',
    'Rogue - Use Blind', 'Rogue - Use Evasion', 'Rogue - Use Gouge', 'Rogue - Use Sprint', 'Rogue - Use Vanish',
    'Shaman - Use Grounding Totem', 'Shaman - Use Mana Tide Totem', "Shaman - Use Nature's Swiftness",
    'Shaman - Use Stoneclaw Totem', 'Warlock - Use Death Coil', 'Warlock - Use Howl of Terror',
    'Warlock - Use Life Tap', 'Warlock - Use Shadow Ward', 'Warrior - Use Berserker Rage',
    'Warrior - Use Intimidating Shout', 'Warrior - Use Last Stand', 'Warrior - Use Retaliation',
    'Warrior - Use Shield Wall',
    'Mage - Use Combat Blink', 'Mage - Use Frost Nova', 'Mage - Use Counterspell', 'Mage - Use Cold Snap',
    'Mage - Use Arcane Power', 'Mage - Use Combustion', 'Priest - Use Power Infusion', 'Priest - Use Silence',
    'Rogue - Use Kick', 'Rogue - Use Kidney Shot', 'Rogue - Use Adrenaline Rush', 'Rogue - Use Blade Flurry',
    'Rogue - Use Cold Blood', 'Warrior - Use Bloodrage', 'Warrior - Use Death Wish', 'Warrior - Use Recklessness',
    'Warrior - Use Pummel', 'Warlock - Use Fel Domination', 'Warlock - Use Amplify Curse',
    'Hunter - Use Bestial Wrath', 'Hunter - Use Scatter Shot', 'Hunter - Use Intimidation', 'Druid - Use Bash',
    'Druid - Use Challenging Roar', 'Druid - Use Rebirth', 'Paladin - Use Divine Favor',
    'Paladin - Use Blessing of Freedom', 'Paladin - Use Repentance', 'Shaman - Use Elemental Mastery',
    'Shaman - Use Earth Shock',
    'Warrior - Use Shield Bash', 'Warrior - Use Challenging Shout',
    'Hunter - Use Freezing Trap',
    "Druid - Use Nature's Grasp",
  }) do PENDING[id] = true end
  local function icons(list) local s = {}; for _, t in ipairs(list) do s[t.icon] = true end; return s end
  local KNOWN = {
    ['General - Use Health Potion'] = icons(T.lines.healing), ['General - Use Mana Potion'] = icons(T.lines.mana),
    ['Mage - Use Mana Gem'] = icons(load('mage-spells', env).gems),
    ['General - Use Healthstone'] = {[load('healthstones', env).icon] = true},
    ['General - Use Bandage'] = {[select(2, built('General - Bandages')).displayIcon] = true},
    ['Mage - Use Ice Block'] = {[ICE_BLOCK] = true},
  }
  local owner = {}
  for _, action in ipairs(load('setting-list').combat) do
    local id = action[2]
    local icon = select(2, built(id)).displayIcon
    if PENDING[id] then
      assert(icon == ICE_BLOCK, id .. ' has its own icon now: take it off PENDING')
    else
      assert(not KNOWN[id] or KNOWN[id][icon], id .. ': not its action\'s icon: ' .. tostring(icon))
      assert(not owner[icon], id .. ' has the icon of ' .. tostring(owner[icon]))
      owner[icon] = id
    end
  end
end

-- Campfire Kits: "Tier to stock", one tier lower by default; with only the first kit in reach that one
-- is asked for (never nothing).
do
  local def, d = built('General - Campfire Kits')
  assert(defaults(d.id).tier == 2)
  local g = skillGame(data.copy(d.config)); g.aura_env.id = d.id
  local run = trigger(def, g)
  local function kit(cooking, choice, carried)
    counts = carried or {}
    skillList = {{'Cooking', false, cooking}}
    g.aura_env.config.tier = choice
    local states = {}
    run(states)
    return states[''] and states[''].show and states[''].itemId or '-', states[''] and states[''].note
  end
  assert(kit(250, 2) == 279961, 'cooking 250: Expert is the best, Journeyman is stocked')
  assert(kit(250, 1) == 279974 and kit(250, 5) == 279981, 'best, and lowest')
  assert(kit(153, 2) == 279981, 'cooking 153: Journeyman is the best, Basic is stocked')
  assert(kit(50, 2) == 279981 and kit(50, 4) == 279981, 'only Basic in reach: Basic is still asked for')
  local _, note = kit(250, 2)
  assert(note:find('\n> Journeyman Campfire Kit (skill 90)', 1, true) and note:find('\n+ Expert Campfire Kit (skill 220)', 1, true), note)
  assert(kit(250, 2, {[279974] = 20}) == '-', 'a better kit that you carry counts')
  counts, skillList = {}, {}
end

-- No aura of the pack takes a key from the player: buttons are clicked, never bound.
for _, e in ipairs(auras.entries) do
  local f = io.open(e.dir .. '/code/action-init.lua', 'rb')
  if f then
    local text = f:read('*a'); f:close()
    assert(not text:find('binding%s*=') and not text:find('SetOverrideBinding', 1, true), e.data.id .. ' binds a key')
  end
end

-- Tooltips on the buff icons: the Pet icon shows the familiar scroll a click would use, and the Oil icon
-- tells the tooltip how many charges the oil has (for the price of one use).
do
  local pet = built('General - Pet')
  assert(pet.actions.init.custom:find('tooltipItem', 1, true) and pet.actions.init.custom:find('env.petItem', 1, true))
  local O = load('oil-tiers')
  assert(O.charges(20750) == 5 and O.charges(20748) == 5 and O.charges(23123) == 1, 'five charges, except the single-use Blessed Wizard Oil')
  assert(built('General - Oil').triggers[1].trigger.custom:find('charges = oils.charges(id)', 1, true))
end

-- Shopping list: the reminders publish what they are short of, and the panel beside the auction window
-- lists it, priced, with a click that searches.
do
  -- stock.update publishes an entry while you are short of a full stock, with what clears the reminder
  -- while it shows, and takes it back at a full stock
  local S = load('stock', setmetatable({C_Item = {}}, {__index = _G}))
  local a, b = {}, {}
  _G.TrapAurasShort = nil
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 3, true, 'Pot', 1, {itemId = 929})
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 0, true, 'Oil', 1, {itemId = 20750})
  assert(_G.TrapAurasShort[a].id == 929 and _G.TrapAurasShort[a].need == 7 and _G.TrapAurasShort[b].need == 10)
  assert(_G.TrapAurasShort[a].town == 5 and _G.TrapAurasShort[b].town == 8, 'the amounts to the in-town minimum of 8')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 9, true, 'Pot', 1, {itemId = 929})
  assert(not (a[''] and a[''].show), 'above the town stock: no reminder')
  assert(_G.TrapAurasShort[a].need == 1 and _G.TrapAurasShort[a].town == 0 and _G.TrapAurasShort[a].out == 0, 'but still 1 below the maximum, with nothing more to reach the minimums')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 10, true, 'Pot', 1, {itemId = 929})
  assert(_G.TrapAurasShort[a] == nil, 'stocked up: off the list')
  S.hide(b); assert(_G.TrapAurasShort[b] == nil, 'a hidden reminder is off the list')
  do   -- a reminder that counts charges is short of whole items on the lists: 8 charges of a 5-charge oil is 2 oils
    local o = {}
    S.update(o, {critical = 4, town = 8, max = 10, grace = 6}, 2, true, 'Wizard Oil', 1, {itemId = 20750, stack = 5})
    assert(o[''].need == 8 and _G.TrapAurasShort[o].need == 2 and _G.TrapAurasShort[o].town == 2 and _G.TrapAurasShort[o].out == 1, 'below the maximum by 8 charges (6 to the in-town minimum, 2 to the out-of-town one): 2 oils, 2, 1')
    S.update(o, {critical = 4, town = 8, max = 10, grace = 6}, 6, true, 'Wizard Oil', 1, {itemId = 20750, stack = 5})
    assert(_G.TrapAurasShort[o].need == 1 and _G.TrapAurasShort[o].town == 1 and _G.TrapAurasShort[o].out == 0, 'below the maximum by 4 charges (2 to the in-town minimum): 1 oil')
    S.hide(o)
  end
  do   -- what you make yourself is never on the list
    local c = {}
    S.update(c, {critical = 4, town = 8, max = 10, grace = 6}, 0, true, 'Conjured Water', 1, {itemId = 8077, made = true})
    assert(c[''].show and _G.TrapAurasShort[c] == nil, 'conjured: reminded about, not shopped for')
    for _, id in ipairs({'Mage - Conjured Food', 'Mage - Conjured Water'}) do
      assert(built(id).triggers[1].trigger.custom:find('made = true', 1, true), id .. ' is marked as made')
    end
  end
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 3, false, 'Pot', 1, {itemId = 929})
  assert(_G.TrapAurasShort[a].out == 1 and _G.TrapAurasShort[a].town == 5 and _G.TrapAurasShort[a].need == 7, 'the amounts to the out-of-town minimum (4), the in-town minimum (8) and the maximum (10)')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 6, false, 'Pot', 1, {itemId = 929})
  assert(_G.TrapAurasShort[a].out == 0 and _G.TrapAurasShort[a].town == 2 and _G.TrapAurasShort[a].need == 4, 'a dash for an amount already reached')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 3, false, 'Pot', 1, {itemId = 929})
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 3, true, 'Pot', 1, {itemId = 929})
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 6, true, 'Oil', 1, {itemId = 20750})
  -- the panel
  local def, d = built('General - Shopping List')
  assert(d.alpha == 0 and def.actions.init.do_custom, 'the aura itself shows nothing')
  local function widget()
    local w = {shown = true, scripts = {}, events = {}}
    local function quiet() end
    setmetatable(w, {__index = function(_, k) if type(k) == 'string' and k:match('^%u') then return quiet end end})   -- methods only
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:SetShown(on) self.shown = on and true or false end
    function w:SetWidth(width) self.width = width end
    function w:GetStringWidth() return #(self.text or '') * 6 end   -- 6 a character, near enough
    function w:SetText(text) self.text = text end
    function w:SetTextColor(r, g, b) self.red = g < 0.5 end
    function w:SetHeight(h) self.height = h end
    function w:SetPoint(...) self.point = {...} end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:RegisterEvent(event) self.events[event] = true end
    function w:CreateTexture() return widget() end
    function w:CreateFontString() return widget() end
    return w
  end
  shopClock = 100
  local frames, later, searched = {}, {}, nil
  local window = widget(); window.shown = false
  local env = sandbox(setmetatable({
    UIParent = {}, AuctionFrame = window,
    CreateFrame = function(kind, name) local f = widget(); f.kind = kind; frames[#frames + 1] = f; if name then _G[name] = f end; return f end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = {GetItemNameByID = function(id) return id == 929 and 'Healing Potion' or 'Wizard Oil' end, GetItemIconByID = function(id) return id end},
    GetItemInfo = function(id) return id == 929 and 'Healing Potion' or 'Wizard Oil', 'link:' .. id end,
    GetMoney = function() return 43839 end,
    GetTime = function() return shopClock end,
    Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(_, id) return id == 929 and 100 or nil end,
      MultiSearchExact = function(_, terms) searched = terms[1] end,
      MultiSearchAdvanced = function(_, terms)
        local parts = {}
        for _, term in ipairs(terms) do parts[#parts + 1] = term.searchString .. ' x' .. term.quantity .. (term.isExact and ' exact' or '') end
        searched = table.concat(parts, ', ')
      end}}},
    GameTooltip = widget(), aura_env = {id = 'General - Shopping List'},
  }, {__index = _G}))
  env._G = env
  _G.TrapAurasShoppingList = nil
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local panel = _G.TrapAurasShoppingList
  assert(panel and panel.events.AUCTION_HOUSE_SHOW and panel.events.AUCTION_HOUSE_CLOSED and not panel.shown, 'nothing while the auction window is closed')
  window.shown = true
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(panel.shown and #panel.rows == 2, 'two things short: two lines')
  local potion, oil = panel.rows[1], panel.rows[2]
  assert(potion.item == 929 and potion.text.text == 'Healing Potion' and oil.item == 20750 and oil.text.text == 'Wizard Oil')
  local DASH = '|cff808080-|r'
  assert(potion.out.count == 1 and potion.town.count == 5 and potion.town.qty.text == '5x' and potion.town.text.text:find('^5|T') and potion.max.qty.text == '7x' and potion.max.text.text:find('^7|T'),
    'three amounts, each a count and a cost in columns of their own: to the out-of-town minimum, the in-town minimum and the maximum: ' .. tostring(potion.town.text.text))
  assert(oil.out.qty.text == DASH and oil.town.qty.text == '2x' and oil.town.text.text:find('no price', 1, true) and oil.max.qty.text == '4x', 'a dash where already there; no price known: the counts, and "no price"')
  assert(panel.heads.out.text == 'To min out' and panel.heads.town.text == 'To min town' and panel.heads.max.text == 'To max', 'the headings')
  assert(not potion.max.text.red and not panel.sums.max.text.red, 'affordable sums are white')
  assert(panel.sums.out.text.text:find('^1|T') and panel.sums.town.text.text:find('^5|T') and panel.sums.max.text.text:find('^7|T') and panel.gold.text:find('^4|T'), 'the three totals, and the gold you have (4g 38s 39c)')
  assert(panel.point[2] == window and panel.point[3] == 'TOPRIGHT', 'docked to the right of the auction window')
  -- the name column takes the longest name (Healing Potion, 14 x 6 = 84 here, less than the narrowest of
  -- 100), and the panel is no wider than that and the three amounts: 2 x 10 + 18 + 2 + 100 + 3 x 108
  assert(panel.width == 464 and potion.width == 444, 'as narrow as the names allow: ' .. tostring(panel.width))
  potion.max.scripts.OnClick(potion.max); assert(searched == 'Healing Potion x7 exact', 'the amount to the maximum: ' .. tostring(searched))
  potion.town.scripts.OnClick(potion.town); assert(searched == 'Healing Potion x7 exact', 'a second click within two seconds starts no second search')
  shopClock = shopClock + 3
  potion.town.scripts.OnClick(potion.town); assert(searched == 'Healing Potion x5 exact', 'the amount to the in-town minimum: ' .. tostring(searched))
  -- a click on the name is the smallest amount there is; a click on a total searches for everything in that column
  shopClock = shopClock + 3; searched = nil
  potion.scripts.OnClick(potion); assert(searched == 'Healing Potion x1 exact', 'the name: the amount to the out-of-town minimum')
  shopClock = shopClock + 3
  oil.scripts.OnClick(oil); assert(searched == 'Wizard Oil x2 exact', 'no amount to the out-of-town minimum: the one to the in-town minimum')
  shopClock = shopClock + 3
  panel.sums.max.scripts.OnClick(panel.sums.max); assert(searched == 'Healing Potion x7 exact, Wizard Oil x4 exact', 'the total to the maximum: every item: ' .. tostring(searched))
  shopClock = shopClock + 3
  panel.sums.town.scripts.OnClick(panel.sums.town); assert(searched == 'Healing Potion x5 exact, Wizard Oil x2 exact', 'the total to the in-town minimum: every item')
  shopClock = shopClock + 3
  panel.sums.out.scripts.OnClick(panel.sums.out); assert(searched == 'Healing Potion x1 exact', 'the total to the out-of-town minimum: what is below it')
  -- with Shift, a tooltip line for each amount, by its full name
  do
    local lines = {}
    local tip = env.GameTooltip
    local was = tip.AddDoubleLine
    tip.AddDoubleLine = function(_, left) lines[#lines + 1] = left end
    env.IsShiftKeyDown = function() return true end
    local describe = potion.scripts.OnEnter
    if describe then pcall(describe, potion) end
    tip.AddDoubleLine, env.IsShiftKeyDown = was, nil
    do
      assert(#lines == 3, 'a line for each amount: ' .. #lines)
      assert(lines[1]:find('^To the out%-of%-town minimum') and lines[2]:find('^To the in%-town minimum') and lines[3]:find('^To the maximum'), 'the tooltip names each amount: ' .. table.concat(lines, ' | '))
    end
  end
  -- a right-click ignores an item: last, no amounts, out of the totals and the clicks, kept in aura_env.saved
  potion.scripts.OnClick(potion, 'RightButton')
  assert(env.aura_env.saved.ignored[929] and panel.rows[2].item == 929 and panel.rows[1].item == 20750, 'ignored: moved last')
  local ignored = panel.rows[2]   -- rows are kept by position: the potion is now the second
  assert(ignored.town.qty.text == '' and ignored.max.qty.text == '' and not panel.sums.max.text.text:find('^7|T'), 'no amounts, and not in the totals')
  shopClock = shopClock + 3; searched = nil
  ignored.scripts.OnClick(ignored, 'LeftButton'); assert(searched == nil, 'a click on an ignored line does nothing')
  panel.sums.max.scripts.OnClick(panel.sums.max); assert(searched == 'Wizard Oil x4 exact', 'the totals leave it out: ' .. tostring(searched))
  ignored.scripts.OnClick(ignored, 'RightButton')
  assert(env.aura_env.saved.ignored[929] == nil and panel.rows[1].item == 929 and potion.max.qty.text == '7x', 'a second right-click tracks it again')
  -- what is in the bank is left out: fewer to buy, and none at all once the bank covers it
  local potionEntry
  for _, entry in pairs(_G.TrapAurasShort) do if entry.id == 929 then potionEntry = entry end end
  potionEntry.banked = 3
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(panel.rows[1].item == 929 and panel.rows[1].max.qty.text == '4x' and panel.rows[1].town.qty.text == '2x' and panel.rows[1].out.qty.text == DASH, 'three banked: 4 and 2 to buy: ' .. tostring(panel.rows[1].max.qty.text))
  potionEntry.banked = 7
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(panel.rows[1].item == 20750 and not panel.rows[2].shown, 'the bank covers it: off the list')
  potionEntry.banked = nil
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  shopClock = shopClock + 3
  -- a sum that is more than the gold you have is red, totals included
  env.GetMoney = function() return 600 end
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(not potion.town.text.red and potion.max.text.red and not panel.sums.town.text.red and panel.sums.max.text.red, '5s is affordable with 6s, 7s is not')
  env.GetMoney = function() return 43839 end
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 10, true, 'Oil', 1, {itemId = 20750})
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(panel.rows[2].shown == false and panel.rows[1].shown, 'bought: that line goes')
  -- a price nobody knows: "no price", and the column's total says it is missing one
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 6, true, 'Oil', 1, {itemId = 20750})
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(panel.sums.max.text.text:find('+ ?', 1, true), 'a total missing a price says so: ' .. tostring(panel.sums.max.text.text))
  -- nothing to reach in the minimums anywhere (both above them, below the maximum): only the maximum column
  assert(panel.heads.out.shown and panel.rows[1].out.shown and panel.heads.town.shown, 'something to reach: the columns are there')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 9, true, 'Pot', 1, {itemId = 929})
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 9, true, 'Oil', 1, {itemId = 20750})
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end; later = {}
  assert(panel.shown and panel.rows[1].shown and panel.rows[2].shown, 'both still listed, a maximum away')
  assert(not panel.heads.out.shown and not panel.sums.out.shown and not panel.rows[1].out.shown and not panel.heads.town.shown and panel.heads.max.shown, 'and only the maximum column')
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 10, true, 'Oil', 1, {itemId = 20750})
  window.shown = false
  panel.scripts.OnEvent(); for _, fn in ipairs(later) do fn() end
  assert(not panel.shown, 'the auction window closed: the list goes')
  -- at a vendor: only what it sells, at its price, and a click buys
  do
    later = {}
    local rune, water = setmetatable({}, {__mode = 'k'}), {}
    S.update(rune, {critical = 4, town = 8, max = 30, grace = 6}, 3, true, 'Rune', 1, {itemId = 17031})
    S.update(water, {critical = 4, town = 8, max = 20, grace = 6}, 3, true, 'Water', 1, {itemId = 159})
    local shop = widget()
    local bought = {}
    env.MerchantFrame = shop
    env.GetMerchantNumItems = function() return 3 end
    env.GetMerchantItemID = function(i) return ({17031, 159, 4540})[i] end
    env.GetMerchantItemInfo = function(i) return 'x', 1, ({1000, 125, 25})[i], ({1, 5, 1})[i], -1 end
    env.GetMerchantItemMaxStack = function(i) return ({20, 1, 20})[i] end
    env.BuyMerchantItem = function(i, n) bought[#bought + 1] = i .. 'x' .. n end
    panel.scripts.OnEvent(nil, 'MERCHANT_SHOW'); for _, fn in ipairs(later) do fn() end; later = {}
    assert(panel.events.MERCHANT_SHOW and panel.events.MERCHANT_CLOSED)
    local shownRows = {}
    for _, r in ipairs(panel.rows) do if r.shown then shownRows[#shownRows + 1] = r end end
    assert(panel.shown and #shownRows == 2 and panel.point[2] == shop, 'beside the vendor window: the rune and the water it sells, not the potion it does not: ' .. #shownRows)
    local byItem = {}
    for _, r in ipairs(shownRows) do byItem[r.item] = r end
    assert(byItem[17031].max.count == 27 and byItem[17031].town.count == 5 and byItem[17031].max.text.text:find('^2|T'), 'the vendor price: 27 runes at 10s are 2g 70s: ' .. tostring(byItem[17031].max.text.text))
    shopClock = shopClock + 3
    byItem[17031].max.scripts.OnClick(byItem[17031].max)
    assert(table.concat(bought, ' ') == '1x20 1x7', 'a click buys the amount, a stack at a time: ' .. table.concat(bought, ' '))
    bought = {}; shopClock = shopClock + 1
    byItem[17031].max.scripts.OnClick(byItem[17031].max); assert(#bought == 0, 'a second click straight after buys nothing')
    shopClock = shopClock + 3
    byItem[159].town.scripts.OnClick(byItem[159].town)
    assert(table.concat(bought, ' ') == '2x1', 'sold five at a time: 5 waters are one purchase: ' .. table.concat(bought, ' '))
    bought = {}; shopClock = shopClock + 3
    panel.sums.town.scripts.OnClick(panel.sums.town)
    table.sort(bought); assert(table.concat(bought, ' ') == '1x5 2x1', 'a total buys the column (to the in-town minimum)')
    shop.shown = false
    panel.scripts.OnEvent(nil, 'MERCHANT_CLOSED'); for _, fn in ipairs(later) do fn() end
    assert(not panel.shown)
    env.MerchantFrame = nil
  end
  _G.TrapAurasShort, _G.TrapAurasShoppingList = nil, nil
end

-- Nothing in Combat loads while you are on a flight path (ForeverAuras' "On Taxi" load condition, which
-- is `vehicle`): the icons and their backdrop are of no use in the air.
for _, e in ipairs(auras.entries) do
  if not e.ref and e.path:find('/combat/', 1, true) and e.path:match('aura%.lua$') then
    assert(e.data.load.use_vehicle == false, e.data.id .. ' loads on a flight path')
  end
end

-- Combat is one set: the icons share a size and a zoom (Evocation's art has a wide border, so that one
-- is zoomed in as its cooldown icon is), and everything in it, the backdrop too, loads
-- on the same terms (alive, not on a flight path, and also in a boss fight).
do
  local zoom, width, height
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.path:find('/combat/', 1, true) and e.path:match('aura%.lua$') then
      local d = e.data
      assert(d.load.use_alive == true and d.load.use_vehicle == false and d.load.use_encounter == nil, d.id .. ': load conditions differ from the rest of Combat')
      if d.regionType == 'icon' then
        local own = (d.id == 'Mage - Apply Evocate' or d.id == 'Mage - Apply Evocate Placeholder') and 0.35
        zoom, width, height = zoom or (not own and d.zoom) or nil, width or d.width, height or d.height
        assert(d.zoom == (own or zoom or d.zoom) and d.width == width and d.height == height, d.id .. ': size or zoom differs from the other Combat icons')
      end
    end
  end
end

-- Comprehend Scrolls shows the picture of the scrolls it looks for (its trigger names no icon, so the
-- stand-in is the icon you see in play); a stand-in icon that an aura already had must not be replaced.
do
  local _, d = built('Mage - Comprehend Scrolls')
  assert(tostring(d.displayIcon) == '237446', 'the comprehension scroll icon: ' .. tostring(d.displayIcon))
  local _, i = built('Mage - Imbue Scrolls')
  assert(tostring(i.displayIcon) == '4549168')
end

-- Bank list: beside the bank, what the reminders are short of that is in it, and clicks that take it.
do
  local def = built('General - Bank List')
  local function widget()
    local w = {shown = true, scripts = {}, events = {}}
    local function quiet() end
    setmetatable(w, {__index = function(_, k) if type(k) == 'string' and k:match('^%u') then return quiet end end})
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:SetShown(on) self.shown = on and true or false end
    function w:SetText(text) self.text = text end
    function w:GetStringWidth() return #(self.text or '') * 6 end
    function w:SetPoint(...) self.point = {...} end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:RegisterEvent(event) self.events[event] = true end
    function w:CreateTexture() return widget() end
    function w:CreateFontString() return widget() end
    return w
  end
  -- the bank (-1) holds 20 Healing Potions in one stack and 3 in another; the bags (0) have two
  -- empty slots and 1 potion. A move lands at once.
  local bags = {[-1] = {{929, 20}, {929, 3}}, [0] = {{929, 1}, false, false}}
  local cursor, later, moves = nil, {}, {}
  local function info(bag, slot) local i = bags[bag] and bags[bag][slot]; return i and {itemID = i[1], stackCount = i[2]} or nil end
  local bank = widget(); function bank:IsVisible() return self.visible end
  local env = sandbox(setmetatable({
    UIParent = {}, BankFrame = bank, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0, NUM_BANKBAGSLOTS = 0,
    CreateFrame = function(_, name) local w = widget(); if name then _G[name] = w end; return w end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = {GetItemNameByID = function() return 'Healing Potion' end, GetItemIconByID = function(id) return id end,
      GetItemCount = function(id) local n = 0; for _, i in ipairs(bags[0]) do if i and i[1] == id then n = n + i[2] end end; return n end},
    C_Container = {
      GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
      GetContainerItemInfo = info,
      SplitContainerItem = function(bag, slot, n) local i = bags[bag][slot]; i[2] = i[2] - n; cursor = {i[1], n}; moves[#moves + 1] = 'split ' .. n end,
      PickupContainerItem = function(bag, slot)
        if cursor then bags[bag][slot] = cursor; cursor = nil; moves[#moves + 1] = 'put ' .. bag .. ':' .. slot
        else cursor = bags[bag][slot]; bags[bag][slot] = false; moves[#moves + 1] = 'pick ' .. bag .. ':' .. slot end
      end,
    },
    GameTooltip = widget(), aura_env = {id = 'General - Bank List'},
  }, {__index = _G}))
  env._G = env
  local a = {}
  _G.TrapAurasShort = setmetatable({[a] = {id = 929, need = 7, out = 1, town = 5}}, {__mode = 'k'})
  _G.TrapAurasBankList = nil
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local panel = _G.TrapAurasBankList
  local function settle() for _ = 1, 100 do local run = later; later = {}; for _, fn in ipairs(run) do fn() end end end
  assert(not panel.shown, 'nothing until the bank opens')
  bank.visible = true
  panel.scripts.OnEvent(panel, 'BANKFRAME_OPENED'); settle()
  local line = panel.rows[1]
  assert(panel.shown and line.item == 929 and line.out.text.text == '1x' and line.town.text.text == '5x' and line.max.text.text == '7x', 'below the maximum by 7 (1 and 5 to the minimums), and the bank holds 23')
  assert(panel.takes.out.shown and panel.takes.town.shown and panel.takes.max.shown and panel.takes.out.text.text == 'To min out'
    and panel.takes.town.text.text == 'To min town' and panel.takes.max.text.text == 'To max' and panel.heads.max.text == 'To max', 'a button under each column')
  -- to the maximum: 7 split off the bank's stack of 20 into an empty bag slot
  line.max.scripts.OnClick(line.max); settle()
  assert(table.concat(moves, ', ') == 'split 7, put 0:2' and bags[0][2][2] == 7 and bags[-1][1][2] == 13, table.concat(moves, ', '))
  -- what is wanted is in the bags: nothing to take, the panel goes
  _G.TrapAurasShort = setmetatable({}, {__mode = 'k'})
  panel.scripts.OnEvent(panel, 'BAG_UPDATE_DELAYED'); settle()
  assert(not panel.shown, 'nothing short: no panel')
  -- 25 wanted: the stack of 20 (now 13) and the 3 go whole, one per step, until the bags are full
  moves = {}
  _G.TrapAurasShort = setmetatable({[a] = {id = 929, need = 25, out = 0, town = 0}}, {__mode = 'k'})
  panel.scripts.OnEvent(panel, 'BAG_UPDATE_DELAYED'); settle()
  assert(not panel.takes.out.shown and not panel.heads.out.shown and not panel.takes.town.shown and panel.rows[1].max.text.text == '16x', 'nothing to reach in the minimums: those columns and their buttons go; the bank holds 16')
  panel.takes.max.scripts.OnClick(panel.takes.max); settle()
  assert(table.concat(moves, ', ') == 'pick -1:1, put 0:3', 'one whole stack, then no empty slot left: it stops: ' .. table.concat(moves, ', '))
  -- over the maximum: 8 to put in the bank, a "surplus" column alone; they go a stack at a time into the
  -- bank's empty slots, until it has none
  moves = {}
  _G.TrapAurasShort = setmetatable({}, {__mode = 'k'})
  _G.TrapAurasSurplus = setmetatable({[a] = {id = 929, extra = 8, per = 1}}, {__mode = 'k'})
  panel.scripts.OnEvent(panel, 'BAG_UPDATE_DELAYED'); settle()
  line = panel.rows[1]
  assert(panel.shown and line.put.text.text == '8x' and panel.heads.put.shown and panel.heads.put.text == 'surplus' and not panel.heads.max.shown and panel.takes.put.text.text == 'Bank all', 'surplus: 8')
  panel.takes.put.scripts.OnClick(panel.takes.put); settle()
  assert(table.concat(moves, ', ') == 'pick 0:1, put -1:1', 'the bags\' first stack (1), then the bank is full: ' .. table.concat(moves, ', '))
  -- a free slot in a profession bag (a reagent bag) is not one: nothing more moves
  moves = {}
  bags[-1][1] = false
  env.C_Container.GetContainerNumFreeSlots = function(bag) return 1, bag == -1 and 1024 or 0 end
  panel.scripts.OnEvent(panel, 'BAG_UPDATE_DELAYED'); settle()
  panel.takes.put.scripts.OnClick(panel.takes.put); settle()
  assert(#moves == 0, 'the only free slot is in a reagent bag: ' .. table.concat(moves, ', '))
  env.C_Container.GetContainerNumFreeSlots = nil
  -- a client that names its bags: the bank is its character bank tabs (6 on), not -1 (the Keyring);
  -- the reagent bag (5) never takes what comes out of the bank
  moves = {}
  env.Enum = {BagIndex = {Keyring = -1, ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7}}
  local kept = bags[-1]
  bags[-1] = {false, false}                                               -- an empty keyring
  bags[6] = {false}                                                       -- the bank, one free slot
  panel.scripts.OnEvent(panel, 'BAG_UPDATE_DELAYED'); settle()
  panel.takes.put.scripts.OnClick(panel.takes.put); settle()
  assert(moves[2] == 'put 6:1', 'into the bank tab, not the keyring: ' .. table.concat(moves, ', '))
  env.Enum, bags[-1], bags[6] = nil, kept, nil
  -- an item with charges is left to the surplus mail
  _G.TrapAurasSurplus = setmetatable({[a] = {id = 929, extra = 8, per = 5}}, {__mode = 'k'})
  panel.scripts.OnEvent(panel, 'BAG_UPDATE_DELAYED'); settle()
  assert(not panel.shown, 'charges: not listed')
  _G.TrapAurasSurplus = nil
  bank.visible = false
end

-- Mail list: beside the mailbox, what the reminders are short of that is in the mail. It only lists.
do
  local def, d = built('General - Mail List')
  assert(d.alpha == 0 and def.actions.init.do_custom)
  local code = def.actions.init.custom
  assert(not code:find('AutoLootMail', 1, true) and not code:find('MailFrame', 1, true) and not code:find('DeleteInboxItem', 1, true), 'nothing is deleted, and the mail window is not touched')
  local function widget()
    local w = {shown = true, scripts = {}, events = {}}
    local function quiet() end
    setmetatable(w, {__index = function(_, k) if type(k) == 'string' and k:match('^%u') then return quiet end end})
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:SetText(text) self.text = text end
    function w:SetPoint(...) self.point = {...} end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:RegisterEvent(event) self.events[event] = true end
    function w:CreateTexture() return widget() end
    function w:CreateFontString() return widget() end
    return w
  end
  local later, taken, blocked = {}, {}, false
  local took, full, slow = {}, false, false
  -- three mails: two Healing Potions, a stack that asks for payment, and something nobody is short of
  local mails = {{cod = 0, {929, 5}, {929, 3}}, {cod = 500, {929, 20}}, {cod = 0, {4306, 20}, {20750, 1}}}
  local inbox = widget()
  function inbox:IsVisible() return self.visible end
  inbox.hooks = {}
  function inbox:HookScript(name, fn) self.hooks[name] = fn end

  local function parent(f) function f:SetParent(p) self.parent = p end function f:GetParent() return self.parent end return f end
  local env = sandbox(setmetatable({
    UIParent = {}, InboxFrame = inbox,
    CreateFrame = function(kind, name) local f = parent(widget()); if name then _G[name] = f end; return f end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = {GetItemNameByID = function(id) return id == 929 and 'Healing Potion' or 'Wizard Oil' end, GetItemIconByID = function(id) return id end},
    GetInboxNumItems = function() return #mails, #mails end,
    GetInboxHeaderInfo = function(i) return nil, nil, 'sender', 'subject', mails[i].money or 0, mails[i].cod end,
    GetInboxInvoiceInfo = function(i) return mails[i].invoice end,
    TakeInboxMoney = function(i) taken[#taken + 1] = i; if not blocked then mails[i].money = 0 end end,
    TakeInboxItem = function(i, slot)
      took[#took + 1] = mails[i][slot][1] .. 'x' .. mails[i][slot][2]
      if full then return end
      -- slow: the inbox shows the take only a little later, as in the client
      if slow then later[#later + 1] = function() later[#later + 1] = function() mails[i][slot] = nil end end else mails[i][slot] = nil end
    end,
    GetInboxItem = function(i, slot) local a = mails[i][slot]; if a then return 'name', a[1], 1, a[2] end end,
    GameTooltip = widget(), aura_env = {id = 'General - Mail List'},
  }, {__index = _G}))
  env._G = env
  local a, b = {}, {}
  _G.TrapAurasShort = setmetatable({[a] = {id = 929, need = 7, out = 1, town = 5}, [b] = {id = 20750, need = 4, out = 0, town = 2}}, {__mode = 'k'})
  _G.TrapAurasMailList = nil
  setfenv(data.compile(code, 'init'), env)()
  local panel = _G.TrapAurasMailList
  assert(panel.parent == inbox, 'a child of the inbox, so it hides with it')
  local function fire(event) panel.scripts.OnEvent(panel, event); for _, fn in ipairs(later) do fn() end; later = {} end
  assert(panel.events.MAIL_SHOW and panel.events.MAIL_CLOSED and panel.events.MAIL_INBOX_UPDATE and not panel.shown, 'nothing until the mailbox opens')
  inbox.visible = true
  fire('MAIL_SHOW')
  assert(panel.shown and #panel.rows == 2 and panel.point[2] == inbox, 'two wanted items are in the mail; beside the inbox')
  assert(panel.rows[1].text.text == 'Healing Potion' and panel.rows[1].mail.text == '8x' and panel.rows[1].out.text == '1x' and panel.rows[1].town.text == '5x' and panel.rows[1].max.text == '7x', 'eight in free mail (the cash-on-delivery stack is not counted), seven to the maximum: ' .. tostring(panel.rows[1].mail.text))
  assert(panel.rows[2].text.text == 'Wizard Oil' and panel.rows[2].mail.text == '1x' and panel.rows[2].out.text == '|cff808080-|r' and panel.rows[2].max.text == '4x', 'a dash where already there')
  assert(panel.heads.out.text == 'To min out' and panel.heads.town.text == 'To min town' and panel.heads.max.text == 'To max' and panel.heads.mail.text == 'in mail', 'the headings')
  -- Taking: a click on a line takes that item's stacks until the shortfall is covered; never the
  -- cash-on-delivery stack; "take all" does every line.
  local function settle() for _ = 1, 100 do local run = later; later = {}; for _, fn in ipairs(run) do fn() end end end
  assert(panel.all.shown, 'two lines: a "take all"')
  panel.rows[1].scripts.OnClick(panel.rows[1]); settle()
  assert(table.concat(took, ',') == '929x5,929x3' and mails[2][1][2] == 20, 'short of 7: the stack of 5, then the stack of 3 (whole stacks); the paid mail is untouched: ' .. table.concat(took, ','))
  assert(not panel.taking, 'done')
  mails[1][1], mails[1][2], took = {929, 5}, {929, 3}, {}
  _G.TrapAurasShort[a].need = 4
  fire('MAIL_INBOX_UPDATE'); panel.rows[1].scripts.OnClick(panel.rows[1]); settle()
  assert(table.concat(took, ',') == '929x5', 'short of 4: one stack of 5 is enough: ' .. table.concat(took, ','))
  mails[1][1], took = {929, 5}, {}
  _G.TrapAurasShort[a].need = 7
  fire('MAIL_INBOX_UPDATE'); panel.all.scripts.OnClick(panel.all); settle()
  table.sort(took)
  assert(table.concat(took, ',') == '20750x1,929x3,929x5', 'take all: both items: ' .. table.concat(took, ','))
  -- the inbox is slow to show a take: it still takes only what is short (seen in the client: it took
  -- every stack)
  mails[1][1], mails[1][2], mails[3][2], took, slow = {929, 5}, {929, 3}, {20750, 1}, {}, true
  mails[3][3], mails[3][4] = {929, 2}, {929, 2}
  fire('MAIL_INBOX_UPDATE'); panel.rows[1].scripts.OnClick(panel.rows[1]); settle()
  assert(table.concat(took, ',') == '929x2,929x2,929x5', 'short of 7, the inbox slow: 2 + 2 + 5, and the stack of 3 stays: ' .. table.concat(took, ','))
  mails[3][3], mails[3][4], slow = nil, nil, false
  -- full bags: nothing moves, and it gives up
  mails[1][1], mails[1][2], mails[3][2], took, full = {929, 5}, {929, 3}, {20750, 1}, {}, true
  fire('MAIL_INBOX_UPDATE'); panel.rows[1].scripts.OnClick(panel.rows[1]); settle()
  assert(#took <= 5 and not panel.taking, 'gave up after ' .. #took .. ' tries')
  full = false
  _G.TrapAurasShort[b] = nil
  fire('BAG_UPDATE_DELAYED'); assert(panel.rows[2].shown == false and panel.rows[1].shown, 'no longer short of it: that line goes')
  -- auction sales: one button collects the gold of every "auction successful" mail, one at a time
  assert(panel.sales.shown == false, 'no sales in the mail: no button')
  mails[4] = {cod = 0, invoice = 'seller', money = 12345}
  mails[5] = {cod = 0, invoice = 'buyer', money = 500}          -- an outbid refund is not a sale
  mails[6] = {cod = 0, invoice = 'seller', money = 100}
  mails[7] = {cod = 0, invoice = 'seller_temp_invoice', money = 0}
  fire('MAIL_INBOX_UPDATE')
  assert(panel.sales.shown and panel.sales.text.text == 'Collect 2 auction sales: ' .. load('restock-tip', env).money(12445), tostring(panel.sales.text.text))
  panel.sales.scripts.OnClick(panel.sales)
  assert(#taken == 1 and taken[1] == 6, 'the last sale first')
  for _ = 1, 5 do local run = later; later = {}; for _, fn in ipairs(run) do fn() end end
  assert(#taken == 2 and taken[2] == 4 and mails[5].money == 500 and not panel.collecting and panel.sales.shown == false, 'then the other; the refund is left; done')
  -- if the game does not hand the money over, it gives up after a few tries
  mails[4].money, blocked, taken = 777, true, {}
  fire('MAIL_INBOX_UPDATE'); panel.sales.scripts.OnClick(panel.sales)
  for _ = 1, 12 do local run = later; later = {}; for _, fn in ipairs(run) do fn() end end
  assert(#taken <= 5 and not panel.collecting, 'gave up after ' .. #taken .. ' tries')
  mails[4], mails[5], mails[6], mails[7], blocked = nil, nil, nil, nil, false
  -- closing the mailbox: the list goes, with or without the game's "mail closed" event
  inbox.visible = false
  panel.watch.scripts.OnUpdate(panel.watch, 0.6); assert(not panel.shown, 'the inbox is gone (closed, or the Send Mail tab): the list goes, although no event said so')
  inbox.visible = true; inbox.hooks.OnShow(); assert(panel.shown, 'back on the Inbox tab the list returns at once, with no event: the inbox says it shows')
  inbox.visible = false
  fire('MAIL_CLOSED'); assert(not panel.shown, 'the mailbox closed: the list goes')
  _G.TrapAurasShort, _G.TrapAurasMailList = nil, nil
end

-- Surplus mail: the reminders publish what they have too many of; on the Send Mail tab a button puts it
-- in the mail. Who it goes to is typed by the player, and nothing is sent: that stays the player's click.
do
  local S = load('stock', setmetatable({C_Item = {}}, {__index = _G}))
  local a, b, c = {}, {}, {}
  _G.TrapAurasSurplus = nil
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 13, true, 'Scroll', 1, {itemId = 929})
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 16, true, 'Oil', 1, {itemId = 20750, stack = 5})
  S.update(c, {critical = 4, town = 8, max = 10, grace = 6}, 30, true, 'Water', 1, {itemId = 8077, made = true})
  assert(_G.TrapAurasSurplus[a].extra == 3 and _G.TrapAurasSurplus[a].per == 1, '3 scrolls over')
  assert(_G.TrapAurasSurplus[b].extra == 6 and _G.TrapAurasSurplus[b].per == 5 and _G.TrapAurasSurplus[c] == nil, '6 charges over, five to an oil; conjured water is never mailed')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 9, true, 'Scroll', 1, {itemId = 929})
  assert(_G.TrapAurasSurplus[a] == nil, 'no longer over: off the list')
  S.update(a, {critical = 4, town = 8, max = 10, grace = 6}, 13, true, 'Scroll', 1, {itemId = 929})
  S.hide(b); assert(_G.TrapAurasSurplus[b] == nil)
  S.update(b, {critical = 4, town = 8, max = 10, grace = 6}, 16, true, 'Oil', 1, {itemId = 20750, stack = 5})

  local def, d = built('General - Surplus Mail')
  local code = def.actions.init.custom
  assert(d.alpha == 0 and next(d.config) == nil and #d.authorOptions == 0 and not code:find('SendMail%(') and not code:find('SendMailMailButton', 1, true), 'no options; the aura never sends')
  local function widget()
    local w = {shown = true, scripts = {}, events = {}}
    local function quiet() end
    setmetatable(w, {__index = function(_, k) if type(k) == 'string' and k:match('^%u') then return quiet end end})
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:SetText(text) self.text = text end
    function w:SetPoint(...) self.point = {...} end
    function w:SetScript(name, fn) self.scripts[name] = fn end
    function w:RegisterEvent(event) self.events[event] = true end
    function w:CreateTexture() return widget() end
    function w:CreateFontString() return widget() end
    return w
  end
  local later = {}
  -- The bags, as the game behaves: a split puts part of a stack on the cursor, and dropping THAT on the
  -- mail attaches the whole stack it came from (seen in the client), so a part must first be put down
  -- in an empty slot. Slot 1: a stack of 5 scrolls; 2: a stack of 8; 3 to 6: oils with 5, 5, 5 and 1
  -- charges; 7: empty.
  local bags, lines = {[1] = {929, 5}, [2] = {929, 8}, [3] = {20750, 1}, [4] = {20750, 1}, [5] = {20750, 1}, [6] = {20750, 1}}, {[6] = '1 Charge'}
  local attached, cursor, refuse, reading = {}, nil, {}, nil
  local sendFrame = widget(); sendFrame.visible = false
  sendFrame.hooks = {}
  function sendFrame:HookScript(name, fn) self.hooks[name] = fn end
  local function parent(f) function f:SetParent(p) self.parent = p end function f:GetParent() return self.parent end return f end
  function sendFrame:IsVisible() return self.visible end
  local toBox, subjectBox = widget(), widget()
  local env
  env = sandbox(setmetatable({
    UIParent = {}, SendMailFrame = sendFrame, SendMailNameEditBox = toBox, SendMailSubjectEditBox = subjectBox,
    CreateFrame = function(kind, name)
      local f = parent(widget())
      if kind == 'GameTooltip' then
        f.SetBagItem = function(_, _, slot) reading = lines[slot] end
        f.NumLines = function() return reading and 1 or 0 end
      end
      if name then _G[name] = f end
      return f
    end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    C_Item = {GetItemNameByID = function(id) return id == 929 and 'Scroll of Imbue Frost' or 'Wizard Oil' end, GetItemIconByID = function(id) return id end,
      GetItemCount = function(id) local n = 0; for _, st in pairs(bags) do if st[1] == id then n = n + st[2] end end; return n end},
    C_Container = {
      GetContainerNumSlots = function(bag) return bag == 0 and 7 or 0 end,
      GetContainerItemInfo = function(_, slot) local st = bags[slot]; return st and {itemID = st[1], stackCount = st[2], isLocked = st[3] == true} end,
      PickupContainerItem = function(_, slot)
        if cursor then                                       -- put down what is held
          assert(not bags[slot], 'dropped on a full slot')
          bags[slot] = {cursor.id, cursor.count}; cursor = nil
        else
          cursor = {id = bags[slot][1], count = bags[slot][2], whole = slot}; bags[slot] = nil
        end
      end,
      SplitContainerItem = function(_, slot, n) cursor = {id = bags[slot][1], count = n, splitFrom = slot}; bags[slot][2] = bags[slot][2] - n end,
    },
    GetSendMailItem = function(slot) return attached[slot] and 'name' or nil end,
    ClickSendMailItemButton = function(slot)
      if not cursor or refuse[cursor.id] then return end
      if cursor.splitFrom then                               -- the game takes the whole source stack
        attached[slot] = {cursor.id, cursor.count + bags[cursor.splitFrom][2]}; bags[cursor.splitFrom] = nil
      else
        attached[slot] = {cursor.id, cursor.count}
      end
      cursor = nil
    end,
    CursorHasItem = function() return cursor ~= nil end,
    ClearCursor = function() if cursor and cursor.whole then bags[cursor.whole] = {cursor.id, cursor.count} end; cursor = nil end,
    aura_env = {id = 'General - Surplus Mail', config = {}},
  }, {__index = function(_, k)
    if type(k) == 'string' and k:match('^TrapAurasScanTipTextLeft1$') then return {GetText = function() return reading end} end
    return _G[k]
  end}))
  _G.TrapAurasSurplusMail, _G.TrapAurasScanTip = nil, nil
  setfenv(data.compile(code, 'init'), env)()
  local panel = _G.TrapAurasSurplusMail
  assert(panel.parent == sendFrame, 'a child of the Send Mail tab, so it hides with it')
  local function settle() for _ = 1, 20 do local run = later; later = {}; for _, fn in ipairs(run) do fn() end end end
  local function inMail() local got = {}; for slot = 1, 12 do if attached[slot] then got[#got + 1] = attached[slot][1] .. 'x' .. attached[slot][2] end end; table.sort(got); return table.concat(got, ',') end
  assert(not panel.shown, 'nothing away from the Send Mail tab')
  sendFrame.visible = true
  sendFrame.hooks.OnShow()
  assert(panel.shown and #panel.rows == 2 and panel.point[2] == sendFrame, 'on the Send Mail tab: the two surplus items, beside the send frame')
  assert(panel.rows[1].text.text == 'Scroll of Imbue Frost' and panel.rows[1].count.text == '3x', '3 scrolls')
  assert(panel.rows[2].text.text == 'Wizard Oil' and panel.rows[2].count.text == '2x', '6 surplus charges is two oils: the full one and the one with 1 charge: ' .. tostring(panel.rows[2].count.text))
  assert(panel.go.text.text == 'Put these in the mail', tostring(panel.go.text.text))
  panel.go.scripts.OnClick(panel.go); settle()
  assert(inMail() == '20750x1,20750x1,929x3', 'exactly 3 scrolls (split off into an empty slot first, never the whole stack) and two oils: ' .. inMail())
  assert(bags[1][2] + bags[2][2] == 10 and bags[6] == nil and cursor == nil, 'ten scrolls stay, the 1-charge oil went, and the cursor is empty')
  local oils = 0; for slot = 3, 5 do if bags[slot] then oils = oils + 1 end end
  assert(oils == 2, 'one of the three full oils went, two stay')
  assert(toBox.text == nil and subjectBox.text == nil, 'the To and subject boxes are never written: it blocks the send')
  assert(not panel.job, 'done; the Send click is the player\'s')
  -- a stack that is all surplus goes in whole, with no split
  bags, lines, attached, cursor = {[1] = {929, 3}, [2] = {929, 10}}, {}, {}, nil
  _G.TrapAurasSurplus[b] = nil
  panel.go.scripts.OnClick(panel.go); settle()
  assert(inMail() == '929x3' and bags[2][2] == 10, 'the stack of exactly 3 is used: ' .. inMail())
  -- in the client an attached stack stays in its bag slot, locked: it counts as sent, so another click adds nothing
  bags, attached = {[1] = {929, 3, true}, [2] = {929, 10}}, {}
  panel.go.scripts.OnClick(panel.go); settle()
  assert(inMail() == '' and bags[2][2] == 10, 'a second click attaches nothing more: ' .. inMail())
  -- no empty bag slot: a stack that would have to be split is left out
  bags, attached = {[1] = {929, 13}, [2] = {1, 1}, [3] = {1, 1}, [4] = {1, 1}, [5] = {1, 1}, [6] = {1, 1}, [7] = {1, 1}}, {}
  panel.go.scripts.OnClick(panel.go); settle()
  assert(inMail() == '' and bags[1][2] == 13 and cursor == nil, 'nothing attached, nothing lost')
  -- an item the game will not attach is put back and left out
  bags, attached = {[1] = {929, 3}}, {}
  refuse[929] = true
  panel.go.scripts.OnClick(panel.go); settle()
  assert(inMail() == '' and bags[1][2] == 3 and cursor == nil, 'refused: back in the bags')
  refuse = {}
  -- something already on the cursor: do nothing
  cursor = {id = 1, count = 1}
  panel.go.scripts.OnClick(panel.go); assert(not panel.job and next(attached) == nil)
  cursor = nil
  sendFrame.visible = false
  panel.watch.scripts.OnUpdate(panel.watch, 0.6); assert(not panel.shown, 'leaving the Send Mail tab hides it')
  _G.TrapAurasSurplus, _G.TrapAurasSurplusMail, _G.TrapAurasScanTip = nil, nil, nil
end


-- The regen macro: two named buttons that a fixed macro clicks, each using one item
-- that follows the bags: the best drink, and the best plain food.
do
  local def = built('General - Regen Macro')
  local made, events, counts, fighting, lvl = {}, {}, {}, false, 60
  local shift, macroItem, class = false, {}, 'MAGE'
  local env
  local function frame(kind, name, parent, template)
    local f = {scripts = {}, attrs = {}}
    made[#made + 1] = {kind, name, parent, template, f}
    function f:GetName() return name end
    function f:SetAttribute(k, v) assert(not fighting, 'a secure button is not changed in combat'); self.attrs[k] = v end
    function f:RegisterForClicks(...) self.clicks = {...} end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:RegisterEvent(e) events[e] = true end
    function f:UnregisterAllEvents() end
    if name then env[name] = f end   -- a named frame is a global, as in the game
    return f
  end
  env = sandbox(setmetatable({
    UIParent = {}, CreateFrame = frame, InCombatLockdown = function() return fighting end, UnitLevel = function() return lvl end,
    C_Item = {GetItemCount = function(id) return counts[id] or 0 end, GetItemNameByID = function(id) return 'Item ' .. id end},
    IsShiftKeyDown = function() return shift end, UnitClass = function() return 'x', class end,
    GetNumMacros = function() return 2, 1 end, MAX_ACCOUNT_MACROS = 120,
    GetMacroInfo = function(i) return 'm' .. i, 1, ({[1] = '/cast Blink', [2] = '#showtooltip\n/click TrapAurasRegen', [121] = '/click [mod:shift] TrapAurasRegenShift\n/click TrapAurasRegen'})[i] end,
    SetMacroItem = function(i, name) macroItem[i] = name end,
    aura_env = {id = 'General - Regen Macro'}, TrapAurasMacros = {},
  }, {__index = _G}))
  env._G = env
  counts[4540], counts[159] = 5, 5                    -- Tough Hunk of Bread, Refreshing Spring Water
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local eat, drink, watcher = env.TrapAurasRegenShift, env.TrapAurasRegen, env.TrapAurasRegenWatcher
  for _, m in ipairs(made) do assert(m[1] ~= 'Button' or m[4] == 'SecureActionButtonTemplate') end
  assert(#made == 3 and eat and drink and watcher, 'two named secure buttons for /click')
  assert(eat.attrs.type == 'item' and drink.attrs.type == 'item' and drink.attrs.macrotext == nil, 'each uses an item directly: a macro text of its own did not run from a /click')
  assert(drink.attrs.useOnKeyDown == false, 'it acts on the release, which is what a plain /click sends')
  assert(eat.attrs.item == 'item:4540' and drink.attrs.item == 'item:159', 'the best food and drink in the bags')
  assert(events.BAG_UPDATE_DELAYED and events.PLAYER_REGEN_ENABLED and events.PLAYER_LEVEL_UP)
  local onEvent = watcher.scripts.OnEvent
  -- the macro's icon and tooltip: every macro that names the drink button shows the drink, or the food with Shift
  assert(macroItem[1] == nil and macroItem[2] == 'Item 159' and macroItem[121] == 'Item 159', 'the macros that click the button show the drink; others are left alone')
  shift = true; onEvent(nil, 'MODIFIER_STATE_CHANGED'); assert(macroItem[2] == 'Item 4540', 'Shift held: the food')
  shift = false; onEvent(nil, 'MODIFIER_STATE_CHANGED'); assert(macroItem[121] == 'Item 159', 'and back')
  counts[8077] = 3; onEvent()                          -- conjured water arrives
  assert(drink.attrs.item == 'item:8077' and eat.attrs.item == 'item:4540', 'the bags changed: conjured water first')
  fighting = true; counts[8077] = 0; onEvent()
  assert(drink.attrs.item == 'item:8077', 'in combat the item stays as it was')
  fighting = false; counts[4540] = 0; onEvent()
  assert(drink.attrs.item == 'item:159' and eat.attrs.item == nil, 'no food: the eat button uses nothing, and the drink is caught up after the fight')
  -- a press with nothing to use says why, once, in red; a press that uses something says nothing
  local said = {}
  env.UIErrorsFrame = {AddMessage = function(_, text, r) said[#said + 1] = text .. '/' .. r end}
  eat.scripts.PostClick(eat, 'LeftButton', true); eat.scripts.PostClick(eat, 'LeftButton', false)
  assert(#said == 1 and said[1] == 'No food in your bags/1', 'no food: the release says so, once: ' .. tostring(said[1]))
  drink.scripts.PostClick(drink, 'LeftButton', false)
  assert(#said == 1, 'a press that drinks says nothing')
  -- a class without mana: the plain press eats, and Shift adds nothing
  class, counts[4540] = 'WARRIOR', 5; onEvent()
  assert(drink.attrs.item == 'item:4540' and eat.attrs.item == nil and macroItem[2] == 'Item 4540', 'a warrior eats on a plain press')
  class = 'ROGUE'; onEvent(); assert(drink.attrs.item == 'item:4540')
  class = 'HUNTER'; onEvent(); assert(drink.attrs.item == 'item:159' and eat.attrs.item == 'item:4540', 'a class with mana drinks, and eats with Shift')
end
-- The conjure macro: two named buttons a fixed macro clicks, each casting the rank worth casting.
do
  local def = built('Mage - Conjure Macro')
  local hover
  local made, events, fighting, lvl, knows, shift, macroItem = {}, {}, false, 41, {[6127] = true, [10138] = true, [990] = true}, false, {}
  local target  -- { level, player, friend } of your target, nil for none
  local function frame(kind, name, parent, template)
    local f = {scripts = {}, attrs = {}}
    made[#made + 1] = {kind, name, parent, template, f}
    function f:GetName() return name end
    function f:SetAttribute(k, v) assert(not fighting, 'a secure button is not changed in combat'); self.attrs[k] = v end
    function f:RegisterForClicks(...) end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:RegisterEvent(e) events[e] = true end
    function f:UnregisterAllEvents() end
    return f
  end
  local env = sandbox(setmetatable({
    UIParent = {}, CreateFrame = frame, InCombatLockdown = function() return fighting end,
    UnitLevel = function(u) local w = (u == "target" and target) or (u == "mouseover" and hover); if w then return w.level end return lvl end,
    UnitIsPlayer = function(u) local w = (u == "target" and target) or (u == "mouseover" and hover); return w and w.player or false end,
    UnitIsFriend = function(_, u) local w = (u == "target" and target) or (u == "mouseover" and hover); return w and w.friend or false end,
    UnitIsUnit = function(a, b) return a == b end,
    C_Item = {GetItemCount = function() return 0 end, GetItemNameByID = function(id) return 'Item ' .. id end, GetItemIconByID = function() return 1 end},
    IsSpellKnown = function(id) return knows[id] or false end, IsShiftKeyDown = function() return shift end, GetTime = function() return 0 end,
    ForeverAuras = {GetData = function() error('GetData may not be called from a frame event') end},
    GetNumMacros = function() return 1, 0 end, MAX_ACCOUNT_MACROS = 120,
    GetMacroInfo = function() return 'c', 1, '#showtooltip\n/click [btn:2][mod:shift] TrapAurasConjureFood; TrapAurasConjureWater' end,
    SetMacroItem = function(i, name) macroItem[i] = name end,
    aura_env = {id = 'Mage - Conjure Macro'}, TrapAurasMacros = {},
  }, {__index = _G}))
  env._G = env
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local by = {}
  for _, m in ipairs(made) do if m[2] then by[m[2]] = m[5]; assert(m[4] == 'SecureActionButtonTemplate' and m[3] == env.UIParent) end end
  local water, food = by.TrapAurasConjureWater, by.TrapAurasConjureFood
  assert(water.attrs.type == 'spell' and water.attrs.useOnKeyDown == false and water.attrs.macrotext == nil, 'a spell cast directly, on the release')
  assert(water.attrs.spell == 'Conjure Water(Rank 4)', 'level 41: the rank before the newest: ' .. tostring(water.attrs.spell))
  assert(food.attrs.spell == 'Conjure Food(Rank 3)')
  assert(macroItem[1] == 'Item 3772', 'the macro shows the water that will be made')
  shift = true; made[#made][5].scripts.OnEvent(nil, 'MODIFIER_STATE_CHANGED'); assert(macroItem[1] == 'Item 1114', 'and the food with Shift')
  shift, lvl = false, 43; made[#made][5].scripts.OnEvent(nil, 'PLAYER_LEVEL_UP')
  assert(water.attrs.spell == 'Conjure Water(Rank 5)' and macroItem[1] == 'Item 8077', 'two levels on the newest makes 8')
  fighting, lvl = true, 60; made[#made][5].scripts.OnEvent(nil, 'PLAYER_LEVEL_UP'); fighting = false
  -- A friendly player targeted: the best rank you know that they can use at their level.
  local onEvent = made[#made][5].scripts.OnEvent
  knows[5506] = true; lvl = 41
  target = {level = 27, player = true, friend = true}; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 4)' and food.attrs.spell == 'Conjure Food(Rank 3)' and macroItem[1] == 'Item 3772', 'level 27: Spring Water (25), Rye')
  target.level = 22; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 3)', 'level 22: Purified Water (15)')
  target.level = 25; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 4)', 'level 25: Spring Water, from the very level it can be drunk')
  target.level = 60; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 5)', 'a higher level: your best rank, though it makes only 4')
  target.level = 10; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 4)' and food.attrs.spell == 'Conjure Food(Rank 3)', 'nothing they can use: as for you')
  target.level = 60; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  fighting = true; target.level = 22; onEvent(nil, 'PLAYER_TARGET_CHANGED'); fighting = false
  assert(water.attrs.spell == 'Conjure Water(Rank 5)', 'not changed in combat')
  onEvent(nil, 'PLAYER_REGEN_ENABLED'); assert(water.attrs.spell == 'Conjure Water(Rank 3)', 'a target picked in combat counts after it')
  target = {level = 60, player = true}; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 4)', 'an enemy: as for you')
  target = {level = 60, friend = true}; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  assert(water.attrs.spell == 'Conjure Water(Rank 4)', 'an NPC: as for you')
  -- the friend under the mouse first, looked at on the press itself
  hover = {level = 22, player = true, friend = true}
  water.scripts.PreClick(water)
  assert(water.attrs.spell == 'Conjure Water(Rank 3)', 'a level 22 under the mouse: Purified Water, whoever is targeted')
  hover = nil; water.scripts.PreClick(water)
  assert(water.attrs.spell == 'Conjure Water(Rank 4)', 'the mouse moved off: as for you again')
  fighting, hover = true, {level = 22, player = true, friend = true}; water.scripts.PreClick(water); fighting, hover = false, nil
  assert(water.attrs.spell == 'Conjure Water(Rank 4)', 'not changed in combat')
  target = nil; onEvent(nil, 'PLAYER_TARGET_CHANGED')
  -- "Switch rank at" is the water reminder's setting, and the macro follows it: 1 is always the newest
  local S = env.TrapAurasLibrary.require('aura-settings')
  local real = S.config
  S.config = function(id) local c = real(id); return id == 'Mage - Conjured Water' and setmetatable({least = 1}, {__index = c}) or c end
  onEvent(nil, 'PLAYER_LEVEL_UP'); S.config = real
  assert(water.attrs.spell == 'Conjure Water(Rank 5)', 'the reminder\'s "Switch rank at" 1: ' .. tostring(water.attrs.spell))
  assert(events.PLAYER_TARGET_CHANGED)
  assert(events.SPELLS_CHANGED and events.PLAYER_REGEN_ENABLED)
  local d = built('Mage - Conjure Macro')
  assert(d.load.use_class == true and d.load.class.single == 'MAGE')
end
-- The healing potion macro: one named button, using the same potion as the Combat bar's button.
do
  local def = built('General - Potion Macros')
  local made, counts, fighting, lvl, macroItem, class = {}, {}, false, 60, {}, 'MAGE'
  local env
  local function frame(kind, name, parent, template)
    local f = {scripts = {}, attrs = {}}
    made[#made + 1] = {kind, name, parent, template, f}
    function f:GetName() return name end
    function f:SetAttribute(k, v) assert(not fighting, 'a secure button is not changed in combat'); self.attrs[k] = v end
    function f:RegisterForClicks(...) end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:RegisterEvent(e) end
    function f:UnregisterAllEvents() end
    if name then env[name] = f end   -- a named frame is a global, as in the game
    return f
  end
  env = sandbox(setmetatable({
    UIParent = {}, CreateFrame = frame, InCombatLockdown = function() return fighting end, UnitLevel = function() return lvl end,
    C_Item = {GetItemCount = function(id) return counts[id] or 0 end, GetItemNameByID = function(id) return 'Item ' .. id end},
    MAX_ACCOUNT_MACROS = 120,
    GetNumMacros = function() return 2, 0 end, UnitClass = function() return 'x', class end,
    GetMacroInfo = function(i) return 'p', 1, i == 1 and '#showtooltip\n/click TrapAurasHealthPotion' or '#showtooltip\n/click TrapAurasManaPotion' end,
    SetMacroItem = function(i, name) macroItem[i] = name end,
    aura_env = {id = 'General - Potion Macros'}, TrapAurasMacros = {},
  }, {__index = _G}))
  env._G = env
  counts[118], counts[13446] = 5, 2                   -- Minor and Major Healing Potion
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local by, onEvent = {}
  for _, m in ipairs(made) do if m[1] == 'Button' then by[m[2]] = m[5]; assert(m[4] == 'SecureActionButtonTemplate' and m[3] == env.UIParent) else onEvent = m[5].scripts.OnEvent end end
  local button, mana = by.TrapAurasHealthPotion, by.TrapAurasManaPotion
  assert(mana.attrs.type == 'item' and mana.attrs.item == nil and macroItem[2] == nil, 'no mana potion: that button uses nothing')
  counts[13444], counts[3827] = 4, 6; lvl = 48; onEvent()
  assert(mana.attrs.item == 'item:3827' and macroItem[2] == 'Item 3827', 'a Major Mana Potion (level 49) is not picked at 48: the best one you can use')
  lvl = 49; onEvent(); assert(mana.attrs.item == 'item:13444'); lvl = 60
  assert(button.attrs.type == 'item' and button.attrs.useOnKeyDown == false and button.attrs.item == 'item:13446', 'the best potion carried: ' .. tostring(button.attrs.item))
  assert(macroItem[1] == 'Item 13446', 'the macro shows it')
  local potions, tiers = load('potion-tiers', env), load('tiers', env)
  for _, case in ipairs({{60, {[118] = 1}}, {20, {[118] = 3, [13446] = 9}}, {60, {}}}) do
    lvl, counts = case[1], case[2]; onEvent()
    local _, id = tiers.bestCarried(potions.lines.healing, lvl)
    assert(button.attrs.item == (id and 'item:' .. id or nil), 'the same choice as the Combat bar button')
  end
  assert(button.attrs.item == nil, 'no potion: the button uses nothing')
  counts = {[118] = 1}; onEvent(); fighting = true; counts = {}; onEvent()
  assert(button.attrs.item == 'item:118', 'in combat it stays as it was')
  assert(env.TrapAurasMacros.list['HealthPot-Trap'] and env.TrapAurasMacros.list['ManaPot-Trap'], 'both macros are offered to a class with mana')
  fighting, class, env.TrapAurasMacros = false, 'ROGUE', {}
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  assert(env.TrapAurasMacros.list['HealthPot-Trap'] and not env.TrapAurasMacros.list['ManaPot-Trap'], 'no mana potion macro for a class without mana')
end
-- The bandage macro: the best bandage carried that the First Aid skill can use, on your target; and
-- every macro aura offers its macro's name and text for the one line that makes them (README).
do
  local def = built('General - Bandage Macro')
  local counts, skill, fighting, made, macroItem = {}, 80, false, {}, {}
  local env
  local function frame(_, name)
    local f = setmetatable({attrs = {}, scripts = {}}, {__index = function() return function() end end})
    function f:SetAttribute(k, v) assert(not fighting); self.attrs[k] = v end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    made[name], env[name] = f, f
    return f
  end
  env = sandbox(setmetatable({
    UIParent = {}, CreateFrame = frame, InCombatLockdown = function() return fighting end,
    C_Item = {GetItemCount = function(id) return counts[id] or 0 end, GetItemNameByID = function(id) return 'Item ' .. id end},
    GetProfessions = function() return nil, nil, nil, nil, nil, 9 end,
    GetProfessionInfo = function() return 'First Aid', 1, skill, 300, 0, 0, 2942 end,
    GetNumMacros = function() return 1, 0 end, MAX_ACCOUNT_MACROS = 120,
    GetMacroInfo = function() return 'b', 1, '#showtooltip\n/click TrapAurasBandage' end,
    SetMacroItem = function(i, name) macroItem[i] = name end,
    aura_env = {id = 'General - Bandage Macro'}, TrapAurasMacros = {},
  }, {__index = _G}))
  env._G = env
  counts[1251], counts[3531], counts[6450] = 9, 4, 20      -- Linen, Heavy Wool (75), Silk (100)
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local button, onEvent = made.TrapAurasBandage, made.TrapAurasBandageWatcher.scripts.OnEvent
  assert(button.attrs.type == 'item' and button.attrs.unit == nil and button.attrs.useOnKeyDown == false)
  assert(made.TrapAurasBandageMouseover.attrs.unit == 'mouseover' and made.TrapAurasBandageMouseover.attrs.item == button.attrs.item, 'the same bandage on whoever is under the mouse')
  assert(button.attrs.item == 'item:3531' and macroItem[1] == 'Item 3531', 'skill 80: Heavy Wool, not the Silk it cannot use yet: ' .. tostring(button.attrs.item))
  skill = 100; onEvent(nil, 'SKILL_LINES_CHANGED'); assert(button.attrs.item == 'item:6450')
  fighting, counts[6450] = true, 0; onEvent(nil, 'BAG_UPDATE_DELAYED'); fighting = false
  assert(button.attrs.item == 'item:6450', 'in combat it stays as it was')
  skill = 0; onEvent(nil, 'SKILL_LINES_CHANGED'); assert(button.attrs.item == nil, 'no First Aid: nothing')
  assert(env.TrapAurasMacros.list['Bandage-Trap'] == '#showtooltip\n/click [@mouseover,help,nodead] TrapAurasBandageMouseover; TrapAurasBandage', 'the macro is offered for the line in the README')
  -- the bar icon is made, and loads: whether it shows is its place on the Combat bar (combat-bar)
  local use = built('General - Use Bandage')
  assert(use.load.use_never == false and use.triggers[3].trigger.custom:find('require("action-icon")', 1, true)
    and data.read('lib/action-icon.lua'):find('"/use [@player] item:" or "/use item:") .. id', 1, true))
  -- every macro in the README is offered by an aura
  local offered = {}
  for _, e in ipairs(auras.entries) do
    local init = not e.ref and e.data.actions and e.data.actions.init and e.data.actions.init.custom and bundle.build(e, modules, false).actions.init.custom
    if type(init) == 'string' then
      for name in init:gmatch('require%("bar%-macro"%)%.offer%("([%w%-]+)"') do offered[name] = true end
    end
  end
  for _, name in ipairs({'Regen-Trap', 'HealthPot-Trap', 'ManaPot-Trap', 'Conjure-Trap', 'Cannibal-Trap', 'WotF-Trap', 'Comprehend-Trap', 'Bandage-Trap'}) do
    assert(offered[name], name .. ' is not offered by any aura')
    assert(data.read('README.md'):find('`' .. name .. '`', 1, true), name .. ' is not in the README')
  end
end
-- The update icon: shows when a macro on the list is missing or stale, for someone who made them
-- before; its click runs the Macros-Trap macro, which is the README's line.
local LINE = data.read('README.md'):match('\n(/run [^\n]*TrapAurasMacros[^\n]*)\n')
do
  local macros, holder = {}, {}
  local env = sandbox(setmetatable({
    TrapAurasMacros = holder,
    GetMacroIndexByName = function(n) return macros[n] and 1 or 0 end,
    GetMacroInfo = function() return nil end,
  }, {__index = _G}))
  env._G = env
  local names = {}
  env.GetMacroIndexByName = function(n) for i, name in ipairs(names) do if name == n then return i end end return 0 end
  env.GetMacroInfo = function(i) return names[i], 1, names[i] and macros[names[i]] end
  local M = load('bar-macro', env)
  M.offer('Regen-Trap', 'body')
  assert(LINE and #LINE <= 255 and holder.list['Regen-Trap'] == 'body' and not holder.list['Macros-Trap'], 'the line is in the README, not in the auras')
  assert(M.stale() == false, 'never installed: nobody is asked to')
  names, macros = {'Macros-Trap'}, {['Macros-Trap'] = LINE}
  assert(M.stale() == true, 'installed before, and Regen is missing (a new character)')
  names, macros = {'Macros-Trap', 'Regen-Trap'}, {['Macros-Trap'] = LINE, ['Regen-Trap'] = 'body\n'}
  assert(M.stale() == false, 'all there (a trailing newline does not count)')
  macros['Regen-Trap'] = 'old body'; assert(M.stale() == true, 'another text: stale')
  assert(select(2, M.stale())[1] == 'Update Regen-Trap', 'and it says what a click does, for the tooltip')
  do
    local seen = {}
    for name, _, index in M.changes() do seen[#seen + 1] = name .. ':' .. index end
    assert(table.concat(seen, ' ') == 'Regen-Trap:2', 'the line is given only what changed: ' .. table.concat(seen, ' '))
    assert(holder.changes == M.changes, 'the line finds it on the frame')
  end
  macros['Macros-Trap'] = ' \n'; assert(M.stale() == false, 'an empty Macros-Trap could update nothing: the icon stays hidden')
  macros['Macros-Trap'] = LINE
  local def, d = built('General - Update Macros')
  assert(d.load.use_combat == false and def.triggers[1].trigger.events:find('UPDATE_MACROS', 1, true))
  assert(def.actions.init.custom:find('type = "macro", macro = require("bar-macro").updater', 1, true), 'the click runs the macro the player made')
  assert(def.actions.init.custom:find('tooltipNote', 1, true), 'hovering says what a click does')
end
-- The macros a mage, a priest and an engineer are offered: every name fits the game's 16 characters,
-- every text its 255, and the README names each one.
do
  local readme = data.read('README.md')
  local function offered(id, setup)
    local def = built(id)
    local made, env = {}
    env = sandbox(setmetatable({
      UIParent = {}, InCombatLockdown = function() return false end,
      CreateFrame = function(_, name)
        -- methods only: a field the code sets itself (list) must start out empty
        local f = setmetatable({attrs = {}, scripts = {}}, {__index = function(_, k) if k:match('^%u') then return function() end end end})
        function f:SetAttribute(k, v) self.attrs[k] = v end
        function f:SetScript(n, fn) self.scripts[n] = fn end
        f.events = {}
        function f:RegisterEvent(e) self.events[e] = true end
        function f:GetAttribute(k) return self.attrs[k] end
        if name then made[name] = f; rawset(env, name, f) end   -- a named frame is a global
        return f
      end,
      IsSpellKnown = function(id) return setup.known and setup.known[id] or false end,
      C_Item = {GetItemCount = function(id) return setup.bags and setup.bags[id] or 0 end, GetItemNameByID = function(id) return 'Item ' .. id end},
      GetProfessions = function() return 1 end, GetProfessionInfo = function() return 'Engineering', 1, setup.engineering or 0, 300, 0, 0, 202 end,
      SendChatMessage = function(text, channel) setup.said = setup.said or {}; setup.said[#setup.said + 1] = text; setup.channel = channel end,
      UnitExists = function(unit) if unit == 'target' then return setup.target ~= nil elseif unit == 'mouseover' then return setup.hover ~= nil end return true end,
      UnitCanAssist = function(_, unit) if unit == 'mouseover' then return setup.hover ~= nil end return setup.friend end,
      UnitIsUnit = function() return false end, UnitIsDeadOrGhost = function() return false end, UnitIsFriend = function() return setup.friend end,
      -- another unit's mana is secret: only the class may decide (UnitPowerMax would raise here)
      UnitPowerMax = function() error('another unit\'s mana is a secret value') end,
      UnitIsPlayer = function() return true end, UnitCreatureType = function() return 'Humanoid' end,
      UnitClass = function(unit) local c = unit == 'mouseover' and setup.hoverClass or unit == 'target' and setup.targetClass; return c, c end,
      UnitName = function(unit) return unit end,
      C_UnitAuras = {GetAuraDataBySpellName = function(unit, name) local b = setup.buffs and setup.buffs[unit]; if b and b.name == name then return {expirationTime = b.ends} end end},
      GetTime = function() return 1000 end,
      UIErrorsFrame = {AddMessage = function(_, text) setup.error = text end},
      IsShiftKeyDown = function() return setup.shift end,
      UnitLevel = function(unit) if unit == 'target' then return setup.target elseif unit == 'mouseover' then return setup.hover end return setup.level or 60 end,
      aura_env = {id = id, config = data.copy(select(2, built(id)).config)},
    }, {__index = _G}))
    env._G = env
    if setup.gap then env.aura_env.config.quipGap = setup.gap end
    if setup.focus then   -- Engineering - Bombs' "Best bomb is the one with"
      local S = env.TrapAurasLibrary.require('aura-settings')
      local real = S.config
      S.config = function(i) local c = real(i); return i == 'Engineering - Bombs' and setmetatable({focus = setup.focus}, {__index = c}) or c end
    end
    setfenv(data.compile(def.actions.init.custom, 'init'), env)()
    made.TrapAurasMacros = made.TrapAurasMacros or env.TrapAurasMacros
    return made.TrapAurasMacros and made.TrapAurasMacros.list or {}, made, env
  end
  local function check(list)
    for name, body in pairs(list) do
      assert(#name <= 16 and #body <= 255, name .. ': too long for a macro')
      assert(name == 'Macros-Trap' or readme:find('`' .. name .. '`', 1, true), name .. ' is not in the README')
    end
  end
  local mage, frame = offered('Mage - Spell Macros', {})
  check(mage)
  assert(mage['Frostbolt-Trap'] == '#showtooltip\n/cast Frostbolt', 'no rank: the best one you know')
  assert(mage['ColdSnap-Trap'] == '#showtooltip\n/stopcasting\n/cast Cold Snap')
  assert(mage['Blink-Trap'] == '#showtooltip\n/stopcasting\n/cast Blink')
  assert(mage['IceBlock-Trap'] == '#showtooltip\n/dismount\n/stopcasting\n/cancelaura Ice Block\n/cast Ice Block', 'Ice Block cuts a cast, and a second press ends it')
  assert(mage['FireBlast-Trap'] == '#showtooltip\n/cast Fire Blast')
  assert(mage['IceLance-Trap'] == '#showtooltip\n/cast Ice Lance', 'Ice Lance does not stop a cast')
  assert(mage['Blizzard-Trap'] == '#showtooltip\n/cast Blizzard')
  assert(mage['FrostNova-Trap'] == '#showtooltip\n/stopcasting\n/cast Frost Nova(Rank 1)')
  assert(mage['Counter-Trap'] == '#showtooltip\n/dismount\n/stopcasting\n/cast [@mouseover,harm,nodead][] Counterspell')
  assert(mage['FrostArmor-Trap'] == '#showtooltip\n/click TrapAurasFrostArmor', 'the same text for every character')
  assert(frame.TrapAurasFrostArmor.attrs.type == 'spell' and frame.TrapAurasFrostArmor.attrs.spell == 'Frost Armor', 'Frost Armor before Ice Armor is known')
  assert(mage['ArcaneInt-Trap'] == '#showtooltip Arcane Intellect\n/click TrapAurasArcaneInt')
  -- Arcane Intellect: the rank a friendly target can take (no more than 10 levels above them), on you otherwise
  do
    local all = {[1459] = true, [1460] = true, [1461] = true, [10156] = true, [10157] = true}
    local function ai(setup) setup.known = all; local _, frames = offered('Mage - Spell Macros', setup); local b = frames.TrapAurasArcaneInt; return b.attrs.spell, b.attrs.unit, frames end
    local spell, unit = ai({})
    assert(spell == 'Arcane Intellect(Rank 5)' and unit == 'player', 'no target: your best, on you')
    spell, unit = ai({target = 30, friend = true})
    assert(spell == 'Arcane Intellect(Rank 3)' and unit == 'target', 'a level 30 friend: rank 3 (28), not 4 (42) or 5 (56): ' .. tostring(spell))
    spell = ai({target = 46, friend = true}); assert(spell == 'Arcane Intellect(Rank 5)', 'level 46 takes rank 5')
    spell = ai({target = 3, friend = true}); assert(spell == 'Arcane Intellect(Rank 1)', 'level 3: rank 1')
    spell, unit = ai({target = 30, friend = false}); assert(spell == 'Arcane Intellect(Rank 5)' and unit == 'player', 'an enemy targeted: yours, on you')
    local _, _, frames = ai({target = 30, friend = true})
    assert(frames.TrapAurasArcaneIntWatcher.events.PLAYER_TARGET_CHANGED, 'it looks again when the target changes')
    -- under the mouse first, looked at on the press
    local setup = {target = 50, friend = true}
    setup.known = all
    local _, fr = offered('Mage - Spell Macros', setup)
    local b = fr.TrapAurasArcaneInt
    assert(b.attrs.unit == 'target' and b.attrs.spell == 'Arcane Intellect(Rank 5)')
    setup.hover = 20; b.scripts.PreClick(b)
    assert(b.attrs.unit == 'mouseover' and b.attrs.spell == 'Arcane Intellect(Rank 3)', 'a level 20 under the mouse: rank 3 (28), not 4 (42), on them: ' .. tostring(b.attrs.spell))
    setup.hover = nil; b.scripts.PreClick(b)
    assert(b.attrs.unit == 'target' and b.attrs.spell == 'Arcane Intellect(Rank 5)', 'mouse moved off: back to the target')
    -- someone with no mana (a warrior, a rogue) gets nothing, nor do you: the press says why
    setup.hover, setup.hoverClass = 20, 'WARRIOR'; b.scripts.PreClick(b)
    assert(b.attrs.spell == nil and setup.error == 'mouseover has no mana for Arcane Intellect', 'a warrior under the mouse: nothing cast, an error: ' .. tostring(setup.error))
    setup.hover, setup.error = nil, nil; b.scripts.PreClick(b)
    assert(b.attrs.unit == 'target' and b.attrs.spell == 'Arcane Intellect(Rank 5)' and setup.error == nil, 'the mouse moved off: the target again')
    setup.targetClass = 'ROGUE'; b.scripts.PreClick(b)
    assert(b.attrs.spell == nil and setup.error, 'a rogue targeted: nothing, not you')
    -- someone who already has it with more than five minutes left: nothing, an error; under five, refreshed
    setup.targetClass, setup.error = nil, nil
    setup.buffs = {target = {name = 'Arcane Intellect', ends = 1000 + 1200}}
    b.scripts.PreClick(b)
    assert(b.attrs.spell == nil and setup.error == 'target already has Arcane Intellect', 'twenty minutes left: not cast again: ' .. tostring(setup.error))
    setup.buffs.target.ends, setup.error = 1000 + 120, nil; b.scripts.PreClick(b)
    assert(b.attrs.spell == 'Arcane Intellect(Rank 5)' and setup.error == nil, 'two minutes left: refreshed')
    setup.buffs.target = {name = 'Arcane Brilliance', ends = 1000 + 3000}; b.scripts.PreClick(b)
    assert(b.attrs.spell == nil, 'Arcane Brilliance counts too')
    setup.target, setup.error, setup.buffs = nil, nil, {player = {name = 'Arcane Intellect', ends = 1000 + 1500}}; b.scripts.PreClick(b)
    assert(b.attrs.spell == nil and setup.error == 'You already have Arcane Intellect', 'on yourself as well: ' .. tostring(setup.error))
    -- Shift on the press: cast anyway
    setup.shift, setup.error = true, nil; b.scripts.PreClick(b)
    assert(b.attrs.spell == 'Arcane Intellect(Rank 5)' and b.attrs.unit == 'player' and setup.error == nil, 'Shift: cast on you all the same')
    setup.target, setup.targetClass, setup.friend = 30, 'WARRIOR', true; b.scripts.PreClick(b)
    assert(b.attrs.spell == 'Arcane Intellect(Rank 3)' and b.attrs.unit == 'target', 'Shift: even a warrior, at their rank')
    setup.shift = nil
  end
  local iced
  mage, iced = offered('Mage - Spell Macros', {known = {[7302] = true}})
  assert(mage['FrostArmor-Trap'] == '#showtooltip\n/click TrapAurasFrostArmor' and iced.TrapAurasFrostArmor.attrs.spell == 'Ice Armor', 'Ice Armor once it is known, the macro unchanged')
  assert(frame.TrapAurasSpellMacrosWatcher, 'offered again when spells change')
  local wand = offered('General - Wand Macro', {})
  check(wand)
  assert(wand['Wand-Trap']:find('!Shoot', 1, true), 'the ! keeps the wand from switching off')
  local none = offered('Engineering - Bomb Macros', {engineering = 0})
  assert(not none['Bomb-Trap'], 'no Engineering: no bomb macros')
  local eng, buttons = offered('Engineering - Bomb Macros', {engineering = 200, bags = {[4390] = 3, [10514] = 2, [4366] = 1}, focus = 1})
  check(eng)
  assert(eng['Bomb-Trap'] and eng['Dummy-Trap'])
  assert(buttons.TrapAurasBomb.attrs.item == 'item:4390', 'longest stun at 200: the Iron Grenade, not the Mithril Frag Bomb it cannot use yet: ' .. tostring(buttons.TrapAurasBomb.attrs.item))
  assert(buttons.TrapAurasDummy.attrs.item == 'item:4366')
  -- the bomb follows the Bombs reminder's "Best bomb is the one with": at 221 the Mithril Frag Bomb
  -- does the most damage, and stuns no longer than the Iron Grenade
  for focus, want in ipairs({'item:4390', 'item:10514'}) do
    local _, b = offered('Engineering - Bomb Macros', {engineering = 221, bags = {[4390] = 3, [10514] = 2}, focus = focus})
    assert(b.TrapAurasBomb.attrs.item == want, 'focus ' .. focus .. ': ' .. tostring(b.TrapAurasBomb.attrs.item))
  end
  -- each macro first clicks a sayer: a quip out of combat, with the item's name for %s
  assert(eng['Bomb-Trap'] == '#showtooltip\n/click TrapAurasBombSay\n/click TrapAurasBomb')
  assert(eng['Dummy-Trap'] == '#showtooltip\n/click TrapAurasDummySay\n/click TrapAurasDummy')
  local setup = {engineering = 200, bags = {[4390] = 3}, gap = 1}
  local _, sayers, senv = offered('Engineering - Bomb Macros', setup)
  sayers.TrapAurasBombSay.scripts.OnClick(sayers.TrapAurasBombSay, 'LeftButton', false)
  assert(setup.said and #setup.said == 1 and setup.channel == 'YELL', 'a quip on the press, yelled')
  senv.InCombatLockdown = function() return true end
  sayers.TrapAurasBombSay.scripts.OnClick(sayers.TrapAurasBombSay, 'LeftButton', false)
  assert(#setup.said == 1, 'never in a fight')
  local R = load('quip-rhythm', env)
  for _, key in ipairs({'bombLines', 'dummyLines'}) do
    for _, line in ipairs(R.lines(defaults('Engineering - Bomb Macros')[key])) do
      assert(#line <= 110 and not line:find('%%[^s]'), key .. ': ' .. line)
    end
  end
  -- The cap (docs/architecture.md, Bar macros): no character gets more than 10 pack macros by default.
  -- Every aura that offers a macro, run as a level 60 undead engineer, counted for each class it
  -- loads for (race and profession taken at their most), each macro when its toggle is on by
  -- default for that class; and every macro names a toggle that is in the settings.
  do
    local CAP, toggles, by = 10, {}, {}
    for _, s in ipairs(load('setting-list')) do toggles[s.key] = s end
    local classes = {'WARRIOR', 'PALADIN', 'HUNTER', 'ROGUE', 'PRIEST', 'SHAMAN', 'MAGE', 'WARLOCK', 'DRUID'}
    for _, e in ipairs(auras.entries) do
      local custom = not e.ref and e.data.actions and e.data.actions.init and e.data.actions.init.custom
      if type(custom) == 'string' and custom:find('bar-macro', 1, true) and e.data.id ~= 'General - Update Macros' then
        local id, l = e.data.id, e.data.load or {}
        local _, made = offered(id, {engineering = 300})
        local holder = made.TrapAurasMacros or {}
        for name in pairs(holder.list or {}) do
          local key = holder.settings and holder.settings[name]
          assert(key and toggles[key] and toggles[key].type == 'toggle', id .. ': ' .. name .. ' has no toggle in the settings')
          for _, class in ipairs(classes) do
            local loads = l.use_class == true and l.class.single == class or l.use_class == false and l.class.multi[class] or l.use_class == nil
            local who = {class = class, race = 'Scourge', level = 60, faction = 'Horde', professions = {Engineering = 300}, profile = 'Standard'}
            if loads and toggles[key].default(who) then by[class] = by[class] or {}; by[class][name] = true end
          end
        end
      end
    end
    for _, class in ipairs(classes) do
      local names = {}
      for name in pairs(by[class] or {}) do names[#names + 1] = name end
      table.sort(names)
      assert(#names <= CAP, ('%s: %d pack macros by default, over %d: %s'):format(class, #names, CAP, table.concat(names, ' ')))
    end
    assert(by.MAGE and by.MAGE['Conjure-Trap'] and not by.MAGE['Frostbolt-Trap'], 'counted the mage: Conjure on, the spell macros off')
  end
end
-- The line itself, run against macros kept sorted by name as the game keeps them: creating one moves
-- the indexes of those after it, and an edit must still land on the macro it names.
do
  local macros = {}
  local function sort() table.sort(macros, function(a, b) return a.name < b.name end) end
  local function index(name) for i, m in ipairs(macros) do if m.name == name then return i end end return 0 end
  local said = {}
  local env = sandbox(setmetatable({
    GetMacroIndexByName = index,
    GetMacroInfo = function(i) local m = macros[i]; if m then return m.name, 1, m.body .. '\n' end end,
    CreateMacro = function(n, _, b) macros[#macros + 1] = {name = n, body = b}; sort(); return index(n) end,
    EditMacro = function(x, n, _, b) macros[x].name, macros[x].body = n, b; sort() end,
    print = function(text) said[#said + 1] = text end,
  }, {__index = _G}))
  env._G = env
  local M = load('bar-macro', env)
  env.TrapAurasMacros = {list = {}}
  M.offer()
  local list = env.TrapAurasMacros.list
  list['IceBarrier-Trap'], list['IceLance-Trap'], list['Blizzard-Trap'], list['IceBlock-Trap'] = 'barrier', 'lance new', 'blizzard', 'block'
  macros = {{name = 'IceBarrier-Trap', body = 'barrier'}, {name = 'IceLance-Trap', body = 'lance old'}, {name = 'Macros-Trap', body = LINE}}
  setfenv(assert(loadstring(LINE:sub(6))), env)()
  local by = {}
  for _, m in ipairs(macros) do assert(not by[m.name], 'two macros named ' .. m.name); by[m.name] = m.body end
  assert(by['IceBarrier-Trap'] == 'barrier' and by['IceLance-Trap'] == 'lance new' and by['Blizzard-Trap'] and by['IceBlock-Trap'] and #macros == 5,
    'creating macros before an edit must not make the edit land on another macro')
  assert(table.concat(said, ';') == 'TrapAuras: created macro Blizzard-Trap;TrapAuras: created macro IceBlock-Trap;TrapAuras: updated macro IceLance-Trap', table.concat(said, ';'))
  said = {}
  setfenv(assert(loadstring(LINE:sub(6))), env)()
  assert(#said == 0, 'a second run changes nothing')
end
-- A macro turned off in the settings: the line no longer makes it and removes the one there, never a
-- macro the pack did not offer (the player's own, Macros-Trap); the update icon says so, and with a
-- Macros-Trap from before (no sync, it cannot remove) also says to copy the new line.
do
  local macros = {}
  local function sort() table.sort(macros, function(a, b) return a.name < b.name end) end
  local function index(name) for i, m in ipairs(macros) do if m.name == name then return i end end return 0 end
  local said = {}
  local env = setmetatable({
    GetMacroIndexByName = index,
    GetMacroInfo = function(i) local m = macros[i]; if m then return m.name, 1, m.body .. '\n' end end,
    CreateMacro = function(n, _, b) macros[#macros + 1] = {name = n, body = b}; sort(); return index(n) end,
    EditMacro = function(x, n, _, b) macros[x].name, macros[x].body = n, b; sort() end,
    DeleteMacro = function(x) assert(macros[x], 'no macro at ' .. tostring(x)); table.remove(macros, x) end,
    print = function(text) said[#said + 1] = text end,
  }, {__index = _G})
  env._G = env
  sandbox(env)
  local M, S = env.TrapAurasLibrary.require('bar-macro'), env.TrapAurasLibrary.require('settings')
  env.TrapAurasMacros = {}
  M.offer('Bandage-Trap', 'bandage', 'macros.bandage')
  M.offer('Wand-Trap', 'wand', 'macros.wand')
  M.offer('Regen-Trap', 'regen', 'macros.regen')
  macros = {{name = 'Bandage-Trap', body = 'bandage'}, {name = 'Bomb-Trap', body = 'not offered here'}, {name = 'Macros-Trap', body = LINE},
    {name = 'Mine', body = 'my own'}, {name = 'Regen-Trap', body = 'regen'}, {name = 'Wand-Trap', body = 'old wand'}}
  assert(M.stale() == true and select(2, M.stale())[1] == 'Update Wand-Trap')
  -- off for this character only: left alone (macros are account-wide; another character may use
  -- it), not removed
  S.set('macros.bandage', false, 'character')
  local _, names = M.stale()
  assert(table.concat(names, ';') == 'Update Wand-Trap', 'off for one character: nothing removed: ' .. table.concat(names, ';'))
  S.clear('macros.bandage', 'character')
  -- off for every character: removed
  S.set('macros.bandage', false, 'account')
  S.set('macros.wand', false, 'account')
  _, names = M.stale()
  assert(table.concat(names, ';') == 'Delete Bandage-Trap, Wand-Trap', table.concat(names, ';'))
  for name in M.changes() do assert(name ~= 'Wand-Trap', 'the older line never makes or edits a macro that is off') end
  setfenv(assert(loadstring(LINE:sub(6))), env)()
  local left = {}
  for _, m in ipairs(macros) do left[#left + 1] = m.name end
  assert(table.concat(left, ' ') == 'Bomb-Trap Macros-Trap Mine Regen-Trap', 'removed the two turned off, nothing else: ' .. table.concat(left, ' '))
  assert(table.concat(said, ';') == 'TrapAuras: removed macro Bandage-Trap;TrapAuras: removed macro Wand-Trap', table.concat(said, ';'))
  assert(M.stale() == false, 'nothing left to do')
  -- on again: made again
  said = {}
  S.clear('macros.wand', 'account')
  assert(M.stale() == true and select(2, M.stale())[1] == 'Create Wand-Trap')
  setfenv(assert(loadstring(LINE:sub(6))), env)()
  assert(table.concat(said, ';') == 'TrapAuras: created macro Wand-Trap', table.concat(said, ';'))
  -- a Macros-Trap with the older line cannot remove: the icon says to copy the new one
  S.set('macros.regen', false, 'account')
  macros[index('Macros-Trap')].body = '/run for n,b,x in TrapAurasMacros.changes() do end'
  _, names = M.stale()
  assert(#names == 1 and names[1] == 'Copy the new Macros-Trap line from the README to delete Regen-Trap', table.concat(names, ';'))
  -- a set under one toggle is one entry: its toggle's name and how many
  S.set('macros.mageSpells', true, 'character')
  M.offer('Frostbolt-Trap', 'frostbolt', 'macros.mageSpells')
  M.offer('Blink-Trap', 'blink', 'macros.mageSpells')
  macros[index('Macros-Trap')].body = LINE
  _, names = M.stale()
  assert(table.concat(names, ';') == 'Create Spell macros (2);Delete Regen-Trap', table.concat(names, ';'))
  -- off by its default only (the spell macros start off): never removed, and one already there
  -- kept up to date; a missing one not made
  S.clear('macros.mageSpells', 'character'); S.clear('macros.regen', 'account')
  assert(S.get('macros.mageSpells') == false, 'they start off')
  macros[#macros + 1] = {name = 'Frostbolt-Trap', body = 'old frostbolt'}
  table.sort(macros, function(x, y) return x.name < y.name end)
  _, names = M.stale()
  assert(table.concat(names, ';') == 'Update Frostbolt-Trap', table.concat(names, ';'))
  said = {}
  setfenv(assert(loadstring(LINE:sub(6))), env)()
  assert(macros[index('Frostbolt-Trap')].body == 'frostbolt' and index('Blink-Trap') == 0, 'kept and updated, the missing one not made')
  for _, line in ipairs(said) do assert(not line:find('removed'), line) end
end
-- The mount macro: a random mount you can use here, unless the settings name one, and never one they
-- leave out; drawn again when you get off, never while mounted or in combat.
do
  local def = built('General - Mount Macro')
  local made, mounted, fighting, roll, env = {}, false, false, 1
  local journal = {
    [1] = {'Cerulean Prideclaw', 1309208, false},
    [2] = {'Black Skeletal Horse', 1298496, true},
    [3] = {'Veteran Adventurer\'s Loyal Companion', 1309405, true},
    [4] = {'Brown Horse', 458, true, notCollected = true},
  }
  env = sandbox(setmetatable({
    UIParent = {}, InCombatLockdown = function() return fighting end, IsMounted = function() return mounted end,
    CreateFrame = function(_, name)
      local f = setmetatable({attrs = {}, scripts = {}, events = {}}, {__index = function(_, k) if k:match('^%u') then return function() end end end})
      function f:SetAttribute(k, v) assert(not fighting); self.attrs[k] = v end
      function f:SetScript(n, fn) self.scripts[n] = fn end
      function f:RegisterEvent(e) self.events[e] = true end
      if name then made[name] = f; rawset(env, name, f) end
      return f
    end,
    C_MountJournal = {
      GetMountIDs = function() return {1, 2, 3, 4} end,
      GetMountInfoByID = function(id) local m = journal[id]; return m[1], m[2], 1, false, m[3], 0, false, false, 0, false, not m.notCollected, id end,
    },
    math = setmetatable({random = function(n) return math.min(n, roll) end}, {__index = math}),
    aura_env = {id = 'General - Mount Macro'},
  }, {__index = _G}))
  local S = env.TrapAurasLibrary.require('settings')
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local button, onEvent = made.TrapAurasMount, made.TrapAurasMountWatcher.scripts.OnEvent
  assert(button.attrs.type == 'spell' and button.attrs.useOnKeyDown == false)
  assert(button.attrs.spell == 'Black Skeletal Horse', 'the first usable one at roll 1; not the Prideclaw (not usable here), nor a mount not collected')
  assert(made.TrapAurasMacros.list['Mount-Trap'] == '#showtooltip\n/dismount [mounted]\n/click [nomounted] TrapAurasMount')
  mounted = true; onEvent(nil, 'PLAYER_MOUNT_DISPLAY_CHANGED')
  assert(button.attrs.spell == 'Black Skeletal Horse', 'not drawn again while mounted')
  -- like a shuffled deck: never the same mount twice in a row, whatever the dice say
  local last, seen = button.attrs.spell, 0
  for _ = 1, 6 do
    mounted = false; onEvent(nil, 'PLAYER_MOUNT_DISPLAY_CHANGED')
    assert(button.attrs.spell ~= last, 'the same mount twice in a row: ' .. tostring(last))
    last, seen = button.attrs.spell, seen + 1
  end
  S.set('mount.only', ' black skeletal horse ', 'character')
  assert(button.attrs.spell == 'Black Skeletal Horse', 'the one named in the settings, whatever the case and spaces')
  S.set('mount.only', 'Cerulean Prideclaw', 'character')
  assert(button.attrs.spell ~= 'Cerulean Prideclaw', 'a named mount that cannot be used here: a random usable one')
  assert(made.TrapAurasMountWatcher.events.PLAYER_MOUNT_DISPLAY_CHANGED and made.TrapAurasMountWatcher.events.PLAYER_REGEN_ENABLED)
  -- indoors nothing is usable: the mount set stays (seen in the client: it was cleared, and every
  -- press did nothing); a press outdoors with nothing usable set draws one first
  S.clear('mount.only', 'character')
  -- a mount left out is never drawn (a change of setting draws again at once)
  S.set('mount.skip', {'Black Skeletal Horse'}, 'account')
  for _ = 1, 4 do
    assert(button.attrs.spell == 'Veteran Adventurer\'s Loyal Companion', 'left out: ' .. tostring(button.attrs.spell))
    onEvent(nil, 'PLAYER_MOUNT_DISPLAY_CHANGED')
  end
  S.clear('mount.skip', 'account')
  local before = button.attrs.spell
  for _, m in pairs(journal) do m.saved, m[3] = m[3], false end
  onEvent(nil, 'PLAYER_MOUNT_DISPLAY_CHANGED')
  assert(button.attrs.spell == before and before, 'nothing usable here: the mount set stays')
  button.attrs.spell, button.trapSpell = nil, nil
  for _, m in pairs(journal) do m[3] = m.saved end
  button.scripts.PreClick(button)
  assert(button.attrs.spell, 'a press with nothing set draws a mount first')
end
-- At a mailbox, vendor or auction house a reminder counts as in town, even a few yards outside the
-- resting area, so what you are short of shows there and reaches the mail and shopping lists.
do
  local frames, later, sent = {}, {}, {}
  local inbox = {visible = false}
  function inbox:IsVisible() return self.visible end
  local env = sandbox(setmetatable({
    InboxFrame = inbox, TrapAurasShopping = nil,
    CreateFrame = function() local f = {events = {}}; function f:RegisterEvent(e) self.events[e] = true end; function f:SetScript(_, fn) self.onEvent = fn end; frames[#frames + 1] = f; return f end,
    C_Timer = {After = function(_, fn) later[#later + 1] = fn end},
    WeakAuras = {ScanEvents = function(e) sent[#sent + 1] = e end},
  }, {__index = _G}), false, false)
  env._G = env
  local S = load('stock', env)
  assert(S.shopping() == false and frames[1].events.MAIL_SHOW and frames[1].events.MERCHANT_SHOW and frames[1].events.AUCTION_HOUSE_SHOW)
  inbox.visible = true; frames[1].onEvent(); local run = later; later = {}; for _, fn in ipairs(run) do fn() end
  assert(S.shopping() == true and sent[1] == 'TRAP_SHOPPING', 'the mailbox opened: in town, and the reminders are told')
  local th = {critical = 4, town = 8, max = 10, grace = 6, rate = 1}
  assert(S.evaluate(th, 6, false) == false, 'outside town, 6 of 8 is fine')
  inbox.visible = false; run = later; later = {}; for _, fn in ipairs(run) do fn() end
  assert(S.shopping() == false and sent[2] == 'TRAP_SHOPPING', 'closed: out of town again')
  -- each window there is hooked: its OnShow and OnHide tell at once, with no timer run
  local hooks, bank = {}, {visible = false}
  function bank:IsVisible() return self.visible end
  function bank:HookScript(name, fn) hooks[name] = fn end
  env.BankFrame = bank
  inbox.visible = true; frames[1].onEvent(); run = later; later = {}; for _, fn in ipairs(run) do fn() end
  assert(hooks.OnShow and hooks.OnHide and S.shopping() == true, 'a look hooks the windows it finds')
  inbox.visible = false; hooks.OnHide()
  assert(S.shopping() == false and sent[#sent] == 'TRAP_SHOPPING', 'a window hiding: out of town at once')
  -- a window that still says it is visible while it hides (Esc on the mailbox): the next frame sees it gone
  inbox.visible = true; hooks.OnShow(); later = {}
  hooks.OnHide()
  assert(S.shopping() == true, 'still visible during its OnHide')
  inbox.visible = false; run = later; later = {}; for _, fn in ipairs(run) do fn() end
  assert(S.shopping() == false, 'gone on the next frame')
  -- a frame ForeverAuras hands aura code as a function (MailFrame): skipped, not indexed
  env.InboxFrame = function() end
  frames[1].onEvent(); run = later; later = {}; for _, fn in ipairs(run) do fn() end
  assert(S.shopping() == false, 'a blocked frame is no window')
  env.InboxFrame = inbox
  bank.visible = true; hooks.OnShow()
  assert(S.shopping() == true, 'the bank showing: in town at once')
  bank.visible = false; hooks.OnHide(); later = {}
  for _, e in ipairs(auras.entries) do
    local t = not e.ref and e.data.triggers and e.data.triggers[1] and e.data.triggers[1].trigger
    if t and t.events and t.events:find('PLAYER_UPDATE_RESTING', 1, true) and e.path:find('/items/', 1, true) then
      assert(t.events:find('TRAP_SHOPPING', 1, true), e.data.id .. ': a reminder must look again at a mailbox or vendor')
    end
  end
end
print('drink macro tests passed')

-- bar-macro.show: every macro that clicks the button shows the item, the account's macros and then
-- the character's; not again for the same item unless asked, and never in combat.
do
  local fighting, shown = false, {}
  local bodies = {[1] = '/click TrapX', [2] = 'other', [121] = '#showtooltip\n/click TrapX', [122] = 'x'}
  local M = load('bar-macro', setmetatable({
    InCombatLockdown = function() return fighting end,
    GetNumMacros = function() return 2, 2 end, MAX_ACCOUNT_MACROS = 120,
    GetMacroInfo = function(i) return 'n', 1, bodies[i] end,
    SetMacroItem = function(i, name) shown[#shown + 1] = i .. '=' .. name end,
    C_Item = {GetItemNameByID = function(id) return 'Item ' .. id end},
  }, {__index = _G}))
  M.show('TrapX', 5)
  assert(table.concat(shown, ',') == '1=Item 5,121=Item 5', table.concat(shown, ','))
  shown = {}; M.show('TrapX', 5)
  assert(#shown == 0, 'the same item again: nothing')
  M.show('TrapX', 5, true)
  assert(#shown == 2, 'unless the macros changed')
  shown, fighting = {}, true; M.show('TrapX', 6); fighting = false
  assert(#shown == 0, 'never in combat')
end

-- single-state: a change is marked `changed`, or the game does not redraw the icon; the same fields
-- again change nothing.
do
  local S = load('single-state')
  local all = {}
  assert(S.show(all, {icon = 1}) == true and all[''].show and all[''].changed, 'first show: shown, marked changed')
  all[''].changed = false
  assert(S.show(all, {icon = 1}) == false and not all[''].changed, 'the same again: nothing')
  assert(S.show(all, {icon = 2}) == true and all[''].changed and all[''].icon == 2, 'a field changed: marked')
  all[''].changed = false
  assert(S.hide(all) == true and not all[''].show and all[''].changed, 'hidden: marked')
  all[''].changed = false
  assert(S.hide(all) == false and not all[''].changed, 'hidden again: nothing')
end

-- The tests above share one scan of the repository: none of them may have changed it.
do
  local fresh = repo.scan('auras')
  for i, e in ipairs(auras.entries) do
    assert(data.serialize(e.data) == data.serialize(fresh.entries[i].data), e.path .. ': a test changed the shared scan')
  end
end

-- The Trinket Bar: the two trinkets to click, stacked, on a backdrop of their own left of Combat,
-- the two bars together centred on the screen; the Swap Trinket offers to the left of it, the first
-- nearest; the backdrop draws as many wells as its size holds.
do
  local _, combat = built('General - Combat Backdrop')
  local _, bar = built('General - Trinket Backdrop')
  local left, right = bar.xOffset - bar.width / 2, combat.xOffset + combat.width / 2
  assert(bar.xOffset + bar.width / 2 + 6 == combat.xOffset - combat.width / 2, 'left of Combat, 6 apart')
  assert(left + right == 0, 'the two together centred: ' .. left .. ' to ' .. right)
  assert(bar.yOffset + bar.height / 2 == combat.yOffset + combat.height / 2, 'top edges level')
  local last = left - 6
  for i = 1, 4 do
    local _, d = built('General - Swap Trinket ' .. i)
    assert(d.xOffset + d.width / 2 == last and d.yOffset == bar.yOffset, 'offer ' .. i .. ' next to the one before, leftward')
    last = d.xOffset - d.width / 2
  end
  local def = built('General - Trinket Backdrop')
  local wells = {}
  local region = {GetWidth = function() return bar.width end, GetHeight = function() return bar.height end, CreateTexture = function()
    local t = setmetatable({}, {__index = function() return function() end end})
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    return t
  end}
  setfenv(data.compile(def.actions.init.custom, 'init'), sandbox(setmetatable({aura_env = {region = region}}, {__index = _G})))()
  assert(#region.trapWells == 2 and #region.trapLines == 2 + 3, 'two wells, one above the other, and their dividers: ' .. #region.trapWells)
  for _, well in ipairs(region.trapWells) do wells[(well.x + well.w / 2) .. ',' .. (well.y - well.h / 2)] = true end
  for _, id in ipairs({'General - Use Trinket 1', 'General - Use Trinket 2'}) do
    local _, d = built(id)
    assert(wells[(d.xOffset - bar.xOffset) .. ',' .. (d.yOffset - bar.yOffset)], id .. ' sits on a well')
  end
end

-- Every Combat aura is an action the bar can place (or its placeholder), and every action names a
-- Combat aura.
do
  local ids, listed = {}, {}
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.path:find('/combat/', 1, true) and e.data.regionType == 'icon' then ids[e.data.id:gsub(' Placeholder$', '')] = true end
  end
  for _, action in ipairs(load('setting-list', env).combat) do
    assert(ids[action[2]], action[1] .. ': no aura ' .. action[2])
    listed[action[2]] = true
  end
  for id in pairs(ids) do assert(listed[id], id .. ' has no place on the Combat bar') end
end

-- The three numbers of a low-item reminder have one set of names (docs/architecture.md, "The three
-- numbers"): out-of-town minimum, in-town minimum, maximum (short forms "Min out" and "Min town"). The
-- words they used to go by must not come back in anything a player reads: the settings' names and
-- descriptions, the auras' descriptions, the words and chat lines of the stock overview and of the
-- controls, README.md and docs/settings.md.
do
  local function read(path)
    local f = assert(io.open(path, 'rb'))
    local text = f:read('*a')
    f:close()
    return text
  end
  -- Phrases that look retired and are not (a text about something else).
  local ALLOWED = { 'a warning past a set size', 'stock up', 'tier to stock' }
  local RETIRED = { 'warn', 'full stock', 'for town', 'to clear', 'nearly out', 'lower out%-of%-town line', 'too many', 'too much',
    'town stock', 'stock in town', 'stock levels', 'fully stocked' }
  local function check(where, text)
    text = ' ' .. text:lower():gsub('%s+', ' ') .. ' '
    for _, phrase in ipairs(ALLOWED) do text = text:gsub(phrase, '') end
    for _, word in ipairs(RETIRED) do
      assert(not text:find(word), where .. ': the retired word "' .. word .. '"')
    end
    -- "minimum" always has its place in front of it; "min" is only "Min out" and "Min town".
    for at in text:gmatch('()minimum') do
      local before = text:sub(1, at - 1)
      local plural = text:sub(at, at + 7) == 'minimums'

      assert(before:find('out%-of%-town $') or before:find('in%-town $') or (plural and before:find('the $')),
        where .. ': a bare "minimum": ' .. text:sub(math.max(1, at - 40), at + 10))
    end
    for after in text:gmatch('%f[%a]min%f[%A](.?.?.?.?.?.?)') do
      assert(after:find('^ out') or after:find('^ town'), where .. ': a bare "min"')
    end
  end
  -- The strings in a piece of code: not its comments.
  local function strings(path)
    local out = {}
    for line in read(path):gmatch('[^\n]+') do
      if not line:find('^%s*%-%-') then
        for text in line:gmatch('"([^"]*)"') do out[#out + 1] = text end
      end
    end
    return table.concat(out, '\n')
  end
  for _, s in ipairs(load('setting-list')) do
    check('setting ' .. tostring(s.key), table.concat({ s.name or '', s.desc or '', s.group or '', s.section or '', s.short or '' }, '\n'))
  end
  for _, e in ipairs(auras.entries) do
    if not e.ref and type(e.data.desc) == 'string' then check('aura ' .. e.data.id, e.data.desc) end
  end
  for _, path in ipairs({
    'lib/stock-overview.lua', 'lib/restock-tip.lua',
    'auras/trap/controls/general-shopping-list/code/action-init.lua', 'auras/trap/controls/general-mail-list/code/action-init.lua',
    'auras/trap/controls/general-bank-list/code/action-init.lua', 'auras/trap/controls/general-leaving-town/code/action-init.lua',
    'auras/trap/controls/general-dungeon-readiness/code/action-init.lua', 'auras/trap/controls/general-surplus-mail/code/action-init.lua',
  }) do
    check(path, strings(path))
  end
  for _, path in ipairs({ 'README.md', 'docs/settings.md' }) do check(path, read(path)) end
end
