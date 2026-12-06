-- How big the built auras are: the code of each aura as it is exported (release, clean), and the
-- export string of each top-level group. `make size` prints the table; tests/size.lua holds the budget.
local repo = require('tools.repo')
local bundle = require('tools.bundle')
local code = require('tools.code')
local M = {}

-- { rows = { {id, built, authored, fields} ... } (largest first), built = total, authored = total }
function M.measure(source, modules)
  local rows, built, authored = {}, 0, 0
  for _, e in ipairs(source.entries) do
    if not e.ref then
      local d = bundle.build(e, modules, false, true)
      local row = {id = e.data.id, built = 0, authored = 0, fields = 0}
      code.visit(d, function(t, k) row.built = row.built + #t[k]; row.fields = row.fields + 1 end)
      code.visit(repo.clean(e.data), function(t, k) row.authored = row.authored + #t[k] end)
      rows[#rows + 1] = row
      built, authored = built + row.built, authored + row.authored
    end
  end
  table.sort(rows, function(a, b) return a.built == b.built and a.id < b.id or a.built > b.built end)
  return {rows = rows, built = built, authored = authored}
end

-- { {id, size} ... }: the length of the export string of each top-level group, which is what people
-- actually copy and import. An aura that has not been installed yet has no UID, and an export needs
-- one: it is measured with a stand-in of the same length (nothing changes on disk).
function M.exports(source, modules)
  local export = require('tools.export')
  local n, out, stood = 0, {}, {}
  for _, e in ipairs(source.entries) do
    if not e.ref and not e.data.uid then
      n = n + 1
      e.data.uid = ('new%08d'):format(n)
      stood[#stood + 1] = e
    end
  end
  for _, e in ipairs(source.entries) do
    if not e.ref and not e.parent then
      out[#out + 1] = {id = e.data.id, size = #export.encode(export.envelope(source, e, modules))}
    end
  end
  for _, e in ipairs(stood) do e.data.uid = nil end
  return out
end

function M.report(source, modules, write)
  local result = M.measure(source, modules)
  write(('%8s %8s %6s  %s\n'):format('built', 'authored', 'fields', 'aura'))
  for _, row in ipairs(result.rows) do
    if row.built > 0 then write(('%8d %8d %6d  %s\n'):format(row.built, row.authored, row.fields, row.id)) end
  end
  write(('%8d %8d         total characters of code in %d auras\n'):format(result.built, result.authored, #result.rows))
  for _, row in ipairs(M.exports(source, modules)) do
    write(('%8d                  characters in the export string of %s\n'):format(row.size, row.id))
  end
end

return M
