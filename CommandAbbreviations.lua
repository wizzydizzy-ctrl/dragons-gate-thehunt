-- Resolve subcommands inside an existing package alias. Exact names win.
local function findWord(word, vocabulary)
    for group in vocabulary:gmatch("%S+") do
        local canonical = group:match("^[^/]+")
        for form in group:gmatch("[^/]+") do
            if word == form then return canonical end
        end
    end

    local function matches(test)
        local found = {}
        for group in vocabulary:gmatch("%S+") do
            local canonical = group:match("^[^/]+")
            for form in group:gmatch("[^/]+") do
                if test(form) then found[#found + 1] = canonical; break end
            end
        end
        return found
    end

    local singular = function(value) return (value:gsub("s$", "")) end
    local found = matches(function(form)
        local base = singular(word)
        return #base >= 2 and singular(form) == base
    end)
    if #found == 0 and #word >= 3 then
        found = matches(function(form) return form:sub(1, #word) == word end)
        if #found == 0 and #singular(word) >= 3 then
            local base = singular(word)
            found = matches(function(form) return form:sub(1, #base) == base end)
        end
    end
    if #found == 1 then return found[1] end
    if #found > 1 then
        table.sort(found)
        return nil, "Ambiguous command '" .. word .. "'. Use " .. table.concat(found, ", ") .. "."
    end
end

local function resolve(action, vocabulary, arguments)
    action = (action or ""):lower():match("^%s*(.-)%s*$"):gsub("%s+", " ")
    local word, tail = action:match("^(%S+) ?(.*)$")
    if not word then return action end
    local canonical, problem = findWord(word, vocabulary)
    if problem then return nil, problem end
    if not canonical then return action end
    local settings = arguments and arguments[canonical]
    if settings and tail ~= "" then
        if type(settings) == "string" then tail, problem = resolve(tail, settings)
        else tail, problem = resolve(tail, settings[1], settings[2]) end
        if problem then return nil, problem end
    end
    return tail == "" and canonical or (canonical .. " " .. tail)
end

return resolve
