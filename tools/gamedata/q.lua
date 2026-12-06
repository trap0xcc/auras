-- Look things up in WoW Forever game data tables (developer aid; nothing in the build uses this).
--
-- The tables are CSV exports of the client's DB2 files for one build, from wago.tools (choose the
-- `wowf` product and the build, e.g. 1.60.1.71139): Item, ItemSparse, ItemEffect, ItemXItemEffect,
-- SpellName, SpellEffect, SpellMisc, SpellDuration. Put them in one directory and name it in GAMEDATA.
--
--     make gamedata GAMEDATA=~/wago Q=2,3     every elixir (2) and flask (3), with its buff
--
-- Consumable subclasses: 1 potion, 2 elixir, 3 flask, 4 scroll, 5 food, 6 item enhancement,
-- 7 bandage, 8 other. Each line: item id | name | required level | subclass | cooldown category |
-- spell and effects. Other scripts load this file for the tables (see consumable-lines.lua).
local M = {}
local dir = (os.getenv('GAMEDATA') or '.'):gsub('/$', '') .. '/'

-- Every record of a CSV file as a table keyed by column name. Fields may be quoted, hold commas
-- and line breaks, and double a quote to mean one.
local function rows(name)
  local handle = assert(io.open(dir .. name .. '.csv', 'rb'), 'missing ' .. dir .. name .. '.csv (set GAMEDATA)')
  local s = handle:read('*a')
  handle:close()
  local pos, len = 1, #s
  local function record()
    if pos > len then return nil end
    local fields = {}
    while true do
      if s:sub(pos, pos) == '"' then
        local parts = {}
        pos = pos + 1
        while true do
          local quote = assert(s:find('"', pos, true), name .. ': unterminated quote')
          parts[#parts + 1] = s:sub(pos, quote - 1)
          if s:sub(quote + 1, quote + 1) == '"' then
            parts[#parts + 1] = '"'
            pos = quote + 2
          else
            pos = quote + 1
            break
          end
        end
        fields[#fields + 1] = table.concat(parts)
      else
        local stop = s:find('[,\r\n]', pos) or len + 1
        fields[#fields + 1] = s:sub(pos, stop - 1)
        pos = stop
      end
      if s:sub(pos, pos) == ',' then
        pos = pos + 1
      else
        if s:sub(pos, pos) == '\r' then pos = pos + 1 end
        if s:sub(pos, pos) == '\n' then pos = pos + 1 end
        return fields
      end
    end
  end
  local header = record()
  return function()
    local fields = record()
    if not fields then return nil end
    local row = {}
    for i, column in ipairs(header) do row[column] = fields[i] end
    return row
  end
end

local function by(name, key)
  local out = {}
  for row in rows(name) do out[row[key]] = row end
  return out
end

M.item = by('Item', 'ID')
M.sparse = by('ItemSparse', 'ID')
local effects = by('ItemEffect', 'ID')
M.x = {}                                   -- item id -> its item effects
for row in rows('ItemXItemEffect') do
  M.x[row.ItemID] = M.x[row.ItemID] or {}
  table.insert(M.x[row.ItemID], effects[row.ItemEffectID])
end
M.names = {}
for row in rows('SpellName') do M.names[row.ID] = row.Name_lang end
M.eff = {}                                 -- spell id -> its effects
for row in rows('SpellEffect') do
  M.eff[row.SpellID] = M.eff[row.SpellID] or {}
  table.insert(M.eff[row.SpellID], row)
end
M.misc = by('SpellMisc', 'SpellID')
M.dur = by('SpellDuration', 'ID')

-- "Name [seconds] E<effect>/A<aura> bp=<amount> m0=<misc> m1=<misc>; ..."
function M.spell_desc(spell)
  local list = {}
  for _, e in ipairs(M.eff[spell] or {}) do list[#list + 1] = e end
  table.sort(list, function(a, b) return tonumber(a.EffectIndex) < tonumber(b.EffectIndex) end)
  local out = {}
  for _, e in ipairs(list) do
    out[#out + 1] = ('E%s/A%s bp=%s m0=%s m1=%s'):format(e.Effect, e.EffectAura, e.EffectBasePointsF, e.EffectMiscValue_0, e.EffectMiscValue_1)
  end
  local misc, seconds = M.misc[spell], ''
  if misc and M.dur[misc.DurationIndex] then
    seconds = math.floor(tonumber(M.dur[misc.DurationIndex].Duration) / 1000) .. 's'
  end
  return (M.names[spell] or '?') .. ' [' .. seconds .. '] ' .. table.concat(out, '; ')
end

-- Run directly: list the consumables of the subclasses named in Q (or the first argument).
local main = arg and arg[0] and arg[0]:match('q%.lua$')
local wanted = main and (arg[1] or os.getenv('Q'))
if wanted and wanted ~= '' then
  local want = {}
  for sub in wanted:gmatch('[^,]+') do want[sub] = true end
  local ids = {}
  for id, row in pairs(M.item) do
    if row.ClassID == '0' and want[row.SubclassID] and M.sparse[id] then ids[#ids + 1] = id end
  end
  table.sort(ids, function(a, b) return tonumber(a) < tonumber(b) end)
  for _, id in ipairs(ids) do
    local sparse, any = M.sparse[id], false
    for _, e in ipairs(M.x[id] or {}) do
      any = true
      print(('%s | %s | req %s | sub %s | cat %s cd %s ccd %s | %s %s'):format(id, sparse.Display_lang, sparse.RequiredLevel,
        M.item[id].SubclassID, e.SpellCategoryID, e.CoolDownMSec, e.CategoryCoolDownMSec, e.SpellID, M.spell_desc(e.SpellID)))
    end
    if not any then print(id .. ' | ' .. sparse.Display_lang .. ' | (no effect)') end
  end
end

return M
