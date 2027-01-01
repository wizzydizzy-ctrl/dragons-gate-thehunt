local config, data, makeEngine, makeUpdater, makeDigest, makeStatusBox, makeStance, makeAbbreviations, makeCoreClient, makeGameData = ...
local coreClient = makeCoreClient and makeCoreClient()
local name = config.name
local command = name:lower()
local root = getMudletHomeDir() .. "/DragonGateCombat" .. (config.localData and "Local" or "")
local package = {
    name = name, commandName = command, version = config.version, repository = config.repository,
    directory = root .. "/" .. name, localData = config.localData,
}

-- A player can retain private catalogs across updates by placing them in the profile.
local privateSpells, privateMonsters
if not config.localData then
    for _, catalog in ipairs({"DragonGateSpellCatalog", "DragonGateMonsterCatalog", "DragonGateObjectCatalog"}) do
        local path = root .. "/LocalCatalogs/" .. catalog .. ".lua"
        if lfs.attributes(path, "mode") == "file" then
            local ok, rows = pcall(dofile, path)
            if ok and type(rows) == "table" then
                if catalog == "DragonGateMonsterCatalog" then privateMonsters = rows
                else data[catalog] = rows end
                if catalog == "DragonGateSpellCatalog" then privateSpells = true end
            else
                echo("\n[" .. name .. "] Could not read " .. catalog .. ". Using the bundled catalog.\n")
            end
        end
    end
end

-- Resolve on every lookup so an install, update or rollback of Core takes
-- effect without rebuilding the hunt or losing the profile's extra names.
local starterMonsters = data.DragonGateMonsterCatalog
local function sharedMonsters()
    if not config.localData then return coreClient.module("monsterCatalog") end
end
data.DragonGateMonsterCatalog = setmetatable({}, { __index = function(_, key)
    local shared = sharedMonsters()
    return (shared and shared[key]) or (privateMonsters and privateMonsters[key]) or starterMonsters[key]
end })
local function monsterSource()
    if sharedMonsters() then return "DGCore v" .. DGCore.version end
    if privateMonsters or config.localData then return "Local" end
    return "Starter (install or update DGCore)"
end

DGCombatPackages = DGCombatPackages or { entries = {} }
local suite = DGCombatPackages
if suite.entries[name] then suite.entries[name].dispose() end

function package.say(message)
    echo("\n[" .. name .. "] " .. message .. "\n")
end

function package.ensureDirectory()
    lfs.mkdir(root)
    lfs.mkdir(package.directory)
    return lfs.attributes(package.directory, "mode") == "directory"
end

local function readJSON(filename, maximumBytes)
    local file = io.open(package.directory .. "/" .. filename, "rb")
    if not file then return {} end
    local limit = maximumBytes or 65536
    local bytes = file:read(limit + 1)
    file:close()
    if not bytes or #bytes > limit then return {} end
    local ok, decoded = pcall(yajl.to_value, bytes)
    return ok and type(decoded) == "table" and decoded or {}
end

local function writeJSON(filename, value)
    if not package.ensureDirectory() then return nil end
    local path = package.directory .. "/" .. filename
    local file = io.open(path .. ".tmp", "wb")
    if not file then return nil end
    local written = file:write(yajl.to_string(value))
    local closed = file:close()
    return written and closed and os.rename(path .. ".tmp", path)
end

if data.DragonGateLootValues then
    local path = root .. "/LocalCatalogs/DragonGateLootValues.lua"
    if lfs.attributes(path, "mode") == "file" then
        local ok, values = pcall(dofile, path)
        if ok and type(values) == "table" then
            data.DragonGateLootValues = values
        else
            package.say("Could not read the local item values. Using the bundled values.")
        end
    end
end

if data.DragonGateLootValues and not config.localData then
    local function sharedLootTable(field, fallback)
        local legacy = setmetatable({}, { __index = function(_, item)
            local catalog = DGItemTools and DGItemTools.lootCatalog
            return catalog and catalog[field][item] or fallback[item]
        end })
        return coreClient.loot(field, legacy)
    end
    data.DragonGateObjectCatalog = coreClient.loot("keywords", data.DragonGateObjectCatalog)
    data.DragonGateItemSelectors = sharedLootTable("selectors", data.DragonGateItemSelectors)
    data.DragonGateLootValues = sharedLootTable("values", data.DragonGateLootValues)
