local lfs = require('lfs')
local data = require('tools.data')
local M = {}
function M.parent(path) return path:match('^(.*)/[^/]+$') end
function M.base(path) return path:match('[^/]+$') end
function M.mkdir(path)
  local mode = lfs.symlinkattributes(path, 'mode')
  if mode then assert(mode == 'directory', 'not a directory: ' .. path); return end
  local parent = M.parent(path)
  if parent and parent ~= '' then M.mkdir(parent) end
  assert(lfs.mkdir(path))
end
function M.atomic(path, text)
  M.mkdir(M.parent(path) or '.')
  local mode = lfs.symlinkattributes(path, 'mode')
  assert(not mode or mode == 'file', 'not a regular file: ' .. path)
  -- Create a private sibling directory so rename stays on the same filesystem.
  local dir = path .. '.aurasync-tmp'
  assert(lfs.mkdir(dir))
  local temp = dir .. '/file'
  local ok, err = pcall(function()
    local f = assert(io.open(temp, 'wb'))
    local result, reason = f:write(text)
    local closed, closeErr = f:close()
    assert(result, reason); assert(closed, closeErr)
    assert(os.rename(temp, path))
  end)
  os.remove(temp); lfs.rmdir(dir)
  if not ok then error(err, 0) end
end
function M.scan(root)
  assert(lfs.symlinkattributes(root, 'mode') == 'directory', 'not a directory: ' .. root)
  local files = {}
  data.walk(root, function(path) files[path] = true end)
  return files
end

-- All data/path conflicts are checked before touching source. Each file is
-- replaced atomically; a multi-file filesystem failure is not transactional.
function M.commit(root, writes, removes)
  removes = removes or {}
  for path in pairs(writes) do
    local mode = lfs.symlinkattributes(path, 'mode')
    assert(not mode or mode == 'file', 'cannot replace ' .. path)
    local p = M.parent(path)
    while p and p ~= root do
      local m = lfs.symlinkattributes(p, 'mode')
      assert(not writes[p] and (not m or m == 'directory'), 'directory collision: ' .. p)
      p = M.parent(p)
    end
    assert(p == root, 'path outside root: ' .. path)
  end
  for _, path in ipairs(data.keys(writes)) do
    if lfs.symlinkattributes(path, 'mode') ~= 'file' or data.read(path) ~= writes[path] then
      M.atomic(path, writes[path])
    end
  end
  for _, path in ipairs(data.keys(removes)) do
    if not writes[path] then
      assert(os.remove(path))
      local p = M.parent(path)
      while p ~= root and lfs.rmdir(p) do p = M.parent(p) end
    end
  end
end
return M
