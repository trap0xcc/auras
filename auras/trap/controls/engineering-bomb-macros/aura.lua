return {
  actions = {
    finish = {},
    init = {
      custom = source("code/action-init.lua", "libs"),
      do_custom = true,
    },
    start = {},
  },
  adjustedMax = "",
  adjustedMin = "",
  alpha = 0,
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
      text = " ",
      type = "description",
      width = 2,
    },
    [5] = {
      collapse = false,
      desc = "Chatter and other nonsense.",
      groupType = "simple",
      key = "shenanigans",
      limitType = "none",
      name = "Shenanigans",
      size = 10,
      subOptions = {
        [1] = {
          default = 3,
          desc = "Say a quip about once every this many clicks (it varies a little). 1 is every click; 0 turns quips off.",
          key = "quipGap",
          max = 10,
          min = 0,
          name = "Quip every N clicks",
          step = 1,
          type = "number",
          useDesc = true,
          width = 1,
        },
        [2] = {
          default = "Fire in the hole!\
Bombs away!\
Take cover!\
Incoming!\
Everybody down!\
Heads up!\
Clear the blast radius!\
Throwing %s, take cover!\
%s incoming!\
Cover your ears!",
          desc = "What the bomb macro may say, one quip per line (up to 110 characters). %s becomes the bomb's name. Change, delete or add lines; with none it stays quiet.",
          key = "bombLines",
          multiline = true,
          name = "Bomb quips",
          type = "input",
          useDesc = true,
          width = 2,
        },
        [3] = {
          default = "Hit this instead of me, please.\
%s has volunteered as tribute.\
Look, a distraction!\
Made him myself. He has my eyes.\
Everyone loves %s. Mobs especially.\
Professional decoy, amateur conversationalist.",
          desc = "What the target dummy macro may say, one quip per line (up to 110 characters). %s becomes the dummy's name. Change, delete or add lines; with none it stays quiet.",
          key = "dummyLines",
          multiline = true,
          name = "Target dummy quips",
          type = "input",
          useDesc = true,
          width = 2,
        },
        [4] = {
          fontSize = "medium",
          text = " ",
          type = "description",
          width = 2,
        },
      },
      type = "group",
      useCollapse = true,
      useDesc = true,
      width = 2,
    },
  },
  color = {1, 1, 1, 1},
  conditions = {},
  config = {
    shenanigans = {
      bombLines = "Fire in the hole!\
Bombs away!\
Take cover!\
Incoming!\
Everybody down!\
Heads up!\
Clear the blast radius!\
Throwing %s, take cover!\
%s incoming!\
Cover your ears!",
      dummyLines = "Hit this instead of me, please.\
%s has volunteered as tribute.\
Look, a distraction!\
Made him myself. He has my eyes.\
Everyone loves %s. Mobs especially.\
Professional decoy, amateur conversationalist.",
      quipGap = 3,
    },
  },
  cooldown = true,
  cooldownEdge = false,
  cooldownSwipe = true,
  cooldownTextDisabled = true,
  desaturate = false,
  desc = "Makes the buttons the bomb and target dummy bar macros click: the best of each you carry and can use, with a quip now and then. The macro line is in the README.",
  displayIcon = 133716,
  frameStrata = 1,
  height = 1,
  icon = true,
  iconSource = -1,
  id = "Engineering - Bomb Macros",
  information = {},
  internalVersion = 91,
  inverse = false,
  keepAspectRatio = true,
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
  progressSource = {-1, ""},
  regionType = "icon",
  selfPoint = "CENTER",
  subRegions = {
    [1] = {
      type = "subbackground",
    },
  },
  triggers = {
    [1] = {
      trigger = {
        check = "event",
        custom = source("shared:not-chilling.lua", "function"),
        custom_hide = "timed",
        custom_type = "status",
        debuffType = "HELPFUL",
        event = "Health",
        events = "TRAP_CHILL",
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
  uid = "h)p3jbMDrvA",
  useAdjustededMax = false,
  useAdjustededMin = false,
  useCooldownModRate = true,
  width = 1,
  xOffset = 0,
  yOffset = 0,
  zoom = 0.2,
}
