-- make logs' host side, against a fixture AuraSync.lua; the file is only read.
local fs = require('tools.fs')
local data = require('tools.data')
local log = require('tools.log')
local temp = require('tests.temp')

temp(function(root)
  local path = root .. '/AuraSync.lua'
  local lines = {}
  for i = 1, 5 do lines[i] = ('"2026-12-01 10:00:0%d [evocate] line %d"'):format(i, i) end
  local text = 'AuraSyncSaved = {lastResult = "Applied: 0 created, 1 updated", lastError = "Failed: boom\\nmore"}\n'
    .. 'TrapAurasLog = {' .. table.concat(lines, ', ') .. ', "esc\\27[31m"}\n'
  fs.atomic(path, text)
  local out = log.report(path, 3)
  assert(out:find('AuraSync result: Applied: 0 created, 1 updated', 1, true))
  assert(out:find('AuraSync error: Failed: boom\nmore', 1, true))
  assert(out:find('Debug log (3 of 6 lines):', 1, true) and out:find('line 5', 1, true) and not out:find('line 3', 1, true))
  assert(out:find('esc?[31m', 1, true) and not out:find('\27', 1, true)) -- terminal escapes are neutralized
  assert(log.report(path, 100):find('Debug log (6 of 6 lines):', 1, true))
  assert(data.read(path) == text) -- read-only
  -- No debug log, no error: still a useful report.
  fs.atomic(path, 'AuraSyncSaved = {lastResult = "Applied: none"}\n')
  out = log.report(path, 10)
  assert(out:find('Debug log (0 of 0 lines):', 1, true) and not out:find('AuraSync error', 1, true))
  assert(not pcall(log.report, root .. '/missing.lua', 10))
  assert(not pcall(log.print, path, 0))
end)
print('host log tests passed')
