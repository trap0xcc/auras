return {
  actions = {
    finish = {},
    init = {
      custom = source("code/action-init.lua", "libs"),
      do_custom = true,
    },
    start = {},
  },
  alpha = 1,
  anchorFrameType = "SCREEN",
  anchorPoint = "CENTER",
  animation = {
    finish = {
      duration_type = "seconds",
      easeStrength = 3,
      easeType = "none",
      type = "none",
    },
    main = {
      duration_type = "seconds",
      easeStrength = 3,
      easeType = "none",
      type = "none",
    },
    start = {
      duration_type = "seconds",
      easeStrength = 3,
      easeType = "none",
      type = "none",
    },
  },
  authorOptions = {
    [1] = {
      fontSize = "large",
      text = "|cff69ccf0TrapAuras|r",
      type = "description",
      width = 2,
    },
    [2] = {
      fontSize = "small",
      text = version("|cff9d9d9d%s   by|r trap0xCC"),
      type = "description",
      width = 2,
    },
    [3] = {
      fontSize = "small",
      text = "|cff9d9d9dgithub.com/trap0xcc/auras|r",
      type = "description",
      width = 2,
    },
    [4] = {
      fontSize = "medium",
      text = "|cff9d9d9dSettings: the Trap button on the minimap, or a macro with /click TrapAurasSettings|r",
      type = "description",
      width = 2,
    },
  },
  conditions = {},
  config = {},
  desc = "The hiding switch, with nothing on screen: Ctrl+Shift+click an icon to hide it for a while, and the Trap button on the minimap brings everything back.",
  frameStrata = 1,
  height = 42,
  id = "General - Hiding",
  information = {},
  internalVersion = 91,
  load = {
    class = {
      multi = {},
    },
    size = {
      multi = {},
    },
    spec = {
      multi = {},
    },
    talent = {
      multi = {},
    },
  },
  regionType = "empty",
  selfPoint = "CENTER",
  triggers = {
    [1] = {
      trigger = {
        check = "event",
        custom = source("code/trigger-1/custom.lua", "function+libs"),
        custom_type = "stateupdate",
        debuffType = "HELPFUL",
        event = "Health",
        events = "PLAYER_ENTERING_WORLD PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED MODIFIER_STATE_CHANGED ZONE_CHANGED_NEW_AREA DADDYCHILL DADDYCHILL_TIME TRAP_CHILL TRAP_LIBRARY",
        names = {},
        spellIds = {},
        subeventPrefix = "SPELL",
        subeventSuffix = "_CAST_START",
        type = "custom",
        unit = "player",
      },
      untrigger = {},
    },
    activeTriggerMode = -10,
    disjunctive = "all",
  },
  uid = "UQYq1Orte5h",
  width = 52,
  xOffset = 0,
  yOffset = -253,
}
