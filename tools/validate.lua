local function validate()
  local repo = require('tools.repo').scan('auras')
  local data = require('tools.data')
  for path in pairs(repo.files) do
    if path:match('%.lua$') then data.compile(data.read(path), path) end
  end
  local bundle = require('tools.bundle')
  local modules = bundle.modules('.')
  for _, debug in ipairs({false, true}) do
    for _, e in ipairs(repo.entries) do bundle.build(e, modules, debug) end
  end
end
local ok, err = pcall(validate)
if not ok then io.stderr:write('validate: ' .. tostring(err) .. '\n'); os.exit(1) end
