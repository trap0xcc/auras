-- The deciding half of `make wago`: put a release's import string up on wago.io as a new version.
-- The Makefile does what needs the network or your wago login, on the host: it downloads the
-- release's TrapAuras.txt and reads its notes, and afterwards sends the two requests the wago site
-- itself sends (import/scan, then import/update). Here, with no network: check the string, choose
-- the version wago will show, show what is about to happen, ask, and write the request bodies.
--
-- Wago has no upload API (only the website, with a logged-in session), so this sends what the site
-- sends, with your own session token. See docs/developing.md ("Updating wago").
--
-- The changelog is the link to the release's page on GitHub (written by the Makefile).
--
-- The page's description is .github/wago.md (copied into build/wago as description.md, with the
-- README's macro in place of @MACRO@), sent after the new version.
--
-- WAGO_DESCRIPTION_ONLY=1 sets only the description: no import string, no version.
--
-- Input (environment): WAGO_TAG (the release tag, v1.2.3), WAGO_SHA (the commit GitHub has for
-- it), WAGO_CURRENT (the version wago shows
-- now), WAGO_ID. Files in build/wago: TrapAuras.txt, changelog.txt, description.md, readme.md.
-- Output there: scan.json, update.json (the scan id still to fill in) and desc.json, or nothing
-- when you say no.
local M = {}

-- A Lua string as a JSON string.
function M.json(s)
    return '"' .. s:gsub('[%c"\\]', function(c)
        local named = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
        return named[c] or ('\\u%04x'):format(c:byte())
    end) .. '"'
end

-- Numbers of a version, ignoring a leading v, a pre-release and wago's "-N" iteration suffix.
function M.numbers(v)
    local a, b, c = (v or ''):match('^v?(%d+)%.(%d+)%.(%d+)')
    return a and { tonumber(a), tonumber(b), tonumber(c) } or nil
end

function M.higher(x, y)
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] > y[i] end
    end
    return false
end

-- Why a release's version cannot go to wago, or nil when it can: it must be 1.0.0 or higher, and
-- higher than the version wago shows now (`theirs`, nil when wago did not say).
function M.refuse(mine, theirs)
    if not mine then
        return 'not a version like v1.2.3'
    elseif mine[1] < 1 then
        return 'wago versions start at 1.0.0 (tag the release v1.0.0 or higher)'
    elseif theirs and not M.higher(mine, theirs) then
        return 'wago already shows %s, and only takes a higher version'
    end
end

-- The text of the Macros-Trap macro as the README gives it: the whole fenced code block that
-- mentions TrapAurasMacros, however many lines it has. Nil when there is none, or when it is longer
-- than a macro may be (255 characters).
function M.macro(readme)
    local block, inside, found

    for line in (readme .. '\n'):gmatch('(.-)\n') do
        if line:match('^```') then
            if inside and found then
                local text = table.concat(block, '\n')

                return #text <= 255 and text or nil
            end

            inside, block, found = not inside, {}, false
        elseif inside then
            block[#block + 1] = line
            found = found or line:find('TrapAurasMacros', 1, true) ~= nil
        end
    end
end

-- The README's list of what has been played in the client (the "- Class: ..." lines under "Supported
-- classes, races and professions"), for the page. Nil when there is none.
function M.played(readme)
    local part = readme:match('\n## Supported classes, races and professions\n(.-)\n## ')
    local lines = {}

    for line in ((part or '') .. '\n'):gmatch('(.-)\n') do
        if line:match('^%- ') then
            lines[#lines + 1] = line
        end
    end

    return #lines > 0 and table.concat(lines, '\n') or nil
end

local function read(path)
    local f = assert(io.open(path, 'rb'), 'missing ' .. path)
    local s = f:read('*a')
    f:close()
    return s
end

local function ask(question)
    io.stdout:write(question .. ' [y/N] ')
    io.stdout:flush()

    if not (io.read('*l') or ''):match('^%s*[yY]') then
        print('Nothing uploaded.')
        os.exit(1)
    end
end

-- The page's description: .github/wago.md with the README's macro in place of @MACRO@ and its list
-- of what has been played in place of @PLAYED@, so the page never says something the README does not.
local function description()
    local readme = read('build/wago/readme.md')
    local macro, played = M.macro(readme), M.played(readme)
    local text = read('build/wago/description.md')

    if not macro or not text:find('@MACRO@', 1, true) then
        io.stderr:write('wago: no Macros-Trap code block in README.md (or over 255 characters), or no @MACRO@ in .github/wago.md\n')
        os.exit(2)
    end

    if not played or not text:find('@PLAYED@', 1, true) then
        io.stderr:write('wago: no list under "Supported classes, races and professions" in README.md, or no @PLAYED@ in .github/wago.md\n')
        os.exit(2)
    end

    return (text:gsub('@MACRO@', function() return macro end):gsub('@PLAYED@', function() return played end))
end

function M.main()
    local tag, current, id = os.getenv('WAGO_TAG') or '', os.getenv('WAGO_CURRENT') or '', os.getenv('WAGO_ID') or ''
    local sha = os.getenv('WAGO_SHA') or ''
    local only = os.getenv('WAGO_DESCRIPTION_ONLY') == '1'
    local desc = description()

    print(('Description: .github/wago.md of %s (commit %s), %d characters'):format(tag, sha:sub(1, 12), #desc))
    print(('Wago import: https://wago.io/%s'):format(id))

    -- Only the description: no import string, no version.
    if only then
        ask('Set the description (and nothing else)?')
    else
        local text = read('build/wago/TrapAuras.txt'):match('^%s*(.-)%s*$')
        local changelog = read('build/wago/changelog.txt'):match('^%s*(.-)%s*$')

        if not text:match('^!WA:2!') or #text < 1000 then
            io.stderr:write('wago: build/wago/TrapAuras.txt is not an import string\n')
            os.exit(2)
        end

        local version = tag:gsub('^v', '')

        print(('Import string: %s, %d characters (wago is at %s)'):format(tag, #text, current ~= '' and current or '?'))
        print('Changelog:\n  ' .. changelog:gsub('\n', '\n  '))

        -- Wago starts every import at 1.0.0 and only takes a higher version; anything else it
        -- numbers itself, and wago and the release would then disagree. So such a release is not
        -- uploaded.
        local problem = M.refuse(M.numbers(version), M.numbers(current))

        if problem then
            io.stderr:write(('wago: %s is not uploaded: %s\n'):format(tag, problem:format(current)))
            os.exit(2)
        end

        print('Version on wago: ' .. version)
        ask('Upload it?')

        local f = assert(io.open('build/wago/scan.json', 'w'))
        f:write('{"importString":', M.json(text), '}')
        f:close()

        f = assert(io.open('build/wago/update.json', 'w'))
        f:write('{"scanID":"@SCANID@","wagoID":', M.json(id), ',"newVersion":', M.json(version),
            ',"changelog":', M.json(changelog), ',"changelogFormat":"markdown"}')
        f:close()
    end

    local d = assert(io.open('build/wago/desc.json', 'w'))
    d:write('{"wagoID":', M.json(id), ',"desc":', M.json(desc), ',"format":"markdown"}')
    d:close()
end

if ... == 'tools.wago' then
    return M
end
M.main()
