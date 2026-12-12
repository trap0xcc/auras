-- shared:off-cooldown.lua with Cannibalize's fifth trigger, its list of damage-over-time effects
-- (active while none is on you): every trigger active but the second, the cooldown trigger.
return function(t)
  return t[1] and not t[2] and t[3] and t[4] and t[5]
end
