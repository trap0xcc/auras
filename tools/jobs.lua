-- Shell commands run at once, a few processes at a time, each with its output kept: make test and
-- make lint use it to run their independent parts together. Lua 5.1 has no processes of its own,
-- so sh and xargs start them.
local lfs = require('lfs')
local M = {}

-- How many processes to run at once: JOBS from the environment, else one for each processor.
function M.count()
  local pipe = io.popen('nproc 2>/dev/null')
  local processors = pipe and tonumber(pipe:read('*a'))
  if pipe then pipe:close() end
  return tonumber(os.getenv('JOBS')) or processors or 1
end

-- Starts every command (a string for sh) and returns at once with a function that waits for them
-- and returns, in the order given, {status = its exit status, output = what it wrote, both
-- streams}. Nothing is printed.
function M.start(commands, jobs)
  local dir = os.tmpname()
  os.remove(dir)
  assert(lfs.mkdir(dir))
  local list = assert(io.open(dir .. '/list', 'w'))
  for i, command in ipairs(commands) do
    local base = ('%s/%d'):format(dir, i)
    local script = assert(io.open(base .. '.sh', 'w'))
    script:write(('%s >%s.out 2>&1\necho $? >%s.rc\n'):format(command, base, base))
    script:close()
    list:write(base, '.sh\n')
  end
  list:close()
  local running = assert(io.popen(("xargs -P %d -n1 sh < '%s/list'"):format(jobs or M.count(), dir)))
  return function()
    running:close()
    local results = {}
    for i = 1, #commands do
      local function read(ext)
        local f = io.open(('%s/%d%s'):format(dir, i, ext))
        local text = f and f:read('*a') or ''
        if f then f:close() end
        return text
      end
      -- A command that left no status (killed) has failed.
      results[i] = {status = tonumber(read('.rc')) or 1, output = read('.out')}
    end
    assert(os.execute("rm -rf -- '" .. dir .. "'") == 0)
    return results
  end
end

-- Starts and waits.
function M.run(commands, jobs) return M.start(commands, jobs)() end

return M
