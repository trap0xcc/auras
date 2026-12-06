local data = require('tools.data')
local fs = require('tools.fs')
local model = require('companion.Model')
local repo = require('tools.repo')
local code = require('tools.code')
local bundle = require('tools.bundle')
local lfs = require('lfs')
local M = {}

local function managedFile(d) return model.group(d) and 'group.lua' or 'aura.lua' end
local function stage(writes, path, text)
  assert(not writes[path] or writes[path] == text, 'conflicting incoming contents for ' .. path)
  writes[path] = text
end

local function extract(d, path, previous, refs, occupied, writes, bundled, root)
  d = repo.clean(d)
  model.definition(d, path)
  bundle.reverse(d, path, bundled)
  code.validate(d, path)
  local handled = {}
  if previous then
    local function restore(old, new)
      for k, v in pairs(old) do
        local ref, incoming = refs[v], new[k]
        -- version("...") stays a call: the text in the game is only what it gave at the last install.
        -- Only where the game's text still has the shape of the call's (options can be reordered in the
        -- game, and a text that is something else is kept as it is).
        if ref and ref.version then
          local shape = '^' .. (ref.format or '%s'):gsub('%p', '%%%0'):gsub('%%%%s', '.-') .. '$'
          if type(incoming) == 'string' and incoming:match(shape) then new[k] = v end
          ref = nil
        end
        local base = ref and data.mode(ref.mode)
        if ref and type(incoming) == 'string' and (incoming ~= '' or not base) then
          -- A shared file takes what the game has like any other; if two auras come back with different
          -- text for it, staging fails and says so (make the copy local first).
          local shared = ref.name:sub(1, #data.shared) == data.shared
          local p = shared and (root .. '/shared/' .. ref.name:sub(#data.shared + 1)) or (fs.parent(path) .. '/' .. ref.name)
          local text = code.file(incoming, base, p)
          -- A release build removes an authored field's debug blocks; that is not an edit to pull.
          local disk = lfs.attributes(p, 'mode') == 'file' and data.read(p)
          if disk and disk ~= text and bundle.strip(disk) == text then text = disk end
          stage(writes, p, text)
          new[k] = v
          handled[v] = true
        elseif type(v) == 'table' and type(incoming) == 'table' then restore(v, incoming) end
      end
    end
    restore(previous, d)
    -- The repo's config holds defaults; pulling must not overwrite them with values
    -- set in the game. Options that exist only in the game are taken as new defaults.
    if type(previous.config) == 'table' and type(d.config) == 'table' then
      local config = {}
      for k, v in pairs(d.config) do
        if previous.config[k] ~= nil and type(previous.config[k]) == type(v) then v = previous.config[k] end
        config[k] = v
      end
      d.config = config
    end
  end
  refs = refs or {}
  code.visit(d, function(t, key, name, mode)
    local s = t[key]
    if handled[s] then return end
    local p = fs.parent(path) .. '/' .. name
    local text
    if mode == 'function' then
      local ok, value = pcall(data.function_expression, 'return ' .. s, p)
      if not ok or value ~= s then mode = 'expression' end
    end
    if mode == 'expression' then
      -- Native loaders also accept some legacy expressions that aren't a
      -- single expression; keep those inline rather than altering the bytes.
      local ok, result = pcall(code.file, s, mode, p)
      if not ok then return end
      text = result
    else
      if mode == 'chunk' then mode = nil end
      text = code.file(s, mode, p)
    end
    local stem = name:sub(1, -5)
    local n = 1
    while occupied[p] or writes[p] do
      n = n + 1
      name = stem .. '-' .. n .. '.lua'
      p = fs.parent(path) .. '/' .. name
    end
    local token = {}
    t[key], refs[token] = token, {name = name, mode = mode}
    stage(writes, p, text)
  end)
  stage(writes, path, repo.text(d, refs))
end

local function warnDependencies(d, found)
  local anchor = d.anchorFrameType == 'SELECTFRAME' and type(d.anchorFrameFrame) == 'string' and d.anchorFrameFrame
  if anchor and anchor ~= '' and (anchor:sub(1, 13) ~= 'ForeverAuras:' or not found[anchor:sub(14)]) then
    io.stderr:write(d.id .. ': inspect external frame/aura dependency ' .. anchor .. '\n')
  end
end

function M.import(source, displays, args)
  local rows, paths, enrolled = {}, {}, {}
  local function nativePath(d)
    if not paths[d.uid] then paths[d.uid] = (d.parent and nativePath(displays[d.parent]) .. '/' or '') .. d.id end
    return paths[d.uid]
  end
  for _, d in pairs(displays) do
    local existing = source.uids[d.uid]
    if not existing or existing.ref then
      rows[#rows + 1] = {key = d.uid, uid = d.uid, id = d.id, path = nativePath(d), label = nativePath(d), group = model.group(d)}
    end
  end
  table.sort(rows, function(a, b) return a.label == b.label and a.uid < b.uid or a.label < b.label end)
  local select, preview = repo.select(rows, args, true)
  local byUID = model.live(displays)
  local function enroll(d)
    local existing = source.uids[d.uid]
    if not existing or existing.ref then enrolled[d.uid] = d end
    for _, child in ipairs(d.controlledChildren or {}) do enroll(displays[child]) end
  end
  for uid in pairs(select) do enroll(byUID[uid]) end
  local writes, removes, dirs, locations, names = {}, {}, {}, {}, {}
  for _, e in ipairs(source.entries) do dirs[e.dir], names[e.data.id] = e.data.uid or e, e.data.uid or e end
  local function place(d)
    if locations[d.uid] then return locations[d.uid] end
    local e = source.uids[d.uid]
    if e and not (e.ref and enrolled[d.uid]) then
      assert(e.data.regionType == d.regionType, 'incompatible enrolled object: ' .. d.id)
      locations[d.uid] = e.dir
      return e.dir
    end
    local p = e and e.dir or ((d.parent and place(displays[d.parent]) or source.root) .. '/' .. repo.slug(d.id))
    assert(not dirs[p] or dirs[p] == d.uid, 'directory collision: ' .. p)
    assert(not names[d.id] or names[d.id] == d.uid, 'display name collision: ' .. d.id)
    if not e then
      for path in pairs(source.files) do
        assert(path:sub(1, #p + 1) ~= p .. '/', 'directory contains existing source: ' .. p)
      end
    end
    dirs[p], locations[d.uid], names[d.id] = d.uid, p, d.uid
    if enrolled[d.uid] then
      if e then
        assert(e.data.regionType == d.regionType, 'incompatible structural group: ' .. d.id)
        removes[e.path] = true
      end
      extract(d, p .. '/' .. managedFile(d), nil, nil, source.files, writes)
    else
      assert(model.group(d), d.id .. ': structural ancestor is not a group')
      stage(writes, p .. '/ref.lua', repo.text(repo.reference(d)))
    end
    return p
  end
  local found = {}
  for _, e in ipairs(source.entries) do found[e.data.id] = true end
  for _, d in pairs(enrolled) do found[d.id] = true end
  local order = data.keys(enrolled)
  table.sort(order, function(a, b)
    local x, y = nativePath(enrolled[a]), nativePath(enrolled[b])
    return x == y and a < b or x < y
  end)
  for _, uid in ipairs(order) do
    local d = enrolled[uid]
    io.stderr:write('Enroll ' .. nativePath(d) .. ' [' .. uid .. '] -> ' .. place(d) .. '\n')
    warnDependencies(d, found)
  end
  if not next(enrolled) then return 0 end
  if preview then
    io.stderr:write('Import these definitions? [y/N] '); io.stderr:flush()
    if io.read('*l') ~= 'y' then return 0 end
  end
  fs.commit(source.root, writes, removes)
  local n = 0; for _ in pairs(enrolled) do n = n + 1 end
  return n
end

function M.pull(source, displays, byUID)
  local routes, locations, visiting, new = {}, {}, {}, {}
  local function route(e, d)
    local key = e or d
    if routes[key] then return routes[key] end
    assert(not visiting[key], 'pull hierarchy cycle at ' .. (d or e.data).id)
    visiting[key] = true
    local parent
    if d and d.parent then
      local p = displays[d.parent]
      parent = route(source.uids[p.uid], p)
    elseif not d and e.parent then
      parent = route(e.parent, byUID[e.parent.data.uid])
    end
    local dir = (parent or source.root) .. '/' .. (e and (not d or e.data.id == d.id) and fs.base(e.dir) or repo.slug(d.id))
    assert(not locations[dir], 'pull directory collision: ' .. dir)
    locations[dir], routes[key], visiting[key] = key, dir, nil
    if not e then new[d] = dir end
    return dir
  end
  for _, e in ipairs(source.entries) do route(e, byUID[e.data.uid]) end
  local destinations, occupied, names, final = {}, {}, {}, {}
  local function definition(e, d, dir)
    local item = d or e.data
    assert(not names[item.id], 'pull display name collision: ' .. item.id)
    names[item.id], final[dir] = true, item
  end
  for _, e in ipairs(source.entries) do definition(e, byUID[e.data.uid], routes[e]) end
  for d, dir in pairs(new) do definition(nil, d, dir) end
  for dir, d in pairs(final) do
    local parent = fs.parent(dir)
    if parent ~= source.root then
      local p = final[parent]
      assert(p and model.group(p), dir .. ': pull parent is not a group')
      assert(p.regionType ~= 'dynamicgroup' or not model.group(d), dir .. ': a dynamic group cannot contain groups')
    end
  end
  for path in pairs(source.files) do
    local dir = fs.parent(path)
    while dir ~= source.root and not source.dirs[dir] do dir = fs.parent(dir) end
    local e = source.dirs[dir]
    local d = e and byUID[e.data.uid]
    local target = e and routes[e] .. path:sub(#dir + 1) or path
    if e and path == e.path and d and not e.ref then target = routes[e] .. '/' .. managedFile(d) end
    assert(not occupied[target], 'pull file collision: ' .. target)
    local p = fs.parent(target)
    while p ~= source.root and not final[p] do p = fs.parent(p) end
    assert(p == (e and routes[e] or source.root), 'pull directory would take unrelated file: ' .. target)
    destinations[path], occupied[target] = target, path
  end
  local writes, extracted, removes, updated, missing = {}, {}, {}, 0, 0
  for _, e in ipairs(source.entries) do
    local d = byUID[e.data.uid]
    if d then
      local path = destinations[e.path]
      if e.ref then
        assert(model.group(d), 'external reference is not a group: ' .. d.id)
        -- Keep extra locally documented ref fields, never copy live settings.
        local ref = {}
        for k, v in pairs(e.template) do ref[k] = v end
        ref.id, ref.regionType = d.id, d.regionType
        stage(extracted, path, repo.text(ref, e.refs))
      else
        extract(d, path, e.template, e.refs, occupied, extracted, function() return #bundle.dependencies(e) > 0 end, source.root)
        updated = updated + 1
      end
    elseif not e.ref then
      io.stderr:write('Missing on disk, retained: ' .. e.data.id .. '\n')
      missing = missing + 1
    end
  end
  for d, dir in pairs(new) do stage(extracted, dir .. '/ref.lua', repo.text(repo.reference(d))) end
  for old, target in pairs(destinations) do
    if target ~= old then
      removes[old] = true
      if not extracted[target] then stage(writes, target, data.read(old)) end
    end
  end
  for path, text in pairs(extracted) do writes[path] = text end
  -- Report against the files on disk; content is unchanged by a pure move.
  local from, lines, changed, moved = {}, {}, 0, 0
  for old, target in pairs(destinations) do from[target] = old end
  for _, e in ipairs(source.entries) do
    if routes[e] ~= e.dir and not (e.parent and routes[e.parent] ~= e.parent.dir) then
      moved = moved + 1
      lines[#lines + 1] = 'Moved ' .. e.dir .. ' -> ' .. routes[e]
    end
  end
  for _, path in ipairs(data.keys(writes)) do
    local old = from[path]
    if not (old and data.read(old) == writes[path]) then
      changed = changed + 1
      lines[#lines + 1] = (old and 'Updated ' or 'Created ') .. path
    end
  end
  if #lines > 0 then io.stderr:write(table.concat(lines, '\n') .. '\n') end
  fs.commit(source.root, writes, removes)
  return updated, missing, changed, moved
end

return M
