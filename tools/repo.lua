local data = require('tools.data')
local fs = require('tools.fs')
local model = require('companion.Model')
local code = require('tools.code')
local M = {}

-- Errors from reading a definition name the file that caused them.
local function at(path, fn, ...)
  local result = {pcall(fn, ...)}
  if result[1] then return unpack(result, 2) end
  local err = tostring(result[2])
  error(err:find(path, 1, true) and err or path .. ': ' .. err, 0)
end

function M.scan(root, forPull)
  local repo = {root = root, files = fs.scan(root), dirs = {}, uids = {}, ids = {}, entries = {}}
  for _, path in ipairs(data.keys(repo.files)) do
    local name = fs.base(path)
    if data.definition_names[name] then
      local dir = fs.parent(path)
      assert(dir ~= root, path .. ': definitions must be in a subdirectory')
      assert(not repo.dirs[dir], 'conflicting definitions in ' .. dir)
      assert(fs.base(dir):match('^[A-Za-z0-9][A-Za-z0-9_.-]*$'), 'unsafe directory name: ' .. dir)
      local template, refs = at(path, data.definition, path, forPull and 'pull' or true)
      local d = forPull and template or at(path, data.definition, path)
      data.serialize(template, refs)
      if not forPull then data.serialize(d) end
      local ref = name == 'ref.lua'
      model.identity(d, path, not ref)
      if not forPull then model.definition(d, path) end
      assert(model.group(d) == (name ~= 'aura.lua'), path .. ': regionType conflicts with definition filename')
      assert(not repo.ids[d.id], 'duplicate id: ' .. d.id)
      assert(not d.uid or not repo.uids[d.uid], 'duplicate UID: ' .. tostring(d.uid))
      assert(d._fa_sync == nil, path .. ': remove generated ownership metadata from source')
      local entry = {data = d, path = path, dir = dir, ref = ref, template = template, refs = refs}
      repo.entries[#repo.entries + 1] = entry
      repo.dirs[dir], repo.ids[d.id] = entry, entry
      if d.uid then repo.uids[d.uid] = entry end
      if not forPull then code.validate(d, path) end
    end
  end
  for _, e in ipairs(repo.entries) do
    local p = fs.parent(e.dir)
    if p ~= root then
      e.parent = repo.dirs[p]
      assert(e.parent and model.group(e.parent.data), e.dir .. ': parent must define a group or reference')
      assert(e.parent.data.regionType ~= 'dynamicgroup' or not model.group(e.data), e.dir .. ': a dynamic group cannot contain groups')
    end
    for _, ref in pairs(e.refs) do
      -- a shared file lives outside every definition (see data.ref_path)
      local p = (ref.version or ref.name:sub(1, #data.shared) == data.shared) and e.dir or fs.parent(e.dir .. '/' .. ref.name)
      while p ~= e.dir do
        assert(not repo.dirs[p], e.path .. ': source crosses another definition: ' .. ref.name)
        p = fs.parent(p)
      end
    end
  end
  return repo
end

function M.native(path)
  local env = {}
  data.evaluate(data.read(path), path, env)
  local db = env.ForeverAurasSaved
  assert(type(db) == 'table', path .. ': missing ForeverAurasSaved')
  data.serialize(db.displays) -- reject shared, cyclic or unsupported native data
  return db, model.live(db.displays)
end

function M.slug(id)
  local s = id:lower():gsub('[^a-z0-9]+', '-'):gsub('^-', ''):gsub('-$', ''):sub(1, 100)
  return s ~= '' and s or 'aura'
end

function M.reference(d) return {id = d.id, uid = d.uid, regionType = d.regionType} end
function M.clean(d)
  local out = data.copy(d)
  out._fa_sync, out.parent, out.controlledChildren = nil, nil, nil
  -- What an aura remembers for its player (aura_env.saved) is that player's, not source.
  if type(out.information) == 'table' then out.information.saved = nil end
  -- What a build stamps on every aura (bundle.build) is not source either.
  out.semver = nil
  if out.url == data.url then out.url = nil end
  return out
end
function M.text(d, refs) return 'return ' .. data.serialize(d, refs) .. '\n' end

-- Both import and export use deterministic, unambiguous selectors and a
-- numbered interactive list. Selections can be supplied repeatedly.
function M.select(rows, args, preview)
  local selected = {}
  if #args == 0 then
    io.stderr:write('Filter by display name (Enter for all): '); io.stderr:flush()
    local filter = assert(io.read('*l'), 'no input; use explicit selectors'):lower()
    local shown = {}
    for _, row in ipairs(rows) do
      if row.label:lower():find(filter, 1, true) then
        shown[#shown + 1] = row
        io.stderr:write(('%3d %s [%s]%s\n'):format(#shown, row.label, row.uid or 'no UID', row.group and ' (group)' or ''))
      end
    end
    if #shown == 0 then io.stderr:write('No matches.\n'); return selected end
    io.stderr:write('Select space-separated numbers; groups include descendants (Enter cancels): '); io.stderr:flush()
    for n in assert(io.read('*l'), 'no selection'):gmatch('%S+') do
      local row = assert(shown[tonumber(n)], 'invalid selection: ' .. n)
      selected[row.key] = true
    end
  else
    for _, arg in ipairs(args) do
      local matches = {}
      local uid = arg:match('^uid:(.+)$')
      for _, row in ipairs(rows) do
        if (uid and row.uid == uid) or (not uid and (row.uid == arg or row.path == arg or row.id == arg)) then
          matches[#matches + 1] = row
        end
      end
      assert(#matches == 1, (#matches == 0 and 'no match: ' or 'ambiguous selector; use uid:<UID>: ') .. arg)
      selected[matches[1].key] = true
    end
  end
  return selected, #args == 0 and preview
end

return M