end

local game = coreClient.fields("game", makeGameData())
if not config.localData then
    data.DragonGateCombatProfiles = coreClient.fields("combatProfiles", data.DragonGateCombatProfiles)
    data.DragonGateGearReplacement = coreClient.fields("gearReplacement", data.DragonGateGearReplacement)
    if not privateSpells then
        data.DragonGateSpellCatalog = coreClient.fields("spellCatalog", data.DragonGateSpellCatalog)
    end
end

local settings = readJSON("settings.json")
-- Prepared spell numbers belong to the character, even for two Drakes with the same build.
local vigorPreferences = name == "TheHunt" and readJSON("vigor.json") or {}
local function saveVigor(key, enabled, slot)
    local previous = vigorPreferences[key]
    vigorPreferences[key] = { enabled = enabled, slot = slot }
    if writeJSON("vigor.json", vigorPreferences) then return true end
    vigorPreferences[key] = previous
    return false
end

local profiles = data.DragonGateCombatProfiles
local engine
local savedFields = {
    wsetMode = "string", wsetWeaponType = "string", targetMode = "string",
    huntStance = "string", weaponRotationEnabled = "boolean", scoutEnabled = "boolean",
    turnEnabled = "boolean", monLimitEnabled = "boolean", monLimit = "number", groupEnabled = "boolean",
    coinsEnabled = "boolean", itemsEnabled = "boolean", stripEnabled = "boolean", healUpEnabled = "boolean", breakBagsEnabled = "boolean",
    grindGroupEnabled = "boolean", grindAttackEnabled = "boolean",
    grindStripEnabled = "boolean", grindCoinsEnabled = "boolean", grindItemsEnabled = "boolean",
}
if name == "TheHunt" then
    savedFields.walkPreference, savedFields.crowdEnabled = "boolean", "boolean"
end
local defaults = {}
local settingsKey, backpackKey

local function loadSettings()
    if name == "GrindShield" then return end
    local status = gmcp and gmcp.Char and gmcp.Char.Status or {}
    local class, race, path = profiles.identity(status)
    local _, effective = profiles.forIdentity(class, race, path)
    local previousKey = table.concat({race, class, effective}, ":")
    if name == "TheHunt" then
        if type(status.name) ~= "string" or status.name == "" then return false end
        class, race, effective = engine.settingsIdentity()
        if race == "" or (class == "" and race ~= "dragon") then return false end
    end
    local key = table.concat({race, class, effective}, ":")
    if name == "TheHunt" then
        backpackKey = "backpack/" .. status.name:lower()
        engine.backpackEnabled = settings[backpackKey] == true
    end
    if settingsKey == key then return true end
    local switchingProfile = settingsKey ~= nil
    settingsKey = key
    local saved = settings[key]
    if name == "TheHunt" and type(saved) ~= "table" then
        saved = settings[previousKey]
        if type(saved) ~= "table" and race == "dragon" and effective ~= "" then
            -- Older versions saved a dragon before the live stage was known.
            saved = settings[table.concat({race, class, ""}, ":")]
        end
    end
    if type(saved) ~= "table" then saved = {} end
    for field, expectedType in pairs(savedFields) do
        if type(saved[field]) == expectedType then engine[field] = saved[field] else engine[field] = defaults[field] end
    end
    engine.lootEnabled = engine.coinsEnabled or engine.itemsEnabled
    if saved.stripEnabled == nil then engine.stripEnabled = engine.lootEnabled end
    if name == "TheHunt" then
        if switchingProfile and not engine.wsetMode then engine.wsetMode = "auto" end
        engine.syncWset()
    end
    return true
end

local function saveSettings()
    if name == "GrindShield" or not settingsKey then return end
    local snapshot = {}
    for field in pairs(savedFields) do snapshot[field] = engine[field] end
    settings[settingsKey] = snapshot
    if backpackKey then settings[backpackKey] = engine.backpackEnabled == true end
    if not writeJSON("settings.json", settings) then package.say("Could not save settings.") end
