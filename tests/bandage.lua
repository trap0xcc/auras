-- The bandage's own 60 second timer (lib/bandage-timer.lua), the real icon and placeholder triggers
-- against a mocked game. In combat the player's auras are secret and reading one throws, so the mock
-- throws on any aura read there: the timer must come from our own casts and clock.
local data = require('tools.data')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local sandbox = require('tests.sandbox')

local modules = bundle.modules('.')
local auras = repo.scan('auras')
local function built(id)
  for _, e in ipairs(auras.entries) do
    if not e.ref and e.data.id == id then return bundle.build(e, modules, false) end
  end
  error('missing aura ' .. id)
end

local ICON, PLACE = 'General - Use Bandage', 'General - Use Bandage Placeholder'
local world
local function game()
  local w = {now = 1000, combat = false, debuff = nil, reads = 0, timers = {}, scanned = {}}
  w.env = sandbox(setmetatable({
    GetTime = function() return w.now end,
    InCombatLockdown = function() return w.combat end,
    C_Item = {GetItemCount = function() return 0 end, GetItemSpell = function(id) return 'Bandage', id + 100000 end},
    C_UnitAuras = {GetAuraDataBySpellName = function(unit, name, filter)
      assert(not w.combat, 'an aura read in combat throws in the client')
      assert(unit == 'player' and name == 'Recently Bandaged' and filter == 'HARMFUL')
      w.reads = w.reads + 1
      return w.debuff and {expirationTime = w.debuff}
    end},
    C_Timer = {After = function(delay, f) w.timers[#w.timers + 1] = {at = w.now + delay, f = f} end},
    WeakAuras = {ScanEvents = function(e) w.scanned[#w.scanned + 1] = e end},
    aura_env = {id = ICON},
  }, {__index = _G}))
  w.env._G = w.env
  return w
end
-- A trigger of an aura (by its index), run as that aura against the shared world.
local function trigger(w, id, index)
  local def = built(id)
  local env = setmetatable({aura_env = {id = id}}, {__index = w.env})
  local custom = def.triggers[index].trigger.custom
  local f = setfenv(data.compile('return ' .. custom, 'trigger'), env)()
  local states = {}
  return function(...) f(states, ...) return states[''] or {show = false} end
end
local function cast(w, icon, place, spell)
  icon('UNIT_SPELLCAST_SUCCEEDED', 'player', 'guid', spell)
  return place('UNIT_SPELLCAST_CHANNEL_START', 'player', 'guid', spell)
end

local def = built(ICON)
assert(def.triggers[4].trigger.custom:find('bandage-timer', 1, true)
  and def.triggers[4].trigger.events:find('UNIT_SPELLCAST_SUCCEEDED:player', 1, true)
  and def.triggers[4].trigger.events:find('TRAP_LIBRARY', 1, true), 'the icon has the timer trigger, and listens for the library')
assert(def.triggers[2].trigger.type == 'aura2' and def.triggers[5].trigger.events == 'TRAP_CHILL TRAP_LIBRARY'
  and def.triggers.activeTriggerMode == 3, 'the real debuff stays, not chilling last, the click trigger active')
local pdef = built(PLACE)
assert(pdef.triggers[1].trigger.type == 'custom' and pdef.progressSource[1] == 1, 'the placeholder\'s swipe is the timer')

local bandage, other = 3531 + 100000, 12345

-- Ready: the icon's trigger shows, the placeholder has no swipe.
world = game()
local icon, place = trigger(world, ICON, 4), trigger(world, PLACE, 1)
local i, p = icon('STATUS'), place('STATUS')
assert(i and i.show and p and p.show and p.progressType == 'static' and not p.expirationTime, 'ready: no swipe, icon trigger on')

-- A bandage cast in combat starts our own 60 seconds, with no aura read.
world.combat, world.reads = true, 0
i = icon('UNIT_SPELLCAST_SUCCEEDED', 'player', 'guid', other)
assert(i.show, 'another spell changes nothing')
p = cast(world, icon, place, bandage)
i = icon('UNIT_AURA', 'player')
assert(not i.show, 'the icon hides on cooldown')
assert(p.show and p.progressType == 'timed' and p.duration == 60 and p.expirationTime == 1060, 'the placeholder swipes our own numbers')
assert(world.reads == 0, 'no aura was read in combat')
local fires
for _, t in ipairs(world.timers) do if t.at > 1060 and t.at < 1061 then fires = t end end
assert(fires, 'a game timer sends TRAP_BANDAGE when it ends')
fires.f()
assert(world.scanned[#world.scanned] == 'TRAP_BANDAGE', 'and it does')
assert(icon('UNIT_SPELLCAST_SUCCEEDED', 'player', 'guid', bandage) and not icon('PLAYER_REGEN_DISABLED').show, 'still cooling')

-- Another unit's cast does nothing.
world = game()
icon = trigger(world, ICON, 4)
icon('STATUS')
assert(icon('UNIT_SPELLCAST_SUCCEEDED', 'target', 'guid', bandage).show, 'a cast by someone else does not count')

-- The 60 seconds pass: the icon is back, the swipe is gone.
world = game()
icon, place = trigger(world, ICON, 4), trigger(world, PLACE, 1)
world.combat = true
cast(world, icon, place, bandage)
world.now = 1059
assert(not icon('TRAP_BANDAGE').show and place('TRAP_BANDAGE').progressType == 'timed', 'not yet')
world.now = 1061
i, p = icon('TRAP_BANDAGE'), place('TRAP_BANDAGE')
assert(i.show and p.progressType == 'static' and not p.expirationTime, 'after 60 seconds: usable again')

-- Out of combat the real debuff wins: its end replaces ours, and a missing one clears the timer.
world = game()
icon, place = trigger(world, ICON, 4), trigger(world, PLACE, 1)
world.combat = true
cast(world, icon, place, bandage)
world.combat = false
world.debuff = 1042
p = place('PLAYER_REGEN_ENABLED')
assert(p.expirationTime == 1042 and not icon('PLAYER_REGEN_ENABLED').show, 'resynced to the real debuff')
world.debuff = nil
world.now = 1010
assert(icon('UNIT_AURA', 'player').show and place('UNIT_AURA', 'player').progressType == 'static', 'the debuff is gone (cleansed): the timer does not overstay')
-- Just after a cast the debuff may not be there yet: the cast counts for a moment.
world = game()
icon, place = trigger(world, ICON, 4), trigger(world, PLACE, 1)
cast(world, icon, place, bandage)
assert(not icon('UNIT_AURA', 'player').show, 'a debuff that is not there yet does not clear a cast just made')
world.now = 1005
assert(icon('UNIT_AURA', 'player').show, 'later it does')
-- A bandage from someone else shows too, out of combat.
world.debuff = 1050
assert(place('UNIT_AURA', 'player').expirationTime == 1050 and not icon('UNIT_AURA', 'player').show, 'a bandage another player used')

-- Death removes the debuff: the timer is cleared (in combat, where nothing can be read).
world = game()
icon, place = trigger(world, ICON, 4), trigger(world, PLACE, 1)
world.combat = true
cast(world, icon, place, bandage)
assert(icon('PLAYER_DEAD').show and place('PLAYER_DEAD').progressType == 'static', 'death clears it')
-- Login: the debuff survives a relog, and is read.
world = game()
icon, place = trigger(world, ICON, 4), trigger(world, PLACE, 1)
world.debuff = 1030
assert(place('PLAYER_ENTERING_WORLD').expirationTime == 1030 and not icon('PLAYER_ENTERING_WORLD').show, 'login: the debuff is read')
world.debuff, world.now = nil, 1001
assert(icon('PLAYER_ENTERING_WORLD').show, 'login without it: ready')

print('bandage timer tests passed')
