local _, addon = ...
local model = type(addon) == 'table' and addon.model or require('companion.Model')
local M = {}
if type(addon) == 'table' then addon.reconcile = M end

local function copy(v, seen)
  local t = type(v)
  if t == 'number' then assert(v == v and math.abs(v) < math.huge, 'non-finite deployment value'); return v end
  if t == 'string' or t == 'boolean' or t == 'nil' then return v end
  assert(t == 'table', 'unsupported deployment value: ' .. t)
  seen = seen or {}
  assert(not seen[v] and getmetatable(v) == nil, 'shared, cyclic or non-plain deployment table')
  seen[v] = true
  local out = {}
  for k, value in pairs(v) do
    assert(type(k) ~= 'table', 'unsupported deployment table key')
    out[copy(k, seen)] = copy(value, seen)
  end
  return out
end

local function sorted(nodes)
  local out = {}
  for _, n in pairs(nodes) do out[#out + 1] = n end
  table.sort(out, function(a, b)
    local x, y = a.id:lower(), b.id:lower()
    if x ~= y then return x < y end
    return a.id < b.id
  end)
  return out
end

function M.plan(displays, raw, version)
  assert(type(raw) == 'table' and raw.format == model.format and raw.complete == true,
    'missing or invalid deployment (full desired set required)')
  assert(type(raw.id) == 'string' and #raw.id == 22 and model.uid(raw.id:sub(1, 11)) and model.uid(raw.id:sub(12)),
    'invalid deployment ID')
  assert(raw.interface == model.interface and type(raw.internal) == 'number' and raw.internal >= model.internal and type(raw.version) == 'string'
    and raw.version ~= '' and raw.version == version, 'incompatible ForeverAuras version (restage for this installation)')
  local byUID = model.live(displays)
  local nodes, desired, desiredNames, finalNames = {}, {}, {}, {}
  local collisions = {}
  local entries = copy(model.array(raw.entries, 'deployment entries'))
  for _, e in ipairs(entries) do
    assert(type(e) == 'table' and (e.ref == true or e.ref == false), 'invalid deployment entry')
    local d = e.data
    model.identity(d, 'deployment entry')
    model.definition(d, d.id)
    assert(d.internalVersion == nil or d.internalVersion <= raw.internal,
      d.id .. ': internalVersion ' .. tostring(d.internalVersion) .. ' is newer than the target client ' .. raw.internal)
    assert(not e.ref or model.group(d), d.id .. ': structural reference is not a group')
    assert(e.parent == nil or model.uid(e.parent), d.id .. ': invalid parent UID')
    assert(d.parent == nil and d.controlledChildren == nil and d._fa_sync == nil, d.id .. ': reserved deployment fields')
    if e.ref then
      for k in pairs(d) do assert(k == 'id' or k == 'uid' or k == 'regionType', d.id .. ': unexpected external group settings') end
    end
    assert(not desired[d.uid], 'duplicate desired UID: ' .. d.uid)
    assert(not desiredNames[d.id], 'duplicate desired name: ' .. d.id)
    desired[d.uid], desiredNames[d.id] = e, true
    local current = byUID[d.uid]
    assert(not current or current.regionType == d.regionType, d.id .. ': UID matches incompatible installed regionType ' .. (current and current.regionType or ''))
  end
  for uid, e in pairs(desired) do
    local p = e.parent and desired[e.parent]
    assert(not e.parent or p and model.group(p.data), e.data.id .. ': missing or invalid desired parent')
    assert(not p or p.data.regionType ~= 'dynamicgroup' or not model.group(e.data), e.data.id .. ': dynamic groups cannot contain groups')
  end
  model.acyclic(desired, function(e) return e.parent end)
  local removed = {}
  for uid, d in pairs(byUID) do
    if not desired[uid] and model.managed(d) then removed[uid] = d end
  end
  local function survivingParent(d)
    local p = d.parent and displays[d.parent]
    while p and removed[p.uid] do p = p.parent and displays[p.parent] end
    return p and p.uid
  end
  local function insert(uid, e, d)
    local replace = e and not e.ref
    local definition = e and e.data or d
    local useDesiredParent = replace or not d
    local parent
    if useDesiredParent then parent = e.parent else parent = survivingParent(d) end
    local id = (replace or not d) and definition.id or d.id
    if finalNames[id] then collisions[#collisions + 1] = id end
    finalNames[id] = uid
    nodes[uid] = {uid = uid, id = id, definition = definition, live = d, entry = e, managed = replace,
      parent = parent, children = {}, group = model.group(definition), hybrid = {}, reset = raw.resetConfig == true}
  end
  for uid, e in pairs(desired) do insert(uid, e, byUID[uid]) end
  for uid, d in pairs(byUID) do if not desired[uid] and not removed[uid] then insert(uid, nil, d) end end
  if #collisions > 0 then
    table.sort(collisions)
    error('installed name collision: ' .. table.concat(collisions, ', '), 0)
  end
  for _, n in pairs(nodes) do
    if n.parent then
      local p = nodes[n.parent]
      assert(p and p.group, n.id .. ': invalid final parent')
      assert(p.definition.regionType ~= 'dynamicgroup' or not n.group, n.id .. ': cannot reparent group into dynamic group')
    end
    local anchor = not n.managed and n.definition.anchorFrameType == 'SELECTFRAME' and n.definition.anchorFrameFrame
    if type(anchor) == 'string' and anchor:sub(1, 13) == 'ForeverAuras:' then
      local target = displays[anchor:sub(14)]
      local nextTarget = target and nodes[target.uid]
      assert(not nextTarget or nextTarget.id == target.id, n.id .. ': unmanaged anchor refers to a renamed aura')
    end
  end
  model.acyclic(nodes, function(n) return n.parent end)

  local ordered = sorted(nodes)
  for _, p in ipairs(ordered) do
    if p.group and p.live then
      local function retain(group)
        for _, id in ipairs(group.controlledChildren) do
          local d = displays[id]
          local n = nodes[d.uid]
          if n and n.parent == p.uid and not n.managed then
            p.children[#p.children + 1] = n.id
            if p.managed and group == p.live and type(group.sortHybridTable) == 'table' then
              p.hybrid[n.id] = group.sortHybridTable[id]
            end
          elseif removed[d.uid] and model.group(d) then retain(d) end
        end
      end
      retain(p.live)
    end
  end
  for _, n in ipairs(ordered) do
    if n.parent and not n.managed and not n.live then
      local p = nodes[n.parent]
      p.children[#p.children + 1] = n.id
    end
  end
  for _, n in ipairs(ordered) do
    if n.parent and n.managed then
      local p = nodes[n.parent]
      p.children[#p.children + 1] = n.id
      local choices = p.managed and p.definition.sortHybridTable
      if choices then p.hybrid[n.id] = choices[n.id] end
    end
  end

  local order, listed = {}, {}
  local function add(n)
    if listed[n.uid] then return end
    if n.parent then add(nodes[n.parent]) end
    listed[n.uid] = true
    order[#order + 1] = n
  end
  for _, n in ipairs(ordered) do add(n) end
  local deletes = {}
  local function delete(d)
    if not removed[d.uid] then return end
    for _, id in ipairs(d.controlledChildren or {}) do delete(displays[id]) end
    deletes[#deletes + 1] = d
    removed[d.uid] = nil
  end
  for _, d in pairs(byUID) do delete(d) end
  return {nodes = nodes, order = order, deletes = deletes, names = finalNames}
end

local function equal(a, b)
  if a == b then return true end
  if type(a) ~= 'table' or type(b) ~= 'table' then return false end
  for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function desiredData(n, parent)
  local d = copy(n.definition)
  d.internalVersion = d.internalVersion or model.internal
  d.parent = parent
  -- `config` in the repo is only the default: values already set in the game are kept
  -- (only for keys the repo still declares, and only if the type is unchanged)
  -- unless the deployment asks for a reset.
  if n.live and not n.reset and type(d.config) == 'table' and type(n.live.config) == 'table' then
    for k, default in pairs(d.config) do
      local live = n.live.config[k]
      if live ~= nil and type(live) == type(default) then d.config[k] = copy(live) end
    end
  end
  -- Values from the installer's own config.local.lua (not in the repo) come last and always win, over
  -- the defaults, over what is set in the game, and with a reset too.
  local override = n.entry and n.entry.override
  if type(override) == 'table' then
    d.config = type(d.config) == 'table' and d.config or {}
    local function merge(into, from)
      for k, v in pairs(from) do
        if type(v) == 'table' and type(into[k]) == 'table' then merge(into[k], v) else into[k] = copy(v) end
      end
    end
    merge(d.config, override)
  end
  -- What the aura remembers for this player (aura_env.saved, kept by ForeverAuras in
  -- information.saved) is not in the repo: keep the game's, unless the deployment asks for a reset.
  if n.live and not n.reset and type(n.live.information) == 'table' and n.live.information.saved ~= nil then
    d.information = type(d.information) == 'table' and d.information or {}
    d.information.saved = n.live.information.saved
  end
  if n.group then
    d.controlledChildren = n.live and n.live.controlledChildren or {}
    if d.sortHybridTable or next(n.hybrid) then d.sortHybridTable = copy(n.hybrid) end
  end
  if n.managed then d._fa_sync = {managed = true, uid = d.uid} end
  return d
end

function M.contentChanged(n)
  local d = n.live
  local expected = desiredData(n, d.parent)
  expected.id = d.id -- preview names and hierarchy separately
  return not equal(d, expected)
end

function M.changed(plan, n)
  local d = n.live
  if not d or d.id ~= n.id then return true end
  local parent = n.parent and plan.nodes[n.parent].id
  return d.parent ~= parent or (n.group and not equal(d.controlledChildren, n.children))
    or (n.managed and M.contentChanged(n)) or (n.entry and n.entry.ref and model.managed(d))
end

local function slot(parent, id)
  for i, child in ipairs(parent.controlledChildren) do if child == id then return i end end
end

local function unlink(parent, id)
  table.remove(parent.controlledChildren, assert(slot(parent, id), 'missing child link: ' .. id))
  if type(parent.sortHybridTable) == 'table' then parent.sortHybridTable[id] = nil end
end

-- Dirty contains in-memory runtime refreshes to finish on retry. It is not
-- persisted; on a reload ForeverAuras rebuilds its own runtime from saved data.
function M.apply(api, displays, plan, done, dirty)
  local get = api.GetData
  local function invoke(method, d, ...)
    local ok, err = pcall(api[method], d, ...)
    if not ok then error('ForeverAuras.' .. method .. ' (' .. d.id .. '): ' .. tostring(err), 0) end
  end
  local function add(d)
    local uid, id, parent = d.uid, d.id, d.parent
    dirty[uid] = true
    invoke('Add', d)
    assert(get(id) == d and d.uid == uid and d.id == id and d.parent == parent, 'ForeverAuras.Add did not accept ' .. id)
    dirty[uid] = nil
  end
  local function mark(id)
    if id then
      local d = assert(get(id), 'missing live parent: ' .. id)
      dirty[d.uid] = true
    end
  end
  local function rename(d, id)
    local uid, old = d.uid, d.id
    local parent = get(d.parent)
    mark(d.parent)
    local hybrid = parent and parent.sortHybridTable
    local flag = type(hybrid) == 'table' and hybrid[old]
    local ok, err = pcall(invoke, 'Rename', d, id)
    if not ok then
      -- Native Rename rewrites the parent's slot before moving the DB key.
      local actual = get(old) == d and old or (get(id) == d and id)
      if actual then
        local other = actual == old and id or old
        if parent and not slot(parent, actual) and slot(parent, other) then
          parent.controlledChildren[slot(parent, other)] = actual
          if type(hybrid) == 'table' then hybrid[other], hybrid[actual] = nil, flag end
        end
        for _, child in ipairs(d.controlledChildren or {}) do
          local c = get(child)
          if c and c.parent == other then c.parent = actual end
        end
        dirty[uid] = true
      end
      error(err, 0)
    end
    assert(get(id) == d and d.uid == uid and d.id == id and not get(old), 'ForeverAuras.Rename did not accept ' .. old)
    done('renamed', old .. ' -> ' .. id)
  end
  local function freeName(d)
    local id = 'AuraSync pending ' .. d.uid
    while get(id) or plan.names[id] do id = id .. '_' end
    rename(d, id)
  end
  -- Free blocked names first (including swaps and names of groups pending
  -- deletion). Only desired objects or verified owned tombstones are moved.
  for _, n in ipairs(plan.order) do
    if n.managed or not n.live then
      local occupying = get(n.id)
      if occupying and occupying.uid ~= n.uid then freeName(occupying) end
    end
  end
  for _, n in ipairs(plan.order) do
    if n.managed and n.live and n.live.id ~= n.id then rename(n.live, n.id) end
  end

  for _, n in ipairs(plan.order) do
    local current = n.live
    local parent = n.parent and plan.nodes[n.parent].id
    local d = (n.managed or not current) and desiredData(n, parent) or current
    if not current then
      -- As in the native creation path the parent must exist before Add.
      -- If Add throws after insertion, still complete the reciprocal link.
      d.parent = parent
      local ok, err = pcall(add, d)
      if parent and get(n.id) == d and d.parent == parent then
        table.insert(get(parent).controlledChildren, n.id)
        mark(parent)
      end
      if not ok then error(err, 0) end
      n.live = d
      done('created', d.id)
    else
      local oldParent = current.parent
      if parent ~= oldParent then
        if oldParent then unlink(get(oldParent), current.id); mark(oldParent) end
        if parent then table.insert(get(parent).controlledChildren, current.id); mark(parent) end
        current.parent = parent -- keep live graph consistent even if PreAdd rejects the replacement
        dirty[current.uid] = true
      end
      d.parent = parent
      if n.managed and not equal(d, current) then
        add(d)
        n.live = d
        done(model.managed(current) and 'updated' or 'adopted', d.id)
      elseif dirty[n.uid] and (not n.group or parent ~= oldParent) then
        add(current)
      end
      if parent ~= oldParent then done('reparented', d.id) end
      if n.entry and n.entry.ref and model.managed(current) then
        current._fa_sync = nil -- an explicit ref relinquishes ownership, never changes settings
        done('released', current.id)
      end
    end
  end

  for _, d in ipairs(plan.deletes) do
    assert(not d.controlledChildren or #d.controlledChildren == 0, 'refusing to delete non-empty group: ' .. d.id)
    local id = d.id
    local parent = get(d.parent)
    local i = parent and slot(parent, id)
    local hybrid = parent and parent.sortHybridTable
    local flag = type(hybrid) == 'table' and hybrid[id]
    mark(d.parent)
    local ok, err = pcall(invoke, 'Delete', d)
    if not ok then
      -- Native Delete unlinks the slot before deleting the display. If it
      -- threw in between, restore only that link so retry can revalidate.
      if get(id) == d and i and not slot(parent, id) then
        table.insert(parent.controlledChildren, i, id)
        if type(hybrid) == 'table' then hybrid[id] = flag end
      end
      error(err, 0)
    end
    assert(not get(id), 'ForeverAuras.Delete did not remove ' .. id)
    dirty[d.uid] = nil
    done('deleted', id)
  end
  for i = #plan.order, 1, -1 do
    local n = plan.order[i]
    local d = n.live
    if n.group then
      if not equal(d.controlledChildren, n.children) then
        d.controlledChildren = copy(n.children)
        mark(d.id)
      end
      if n.managed and (d.sortHybridTable or next(n.hybrid)) and not equal(d.sortHybridTable, n.hybrid) then
        d.sortHybridTable = copy(n.hybrid)
        mark(d.id)
      end
    end
    if dirty[n.uid] then add(d) end
  end
  model.live(displays)
  for _, n in ipairs(plan.order) do
    local d = get(n.id)
    assert(d and d.uid == n.uid and d.parent == (n.parent and plan.nodes[n.parent].id)
      and (not n.group or equal(d.controlledChildren, n.children)) and (not n.managed or model.managed(d)),
      'final state differs for ' .. n.id)
  end
end

return M
