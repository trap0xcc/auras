-- A Combat spell icon's trigger combination: every trigger active but the second, the game's
-- cooldown trigger, which is active only while more than 1.5 seconds of a cooldown remain. So the
-- icon stays through the global cooldown and a wand shot, which ForeverAuras on WoW Forever counts
-- as cooldowns (see "The global cooldown" in docs/architecture.md).
return function(t)
  return t[1] and not t[2] and t[3] and t[4]
end
