-- Budgets, so growth is a decision and not an accident. Run `make size` for the table. Raise a number
-- here on purpose, with a reason in the commit.
--
-- EXPORT is the one that costs people something: the length of the string they copy and import. It is
-- compressed, so it grows far slower than the built code. TOTAL is the built code in the game's
-- memory. LIBRARY is Trap - Library, which carries every module once; LARGEST is any other aura,
-- whose code is its own plus a few lines that look the library up.
local size = require('tools.size')
local source, modules = require('tools.repo').scan('auras'), require('tools.bundle').modules('.')
local result = size.measure(source, modules)
local EXPORT, TOTAL, LIBRARY, LARGEST = 106000, 330000, 150000, 12000

assert(result.built <= TOTAL, ('the built auras carry %d characters of code, over the budget of %d (see make size)'):format(result.built, TOTAL))
for _, row in ipairs(result.rows) do
  local budget = row.id == 'Trap - Library' and LIBRARY or LARGEST
  assert(row.built <= budget, ('%s carries %d characters of code, over the budget of %d for it (see make size)'):format(row.id, row.built, budget))
end
for _, row in ipairs(size.exports(source, modules)) do
  assert(row.size <= EXPORT, ('the export string of %s is %d characters, over the budget of %d (see make size)'):format(row.id, row.size, EXPORT))
end
-- Every aura and group is committed with its UID. An install assigns a missing one, but then on
-- whoever installs first, who has to commit it back; and a release cannot be built without them.
for _, e in ipairs(source.entries) do
  assert(e.ref or e.data.uid, e.path .. ': no UID yet; run `make uids` and commit the result')
end
print('size budget tests passed')
