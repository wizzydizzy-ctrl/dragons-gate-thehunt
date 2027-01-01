-- Keep this file beside TheHunt and GrindShield. Add new race/class combinations here.
-- Settings are shared by all characters with the matching race and class.
-- Cleric path from the game or prepared spells takes priority over a combination's default path.
local combinations = {
    monitanian = {
        fighter = { treatAfterFight = true, fighterShield = true, strengthenDeity = "unknown" },
    },
    leuian = {
        cleric = { defaultPath = "cleric/heart" },
    },
    hithual = {
        cleric = { defaultPath = "cleric/hand" },
    },
    dragon = {
        ["*"] = { dragonRecovery = true, vigor = "dragon vigor" },
    },
}

local clericPaths = {
    ["cleric/heart"] = { heal = "healer's touch", vigor = "vigor touch", layHands = true,
        groupHealer = true, shieldLayHands = true },
    ["cleric/hand"] = { melee = "ma", vigor = "spirit vigor", firstAid = true, treatAfterFight = true },
    ["cleric/sword"] = { heal = "healer's touch", vigor = "vigor touch", layHands = true },
}

local stages = {
    draco = "dragon/1st",
    drake = "dragon/2nd",
}

local profiles = {}

function profiles.clericVigorActive(fatigue, maximum, recovering)
    if not fatigue or not maximum or maximum <= 0 then return recovering end
    if maximum - fatigue <= 18 then return false end
    return recovering or fatigue * 5 < maximum
end

local function pick(...)
    for index = 1, select("#", ...) do
        local value = select(index, ...)
        if type(value) == "string" then
            local normalized = value:match("^%s*(.-)%s*$"):lower():gsub("%s+", " ")
            if normalized ~= "" and normalized ~= "unknown" then return normalized end
        end
    end
    return ""
end

function profiles.dragonPath(value)
    value = pick(value)
    if stages[value] then return stages[value] end
    for _, ordinal in ipairs({ "1st", "2nd", "3rd", "4th" }) do
        local path = "dragon/" .. ordinal
        -- Later stages include wing and color descriptors before the race.
        if value == path or value:match("%f[%d]" .. ordinal .. "%s+stage,?%s+[%a ',-]-dragon%f[%A]") then
            return path
        end
    end
end

function profiles.identity(status, displayed, observedDragonPath)
    displayed = displayed or {}
    local class = pick(status.class, displayed.class)
    local race = pick(status.race, displayed.race)
    local subclass = pick(status.subclass, status.sub_class, displayed.subclass, displayed.sub_class)
    local clericPath = class:match("^cleric/([%a-]+)$")
        or class:match("^(%a+) cleric$") or class:match("^cleric of the (%a+)$")
    if clericPath and clericPaths["cleric/" .. clericPath] then
        class = "cleric"
        if subclass == "" then subclass = "cleric/" .. clericPath end
    elseif class == "rune mage" or class == "mage" then
        class = "runemage"
    end
    local dragonPath = profiles.dragonPath(subclass) or profiles.dragonPath(race) or profiles.dragonPath(class)
    if not dragonPath and (race == "dragon" or class == "dragon") then
        dragonPath = profiles.dragonPath(displayed.subclass or displayed.sub_class) or profiles.dragonPath(displayed.race)
    end
    if not dragonPath and (race == "dragon" or class == "dragon" or race == "") then
        dragonPath = observedDragonPath
    end
    if dragonPath or race == "dragon" or class == "dragon" then
        race, subclass = "dragon", dragonPath or ""
    elseif subclass ~= "" and not subclass:find("/", 1, true) and class ~= "" then
        subclass = (class == "runemage" and "mage" or class) .. "/" .. subclass
    end
    return class, race, subclass
end

function profiles.forIdentity(class, race, subclass, inferredPath)
    local raceProfiles = combinations[race] or {}
    local combo = raceProfiles[class] or raceProfiles["*"]
    if subclass == "" then subclass = inferredPath or (combo and combo.defaultPath) or "" end
    local path = class == "cleric" and clericPaths[subclass]
    if not path or not combo then return path or combo or {}, subclass end
    local merged = {}
    for field, value in pairs(path) do merged[field] = value end
    for field, value in pairs(combo) do merged[field] = value end
    return merged, subclass
end

function profiles.describe(class, race, path)
    local function title(text)
        return (text:gsub("%f[%a]%l", string.upper))
    end
    if race == "dragon" and path ~= "" then return path:match("/(.+)$") .. " stage Dragon" end
    local className = path:match("^cleric/(.+)$")
    className = className and title(className) .. " Cleric" or title(class)
    local label = (title(race) .. " " .. className):match("^%s*(.-)%s*$")
    return label ~= "" and label or "Waiting for GMCP race and class"
end

return profiles
