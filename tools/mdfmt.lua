-- Format the repository's Markdown so it reads well as plain text in an editor.
--
--     make docs                                  rewrite every *.md at the top of the repository
--     lua5.1 tools/mdfmt.lua README.md ...       rewrite the files named
--     lua5.1 tools/mdfmt.lua --check *.md        exit 1 if any would change
--
-- What it does, and nothing else:
--   - wraps prose and list items at 80 columns (list items with a hanging indent);
--   - moves every link target to the bottom of the file as a reference definition, so the text
--     keeps only `[words]` (or `[words][n]` when the words are taken);
--   - turns indented code blocks into fenced ones;
--   - pads table cells so the columns line up (a row is never wrapped, so a table may be wider
--     than 80: keep cells short, and use a list for anything that needs sentences);
--   - leaves fenced code and headings exactly as they are.
--
-- It never breaks a line inside `code` or inside a link's words. Developer aid; not part of the build.
local WIDTH = 80

-- Characters, not bytes: the documents use a few dashes and arrows outside ASCII.
local function width(s)
  local n = 0
  for i = 1, #s do
    local b = s:byte(i)
    if b < 0x80 or b >= 0xC0 then n = n + 1 end
  end
  return n
end

local function rstrip(s) return (s:gsub('%s+$', '')) end
local function strip(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end
local function indentOf(line) return #line:match('^ *') end
local function blank(line) return not line:find('%S') end

-- A list item: its indent, marker and text; nil for anything else.
local function item(line)
  local indent, marker, text = line:match('^(%s*)([-*+])%s+(.*)$')
  if not indent then indent, marker, text = line:match('^(%s*)(%d+[.)])%s+(.*)$') end
  return indent, marker, text
end

local function fence(line) return line:match('^%s*(```+)') or line:match('^%s*(~~~+)') end
local function definition(line) return line:match('^%s?%s?%s?%[([^%]]+)%]:%s+(%S+)%s*$') end
local function heading(line) return line:match('^%s*#') ~= nil end
local function tableRow(line) return line:match('^%s*|') ~= nil end

local function rule(line)
  local s = line:gsub('%s', '')
  local ch = s:sub(1, 1)
  return #s >= 3 and (ch == '-' or ch == '*' or ch == '_') and s == ch:rep(#s)
end

-- A word that Markdown would read as the start of a block if a line began with it.
local function startsBlock(word)
  return word:match('^[-*+>]$') or word:match('^%d+[.)]$') or (word:match('^#+$') and #word <= 6)
end

-- Reference definitions, in the order the links appear.
local function Links()
  local self = {byLabel = {}, order = {}, count = 0}

  function self.define(label, url)
    local key = label:lower()
    if not self.byLabel[key] then
      self.byLabel[key] = {label, url}
      self.order[#self.order + 1] = key
    end
  end

  -- The text that replaces [words](url).
  function self.reference(words, url)
    local known = self.byLabel[words:lower()]
    if not known then
      self.define(words, url)
      return '[' .. words .. ']'
    end
    if known[2] == url then return '[' .. words .. ']' end
    -- The words already name another target: number this one.
    for _, key in ipairs(self.order) do
      local label, target = self.byLabel[key][1], self.byLabel[key][2]
      if target == url and label:match('^%d+$') then return '[' .. words .. '][' .. label .. ']' end
    end
    repeat self.count = self.count + 1 until not self.byLabel[tostring(self.count)]
    self.define(tostring(self.count), url)
    return '[' .. words .. '][' .. self.count .. ']'
  end

  function self.lines()
    local out = {}
    for _, key in ipairs(self.order) do out[#out + 1] = '[' .. self.byLabel[key][1] .. ']: ' .. self.byLabel[key][2] end
    return out
  end

  return self
end

-- Turn every [words](url) into a reference. The words may hold `code`; a link that only appears
-- inside a code span is text, not a link, and is left alone.
local function extractLinks(text, links)
  local spans, at = {}, 1
  while true do
    local a, b = text:find('`+[^`]*`+', at)
    if not a then break end
    spans[#spans + 1] = {a, b}
    at = b + 1
  end
  local out, pos = {}, 1
  while true do
    local a, b, words, url = text:find('%[([^%]%[]+)%]%(([^)%s]+)%)', pos)
    if not a then break end
    local inside = false
    for _, span in ipairs(spans) do
      if span[1] < a and b <= span[2] then inside = true end
    end
    out[#out + 1] = text:sub(pos, a - 1)
    out[#out + 1] = inside and text:sub(a, b) or links.reference(words, url)
    pos = b + 1
  end
  out[#out + 1] = text:sub(pos)
  return table.concat(out)
end

-- Split at spaces, but never inside `code` or [link words].
local function wordsOf(text)
  local words, current, i = {}, '', 1
  while i <= #text do
    local ch = text:sub(i, i)
    if ch == '`' then
      local ticks = text:match('^`+', i)
      local a, b = text:find(ticks, i + #ticks, true)
      local stop = b or #text
      current = current .. text:sub(i, stop)
      i = stop + 1
    elseif ch == '[' then
      local close = text:find(']', i, true)
      if not close then
        current = current .. ch
        i = i + 1
      else
        current = current .. text:sub(i, close)
        i = close + 1
      end
    elseif ch:match('%s') then
      if current ~= '' then
        words[#words + 1] = current
        current = ''
      end
      i = i + 1
    else
      current = current .. ch
      i = i + 1
    end
  end
  if current ~= '' then words[#words + 1] = current end
  -- A lone ">" or "-" (or "1.") at the start of a line would begin a quote or a list: keep such a
  -- word on the line of the word before it.
  local glued = {}
  for _, word in ipairs(words) do
    if #glued > 0 and startsBlock(word) then
      glued[#glued] = glued[#glued] .. ' ' .. word
    else
      glued[#glued + 1] = word
    end
  end
  return glued
end

local function wrap(text, limit)
  local lines, line, length = {}, {}, 0
  for _, word in ipairs(wordsOf(text)) do
    local w = width(word)
    if #line > 0 and length + 1 + w > limit then
      lines[#lines + 1] = table.concat(line, ' ')
      line, length = {}, 0
    end
    length = (#line > 0 and length + 1 or 0) + w
    line[#line + 1] = word
  end
  if #line > 0 then lines[#lines + 1] = table.concat(line, ' ') end
  return lines
end

local indent_of_table = ''

-- The cells of a table row; a | inside `code` does not split.
local function cells(line)
  local out, current, i, inCode = {}, '', 1, false
  local body = strip(line):gsub('^|', ''):gsub('|$', '')
  while i <= #body do
    local ch = body:sub(i, i)
    if ch == '`' then inCode = not inCode end
    if ch == '\\' and body:sub(i + 1, i + 1) == '|' then
      current = current .. '\\|'
      i = i + 1
    elseif ch == '|' and not inCode then
      out[#out + 1] = strip(current)
      current = ''
    else
      current = current .. ch
    end
    i = i + 1
  end
  out[#out + 1] = strip(current)
  return out
end

-- Table rows with every column padded to its widest cell.
local function alignTable(rows)
  local parsed, widths = {}, {}
  for n, row in ipairs(rows) do
    parsed[n] = cells(row)
    for c, cell in ipairs(parsed[n]) do
      local rule = cell:match('^:?%-+:?$')
      widths[c] = math.max(widths[c] or 3, rule and 3 or width(cell))
    end
  end
  local out = {}
  for n, row in ipairs(parsed) do
    local line = {}
    for c = 1, #widths do
      local cell = row[c] or ''
      if cell:match('^:?%-+:?$') then
        local left, right = cell:sub(1, 1) == ':', cell:sub(-1) == ':' and #cell > 1
        line[c] = (left and ':' or '-') .. ('-'):rep(widths[c] - 2) .. (right and ':' or '-')
      else
        line[c] = cell .. (' '):rep(widths[c] - width(cell))
      end
    end
    out[n] = rstrip(indent_of_table .. '| ' .. table.concat(line, ' | ') .. ' |')
  end
  return out
end

local formatBlock

function formatBlock(lines, limit, links)
  local out, i = {}, 1
  local function gap()
    if #out > 0 and out[#out] ~= '' then out[#out + 1] = '' end
  end

  while i <= #lines do
    local line = lines[i]
    local label, url = definition(line)
    local indent, marker, text = item(line)
    if blank(line) then
      gap()
      i = i + 1
    elseif label then
      links.define(label, url)
      i = i + 1
    elseif fence(line) then
      local mark = fence(line)
      out[#out + 1] = rstrip(line)
      i = i + 1
      while i <= #lines do
        out[#out + 1] = rstrip(lines[i])
        i = i + 1
        local last = strip(out[#out])
        if last:sub(1, 3) == mark:sub(1, 3) and last:gsub(mark:sub(1, 1), '') == '' then break end
      end
    elseif heading(line) or rule(line) then
      out[#out + 1] = rstrip(line)
      i = i + 1
    elseif tableRow(line) then
      local rows = {}
      while i <= #lines and tableRow(lines[i]) do
        rows[#rows + 1] = lines[i]
        i = i + 1
      end
      indent_of_table = line:match('^%s*')
      for _, row in ipairs(alignTable(rows)) do out[#out + 1] = row end
    elseif indent then
      local base = #indent
      local content = base + #marker + 1
      local body = {text}
      i = i + 1
      while i <= #lines do
        local nxt = lines[i]
        if blank(nxt) then
          -- A blank line stays in the item only if what follows is indented under it.
          local j = i
          while j <= #lines and blank(lines[j]) do j = j + 1 end
          if j <= #lines and indentOf(lines[j]) >= content then
            body[#body + 1] = ''
            i = i + 1
          else
            break
          end
        else
          local n = indentOf(nxt)
          local s = nxt:gsub('^%s+', '')
          if n <= base and (item(nxt) or n < base or s:sub(1, 1) == '#' or s:sub(1, 1) == '|' or s:sub(1, 3) == '```') then
            break
          end
          body[#body + 1] = nxt:sub(math.min(n, content) + 1)
          i = i + 1
        end
      end
      local inner = formatBlock(body, limit - #marker - 1, links)
      local pad = (' '):rep(#marker + 1)
      for n, textLine in ipairs(inner) do
        out[#out + 1] = (n == 1 and (marker .. ' ') or (textLine ~= '' and pad or '')) .. textLine
      end
    elseif indentOf(line) >= 4 and (#out == 0 or out[#out] == '') then
      local code = {}
      while i <= #lines and (blank(lines[i]) or indentOf(lines[i]) >= 4) do
        code[#code + 1] = blank(lines[i]) and '' or rstrip(lines[i]:sub(5))
        i = i + 1
      end
      while #code > 0 and code[#code] == '' do code[#code] = nil end
      local least = math.huge
      for _, c in ipairs(code) do
        if c ~= '' then least = math.min(least, indentOf(c)) end
      end
      out[#out + 1] = '```'
      for _, c in ipairs(code) do out[#out + 1] = c:sub(least + 1) end
      out[#out + 1] = '```'
      gap()
    else
      local paragraph = {}
      while i <= #lines and not blank(lines[i]) and not (fence(lines[i]) or item(lines[i]) or definition(lines[i])
          or heading(lines[i]) or tableRow(lines[i])) do
        paragraph[#paragraph + 1] = strip(lines[i])
        i = i + 1
      end
      for _, wrapped in ipairs(wrap(extractLinks(table.concat(paragraph, ' '), links), limit)) do
        out[#out + 1] = wrapped
      end
    end
  end
  while #out > 0 and out[#out] == '' do out[#out] = nil end
  return out
end

local function formatText(text)
  local lines = {}
  for line in (text .. '\n'):gmatch('([^\n]*)\n') do lines[#lines + 1] = line end
  local links = Links()
  local body = formatBlock(lines, WIDTH, links)
  local definitions = links.lines()
  if #definitions > 0 then
    body[#body + 1] = ''
    for _, d in ipairs(definitions) do body[#body + 1] = d end
  end
  return table.concat(body, '\n') .. '\n'
end

local check, changed, paths = false, false, {}
for _, a in ipairs(arg) do
  if a == '--check' then check = true else paths[#paths + 1] = a end
end
for _, path in ipairs(paths) do
  local handle = assert(io.open(path, 'rb'))
  local before = handle:read('*a')
  handle:close()
  local after = formatText(before)
  if after ~= before then
    changed = true
    if check then
      print('would reformat ' .. path)
    else
      handle = assert(io.open(path, 'wb'))
      handle:write(after)
      handle:close()
      print('reformatted ' .. path)
    end
  end
end
os.exit(check and changed and 1 or 0)
