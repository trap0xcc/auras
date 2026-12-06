-- Every button press is logged in a debug build, and silent in a release build. The aura
-- below makes its own button; the shared secure-button library logs for the rest (tests/lib.lua).
local data = require('tools.data')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local sandbox = require('tests.sandbox')

local modules = bundle.modules('.')
local entries = repo.scan('auras').entries
local hole = {}                                   -- an object that accepts any call or field
hole.__index = function() return setmetatable({}, hole) end
hole.__call = function() return setmetatable({}, hole) end

local function press(e, debug)
  local def = bundle.build(e, modules, debug)
  local printed, scripts = {}, {}
  local btn = setmetatable({}, {__index = function() return function() end end})
  function btn:SetScript(name, fn) scripts[name] = fn end
  local env = sandbox(setmetatable({
    print = function(...) printed[#printed + 1] = table.concat({...}, ' ') end,
    InCombatLockdown = function() return false end,
    CreateFrame = function() return btn end,
    C_Item = {GetItemCount = function() return 0 end, GetItemNameByID = function() return nil end},
    C_Spell = {GetSpellTexture = function() return 1 end},
    IsSpellKnown = function() return false end,
    aura_env = {region = setmetatable({GetFrameLevel = function() return 1 end}, {__index = function() return function() end end})},
  }, {__index = function(_, k)
    local v = _G[k]
    if v ~= nil or k == 'TrapAurasModules' or k == 'TrapAurasLog' then return v end  -- the loader's own globals stay unset
    return setmetatable({}, hole)
  end}))
  env._G = env
  setfenv(data.compile(def.actions.init.custom, 'init'), env)()
  local handler = scripts.PostClick or scripts.OnClick
  if handler then handler(btn, 'LeftButton', true) end
  return printed, handler
end

local tags = {['General - Bandages'] = 'bandages'}
local seen = 0
for _, e in ipairs(entries) do
  local tag = not e.ref and tags[e.data.id]
  if tag then
    seen = seen + 1
    local printed = press(e, true)
    local text = table.concat(printed, '\n')
    assert(text:find('[TrapAuras ' .. tag .. ']|r click LeftButton', 1, true), e.data.id .. ': a press was not logged: ' .. text)
    assert(#press(e, false) == 0, e.data.id .. ': a release build must not print')
  end
end
assert(seen == 1, 'expected one hand-built button aura, saw ' .. seen)

-- Guard: any aura that builds a button by hand must log presses (or use the shared library).
for _, e in ipairs(entries) do
  local path = e.dir .. '/code/action-init.lua'
  local f = io.open(path, 'rb')
  if f then
    local text = f:read('*a'); f:close()
    -- Daddy Chill's button is never shown or pressed: it only gives /click a name to call.
    if text:find('CreateFrame%(%s*"Button"') and not text:find('secure%-button') and e.data.id ~= 'General - Daddy Chill' then
      assert(text:find('require("log").print', 1, true), path .. ': a hand-built button must log presses in debug builds')
    end
  end
end
-- Every handler of a click, anywhere in the pack, logs the press in debug builds: buttons have been
-- the hardest thing to get right, and a press that leaves no line cannot be told from one that never
-- arrived. (The log call is in a debug block, so a release build carries none of it.)
do
  local lfs = require('lfs')
  local handlers, files = 0, {}
  local function walk(dir)
    for name in lfs.dir(dir) do
      if name ~= '.' and name ~= '..' then
        local path = dir .. '/' .. name
        if lfs.attributes(path, 'mode') == 'directory' then walk(path)
        elseif name:match('%.lua$') and name ~= 'aura.lua' and name ~= 'group.lua' then files[#files + 1] = path end
      end
    end
  end
  walk('lib'); walk('auras')
  for _, path in ipairs(files) do
    local lines = {}
    for line in io.lines(path) do lines[#lines + 1] = line end
    for n, line in ipairs(lines) do
      local script = line:match('SetScript%("(%a+)",%s*function')
      if script == 'OnClick' or script == 'PostClick' or script == 'PreClick' or script == 'OnMouseUp' or script == 'OnMouseDown' then
        handlers = handlers + 1
        local logged = false
        for ahead = n + 1, math.min(n + 8, #lines) do
          if lines[ahead]:find('log").print', 1, true) or lines[ahead]:find('log.print', 1, true) then logged = true end
        end
        assert(logged, path .. ':' .. n .. ': this ' .. script .. ' handler does not log the press (add a --@debug@ log line at its top)')
      end
    end
  end
  assert(handlers >= 12, 'click handlers found: ' .. handlers)
end
print('button press logging tests passed')
