local lfs = require('lfs')
return function(test)
  local dir = os.tmpname()
  os.remove(dir); assert(lfs.mkdir(dir))
  local ok, err = pcall(test, dir)
  assert(os.execute("rm -rf -- '" .. dir .. "'") == 0)
  assert(ok, err)
end
