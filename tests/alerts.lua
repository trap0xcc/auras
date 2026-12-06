-- A secure button cannot move in combat, so an icon that carries one and works in combat must
-- never be moved by a dynamic group (it would slide away from its button, and the button could
-- end up under a neighbour). Such auras must sit in a regular group with fixed positions.
-- Auras that only load out of combat are never re-laid-out in a fight and are not restricted.
local repo = require('tools.repo')
local bundle = require('tools.bundle')

local checked = 0
for _, e in ipairs(repo.scan('auras').entries) do
  if not e.ref then
    local uses = false
    for _, dep in ipairs(bundle.dependencies(e)) do if dep == 'secure-button' then uses = true end end
    local outOfCombatOnly = e.data.load and e.data.load.use_combat == false
    if uses and not outOfCombatOnly then
      checked = checked + 1
      assert(e.parent and e.parent.data.regionType == 'group',
        e.data.id .. ': a combat-capable button must live in a regular group, not a dynamic one')
    end
  end
end
assert(checked >= 2, 'expected Evocate and Cannibalize to be checked, saw ' .. checked)
print('combat button placement tests passed')
