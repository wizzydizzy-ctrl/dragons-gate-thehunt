-- Player-log evidence. Race and class path can affect eligibility.
local eligibility = {
    fighter = true,
    dragon = true,
    ["cleric/hand"] = true,
    ["cleric/heart"] = false,
}
local names = {
    normal = "Normal", aggressive = "Aggressive", frenzied = "Frenzied",
    careful = "Careful", defensive = "Defensive",
}
local replyTimeout = 3
local retryDelay = 20
local function stateAllowed(state, class)
    if state.allowed ~= nil then return state.allowed end
    local byClass = eligibility[class]
    if byClass ~= nil then return byClass end
end

local function character()
    local status = gmcp and gmcp.Char and gmcp.Char.Status or {}
    local name = type(status.name) == "string" and status.name:lower()
    if not name or name == "" then return end
    DGCombatStance = DGCombatStance or {}
    if DGCombatStance.name ~= name then DGCombatStance = { name = name } end
    local class = tostring(status.class or ""):lower()
    local race = tostring(status.race or ""):lower()
    local path = tostring(status.subclass or status.sub_class or ""):lower()
    if race == "dragon" or race == "draco" or race == "drake" or class == "dragon" then
        class = "dragon"
    elseif class == "cleric" then
        local order = path:match("([%a]+)$") or ({ hithual = "hand", leuian = "heart" })[race]
        if order then class = "cleric/" .. order end
    else
        local order = class:match("^([%a]+) cleric$") or class:match("^cleric of the ([%a]+)$")
        if order then class = "cleric/" .. order end
    end
    return DGCombatStance, class, status.name
end

local stance = {}

function stance.resolve(word)
    if word == "auto" or names[word] then return word end
    if word == "" then return end
    local match
    for key in pairs(names) do
        if key:sub(1, #word) == word then
            if match then return end
            match = key
        end
    end
    return match
end

function stance.label(value)
    return names[value] or "Auto"
end

function stance.observe(raw)
    local text = raw:match("^[%s%c]*(.-)[%s%c]*$"):lower()
    local recognized = text:match("^attack strategy set to:%s*(%a+)")
        or text:match("^or:%s*.+%f[%a]stance:%s*(%a+)")
    local confirmed = text:match("^attack strategy set to:")
    local restricted = text:match("^your %a+ is unable to use stances%.")
    local berserk = text:find("you start to go berserk", 1, true)
        or text:find("while berserk", 1, true)
    local calmed = text:find("no longer berserk", 1, true) or text:find("regain your self-control", 1, true)
    local queueReset = text:find("command queue cleared", 1, true) or text:find("type-ahead queue full", 1, true)
    if not (recognized or restricted or berserk or calmed or queueReset) then return end
    local state = character()
    if not state then return end
    if recognized and names[recognized] then
        state.current = recognized
        if confirmed then state.allowed, state.pending, state.retryAt = true, nil, nil end
    elseif restricted then
        state.allowed, state.pending = false, nil
    elseif berserk then
        state.pending = nil
        state.retryAt = getEpoch() + retryDelay
    elseif calmed then
        state.retryAt = nil
    elseif queueReset and state.pending then
        state.pending, state.retryAt = nil, getEpoch() + 2
    end
end

function stance.step(wanted, now)
    if not names[wanted] then return false end
    local state, class, name = character()
    if not state or stateAllowed(state, class) ~= true then return false end
    if state.pending then
        if state.current == wanted then state.pending = nil; return false end
        if now < state.pending then return true end
        state.pending, state.retryAt = nil, now + retryDelay
    end
    if state.current == nil and state.retryAt == nil then
        -- The HUD has already parsed the stance, including successful manual changes.
        local hud = DGHUD and DGHUD.controller and DGHUD.controller.last_state
        if hud and hud.character and hud.character.name == name and hud.combat then
            local value = tostring(hud.combat.stance or ""):lower()
            if names[value] then state.current = value end
        end
    end
    if state.current == wanted or (state.retryAt and now < state.retryAt) then return false end
    state.pending = now + replyTimeout
    send("stance " .. wanted)
    return true
end

function stance.status()
    local state, class, name = character()
    if not state then return "Unknown", "Unverified" end
    local allowed = stateAllowed(state, class)
    local verdict = "Unverified"
    if allowed ~= nil then verdict = allowed and "Yes" or "No" end
    local hud = DGHUD and DGHUD.controller and DGHUD.controller.last_state
    local hudValue = hud and hud.character and hud.character.name == name and hud.combat and hud.combat.stance
    return names[state.current] or names[tostring(hudValue or ""):lower()] or "Unknown", verdict
end

function stance.reset()
    DGCombatStance = nil
end

return stance