end

function package.isRunning()
    if name == "GrindShield" then return engine.isRunning() end
    return engine.running == true
end

local function claim()
    local legacy = (OldCemeteryHunt and OldCemeteryHunt.running)
        or (GrindShield and GrindShield.isRunning and GrindShield.isRunning())
    if legacy then
        package.say("Stop the older local combat script before starting this package.")
        return false
    end
    for otherName, other in pairs(suite.entries) do
        if otherName ~= name and other.isRunning() then
            package.say("Stop " .. otherName .. " before starting " .. name .. ".")
            return false
        end
    end
    return true
end

if data.DragonGateLootWords and not (DGSharedLootWords and DGSharedLootWords.rejected) then
    DGSharedLootWords = data.DragonGateLootWords()
end
engine = makeEngine({ name = name, data = data, game = game, claim = claim, loadSettings = loadSettings, statusBox = coreClient.call("statusBox", makeStatusBox()), version = package.version, stance = (coreClient.module("makeStance", makeStance))(),
    vigorPreferences = vigorPreferences, saveVigor = saveVigor,
    sharedLootWords = DGSharedLootWords, monsterSource = monsterSource })
for field in pairs(savedFields) do defaults[field] = engine[field] end
if name == "TheHunt" then
    -- Apply only to missing values. Explicit profile choices always win.
    defaults.walkPreference, defaults.scoutEnabled, defaults.groupEnabled = true, true, true
    loadSettings()
end

local function character()
    local char = gmcp and gmcp.Char or {}
    local status, vitals = char.Status or {}, char.Vitals or {}
    return status.name, tonumber(vitals.hp)
end

function package.pauseForUpdate()
    local player = character()
    local recovery = engine.recoveryState()
    engine.stop("Paused to apply the update.")
    return { player = player, recovery = recovery, party = engine.party, wasIdle = not recovery }
end

function package.resumeAfterUpdate(session)
    local player, hp = character()
    if not player or player ~= session.player then
        if session.wasIdle then return end
        return package.say("The character changed or cannot continue. Use " .. command .. " start when ready.")
    end
    if session.party then engine.party = session.party end
    if session.wasIdle then return end
    if not hp or hp <= 0 then
        return package.say("The character cannot continue. Use " .. command .. " start when ready.")
    end
    engine.resume(session.recovery)
    if package.isRunning() then package.say("Resumed after the update.") end
end

local hash
local digest = { hex = function(data)
    hash = hash or makeDigest()
    return hash.hex(data)
end }
function package.savePrevious(path, version)
    local file = io.open(path, "rb")
    if not file then return end
    local bytes = file:read(10485761)
    file:close()
    if bytes and #bytes <= 10485760 then writeJSON("previous.json", { version = version, sha256 = digest.hex(bytes) }) end
end
function package.previous() return readJSON("previous.json") end
local updater = coreClient and coreClient.updater(package, makeUpdater, digest)
    or makeUpdater(package, digest)

local abbreviate = coreClient.call("abbreviate", makeAbbreviations())
local styles = "auto status/stats claws bite weapon spells ma brawl missile"

function package.setStyle(style, subtype)
    if not loadSettings() then return package.say("Wait for the character's race and class to load before setting wset.") end
    local problem
    style, problem = abbreviate(style, styles)
    if problem then return package.say(problem) end
    engine.setWset(style, subtype)
    if style ~= "status" then saveSettings() end
end

function package.adoptSettings(legacy)
    if name == "GrindShield" then return end
    if not loadSettings() then return end
    for field, expectedType in pairs(savedFields) do
        if type(legacy[field]) == expectedType then engine[field] = legacy[field] end
    end
    engine.lootEnabled = engine.coinsEnabled or engine.itemsEnabled
    if legacy.stripEnabled == nil then engine.stripEnabled = engine.lootEnabled end
    if engine.wsetMode then engine.setWset(engine.wsetMode, engine.wsetWeaponType) end
    saveSettings()
end

