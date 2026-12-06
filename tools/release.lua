-- The deciding half of `make release`: which version to tag. The Makefile gathers the facts with
-- git on the host and tags and pushes there too (that needs your git identity, credentials and the
-- network, none of which the container has); this asks for the version, checks it, shows what is
-- about to happen and asks to go ahead. The answer goes to build/release-tag, nothing else.
--
-- Input (environment): RELEASE_TAGS (the v* tags, one a line), RELEASE_COMMIT ("<sha> <subject>"),
-- RELEASE_REMOTE ("<name> <url>"), RELEASE_PUSHED (1 when a remote branch has the commit) and
-- VERSION (asked for when unset or "develop").
local M = {}

-- A version: v, three numbers and an optional pre-release suffix (v1.2.3, v1.2.3-rc1). Build metadata
-- (+x) is not taken: the build and the release workflow do not take it either.
function M.parse(v)
    local a, b, c, pre = v:match('^v(%d+)%.(%d+)%.(%d+)%-?([0-9A-Za-z.-]*)$')
    if not a or (pre == '' and v:find('-', 1, true)) or pre:match('^[.-]') then
        return nil
    end
    return { tonumber(a), tonumber(b), tonumber(c), pre ~= '' and pre or nil }
end

-- Whether version x comes before y; a pre-release comes before its release.
function M.before(x, y)
    for i = 1, 3 do
        if x[i] ~= y[i] then return x[i] < y[i] end
    end
    if not x[4] or not y[4] then return x[4] ~= nil and y[4] == nil end
    return x[4] < y[4]
end

-- The newest tag of all, and the suggestion: the next patch after the newest release (pre-releases
-- do not count), or v0.0.1.
function M.suggest(tags)
    local newest, released
    for tag in (tags or ''):gmatch('%S+') do
        local v = M.parse(tag)
        if v then
            if not newest or M.before(newest.v, v) then newest = { tag = tag, v = v } end
            if not v[4] and (not released or M.before(released, v)) then released = v end
        end
    end
    local suggestion = released and ('v%d.%d.%d'):format(released[1], released[2], released[3] + 1) or 'v0.0.1'
    return newest and newest.tag, suggestion
end

local function ask(text)
    io.stdout:write(text)
    io.stdout:flush()
    return (io.read('*l') or ''):match('^%s*(.-)%s*$')
end

function M.main()
    local tags = os.getenv('RELEASE_TAGS') or ''
    local newest, suggestion = M.suggest(tags)
    local version = os.getenv('VERSION') or ''

    if version == '' or version == 'develop' then
        print('Newest tag: ' .. (newest or 'none'))
        version = ask('Version, like v1.2.3 or v1.2.3-rc1 [' .. suggestion .. ']: ')
        if version == '' then version = suggestion end
    end

    if not version:find('^v') then version = 'v' .. version end
    if not M.parse(version) then
        io.stderr:write('Not a version like v1.2.3 or v1.2.3-rc1: ' .. version .. '\n')
        os.exit(2)
    end
    for tag in tags:gmatch('%S+') do
        if tag == version then
            io.stderr:write('The tag ' .. version .. ' already exists\n')
            os.exit(2)
        end
    end

    print(('\nTag %s%s on %s\nPush to %s'):format(version, M.parse(version)[4] and ' (a pre-release)' or '',
        os.getenv('RELEASE_COMMIT') or '?', os.getenv('RELEASE_REMOTE') or '?'))
    if os.getenv('RELEASE_PUSHED') ~= '1' then
        print('Note: no remote branch contains this commit yet; the tag will push it anyway.')
    end
    if not ask('Go ahead? [y/N] '):match('^[yY]') then
        print('Nothing done.')
        os.exit(1)
    end

    local f = assert(io.open('build/release-tag', 'w'))
    f:write(version, '\n')
    f:close()
end

if ... == 'tools.release' then
    return M
end
M.main()
