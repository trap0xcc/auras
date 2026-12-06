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
          default = "I know some of these words.\
Ah yes, %s. I comprehend every part of this and am not just staring at it.\
Please hold while I read the terms and conditions of %s.\
If I understand this scroll correctly, I understand nothing.\
This scroll says 'do not read aloud'. Oops.\
%s, now with 20 percent fewer words I recognise.\
Just skimming %s. I'm sure there's no fine print.\
Let me check this against my notes. Which I do not have.\
Page one is the table of contents. This is going well.\
I studied for this exam by not studying. Behold: %s.\
%s is some arcane shit!\
Aha! Words! I know some of those!\
This handwriting is worse than a gnome's.\
Reading is fundamental. Comprehending is optional.\
Is it supposed to glow like that? Anyway, %s.\
Seven pages of footnotes. Naturally.\
I'm not sure I'm allowed to comprehend this much.\
Is %s on the exam? It's always on the exam.\
Chapter one of %s: abandon all hope of understanding.\
I can't decipher this, I'll just give it to Claude.\
This scrollslop was written by a clanker. I can tell.\
Gotta scrollmax.",
          desc = "What Comprehend Scroll may say, one quip per line (up to 110 characters). %s becomes the scroll's name. Change, delete or add lines; with none it stays quiet.",
          key = "comprehendLines",
          multiline = true,
          name = "Comprehend quips",
          type = "input",
          useDesc = true,
          width = 2,
        },
        [3] = {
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
  conditions = {
    [1] = {
      changes = {
        [1] = {
          property = "color",
          value = {1, 0, 0.02745098061859608, 1},
        },
      },
      check = {
        value = 1,
        variable = "show",
      },
    },
  },
  config = {
    shenanigans = {
      comprehendLines = "I know some of these words.\
Ah yes, %s. I comprehend every part of this and am not just staring at it.\
Please hold while I read the terms and conditions of %s.\
If I understand this scroll correctly, I understand nothing.\
This scroll says 'do not read aloud'. Oops.\
%s, now with 20 percent fewer words I recognise.\
Just skimming %s. I'm sure there's no fine print.\
Let me check this against my notes. Which I do not have.\
Page one is the table of contents. This is going well.\
I studied for this exam by not studying. Behold: %s.\
%s is some arcane shit!\
Aha! Words! I know some of those!\
This handwriting is worse than a gnome's.\
Reading is fundamental. Comprehending is optional.\
Is it supposed to glow like that? Anyway, %s.\
Seven pages of footnotes. Naturally.\
I'm not sure I'm allowed to comprehend this much.\
Is %s on the exam? It's always on the exam.\
Chapter one of %s: abandon all hope of understanding.\
I can't decipher this, I'll just give it to Claude.\
This scrollslop was written by a clanker. I can tell.\
Gotta scrollmax.",
      quipGap = 3,
    },
  },
  cooldown = true,
  cooldownEdge = false,
  cooldownSwipe = true,
  cooldownTextDisabled = false,
  desaturate = false,
  desc = "Scrolls to comprehend; click for the next.",
  displayIcon = "237446",
  frameStrata = 1,
  height = 42,
  icon = true,
  iconSource = -1,
  id = "Mage - Comprehend Scrolls",
  information = {},
  internalVersion = 91,
  inverse = false,
  keepAspectRatio = true,
  load = {
    class = {
      multi = {},
      single = "MAGE",
    },
    class_and_spec = {
      single = 1482,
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
    use_alive = true,
    use_class = true,
    use_class_and_spec = true,
    use_combat = false,
    use_never = false,
  },
  preferToUpdate = false,
  progressSource = {-1, ""},
  regionType = "icon",
  selfPoint = "CENTER",
  subRegions = {
    [1] = {
      type = "subbackground",
    },
    [2] = {
      anchorXOffset = 0,
      anchorYOffset = 0,
      anchor_point = "INNER_BOTTOMRIGHT",
      rotateText = "NONE",
      text_alpha = 1,
      text_automaticWidth = "Auto",
      text_color = {1, 1, 1, 1},
      text_fixedWidth = 64,
      text_font = "Friz Quadrata TT",
      text_fontSize = 10,
      text_fontType = "OUTLINE",
      text_justify = "CENTER",
      text_selfPoint = "AUTO",
      text_shadowColor = {0, 0, 0, 1},
      text_shadowXOffset = 0,
      text_shadowYOffset = 0,
      text_text = "%stacks\\n()",
      text_text_format_s_format = "none",
      text_text_format_stacks_format = "none",
      text_visible = false,
      text_wordWrap = "WordWrap",
      type = "subtext",
    },
    [3] = {
      border_alpha = 1,
      border_color = {0, 0, 0, 1},
      border_edge = "Square Full White",
      border_offset = 1,
      border_ppscale = true,
      border_size = 2,
      border_visible = true,
      type = "subborder",
    },
  },
  tocversion = 11509,
  triggers = {
    [1] = {
      trigger = {
        custom = source("code/trigger-1/custom.lua", "function+libs"),
        custom_hide = "custom",
        custom_type = "status",
        debuffType = "HELPFUL",
        event = "Health",
        events = "BAG_UPDATE_DELAYED PLAYER_ENTERING_WORLD GET_ITEM_INFO_RECEIVED PLAYER_REGEN_ENABLED",
        names = {},
        spellIds = {},
        subeventPrefix = "SPELL",
        subeventSuffix = "_CAST_START",
        type = "custom",
        unit = "player",
      },
      untrigger = {
        custom = source("code/trigger-1/untrigger.lua", "function"),
      },
    },
    [2] = {
      trigger = {
        debuffType = "HELPFUL",
        event = "Conditions",
        type = "unit",
        unit = "player",
        use_incombat = false,
      },
      untrigger = {},
    },
    [3] = {
      trigger = {
        check = "event",
        custom = source("shared:not-chilling.lua", "function"),
        custom_hide = "timed",
        custom_type = "status",
        debuffType = "HELPFUL",
        events = "TRAP_CHILL",
        type = "custom",
        unit = "player",
      },
      untrigger = {},
    },
    activeTriggerMode = -10,
    disjunctive = "all",
  },
  uid = "Aos3xb5Gcid",
  useAdjustededMax = false,
  useAdjustededMin = false,
  useCooldownModRate = true,
  useTooltip = true,
  width = 52,
  xOffset = 0,
  yOffset = 0,
  zoom = 0.2,
}
