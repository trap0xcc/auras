-- Reads AuraSync's saved variables (written by the game on /reload or logout)
-- and prints the last deployment result and the debug log. Read-only.
local data = require('tools.data')
local M = {}

local function plain(value) return (tostring(value):gsub('[%z\1-\8\11-\31\127]', '?')) end

function M.report(path, limit)
  local f = io.open(path, 'rb')
  assert(f, 'no AuraSync.lua in WOW_SAVEDVARIABLES yet: install and enable AuraSync, then /reload or log out so the game writes it')
  f:close()
  local env = {}
  data.evaluate(data.read(path), path, env)
  local saved = type(env.AuraSyncSaved) == 'table' and env.AuraSyncSaved or {}
  local entries = type(env.TrapAurasLog) == 'table' and env.TrapAurasLog or {}
  local out = {}
  out[#out + 1] = 'AuraSync result: ' .. plain(saved.lastResult or 'none recorded')
  if saved.lastError then out[#out + 1] = 'AuraSync error: ' .. plain(saved.lastError) end
  local first = math.max(1, #entries - limit + 1)
  out[#out + 1] = ('Debug log (%d of %d lines):'):format(#entries - first + 1, #entries)
  for i = first, #entries do out[#out + 1] = '  ' .. plain(entries[i]) end
  return table.concat(out, '\n') .. '\n'
end

function M.print(path, limit)
  assert(limit >= 1, 'LINES must be a positive number')
  io.write(M.report(path, limit))
end
return M
