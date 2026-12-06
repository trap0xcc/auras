-- Custom code semantics from the pinned ForeverAuras loaders. Nothing here is
-- used to resolve source() paths; those are always explicit in the definition.
local data = require('tools.data')
local M = {}
local function tbl(v) return type(v) == 'table' and v or {} end
local function index(k) return type(k) == 'number' and k > 0 and k % 1 == 0 end

function M.visit(d, visit)
  local function field(t, key, path, mode)
    if t[key] ~= nil and t[key] ~= '' then
      visit(t, key, 'code/' .. path .. '.lua', mode or 'function')
    end
  end
  local triggers = tbl(d.triggers)
  field(triggers, 'customTriggerLogic', 'trigger-logic')
  for _, i in ipairs(data.keys(triggers)) do
    if index(i) then
      local entry = tbl(triggers[i])
      local trigger = tbl(entry.trigger)
      local prefix = 'trigger-' .. i .. '/'
      for _, key in ipairs({'custom', 'customDuration', 'customName', 'customIcon', 'customTexture', 'customStacks'}) do
        field(trigger, key, prefix .. key)
      end
      for n = 1, 7 do field(trigger, 'customOverlay' .. n, prefix .. 'overlay-' .. n) end
      field(trigger, 'customVariables', prefix .. 'variables', 'expression')
      field(tbl(entry.untrigger), 'custom', prefix .. 'untrigger')
    end
  end
  for _, key in ipairs({'customText', 'customAnchor', 'customGrow', 'customSort', 'customAnchorPerUnit'}) do
    field(d, key, key)
  end
  for _, phase in ipairs({'init', 'start', 'finish'}) do
    local action = tbl(tbl(d.actions)[phase])
    field(action, 'custom', 'action-' .. phase, 'chunk')
    if phase == 'init' then
      field(action, 'customOnLoad', 'action-load', 'chunk')
      field(action, 'customOnUnload', 'action-unload', 'chunk')
    else
      field(action, 'message_custom', 'message-' .. phase)
    end
  end
  for _, phase in ipairs({'start', 'main', 'finish'}) do
    local animation = tbl(tbl(d.animation)[phase])
    for _, key in ipairs({'alphaFunc', 'translateFunc', 'scaleFunc', 'rotateFunc', 'colorFunc'}) do
      field(animation, key, 'animation-' .. phase .. '/' .. key)
    end
  end
  local function check(c, path)
    if c.trigger == -1 and c.variable == 'customcheck' then field(c, 'value', path) end
    for _, i in ipairs(data.keys(tbl(c.checks))) do
      if index(i) then check(tbl(c.checks[i]), path .. '-' .. i) end
    end
  end
  for _, i in ipairs(data.keys(tbl(d.conditions))) do
    if index(i) then
      local cond = tbl(d.conditions[i])
      local path = 'condition-' .. i .. '/'
      check(tbl(cond.check), path .. 'check')
      for _, j in ipairs(data.keys(tbl(cond.changes))) do
        if index(j) then
          local c = tbl(cond.changes[j])
          if c.property == 'customcode' or c.property == 'chat' then
            field(tbl(c.value), 'custom', path .. 'change-' .. j, c.property == 'chat' and 'function' or 'chunk')
          end
        end
      end
    end
  end
end

function M.check(s, mode, name)
  assert(type(s) == 'string', name .. ': custom code must be a string')
  if mode == 'function' then
    data.compile('return ' .. s, name)
  elseif mode == 'expression' then
    data.compile('return function() return\n' .. s .. '\nend', name)
  else
    data.compile('return function()\n' .. s .. '\nend', name)
  end
end

-- Native code string -> file text. Exact inverse of source() in data.lua.
function M.file(s, mode, name)
  if mode == 'function' or mode == 'expression' then
    local lead, body = data.leading(s)
    local text = lead .. 'return ' .. body
    local back = mode == 'function' and data.function_expression or data.expression
    assert(back(text, name) == s, name .. ': reference cannot losslessly represent this value; use a compatible source mode or inline code')
    return text .. '\n'
  end
  data.compile(s, name)
  return s .. '\n'
end

function M.validate(d, path)
  M.visit(d, function(t, key, name, mode) M.check(t[key], mode, path .. ':' .. name) end)
end

return M