local switches = "on off"
local loot = { "coins items on off", { coins = switches, items = switches } }
local commands = "start stop status/stat stats debug help check update rollback wset turn walking/walk scout rotate monlimit group crowd "
    .. "share loot/looting coins items strip/stripping healup breakbags backpack stance area targets healer vigor"
local arguments = {
    vigor = "auto on off status/stat/stats", start = "all", loot = loot, wset = styles, stance = "auto normal aggressive frenzied careful defensive",
    area = "auto any oak lair", targets = "undead living/non-undead both",
    turn = switches, walking = switches, scout = switches, rotate = switches, monlimit = switches,
    group = switches, crowd = switches, share = "on off status/stats", healer = "off",
    coins = switches, items = switches, strip = switches, healup = switches, breakbags = switches, backpack = switches,
}

function package.run(action, aliasName)
    local problem
    action, problem = abbreviate(action, commands, arguments)
    if problem then return package.say(problem) end
    if config.localData and (action == "check" or action == "update" or action == "rollback") then
        return package.say("This local build uses your development catalogs. Install the public package for GitHub updates.")
    end
    if action == "check" or action == "update" then return updater.fetch(action) end
    if action == "rollback" then return updater.rollback() end
    local style, subtype = action:match("^wset%s+([%a]+)%s*([%w_-]*)$")
    if style and name ~= "GrindShield" then
        return package.setStyle(style, subtype ~= "" and subtype or nil)
    end

    if action == "help" then
        package.say("Version " .. package.version .. ".")
    end
    if action == "help" then
        package.say(command .. " check | update | rollback. Use the script while present at the keyboard.")
    end
    if name == "GrindShield" then return engine.command(action) end
    local loaded = loadSettings()
    engine.command(action, aliasName == "cemhunt" and "cemhunt" or command)
    if loaded and not action:match("^vigor") and action ~= "" and action ~= "status" and action ~= "stats" and action ~= "debug"
        and action ~= "help" and action ~= "start" and action ~= "stop" then
        saveSettings()
    end
end

local uninstallHandler
function package.dispose()
    updater.cancel()
    if name == "GrindShield" then engine.stop("Package unloaded.") else engine.unload() end
    if uninstallHandler then killAnonymousEventHandler(uninstallHandler) end
    suite.entries[name] = nil
    if not suite.entries.TheHunt and not suite.entries.GrindTurning then
        if suite.styleAlias then killAlias(suite.styleAlias); suite.styleAlias = nil end
        suite.styleAbbreviations = nil
        if suite.pausedWset then enableAlias("set weapon type"); suite.pausedWset = nil end
    end
end

suite.entries[name] = package
uninstallHandler = registerAnonymousEventHandler("sysUninstallPackage", function(_, packageName)
    if packageName == name then package.dispose() end
end)

function suite.ensureStyleAlias()
    if (suite.styleAlias and suite.styleAbbreviations) or not (suite.entries.TheHunt or suite.entries.GrindTurning)
        or (OldCemeteryHunt and OldCemeteryHunt.wsetAlias) then return end
    if suite.styleAlias then killAlias(suite.styleAlias) end
    suite.styleAbbreviations = true
    if isActive("set weapon type", "alias") > 0 then
        disableAlias("set weapon type")
        suite.pausedWset = true
    end
    suite.styleAlias = tempAlias(
        [[(?i)^wset[ \t]+(missiless|missiles|weaponss|brawlss|missile|missils|spellss|statuss|weapons|autoss|bitess|brawls|clawss|missil|missis|spells|statss|status|weapon|weapos|autos|bites|brawl|braws|claws|missi|misss|spell|spels|stats|statu|weapo|weaps|auto|auts|bite|bits|bras|braw|clas|claw|mass|miss|spel|spes|stas|stat|weap|weas|aut|bit|bra|cla|mas|mis|spe|sta|wea|ma)(?:[ \t]+([a-z0-9_-]+))?[ \t]*$]],
        function()
            local hunt, turning = suite.entries.TheHunt, suite.entries.GrindTurning
            local active = turning and turning.isRunning() and turning or hunt or turning
            if active then active.setStyle(matches[2]:lower(), matches[3]) end
        end)
end
suite.ensureStyleAlias()
