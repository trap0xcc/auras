-- Write the tier lists of lib/consumable-lines.lua from the game data (see q.lua for the tables).
--
--     make consumable-lines GAMEDATA=~/wago > lines.txt
--
-- Prints the `M.lines` entries; paste them into the library. The lines themselves (which items belong
-- together, weakest first) are chosen by hand below; the script fills in levels and buff spells.
local q = dofile('tools/gamedata/q.lua')

-- key, dropdown label, tiers (each a list of item ids), weakest first
local lines = {
  { "spell", "Elixir: spell power (Arcane)", { { 247754 }, { 250342, 217398 }, { 9155 }, { 13454 } } },
  { "fire", "Elixir: fire power", { { 6373 } } },
  { "frost", "Elixir: frost power", { { 17708 } } },
  { "shadow", "Elixir: shadow power", { { 9264 } } },
  { "holy", "Elixir: holy power", { { 21546 } } },
  { "nature", "Elixir: nature power", { { 250343 } } },
  { "healing", "Elixir: healing power (Cleric's)", { { 250330 }, { 250331 }, { 250332 }, { 250333 } } },
  { "intellect", "Elixir: intellect (not with Scroll of Intellect or Arcane Intellect)", { { 3383 }, { 250353 }, { 250354 }, { 9179 }, { 250337 } } },
  { "spirit", "Elixir: spirit (not with Scroll of Spirit)", { { 250344 }, { 250345 }, { 250346 }, { 250347 }, { 250348, 250338 } } },
  { "mana", "Elixir: mana regeneration (Mageblood)", { { 250339 }, { 250340 }, { 20007 }, { 250341 } } },
  { "health", "Elixir: health (Fortitude)", { { 2458 }, { 3825 }, { 250334 }, { 250335 } } },
  { "armor", "Elixir: armor (Defense; not with Scroll of Protection)", { { 5997 }, { 3389 }, { 8951 }, { 13445 } } },
  { "regen", "Elixir: health regeneration (Troll's Blood)", { { 3382 }, { 3388 }, { 3826 }, { 20004 } } },
  { "agility", "Elixir: agility (not with Scroll of Agility)", { { 2457 }, { 3390 }, { 8949 }, { 9187 }, { 13452 } } },
  { "strength", "Elixir: strength (not with Scroll of Strength)", { { 2454 }, { 3391 }, { 250349 }, { 9206 }, { 250351 } } },
  { "sIntellect", "Scroll of Intellect (not with intellect elixirs or Arcane Intellect)", { { 955 }, { 2290 }, { 4419 }, { 10308 } } },
  { "sStamina", "Scroll of Stamina", { { 1180 }, { 1711 }, { 4422 }, { 10307 } } },
  { "sSpirit", "Scroll of Spirit (not with spirit elixirs)", { { 1181 }, { 1712 }, { 4424 }, { 10306 } } },
  { "sProtection", "Scroll of Protection (armor; not with Defense elixirs)", { { 3013 }, { 1478 }, { 4421 }, { 10305 } } },
  { "sAgility", "Scroll of Agility (not with agility elixirs)", { { 3012 }, { 1477 }, { 4425 }, { 10309 } } },
  { "sStrength", "Scroll of Strength (not with strength elixirs)", { { 954 }, { 2289 }, { 4426 }, { 10310 } } },
  { "fPower", "Flask of Supreme Power (spell damage)", { { 13512 } } },
  { "fWisdom", "Flask of Distilled Wisdom (mana)", { { 13511 } } },
  { "fTitans", "Flask of the Titans (health)", { { 13510 } } },
  { "fResist", "Flask of Chromatic Resistance", { { 13513 } } },
  { "fAccuracy", "Flask of Natural Accuracy", { { 274273 } } },
  { "fAggression", "Flask of Natural Aggression", { { 274274 } } },
  { "fPrecision", "Flask of Natural Precision", { { 274275 } } },
  { "fSwiftness", "Flask of Natural Swiftness", { { 274276 } } },
}

-- An elixir and a scroll of the same stat do not stack (seen in the client: the newer one replaces the
-- other, or is refused when weaker), so they share a family and count as one bonus. The stamina
-- scroll has a family of its own for the class buff that gives the same (Power Word: Fortitude).
local family = {
  intellect = 'intellect', sIntellect = 'intellect', spirit = 'spirit', sSpirit = 'spirit',
  armor = 'armor', sProtection = 'armor', agility = 'agility', sAgility = 'agility',
  strength = 'strength', sStrength = 'strength', sStamina = 'stamina',
}

