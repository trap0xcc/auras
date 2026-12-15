-- Kit modules as plain addon files. List it before them in the TOC.
--
-- A module file is `return { name =, dependencies =, init = function(require) ... end }`. A
-- project's build turns its first `return {` into `local _, ns = ...` + `ns.module {`, so every
-- file registers itself here; `ns.require` runs `init` once, on the first call. Use it from the
-- project's own files as:  local _, ns = ...;  local settings = ns.require("settings")
local _, ns = ...
local modules, loaded = {}, {}

function ns.module(def)
    assert(not modules[def.name], "two modules called " .. tostring(def.name))
    modules[def.name] = def
end

function ns.require(name)
    if loaded[name] == nil then
        local def = assert(modules[name], "no module " .. tostring(name))

        loaded[name] = false -- a cycle gets an error, not a loop
        loaded[name] = def.init(ns.require) or true
    end

    return assert(loaded[name], "module cycle at " .. tostring(name))
end
