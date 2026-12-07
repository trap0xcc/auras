-- Budgets, so growth is a decision and not an accident. Run `make size` for the table. Raise a number
-- here on purpose, with a reason in the commit.
--
-- EXPORT is the one that costs people something: the length of the string they copy and import. It is
-- compressed, and the auras repeat the same libraries, so it grows far slower than the built code
-- (ten new auras of 17K each added about 6K to it). TOTAL and LARGEST are the built code in the game's
-- memory: every aura carries its own copy of the libraries it uses.
--
-- LARGEST matters to the export too: the compression only looks back about 32K characters, so an aura
-- whose whole definition (code plus options) nears that size no longer finds the copy of the shared
-- libraries in the aura before it, and the string jumps by thousands of characters for a small change.
-- Keep the big auras well under it (compact their data) before raising this number.
local size = require('tools.size')
local source, modules = require('tools.repo').scan('auras'), require('tools.bundle').modules('.')
local result = size.measure(source, modules)
local EXPORT, TOTAL, LARGEST = 158000, 1215000, 26000

assert(result.built <= TOTAL, ('the built auras carry %d characters of code, over the budget of %d (see make size)'):format(result.built, TOTAL))
for _, row in ipairs(result.rows) do
  assert(row.built <= LARGEST, ('%s carries %d characters of code, over the budget of %d for one aura (see make size)'):format(row.id, row.built, LARGEST))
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