-- What a buff does, in a few words, from its spell effects ("+20 spell damage", "+25 intellect, +2%
-- crit"). Effects this does not know (a flask's odd extras) are left out.
local stats = { ['0'] = 'strength', ['1'] = 'agility', ['2'] = 'stamina', ['3'] = 'intellect', ['4'] = 'spirit' }
local schools = { ['126'] = 'spell damage', ['2'] = 'holy spell damage', ['4'] = 'fire spell damage', ['8'] = 'nature spell damage',
  ['16'] = 'frost spell damage', ['32'] = 'shadow spell damage' }
local function bonus(spell)
  local list = {}
  for _, e in ipairs(q.eff[spell] or {}) do list[#list + 1] = e end
  table.sort(list, function(a, b) return tonumber(a.EffectIndex) < tonumber(b.EffectIndex) end)
  local parts = {}
  for _, e in ipairs(list) do
    local amount, aura, misc = tonumber(e.EffectBasePointsF), e.EffectAura, e.EffectMiscValue_0
    local what = aura == '13' and schools[misc] or aura == '135' and 'healing' or aura == '29' and stats[misc]
      or aura == '34' and 'health' or aura == '674' and 'armor' or aura == '85' and 'mana per 5 sec'
      or aura == '161' and 'health per 5 sec' or aura == '418' and 'mana' or (aura == '22' and misc == '126') and 'all resistances'
    if amount == 0 then
      -- an effect with no amount of its own says nothing here
    elseif what then
      parts[#parts + 1] = '+' .. amount .. ' ' .. what
    elseif aura == '290' then
      parts[#parts + 1] = '+' .. amount .. '% crit'
    end
  end
  return table.concat(parts, ', ')
end
local function minutes(spell)
  local misc = q.misc[spell]
  local duration = misc and q.dur[misc.DurationIndex]
  return duration and math.floor(tonumber(duration.Duration) / 60000) or 0
end

-- To keep the built auras small, a line whose tiers all give the same thing says it once (`gives`)
-- and each tier only its amount (and `also` for anything on top, like a crit bonus); the library puts
-- the sentence together when it loads. Other lines (the flasks) spell `bonus` out per tier.
local out = {}
for _, line in ipairs(lines) do
  local key, label, tiers = line[1], line[2], line[3]
  local kind = label:match('^Scroll') and 'scroll' or label:match('^Flask') and 'flask' or 'elixir'
  local rows, gives, same = {}, nil, true
  for _, ids in ipairs(tiers) do
    local spells, seen, level = {}, {}, math.huge
    for _, id in ipairs(ids) do
      id = tostring(id)
      for _, e in ipairs(q.x[id] or {}) do
        if not seen[e.SpellID] then
          seen[e.SpellID] = true
          spells[#spells + 1] = e.SpellID
        end
      end
      -- the tier opens for the lowest level any of its items needs
      level = math.min(level, math.max(1, tonumber(q.sparse[id].RequiredLevel)))
    end
    local text = bonus(spells[1])
    local amount, what, also = text:match('^%+(%d+) ([^,]+),? ?(.*)$')
    if not amount then same = false elseif gives == nil then gives = what elseif gives ~= what then same = false end
    rows[#rows + 1] = {ids = ids, spells = spells, level = level, text = text, amount = amount, also = also, minutes = minutes(spells[1])}
  end
  same = same and kind ~= 'flask'
  out[#out + 1] = ('            { kind = "%s", %s%slabel = "%s", tiers = {'):format(kind,
    family[key] and ('family = "' .. family[key] .. '", ') or '', same and ('gives = "' .. gives .. '", ') or '', (label:gsub('"', '\\"')))
  for _, row in ipairs(rows) do
    out[#out + 1] = '                -- ' .. q.sparse[tostring(row.ids[1])].Display_lang
    -- A tier is written as a short list to keep the built auras small (the library names the fields
    -- when it loads): level, item ids, buff spell ids, amount (or the whole bonus as text), minutes,
    -- and anything the buff gives on top.
    local says = same and row.amount or ('"' .. row.text .. '"')
    out[#out + 1] = ('                {%d, {%s}, {%s}, %s, %d%s},'):format(row.level, table.concat(row.ids, ', '),
      table.concat(row.spells, ', '), says, row.minutes, (same and row.also ~= '') and (', "' .. row.also .. '"') or '')
  end
  out[#out + 1] = '            } },'
end
print(table.concat(out, '\n'))
