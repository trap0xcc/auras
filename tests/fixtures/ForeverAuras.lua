ForeverAurasSaved = {
  dbVersion = 90,
  displays = {
    ["External Root"] = {id = "External Root", uid = "AAAAAAAAAAA", regionType = "group", controlledChildren = {"Managed Group", "Unrelated"}, unknown = {name = "keep"}},
    ["Managed Group"] = {id = "Managed Group", uid = "BBBBBBBBBBB", regionType = "dynamicgroup", parent = "External Root", controlledChildren = {"My Aura", "Sibling"}, customGrow = "function(positions) positions[1] = {0, 0} end"},
    ["My Aura"] = {
      id = "My Aura", uid = "CCCCCCCCCCC", regionType = "icon", parent = "Managed Group",
      actions = {init = {do_custom = true, custom = "aura_env.count = 0\n", customOnLoad = "aura_env.loaded = true"}},
      triggers = {
        [1] = {trigger = {type = "custom", custom = "function(...) return ... end", customIcon = "function() return 1 end"}, untrigger = {custom = "function() return true end"}},
        [3] = {trigger = {type = "custom", custom_type = "stateupdate", custom = "function(states) return true end", customVariables = "{ name = 'string' }\n-- comment"}},
        customTriggerLogic = "function(t) return t[1] end",
      },
      conditions = {{check = {checks = {{trigger = -1, variable = "customcheck", value = "function() return true end"}}}, changes = {{property = "customcode", value = {custom = "aura_env.called = true"}}, {property = "chat", value = {custom = "function() return 'hi' end"}}}}},
      unknown = {[3] = "a\000b\nc\\d", ["3"] = "not code", [false] = true, generic = "aura_env.any = true"},
    },
    ["Sibling"] = {id = "Sibling", uid = "DDDDDDDDDDD", regionType = "text", parent = "Managed Group", customText = "-- comment\nfunction() return 'hi' end"},
    ["Unrelated"] = {id = "Unrelated", uid = "EEEEEEEEEEE", regionType = "icon", parent = "External Root"},
  },
}
