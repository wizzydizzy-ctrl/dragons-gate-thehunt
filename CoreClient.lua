-- The bundled implementations keep each package usable without Core.
local client = {}

function client.module(name, fallback)
    local core = DGCore
    return core and core.api == 1 and core.modules[name] or fallback
end

function client.call(name, fallback)
    return function(...) return client.module(name, fallback)(...) end
end

function client.fields(name, fallback)
    return setmetatable({}, { __index = function(_, key) return client.module(name, fallback)[key] end })
end

-- Look up the current module each time. Core can be installed or replaced
-- after a client is already running. A recognized but unpriced item stays unpriced.
function client.loot(field, fallback)
    return setmetatable({}, { __index = function(_, item)
        local lookup = client.module("lootLookup")
        if lookup then
            local value, known = lookup(field, item)
            if known then return value end
        end
        return fallback[item]
    end })
end

function client.updater(package, makeUpdater, digest)
    local bundled = makeUpdater(package, digest)
    local function release()
        local core = DGCore
        return core and core.api == 1 and core.releaseFor(package) or bundled
    end
    return {
        fetch = function(action) return release().fetch(action) end,
        rollback = function() return release().rollback() end,
        cancel = function()
            bundled.cancel()
            local core = DGCore
            if core and core.api == 1 then core.cancelRelease(package) end
        end,
    }
end

return client
