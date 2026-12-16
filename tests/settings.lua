-- The settings (TrapKit's settings and lib/aura-settings.lua, see docs/settings.md): the layers, what make install hands over, and every
-- default for a spread of characters.
local sandbox = require('tests.sandbox')
local tools = require('tools.settings')
local modules = require('tools.bundle').modules('.')

-- A game with the library loaded, playing `name`.
local function game(name, extra)
  local env = setmetatable(extra or {}, {__index = _G})
  local sent = {}
  env.UnitName = function() return name or 'Trap' end
  env.WeakAuras = {ScanEvents = function(event) sent[#sent + 1] = event end}
  env.C_Item = env.C_Item or {GetItemCount = function() return 0 end}   -- empty bags (the Combat bar's potions)
  sandbox(env)
  return env.TrapAurasLibrary.require('settings'), env, sent
end

-- The pack's own side of the settings (bars, icons turned off, each aura's config) in game `env`.
local function own(env)
  return env.TrapAurasLibrary.require('aura-settings')
end

-- Several settings in one change: both places of a drag, looked at once.
do
  local S, _, sent = game()
  local before = #sent
  S.setMany({ { 'combat.x', 120 }, { 'combat.y', -80 } }, 'character')
  assert(S.get('combat.x') == 120 and S.get('combat.y') == -80, 'both values are kept')
  assert(#sent == before + 1, 'two values, one change')
end

-- The layers: profile over character over account over the default.
do
  local S, env, sent = game()
  assert(select(1, S.get('pet.name')) == '' and select(2, S.get('pet.name')) == 'default')
  S.set('pet.name', 'Account Pet', 'account')
  assert(S.get('pet.name') == 'Account Pet' and select(2, S.get('pet.name')) == 'account' and sent[#sent] == 'TRAP_LIBRARY')
  S.set('pet.name', 'Mine', 'character')
  assert(S.get('pet.name') == 'Mine' and select(2, S.get('pet.name')) == 'character')
  S.set('pet.name', 'Raid Pet', 'profile')
  assert(S.profile() == 'Standard' and S.get('pet.name') == 'Raid Pet', 'Standard until another is picked, and it is a profile like any')
  S.clear('pet.name', 'profile')
  S.use('Raid Night')
  S.set('pet.name', 'Raid Pet', 'profile')
  assert(S.get('pet.name') == 'Raid Pet' and select(2, S.get('pet.name')) == 'profile' and S.profiles()[5] == 'Raid Night')
  S.clear('pet.name', 'profile')
  assert(S.get('pet.name') == 'Mine')
  S.clear('pet.name', 'character')
  assert(S.get('pet.name') == 'Account Pet')
  -- what is kept is plain, and only what was set: a cleared value leaves no empty table behind
  local saved = env.TrapAurasLibraryEnv.saved
  assert(saved.account.pet.name == 'Account Pet' and saved.characters['Trap'].pet == nil and saved.profiles['Raid Night'].pet == nil)
  -- a changed setting calls the code that asked to hear of it, one per name
  local heard = 0
  S.watch('General - Pet', function() heard = heard + 1 end)
  S.watch('General - Pet', function() heard = heard + 10 end)
  S.set('pet.plain', false, 'account')
  assert(heard == 10)
  -- another character on the same account sees the account layer and the profiles, not the rest
  env.UnitName = function() return 'Alt' end
  assert(S.get('pet.name') == 'Account Pet' and S.profile() == 'Standard' and S.profiles()[5] == 'Raid Night')
  env.UnitName = function() return 'Trap' end
  local ok = pcall(S.set, 'no.such', 1, 'account')
  assert(not ok, 'an unknown setting is refused')
end

-- The window edits one level at a time: what a level sets itself, what it falls back to, any
-- character's level, and profiles made and deleted.
do
  local S, env = game()
  S.set('pet.name', 'Squirrel', 'account')
  assert(S.stored('pet.name', 'account') == 'Squirrel' and S.stored('pet.name', 'character') == nil)
  assert(S.under('pet.name', 'character') == 'Squirrel' and select(2, S.under('pet.name', 'character')) == 'account')
  assert(S.under('pet.name', 'account') == '' and select(2, S.under('pet.name', 'account')) == 'default')
  S.set('pet.name', 'Panda', 'character')
  assert(S.stored('pet.name', 'account') == 'Squirrel', 'setting a character leaves every character\'s alone')
  assert(S.under('pet.name', 'profile') == 'Panda' and select(2, S.under('pet.name', 'profile')) == 'character')
  -- another character, edited from this one
  S.set('pet.name', 'Zergling', 'character', 'Bank')
  assert(S.stored('pet.name', 'character', 'Bank') == 'Zergling' and S.get('pet.name') == 'Panda')
  assert(table.concat(S.characters(), ',') == 'Bank,Trap')
  env.UnitName = function() return 'Bank' end
  assert(S.get('pet.name') == 'Zergling')
  env.UnitName = function() return 'Trap' end
  -- profiles: made, edited before anyone uses them, used, deleted
  S.create('Raid Night')
  S.set('pet.name', 'Raid Pet', 'profile', 'Raid Night')
  assert(S.get('pet.name') == 'Panda', 'a profile nobody uses changes nothing')
  S.use('Raid Night')
  assert(S.get('pet.name') == 'Raid Pet')
  S.remove('Raid Night')
  assert(S.profile() == 'Standard' and S.get('pet.name') == 'Panda' and #S.profiles() == 4)
end

-- The pack's hooks into TrapKit's window (settings-hooks): the minimap button's own clicks and
-- tooltip lines, the Combat bar's settings as the bar has them now, and a click away from a list.
do
  local S, env, sent = game()
  local L = env.TrapAurasLibrary.require
  local hooks, window = L('settings-hooks').minimap, L('settings-window')
  local keys, slid, toggled = {}, nil, 0
  rawset(env, 'IsControlKeyDown', function() return keys.ctrl end)
  rawset(env, 'IsShiftKeyDown', function() return keys.shift end)
  rawset(env, 'GetTime', function() return 100 end)
  window.slider = function(m, text, fn) slid = {m, text, fn} end
  L('stock-overview').toggle = function() toggled = toggled + 1 end
  assert(not hooks.click(nil, 'LeftButton') and not hooks.click(nil, 'RightButton'), 'plain clicks are the window\'s')
  keys.shift = true
  assert(hooks.click(nil, 'LeftButton') and toggled == 1, 'Shift+click: the stock overview')
  assert(not hooks.click(nil, 'RightButton'), 'Shift+right-click: the profiles')
  keys.ctrl = true
  assert(hooks.click(nil, 'LeftButton') and slid[1] == S.get('chill.minutes') and slid[2] == 'Hide everything for')
  local n = #sent
  slid[3](5)
  assert(sent[n + 1] == 'DADDYCHILL', 'the slider\'s time hides everything')
  env.TrapAurasHidden = {stacks = 2, expirationTime = 220}
  slid = nil
  assert(hooks.click(nil, 'LeftButton') and not slid and sent[n + 2] == 'DADDYCHILL', 'hidden: all back at once')
  local lines, pairs_ = {}, {}
  hooks.state({AddLine = function(_, text) lines[#lines + 1] = text end})
  assert(lines[1] == '2 auras hidden for 2 minutes', tostring(lines[1]))
  hooks.clicks(function(left, right) pairs_[#pairs_ + 1] = left .. ': ' .. right end, {AddLine = function() end})
  assert(pairs_[3] == 'Shift + Click: Stock overview' and pairs_[4] == 'Ctrl + Shift + Click: Show everything', pairs_[4])
  -- nothing picked on the slider yet: no time, as the menus say; once picked, the time
  env.TrapAurasHidden = nil
  pairs_ = {}
  hooks.clicks(function(left, right) pairs_[#pairs_ + 1] = left .. ': ' .. right end, {AddLine = function() end})
  assert(pairs_[4] == 'Ctrl + Shift + Click: Hide everything for a while...', pairs_[4])
  assert(pairs_[5] == 'Ctrl + Shift + Click a profile: Use it for a while...', pairs_[5])
  S.set('chill.minutes', 10)
  pairs_ = {}
  hooks.clicks(function(left, right) pairs_[#pairs_ + 1] = left .. ': ' .. right end, {AddLine = function() end})
  assert(pairs_[4] == 'Ctrl + Shift + Click: Hide everything for 10 minutes', pairs_[4])
  env.TrapAurasHidden = {stacks = 2, expirationTime = 220}
  assert(hooks.ticking() and hooks.lendMinutes() == S.get('temporary.minutes'))
  env.TrapAurasHidden = nil
  assert(not hooks.ticking())
  -- the Combat places and size at their defaults, and the position's boxes (the swap column bounds)
  local by = {}
  for _, s in ipairs(S.list) do by[s.key] = s end
  assert(type(by['combat.places'].effective()) == 'table' and #by['combat.places'].effective() == 15
    and by['combat.places'].put and type(by['combat.columns'].effective()) == 'number')
  -- every derived number works out at its defaults, as the window asks for it (settings.get gives
  -- more than the value: a call that passes it on whole must not take the rest as arguments)
  local derived = 0
  for _, s in ipairs(S.list) do
    if s.derive then s.derive(S.get(s.key), false); derived = derived + 1 end
  end
  assert(derived > 0)
  rawset(env, 'GetInventoryItemID', function() end)   -- no trinkets worn, no swap offers
  L('trinket-swap').current = function() return {offers = {}} end
  local boxes = by['combat.x'].preview()
  assert(boxes[#boxes].bound and not boxes[1].bound, 'the bars drawn, the swap column only bounding')
  -- a right-click away from a list opens the menu of the icon under the mouse
  local opened
  env.TrapAurasIcons = {['Mage - Armor'] = {trapRightClick = function() opened = true end,
    IsVisible = function() return true end, IsMouseOver = function() return true end}}
  window.away('LeftButton'); assert(not opened)
  window.away('RightButton'); assert(opened)
  env.TrapAurasIcons = nil
end

-- A character's whole name comes from the player frame (UnitName gives the first name only in WoW
-- Forever); each character is noted when it enters the world, and one can be forgotten.
do
  local S, env, sent = game('Cuda')
  assert(S.me() == 'Cuda', 'no player frame text yet: the first name')
  env.PlayerName = {GetText = function() return 'Cuda Kernel' end}
  assert(S.me() == 'Cuda Kernel')
  S.arrive()
  local n = #sent
  env.PlayerName = {GetText = function() return 'Cuda Bank' end}
  S.arrive()
  assert(#sent == n + 1, 'another name: the pack is told')
  assert(table.concat(S.characters(), ',') == 'Cuda Bank,Cuda Kernel')
  S.forget('Cuda Kernel')
  assert(table.concat(S.characters(), ',') == 'Cuda Bank')
end

-- What make install hands over (config.local.lua, through AuraSync): taken once per install, over
-- what the game had; a reset empties every layer first.
do
  local given = {id = 'one', account = {pet = {name = 'From File'}, nope = {x = 1}},
    characters = {['Trap'] = {profile = 'Farming', mount = {skip = {'Brown Horse'}}}},
    profiles = {Farming = {pet = {plain = false}}}}
  local S, env = game('Trap', {AuraSyncSettings = given})
  local saved = env.TrapAurasLibraryEnv.saved
  assert(S.get('pet.name') == 'From File' and S.profile() == 'Farming' and S.get('pet.plain') == false)
  assert(S.get('mount.skip')[1] == 'Brown Horse' and saved.account.nope == nil, 'only known settings are taken')
  S.set('pet.name', 'Changed In Game', 'account')
  S.apply(given)
  assert(S.get('pet.name') == 'Changed In Game', 'the same install is not taken twice')
  S.apply({id = 'two', account = {pet = {name = 'Next Install'}}})
  assert(S.get('pet.name') == 'Next Install' and S.profile() == 'Farming', 'a new install wins, and leaves the rest')
  S.apply({id = 'three', reset = true})
  assert(S.get('pet.name') == '' and S.profile() == 'Standard' and next(saved.profiles) == nil, 'a reset: only the defaults')
  -- where the minimap button and the window sit come back from the installer too
  S.apply({id = 'four', reset = true, minimap = {minimapPos = 215}, window = {x = 10, y = 20, w = 700, h = 600}})
  assert(S.place('minimap').minimapPos == 215 and S.place('window').w == 700, 'the button and the window where config.local.lua puts them')
end

-- Every default, for a spread of characters: a value of the setting's kind, from the character alone.
do
  local list = tools.list(modules)
  local kinds = {text = 'string', toggle = 'boolean', number = 'number', choice = 'string', list = 'table', choices = 'table'}
  local characters = {
    {class = 'MAGE', race = 'Scourge', level = 1, faction = 'Horde', professions = {}},
    {class = 'WARRIOR', race = 'Human', level = 60, faction = 'Alliance', professions = {Alchemy = 300, Mining = 1}},
    {class = 'ROGUE', race = 'Orc', level = 25, faction = 'Horde', professions = {Engineering = 150}},
  }
  local n = 0
  for key, s in pairs(list) do
    for _, who in ipairs(characters) do
      -- no game function: a default reads only the character it is given
      local value = setfenv(s.default, {})(who)
      assert(type(value) == kinds[s.type], key .. ': a default of the wrong kind for a level ' .. who.level .. ' ' .. who.class)
      n = n + 1
    end
  end
  assert(n >= 15, n)
end

-- Every profession reaches the defaults, the secondary ones included, by its English name (seen in
-- the client: only the first came through, so a miner with Fishing got the Mining camp item).
do
  local list = {[1] = {'Bergbau', 300, 186}, [4] = {'Angeln', 150, 356}, [6] = {'Erste Hilfe', 225, 129}}
  local S = game('Trap', {
    GetProfessions = function() return 1, nil, nil, 4, nil, 6 end,
    GetProfessionInfo = function(i) local p = list[i]; return p[1], 0, p[2], 300, 0, 0, p[3] end,
  })
  local who = S.who()
  assert(who.professions.Mining == 300 and who.professions.Fishing == 150 and who.professions['First Aid'] == 225, 'all three, in English')
  assert(S.get('camp.item'):find('^Fishing:'), 'every stat (Fishing 150) beats the Mining items: ' .. S.get('camp.item'))
end

-- The camp item by default: the best the character's professions can put down, by what it gives.
do
  local camp = tools.list(modules)['camp.item']
  local function pick(class, professions)
    local value, why = setfenv(camp.default, {})({class = class, race = 'Scourge', level = 45, faction = 'Horde', professions = professions})
    return value:match('^(.-):'), why
  end
  assert(pick('MAGE', {}) == 'Fishing' and select(2, pick('MAGE', {})):find('no camp item', 1, true), 'nothing to put down: the fallback, said so')
  assert(pick('MAGE', {Fishing = 150, Engineering = 300}) == 'Fishing', 'every stat beats a station')
  assert(pick('MAGE', {Mining = 300, Engineering = 150}) == 'Engineering', 'a mage gets a station before melee attack power')
  assert(pick('WARRIOR', {Mining = 300, Engineering = 150}) == 'Mining', 'a warrior gets the attack power')
  assert(pick('MAGE', {Herbalism = 150, ['First Aid'] = 20}) == 'First Aid', 'staying alive before intellect')
  assert(pick('PRIEST', {Herbalism = 300, Tailoring = 300}) == 'Herbalism' or pick('PRIEST', {Herbalism = 300, Tailoring = 300}) == 'Tailoring', 'a caster stat for a caster')
  assert(pick('MAGE', {Fishing = 10}) == 'Fishing' and select(2, pick('MAGE', {Fishing = 10})):find('no camp item', 1, true), 'a rank too low does not count')
  -- the hybrids use both kinds of stat; a hunter does not use melee attack power
  assert(pick('PALADIN', {Mining = 300, Engineering = 300}) == 'Mining', 'a paladin uses attack power')
  assert(pick('DRUID', {Mining = 140, Herbalism = 300}) == 'Herbalism', 'a druid takes the higher of either kind')
  assert(pick('HUNTER', {Mining = 300, Engineering = 150}) == 'Engineering', 'a hunter gets a station before melee attack power')
  assert(pick('MAGE', {Mining = 300}) == 'Mining', 'the only one there is, though it is last for a mage')
  local _, why = pick('MAGE', {Engineering = 300})
  assert(why == 'the best your Engineering makes', why)
end

-- What Cannibalize also uses by default: water for a class with mana, food for one without.
do
  local also = tools.list(modules)['cannibalize.also']
  local function pick(class) return (setfenv(also.default, {})({class = class, professions = {}})) end
  assert(pick('MAGE') == 'Water' and pick('PRIEST') == 'Water' and pick('PALADIN') == 'Water')
  assert(pick('WARRIOR') == 'Food' and pick('ROGUE') == 'Food')
end

-- The mining pick reminder is on by default only for a miner.
do
  local picks = tools.list(modules)['stock.miningPicks.enabled']
  local function on(professions) return (setfenv(picks.default, {})({class = 'MAGE', professions = professions})) end
  assert(on({Mining = 1}) == true and on({Mining = 300, Engineering = 1}) == true)
  assert(on({}) == false and on({Engineering = 300}) == false)
  for _, key in ipairs({'stock.bombs.enabled', 'stock.targetDummies.enabled'}) do
    local d = tools.list(modules)[key].default
    assert(setfenv(d, {})({professions = {Engineering = 1}}) == true and setfenv(d, {})({professions = {Mining = 300}}) == false, key)
  end
end

-- AuraSync offers the deployment's settings to the library as a global (and nothing without any).
do
  local function boot(deployment)
    local env = setmetatable({print = function() end, UIParent = {CreateFontString = function() return setmetatable({}, {__index = function() return function() end end}) end},
      CreateFrame = function() return setmetatable({}, {__index = function() return function() end end}) end, SlashCmdList = {}}, {__index = _G})
    local addon = {deployment = deployment}
    for _, file in ipairs({'Model.lua', 'Reconcile.lua', 'AuraSync.lua'}) do
      setfenv(assert(loadfile('companion/' .. file)), env)('AuraSync', addon)
    end
    return env.AuraSyncSettings
  end
  local offered = boot({id = 'D1', settings = {account = {pet = {name = 'X'}}}, resetConfig = true})
  assert(offered.id == 'D1' and offered.reset == true and offered.account.pet.name == 'X')
  assert(boot({id = 'D2'}) == nil, 'no settings and no reset: nothing offered')
end
print('settings tests passed')

-- The shipped profiles: listed first and set nothing, but their defaults are their own; a player's
-- value in one still wins, and one is emptied, never removed.
do
  local S = game()
  assert(table.concat(S.profiles(), ',') == 'Standard,Hardcore,Farming,Roleplay', table.concat(S.profiles(), ','))
  assert(S.get('stock.healingPotions.urgent') == 1 and select(2, S.get('stock.healingPotions.urgent')) == 'default')
  S.use('Hardcore')
  local urgent, from, why = S.get('stock.healingPotions.urgent')
  assert(urgent == 2 and from == 'default' and why == "the Hardcore profile's default", why)
  assert(S.get('stock.campItems.enabled') == true and S.get('stock.food.supply') == 4)
  assert(S.under('stock.flasks.enabled', 'profile', 'Farming') == false, 'another profile: its own default')
  assert(S.under('stock.food.urgent', 'profile', 'Standard') == 1)
  S.set('stock.healingPotions.urgent', 6, 'profile')
  assert(S.get('stock.healingPotions.urgent') == 6, 'the player\'s own value in the profile wins')
  S.remove('Hardcore')
  assert(S.profile() == 'Hardcore' and S.get('stock.healingPotions.urgent') == 2 and #S.profiles() == 4, 'emptied, still in use')
  S.use('Standard')
  assert(S.get('stock.healingPotions.urgent') == 1)
end

-- The camp choices list the professions you can put something down with first, best first.
do
  local camp = tools.list(modules)['camp.item']
  local order, usable = setfenv(camp.order, {})({class = 'MAGE', professions = {Mining = 300, Fishing = 150, ['First Aid'] = 10}})
  assert(usable == 2 and order[1]:find('^Fishing:') and order[2]:find('^Mining:') and order[3]:find('^Alchemy:') and #order == 12, order[1])
end

-- Hardcore: no grace on any reminder.
do
  local S = game()
  assert(S.get('stock.healingPotions.grace') == 6 and S.get('stock.campItems.grace') == 40)
  S.use('Hardcore')
  assert(S.get('stock.healingPotions.grace') == 0 and S.get('stock.campItems.grace') == 0 and S.get('stock.flasks.grace') == 0)
end

-- Farming: the fight buffs are neither offered nor reminded of.
do
  local S = game()
  for _, key in ipairs({'elixirs.offer', 'flask.offer', 'food.offer', 'oil.offer', 'imbue.offer', 'camp.offer', 'pet.familiar', 'poison.offer'}) do
    assert(S.get(key) == true, key)
  end
  S.use('Farming')
  for _, key in ipairs({'elixirs.offer', 'flask.offer', 'food.offer', 'oil.offer', 'imbue.offer', 'camp.offer', 'pet.familiar', 'poison.offer',
      'stock.buffFood.enabled', 'stock.oils.enabled', 'stock.imbueScrolls.enabled', 'stock.familiarScrolls.enabled',
      'stock.campItems.enabled', 'stock.campfireKits.enabled', 'stock.flasks.enabled', 'stock.elixirs1.enabled', 'stock.mainHandPoisons.enabled', 'stock.offHandPoisons.enabled'}) do
    assert(S.get(key) == false, key)
  end
end

-- aura-settings.config is worked out once per aura, and again after any change.
do
  local S, env = game()
  local first = own(env).config('General - Pots')
  assert(first.rate == 2)
  S.set('stock.healingPotions.rate', 5, 'account')
  assert(own(env).config('General - Pots').rate == 5, 'a change is seen at once')
  S.use('Hardcore'); S.clear('stock.healingPotions.rate', 'account')
  assert(own(env).config('General - Pots').urgent == 2, 'and a profile\'s default')
  env.PlayerName = {GetText = function() return 'Trap Other' end}
  S.set('stock.healingPotions.urgent', 7, 'character')
  assert(own(env).config('General - Pots').urgent == 7)
  env.PlayerName = {GetText = function() return 'Trap' end}
  S.arrive()
  assert(own(env).config('General - Pots').urgent == 2, 'another name: worked out again')
end

-- A list set for the character stays when every character's is cleared (seen in play, not reproduced:
-- the trinkets read None everywhere after that).
do
  local S = game()
  S.set('trinkets.preference', {'A', 'B'}, 'account')
  S.set('trinkets.preference', {'C'}, 'character')
  S.clear('trinkets.preference', 'account')
  assert(S.stored('trinkets.preference', 'character')[1] == 'C' and S.get('trinkets.preference')[1] == 'C')
  assert(S.under('trinkets.preference', 'profile')[1] == 'C', 'the profile tab shows the character\'s')
end

-- Bars: an aura shows by its group's setting, which Roleplay turns off for all four.
do
  local S, env = game()
  local parents = {['Mage - Blink'] = 'CDs', ['General - Pots'] = 'Items', ['Trinket Swap'] = 'Trinkets', ['General - Mail List'] = 'Controls'}
  rawset(env, 'ForeverAuras', {GetData = function(id) return {parent = parents[id]} end})
  rawset(env, '_G', env)
  assert(own(env).shown('Mage - Blink') and own(env).shown('General - Pots') and own(env).shown('Trinket Swap'))
  S.set('show.cds', false, 'account')
  assert(not own(env).shown('Mage - Blink') and own(env).shown('General - Pots'))
  S.clear('show.cds', 'account')
  S.set('show.trinkets', false, 'account')
  assert(not own(env).shown('Trinket Swap'), 'the swap offers go with the Trinket Bar')
  S.clear('show.trinkets', 'account'); S.use('Roleplay')
  assert(not own(env).shown('Mage - Blink') and not own(env).shown('General - Pots') and not own(env).shown('Trinket Swap') and own(env).shown('General - Mail List'),
    'Roleplay: no bars, the rest as before')
  assert(S.get('leaving.summary') == false and S.get('readiness.summary') == false, 'Roleplay: no chat line on leaving town or at a dungeon door')
  assert(own(env).shown('Unknown Aura'), 'an aura of no known group shows')
  -- another class's or race's never shows, whatever its load conditions let through (a mage was
  -- shown Thistle Teas); General and a profession's show for anyone
  local who = S.who(); who.class, who.race = 'MAGE', 'Scourge'
  S.use('Standard')
  assert(not own(env).shown('Rogue - Thistle Teas') and not own(env).shown('Warrior - Rage Potions'), 'another class\'s')
  assert(not own(env).shown('Troll - Berserking') and not own(env).shown('Night Elf - Shadowmeld'), 'another race\'s')
  assert(own(env).shown('Mage - Ice Block') and own(env).shown('Undead - Cannibalize'), 'its own class\'s and race\'s')
  assert(own(env).shown('Fishing - Some Icon') and own(env).shown('General - Mail List'), 'anyone\'s')
end

-- Profiles for a while, as a stack: each one lent goes on top, those under it that would end sooner
-- go, and when the top one ends the next comes back, then the profile from before them all; after a
-- reload too. Picking a profile for good clears the lot.
do
  local now, timers = 1000, {}
  local S = game('Trap', {time = function() return now end, print = function() end,
    C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}})
  S.use('Hardcore')
  S.lend('Roleplay', 30)                                  -- until 2800
  S.lend('Farming', 2)                                    -- until 1120
  local lent, base = S.lent()
  assert(S.profile() == 'Farming' and #lent == 2 and lent[1][1] == 'Farming' and lent[2][1] == 'Roleplay' and base == 'Hardcore')
  S.expire(); assert(S.profile() == 'Farming', 'too early: nothing')
  now = 1120; timers[#timers]()
  assert(S.profile() == 'Roleplay' and #S.lent() == 1, 'two minutes of Farming, then Roleplay')
  now = 2800; S.expire()
  assert(S.profile() == 'Hardcore' and S.lent() == nil, 'then back to the start')
  -- a longer one clears those under it, which could never come back
  now = 3000
  S.lend('Roleplay', 2); S.lend('Farming', 10)
  lent = S.lent()
  assert(#lent == 1 and lent[1][1] == 'Farming', 'Roleplay would end first: gone')
  -- after a reload or a login, once the time is up
  now = 9000; S.arrive(); timers[#timers]()
  assert(S.profile() == 'Hardcore', 'a login after the time: back at once')
  -- picking one for good clears them all
  S.lend('Roleplay', 30); S.lend('Farming', 2); S.use('Standard'); now = 99999; S.expire()
  assert(S.profile() == 'Standard' and S.lent() == nil)
end

-- Durations in words.
do
  local S = game()
  assert(S.duration(0.1) == '6 seconds' and S.duration(1) == '1 minute' and S.duration(5) == '5 minutes')
  assert(S.duration(2.5) == '2 minutes 30 seconds' and S.duration(1 / 60) == '1 second', S.duration(2.5))
  assert(S.duration(0.0999) == '6 seconds' and S.duration(0) == '0 seconds', 'rounded to the second; nothing left says so')
end

-- Right-click on a reminder with tiers: its choices, the one in use marked; a pick is kept where
-- the value came from, for this character while it is the default.
do
  local S, env = game()
  local menu, window = env.TrapAurasLibrary.require('tier-menu'), env.TrapAurasLibrary.require('settings-window')
  local scripts, mouse = {}, false
  local region = {EnableMouse = function(_, on) mouse = on end, SetScript = function(_, k, fn) scripts[k] = fn end}
  local pick = {EnableMouse = function() end, SetScript = function() end}
  rawset(env, 'TrapAurasIcons', {['General - Camp Items'] = region, ['Mining - Mining Picks'] = pick, ['General - Hiding'] = {}})
  rawset(env, 'InCombatLockdown', function() return false end)
  local shown, picked
  window.choose = function(_, names, pick, _, show) shown = {names = names, show = show}; picked = pick end
  menu.attach('General - Hiding')                        -- not an item reminder: nothing, and no error on a bare table
  menu.attach('Mining - Mining Picks')                   -- no tiers: only the line that turns it off
  assert(pick.trapTurnOff, 'the tooltip says a right-click turns it off')
  pick.trapRightClick(pick)
  assert(table.concat(shown.names, ',') == 'Hide until level...,-,Turn this item reminder off', 'only those lines: ' .. table.concat(shown.names, ','))
  picked('Turn this item reminder off')
  assert(S.get('stock.miningPicks.enabled') == false, 'off')
  shown = nil
  menu.attach('General - Camp Items')
  assert(mouse and scripts.OnMouseUp, 'the icon takes the mouse')
  scripts.OnMouseUp(region, 'LeftButton'); assert(not shown, 'a left click opens nothing')
  scripts.OnMouseUp(region, 'RightButton')
  assert(shown.names[5] == 'Lowest' and shown.show('Best I can use'):find('ff40ff40'), 'the one in use in green')
  assert(shown.names[9] == 'Turn this item reminder off' and #shown.names == 9, 'turning it off is the last line')
  assert(table.concat(shown.names, ',', 5) == 'Lowest,-,Hide until level...,-,Turn this item reminder off', 'a divider after the tiers and after hiding: ' .. table.concat(shown.names, ','))
  assert(shown.show('Lowest') == 'Lowest', 'no line in the state: just the choice')
  local line = env.TrapAurasLibrary.require('craft-tiers').campLine(7).tiers
  rawset(env, 'C_Item', {GetItemIconByID = function() return 4777763 end})
  region.state = {tierLine = line, tierValue = 225, tierTop = 300}
  scripts.OnMouseUp(region, 'RightButton')
  assert(shown.show('Lowest') == 'Lowest:  |T4777763:0|t Fish Bowl (skill 20): +8% all stats' and shown.show('Best I can use'):find('Fishing Rack (skill 140)', 1, true), shown.show('Lowest'))
  -- with Auctionator, each tier's auction price after it (restock-tip's); none where it has none
  local asked = {}
  rawset(env, 'Auctionator', {API = {v1 = {GetAuctionPriceByItemID = function(who, id)
    asked[#asked + 1] = who
    return id == line[1].ids[1] and 12345 or nil
  end}}})
  scripts.OnMouseUp(region, 'RightButton')
  local coins = env.TrapAurasLibrary.require('restock-tip').money(12345)
  assert(coins:find('^1|T') and shown.show('Lowest') == 'Lowest:  |T4777763:0|t Fish Bowl (skill 20): +8% all stats  ' .. coins, shown.show('Lowest'))
  assert(not shown.show('Best I can use'):find('Icon', 1, true) and asked[1] == 'TrapAuras', 'no price: just the item, ' .. shown.show('Best I can use'))
  rawset(env, 'Auctionator', nil); scripts.OnMouseUp(region, 'RightButton')
  assert(shown.show('Lowest') == 'Lowest:  |T4777763:0|t Fish Bowl (skill 20): +8% all stats', 'without Auctionator: no price')
  -- how many of a tier are in the bags, after it, when there are any
  rawset(env, 'C_Item', {GetItemIconByID = function() return 4777763 end,
    GetItemCount = function(id) return id == line[1].ids[1] and 3 or 0 end})
  scripts.OnMouseUp(region, 'RightButton')
  assert(shown.show('Lowest') == 'Lowest:  |T4777763:0|t Fish Bowl (skill 20): +8% all stats  |cffffd1003 in bags|r', shown.show('Lowest'))
  assert(not shown.show('Best I can use'):find('in bags', 1, true), 'none: nothing said')
  rawset(env, 'C_Item', {GetItemIconByID = function() return 4777763 end})
  assert(table.concat(shown.names, ',') == 'Best I can use,One tier lower,-,Hide until level...,-,Turn this item reminder off', 'two tiers open: a choice for each, the rest come to the same: ' .. table.concat(shown.names, ','))
  region.state = {tierLine = line, tierValue = 20, tierTop = 300}
  scripts.OnMouseUp(region, 'RightButton')
  assert(table.concat(shown.names, ',') == 'Hide until level...,-,Turn this item reminder off', 'one tier open: nothing to choose, and no divider for it')
  -- with the hiding switch there, "Hide for a while..." before turning it off, which hides it as
  -- Ctrl+Shift+click does
  local sent
  rawset(env, 'TrapAurasSwitch', {}); rawset(env, 'TrapAurasSendAway', function(id) sent = id end)
  scripts.OnMouseUp(region, 'RightButton')
  assert(table.concat(shown.names, ',') == 'Hide for a while...,Hide until level...,-,Turn this item reminder off', table.concat(shown.names, ','))
  -- while a hiding counts down the line says what is left, as it is drawn (and drawn again)
  rawset(env, 'TrapAurasHidden', {expirationTime = 270, stacks = 1})
  assert(shown.show('Hide for a while...') == 'Hide for 4 minutes 30 seconds', shown.show('Hide for a while...'))
  rawset(env, 'TrapAurasHidden', {expirationTime = -5, stacks = 1})
  assert(shown.show('Hide for a while...') == 'Hide for a while...', 'run out: a while again')
  rawset(env, 'TrapAurasHidden', nil)
  picked('Hide for a while...')
  assert(sent == 'General - Camp Items', 'sent away: ' .. tostring(sent))
  rawset(env, 'TrapAurasSwitch', nil); rawset(env, 'TrapAurasSendAway', nil)
  region.state = {tierLine = line, tierValue = 225, tierTop = 300}
  scripts.OnMouseUp(region, 'RightButton')
  picked('Lowest')
  assert(S.get('stock.campItems.tier') == 'Lowest' and select(2, S.get('stock.campItems.tier')) == 'character')
  assert(S.get('stock.campItems.enabled') ~= false, 'a tier pick leaves it on')
  -- Shift+right-click on a reminder with a kind to choose: that setting's menu, kept the same way
  local bombs = {EnableMouse = function() end, SetScript = function() end}
  env.TrapAurasIcons['Engineering - Bombs'] = bombs
  menu.attach('Engineering - Bombs')
  assert(bombs.trapKindName == 'what makes a bomb best', 'the tooltip line\'s words: ' .. tostring(bombs.trapKindName))
  rawset(env, 'IsShiftKeyDown', function() return true end)
  bombs.trapRightClick(bombs)
  assert(shown.names[2] == 'Most damage' and shown.show('Longest stun'):find('ff40ff40'), 'the kinds, the one in use in green')
  assert(shown.names[#shown.names] ~= 'Turn this item reminder off', 'the kind menu has no off line')
  for _, name in ipairs(shown.names) do assert(name ~= window.RULE, 'the kinds alone: no divider') end
  picked('Most damage')
  assert(S.get('bombs.focus') == 'Most damage' and select(2, S.get('bombs.focus')) == 'character', 'kept for the character')
  rawset(env, 'IsShiftKeyDown', function() return false end)
  bombs.trapRightClick(bombs)
  assert(shown.names[1] == 'Best I can use', 'without Shift: the tiers')
  assert(region.trapKindName == nil, 'camp items have no kind on their reminder: no Shift line')
  -- the settings window follows the change on its own (it watches the settings), but not while
  -- someone is typing in it
  local redrawn = 0
  local was = window.refresh
  window.refresh = function() redrawn = redrawn + 1 end
  S.set('stock.campItems.tier', 'Two tiers lower', 'character')
  assert(redrawn >= 1, 'a change made elsewhere redraws the window')
  rawset(env, 'GetCurrentKeyBoardFocus', function() return {GetParent = function() return nil end} end)
  redrawn = 0
  S.set('stock.campItems.tier', 'Lowest', 'character')
  assert(redrawn >= 1, 'a box outside the window having the keyboard does not hold the redraw back')
  rawset(env, 'GetCurrentKeyBoardFocus', nil)
  window.refresh = was
  -- back to the default: the character's value goes, instead of a value equal to the default
  scripts.OnMouseUp(region, 'RightButton'); picked('Best I can use')
  assert(S.stored('stock.campItems.tier', 'character') == nil and select(2, S.get('stock.campItems.tier')) == 'default', 'the default again, not a value of its own')
  scripts.OnMouseUp(region, 'RightButton'); picked('Lowest')
  S.use('Farming'); S.set('stock.campItems.tier', 'One tier lower', 'profile')
  scripts.OnMouseUp(region, 'RightButton'); picked('Two tiers lower')
  assert(S.stored('stock.campItems.tier', 'profile') == 'Two tiers lower', 'kept in the profile, where it came from')
  shown = nil; rawset(env, 'InCombatLockdown', function() return true end)
  scripts.OnMouseUp(region, 'RightButton')
  assert(not shown, 'not in a fight')
  rawset(env, 'InCombatLockdown', function() return false end)
  scripts.OnMouseUp = nil; menu.attach('General - Camp Items')
  assert(scripts.OnMouseUp == nil, 'given the menu once')
  -- an icon whose tooltip already takes its clicks (restock-tip) hands the right-click on instead
  local hooked = false
  local tipped = {trapSearch = true, EnableMouse = function() end, SetScript = function() hooked = true end}
  env.TrapAurasIcons['General - Campfire Kits'] = tipped
  menu.attach('General - Campfire Kits')
  assert(not hooked and type(tipped.trapRightClick) == 'function')
end

-- Every Items icon has the right-click menu, ending with "Turn this item reminder off" (the mana
-- gem had none: it keeps no stock); turned off, it does not show, whatever its code.
do
  local _, env = game()
  local menu, window = env.TrapAurasLibrary.require('tier-menu'), env.TrapAurasLibrary.require('settings-window')
  rawset(env, 'InCombatLockdown', function() return false end)
  rawset(env, 'ForeverAuras', {GetData = function() return {parent = 'Items', regionType = 'icon'} end})
  local shown, picked
  window.choose = function(_, names, pick) shown = names; picked = pick end
  local icons, seen = {}, 0
  rawset(env, 'TrapAurasIcons', icons)
  for _, e in ipairs(require('tools.repo').scan('auras').entries) do
    if not e.ref and e.parent and e.parent.data.id == 'Items' then
      local id, region = e.data.id, {EnableMouse = function() end, SetScript = function() end}
      seen, icons[id], shown = seen + 1, region, nil
      menu.attach(id)
      assert(type(region.trapRightClick) == 'function', id .. ': no right-click menu')
      region.trapRightClick(region)
      assert(shown and shown[#shown] == 'Turn this item reminder off', id .. ': no off line')
      picked('Turn this item reminder off')
      assert(not own(env).shown(id), id .. ': still shown when turned off')
    end
  end
  assert(seen > 50, 'the Items icons: ' .. seen)
end

-- Right-click on a Buffs or CDs icon: "Turn this cooldown off", which keeps it in
-- cds.off (buffs.off for a buff); the window offers it back, turned off first.
do
  local S, env = game()
  rawset(env, 'ForeverAuras', {GetData = function(id) return {parent = id == 'Mage - Blink' and 'CDs' or 'Buffs'} end})
  local menu, window = env.TrapAurasLibrary.require('tier-menu'), env.TrapAurasLibrary.require('settings-window')
  local scripts = {}
  local region = {EnableMouse = function() end, SetScript = function(_, k, fn) scripts[k] = fn end}
  rawset(env, 'TrapAurasIcons', {['Mage - Blink'] = region})
  rawset(env, 'InCombatLockdown', function() return false end)
  local shown, picked
  window.choose = function(_, names, pick) shown, picked = names, pick end
  local tip = {}
  rawset(env, 'GameTooltip', {SetOwner = function() end, SetSpellByID = function(_, id) tip.spell = id end,
    AddLine = function(_, text) tip.line = text end, Show = function() end, Hide = function() end})
  env.ForeverAuras.GetData = function(id) return {parent = id == 'Mage - Blink' and 'CDs' or 'Buffs',
    triggers = {{trigger = {event = 'Cooldown Progress (Spell)', spellName = 1953}}}} end
  menu.attach('Mage - Blink')
  assert(region.trapIconOff == 'CDs', 'a CDs icon')
  scripts.OnEnter(region)
  assert(tip.spell == 1953 and tip.line == 'Right-click: turn this cooldown off', 'its spell\'s tooltip, and the line')
  -- a shared cooldown: the tooltip names what the icon shows now (its active trigger's state), not
  -- what its first trigger follows (seen in the client: a Big Iron Bomb's cooldown said Rough Dynamite)
  rawset(env.GameTooltip, 'SetHyperlink', function(_, link) tip.link = link end)
  region.state = {itemId = 4394}
  tip = {}; scripts.OnEnter(region)
  assert(tip.link == 'item:4394:0:0:0:0:0:0:0' and not tip.spell, 'the item the icon shows now: ' .. tostring(tip.link))
  region.state = nil
  tip = {}; scripts.OnEnter(region)
  assert(tip.spell == 1953 and not tip.link, 'and back to its own spell once the state names none')
  scripts.OnMouseUp(region, 'RightButton')
  assert(table.concat(shown, ',') == 'Hide until level...,-,Turn this cooldown off', 'hiding, then off: ' .. table.concat(shown, ','))
  rawset(env, 'TrapAurasSwitch', {})
  scripts.OnMouseUp(region, 'RightButton')
  assert(table.concat(shown, ',') == 'Hide for a while...,Hide until level...,-,Turn this cooldown off', 'hiding first, with the switch there')
  rawset(env, 'TrapAurasSwitch', nil)
  -- a bar's backdrop is drawn with its icons but is none: no tooltip, no menu, not offered to turn off
  local backdrop = {EnableMouse = function() error('the backdrop takes no mouse') end, SetScript = function() error('nor scripts') end}
  env.TrapAurasIcons['General - Combat Backdrop'] = backdrop
  local getData = env.ForeverAuras.GetData
  env.ForeverAuras.GetData = function(id)
    if id == 'General - Combat Backdrop' then return {parent = 'Combat', regionType = 'texture'} end
    return getData(id)
  end
  menu.attach('General - Combat Backdrop')
  assert(not backdrop.trapRightClick and own(env).bar('General - Combat Backdrop') == 'Combat' and not own(env).isIcon('General - Combat Backdrop'),
    'still in its bar (hidden with it), but not an icon')
  for _, id in ipairs(S.list.offerIcons('Combat')) do assert(id ~= 'General - Combat Backdrop', 'not in Never show') end
  -- the combat bar's own right-click: the empty field (the backdrop takes the click itself), and
  -- every icon of the bar has the line that turns its bar off last, by the bar's own Show setting
  -- (show.combat; show.trinkets for the trinkets and the swap offers), each bar apart from the other
  do
    local function field(bar)
      local f, sets, mouse = {}, {}, nil
      function f:EnableMouse(on) mouse = on end
      function f:SetScript(k, fn) sets[k] = fn end
      menu.attachField(f, bar)
      menu.attachField(f, bar)
      assert(mouse == true and sets.OnMouseUp and f.trapTierMenu, 'the field takes the mouse, once')
      return f, sets.OnMouseUp
    end
    local f, up = field('Combat')
    shown, picked = nil, nil
    up(f, 'LeftButton')
    assert(shown == nil, 'a left-click on it is no menu')
    rawset(env, 'InCombatLockdown', function() return true end)
    up(f, 'RightButton')
    assert(shown == nil, 'nor in a fight')
    rawset(env, 'InCombatLockdown', function() return false end)
    up(f, 'RightButton')
    assert(table.concat(shown, '|') == 'Turn the combat bar off', 'just the one line: ' .. table.concat(shown or {}, '|'))
    picked('Turn the combat bar off')
    assert(S.get('show.combat') == false and select(2, S.get('show.combat')) == 'character', 'kept for this character')
    assert(S.get('show.trinkets') == true, 'the trinket bar is not touched')
    S.clear('show.combat', 'character')
    assert(S.get('show.combat') == true)
    f, up = field('Trinket Bar')
    up(f, 'RightButton')
    assert(table.concat(shown, '|') == 'Turn the trinket bar off', 'the trinket backdrop: ' .. table.concat(shown or {}, '|'))
    picked('Turn the trinket bar off')
    assert(S.get('show.trinkets') == false and S.get('show.combat') == true, 'only the trinket bar')
    S.clear('show.trinkets', 'character')
    -- an action: its own line, then its bar's; a trinket and a swap offer: the trinket bar's alone
    local parents = {['Mage - Use Ice Block'] = 'Combat', ['General - Use Trinket 1'] = 'Trinket Bar', ['General - Swap Trinket 1'] = 'Trinkets'}
    local was = env.ForeverAuras.GetData
    env.ForeverAuras.GetData = function(id) return parents[id] and {parent = parents[id]} or was(id) end
    local cases = {
      {'Mage - Use Ice Block', 'Hide until level...|-|Turn this combat action off|Turn the combat bar off', 'Turn the combat bar off', 'show.combat'},
      {'General - Use Trinket 1', 'Hide until level...|-|Turn the trinket bar off', 'Turn the trinket bar off', 'show.trinkets'},
      {'General - Swap Trinket 1', 'Hide until level...|-|Turn the trinket bar off', 'Turn the trinket bar off', 'show.trinkets'},
    }
    for _, case in ipairs(cases) do
      local id, expect, line, key = unpack(case)
      local icon = {EnableMouse = function() end, SetScript = function() end}
      env.TrapAurasIcons[id] = icon
      menu.attach(id)
      icon.trapRightClick(icon)
      assert(table.concat(shown, '|') == expect, id .. ': ' .. table.concat(shown, '|'))
      picked(line)
      assert(S.get(key) == false, id .. ': turned its bar off')
      assert(S.get(key == 'show.combat' and 'show.trinkets' or 'show.combat') == true, id .. ': the other bar stays')
      assert(own(env).shown(id) == false, id .. ': it is gone now')
      S.clear(key, 'character')
      assert(own(env).shown(id) == true, id .. ': and back when the window turns it on')
    end
    -- "Turn this combat action off": the same list the window's Never show has, and the action goes at once
    local id = 'Mage - Use Ice Block'
    env.TrapAurasIcons[id].trapRightClick(env.TrapAurasIcons[id])
    picked('Turn this combat action off')
    assert(table.concat(S.get('combat.off'), '|') == id and select(2, S.get('combat.off')) == 'character', 'kept in combat.off')
    local bar = env.TrapAurasLibrary.require('combat-bar')
    assert(env.TrapAurasShown(id) == false and own(env).shown(id) == false and bar.shown(id, {}) == false and bar.shown(id .. ' Placeholder', {}) == false, 'gone with its placeholder')
    assert(S.list.offerIcons('Combat')[1] == id, 'the window lists it as turned off')
    S.clear('combat.off', 'character')
  end
  -- a buff with a choice of which (the armor): the others first, and a pick keeps it
  local armor = {EnableMouse = function() end, SetScript = function() end}
  env.TrapAurasIcons['Mage - Armor'] = armor
  menu.attach('Mage - Armor')
  armor.trapRightClick(armor)
  assert(shown[1] == 'Use Mage Armor instead' and shown[#shown] == 'Turn this buff off', 'the other armors, then off: ' .. table.concat(shown, ' | '))
  assert(table.concat(shown, '|', 2) == 'Use Molten Armor instead|-|Hide until level...|-|Turn this buff off', 'a divider between the groups: ' .. table.concat(shown, '|'))
  picked('Use Mage Armor instead')
  assert(S.get('armor.kind'):find('^Mage Armor') and select(2, S.get('armor.kind')) == 'character', 'kept for this character')
  armor.trapRightClick(armor)
  assert(shown[1]:find('^Use Frost/Ice Armor instead'), 'now Frost/Ice is offered: ' .. shown[1])
  -- the update icon's Manage macros...: each macro this character is offered, green when on; a
  -- pick turns it off (or on) and the list opens again
  rawset(env, 'TrapAurasMacros', {settings = {['Regen-Trap'] = 'macros.regen', ['Dummy-Trap'] = 'macros.targetDummy'}})
  local update = {EnableMouse = function() end, SetScript = function() end}
  env.TrapAurasIcons['General - Update Macros'] = update
  menu.attach('General - Update Macros')
  update.trapRightClick(update)
  assert(shown[1] == 'Manage macros...', 'first: ' .. table.concat(shown, '|'))
  local choose, show = window.choose, nil
  window.choose = function(_, names, pick, _, how) shown, picked, show = names, pick, how end
  picked('Manage macros...')
  assert(table.concat(shown, '|') == 'Regen-Trap|Dummy-Trap', 'the offered ones, in the window\'s order: ' .. table.concat(shown, '|'))
  assert(show('Regen-Trap'):find('40ff40') and show('Dummy-Trap'):find('off'), 'on green, off says so')
  picked('Regen-Trap')
  assert(S.get('macros.regen') == false and select(2, S.get('macros.regen')) == 'character' and shown[1] == 'Regen-Trap', 'off, and open again')
  picked('Regen-Trap')
  assert(S.get('macros.regen') == true, 'and on again')
  S.clear('macros.regen', 'character'); window.choose = choose; rawset(env, 'TrapAurasMacros', nil)
  scripts.OnMouseUp(region, 'RightButton')
  assert(own(env).shown('Mage - Blink'), 'shown until then')
  picked('Turn this cooldown off')
  assert(not own(env).shown('Mage - Blink') and select(2, S.get('cds.off.mage')) == 'character', 'turned off in the Mage list, for this character')
  assert(#S.get('cds.off') == 0 and #S.get('buffs.off.mage') == 0, 'the bar\'s own list and the buffs\' are others')
  env.ForeverAuras.GetData = function(id) return {parent = id:find('Intellect') and 'Buffs' or 'CDs'} end
  for _, id in ipairs({'Mage - Arcane Power', 'Mage - Ice Barrier', 'Mage - Arcane Intellect', 'General - Use Trinket', 'Troll - Berserking'}) do own(env).shown(id) end
  local offered = S.list.offerIcons('CDs', 'Mage')
  assert(table.concat(offered, ', ') == 'Mage - Blink, Mage - Arcane Power, Mage - Ice Barrier', 'turned off first, then by name: ' .. table.concat(offered, ', '))
  assert(table.concat(S.list.offerIcons('CDs'), ', ') == 'General - Use Trinket', 'the bar\'s own list: the General ones')
  assert(S.list.offerIcons('CDs', 'Troll')[1] == 'Troll - Berserking' and own(env).offKey('Troll - Berserking') == 'cds.off.troll', 'a race\'s in its own')
  assert(S.list.offerIcons('Buffs', 'Mage')[1] == 'Mage - Arcane Intellect', 'the buffs in their own list')
  local s = S.list[1]
  for _, x in ipairs(S.list) do if x.key == 'cds.off.nightElf' then s = x end end
  assert(s.key == 'cds.off.nightElf' and s.section == 'Night Elf' and s.label('Night Elf - Shadowmeld') == 'Shadowmeld', 'shown without the owner')
  S.set('cds.off.mage', {}, 'character')
  assert(own(env).shown('Mage - Blink'), 'unticked: back')
  -- the owners with a list are exactly those with icons on the bar, and the links name only those
  local have = {Buffs = {}, CDs = {}}
  for _, e in ipairs(require('tests.shipped').entries) do
    local folder = e.path:match('^auras/trap/(%a+)/')
    local owner = e.data and type(e.data.id) == 'string' and e.data.id:match('^(.-) %- ')
    local bar = folder == 'buffs' and 'Buffs' or folder == 'cds' and 'CDs'
    if bar and owner and owner ~= 'General' then have[bar][owner] = true end
  end
  for bar, owners in pairs(have) do
    local want, got = {}, {}
    for owner in pairs(owners) do want[#want + 1] = owner end
    for _, owner in ipairs(S.list.owners[bar]) do got[#got + 1] = owner end
    table.sort(want); table.sort(got)
    assert(table.concat(want, ',') == table.concat(got, ','), bar .. ': setting-list\'s owners ' .. table.concat(got, ',') .. ', the auras\' ' .. table.concat(want, ','))
  end
  local links = S.list.footers['Turned Off'].links
  local who = {class = 'ROGUE', race = 'Scourge', professions = {Mining = 1, Engineering = 1}}
  local function names(t) table.sort(t) return table.concat(t, ',') end
  assert(names(links(who, 'Buff Bar')) == 'Mining,Rogue', 'no undead buffs: ' .. names(links(who, 'Buff Bar')))
  assert(names(links(who, 'Cooldown Bar')) == 'Engineering,Rogue,Undead', names(links(who, 'Cooldown Bar')))
end

-- "Hide until level...": a second menu of levels; the one picked hides the icon on this character
-- until it gets there (a Combat action kept off like one with no place: no button), then it shows
-- by itself and its entry goes. The window's Fiddly Bits lists them, and unticking one has it back.
do
  local level = 12
  local S, env, sent = game('Trap', {UnitLevel = function() return level end})
  rawset(env, 'ForeverAuras', {GetData = function(id) return {parent = id == 'Mage - Blink' and 'CDs' or id:find(' %- Use ') and 'Combat' or 'Items'} end})
  local menu, window = env.TrapAurasLibrary.require('tier-menu'), env.TrapAurasLibrary.require('settings-window')
  local B, A = env.TrapAurasLibrary.require('combat-bar'), env.TrapAurasLibrary.require('aura-settings')
  rawset(env, 'IsSpellKnown', function() return true end)
  rawset(env, 'GetInventoryItemID', function() return nil end)
  env.TrapAurasLibrary.require('trinket-swap').current = function() return {offers = {}} end
  rawset(env, 'InCombatLockdown', function() return false end)
  rawset(env, 'GameTooltip', {SetOwner = function() end, AddLine = function() end, Show = function() end, Hide = function() end, SetText = function() end})
  local region = {EnableMouse = function() end, SetScript = function() end}
  local camp = {EnableMouse = function() end, SetScript = function() end}
  rawset(env, 'TrapAurasIcons', {['Mage - Blink'] = region, ['General - Camp Items'] = camp})
  local shown, picked
  window.choose = function(_, names, pick) shown, picked = names, pick end
  menu.attach('Mage - Blink')
  region.trapRightClick(region)
  assert(table.concat(shown, ',') == 'Hide until level...,-,Turn this cooldown off', table.concat(shown, ','))
  picked('Hide until level...')
  assert(table.concat(shown, ',') == 'Level 13,Level 14,Level 17,Level 20,Level 22', 'next, +2, +5, the next ten, +10: ' .. table.concat(shown, ','))
  assert(A.shown('Mage - Blink'))
  picked('Level 14')
  assert(S.get('hide.untilLevel')[1] == 'Mage - Blink@14' and select(2, S.get('hide.untilLevel')) == 'character', 'kept for this character')
  assert(not A.shown('Mage - Blink') and A.untilLevel('Mage - Blink') == 14 and #S.get('cds.off.mage') == 0, 'hidden, not turned off')
  -- picked again: the new level replaces the old
  region.trapRightClick(region); picked('Hide until level...'); picked('Level 13')
  assert(#S.get('hide.untilLevel') == 1 and A.untilLevel('Mage - Blink') == 13)
  -- an item reminder's menu has it too, before turning it off; near the top the levels stop at 60
  menu.attach('General - Camp Items')
  camp.trapRightClick(camp)
  assert(shown[#shown - 2] == 'Hide until level...' and shown[#shown] == 'Turn this item reminder off', table.concat(shown, ','))
  level = 57; S.relearn()
  camp.trapRightClick(camp); picked('Hide until level...')
  assert(table.concat(shown, ',') == 'Level 58,Level 59,Level 60', 'capped at 60: ' .. table.concat(shown, ','))
  level = 60; S.relearn()
  camp.trapRightClick(camp)
  for _, name in ipairs(shown) do assert(name ~= 'Hide until level...', 'nothing to wait for at the top') end
  assert(table.concat(shown, ',', #shown - 1) == '-,Turn this item reminder off' and shown[#shown - 2] ~= '-', 'no hiding: one divider, not two')
  assert(S.stored('hide.untilLevel', 'character') == nil, 'past 13: Blink\'s entry went')
  level = 12; S.relearn()
  A.hideUntil('Mage - Blink', 13)
  -- a Combat action hidden until a level is kept off like one with no place: no button in a fight
  A.hideUntil('Mage - Use Ice Block', 20)
  assert(B.shown('Mage - Use Ice Block', {}) == false and env.TrapAurasOffBar['Mage - Use Ice Block'] == true, 'kept off')
  assert(B.shown('Mage - Use Ice Block Placeholder', {}) == false, 'its placeholder with it')
  assert(env.TrapAurasShown('Mage - Use Ice Block') == false, 'the trigger every icon carries hides it')
  -- the window lists them, readably, and unticking one (the list kept without it) has it back now
  local s
  for _, x in ipairs(S.list) do if x.key == 'hide.untilLevel' then s = x end end
  assert(s.section == 'Fiddly Bits' and s.type == 'choices')
  assert(table.concat(s.choices(), '|') == 'Mage - Blink@13|Mage - Use Ice Block@20', table.concat(s.choices(), '|'))
  assert(s.label('Mage - Blink@13') == 'Mage - Blink, until level 13', s.label('Mage - Blink@13'))
  S.set('hide.untilLevel', {'Mage - Use Ice Block@20'}, 'character')
  assert(A.shown('Mage - Blink'), 'unticked: back now')
  A.hideUntil('Mage - Blink', 13)
  -- the level up (PLAYER_LEVEL_UP's level, even with UnitLevel a step behind): shown by itself,
  -- the pack told, and the entry gone; the one still to come stays
  local n = #sent
  S.relearn(13)
  assert(A.shown('Mage - Blink') and sent[#sent] == 'TRAP_LIBRARY' and #sent > n, 'back at 13, the icons asked again')
  assert(table.concat(S.get('hide.untilLevel'), '|') == 'Mage - Use Ice Block@20', 'its entry gone')
  assert(B.shown('Mage - Use Ice Block', {}) == false, 'not yet at 20')
  level = 25; S.relearn()
  assert(S.stored('hide.untilLevel', 'character') == nil, 'all reached: nothing kept')
  assert(B.shown('Mage - Use Ice Block', {}) ~= false and env.TrapAurasOffBar['Mage - Use Ice Block'] == nil, 'placed again: no longer kept off')
end

-- The list a menu is drawn in (settings-window's choose): a RULE among the names is a divider, a
-- short gap that takes no mouse, has no name (never picked, never drawn again) and is counted in
-- the height; its line is a plain one again in the next list.
do
  local widget
  local methods = setmetatable({
    Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end,
    IsShown = function(self) return self.shown end, SetShown = function(self, on) self.shown = on end,
    SetScript = function(self, name, fn) self.scripts[name] = fn end,
    SetText = function(self, text) self.text = text end, EnableMouse = function(self, on) self.mouse = on end,
    SetHeight = function(self, h) self.height = h end, SetPoint = function(self, _, _, _, _, y) self.y = y end,
    ScrollBar = false,
    CreateTexture = function() return widget() end, CreateFontString = function() return widget() end,
  }, {__index = function(_, k) return k:match('^Get') and function() return 0 end or k:match('^%u') and function() end or nil end})
  function widget(t)
    t = t or {}
    t.scripts, t.shown = {}, false
    return setmetatable(t, {__index = methods})
  end
  local lines, popup = {}
  local _, env = game('Trap', {GetCursorPosition = function() return 500, 500 end,
    UIParent = {GetWidth = function() return 1600 end, GetHeight = function() return 1000 end, GetEffectiveScale = function() return 1 end}})
  rawset(env, 'CreateFrame', function(kind, name)
    local f = widget({name = name})
    if kind == 'Button' then lines[#lines + 1] = f end
    if name == 'TrapAurasSettingsPicker' then popup = f end
    return f
  end)
  local W = env.TrapAurasLibrary.require('settings-window')
  local picked, drawn = nil, {}
  W.choose('cursor', {'A', W.RULE, 'B'}, function(name) picked = name end, false, function(name) drawn[#drawn + 1] = name; return name end)
  assert(#lines == 3 and lines[2].name == nil and lines[2].mouse == false and lines[2].rule.shown and lines[2].label.text == '', 'a divider')
  assert(lines[1].mouse and not lines[1].rule.shown and lines[3].y == -(22 + 9) and popup.height == 22 + 9 + 22 + 12, 'counted in the height: ' .. tostring(popup.height))
  drawn = {}; popup.scripts.OnUpdate(popup, 1)
  assert(table.concat(drawn, ',') == 'A,B', 'drawn again without the divider: ' .. table.concat(drawn, ','))
  lines[3].scripts.OnClick(lines[3])
  assert(picked == 'B')
  W.choose('cursor', {'C', 'D', 'E'}, function() end, false)
  assert(lines[2].name == 'D' and lines[2].mouse and not lines[2].rule.shown and lines[2].height == 22 and lines[3].y == -44, 'a plain line again')
  W.choose('cursor', {'F'}, function() end, false)
  assert(lines[1].shown and not lines[2].shown and not lines[3].shown, 'left over: hidden')
end

-- A class, race or profession not yet played with: one notice, each name told once.
do
  local S, env = game()
  local U, window = env.TrapAurasLibrary.require('untested'), env.TrapAurasLibrary.require('settings-window')
  local said
  window.confirm = function(text, yes, ok, alone) said = {text = text, yes = yes, ok = ok, alone = alone} end
  assert(table.concat(U.names({class = 'MAGE', race = 'Scourge', professions = {Mining = 1}}), ',') == '', 'a tested mage')
  assert(table.concat(U.names({class = 'WARRIOR', race = 'NightElf', professions = {Tailoring = 1, Alchemy = 5, Mining = 1}}), ',')
    == 'Warrior,Night Elf,Alchemy,Tailoring', 'class, race, then professions by name')
  rawset(env, 'UnitClass', function() return 'Warrior', 'WARRIOR' end)
  S.relearn()
  U.check()
  assert(said and said.text:find('as Warrior yet', 1, true) and said.yes == 'OK' and said.alone, tostring(said and said.text))
  local ok = said.ok
  said = nil; U.check()
  assert(said == nil, 'not shown again for the same names while it waits')
  U.check(true)
  assert(said and said.text:find('as Warrior yet', 1, true), 'not yet OK: told again at the next login (a /reload before OK)')
  ok()
  said = nil; U.check(true)
  assert(said == nil, 'OK: told once, for good')
  -- the README's list is the module's
  local f = assert(io.open('README.md')); local readme = f:read('*a'); f:close()
  local part = readme:match('## Supported classes, races and professions\n(.-)\n## ')
  local function names(line) local t = {} for n in (part:match('%- ' .. line .. ': ([^\n]+)') or ''):gmatch('[^,]+') do t[#t + 1] = n:match('^%s*(.-)%s*$') end table.sort(t) return table.concat(t, ',') end
  local function keys(t, map) local out = {} for k in pairs(t) do out[#out + 1] = map and map[k] or k end table.sort(out) return table.concat(out, ',') end
  local cap = setmetatable({}, {__index = function(_, k) return k:sub(1, 1) .. k:sub(2):lower() end})
  assert(names('Class') == keys(U.tested.classes, cap), 'README classes: ' .. names('Class'))
  assert(names('Race') == keys(U.tested.races, {Scourge = 'Undead'}), 'README races: ' .. names('Race'))
  assert(names('Professions') == keys(U.tested.professions), 'README professions: ' .. names('Professions'))
end

-- The Combat bar's Place lists: what this character can use first, the rest after (dimmed).
do
  local list = tools.list(modules)
  local order = list['combat.places'].order
  local names, count = order({class = 'MAGE', race = 'Scourge', professions = {}})
  local first = {}
  for i = 1, count do first[names[i]] = true end
  assert(first.None and first['Health Potion'] and first.Evocation and first.Cannibalize, 'general, class and race first')
  assert(not first.Evasion and not first['Shield Wall'], 'another class\'s after')
  for i = count + 1, #names do assert(not first[names[i]]) end
  assert(#names == #list['combat.places'].choices(), 'every action, once')
end

-- A character on the Hardcore ruleset starts on Hardcore; anyone else on Standard.
do                                                         -- anyone else: see the layers above
  local S = game('Trap', {C_GameRules = {IsHardcoreActive = function() return true end}})
  assert(S.profile() == 'Hardcore' and S.get('stock.healingPotions.grace') == 0)
  S.use('Roleplay'); assert(S.profile() == 'Roleplay', 'a pick still wins')
end

-- In town: resting in an inn or a city, not in the sleeping bag (its Resting buff); a bag unrolled
-- in an inn is still town.
do
  local _, env = game()
  local P = env.TrapAurasLibrary.require('player-state')
  local resting, bag = false, false
  rawset(env, 'IsResting', function() return resting end)
  rawset(env, 'AuraUtil', {FindAuraByName = function(name) if name == 'Resting' and bag then return name end end})
  local now = 0
  rawset(env, 'GetTime', function() return now end)
  assert(P.inTown() == false)
  -- the bag: rested first, its buff half a second later (as seen in the client)
  resting = true; assert(P.inTown() == true, 'rested: town, for now')
  now = 0.5; bag = true; assert(P.inTown() == false, 'the buff followed: it was the bag, in the wild')
  now = 30; assert(P.inTown() == false, 'and it stays so')
  resting, bag = false, false; assert(not P.inTown())
  -- an inn: town at once, and still when a bag is unrolled there later
  now = 40; resting = true; assert(P.inTown() == true, 'an inn')
  now = 59; assert(P.inTown() == true, 'still the inn, looked at again')
  now = 60; bag = true; assert(P.inTown() == true, 'the bag in an inn: still town')
end

-- The profile in use lent again is nothing to do.
do
  local S = game('Trap', {time = function() return 0 end, print = function() end, C_Timer = {After = function() end}})
  S.use('Hardcore')
  assert(S.lend('Hardcore', 5) == false and S.lent() == nil)
  S.lend('Roleplay', 5)
  assert(S.lend('Roleplay', 5) == false and #S.lent() == 1)
end

-- Two profiles lent to end at the same moment: the one under can never come back, so it goes.
do
  local S = game('Trap', {time = function() return 0 end, print = function() end, C_Timer = {After = function() end}})
  S.lend('Roleplay', 5); S.lend('Farming', 5)
  assert(#S.lent() == 1 and S.lent()[1][1] == 'Farming')
end

-- A buff that does not stack has one stack (the game may say 0), and none without it.
do
  local _, env = game()
  local P = env.TrapAurasLibrary.require('player-state')
  local count
  rawset(env, 'AuraUtil', {FindAuraByName = function(name) if count then return name, 1, count end end})
  assert(P.buffStacks('Well-Rested') == nil)
  count = 0; assert(P.buffStacks('Well-Rested') == 1)
  count = 2; assert(P.buffStacks('Well-Rested') == 2)
  -- C_UnitAuras by name when the client has it, and AuraUtil not at all (seen in the client: it
  -- failed inside on a mount's event)
  local aura
  rawset(env, 'AuraUtil', {FindAuraByName = function() error('AuraUtil.lua:28: attempt to call a nil value') end})
  rawset(env, 'C_UnitAuras', {GetAuraDataBySpellName = function(unit, name, filter)
    if unit == 'player' and filter == 'HELPFUL' and name == 'Well-Rested' then return aura end
  end})
  assert(P.buffStacks('Well-Rested') == nil and P.hasBuff('Well-Rested') == false)
  aura = {applications = 0}
  assert(P.buffStacks('Well-Rested') == 1 and P.hasBuff('Well-Rested') == true)
  aura = {applications = 3}; assert(P.buffStacks('Well-Rested') == 3)
  rawset(env, 'issecretvalue', function(v) return v == 3 end)
  assert(P.buffStacks('Well-Rested') == 1, 'a secret count is not read: one')
end

-- player-state: a buff is running out with buffs.early percent of its duration left (3 by default),
-- not before; never one that does not end, a secret time, or with the setting at 0. Until then one
-- timer waits for the line and sends TRAP_BUFF_EARLY, the latest per buff only.
do
  local now, timers = 0, {}
  local S, env, sent = game(nil, {GetTime = function() return now end,
    C_Timer = {After = function(delay, fn) timers[#timers + 1] = {at = now + delay, fn = fn} end}})
  local P = env.TrapAurasLibrary.require('player-state')
  local auras = {}
  rawset(env, 'C_UnitAuras', {
    GetPlayerAuraBySpellID = function(id) return auras[id] end,
    GetAuraDataBySpellName = function(_, name) return auras[name] end})
  local function early() local n = 0; for _, e in ipairs(sent) do if e == 'TRAP_BUFF_EARLY' then n = n + 1 end end; return n end
  for k in pairs(timers) do timers[k] = nil end                  -- the library's own, from loading
  assert(S.get('buffs.early') == 3, 'three percent by default')
  assert(P.runningOut(1459) == false and #timers == 0, 'no buff: not running out, no timer')
  auras[1459] = {duration = 1800, expirationTime = 1800}            -- 30 minutes, cast at 0
  now = 1700
  assert(P.runningOut(1459) == false and #timers == 1 and timers[1].at > 1746 and timers[1].at < 1747,
    'up with 100 s left: not yet, a timer for 54 s before the end')
  assert(P.runningOut(1459) == false and #timers == 1, 'asked again: the same timer')
  now = 1745; assert(P.runningOut(1459) == false, 'just before the line')
  now = 1746; assert(P.runningOut(1459) == true, 'on the line')
  now = 1800; assert(P.runningOut(1459) == true)
  -- the timer sends the event; a refresh moves the line, and the old timer says nothing
  now = 1700
  local first = timers[1]
  auras[1459] = {duration = 1800, expirationTime = 3500}
  assert(P.runningOut(1459) == false and #timers == 2)
  now = first.at; first.fn()
  assert(early() == 0, 'the timer of a refreshed buff stays quiet')
  now = timers[2].at; timers[2].fn()
  assert(early() == 1 and P.runningOut(1459) == true, 'the latest timer sends TRAP_BUFF_EARLY, and the buff is running out')
  -- by name, the same
  auras['Inner Fire'] = {duration = 600, expirationTime = now + 10}
  assert(P.runningOut('Inner Fire') == true, 'by name: 10 s of 600 is under 3%')
  -- never: a buff that does not end, a secret time, the setting at 0
  auras['Trueshot Aura'] = {duration = 0, expirationTime = 0}
  assert(P.runningOut('Trueshot Aura') == false, 'a buff with no duration never runs out')
  local hidden = {}
  auras['Thorns'] = {duration = hidden, expirationTime = now + 1}
  rawset(env, 'issecretvalue', function(v) return v == hidden end)
  assert(P.runningOut('Thorns') == false, 'a secret duration is never compared')
  auras['Thorns'] = {duration = 600, expirationTime = hidden}
  assert(P.runningOut('Thorns') == false, 'nor a secret end')
  S.set('buffs.early', 0, 'character')
  assert(P.runningOut('Inner Fire') == false, 'at 0 only a missing buff is wanted')
  S.set('buffs.early', 50, 'character')
  auras['Thorns'] = {duration = 600, expirationTime = now + 300}
  assert(P.runningOut('Thorns') == true, 'the share is the setting: half of it left at 50')
  local W = env.TrapAurasLibrary.require('buff-wanted')
  -- what the reminders ask (shared:buff-wanted): any of the aura's buffs, up and not running out
  S.set('buffs.early', 3, 'character')
  auras = {}
  assert(W.wanted('Priest - Power Word: Fortitude') == true, 'missing')
  auras['Prayer of Fortitude'] = {duration = 3600, expirationTime = now + 3000}
  assert(W.wanted('Priest - Power Word: Fortitude') == false, 'the group version will do')
  auras['Prayer of Fortitude'].expirationTime = now + 60
  assert(W.wanted('Priest - Power Word: Fortitude') == true, 'running out')
  auras['Power Word: Fortitude'] = {duration = 1800, expirationTime = now + 1000}
  assert(W.wanted('Priest - Power Word: Fortitude') == false, 'the other one is up for long')
end

-- player-state: an item is ready with no cooldown at all or one not started (start 0, as the game
-- gives for an item that waits on something else); a buff name the game keeps secret matches nothing.
do
  local _, env = game()
  local P = env.TrapAurasLibrary.require('player-state')
  local cd = {0, 0}
  rawset(env, 'C_Container', {GetItemCooldown = function() return cd[1], cd[2] end})
  assert(P.itemReady(1) == true)
  cd = {0, 30}; assert(P.itemReady(1) == true, 'not started: ready')
  cd = {100, 30}; assert(P.itemReady(1) == false, 'running: not ready')
  local hidden = 'Resting'                         -- the name itself, so only the check stops a match
  rawset(env, 'issecretvalue', function(v) return v == hidden end)
  rawset(env, 'UnitAura', function(_, i) if i == 1 then return hidden end end)
  assert(P.hasBuff('Resting') == false, 'a secret name is never compared')
end

-- player-state: answers in another shape, and what the game keeps secret.
do
  local _, env = game()
  local P = env.TrapAurasLibrary.require('player-state')
  local hidden = 'Brilliant Wizard Oil'              -- a real answer, so only the check stops a match
  rawset(env, 'issecretvalue', function(v) return v == hidden or v == 1234 end)
  rawset(env, 'C_Container', {GetItemCooldown = function() return 1234, 30 end})
  local s, d = P.itemCooldown(1)
  assert(s == 0 and d == 0, 'a secret cooldown reads as none')
  rawset(env, 'C_Container', {GetItemCooldown = function() return {startTime = 5, duration = 30} end})
  s, d = P.itemCooldown(1)
  assert(s == 5 and d == 30, 'the answer as a table')
  local class, subclass = 2, 7
  rawset(env, 'GetInventoryItemID', function() return 99 end)
  rawset(env, 'C_Item', {GetItemInfoInstant = function() return 99, 'Weapon', 'Maces', nil, nil, class, subclass end})
  assert(P.weaponKind(16) == 'sword')
  subclass = 4; assert(P.weaponKind(16) == 'Maces', 'another weapon: the game\'s own name for it')
  class = 4; assert(P.weaponKind(16) == nil, 'not a weapon (a shield)')
  rawset(env, 'GetWeaponEnchantInfo', function() return nil end)
  assert(P.weaponEnchant() == false)
  local quiet = function() end
  rawset(env, 'TrapAurasScanTip', {SetOwner = quiet, ClearLines = quiet, SetInventoryItem = quiet, NumLines = function() return 1 end})
  rawset(env, 'TrapAurasScanTipTextLeft1', {GetText = function() return hidden end})
  assert(P.slotHasLine(16, 'Wizard Oil') == false, 'a secret tooltip line is never read')
  -- in town a while, then the sleeping bag's buff with no rest under it: not town
  local now, resting, bag = 0, true, false
  rawset(env, 'GetTime', function() return now end)
  rawset(env, 'IsResting', function() return resting end)
  rawset(env, 'AuraUtil', {FindAuraByName = function(name) if bag then return name end end})
  assert(P.inTown() == true)
  now, resting, bag = 100, false, true
  assert(P.inTown() == false)
end

-- A stock threshold in hours or in items, one of them counting: each has a `pair` that names the other.
do
  local S = game()
  for _, s in ipairs(S.list) do
    if s.pair then
      local other
      for _, o in ipairs(S.list) do if o.key == s.pair then other = o end end
      assert(other and other.pair == s.key, s.key .. ': its pair names it back')
      assert((s.hours == nil) ~= (other.hours == nil), s.key .. ': one is the hours, the other the items')
      assert(not s.hours or S.under(s.key, 'profile', 'Standard') == -1, s.key .. ': items are unset by default')
    end
  end
  local h, q = 'stock.food.supply', 'stock.food.supplyQuantity'
  assert(S.get(q) == -1 and S.get(h) == 4, 'both at their defaults: the hours count')
  S.set(q, 12, 'character')
  S.set(h, 6, 'character')
  assert(S.get(h) == 6 and S.get(q) == -1 and S.stored(q, 'character') == -1, 'setting the hours unsets the items, in the layer')
  S.set(q, 12, 'character')
  assert(S.get(q) == 12 and S.stored(h, 'character') == nil and S.get(h) == 4, 'setting the items drops the hours: the default is back')
  S.clear(q, 'character')
  S.clear(h, 'character')
  S.set(q, 12, 'account')
  S.set(h, 3, 'character')
  assert(S.get(q) == -1, 'hours set above a layer with items: the items from below do not count')
  S.set(q, -1, 'character')
  assert(S.stored(h, 'character') == 3, 'unsetting the items (-1) leaves the hours')
  S.clear(q, 'account')
  S.clear(q, 'character')
  S.clear(h, 'character')
end

-- What each shipped profile changes, as docs/settings.md lists it (each against Standard's plain default).
do
  local S = game()
  local function under(key, profile) return (S.under(key, 'profile', profile)) end
  for _, line in ipairs({'food', 'water', 'bandages', 'healingPotions', 'manaPotions', 'swiftness', 'freeAction', 'invulnerability'}) do
    local key = 'stock.' .. line
    assert(under(key .. '.urgent', 'Standard') == 1 and under(key .. '.supply', 'Standard') == 4, key)
    assert(under(key .. '.urgent', 'Hardcore') == 2 and under(key .. '.supply', 'Hardcore') == 4, 'Hardcore: warn at 2 hours, the same town stock: ' .. key)
  end
  -- The rule: no shipped profile stocks more than 4 hours of play in town, for any reminder.
  for key in pairs(tools.list(modules)) do
    if key:match('%.supply$') then
      for _, profile in ipairs(S.profiles()) do
        assert(under(key, profile) <= 4, profile .. ' stocks more than 4 hours: ' .. key .. ' = ' .. tostring(under(key, profile)))
      end
    end
  end
  for _, key in ipairs({'stock.freeAction.enabled', 'stock.invulnerability.enabled'}) do
    assert(under(key, 'Standard') == true and under(key, 'Farming') == false, 'Farming: no emergency potion reminders: ' .. key)
    assert(under(key, 'Roleplay') == false, 'Roleplay: none either: ' .. key)
  end
  -- Standard is the plain defaults: none of what Dungeoning and Raiding once changed.
  assert(under('stock.healingPotions.rate', 'Standard') == 2 and under('stock.flasks.urgent', 'Standard') == -1
    and under('stock.campItems.enabled', 'Standard') == true and under('show.items', 'Standard') == true)
end

-- The name: an empty player frame is no name; arriving again as the same character tells nobody.
do
  local S, env, sent = game('Cuda')
  assert(S.characters()[1] == 'Cuda' and #S.characters() == 1, 'this character is listed before it has settings')
  env.PlayerName = {GetText = function() return '' end}
  assert(S.me() == 'Cuda', 'an empty player frame: the first name')
  S.arrive()
  local n = #sent
  S.arrive()
  assert(#sent == n, 'the same name again: nothing to tell')
end

-- The levels a layer falls back to, and what is kept: a copy, in the right place.
do
  local S = game()
  S.use('Hardcore')
  S.set('stock.healingPotions.urgent', 3, 'character')
  assert(S.under('stock.healingPotions.urgent', 'account') == 2, 'every character falls back to the default, never to a character')
  assert(S.under('stock.healingPotions.urgent', 'character', 'Bank') == 2, 'another character: the default of the profile in use')
  local list = {'A'}
  S.set('trinkets.preference', list, 'account')
  list[1] = 'B'
  assert(S.get('trinkets.preference')[1] == 'A', 'what is set is a copy')
  assert(S.shipped('Standard') and S.shipped('Farming') and not S.shipped('Raid Night'))
  -- a profile made again keeps what it sets; removing one leaves characters on others alone
  S.create('Raid Night'); S.set('pet.name', 'Kept', 'profile', 'Raid Night'); S.create('Raid Night')
  assert(S.stored('pet.name', 'profile', 'Raid Night') == 'Kept')
  S.use('Raid Night'); S.remove('Other')
  assert(S.profile() == 'Raid Night', 'only the characters using a removed profile lose it')
end

-- A choice reads as its number in the list: what is set, even before the default in the list; an
-- unknown name reads as the default's.
do
  local S, env = game()
  assert(own(env).config('General - Campfire Kits').tier == 2, 'one tier lower by default')
  S.set('stock.campfireKits.tier', 'Best I can use', 'account')
  assert(own(env).config('General - Campfire Kits').tier == 1, 'a choice before the default in the list')
  S.set('stock.campfireKits.tier', 'No Such Tier', 'account')
  assert(own(env).config('General - Campfire Kits').tier == 2, 'an unknown name: the default')
end

-- The character as the defaults see it: a profession with no rank is rank 0, no level is level 1.
do
  local S = game('Trap', {
    UnitLevel = function() return nil end,
    GetProfessions = function() return 1 end,
    GetProfessionInfo = function() return 'Bergbau', 0, nil, 300, 0, 0, 186 end,
  })
  assert(S.who().professions.Mining == 0 and S.who().level == 1)
end

-- The defaults are worked out again when the level or a profession changes, and the pack is told;
-- not when nothing did.
do
  local level, list = 10, {[1] = {'Mining', 50, 186}}
  local S, _, sent = game('Trap', {
    UnitLevel = function() return level end,
    GetProfessions = function() return 1, list[2] and 2 end,
    GetProfessionInfo = function(i) local p = list[i]; return p[1], 0, p[2], 300, 0, 0, p[3] end,
  })
  S.who()
  local function told() local n = #sent; S.relearn(); return #sent > n end
  assert(not told(), 'nothing changed: nothing to tell')
  level = 11; assert(told() and S.who().level == 11, 'a level')
  list[1][2] = 51; assert(told(), 'a rank')
  list[2] = {'Fishing', 1, 356}; assert(told(), 'a profession learned')
  list[2] = nil; assert(told(), 'and one dropped')
end

-- Profiles lent: back to Standard after them when none was picked, a moment early is on time, the
-- next one gets a timer of its own, an early look says nothing, and a reload waits only for what is
-- left. A loan kept in an older shape, or an empty one, is no loan.
do
  local now, timers, printed = 1000, {}, 0
  local S, env = game('Trap', {time = function() return now end, print = function() printed = printed + 1 end,
    C_Timer = {After = function(delay, fn) timers[#timers + 1] = {delay, fn} end}})
  S.lend('Roleplay', 10); S.lend('Farming', 2)                -- until 1600 and 1120
  assert(select(2, S.lent()) == 'Standard', 'none picked: Standard after them')
  local n, p = #timers, printed
  S.expire()
  assert(#timers == n and printed == p and S.profile() == 'Farming', 'too early: nothing, said or timed')
  now = 1119.5; S.expire()
  assert(S.profile() == 'Roleplay' and #timers == n + 1 and math.abs(timers[#timers][1] - 480.5) < 0.001, 'half a second early is on time; Roleplay has its timer')
  now = 1300; S.arrive()
  assert(timers[#timers][1] == 300, 'after a reload: the time left')
  local saved = env.TrapAurasLibraryEnv.saved
  saved.borrowed.Trap = {profile = 'Roleplay', ends = 2000}
  assert(S.lent() == nil, 'an older shape: dropped')
  saved.borrowed.Trap = {base = false, stack = {}}
  assert(S.lent() == nil, 'nothing lent')
end

-- After an update, one chat line with the new version, once; the first load only notes it, and a
-- development build says nothing.
do
  local saved, said = {}, {}
  local function boot(version)
    local env = setmetatable({UnitName = function() return 'Trap' end, print = function(text) said[#said + 1] = text end,
      WeakAuras = {ScanEvents = function() end},
      CreateFrame = function() return setmetatable({}, {__index = function() return function() end end}) end}, {__index = _G})
    sandbox(env)
    local cache = {}
    local function req(name)
      if not cache[name] then
        cache[name] = setfenv(require('tools.data').evaluate(modules[name].source, name).init, env)(req, {debug = false, version = version})
      end
      return cache[name]
    end
    local S = req('settings')
    S.attach(saved); S.arrive()
  end
  local function news() local n = 0; for _, text in ipairs(said) do if text:find('updated to', 1, true) then n = n + 1 end end; return n end
  boot('v1.2.0'); assert(news() == 0 and saved.version == 'v1.2.0', 'the first load only notes the version')
  boot('v1.2.0'); assert(news() == 0, 'the same version: nothing')
  boot('v1.3.0'); assert(news() == 1 and said[#said]:find('updated to v1.3.0 (from v1.2.0)', 1, true), tostring(said[#said]))
  boot('develop'); assert(news() == 1 and saved.version == 'v1.3.0', 'a development build says nothing and notes nothing')
end

-- Bandages: one stack of 20 at most, Hardcore included; Hardcore warns earlier.
do
  local S = game()
  local function lines() return S.get('stock.bandages.rate') * S.get('stock.bandages.urgent'), S.get('stock.bandages.rate') * S.get('stock.bandages.supply') end
  local warn, town = lines()
  assert(warn == 5 and town == 20, 'Standard: warn at 5, stock 20: ' .. warn .. ' ' .. town)
  S.use('Hardcore')
  warn, town = lines()
  assert(warn == 10 and town == 20, 'Hardcore: warn at 10, still one stack: ' .. warn .. ' ' .. town)
end

-- Reset: one layer's values go, back to the defaults; a character keeps the profile it uses, and the
-- other layers stay.
do
  local S = game()
  S.set('pet.name', 'Account Pet', 'account')
  S.set('stock.food.rate', 9, 'account')
  S.use('Farming')
  S.set('pet.name', 'Mine', 'character')
  S.set('stock.food.rate', 7, 'character')
  S.set('stock.water.rate', 3, 'profile')
  S.reset('character')
  assert(S.stored('pet.name', 'character') == nil and S.stored('stock.food.rate', 'character') == nil, 'the character\'s values go')
  assert(S.profile() == 'Farming', 'it keeps the profile it uses')
  assert(S.get('pet.name') == 'Account Pet' and S.stored('stock.water.rate', 'profile') == 3, 'every character\'s and the profile\'s stay')
  S.reset('account')
  assert(S.stored('pet.name', 'account') == nil and select(2, S.get('pet.name')) == 'default', 'every character\'s go too')
  S.reset('character', 'Nobody')                                  -- no such character: nothing, no error
end

-- Buff food: Stamina on Hardcore (the ruleset or the profile) for every class; otherwise the class's
-- own stat, spell damage for a caster.
do
  local stat = tools.list(modules)['food.stat'].default
  local function pick(class, extra)
    local who = {class = class, race = 'Human', professions = {}, profile = 'Standard'}
    for k, v in pairs(extra or {}) do who[k] = v end
    return (setfenv(stat, {})(who))
  end
  assert(pick('MAGE') == 'Spell Damage' and pick('WARLOCK') == 'Spell Damage', 'a caster: spell damage')
  assert(pick('WARRIOR') == 'Strength' and pick('ROGUE') == 'Agility' and pick('HUNTER') == 'Agility', 'the class\'s own stat')
  for _, class in ipairs({'MAGE', 'WARRIOR', 'ROGUE', 'PRIEST'}) do
    assert(pick(class, {hardcore = true}) == 'Stamina', 'the Hardcore ruleset: stamina, ' .. class)
    assert(pick(class, {profile = 'Hardcore'}) == 'Stamina', 'the Hardcore profile: stamina, ' .. class)
  end
end

-- The Evocation scrolls reminder says when it stops mattering, at the level the water data says.
do
  local _, env = game()
  local notes, level = env.TrapAurasLibrary.require('settings').list.notes, nil
  for _, water in ipairs(env.TrapAurasLibrary.require('mage-spells').water) do
    if water.name == 'Conjured Mineral Water' then level = water.level end
  end
  local note = notes['Evocation Scrolls'] or ''
  assert(level and note:find('Only until Conjured Mineral Water (level ' .. level .. ')', 1, true), note)
  assert(not notes.Food, 'other reminders have no such note')
end

-- The first elixir line and the oil reminder follow the class.
do
  local list = tools.list(modules)
  local function default(key, class) return (setfenv(list[key].default, {})({class = class, race = 'Human', level = 40, faction = 'Alliance', professions = {}})) end
  assert(default('stock.elixirs1.line', 'MAGE'):find('spell power') and default('stock.elixirs1.line', 'WARRIOR'):find('strength')
    and default('stock.elixirs1.line', 'ROGUE'):find('agility') and default('stock.elixirs1.line', 'HUNTER'):find('agility'))
  assert(default('stock.elixirs2.line', 'WARRIOR'):find('health regeneration') and default('stock.elixirs2.line', 'MAGE'):find('Mageblood') and default('stock.elixirs3.line', 'WARRIOR'):find('Fortitude'), 'mana regeneration only with mana; the rest suit anyone')
  assert(default('stock.elixirs5.line', 'WARRIOR'):find('Scroll of Strength') and default('stock.elixirs5.line', 'MAGE'):find('Scroll of Spirit'))
  assert(default('stock.oils.enabled', 'MAGE') == true and default('stock.oils.enabled', 'WARRIOR') == false and default('stock.oils.enabled', 'ROGUE') == false)
  -- what is bought only from level 10; food, water and bandages from the start
  local function at(key, class, level) return (setfenv(list[key].default, {})({class = class, race = 'Orc', level = level, faction = 'Horde', professions = {}})) end
  for _, key in ipairs({'stock.healingPotions.enabled', 'stock.manaPotions.enabled', 'stock.buffFood.enabled', 'stock.elixirs1.enabled',
      'stock.flasks.enabled', 'stock.swiftness.enabled', 'stock.oils.enabled', 'stock.evocationScrolls.enabled'}) do
    assert(at(key, 'MAGE', 9) == false and at(key, 'MAGE', 10) == true, key .. ': from level 10')
  end
  assert(at('stock.food.enabled', 'MAGE', 1) == true and at('stock.water.enabled', 'MAGE', 1) == true and at('stock.bandages.enabled', 'MAGE', 1) == true,
    'food, water and bandages from the start')
  assert(at('stock.manaPotions.enabled', 'WARRIOR', 20) == false and at('stock.oils.enabled', 'ROGUE', 20) == false, 'and still by class')
  assert(at('stock.stones.enabled', 'WARRIOR', 20) == true and at('stock.stones.enabled', 'PALADIN', 20) == true and at('stock.stones.enabled', 'WARRIOR', 9) == false
    and at('stock.stones.enabled', 'ROGUE', 20) == false and at('stock.stones.enabled', 'MAGE', 20) == false, 'stones for a warrior or paladin, from level 10')
  for _, key in ipairs({'stock.water.enabled', 'stock.manaPotions.enabled'}) do
    assert(default(key, 'MAGE') == true and default(key, 'HUNTER') == true and default(key, 'DRUID') == true
      and default(key, 'WARRIOR') == false and default(key, 'ROGUE') == false, key .. ': only a class with mana')
  end
end

-- The Combat bar and the Trinket Bar beside it: by default the layout of before (an undead mage, two
-- trinkets); another size, another action in a place, or fewer trinkets move everything, out of
-- combat only; an action with no place hides.
do
  local S, env = game()
  rawset(env, 'UnitRace', function() return 'Undead', 'Scourge' end)
  S.relearn()
  local B = env.TrapAurasLibrary.require('combat-bar')
  -- every spell known unless listed here (by id); Will of the Forsaken not, for the 4 by 2 of before
  local unknown = {[7744] = true}
  rawset(env, 'IsSpellKnown', function(id) return not unknown[id] end)
  local offers = {{}, {}}                                     -- two trinkets on offer
  env.TrapAurasLibrary.require('trinket-swap').current = function() return {offers = offers} end
  local fight, worn = false, {[13] = 1, [14] = 2}
  rawset(env, 'InCombatLockdown', function() return fight end)
  rawset(env, 'GetInventoryItemID', function(_, slot) return worn[slot] end)
  local base = {['General - Combat Backdrop'] = {33, -180}, ['General - Trinket Backdrop'] = {-111, -180}, ['General - Use Trinket 1'] = {-111, -159},
    ['General - Use Trinket 2'] = {-111, -201}, ['General - Swap Trinket 1'] = {-167, -180}}
  local function at(id)
    local r = {}
    function r:SetXOffsetRelative(x) self.x = x end
    function r:SetYOffsetRelative(y) self.y = y end
    local shown = B.shown(id, r)
    local b = base[id] or base[(id:gsub(' Placeholder$', ''))] or {-45, -159}
    return shown, r.x and r.x + b[1], r.y and r.y + b[2]
  end
  -- 12 between the bars: each 3 further from the middle than at the old 6
  local expect = {['General - Use Mana Potion'] = {-42, -159}, ['Mage - Apply Evocate'] = {10, -159}, ['Undead - Use Cannibalize'] = {62, -159},
    ['Mage - Use Mana Gem'] = {114, -159}, ['General - Use Health Potion'] = {-42, -201}, ['General - Use Bandage'] = {10, -201}, ['Mage - Use Ice Block'] = {62, -201},
    ['General - Combat Backdrop'] = {36, -180}, ['General - Trinket Backdrop'] = {-114, -180}, ['General - Use Trinket 1'] = {-114, -159},
    ['General - Use Trinket 2'] = {-114, -201}, ['General - Swap Trinket 1'] = {-176, -163}}
  for id, xy in pairs(expect) do
    local shown, x, y = at(id)
    assert(shown and x == xy[1] and y == xy[2], id .. ': ' .. tostring(x) .. ',' .. tostring(y))
    -- each icon's grey placeholder at its place too
    if id:find(' %- Use ') or id:find(' %- Apply ') then
      shown, x, y = at(id .. ' Placeholder')
      assert(shown and x == xy[1] and y == xy[2], id .. ' Placeholder: ' .. tostring(x) .. ',' .. tostring(y))
    end
  end
  assert(env.TrapAurasOffBar['General - Use Mana Potion'] == nil, 'a placed action is not kept off')
  -- the offers' column is centred beside: two straddle the middle, one sits on it
  offers = {{}}
  assert(select(3, at('General - Swap Trinket 1')) == -180, 'one offer, level with the middle')
  offers = {{}, {}}
  -- one trinket (in the second slot): one place, centred on the Combat bar's height, the bars centred again
  worn = {[14] = 2}
  assert(at('General - Use Trinket 1') == false and at('General - Use Trinket 1 Placeholder') == false, 'nothing in slot 13: no place')
  assert(select(3, at('General - Use Trinket 2 Placeholder')) == -180, 'its placeholder goes with it')
  local shown, x, y = at('General - Use Trinket 2')
  assert(shown and x == -114 and y == -180, 'the lone trinket level with the middle of Combat: ' .. x .. ',' .. y)
  assert(B.trinketRows() == 1 and select(3, at('General - Trinket Backdrop')) == -180, 'a one-place bar, centred beside Combat')
  -- no trinkets: no Trinket Bar, Combat alone in the middle, the offers left of it
  worn = {}
  assert(at('General - Trinket Backdrop') == false and select(2, at('General - Combat Backdrop')) == 0)
  assert(select(2, at('General - Use Mana Potion')) == -78 and select(2, at('General - Swap Trinket 1')) == -108 - 12 - 20)
  -- a bar turned off takes no room: the other is centred alone
  worn = {[13] = 1, [14] = 2}
  S.set('show.trinkets', false, 'account')
  assert(select(2, at('General - Combat Backdrop')) == 0 and select(2, at('General - Use Mana Potion')) == -78, 'Trinket Bar off: Combat in the middle')
  S.clear('show.trinkets', 'account')
  S.set('show.combat', false, 'account')
  assert(select(2, at('General - Trinket Backdrop')) == 0 and select(2, at('General - Use Trinket 1')) == 0, 'Combat off: the Trinket Bar in the middle')
  S.clear('show.combat', 'account')
  -- Position: across and up move both bars, their icons and the offers together
  worn = {[13] = 1, [14] = 2}
  local _, cx0, cy0 = at('General - Combat Backdrop')
  local _, tx0, ty0 = at('General - Trinket Backdrop')
  local _, px0, py0 = at('General - Use Mana Potion')
  local _, sx0 = at('General - Swap Trinket 1')
  S.set('combat.x', 100, 'account'); S.set('combat.y', 50, 'account')
  local _, mx, my = at('General - Combat Backdrop')
  local _, tx, ty = at('General - Trinket Backdrop')
  local _, px, py = at('General - Use Mana Potion')
  local _, sx = at('General - Swap Trinket 1')
  assert(mx == cx0 + 100 and my == cy0 + 50 and tx == tx0 + 100 and ty == ty0 + 50, 'both bars moved: ' .. mx .. ',' .. my)
  assert(px == px0 + 100 and py == py0 + 50 and sx == sx0 + 100, 'their icons and the offers with them')
  S.clear('combat.x', 'account'); S.clear('combat.y', 'account')
  worn = {}
  -- three rows: Combat grows downward and the Trinket Bar sits centred beside it
  worn = {[13] = 1, [14] = 2}
  S.set('combat.columns', 3, 'account'); S.set('combat.rows', 3, 'account')
  local _, cx, cy = at('General - Combat Backdrop')
  assert(cy == -134 - 67 and select(3, at('General - Trinket Backdrop')) == cy, 'grown down, the trinkets centred beside: ' .. cy)
  shown, x, y = at('General - Use Health Potion')               -- place 4: second row, left, under Mana Potion
  assert(shown and x == cx - 52 and y == -201, x .. ',' .. y)
  shown, x, y = at('Mage - Use Mana Gem')                       -- the top row's fourth, past three across: at the end
  assert(shown and x == cx and y == -243, x .. ',' .. y)
  -- an action with no place hides; nothing moves in a fight
  S.set('combat.columns', 1, 'account'); S.set('combat.rows', 1, 'account')
  assert(at('Mage - Use Ice Block') == false and at('Mage - Use Ice Block Placeholder') == false, 'no room on a 1 by 1 bar: hidden, both')
  assert(env.TrapAurasOffBar['Mage - Use Ice Block'] == true, 'kept off: no button at its old place in a fight')
  S.set('combat.columns', 3, 'account'); S.set('combat.rows', 3, 'account')
  assert(at('Mage - Use Ice Block') ~= false and env.TrapAurasOffBar['Mage - Use Ice Block'] == nil, 'placed again: no longer kept off')
  fight = true
  assert(select(2, at('General - Use Health Potion')) == nil, 'in a fight: not moved')
  assert(B.shown('General - Pots', {}) == true, 'anything else is untouched')
  -- a cooldown shows once: a CDs icon hides while its action or trinket has a place on a bar
  rawset(env, 'ForeverAuras', {GetData = function(id)
    return {parent = id:find('^General %- Use Trinket') and 'Trinket Bar' or (id:find(' %- Use ') or id:find(' %- Apply ')) and 'Combat' or 'CDs'}
  end})
  rawset(env, '_G', env)
  assert(B.shown('Mage - Evocation') == false and B.shown('General - Potion') == false and B.shown('Mage - Mana Gem') == false,
    'Evocation, the potions and the gem are on the Combat bar')
  assert(B.shown('General - Trinket 1') == false and B.shown('General - Trinket 2') == false, 'both trinkets are on the Trinket Bar')
  assert(B.shown('Mage - Blink') == true, 'no Combat action for Blink: its CDs icon stays')
  -- every Combat action with a cooldown has its CDs icon, named as combat-bar derives it (the owner
  -- and the action's name without a bracket); these have no cooldown of their own, and the
  -- Evocation Scroll's is not known (its Combat placeholder still draws whatever it has); the
  -- Healthstone has no CDs icon yet
  do
    local cds, none = {}, {['Mage - Use Mana Shield'] = true, ['Priest - Use Power Word: Shield'] = true, ['Warlock - Use Life Tap'] = true,
      ['Mage - Use Evocation Scroll'] = true, ['General - Use Healthstone'] = true}
    for _, e in ipairs(require('tests.shipped').entries) do
      if e.data and e.path:find('^auras/trap/cds/') then cds[e.data.id] = true end
    end
    for _, action in ipairs(S.list.combat) do
      local cd = action[1]:find('Potion$') and 'General - Potion' or action[2]:match('^(.-) %- ') .. ' - ' .. action[1]:gsub(' %(.*%)$', '')
      assert(none[action[2]] or cds[cd], action[2] .. ': no CDs icon named ' .. cd)
    end
  end
  -- A placeholder goes with its icon: not while the icon is turned off or sent away. The icon's
  -- region is told where its placeholder is, for the button (secure-button follows trapPlace).
  do
    local icon, place = {}, {}
    assert(B.shown('Mage - Use Ice Block', icon) and B.shown('Mage - Use Ice Block Placeholder', place))
    assert(icon.trapPlace() == place and place.trapPlace == nil, 'the icon\'s button sits over its placeholder')
    local other = {}
    B.shown('Mage - Use Ice Block Placeholder', other)
    assert(icon.trapPlace() == other, 'a placeholder added again: the new region')
    env.TrapAurasAway = {['Mage - Use Ice Block'] = true}
    assert(B.shown('Mage - Use Ice Block Placeholder') == false and B.shown('Mage - Use Mana Gem Placeholder'), 'sent away with its icon')
    env.TrapAurasAway = nil
    S.set('combat.off', {'Mage - Use Ice Block'}, 'account')
    assert(B.shown('Mage - Use Ice Block Placeholder') == false, 'turned off with its icon')
    S.clear('combat.off', 'account')
    assert(B.shown('Mage - Use Ice Block Placeholder') == true)
    S.set('show.combat', false, 'account')
    assert(B.shown('Mage - Use Ice Block Placeholder') == false, 'the bar off: gone too')
    S.clear('show.combat', 'account')
    -- and the "Never show" list offers the icon, never its placeholder (both seen by the window)
    assert(own(env).shown('Mage - Use Ice Block') and own(env).shown('Mage - Use Ice Block Placeholder'))
    assert(own(env).bar('Mage - Use Ice Block') == 'Combat' and own(env).bar('Mage - Use Ice Block Placeholder') == nil, 'no bar: no menu (tier-menu)')
    local offered = table.concat(S.list.offerIcons('Combat'), '|')
    assert(offered:find('Mage - Use Ice Block', 1, true) and not offered:find('Placeholder', 1, true), offered)
  end
  B.put(9, "Nature's Swiftness (Druid)", 'account')
  assert(B.shown("Druid - Nature's Swiftness") == false, "Nature's Swiftness (Druid) on the bar: the CDs aura has no class in its name")
  S.clear('combat.places', 'account')
  worn = {[14] = 2}
  assert(B.shown('General - Trinket 1') == true and B.shown('General - Trinket 2') == false, 'nothing worn in slot 13: its CDs icon is back')
  worn = {[13] = 1, [14] = 2}
  S.set('show.combat', false, 'account')
  assert(B.shown('Mage - Evocation') == true and B.shown('General - Potion') == true, 'the Combat bar off: the CDs icons are back')
  S.clear('show.combat', 'account')
  S.set('show.trinkets', false, 'account')
  assert(B.shown('General - Trinket 1') == true, 'the Trinket Bar off: likewise')
  S.clear('show.trinkets', 'account')
  -- the defaults follow the class: a warrior has no mana places, its top row the rage and the
  -- offensive cooldowns (a human's Perception takes the race's)
  local list = tools.list(modules)
  local function default(i, class) return (setfenv(list['combat.places'].default, {})({class = class, race = 'Human', professions = {}}))[i] end
  assert(default(1, 'WARRIOR') == 'Bloodrage' and default(4, 'WARRIOR') == 'Perception' and default(5, 'WARRIOR') == 'Health Potion'
    and default(6, 'WARRIOR') == 'Shield Wall' and default(1, 'ROGUE') == 'Adrenaline Rush' and default(2, 'MAGE') == 'Evocation' and default(3, 'MAGE') == 'Perception' and default(4, 'MAGE') == 'Mana Gem'
    and default(6, 'PRIEST') == 'Power Word: Shield' and default(3, 'DRUID') == "Nature's Swiftness (Druid)" and default(9, 'MAGE') == 'Free Action Potion' and default(10, 'MAGE') == 'Limited Invulnerability Potion' and default(11, 'MAGE') == 'Swiftness Potion' and default(12, 'MAGE') == 'None'
    and default(9, 'ROGUE') == 'Thistle Tea' and default(10, 'ROGUE') == 'Free Action Potion' and default(9, 'WARRIOR') == 'Rage Potion' and default(10, 'WARRIOR') == 'Free Action Potion', 'by class')
  -- a mage's Evocation place: the Evocation Scroll before level 20, when Evocation cannot be known
  local function mage(i, level) return (setfenv(list['combat.places'].default, {})({class = 'MAGE', race = 'Human', level = level, professions = {}}))[i] end
  assert(mage(2, 1) == 'Evocation Scroll' and mage(2, 19) == 'Evocation Scroll' and mage(2, 20) == 'Evocation'
    and mage(1, 19) == 'Mana Potion' and mage(4, 19) == 'Mana Gem', 'the scroll until level 20, the rest as ever')
  -- unset, the size fits the places in use
  local want = {[1] = '1x1', [2] = '1x2', [3] = '2x2', [4] = '2x2', [5] = '3x2', [6] = '3x2', [7] = '4x2', [8] = '4x2',
    [9] = '5x2', [10] = '5x2', [11] = '4x3', [12] = '4x3', [13] = '5x3', [14] = '5x3', [15] = '5x3'}
  for n, size in pairs(want) do
    local c, r = S.list.combatSize(n)
    assert(c .. 'x' .. r == size, n .. ': ' .. c .. 'x' .. r)
  end
  S.clear('combat.columns', 'account'); S.clear('combat.rows', 'account')
  local set = {}
  for i = 1, 15 do set[i] = 'None' end
  set[1], set[2], set[3] = 'Health Potion', 'Mana Potion', 'Bandage'
  S.set('combat.places', set, 'account')
  assert(select(1, B.layout()) == 2 and select(2, B.layout()) == 2, 'three places in use: 2 by 2')
  B.put(5, 'Evocation', 'account')
  assert(select(1, B.layout()) == 3, 'the last one with an action counts: five, 3 by 2')
  S.set('combat.columns', 1, 'account')
  assert(select(1, B.layout()) == 1, 'a size set wins')
  -- all places at their defaults and a spell not trained (its aura not loaded): the rest pack up
  S.clear('combat.places', 'account')
  S.clear('combat.columns', 'account'); S.clear('combat.rows', 'account')
  unknown[20577] = true
  local _, _, places = B.layout()
  assert(places['General - Use Mana Potion'] == 1 and places['Mage - Use Mana Gem'] == 3 and places['Undead - Use Cannibalize'] == nil,
    'Cannibalize not known: Mana Gem moves up to place 3')
  unknown[20577] = nil
  -- a level 19 mage has the Evocation Scroll in Evocation's place, a level 20 one Evocation
  local level0 = env.UnitLevel
  rawset(env, 'UnitLevel', function() return 19 end); S.relearn()
  _, _, places = B.layout()
  assert(places['Mage - Use Evocation Scroll'] == 2 and places['Mage - Apply Evocate'] == nil, 'level 19: the scroll at place 2')
  rawset(env, 'UnitLevel', function() return 20 end); S.relearn()
  _, _, places = B.layout()
  assert(places['Mage - Apply Evocate'] == 2 and places['Mage - Use Evocation Scroll'] == nil, 'level 20: Evocation at place 2')
  unknown[12051] = true
  _, _, places = B.layout()
  assert(places['Mage - Use Evocation Scroll'] == 2 and places['Mage - Apply Evocate'] == nil, 'level 20, Evocation not trained: still the scroll')
  unknown[12051] = nil
  rawset(env, 'UnitLevel', level0); S.relearn()
  -- the last place: Ice Barrier, else Mana Shield, else nothing
  _, _, places = B.layout()
  assert(places['Mage - Use Ice Barrier'] == 8 and places['Mage - Use Mana Shield'] == nil, 'Ice Barrier known: it, not Mana Shield')
  unknown[11426] = true
  _, _, places = B.layout()
  assert(places['Mage - Use Mana Shield'] == 8, 'no Ice Barrier: Mana Shield in its place')
  unknown[1463] = true
  local columns = B.layout()
  assert(columns == 4 and select(3, B.layout())['Mage - Use Mana Shield'] == nil, 'neither: nothing, and the bar fits seven')
  unknown[11426], unknown[1463] = nil, nil
  B.put(1, 'Mana Potion', 'account')
  unknown[20577] = true
  _, _, places = B.layout()
  assert(places['General - Use Mana Potion'] == 1 and places['Undead - Use Cannibalize'] == 3 and places['Mage - Use Mana Gem'] == 4,
    'a set kept: nothing packs or moves by what is known')
  unknown[20577] = nil
  -- the default rows stay rows: Mana Potion at place 1 and Health Potion under it, however wide
  S.clear('combat.places', 'account')
  S.clear('combat.columns', 'account'); S.clear('combat.rows', 'account')
  for _, id in ipairs({20577, 759, 11958, 11426, 1463}) do unknown[id] = true end   -- Cannibalize, Mana Gem, Ice Block, the shields
  local c4, r4, at4 = B.layout()
  assert(c4 == 2 and r4 == 2 and at4['General - Use Mana Potion'] == 1 and at4['General - Use Health Potion'] == 3, 'four: 2 by 2, Health Potion at 3')
  unknown[759], unknown[11958] = nil, nil                                                  -- Mana Gem and Ice Block known: six
  local columns6, _, at6 = B.layout()
  assert(columns6 == 3 and at6['General - Use Health Potion'] == 4 and at6['Mage - Use Mana Gem'] == 3, 'six: 3 by 2, Health Potion at 4')
  for _, id in ipairs({20577, 11426, 1463}) do unknown[id] = nil end
  -- a top row shorter than the bottom: the bar is as wide as the bottom row, Health Potion still
  -- under Mana Potion, and everything known has a place on the bar
  for _, id in ipairs({20577, 759}) do unknown[id] = true end                             -- Cannibalize, Mana Gem
  local c5, r5, at5 = B.layout()
  assert(c5 == 4 and r5 == 2 and at5['General - Use Mana Potion'] == 1 and at5['General - Use Health Potion'] == 5
    and at5['Mage - Use Ice Barrier'] == 8, 'six: 4 by 2, Health Potion under Mana Potion, all on the bar')
  for _, place in pairs(at5) do assert(place <= c5 * r5, 'nothing past the end of the bar') end
  -- a size set by hand too narrow for the bottom row: it follows straight on, none past the end
  S.set('combat.columns', 3, 'account'); S.set('combat.rows', 2, 'account')
  c5, r5, at5 = B.layout()
  assert(c5 == 3 and at5['General - Use Health Potion'] == 3, 'set to 3 by 2: Health Potion right after Evocation')
  for _, place in pairs(at5) do assert(place <= c5 * r5, 'nothing past the end of the bar') end
  S.clear('combat.columns', 'account'); S.clear('combat.rows', 'account')
  for _, id in ipairs({20577, 759}) do unknown[id] = nil end
  -- Free Action and Limited Invulnerability Potion: after the emergencies, only while one is
  -- carried (the bags asked out of combat only, so no place comes or goes in a fight); too many
  -- for the second row, they wrap onto a third, Health Potion still under Mana Potion
  do
    local bags, before = {}, fight
    fight = false
    rawset(env, 'C_Item', {GetItemCount = function(id) return bags[id] or 0 end})
    local c, r, p = B.layout()
    assert(c == 4 and r == 2 and p['General - Use Free Action Potion'] == nil and p['General - Use Limited Invulnerability Potion'] == nil,
      'none carried: no place, the bar as before')
    bags[287976] = 1
    c, r, p = B.layout()
    assert(c == 5 and r == 2 and p['General - Use Health Potion'] == 6 and p['General - Use Free Action Potion'] == 10,
      'one carried: at the end of the second row, 5 by 2')
    bags[3387] = 2
    c, r, p = B.layout()
    assert(c == 4 and r == 3 and p['General - Use Health Potion'] == 5 and p['Mage - Use Ice Barrier'] == 8
      and p['General - Use Free Action Potion'] == 9 and p['General - Use Limited Invulnerability Potion'] == 10,
      'both: a third row, 4 by 3: ' .. c .. 'x' .. r)
    bags[2459] = 1
    c, r, p = B.layout()
    assert(c == 4 and r == 3 and p['General - Use Swiftness Potion'] == 11, 'Swiftness too: after them, still 4 by 3')
    -- an undead mage with Will of the Forsaken: a top row of five, and eleven or twelve in all
    -- fit 4 by 3 (seen in the client: 5 by 3 at level 47), Mana Gem after the potions
    unknown[7744] = nil
    for n, last in pairs({[11] = 'General - Use Limited Invulnerability Potion', [12] = 'General - Use Swiftness Potion'}) do
      bags[2459] = n == 12 and 1 or nil
      c, r, p = B.layout()
      assert(c == 4 and r == 3 and p['General - Use Health Potion'] == 5 and p[last] == n - 1 and p['Mage - Use Mana Gem'] == n,
        n .. ' with Will of the Forsaken: 4 by 3, Health Potion under Mana Potion: ' .. c .. 'x' .. r)
    end
    unknown[7744] = true
    bags[2459], bags[6372] = nil, 3
    p = select(3, B.layout())
    assert(p['General - Use Swiftness Potion'] == 11, 'only Swim Speed Potions: the Swiftness place, for the water')
    fight = true
    bags = {}
    c, r, p = B.layout()
    assert(c == 4 and r == 3 and p['General - Use Free Action Potion'] == 9, 'the last one drunk in a fight: the place stays until it ends')
    fight = false
    c, r, p = B.layout()
    assert(c == 4 and r == 2 and p['General - Use Free Action Potion'] == nil, 'after the fight: gone')
    fight = before
  end
  -- Will of the Forsaken learned: right after Cannibalize, the top row five wide
  unknown[7744] = nil
  local c9, r9, at9 = B.layout()
  assert(c9 == 5 and r9 == 2 and at9['Undead - Use Cannibalize'] == 3 and at9['Undead - Use Will of the Forsaken'] == 4
    and at9['Mage - Use Mana Gem'] == 5 and at9['General - Use Health Potion'] == 6, 'nine: 5 by 2, Will of the Forsaken at 4')
  unknown[7744] = true
  -- every place None: no Combat bar at all, the Trinket Bar alone in the middle
  S.clear('combat.columns', 'account')
  worn, fight = {[13] = 1, [14] = 2}, false
  local none = {}
  for i = 1, 15 do none[i] = 'None' end
  S.set('combat.places', none, 'account')
  assert(at('General - Combat Backdrop') == false, 'nothing on the bar: no backdrop')
  assert(select(2, at('General - Trinket Backdrop')) == 0, 'the Trinket Bar centred alone')
  -- a race's own actions in the race's place, the more useful first
  local function at3(class, race, i) return (setfenv(list['combat.places'].default, {})({class = class, race = race, professions = {}}))[i] end
  local RACES = {Scourge = {'Cannibalize', 'Will of the Forsaken'}, Troll = {'Berserking', 'Rapid Regeneration'},
    Orc = {'Blood Fury'}, Tauren = {'War Stomp'}, Dwarf = {'Stoneform'}, Gnome = {'Escape Artist'},
    NightElf = {'Shadowmeld'}, Human = {'Perception'}}
  for race, actions in pairs(RACES) do
    for i, action in ipairs(actions) do
      assert(at3('PRIEST', race, 2 + i) == action and at3('MAGE', race, 2 + i) == action, race .. ': ' .. action .. ' at ' .. (2 + i))
    end
    assert(at3('PRIEST', race, 3 + #actions) == 'Fade', race .. ': then the class\'s own')
  end
  assert(at3('SHAMAN', 'Orc', 8) == 'Blood Fury' and at3('ROGUE', 'Orc', 4) == 'Blood Fury', 'a shaman\'s race place is last, a rogue\'s ends the top row')
  -- every race's action is that race's: loaded for it alone
  local combat = {}
  for _, action in ipairs(S.list.combat) do combat[action[1]] = action[2] end
  for race, actions in pairs(RACES) do
    for _, action in ipairs(actions) do
      local id = assert(combat[action], action)
      assert(S.list.raceToken(id:match('^(.-) %- ')) == race, id .. ': named for ' .. race)
    end
  end
  -- packed: no empty place before a filled one, whatever the class and race
  for _, class in ipairs({'MAGE', 'PRIEST', 'ROGUE', 'WARRIOR', 'WARLOCK', 'HUNTER', 'DRUID', 'PALADIN', 'SHAMAN'}) do
    for race in pairs(RACES) do
      local seenEmpty = false
      for i = 1, 15 do
        local action = (setfenv(list['combat.places'].default, {})({class = class, race = race, professions = {}}))[i]
        assert(not (seenEmpty and action ~= 'None'), class .. ' ' .. race .. ': a gap before place ' .. i)
        -- and each default is the character's own: General, its class's or its race's
        local owner = action ~= 'None' and assert(combat[action], action):match('^(.-) %- ')
        assert(not owner or owner == 'General' or owner:upper() == class or S.list.raceToken(owner) == race,
          class .. ' ' .. race .. ': ' .. action .. ' at ' .. i .. ' is not theirs')
        seenEmpty = seenEmpty or action == 'None'
      end
    end
  end
end

-- The places are one set: unset, it follows the defaults (the level included); the first change
-- keeps the whole set the bar shows, and from then on nothing moves by itself (seen in the client:
-- with places set one by one, picking one moved the defaults about). An action picked leaves the
-- place it had; Reset (clearing it) goes back to the defaults.
do
  local level = 60
  local S, env = game('Trap', {UnitLevel = function() return level end})
  rawset(env, 'UnitRace', function() return 'Undead', 'Scourge' end)
  S.relearn()
  local B = env.TrapAurasLibrary.require('combat-bar')
  local unknown = {[7744] = true}                             -- Will of the Forsaken not learned: 4 by 2
  rawset(env, 'IsSpellKnown', function(id) return not unknown[id] end)
  local function where()
    local columns, rows, places = B.layout()
    local at = {}
    for id, i in pairs(places) do at[i] = id end
    return columns .. 'x' .. rows, at
  end
  -- unset: the defaults, which follow the level
  level = 19; unknown[12051] = true; S.relearn()
  local size, before = where()
  assert(size == '4x2' and before[2] == 'Mage - Use Evocation Scroll' and before[4] == 'Mage - Use Mana Gem', size)
  level = 20; unknown[12051] = nil; S.relearn()
  size, before = where()
  assert(size == '4x2' and before[2] == 'Mage - Apply Evocate' and before[7] == 'Mage - Use Ice Block', 'level 20: Evocation')
  -- the first change keeps the whole set as the bar showed it, at the level the window edits
  level = 19; unknown[12051] = true; S.relearn()
  size, before = where()
  assert(size == '4x2', size)
  B.put(4, 'None', 'character')
  local set = S.stored('combat.places', 'character')
  assert(type(set) == 'table' and #set == 15 and S.stored('combat.places', 'account') == nil, 'one value, all 15 places')
  assert(set[1] == 'Mana Potion' and set[2] == 'Evocation Scroll' and set[3] == 'Cannibalize' and set[4] == 'None'
    and set[5] == 'Health Potion' and set[9] == 'None', 'copied from what the bar showed')
  local size2, at = where()
  for i = 1, 8 do
    assert(at[i] == (i ~= 4 and before[i] or nil), 'Mana Gem cleared: place ' .. i .. ' holds ' .. tostring(at[i]))
  end
  assert(size2 == '4x2', 'the bar keeps its size: ' .. size2)
  assert(select(3, B.effective())[4] == nil, 'the window shows place 4 empty')
  -- the level and the spells change: the set kept does not
  level = 20; unknown[12051] = nil; S.relearn()
  local _, now = where()
  assert(now[2] == 'Mage - Use Evocation Scroll' and now[4] == nil and select(3, B.effective(true))[2] == 'Evocation',
    'level 20 and Evocation trained: the set still has the scroll; the defaults alone would not')
  -- an action picked leaves the place it had, nothing else moves
  B.put(2, 'Ice Block', 'character')
  _, at = where()
  for i = 1, 8 do
    local want = i == 2 and 'Mage - Use Ice Block' or i ~= 7 and i ~= 4 and before[i] or nil
    assert(at[i] == want, 'Ice Block at 2: place ' .. i .. ' holds ' .. tostring(at[i]))
  end
  assert(S.stored('combat.places', 'character')[7] == 'None')
  -- a later change starts from the set kept, not the defaults
  B.put(4, 'Evocation', 'character')
  _, at = where()
  assert(at[4] == 'Mage - Apply Evocate' and at[2] == 'Mage - Use Ice Block' and at[7] == nil, 'the rest as kept')
  -- another level's first change copies the one it falls back to
  B.put(9, 'Bandage', 'account')
  assert(S.stored('combat.places', 'account')[9] == 'Bandage' and S.stored('combat.places', 'account')[2] == 'Evocation',
    'every character: the defaults with Bandage at 9 taken from its place')
  assert(S.stored('combat.places', 'account')[6] == 'None', 'Bandage left its default place')
  -- Reset: the set goes, the defaults are back
  S.clear('combat.places', 'character'); S.clear('combat.places', 'account')
  _, at = where()
  assert(at[2] == 'Mage - Apply Evocate' and at[4] == 'Mage - Use Mana Gem' and at[7] == 'Mage - Use Ice Block', 'defaults again')
end

-- Places kept one by one (combat.place1 to 15, before combat.places) are folded once into one set
-- at their layer: the defaults with those places put in, the actions they name taken from their
-- default places; a layer that has the set already only loses them.
do
  local frame = setmetatable({}, {__index = function() return function() end end})
  local S = game('Trap', {CreateFrame = function() return frame end})
  local saved = {
    account = {combat = {place4 = 'None', place9 = 'Bandage', columns = 5}},
    characters = {Trap = {profile = 'Standard', combat = {place2 = 'Ice Block'}}, Alt = {pet = {name = 'Rex'}}},
    profiles = {Farming = {combat = {place1 = 'Health Potion', places = {'Mana Potion'}}}},
  }
  S.attach(saved)
  local a, c = saved.account.combat, saved.characters.Trap.combat
  for i = 1, 15 do
    assert(a['place' .. i] == nil and c['place' .. i] == nil and saved.profiles.Farming.combat['place' .. i] == nil, 'the old ones gone')
  end
  assert(#a.places == 15 and a.places[1] == 'Mana Potion' and a.places[4] == 'None' and a.places[9] == 'Bandage'
    and a.places[7] == 'None' and a.places[8] == 'Ice Block' and a.columns == 5, 'every character: the defaults with its places, Bandage out of place 7')
  -- (the defaults as listed, before packing by what is known: an undead mage's has Will of the Forsaken at 4)
  assert(c.places[2] == 'Ice Block' and c.places[8] == 'None' and c.places[5] == 'Mana Gem', 'a character: Ice Block from 8 to 2')
  assert(#saved.profiles.Farming.combat.places == 1, 'a set already kept stays as it is')
  assert(saved.characters.Alt.combat == nil and saved.characters.Trap.profile == 'Standard', 'nothing else touched')
  assert(S.get('combat.places')[2] == 'Ice Block' and select(2, S.get('combat.places')) == 'character', 'read as any setting')
  -- once only: attached again, nothing changes
  local copy = S.stored('combat.places', 'character')[2]
  S.attach(saved)
  assert(S.stored('combat.places', 'character')[2] == copy and #a.places == 15)
end

-- The first-run tour (lib/tour.lua): once per account, from the first step; Back, Next, Skip and Done
-- step through it; a fight closes it; the settings window's Tour button opens it again. Each step
-- outlines where its part is: the icons that show, else where the group's definition puts it.
do
  local timers, fight = {}, false
  -- frames that keep what the tour sets on them, and take any other call
  local widget
  local methods = setmetatable({
    Show = function(self) self.shown = true end,
    Hide = function(self) self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end,
    SetFrameStrata = function(self, strata) self.strata = strata end,
    IsShown = function(self) return self.shown end, SetShown = function(self, on) self.shown = on end,
    SetScript = function(self, name, fn) self.scripts[name] = fn end,
    SetText = function(self, text) self.text = text end, GetText = function(self) return self.text end,
    SetEnabled = function(self, on) self.enabled = on end,
    GetStringHeight = function() return 28 end,
    CreateTexture = function() return widget() end, CreateFontString = function() return widget() end,
  }, {__index = function(_, k) return k:match('^Get') and k ~= 'GetFontString' and function() return 0 end or function() end end})
  function widget(t)
    t = t or {}
    t.scripts, t.shown = {}, false
    return setmetatable(t, {__index = methods})
  end
  local made = {}
  local S, env = game('Trap', {
    C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end},
    InCombatLockdown = function() return fight end, UISpecialFrames = {}, GetInventoryItemID = function() end,
    UIParent = {GetWidth = function() return 1600 end, GetHeight = function() return 1000 end, GetEffectiveScale = function() return 1 end},
  })
  rawset(env, 'CreateFrame', function(_, name) local f = widget({name = name}); made[#made + 1] = f; return f end)
  local T = env.TrapAurasLibrary.require('tour')
  env.TrapAurasLibrary.require('trinket-swap').current = function() return {offers = {}} end
  env.TrapAurasLibraryEnv.saved.welcomed = nil                -- the sandbox's account was shown round
  -- a new account: shown a moment after the load, once
  assert(not S.welcomed())
  T.install(); timers[#timers]()
  assert(T.shown() and not S.welcomed(), 'a new account sees the tour, which is not yet finished')
  local frame = made[1]
  assert(frame.name == 'TrapAurasTour' and env.UISpecialFrames[1] == 'TrapAurasTour', 'Escape closes it')
  assert(frame.step == 1 and frame.title.text:find('^Items bar') and frame.back.enabled == false and frame.skip.shown)
  assert(frame.fill.shown and frame.fill.strata == 'BACKGROUND', 'the outlined area is shaded, behind the icons ')
  T.close(); T.install(); timers[#timers]()
  assert(T.shown() and not S.welcomed(), 'closed unfinished: it comes again at the next login')
  frame.scripts.OnEvent(frame, 'PLAYER_REGEN_DISABLED')
  assert(not T.shown() and not S.welcomed(), 'a fight closing it leaves it unset')
  assert(not frame.fill.shown, 'the shade goes with it')
  T.open(); T.close()
  assert(not S.welcomed(), 'Escape (a plain close) leaves it unset')
  T.open(); frame.skip.scripts.OnClick(frame.skip)
  assert(not T.shown() and S.welcomed(), 'Skip sets it')
  T.install(); timers[#timers]()
  assert(not T.shown(), 'once finished, not again')
  -- a second start of the library in one session (a fresh module, its own state) must not stack a
  -- second tour on the first: one already up is left alone, and opening hides a stale one
  env.TrapAurasLibraryEnv.saved.welcomed = nil
  local stale = widget({name = 'TrapAurasTour'}); stale:Show(); rawset(env._G or env, 'TrapAurasTour', stale)
  local count = #made
  T.install(); timers[#timers]()
  assert(#made == count and stale:IsShown() and not T.shown(), 'one is already up: a second start adds none')
  T.open()
  assert(not stale:IsShown() and T.shown(), 'opening hides a tour another start left up')
  T.close(); rawset(env._G or env, 'TrapAurasTour', nil)
  env.TrapAurasLibraryEnv.saved.welcomed = nil
  T.open()
  for _ = 1, 4 do frame.next.scripts.OnClick(frame.next) end
  assert(T.shown() and not S.welcomed(), 'the last step is not Done yet')
  frame.next.scripts.OnClick(frame.next)
  assert(not T.shown() and S.welcomed(), 'Done sets it')
  assert(S.place('tour').step == nil, 'finished: no step kept')
  -- unfinished, the next login (or /reload) goes on from the step last shown; the Tour button
  -- starts from the first
  env.TrapAurasLibraryEnv.saved.welcomed = nil
  T.open()
  for _ = 1, 3 do frame.next.scripts.OnClick(frame.next) end
  T.close(); T.install(); timers[#timers]()
  assert(T.shown() and frame.step == 4 and frame.title.text:find('4 / 5'), 'a reload resumes at step 4')
  T.close(); T.open()
  assert(frame.step == 1, 'the Tour button: from the first')
  frame.skip.scripts.OnClick(frame.skip)
  -- an account welcomed before the tour (the chat line) does not see it
  local S2, env2 = game('Trap')
  env2.TrapAurasLibraryEnv.saved.welcomed = true
  assert(S2.welcomed(), 'the old flag counts')
  -- in a fight when it would show: not now, and not marked seen
  local S3, env3 = game('Trap', {C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end},
    InCombatLockdown = function() return true end, UISpecialFrames = {}})
  env3.TrapAurasLibraryEnv.saved.welcomed = nil
  env3.TrapAurasLibrary.require('tour').install(); timers[#timers]()
  assert(not S3.welcomed(), 'a fight at the load leaves it for the next')
  -- the "not played with" notice up: the tour waits for its OK; with none, it opens at once
  do
    local waits, said = {}, nil
    local S4, env4 = game('Trap', {C_Timer = {After = function(delay, fn) assert(delay == 0, 'no wait'); waits[#waits + 1] = fn end},
      InCombatLockdown = function() return false end, UISpecialFrames = {},
      UIParent = {GetWidth = function() return 1600 end, GetHeight = function() return 1000 end, GetEffectiveScale = function() return 1 end}})
    rawset(env4, 'CreateFrame', function(_, name) return widget({name = name}) end)
    env4.TrapAurasLibraryEnv.saved.welcomed = nil
    local T4, U4 = env4.TrapAurasLibrary.require('tour'), env4.TrapAurasLibrary.require('untested')
    env4.TrapAurasLibrary.require('settings-window').confirm = function(_, _, ok) said = ok end
    rawset(env4, 'UnitClass', function() return 'Warrior', 'WARRIOR' end)
    S4.relearn()
    T4.install(); U4.install()
    for _, fn in ipairs(waits) do fn() end
    assert(said and not T4.shown(), 'the notice is up: the tour waits')
    said()
    assert(T4.shown() and not S4.welcomed(), 'after its OK the tour opens')
    T4.close()
    -- no notice: it opens on the first frame
    waits = {}
    rawset(env4, 'UnitClass', function() return 'Mage', 'MAGE' end)
    S4.relearn()
    T4.install()
    waits[1]()
    assert(T4.shown(), 'no notice: it opens on the first frame')
  end
  -- Next, Back, Skip, Done
  T.open()
  local function click(b) b.scripts.OnClick(b) end
  click(frame.next); click(frame.next)
  assert(frame.step == 3 and frame.title.text:find('^Cooldown bar') and frame.back.enabled)
  click(frame.back)
  assert(frame.step == 2 and frame.title.text:find('^Buffs bar'))
  click(frame.skip)
  assert(not T.shown(), 'Skip closes it')
  T.open()
  for _ = 1, 4 do click(frame.next) end
  assert(frame.step == 5 and frame.next.text == 'Done' and not frame.skip.shown and frame.title.text:find('5 / 5', 1, true))
  click(frame.next)
  assert(not T.shown(), 'Done closes it')
  -- a fight closes it, and it does not open in one
  T.open(); frame.scripts.OnEvent(frame, 'PLAYER_REGEN_DISABLED')
  assert(not T.shown(), 'a fight closes it')
  fight = true
  assert(T.open() == false and not T.shown(), 'not in a fight')
  fight = false
  -- where: the icons of the bar that show (by their group), else the group's default place
  local icon = function(x, y, shown) return {GetRect = function() return x, y, 40, 40 end, GetEffectiveScale = function() return 1 end,
    IsVisible = function() return shown end} end
  rawset(env, 'ForeverAuras', {GetData = function(id) return {parent = id:match('^Item') and 'Items' or 'Buffs'} end})
  env.TrapAurasIcons = {['Item A'] = icon(100, 600, true), ['Item B'] = icon(150, 620, true), ['Item C'] = icon(0, 0, false), ['Buff A'] = icon(700, 900, false)}
  local A = env.TrapAurasLibrary.require('aura-settings')
  for id in pairs(env.TrapAurasIcons) do A.bar(id) end
  local box = T.where(T.steps[1])
  assert(box[1] == 100 and box[2] == 600 and box[3] == 190 and box[4] == 660, table.concat(box, ','))
  local _, found = T.where(T.steps[1])
  assert(found, 'icons show: found')
  T.show(1)
  assert(frame.text.text == T.steps[1].text, 'icons show: no note')
  _, found = T.where(T.steps[2])
  assert(not found, 'no icon shows: the fallback')
  T.show(2)
  assert(T.steps[2].missing:find('Nothing is showing', 1, true), 'the note says so')
  assert(frame.text.text == T.steps[2].text .. ' ' .. T.steps[2].missing, 'no icon shows: the note follows the text')
  T.show(4)
  assert(frame.text.text == T.steps[4].text, 'the Combat bar has no such note')
  box = T.where(T.steps[2])
  assert(box[1] == 774 and box[2] == 880 and box[3] == 826 and box[4] == 922, 'no Buffs icon shows: one icon at its anchor, ' .. table.concat(box, ','))
  -- an empty bar is one icon, where its group puts the first: read from each group's definition
  -- (centred along the way it grows, so only selfPoint says which side of the offset the icon is on)
  do
    local scanned, fraction = require('tools.repo').scan('auras'), {RIGHT = {1, 0.5}, LEFT = {0, 0.5}, BOTTOM = {0.5, 0}}
    local expect = {Items = 'VL', Buffs = 'HU', CDs = 'VR'}
    for i, bar in ipairs({'Items', 'Buffs', 'CDs'}) do
      local group, w, h
      for _, e in ipairs(scanned.entries) do
        if not e.ref and e.data.id == bar then group = e.data end
        if not e.ref and e.parent and e.parent.data.id == bar and not e.data.controlledChildren then
          assert(w == nil or (w == e.data.width and h == e.data.height), bar .. ': icons differ in size')
          w, h = e.data.width, e.data.height
        end
      end
      assert(group.gridType == expect[bar] and group.anchorPoint == 'CENTER', bar .. ': grows another way now')
      local f = fraction[group.selfPoint]
      assert(f, bar .. ': a selfPoint the tour does not know')
      local l, b = 800 + group.xOffset - f[1] * w, 500 + group.yOffset - f[2] * h
      local shownIcons = env.TrapAurasIcons
      env.TrapAurasIcons = {}
      local got, seen = T.where(T.steps[i])
      env.TrapAurasIcons = shownIcons
      assert(not seen)
      assert(got[1] == l and got[2] == b and got[3] == l + w and got[4] == b + h, bar .. ': ' .. table.concat(got, ','))
    end
  end
  assert(A.bar('Other', true) == nil, 'outside an aura run only what is known')
  box = T.where(T.steps[5])
  assert(box[3] == 1400 and box[4] == 970, 'no minimap button: a fixed place at the top right')
  local _, seen = T.where(T.steps[5])
  assert(not seen)
  T.show(5)
  assert(frame.text.text == T.steps[5].text .. ' ' .. T.steps[5].missing and T.steps[5].missing:find('another addon', 1, true), 'no button: the note')
  assert(frame.title.text:find('^TrapAuras Minimap Button'))
  -- a button another addon moved is outlined where it is; one hidden away falls back, with the note
  local shown, at = true, {500, 300}
  rawset(env, 'LibStub', function() return {GetMinimapButton = function()
    return {IsVisible = function() return shown end, GetRect = function() return at[1], at[2], 32, 32 end,
      GetEffectiveScale = function() return 1 end} end} end)
  box, seen = T.where(T.steps[5])
  assert(seen and box[1] == 500 and box[2] == 300 and box[3] == 532 and box[4] == 332, 'a moved button: where it is')
  T.show(5)
  assert(frame.text.text == T.steps[5].text, 'seen: no note')
  shown = false
  box, seen = T.where(T.steps[5])
  assert(not seen and box[3] == 1400 and box[4] == 970, 'a hidden button: the default place')
  T.show(5)
  assert(frame.text.text == T.steps[5].text .. ' ' .. T.steps[5].missing, 'hidden: the note')
  rawset(env, 'LibStub', nil)
  -- the settings window's Tour button opens it again, the window put away
  T.close(); made = {}
  rawset(env, 'GameFontNormalLarge', {})
  local W = env.TrapAurasLibrary.require('settings-window')
  W.install(env.TrapAurasLibrary.require('settings-hooks').minimap)
  local _, err = pcall(W.toggle)                               -- its build goes past what these mocks can take
  local button
  for _, f in ipairs(made) do if f.text == 'Tour' then button = f end end
  assert(button, 'the window has a Tour button: ' .. tostring(err))
  click(button)
  assert(T.shown(), 'Tour opens it again')
end

-- The profiles the pack no longer ships (Questing, Dungeoning, Raiding) become Standard once, at
-- attach: a character's choice, a loan and the profile after it, and what was set in them, Standard
-- (then Questing's, moved first) winning a setting both set. A config.local.lua naming one is moved too.
do
  local frame = setmetatable({}, {__index = function() return function() end end})
  local S = game('Trap', {CreateFrame = function() return frame end})
  local saved = {
    characters = {Trap = {profile = 'Raiding'}, Alt = {profile = 'Questing'}, Bank = {profile = 'Farming'}},
    profiles = {Questing = {pet = {name = 'Quest Pet'}}, Dungeoning = {pet = {name = 'Dungeon Pet', plain = false}},
      Raiding = {stock = {healingPotions = {rate = 4}}}, Standard = {stock = {food = {rate = 9}}}, ['Raid Night'] = {pet = {name = 'Mine'}}},
    borrowed = {Trap = {base = 'Dungeoning', stack = {{'Raiding', 2000}, {'Farming', 1000}}}},
  }
  S.attach(saved)
  assert(saved.characters.Trap.profile == 'Standard' and saved.characters.Alt.profile == 'Standard' and saved.characters.Bank.profile == 'Farming')
  local std = saved.profiles.Standard
  assert(std.pet.name == 'Quest Pet' and std.pet.plain == false and std.stock.healingPotions.rate == 4 and std.stock.food.rate == 9,
    'every value carried over; Questing wins a setting Dungeoning also set')
  assert(saved.profiles.Questing == nil and saved.profiles.Dungeoning == nil and saved.profiles.Raiding == nil, 'the old ones gone')
  assert(saved.profiles['Raid Night'].pet.name == 'Mine', 'a profile of the player\'s own untouched')
  local b = saved.borrowed.Trap
  assert(b.base == 'Standard' and b.stack[1][1] == 'Standard' and b.stack[1][2] == 2000 and b.stack[2][1] == 'Farming', 'loans too')
  assert(table.concat(S.profiles(), ',') == 'Standard,Hardcore,Farming,Roleplay,Raid Night')
  -- once: attached again, nothing changes
  S.attach(saved)
  assert(saved.profiles.Standard.pet.name == 'Quest Pet' and saved.characters.Trap.profile == 'Standard')
  -- the installer's, still naming an old one
  S.attach({saved = saved}, {id = 'old', characters = {Trap = {profile = 'Dungeoning'}}, profiles = {Raiding = {pet = {name = 'From File'}}}})
  assert(saved.characters.Trap.profile == 'Standard' and saved.profiles.Raiding == nil and saved.profiles.Standard.pet.name == 'Quest Pet',
    'moved, and Standard keeps what it set')
end

-- The Combat bar's Place lists in the window: known and usable now, a divider, the rest of the
-- class's and race's (a spell not trained, a potion not carried), a divider, everyone else's;
-- only the first lit.
do
  local S, env = game()
  rawset(env, 'UnitRace', function() return 'Undead', 'Scourge' end)
  S.relearn()
  rawset(env, 'IsSpellKnown', function(id) return id ~= 7744 end)  -- Will of the Forsaken not learned
  local s
  for _, x in ipairs(S.list) do if x.key == 'combat.places' then s = x end end
  local names, lit = s.order({class = 'MAGE', race = 'Scourge', professions = {}})
  local at, rules = {}, {}
  for i, name in ipairs(names) do
    if name == '-' then rules[#rules + 1] = i else assert(not at[name], name .. ' twice'); at[name] = i end
  end
  assert(names[1] == 'None' and #rules == 2 and lit == rules[1] - 1, 'lit up to the first divider')
  assert(at.Evocation < rules[1] and at.Bandage < rules[1], 'known spells and items first')
  assert(at['Will of the Forsaken'] > rules[1] and at['Will of the Forsaken'] < rules[2], 'untrained: the middle')
  assert(at['Free Action Potion'] > rules[1] and at['Free Action Potion'] < rules[2], 'not carried: the middle')
  assert(at.Evasion > rules[2] and at['Shield Wall'] > rules[2], 'another class\'s last')
  assert(#names - 2 == #s.choices(), 'every action, once')
end
