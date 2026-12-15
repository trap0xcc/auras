-- A stand-in for the game client: just enough API for kit modules to load and for tests to drive
-- events and clicks. It proves logic only; nothing here shows what the real client does. Projects
-- copy it in with the kit and add their own game state on top (M.game(G) takes a table to fill).
local M = {}

-- A widget that accepts any method: Get...Text answers "", Get... a number (or a widget for a
-- font string, texture, parent or frame), Is... and Has... false, and any other does nothing and
-- returns another widget, so the UI code can build its frames under test. Methods the tests
-- rely on are set on it.
function M.object(fields)
  local o = fields or {}
  return setmetatable(o, { __index = function(_, key)
    if type(key) ~= "string" or not key:match("^%u") then return nil end
    if key:match("^Get.*Text$") then return function() return "" end end
    if key:match("^Get") and not key:match("String$") and not key:match("Texture$") and not key:match("Parent$")
      and not key:match("Frame$") then
      return function() return 0 end
    end
    if key:match("^Is") or key:match("^Has") then return function() return false end end
    return function() return M.object() end
  end })
end

-- ForeverAuras answers these names with a function that does nothing and returns nothing (its
-- AuraEnvironment.lua), so kit code, which also runs in an aura, must not rely on them.
M.blocked = { "pcall", "xpcall", "setfenv", "getfenv", "loadstring", "securecall" }

