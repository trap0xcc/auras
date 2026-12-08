local data = require('tools.data')
local fs = require('tools.fs')
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local model = require('companion.Model')
local serialize = require('vendor.LibSerialize.LibSerialize')
local deflate = require('vendor.LibDeflate.LibDeflate')
local M = {}

-- LibSerialize writes a table's fields in `pairs` order, which for the same contents can differ
-- from one run to the next. A copy built with its keys inserted in sorted order makes the export
-- string the same every time for the same source.
local function sorted(value)
  if type(value) ~= 'table' then return value end
  local copy = {}
  for _, k in ipairs(data.keys(value)) do copy[k] = sorted(value[k]) end
  return copy
end

function M.encode(envelope)
  local wire = serialize:SerializeEx({errorOnUnserializableType = true}, sorted(envelope))
  return '!WA:2!' .. deflate:EncodeForPrint(deflate:CompressDeflate(wire, {level = 9}))
end

function M.decode(s)
  local encoded = assert(s:match('^!WA:2!(.+)$'), 'not a version 2 export')
  local compressed = assert(deflate:DecodeForPrint(encoded), 'invalid printable encoding')
  local wire = assert(deflate:DecompressDeflate(compressed), 'invalid deflate stream')
  local ok, value = serialize:Deserialize(wire)
  assert(ok, value)
  return value
end

local function filter(d, version)
  if version < 2000 then d.controlledChildren, d.parent = nil, nil end
  for _, key in ipairs({'authorMode', 'skipWagoUpdate', 'ignoreWagoUpdate', 'preferToUpdate', '_fa_sync'}) do d[key] = nil end
  if type(d.information) == 'table' then d.information.saved = nil end
  for _, entry in ipairs(d.triggers or {}) do
    local t = entry.trigger
    if t and t.type ~= 'custom' then
      for _, key in ipairs({'custom', 'customDuration', 'customName', 'customIcon', 'customTexture', 'customStacks'}) do t[key] = nil end
      if entry.untrigger then entry.untrigger.custom = nil end
    end
  end
  d.tocversion = model.interface
  d.internalVersion = d.internalVersion or model.internal
  return d
end

function M.envelope(source, root, modules)
  assert(not root.ref, 'structural groups cannot be exported')
  local children, nested = {}, false
  for _, e in ipairs(source.entries) do
    if not e.ref and e ~= root and e.dir:sub(1, #root.dir + 1) == root.dir .. '/' then
      assert(not e.parent.ref, e.path .. ': export separately or enroll its structural parent')
      assert(e.parent == root or e.parent.dir:sub(1, #root.dir + 1) == root.dir .. '/', 'invalid export ancestry')
      children[e.parent] = children[e.parent] or {}
      table.insert(children[e.parent], e)
      nested = nested or model.group(e.data)
    end
  end
  local version = nested and 2000 or 1421
  for _, list in pairs(children) do
    table.sort(list, function(a, b)
      local x, y = a.data.id:lower(), b.data.id:lower()
      return x == y and a.data.id < b.data.id or x < y
    end)
  end
  local envelope = {m = 'd', v = version, s = 'Dev'} -- pinned checkout's TOC version
  if model.group(root.data) then envelope.c = {} end
  local function visit(e)
    local d = bundle.build(e, modules, false, true)
    assert(d.uid, e.path .. ': missing UID; run make install for a compatible target to assign one')
    if model.group(d) then
      d.controlledChildren = {}
      local hybrid = d.sortHybridTable and {}
      for _, c in ipairs(children[e] or {}) do
        local id = c.data.id
        d.controlledChildren[#d.controlledChildren + 1] = id
        if hybrid then hybrid[id] = d.sortHybridTable[id] end
      end
      d.sortHybridTable = hybrid
    end
    if e ~= root then d.parent = e.parent.data.id end
    d = filter(d, version)
    data.serialize(d)
    if e == root then envelope.d = d else envelope.c[#envelope.c + 1] = d end
    for _, c in ipairs(children[e] or {}) do visit(c) end
  end
  visit(root)
  return envelope
end

-- Selectors for everything: the UID of each top-level definition that is ours (not a reference to
-- a group that only exists in the game).
function M.roots(source)
  local out = {}
  for _, e in ipairs(source.entries) do
    if not e.ref and not e.parent then
      assert(e.data.uid, e.path .. ': missing UID; run make install for a compatible target to assign one')
      out[#out + 1] = 'uid:' .. e.data.uid
    end
  end
  assert(#out > 0, 'nothing to export')
  return out
end

function M.export(source, modules, selectors, stdout, directory)
  local rows = {}
  for _, e in ipairs(source.entries) do
    if not e.ref then
      local path = e.dir:sub(#source.root + 2)
      rows[#rows + 1] = {key = e, uid = e.data.uid, id = e.data.id, path = path, label = path .. ' — ' .. e.data.id, group = model.group(e.data)}
    end
  end
  local selection = repo.select(rows, selectors)
  local outputs = {}
  for _, row in ipairs(rows) do
    if selection[row.key] then
      outputs[#outputs + 1] = {row = row, text = M.encode(M.envelope(source, row.key, modules))}
    end
  end
  if stdout then
    assert(#outputs == 1, 'STDOUT=1 requires exactly one selection')
    io.write(outputs[1].text .. '\n')
  else
    if #outputs == 0 then return end
    fs.mkdir(directory)
    local writes = {}
    for _, o in ipairs(outputs) do
      local file = directory .. '/' .. repo.slug(o.row.id) .. '-' .. o.row.uid .. '.txt'
      writes[file] = o.text .. '\n'
    end
    fs.commit(directory, writes)
    for _, path in ipairs(data.keys(writes)) do io.stderr:write('Exported ' .. path .. '\n') end
  end
end
return M
