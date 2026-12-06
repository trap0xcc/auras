-- Pure data rules used by both the host and the game addon.
local _, addon = ...
-- internal: oldest reviewed ForeverAuras DB version. Newer clients are accepted;
-- each deployment records the exact version of the client it was staged for.
local M = {interface = 16001, internal = 90, format = 1}
M.regionTypes = {group = true, dynamicgroup = true, empty = true, stopmotion = true, model = true,
  texture = true, icon = true, progresstexture = true, text = true, aurabar = true, fallback = true}
if type(addon) == 'table' then addon.model = M end

function M.uid(s)
  return type(s) == 'string' and #s == 11 and s:match('^[A-Za-z0-9()]+$') ~= nil
end
function M.group(d) return d.regionType == 'group' or d.regionType == 'dynamicgroup' end
function M.managed(d)
  if type(d) ~= 'table' then return false end
  local m = d._fa_sync
  return M.uid(d.uid) and type(m) == 'table' and m.managed == true and m.uid == d.uid
end

function M.identity(d, where, uidOptional)
  assert(type(d) == 'table', where .. ': expected table')
  assert(type(d.id) == 'string' and d.id ~= '' and not d.id:find('%z'), where .. ': invalid id')
  assert(type(d.regionType) == 'string' and d.regionType ~= '', where .. ': invalid regionType')
  assert((uidOptional and d.uid == nil) or M.uid(d.uid), where .. ': invalid UID')
end

function M.definition(d, where)
  assert(M.regionTypes[d.regionType], where .. ': unsupported regionType: ' .. d.regionType)
  local iv = d.internalVersion
  -- Shape only: source keeps whatever version the game stamped. The install
  -- plan separately refuses definitions newer than the supported client.
  assert(iv == nil or type(iv) == 'number' and iv % 1 == 0 and iv >= 0,
    where .. ': invalid internalVersion')
  for _, key in ipairs({'triggers', 'conditions', 'actions', 'animation', 'load', 'information', 'sortHybridTable'}) do
    assert(d[key] == nil or type(d[key]) == 'table', where .. ': expected table in ' .. key)
  end
  for k, e in pairs(d.triggers or {}) do
    if type(k) == 'number' and k > 0 and k % 1 == 0 then
      assert(type(e) == 'table' and type(e.trigger) == 'table' and (e.untrigger == nil or type(e.untrigger) == 'table'),
        where .. ': invalid trigger at index ' .. k)
    end
  end
end

function M.array(t, where)
  assert(type(t) == 'table', where .. ': expected array')
  local n = #t
  for k in pairs(t) do
    assert(type(k) == 'number' and k % 1 == 0 and k >= 1 and k <= n, where .. ': not an array')
  end
  for i = 1, n do assert(t[i] ~= nil, where .. ': sparse array') end
  return t
end

function M.acyclic(nodes, parent)
  local state = {}
  local function visit(id)
    if state[id] == 2 then return end
    assert(not state[id], 'group hierarchy cycle at ' .. id)
    state[id] = 1
    local p = parent(nodes[id])
    if p then visit(p) end
    state[id] = 2
  end
  for id in pairs(nodes) do visit(id) end
end

function M.live(displays)
  assert(type(displays) == 'table', 'missing ForeverAurasSaved.displays')
  local byUID, children = {}, {}
  for id, d in pairs(displays) do
    assert(type(id) == 'string', 'invalid display map key')
    M.identity(d, id)
    assert(d.id == id, 'display map key disagrees with id: ' .. id)
    assert(not byUID[d.uid], 'duplicate installed UID: ' .. d.uid)
    byUID[d.uid] = d
    if M.group(d) then
      for _, child in ipairs(M.array(d.controlledChildren, id .. '.controlledChildren')) do
        assert(type(child) == 'string' and displays[child] and displays[child].parent == id,
          id .. ': inconsistent child ' .. tostring(child))
        assert(not children[child], 'duplicate child: ' .. child)
        children[child] = id
      end
    else
      assert(d.controlledChildren == nil, id .. ': non-group has controlledChildren')
    end
  end
  for id, d in pairs(displays) do
    assert(d.parent == children[id], id .. ': missing or inconsistent parent')
    assert(not d.parent or displays[d.parent].regionType ~= 'dynamicgroup' or not M.group(d),
      id .. ': a dynamic group cannot contain groups')
  end
  M.acyclic(displays, function(d) return d.parent end)
  return byUID
end

return M