-- A fresh game: its globals table (G, the code's _G) and helpers to drive it. `G` may come in with
-- a project's own state already on it.
function M.game(G)
  G = G or {}
  G.printed = {}
  local frames = {}

  setmetatable(G, { __index = _G })
  G._G = G

  for _, name in ipairs(M.blocked) do G[name] = function() end end

  function G.print(...)
    local parts = { ... }
    for i = 1, select("#", ...) do parts[i] = tostring(parts[i]) end
    G.printed[#G.printed + 1] = table.concat(parts, " ")
  end

  function G.CreateFrame(_, name, parent, template)
    local frame = M.object({ events = {}, scripts = {}, parent = parent })
    -- Templates' child frames that the code reaches for.
    if template and template:find("Scroll") then frame.ScrollBar = M.object() end
    if name then G[name] = frame end
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:UnregisterAllEvents() self.events = {} end
    function frame:SetScript(script, fn) self.scripts[script] = fn end
    function frame:GetScript(script) return self.scripts[script] end
    function frame:GetParent() return self.parent end
    frame.attributes = {}
    function frame:SetAttribute(key, value) self.attributes[key] = value end
    function frame:GetAttribute(key) return self.attributes[key] end
    function frame:SetText(text) self.text = text end
    function frame:GetText() return self.text end
    -- (`visible`, not `shown`: code keeps fields of its own on its frames, the settings window a
    -- `shown`.)
    function frame:SetShown(shown)
      local was = self:IsShown()
      self.visible = shown and true or false
      if was and not self.visible and self.scripts.OnHide then self.scripts.OnHide(self) end
      if not was and self.visible and self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function frame:Show() self:SetShown(true) end
    function frame:Hide() self:SetShown(false) end
    function frame:IsShown() return self.visible == true end
    function frame:IsVisible() return self:IsShown() and (not self.parent or not self.parent.IsVisible
      or self.parent == G.UIParent or self.parent:IsVisible()) end
    function frame:SetEnabled(on) self.disabled = not on end
    function frame:Enable() self.disabled = false end
    function frame:Disable() self.disabled = true end
    function frame:IsEnabled() return not self.disabled end
    function frame:SetChecked(on) self.checked = on and true or false end
    function frame:GetChecked() return self.checked == true end
    function frame:Click(mouse) G.press(self, "OnClick", mouse) end
    frames[#frames + 1] = frame
    return frame
  end

  G.cvars = {}
  function G.SetCVar(name, value) G.cvars[name] = tostring(value) end
  function G.GetCVarBool(name) return G.cvars[name] == "1" end

  -- Chat windows: none named until FCF_OpenNewWindow names one (or a test sets G.chatNames[i]);
  -- each records its groups, channels and lines.
  G.NUM_CHAT_WINDOWS = 10
  G.chatNames = {}
  function G.GetChatWindowInfo(i)
    local name = G.chatNames[i] or ""
    return name, 14, 0, 0, 0, 0, name ~= "", false, nil
  end
  function G.FCF_OpenNewWindow(name)
    for i = 3, G.NUM_CHAT_WINDOWS do
      if not G.chatNames[i] then
        G.chatNames[i] = name
        G["ChatFrame" .. i] = { groups = {}, channels = {}, lines = {}, id = i,
          AddMessage = function(self, text) self.lines[#self.lines + 1] = text end,
          GetID = function(self) return self.id end }
        return G["ChatFrame" .. i]
      end
    end
  end
  function G.ChatFrame_RemoveAllMessageGroups(frame) frame.groups = {} end
  function G.ChatFrame_AddMessageGroup(frame, group)
    frame.groups[#frame.groups + 1] = group
    frame.messageTypeList = frame.groups
  end
  function G.ChatFrame_AddChannel(frame, channel) frame.channels[#frame.channels + 1] = channel end

  G.SlashCmdList = {}
  G.UIParent = M.object({ GetWidth = function() return 1920 end, GetHeight = function() return 1080 end,
    GetEffectiveScale = function() return 1 end })
  G.GameFontHighlightSmall = M.object({ GetFont = function() return "font", 10 end })
  G.GameTooltip = M.object()
  G.UISpecialFrames = {}
  G.PlayerName = M.object({ GetText = function() return G.playerName end })
  G.playerName = "Test Player"
  G.UnitName = function() return (G.playerName:match("^(%S+)")) end
  G.UnitClass = function() return "Mage", "MAGE" end
  G.UnitRace = function() return "Troll", "Troll" end
  G.UnitLevel = function() return 40 end
  G.UnitFactionGroup = function() return "Horde" end
  G.combat = false
  G.InCombatLockdown = function() return G.combat end
  G.GetCursorPosition = function() return 0, 0 end
  G.GetPhysicalScreenSize = function() return 1920, 1080 end
  G.GetCurrentKeyBoardFocus = function() end
  G.keys = {} -- the modifier keys held: { control = true, shift = true, alt = true }
  G.IsControlKeyDown = function() return G.keys.control == true end
  G.IsShiftKeyDown = function() return G.keys.shift == true end
  G.IsAltKeyDown = function() return G.keys.alt == true end

  G.now = 0
  function G.GetTime() return G.now end
  function G.time() return 1700000000 + G.now end
  G.date = os.date
  G.tickers = {}
  G.C_Timer = { NewTicker = function(_, fn) G.tickers[#G.tickers + 1] = fn end, After = function(_, fn) fn() end }
  function G.tick() for _, fn in ipairs(G.tickers) do fn() end end
  G.hooks = {}
  function G.hooksecurefunc(name, fn) G.hooks[name] = fn end

  -- A press: as in the client, a disabled (greyed out) button takes none.
  G.pressing = false
  function G.press(frame, script, mouse)
    if frame.disabled and (script or "OnClick") == "OnClick" then return end
    G.pressing = true
    frame.scripts[script or "OnClick"](frame, mouse or "LeftButton")
    G.pressing = false
  end

  -- Send an event to every frame registered for it.
  function G.fire(event, ...)
    for _, frame in ipairs(frames) do
      if frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
  end

  -- The frames made so far, in order (for a test that looks for one without a name).
  function G.frames() return frames end

  return G
end

-- A project's brand module for tests (see README.md), `fields` over the made-up project's.
function M.brand(fields)
  local brand = { global = "Kit", title = "Kit", color = "|cff69ccf0", icon = "Interface\\Icons\\INV_Misc_QuestionMark",
    version = "develop" }
  for k, v in pairs(fields or {}) do brand[k] = v end
  return { name = "brand", dependencies = {}, init = function() return brand end }
end

-- A project's setting-list for tests: three settings and two profiles, unless `list` is given.
function M.settingList(list)
  if not list then
    list = { profiles = { "Default", "Quiet" }, notes = {} }
    list[1] = { key = "general.on", section = "General", group = "Main", name = "On", type = "toggle",
      default = function() return true end, desc = "On." }
    list[2] = { key = "general.mode", section = "General", group = "Main", name = "Mode", type = "choice",
      values = { "Quiet", "Normal" }, desc = "How loud.",
      default = function(who)
        if who.profile == "Quiet" then return "Quiet", "the Quiet profile's" end
        return "Normal"
      end }
    list[3] = { key = "look.scale", section = "Look", group = "Size", name = "Scale", type = "number", min = 0.5,
      max = 2, default = function(who) return who.level < 10 and 1.2 or 1, "your level" end, desc = "Size." }
  end
  return { name = "setting-list", dependencies = {}, init = function() return list end }
end

-- Kit modules `names` (files lib/<name>.lua, under `dir`, "." by default), loaded in game `G` as an
-- addon loads them: addon/shim.lua first, then each file, its first `return {` registering it.
-- `host` is the project's own modules ({ name = def }: its brand, its setting-list). Returns the
-- addon's table, whose `require` starts a module.
function M.kit(G, names, host, dir)
  dir = dir or "."
  local ns = {}
  local shim = assert(loadfile(dir .. "/addon/shim.lua"))
  setfenv(shim, G)
  shim("Kit", ns)
  for name, def in pairs(host or {}) do
    def.name = def.name or name
    ns.module(def)
  end
  for _, name in ipairs(names) do
    local chunk = assert(loadfile(dir .. "/lib/" .. name .. ".lua"))
    setfenv(chunk, G)
    ns.module(chunk())
  end
  return ns
end

return M
