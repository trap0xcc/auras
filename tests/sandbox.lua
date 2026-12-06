-- ForeverAuras (AuraEnvironment.lua) answers these names with a function that
-- does nothing and returns nothing, so code relying on them silently breaks.
local blocked = {'pcall', 'xpcall', 'setfenv', 'getfenv', 'loadstring', 'securecall'}
return function(env)
  for _, name in ipairs(blocked) do env[name] = function() end end
  return env
end
