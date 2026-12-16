local repo = require('tools.repo')
local function selectors()
  local args = {}
  local one = os.getenv('AURA')
  if one and one ~= '' then args[#args + 1] = one end
  for name in (os.getenv('SELECT') or ''):gmatch('[^\r\n]+') do args[#args + 1] = name end
  return args
end

local function main(command, mode)
  if command == 'log' then
    local limit = tonumber(os.getenv('LINES')) or 100
    return require('tools.log').print('/game-saved/AuraSync.lua', limit)
  end
  local source = repo.scan('auras', command == 'pull')
  if command == 'import' or command == 'pull' then
    local db, byUID = repo.native('/game-saved/ForeverAuras.lua')
    local sync = require('tools.sync')
    if command == 'import' then
      io.stderr:write(('Imported %d definitions.\n'):format(sync.import(source, db.displays, selectors())))
    else
      local n, missing, changed, moved = sync.pull(source, db.displays, byUID)
      io.stderr:write(changed + moved == 0 and ('No changes in %d definitions'):format(n)
        or ('Pulled %d definitions: %d files changed, %d moved'):format(n, changed, moved))
      io.stderr:write((', %d missing.\n'):format(missing))
    end
  elseif command == 'install' or command == 'uninstall' then
    require('tools.deploy').install(source, require('tools.bundle').modules('.'),
      '/game-saved/ForeverAuras.lua', '/game-fa', '/game-aurasync', mode, os.getenv('DEBUG') ~= '0',
      -- An uninstall resets too, unless RESET_CONFIG=0.
      os.getenv('RESET_CONFIG') == '1' or (command == 'uninstall' and os.getenv('RESET_CONFIG') ~= '0'), command == 'uninstall', os.getenv('RELOAD') == '1')
  elseif command == 'config' then
    require('tools.settings').export(source, '/game-saved/ForeverAuras.lua', 'build/config.lua')
  elseif command == 'uids' then
    local paths = require('tools.deploy').uids(source)
    for _, path in ipairs(paths) do io.stderr:write('UID assigned: ' .. path .. '\n') end
    if #paths == 0 then io.stderr:write('Every definition has a UID.\n') end
  elseif command == 'size' then
    require('tools.size').report(source, require('tools.bundle').modules('.'), function(text) io.stdout:write(text) end)
  elseif command == 'export' then
    local args, stdout = selectors(), os.getenv('STDOUT') == '1'
    assert(not stdout or #args > 0, 'STDOUT=1 requires an explicit selection')
    -- With nothing named, export everything: each top-level group (or aura) as one string, which is
    -- what gets handed to someone else. PICK=1 asks instead, from the list of every aura and group.
    if #args == 0 and os.getenv('PICK') ~= '1' then args = require('tools.export').roots(source) end
    require('tools.export').export(source, require('tools.bundle').modules('.'), args, stdout, 'build/exports')
  else error('unknown operation: ' .. tostring(command), 0) end
end
local ok, err = pcall(main, ...)
if not ok then io.stderr:write('AuraSync: ' .. tostring(err) .. '\n'); os.exit(1) end
