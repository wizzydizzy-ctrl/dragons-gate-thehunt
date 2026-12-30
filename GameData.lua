local game = {}

local function key(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$"):lower() or ""
end

function game.characterState(name, collapseSpaces)
    local controller = DGHUD and DGHUD.controller
    local state = controller and controller.last_state
    local tracked = key(state and state.character and state.character.name)
    local requested = key(name)
    if collapseSpaces then
        tracked, requested = tracked:gsub("%s+", " "), requested:gsub("%s+", " ")
    end
    if tracked ~= "" and tracked == requested then return state, controller end
end

function game.activeController(name, firstName)
    local controller = DGHUD and DGHUD.controller
    if not controller or not controller.started or not controller.character_entry_started then return end
    local tracked, requested = key(controller.character_entry_name), key(name)
    if firstName then
        tracked, requested = tracked:match("^(%S+)"), requested:match("^(%S+)")
    end
    if tracked and tracked ~= "" and tracked == requested then return controller end
end

function game.inventoryLabel(line, optionalPeriod)
    local pattern = optionalPeriod and "^(.-)%s+%[[%d.]+%s+lbs?%]%.?%s*(.*)$"
        or "^(.-)%s+%[[%d.]+%s+lbs?%]%s*(.*)$"
    return line:match(pattern)
end

function game.quantity(label)
    return tonumber(label:match("^%s*(%d+)%s+")) or 1
end

function game.numbered(keyword, index)
    return index == 1 and keyword or index .. " " .. keyword
end

return game
