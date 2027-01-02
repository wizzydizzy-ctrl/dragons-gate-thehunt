-- Keep the DragonGate shared Lua files and catalogs beside this file.
-- thehunt start       Hunt mapped mobs in any area. Walking and scouting start on for new profiles.
-- thehunt status      Show the current target or recovery state.
-- thehunt stats       Show the current or last session's results.
-- thehunt debug       Show the last command, waiting reason and time left.
-- thehunt stop        Stop the hunt.
-- thehunt walking     Toggle automatic walking. Add on or off to set it explicitly.
-- thehunt stance NAME Choose a hunting stance. Accepts prefixes such as fren or agg.
-- thehunt monlimit on|off Set the monster-count retreat toggle.
-- thehunt monlimit NUMBER Set the maximum number of living monsters to fight.
-- thehunt vigor NUMBER|auto|on|off|status   Select the Vigor slot for this character.
-- thehunt healer NAME|off Identify a group healer whose class is hidden by their title.
-- thehunt turn        Toggle Turn Undead. Add on or off to set it explicitly.
-- thehunt group       Toggle combat with confirmed groupmates present. Defaults to on.
-- Collect enabled loot before attacking the next mob, including in groups.
-- thehunt crowd       Toggle retreat at 5+ living mobs when leading without a healer. Defaults to off.
-- Auto-walk and pursuit wait while a groupmate in the room is seated or resting.
-- In a clear room, rest with your leader or followers. Stand at full HP or when they stand.
-- Fighters defend confirmed groupmates when a monster attacks them.
-- thehunt share       Toggle combat with anyone present. Resets off on each hunt start.
-- thehunt share NAME  Allow one named player in this room until you leave or stop.
-- thehunt share off   Turn sharing off and clear the room exception.
-- thehunt loot        Toggle stripping and ground pickups. Defaults to on.
-- thehunt strip       Toggle corpse stripping independently of pickups.
-- thehunt loot coins  Toggle loose coin pickup.
-- thehunt loot items  Toggle item pickup and emptying containers stripped from orks.
-- thehunt targets undead|living|both  Choose which mobs to attack. Defaults to both.
-- cemhunt start       Start the original Old Cemetery-only mode.
-- grindturning start  Train on undead as a Cleric.
-- grindturning attack Toggle attacks. Add on or off to set it explicitly.
-- With attacks off, GrindTurning keeps turning immobilized undead.
-- GrindTurning trains with other players present and skips Righteous Globe.
-- GrindTurning picks up silver coins in skeleton rooms. Use grindturning loot to toggle.
-- Turn Undead defaults to on for clerics. Other classes attack undead directly.
-- Grave robbers are living and use the selected attack style.
-- Skip collared pets and any target whose command keyword could select a pet.
-- With healup on, recover above 85% HP in a clear room.
-- TheHunt recovers below 20 fatigue in a clear room or below 5 during combat.
-- Dragons use Vigor at 20 fatigue or less during combat, then let it pulse.
-- Heart Clerics sit and use Lay Hands at 50 HP or less and resume above 80%.
-- Fighters use First Aid during clear-room recovery.
-- Strip corpses and collect ground loot before combat, recovery or movement.
-- With item pickup on and breakbags off, pack loose loot into carried containers in every area.
-- In group mode, Heart Clerics check groupmates every 8 seconds in combat and when the room clears.
-- Follow-up checks in quiet rooms wait 20 seconds, including after moving to another empty room.
-- Heal pale or worse groupmates, and use Vigor for fatigued, haggard, or exhausted groupmates.
-- Above 90%, restore the previous style. Remove the weapon for claws.
-- Follow a fleeing target before routine health recovery if no other mobs remain.
-- Clerics may use healing and vigor magic. Dragons may use Dragon Vigor.
-- Confirm missing group information with show follow before passing a player.
-- Emergency escape still works with walking off. Recover in the first mob-free room, even with other players.
-- On a combat rank error, use tac for a single mob. Otherwise try retreat first.
-- wset auto follows GMCP weapon readiness. Explicit styles such as bite override auto.
-- With wset spells, use the highest estimated DPS and break ties by fatigue cost.
-- Keep Righteous Globe up for Turn Undead and automatic movement when it can be cast.
-- Save runes with fewer than 10 weaves by switching to another eligible spell.
-- A readied weapon switches spell mode to kill and prevents Heal and Vigor.
-- Save the script, then start it from the player profile. No separate triggers required.

local options = ...
local packaged = type(options) == "table" and options or nil
local stance = packaged and packaged.stance
local source = debug.getinfo(1, "S").source
local file = source:match("^@(.+)")
local directory = file and (file:match("^(.*[/\\])") or "./")
local function loadData(name)
    if packaged then return assert(packaged.data[name]) end
    return assert(loadfile(assert(directory, "Load TheHunt from its Lua file.") .. name .. ".lua"))()
end
local catalog = loadData("DragonGateSpellCatalog")
local monsterKeywords = loadData("DragonGateMonsterCatalog")
local objectKeywords = loadData("DragonGateObjectCatalog")
local lootValues = packaged and packaged.data.DragonGateLootValues or {}
if not packaged and directory then
    local loadValues = loadfile(directory .. "DragonGateLootValues.lua")
    if loadValues then lootValues = loadValues() end
end
local combatProfiles = loadData("DragonGateCombatProfiles")
local gearReplacement = loadData("DragonGateGearReplacement")
local itemSelectors = packaged and packaged.data.DragonGateItemSelectors or {}
local sharedLootWords = packaged and packaged.sharedLootWords


-- Preserve the callable hunt until the replacement has registered its handlers.
local previousHunt = not packaged and OldCemeteryHunt or nil
local permanentAlias = packaged ~= nil or options == "permanentAlias"
local savedWset = previousHunt and previousHunt.wsetMode
local savedWeaponType = previousHunt and previousHunt.wsetWeaponType
local observedLevels = previousHunt and previousHunt.spellcastingLevels or {}
local pendingSkill = previousHunt and previousHunt.pendingSkill or {}
local dragonPaths = previousHunt and previousHunt.dragonPaths or {}
local observedDeities = previousHunt and previousHunt.observedDeities or {}
local turnEnabled = not previousHunt or previousHunt.turnEnabled ~= false
local targetMode = previousHunt and previousHunt.targetMode or "both"
local grindLootEnabled = true
if previousHunt then
    if previousHunt.grindLootEnabled ~= nil then
        grindLootEnabled = previousHunt.grindLootEnabled
    else
        grindLootEnabled = previousHunt.silverLootEnabled ~= false
    end
end
local grindStripEnabled = grindLootEnabled
if previousHunt and previousHunt.grindStripEnabled ~= nil then
    grindStripEnabled = previousHunt.grindStripEnabled
end
local hunt = { events = {}, paused = {}, wsetMode = savedWset, wsetWeaponType = savedWeaponType,
    permanentAlias = permanentAlias, turnEnabled = turnEnabled, spellcastingLevels = observedLevels,
    pendingSkill = pendingSkill, dragonPaths = dragonPaths, observedDeities = observedDeities, targetMode = targetMode,
    groupEnabled = previousHunt and previousHunt.groupEnabled == true or false,
    healUpEnabled = not previousHunt or previousHunt.healUpEnabled ~= false,
    grindGroupEnabled = previousHunt and previousHunt.grindGroupEnabled == true or false,
    monLimitEnabled = previousHunt and previousHunt.monLimitEnabled == true or false,
    monLimit = previousHunt and previousHunt.monLimit or 3,
    crowdEnabled = false,
    huntStance = previousHunt and previousHunt.huntStance or "auto",
    weaponRotationEnabled = previousHunt and previousHunt.weaponRotationEnabled,
    scoutEnabled = previousHunt and previousHunt.scoutEnabled == true or false,
    namedHealer = previousHunt and previousHunt.namedHealer,
    lootEnabled = not previousHunt or previousHunt.lootEnabled ~= false,
    breakBagsEnabled = previousHunt and previousHunt.breakBagsEnabled == true or false,
    grindAttackEnabled = not previousHunt or previousHunt.grindAttackEnabled ~= false,
    grindStripEnabled = grindStripEnabled,
    party = previousHunt and previousHunt.party or { followers = {} },
    righteousGlobe = previousHunt and previousHunt.righteousGlobe }
hunt.stripEnabled = hunt.lootEnabled
if previousHunt and previousHunt.stripEnabled ~= nil then hunt.stripEnabled = previousHunt.stripEnabled end
for _, field in ipairs({ "grindCoinsEnabled", "grindItemsEnabled" }) do
    hunt[field] = grindLootEnabled
    if previousHunt and previousHunt[field] ~= nil then hunt[field] = previousHunt[field] end
end
for _, field in ipairs({ "coinsEnabled", "itemsEnabled" }) do
    hunt[field] = hunt.lootEnabled
    if previousHunt and previousHunt[field] ~= nil then hunt[field] = previousHunt[field] end
end

local settings = {
    sitBelow = 0.33,
    resumeAt = 0.80,
    emptyRoomGoal = 0.85,
    retreatAtHP = 50,
    crowdRetreatAt = 5,
    fightWhileRecoveringAbove = 0.50,
    clearRoomFatigue = 20,
    combatFatigue = 5,
    dragonCombatVigorFatigue = 20,
    restoreStyleAbove = 0.90,
    spellRetry = 12,      -- Minimum seconds between attempts of the same spell
    reserveWeaves = 10,
    recoveryReplyTimeout = 12,
    recoveryQueueGrace = 5,
    roomReplyTimeout = 3,
    scoutReplyTimeout = 4,
    scoutDrainDelay = 0.75,
    scoutRetryDelay = 10,
    scoutRecentRooms = 6,
    scoutNightStarts = 20,
    scoutDayStarts = 6,
    dragonVigorPulseWindow = 18,
    dragonDartFlightWindow = 9,
    combatReplyTimeout = 10,
    defendRetryDelay = 8,
    snarlingCorpseMemory = 120,
    runeRefreshInterval = 60,
    actionReplyDelay = 0.12,
    lootReplyDelay = 0.25,
    lootQueueDelay = 1,
    lootSlotLimit = 24, -- Equipped plus carried. Leave the last slot available for gear swaps.
    lootSlotRecheck = 30, -- Only when a cached limit blocks a container in another room.
    lootReplyTimeout = 12,
    targetRetryDelay = 3,
    rankReplyDelay = 0.10,
    rangeReplyTimeout = 0.75,
    rankCommandTimeout = 3,
    tacticalReplyTimeout = 1.5,
    chaseInspectTimeout = 2.5,
    groupDiagnosisInterval = 18,
    quietDiagnosisInterval = 40,
    diagnosisFollowUpInterval = 8,
    urgentDiagnosisInterval = 4,
    heavyGroupDamage = 15,
    diagnosisReplyTimeout = 1.5,
    globeReplyGrace = 4,
    globeRetryDelay = 30,
}

local attackVerbs = {
    claws = "claw", bite = "bite", weapon = "kill", missile = "fire",
    brawl = "punch", ma = "martial backhand at",
}
local naturalAttackVerbs = { breathe = "breathe", sting = "sting" }
local attackReplyVerbs = { claw = true, bite = true, punch = true, swing = true, engage = true,
    try = true, fire = true, shoot = true, backhand = true, kick = true, strike = true }
local styleAliases = { claw = "claws", spell = "spells" }

local function runeKey(name)
    return name:lower():gsub("%-", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
end

local spellsByName, spellRunes, distributions = {}, {}, {}
function hunt.refreshSpellCatalog()
    if hunt.spellRecords == catalog.records then return end
    hunt.spellRecords = catalog.records
    hunt.vigorRecords = {}
    spellsByName, spellRunes = {}, {}
    for _, spell in ipairs(hunt.spellRecords) do
        local key = spell.name:lower()
        if not spellsByName[key] then spellsByName[key] = {} end
        table.insert(spellsByName[key], spell)
        if (spell.event == 21 or spell.secondaryEvent == 21) and not spell.harmful then
            table.insert(hunt.vigorRecords, spell)
        end
        local runes = {}
        for _, label in ipairs(spell.runes or {}) do
            local name = label:match("^%d+%s+–%s+(.+)$")
            if name then runes[#runes + 1] = runeKey(name) end
        end
        spellRunes[spell] = runes
    end
end

hunt.refreshSpellCatalog()

local function rollDistribution(dice, sides)
    local key = dice .. "d" .. sides
    if distributions[key] then return distributions[key] end
    local outcomes = { [0] = 1 }
    for _ = 1, dice do
        local nextRoll = {}
        for total, count in pairs(outcomes) do
            for roll = 1, sides do
                local sum = total + roll
                nextRoll[sum] = (nextRoll[sum] or 0) + count
            end
        end
        outcomes = nextRoll
    end
    distributions[key] = outcomes
    return outcomes
end

-- Known undead from the existing cemetery hunts. The monster list has no undead flag.
local cemeteryUndead = {
    ["lesser spirit"] = "spirit",
    ["lesser wight"] = "wight",
    skeleton = "skeleton",
    haunt = "haunt",
    ghoul = "ghoul",
    zombie = "zombie",
    ["flesh-eating zombie"] = "zombie",
}

-- The monster dump has no undead flag. Classify explicit undead names for filtering.
local undeadKeywords = {
    banshee = true, ghast = true, ghost = true, ghoul = true, lich = true, mummy = true,
    revenant = true, skeleton = true, specter = true, spectre = true, undead = true,
    vampire = true, wight = true, wraith = true, zombie = true,
}

local function classifiedUndead(name, keyword)
    return cemeteryUndead[name] ~= nil or undeadKeywords[keyword] == true
        or name:match("%f[%a]undead%f[%A]") ~= nil or name:match("%f[%a]zombie%f[%A]") ~= nil
        or name:match("%f[%a]skeleton%f[%A]") ~= nil
end

local function targetAllowed(isUndead)
    if hunt.grindTurning then return isUndead end
    return hunt.targetMode == "both" or (isUndead and hunt.targetMode == "undead")
        or (not isUndead and hunt.targetMode == "living")
end

-- These groups can send commands that interrupt combat or seated recovery.
local competingTriggers = { "Grinding", "Looking", "Lay hands", "First Aid", "stand" }
local opposites = {
    north = "south", south = "north", east = "west", west = "east",
    northeast = "southwest", southwest = "northeast", northwest = "southeast", southeast = "northwest",
    up = "down", down = "up",
}
local shortDirections = {
    n = "north", s = "south", e = "east", w = "west", ne = "northeast", nw = "northwest",
    se = "southeast", sw = "southwest", u = "up", d = "down",
}
hunt.lairExits = {
    [7953] = { northeast = 7954, northwest = 7955 },
    [7954] = { north = 7959, northeast = 7960, east = 7961, southwest = 7953 },
    [7955] = { southeast = 7953, west = 7956, northwest = 7957 },
    [7956] = { east = 7955 },
    [7957] = { southeast = 7955 },
    [7958] = {},
    [7959] = { north = 7962, south = 7954 },
    [7960] = { north = 7963, southwest = 7954 },
    [7961] = { west = 7954 },
    [7962] = { east = 7963, south = 7959 },
    [7963] = { south = 7960, west = 7962 },
}
function hunt.inOrkLair(id)
    return hunt.lairExits[id] ~= nil
end

function hunt.lairInnerDoor(room)
    if room == 7955 then return 7958 end
    if room == 7958 then return 7955 end
end

local function huntAreaStatus()
    if hunt.allMobs and hunt.oakPatrol then
        return hunt.oakPatrol.kind == "lair" and "Hunting Ork Lair rooms 7953–7963."
            or "Hunting Oak Woods and the two clearings."
    end
    return hunt.allMobs and "Hunting mapped mobs in any area." or "Old Cemetery mode enabled."
end

local pickupOrder = { "coin", "bag", "pouch", "sack", "box", "coffer", "chest", "torture" }
local containerKeywords = { basket = true, bag = true, pouch = true, beltpouch = true, sack = true, carry = true,
    box = true, strongbox = true, coffer = true, chest = true, satchel = true, backpack = true, knapsack = true }
local grindGearOrder = {
    "dark oiled leather breastplate",
    "bronze studded buckskin armor",
    "light slick hard snakeskin vest",
    "coat of arms emblazoned iron shield",
    "thick banded bamboo armor",
    "soft brown doeskin armor",
}
-- Ground selectors from player logs and descriptive alternatives for known misses.
local groundLootKeywords = {
    ["ancient jade eyed jackal sigil"] = "eyed",
    ["copper fishing spear"] = "fishing",
    ["cracked ruddy clay pottery shard"] = "pottery",
    ["crude hand-carved ebony snake figurine"] = "snake",
    ["double-edged copper war blade"] = "war",
    ["emerald owl figurine"] = "owl",
    ["finely detailed steelwood owl totem"] = "owl",
    ["frilly black lace barmaid's frock"] = "barmaid's",
    ["glistening pear cut gem"] = "pear",
    ["glowing holy mark of odarous"] = "mark",
    ["hand-carved mahogany stirring spoon"] = "stirring",
    ["iron frying pan"] = "frying",
    ["large barrel of water"] = "barrel",
    ["light battle scarred ebony parrying shield"] = "parrying",
    ["long curved bone nose piercing"] = "nose",
    ["miniature snarling coral tiger medallion"] = "tiger",
    ["short gold hatpin"] = "gold",
    ["short iron frying pan"] = "frying",
    ["short simple wooden throwing dagger"] = "throwing",
    ["shredded green burlap falconer's gloves"] = "falconer's",
    ["simple wooden parrying dagger"] = "parrying",
    ["slightly burnt cotton pot holders"] = "pot",
    ["small iron animal snare"] = "animal",
    ["small iron cooking pot"] = "cooking",
    ["small quartz divining amulet"] = "divining",
    ["smooth white sharpening stone"] = "sharpening",
    ["square headed copper war hammer"] = "war",
    ["steel tipped leather torture whip"] = "torture",
    ["stone tribal pendant"] = "tribal",
    ["swirled pearlescent nautilus shell"] = "nautilus",
    ["tall white cotton chef's hat"] = "chef's",
    ["tattered vellum restaurant menu"] = "restaurant",
    ["thick leather bound journal"] = "bound",
    ["tiny singing ivory bluebird statue"] = "bluebird",
    ["worn leather money belt"] = "money",
    ["yellow suede chamois gloves"] = "glove",
}
local excludedLootWords = {
    all = true, everything = true, anything = true, any = true, coin = true, coins = true,
    ["and"] = true, of = true, with = true, from = true, ["for"] = true, ["in"] = true, on = true,
    the = true, some = true, open = true, closed = true, broken = true, locked = true,
}
local groundLootFallbacks = {
    ["glistening pear cut gem"] = "glistening",
    ["light battle scarred ebony parrying shield"] = "ebony",
    ["small iron animal snare"] = "iron",
}
local consumableLoot = {
    ["acorn"] = true,
    ["ancient dusty cask of aged brandy"] = true,
    ["bag of oliphant feed"] = true,
    ["black black mold"] = true,
    ["black mold"] = true,
    ["blood-stained rotting severed hand"] = true,
    ["bloody hound leg"] = true,
    ["blue berry"] = true,
    ["bottle of fragrant cognac"] = true,
    ["bottle of saldean rum"] = true,
    ["bright lavender coneflower"] = true,
    ["bright orange pumpkin"] = true,
    ["bright red apple"] = true,
    ["bright red strawberry"] = true,
    ["brown paper sack"] = true,
    ["brown potato"] = true,
    ["brown speckled berries"] = true,
    ["bunch of orange carrots"] = true,
    ["cheap tankard of foaming ale"] = true,
    ["chocolate covered fire ants"] = true,
    ["clay bottle of whiskey"] = true,
    ["cold cherry tart"] = true,
    ["cracked fluted crystal wine glass"] = true,
    ["crushed white willow bark"] = true,
    ["cured piece of zombie heart"] = true,
    ["cute chocolate bunny"] = true,
    ["delicious red apple"] = true,
    ["dented tin cup"] = true,
    ["dried piece of zombie heart"] = true,
    ["dried smoked lizard jerkey"] = true,
    ["elven waybread"] = true,
    ["empty crystal decanter"] = true,
    ["faded blue bucket"] = true,
    ["faintly glowing cup of psycian tea"] = true,
    ["flagon of odiern juice"] = true,
    ["flaked green and black spices"] = true,
    ["fragrant colorful blossom"] = true,
    ["fresh baked apple pie"] = true,
    ["fresh bloody goat leg"] = true,
    ["fresh fish"] = true,
    ["fresh fresh fish"] = true,
    ["giant bright orange pumpkin"] = true,
    ["giant bright red strawberry"] = true,
    ["giant brown potato"] = true,
    ["glistening yellowed fungus"] = true,
    ["golden cask of fine wine"] = true,
    ["goo"] = true,
    ["gooey jar of thick red blood"] = true,
    ["green head of lettuce"] = true,
    ["hard rations"] = true,
    ["herbs"] = true,
    ["highly green gold sprig of reduxa"] = true,
    ["honey glazed roasted almonds"] = true,
    ["intricately carved beer stein"] = true,
    ["jerkey"] = true,
    ["jerky"] = true,
    ["large barrel of water"] = true,
    ["large blackberry glazed rainbow trout"] = true,
    ["large bright orange pumpkin"] = true,
    ["large bright red strawberry"] = true,
    ["large brown potato"] = true,
    ["large clay jug of dragon ale"] = true,
    ["large green head of lettuce"] = true,
    ["large red pewter tankard of hithual ale"] = true,
    ["large tin cup"] = true,
    ["large waterskin"] = true,
    ["leaves"] = true,
    ["leg"] = true,
    ["meat"] = true,
    ["mint leaf"] = true,
    ["moldy leftovers"] = true,
    ["moldy rotting fingernails"] = true,
    ["moldy saldean cheese"] = true,
    ["mug of coffee"] = true,
    ["muldavia root"] = true,
    ["old green biscuit"] = true,
    ["orange carrot"] = true,
    ["pale green coral wafer"] = true,
    ["paper wrapped jar of moonshin"] = true,
    ["paper wrapped moonshine jar"] = true,
    ["piece of golden bread"] = true,
    ["rat carcass"] = true,
    ["raw landshark filet"] = true,
    ["red and white candy cane"] = true,
    ["red berry"] = true,
    ["ripe orange mango"] = true,
    ["roasted haunch of venison"] = true,
    ["rotten nasty strawberry"] = true,
    ["rotten orange pumpkin"] = true,
    ["rotting brown potato"] = true,
    ["rotting green head of lettuce"] = true,
    ["rotting green skunk cabbage"] = true,
    ["rotting severed arm"] = true,
    ["rotting smelly carrot"] = true,
    ["shimmering white fungus"] = true,
    ["shiny red apple with a worm"] = true,
    ["slice of plum pie"] = true,
    ["slimy insect carcass"] = true,
    ["slowly pulsating heart"] = true,
    ["small canteen"] = true,
    ["small cup of green tea"] = true,
    ["small glass jigger of rotgut x"] = true,
    ["small glass jigger of rotgut xx"] = true,
    ["small glass jigger of rotgut xxx"] = true,
    ["small rich liquid filled chocolate"] = true,
    ["small silver shot glass"] = true,
    ["small sticky web sac"] = true,
    ["smelly green wheel of cheese"] = true,
    ["smelly rotten piece of carrion"] = true,
    ["soap on a rope"] = true,
    ["stained-glass vial of elvish water"] = true,
    ["stale bread"] = true,
    ["steak"] = true,
    ["steaming mug of mushroom brew"] = true,
    ["sticky blackened fungus"] = true,
    ["sugary white marshmallow snowflake"] = true,
    ["swirled blue and white peppermint stick"] = true,
    ["tasty square oatmeal ration bar"] = true,
    ["usilus sprig"] = true,
    ["vomit"] = true,
    ["wad of tobacco"] = true,
    ["warm creamy mug of hot chocolate"] = true,
    ["wild saldaean mushrooms"] = true,
    ["wild saldean mushrooms"] = true,
    ["wing"] = true,
    ["yellowed fungus"] = true,
    ["yellowed yellowed fungus"] = true,
}
local priorityLoot = {}
for _, keyword in ipairs(pickupOrder) do priorityLoot[keyword] = true end
local serverTimedActions = {
    attack = true, defend = true, turn = true, strip = true, treat = true, heal = true, vigor = true,
    strengthen = true,
    globe = true, ["lay hands"] = true,
}

local function message(text, label)
    echo("\n[" .. (label or (packaged and packaged.name) or (hunt.grindTurning and "GrindTurning" or "TheHunt"))
        .. "] " .. text .. "\n")
end

local function vitals()
    local char = (gmcp and gmcp.Char) or {}
    return char.Vitals or {}, (char.Status or {}).name
end

local function selectedStyle()
    if hunt.wsetMode then return hunt.wsetMode end
    local stage = hunt.dragonHuntStage()
    if stage == "dragon/1st" or stage == "" then return "auto" end
    -- Honor a style already selected before this script was loaded.
    if claws == true then return "claws" end
    if bite == true then return "bite" end
    if weapon == true then return "weapon" end
    if missile == true then return "missile" end
    if brawl == true then return "brawl" end
    if ma == true then return "ma" end
    if spells == true then return "spells" end
    return "auto"
end

local function effectiveStyle(mode, readied)
    if (mode == "auto" or mode == "weapon") and not hunt.grindTurning and hunt.practiceStyle and hunt.weaponRotationEnabled ~= false
        and (hunt.weaponRotationEnabled == true or hunt.inMercenaryYard()) then return hunt.practiceStyle end
    if mode == "spells" then
        if readied == true then return "weapon" end
        if readied == false then return "spells" end
        return nil
    end
    if mode == "auto" or mode == "weapon" then
        if readied == true then return "weapon" end
        if readied == false then
            local stage = hunt.dragonHuntStage()
            if stage == "dragon/1st" then return "spells" end
            if stage ~= "" then return "claws" end
        end
        return nil
    end
    return mode
end

local function syncWset()
    if not hunt.wsetMode then return end
    if packaged and packaged.name == "TheHunt" then
        local turning = DGCombatPackages.entries.GrindTurning
        if turning and turning.isRunning() then return end
    end
    local data = vitals()
    local style = effectiveStyle(hunt.wsetMode, data.weapon_readied)
    claws, bite, weapon = style == "claws", style == "bite", style == "weapon"
    missile, brawl, ma, spells = style == "missile", style == "brawl", style == "ma", style == "spells"
    weaponType = weapon and hunt.wsetWeaponType or nil
end
hunt.syncWset = syncWset

local function wsetStatus()
    local data = vitals()
    local readied = data.weapon_readied
    local mode = selectedStyle()
    local style = effectiveStyle(mode, readied)
    local equipment = readied == true and "weapon ready" or readied == false and "no weapon ready" or "weapon readiness unknown"
    local waiting = readied == false and hunt.dragonHuntStage() == "" and "waiting for dragon stage" or "waiting for GMCP"
    return "wset " .. mode .. " (" .. equipment .. ") -> " .. (style or waiting)
end

function hunt.setWset(mode, subtype)
    if type(mode) ~= "string" then return end
    mode = mode:lower()
    mode = styleAliases[mode] or mode
    if mode == "status" then message(wsetStatus()); return end
    if mode ~= "auto" and mode ~= "spells" and not attackVerbs[mode] then return end

    hunt.fatigueFallback, hunt.styleFallback = nil, nil
    hunt.practiceStyle = nil
    hunt.wsetMode = mode
    hunt.wsetWeaponType = mode == "weapon" and type(subtype) == "string" and subtype:lower() or nil
    syncWset()
    message(wsetStatus())
end

local function roomId()
    local room = gmcp and gmcp.Room and gmcp.Room.Info
    return room and tonumber(room.num)
end

local function normalized(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$"):lower() or ""
end

local function characterHud(name)
    if packaged and packaged.game then return packaged.game.characterState(name) end
    local controller = DGHUD and DGHUD.controller
    local state = controller and controller.last_state
    if state and state.character and normalized(state.character.name) == name then return state, controller end
end

local function characterIdentity(name, state)
    local status = gmcp and gmcp.Char and gmcp.Char.Status or {}
    local displayed = state and state.character
    return combatProfiles.identity(status, displayed, dragonPaths[name])
end

function hunt.settingsIdentity()
    local _, name = vitals()
    local key = normalized(name)
    local class, race, subclass = characterIdentity(key, characterHud(key))
    if race == "dragon" and subclass ~= "" then dragonPaths[key] = subclass end
    local _, path = combatProfiles.forIdentity(class, race, subclass)
    return class, race, path
end

function hunt.dragonHuntStage()
    if hunt.grindTurning or (packaged and packaged.name ~= "TheHunt") then return end
    local _, name = vitals()
    local nameKey = normalized(name)
    local _, race, path = characterIdentity(nameKey, characterHud(nameKey))
    if race == "dragon" then return path end
end

function hunt.gameIsNight(state)
    local gameTime = state and state.clock and state.clock.game_time
    if type(gameTime) == "string" then
        local hour, minute, suffix = gameTime:match("^(%d%d?):(%d%d) ([AP]M)$")
        hour, minute = tonumber(hour), tonumber(minute)
        if hour and hour >= 1 and hour <= 12 and minute < 60 then
            hour = hour % 12 + (suffix == "PM" and 12 or 0)
            return hour >= settings.scoutNightStarts or hour < settings.scoutDayStarts
        end
    end
    if hunt.daylightPeriod then return hunt.daylightPeriod == "Night" end
end

function hunt.scoutBlockedAtNight()
    local _, name = vitals()
    local nameKey = normalized(name)
    local state = characterHud(nameKey)
    local _, race = characterIdentity(nameKey, state)
    local hasNightVision = combatProfiles.hasNightVision
    if race == "" then return false end
    if hasNightVision then
        if hasNightVision(race) then return false end
    elseif race == "leuian" or race == "hithual" or race == "wyrm" or race:find("dragon", 1, true) then
        return false
    end
    return hunt.gameIsNight(state) == true
end

local function currentClass(name)
    local nameKey = normalized(name)
    return (characterIdentity(nameKey, characterHud(nameKey)))
end

local function observeCharacter(line)
    local level = line:match("^%*?Spellcasting%s+%d+%s+(%d+)$")
    local trained = line == "There you are given advanced instruction in the Spellcasting skill until your return."
    if line:find("You are ", 1, true) then
        line = line:gsub("^%[%d+%] %d+/%d+ hp, %d+/%d+ ftg%s*>%s*", ""):gsub("^>%s*", "")
    end
    local lookingAtSelf = line:match("^You are %S+ .-stage,?%s+[%a ',-]-Dragon%.")
    local deity = line:match("^You are an? .- follower of (.-)%.$")
        or (line == "You have not yet dedicated to a deity." and "none")
    local favors = tonumber(line:match("^You have earned (%d+) favors?%.$"))
    if not level and not trained and not lookingAtSelf and not deity and not favors then return end
    local _, name = vitals()
    name = normalized(name)
    if name == "" then return end
    if level then
        observedLevels[name], pendingSkill[name] = tonumber(level), nil
    elseif trained then
        observedLevels[name], pendingSkill[name] = nil, true
    elseif deity then
        observedDeities[name], hunt.nextReligionCheck = normalized(deity), nil
        hunt.faithReport = { name = name, deity = normalized(deity), checkedAt = getEpoch() }
    elseif favors and hunt.faithReport and hunt.faithReport.name == name
        and getEpoch() - hunt.faithReport.checkedAt < 5 then
        hunt.faithReport.favors = favors
    elseif normalized(line):find("you are " .. name .. " ", 1, true) == 1 then
        dragonPaths[name] = combatProfiles.dragonPath(line) or dragonPaths[name]
        if packaged and packaged.name == "TheHunt" then packaged.loadSettings() end
    end
end

local function spellcastingLevel(name, state)
    if observedLevels[name] then return observedLevels[name] end
    if pendingSkill[name] then return end
    local skills = state and state.skills and state.skills.items or {}
    for _, skill in ipairs(skills) do
        if skill.name == "Spellcasting" and tonumber(skill.level) then return tonumber(skill.level) end
    end
end

local function validSlot(value)
    local slot = tonumber(value)
    if slot and slot >= 1 and slot <= 9999 and slot % 1 == 0 then return slot end
end

local function permissionAllows(value, current)
    if not value or value == "Any" then return true end
    for entry in value:gsub("  +", "\n"):gmatch("[^\n]+") do
        if normalized(entry) == current then return true end
    end
    return false
end

local function inferredSubclass(class, prepared)
    local path
    for _, item in ipairs(prepared) do
        for _, spell in ipairs(spellsByName[normalized(item.name)] or {}) do
            local restricted = normalized(spell.subclass)
            if normalized(spell.class) == class and restricted:match("^[a-z]+/[a-z%-]+$") then
                if path and path ~= restricted then return end
                path = restricted
            end
        end
    end
    return path
end

local function expectedDamage(spell, level)
    local dice, sides, base, perLevel, cap = spell.dice, spell.sides, spell.base, spell.perLevel, spell.cap
    if not dice then
        local d, s, b, p, c = (spell.damage or ""):match("^(%d+)d(%d+)([+-]%d+) %+([%d.]+)/lvl %(Max: (%d+)%)$")
        if not d then return 0 end
        dice, sides, base, perLevel, cap = tonumber(d), tonumber(s), tonumber(b), tonumber(p), tonumber(c)
    end
    local adjustment = base + math.floor(perLevel * level)
    if dice == 0 then return math.min(cap, adjustment) end
    local total = 0
    for roll, count in pairs(rollDistribution(dice, sides)) do
        total = total + math.min(cap, roll + adjustment) * count
    end
    return total / sides ^ dice
end

local function preparedCorridors(name, state)
    local prepared = state and state.spells
    if hunt.recognizedCorridors and hunt.corridorCharacter == name then return hunt.recognizedCorridors end
    if prepared and prepared.known then return prepared.items or {} end
end

local function characterProfile(name, state, prepared)
    state = state or characterHud(name)
    local class, race, subclass = characterIdentity(name, state)
    local inferred
    if subclass == "" and race ~= "dragon" then
        local corridors = prepared or preparedCorridors(name, state)
        if corridors and #corridors > 0 then inferred = inferredSubclass(class, corridors) end
    end
    local profile, path = combatProfiles.forIdentity(class, race, subclass, inferred)
    return profile, class, race, path
end

local function characterDeity(name, state)
    local status = gmcp and gmcp.Char and gmcp.Char.Status or {}
    local deity = normalized(status.deity)
    if deity == "" then deity = observedDeities[name] or normalized(state and state.character.deity) end
    return deity
end

local function spellEligibility(name, state, level, prepared)
    local _, class, race, subclass = characterProfile(name, state, prepared)
    local deity = characterDeity(name, state)
    return function(spell)
        return spell.level <= level and spell.excludeRace ~= race
            and permissionAllows(spell.class, class) and permissionAllows(spell.race, race)
            and permissionAllows(spell.subclass, subclass) and permissionAllows(spell.gods, deity)
    end, subclass
end

local function runesAvailable(spell, counts, minimumWeaves)
    if (hunt.runeBlockedUntil[spell] or 0) > getEpoch() then return false end
    local runes = spellRunes[spell]
    if #runes == 0 or not counts then return false end
    for _, rune in ipairs(runes) do
        if (counts[rune] or 0) < (minimumWeaves or settings.reserveWeaves) then return false end
    end
    return true
end

function hunt.betterAttackSpell(choice, current)
    if not current then return true end
    local difference = choice.dps - current.dps
    if math.abs(difference) > 1e-9 then return difference > 0 end
    return choice.cost < current.cost
end

local function bestSpells(name, state, level, prepared, counts, fatigue)
    local eligible = spellEligibility(name, state, level, prepared)
    local ranged, touch
    for _, item in ipairs(prepared) do
        local slot = validSlot(item.number)
        if slot then
            for _, spell in ipairs(spellsByName[normalized(item.name)] or {}) do
                local cost = hunt.spellCosts[spell.name] or tonumber(spell.cost)
                if spell.attack and eligible(spell) and runesAvailable(spell, counts)
                    and (not fatigue or not cost or cost <= fatigue) then
                    local delay = spell.name == "light dart" and 7.25 or math.max(spell.delay or 0, 3) + 0.25
                    local choice = { slot = slot, delay = delay, record = spell,
                        dps = expectedDamage(spell, level) / delay, cost = cost or math.huge }
                    local existing = spell.touch and touch or (not spell.touch and ranged)
                    if hunt.betterAttackSpell(choice, existing) then
                        if spell.touch then touch = choice else ranged = choice end
                    end
                end
            end
        end
    end
    return ranged, touch
end

function hunt.vigorPreference(name)
    local preferences = packaged and packaged.vigorPreferences
    local saved = preferences and preferences[normalized(name)]
    if type(saved) ~= "table" then return true, nil end
    return saved.enabled ~= false, validSlot(saved.slot)
end

function hunt.vigorLabel(name, slot)
    if not slot then return "Auto" end
    local key = normalized(name)
    local prepared = preparedCorridors(key, characterHud(key))
    if hunt.vigorNeedsReport or not prepared then return slot .. " (unverified)" end
    for _, item in ipairs(prepared) do
        if validSlot(item.number) == slot then
            for _, record in ipairs(spellsByName[normalized(item.name)] or {}) do
                if not record.harmful and (record.event == 21 or record.secondaryEvent == 21) then
                    return slot .. " (" .. record.name .. ")"
                end
            end
            break
        end
    end
    return slot .. " (check info runespells)"
end

function hunt.configureVigor(value)
    local _, name = vitals()
    local key = normalized(name)
    if key == "" then return message("Log in and wait for your character name before setting Vigor.") end
    local enabled, slot = hunt.vigorPreference(key)
    if value ~= "status" then
        if value == "" then enabled = not enabled
        elseif value == "on" or value == "off" then enabled = value == "on"
        elseif value == "auto" then enabled, slot = true, nil
        elseif value:match("^%d+$") and validSlot(value) then enabled, slot = true, validSlot(value)
        else return message("Use thehunt vigor NUMBER|auto|on|off|status. Slots start at 1.") end
        if not packaged.saveVigor(key, enabled, slot) then return message("Could not save Vigor. Keeping the previous setting.") end
        hunt.vigorWarning = nil
    end
    message(name .. " self Vigor " .. (enabled and "ON" or "OFF") .. ", slot " .. hunt.vigorLabel(key, slot) .. ".")
end

function hunt.invalidateCorridors()
    hunt.recognizedCorridors, hunt.corridorReport, hunt.corridorCharacter = nil, nil, nil
    hunt.vigorNeedsReport = true
end

local function observeCorridors(line)
    local _, name = vitals()
    name = normalized(name)
    if line:find("You have prepared the following corridors", 1, true) then
        line = line:gsub("^%[%d+%] %d+/%d+ hp, %d+/%d+ ftg%s*>%s*", ""):gsub("^>%s*", "")
    end
    if line:match("^You have prepared the following corridors%.+$") then
        hunt.invalidateCorridors()
        hunt.corridorCharacter, hunt.corridorReport = name, {}
        return
    end
    local report = hunt.corridorReport
    if not report then return end
    if hunt.corridorCharacter ~= name then hunt.corridorReport = nil; return end
    local number, spell = line:match("^(%d+)%s+(.+)%s+%(%s*[%w_%-]+%s*%)%s*%[[A-Z]%]%s*%d+$")
    if number then
        if #report < 256 then table.insert(report, { number = tonumber(number), name = normalized(spell) }) end
        return
    end
    if line == "None." then report.empty = true; return end
    if (report.empty or #report > 0) and (line == ">" or line:match("^%[%d+%].*hp.*>$")
        or line:match("^You have the following elemental runes") or line:match("^Skill%s+Remain%s+Level$")
        or line == "Standing in this rank is:") then
        hunt.recognizedCorridors, hunt.corridorReport = report, nil
        hunt.vigorNeedsReport = nil
    end
end

local function saveRuneCounts(name, counts)
    hunt.runeCharacter, hunt.runeCounts, hunt.runeReadAt = name, counts, getEpoch()
    hunt.runeCheckUntil, hunt.runeRefreshNeeded = nil, nil
    hunt.runeCheckedAt = hunt.runeReadAt
    hunt.runeFromHud = nil
end

local function invalidateRunes()
    hunt.runeReadAt, hunt.nextRuneCheck, hunt.runeCheckUntil = nil, 0, nil
    hunt.runeInvalidatedAt = getEpoch()
end

local function discardRuneCounts()
    hunt.runeCharacter, hunt.runeCounts, hunt.runeReadAt, hunt.runeHudStamp = nil, nil, nil, nil
    hunt.runeReport, hunt.pendingRuneCast, hunt.runeBlockedUntil = nil, nil, {}
    hunt.runeRefreshNeeded, hunt.runeCheckedAt, hunt.runeInvalidatedAt = nil, nil, nil
    hunt.runeFromHud = nil
end

local function observeRunes(line)
    local _, character = vitals()
    local name = normalized(character)
    if name == "" then return end
    if line == "You have the following elemental runes available to you..." then
        hunt.runeReport = { character = name, counts = {}, rows = false }
        return
    end
    local report = hunt.runeReport
    if report and report.character == name then
        if line == "You may use the following modifier runes upon them..."
            or line == "You may use them with the following shapes..."
            or line == "See INFO RUNESPELLS for memorized corridors." or line == ">"
            or line:match("^%[%d+%].*hp.*>$") then
            hunt.runeReport = nil
            if report.rows then
                saveRuneCounts(name, report.counts)
                return hunt.lastAction == "runes"
            end
            return
        end
        if line == "None." then report.rows = true; return end
        local parsed
        for rune, count in line:gmatch("([%a][%a %-]-)%s+%-%s+(%d+)%s+weaves?%s+remain") do
            report.counts[runeKey(rune)] = tonumber(count)
            report.rows, parsed = true, true
        end
        if parsed then return end
    end

    local cast = hunt.pendingRuneCast
    if not cast or cast.character ~= name or getEpoch() > cast.replyUntil then return end
    local spent = tonumber(line:match("^Weaving those runes cost you (%d+) FPs?%.$"))
    local required = tonumber(line:match("^You need (%d+) fatigue points? for this runespell!%s+Your invocation fails%."))
    local fizzle = line == "You lose control of the runes and they fly apart!"
    if spent or required then
        hunt.spellCosts[cast.record.name] = spent or required
    end
    if fizzle or required or line == "But the runes quickly fly apart after being called!" then
        -- A lost weave can still cost FP and charges. Let its cost line settle the ledger.
        if not fizzle then hunt.pendingRuneCast = nil else cast.failed = true end
        if cast.record.name == "dragon dart" then hunt.dragonDartUntil = nil end
        if cast.record.name == "dragon vigor" then hunt.dragonVigorUntil = nil end
        if cast.kind == "vigor" then hunt.nextVigor = getEpoch() + 0.6 end
        if cast.kind == "heal" then hunt.nextHeal = getEpoch() + 0.6 end
        if cast.kind == "globe" and hunt.righteousGlobe then hunt.righteousGlobe.pendingUntil = nil end
        if cast.groupmate then
            hunt.groupSpellRetry[cast.kind][cast.groupmate] = nil
            local patient = hunt.diagnosedGroup[cast.groupmate]
            if patient then patient[cast.kind] = cast.need end
        end
        hunt.lastRecovery = "Spell failed, checking fatigue"
        if hunt.combatRequest and cast.kind == "attack" then hunt.combatRequest.awaiting = false end
        return true
    end
    if spent then
        if hunt.runeCharacter == name and hunt.runeCounts then
            for _, rune in ipairs(spellRunes[cast.record]) do
                local count = hunt.runeCounts[rune]
                if count then
                    local remaining = math.max(0, count - 1)
                    hunt.runeCounts[rune] = remaining
                    if hunt.grindTurning and cast.kind == "vigor" and count > 0 and remaining <= 2 then
                        hunt.runeRefreshNeeded = true
                    end
                end
            end
        end
        hunt.pendingRuneCast = nil
    elseif line == "You don't have the required runes or charges left to invoke this combination!" then
        invalidateRunes()
        hunt.pendingRuneCast = nil
        hunt.runeBlockedUntil[cast.record] = getEpoch() + settings.runeRefreshInterval
        if cast.record.name == "dragon dart" then hunt.dragonDartUntil = nil end
        if cast.groupmate then
            hunt.groupSpellRetry[cast.kind][cast.groupmate] = nil
            local patient = hunt.diagnosedGroup[cast.groupmate]
            if patient then patient[cast.kind] = cast.need end
        elseif cast.kind == "heal" then
            hunt.nextHeal = 0
        elseif cast.kind == "vigor" then
            hunt.nextVigor = 0
            if cast.record.name == "dragon vigor" then hunt.dragonVigorUntil = nil end
        elseif cast.kind == "globe" and hunt.righteousGlobe then
            hunt.righteousGlobe.pendingUntil = nil
        end
        return true
    end
end

local function sameTacticalRank(controller)
    local tactical = controller and controller.tactical
    if not tactical or type(tactical.status) ~= "function" then return nil, false end
    local status = tactical:status()
    if not status or status.pending or tactical.room ~= hunt.room or status.stale or #(status.ranks or {}) == 0 then
        return nil, status and status.pending
    end
    for _, rank in ipairs(status.ranks) do
        if rank.offset == 0 then
            local total = hunt.liveCounts[hunt.targetDescription] or 1
            for _, group in ipairs(rank.groups) do
                if group.name:lower() == hunt.targetDescription and group.count >= total then return true, status.pending end
            end
            return false, status.pending
        end
    end
    return nil, status.pending
end

local characterWord = "%a[%a'%-]*"

local function currentParty()
    local _, name = vitals()
    local character = normalized(name)
    if character == "" then return end
    if hunt.party.character ~= character then
        hunt.party = { character = character, followers = {} }
    end
    return hunt.party
end

local function observeParty(line)
    local party = currentParty()
    if not party then return end

    if line == "You are not in a group." or line:match("^Your group has %d+ people!$") then
        hunt.rosterDeadline = nil
    end
    local leader = line:match("^You follow (" .. characterWord .. ")%.$")
        or line:match("^You are following (" .. characterWord .. ")%.$")
        or line:match("^You follow (" .. characterWord .. ") .+%.%.%.$")
        or line:match("^You are already following (" .. characterWord .. ")%.$")
    if leader and not leader:match("^%u") then leader = nil end
    if leader then
        hunt.rosterDeadline = nil
        leader = normalized(leader)
        if party.leader ~= leader then party.leader, party.followers = leader, {} end
        return
    end

    local follower = line:match("^(" .. characterWord .. ") is following you[.!]$")
    local otherFollower, followed = line:match("^(" .. characterWord .. ") is following (" .. characterWord .. ")[.!]$")
    if followed and (normalized(followed) == party.leader or normalized(followed) == party.character) then
        follower = otherFollower
    end
    if follower then
        party.followers[normalized(follower)] = true
        hunt.rosterDeadline = nil
        return
    end

    local removed = line:match("^(" .. characterWord .. ") leaves your group%.$")
        or line:match("^(" .. characterWord .. ") leaves the group%.$")
        or line:match("^You remove (" .. characterWord .. ") from your group[.!]$")
    local disbanded = line:match("^(" .. characterWord .. ") disbands %a+ group[.!]$")
    local droppedBy = line:match("^(" .. characterWord .. ") removes you from %a+ group[.!]$")
    if line == "You leave the group." or line == "You disband your group." or line == "You are not in a group."
        or (party.leader and (party.leader == normalized(disbanded) or party.leader == normalized(droppedBy)
            or party.leader == normalized(removed))) then
        party.leader, party.followers = nil, {}
    elseif removed then
        party.followers[normalized(removed)] = nil
    end
end

local function parseRoomPlayers(list)
    -- A truncated or unrecognized roster still counts as occupied.
    if not list or not list:match("%.$") then return nil, nil end
    local names, resting, healers, annotations = {}, {}, {}, {}
    list = list:gsub("%b()", function(annotation)
        annotations[#annotations + 1] = normalized(annotation:sub(2, -2))
        return " @" .. #annotations
    end):gsub("%s*%.$", ""):gsub(",?%s+and%s+", ",")
    for entry in list:gmatch("[^,]+") do
        local description = entry:match("^%s*(.-)%s*$"):gsub("^Guide%s+", "")
        local name = description:match("^(" .. characterWord .. ") the %S")
        if not name then return nil, nil end
        names[#names + 1] = name
        local title = description:match(" the (.+)$"):lower()
        if title:match("%f[%a]cleric%f[%A]") or title:match("%f[%a]healer%f[%A]") then
            healers[normalized(name)] = true
        end
        for index in description:gmatch("@(%d+)") do
            local posture = annotations[tonumber(index)]
            if posture == "seated" or posture == "sitting" or posture == "resting" or posture == "lying down"
                or posture == "sleeping" then resting[normalized(name)] = name end
        end
    end
    if #names > 0 then return names, resting, healers end
    return nil, nil
end

local function observeGroupPosture(line)
    local name, action = line:match("^(" .. characterWord .. ") ([%a%s]+)%.$")
    if not name then return end
    local party = currentParty()
    local key = normalized(name)
    if not party or (party.leader ~= key and not party.followers[key]) then return end
    local resting = hunt.restingRoomPlayers
    if action == "sits down" or action == "sits up" or action == "lies down"
        or action == "settles in to rest" or action == "tends his wounds"
        or action == "tends her wounds" or action == "tends their wounds" then
        resting[key] = name
    elseif action == "stands up" or action == "stands" or action == "gets up"
        or action == "rises to his feet" or action == "rises to her feet" or action == "rises to their feet"
        or action:match("^just went ") then
        resting[key] = nil
    end
end

local function groupCombatEnabled()
    if hunt.grindTurning then return hunt.grindGroupEnabled end
    return hunt.groupEnabled
end

local function seatedGroupmate()
    local party = not hunt.grindTurning and currentParty()
    if not party then return end
    for name, display in pairs(hunt.restingRoomPlayers or {}) do
        if party.leader == name or party.followers[name] then return display end
    end
end

local function roomOccupied()
    local ownName = normalized(hunt.character)
    local party = groupCombatEnabled() and currentParty()
    local groupmates = party and {}
    local healerPresent, occupied = false, false
    local shared = hunt.sharedRoom
    local sharedName = shared and shared.room == roomId() and shared.name
    local allowOthers = hunt.grindTurning or hunt.shareAll
    local function notePlayer(name, class)
        name = normalized(name)
        if name ~= "" and (name == ownName or (hunt.departedPlayers and hunt.departedPlayers[name])) then return end
        if name ~= "" and party and (party.leader == name or party.followers[name]) then
            groupmates[name] = true
            class = normalized(class)
            if name == hunt.namedHealer or class == "cleric" or class == "healer"
                or (hunt.roomHealers and hunt.roomHealers[name]) then
                healerPresent = true
            end
        elseif name ~= sharedName and not allowOthers then
            occupied = true
        end
    end
    if hunt.otherPlayers then
        if not hunt.roomPlayers and not allowOthers then occupied = true end
        for _, name in ipairs(hunt.roomPlayers or {}) do
            notePlayer(name)
        end
    end
    for _, name in pairs(hunt.arrivedPlayers or {}) do notePlayer(name) end
    local players = gmcp and gmcp.Room and gmcp.Room.Players
    if type(players) == "table" then
        for _, player in pairs(players) do
            local name = type(player) == "table" and player.name or player
            notePlayer(name, type(player) == "table" and player.class)
        end
    end
    return occupied, groupmates, healerPresent
end

local function issue(command, delay, kind, key)
    local now = getEpoch()
    if not hunt.grindTurning and (kind == "sit" or kind == "stand") then
        if hunt.postureReply then return end
        hunt.postureReply = { kind = kind, deadline = now + settings.roomReplyTimeout }
    end
    hunt.lastCommand = command
    if kind == "range" or kind == "attack" then
        hunt.wanderRank = nil
        hunt.engagedRoom, hunt.engagedIdentity = hunt.room, key
    end
    hunt.readyAt = now + delay
    hunt.lastAction, hunt.lastKey = kind, key
    if hunt.grindTurning and (kind == "sit" or kind == "stand" or kind == "lay hands") then
        local data = vitals()
        hunt.pendingRecovery = { kind = kind, hpBefore = tonumber(data.hp), position = tonumber(data.position),
            deadline = now + settings.recoveryReplyTimeout }
    end
    if kind == "treat" or (kind == "lay hands" and not hunt.grindTurning) then
        hunt.treatReply = { kind = kind, deadline = now + settings.recoveryReplyTimeout }
    end
    if kind == "strip" and not hunt.grindTurning then
        hunt.stripReply = { deadline = now + settings.lootReplyTimeout, selector = key }
    end
    if kind == "attack" or kind == "turn" or kind == "range" then
        hunt.combatRequest = { identity = key, target = hunt.target, awaiting = true }
    end
    if hunt.inMercenaryYard() and hunt.targetDescription == "novice mercenary"
        and (kind == "range" or (kind == "attack" and command:match("^kill "))) then
        hunt.yardCombat = { kind = kind, deadline = now + settings.combatReplyTimeout }
    end
    if not hunt.grindTurning and not hunt.yardCombat then
        if kind == "range" then
            hunt.rangeReply = { deadline = now + settings.rankCommandTimeout, identity = key }
        elseif kind == "attack" and (command:match("^claw ") or command:match("^bite ")
            or command:match("^kill ") or command:match("^punch ")) then
            hunt.attackReply = { deadline = now + settings.combatReplyTimeout, identity = key }
        end
    end
    if hunt.grindTurning and (kind == "attack" or kind == "turn" or kind == "strip" or kind == "vigor") then
        hunt.grindAction = { kind = kind, deadline = now + math.max(delay, settings.combatReplyTimeout) }
    end
    send(command)
end

local function releaseActionDelay(delay)
    hunt.readyAt = math.min(hunt.readyAt, getEpoch() + (delay or settings.actionReplyDelay))
end

function hunt.confirmPosition(kind)
    if hunt.postureReply and hunt.postureReply.kind == kind then
        hunt.postureReply, hunt.retrying.posture = nil, nil
        releaseActionDelay()
    end
end

local function observeGrindAction(line, delay)
    local action = hunt.grindAction
    if not action then return end
    if line == "** Command Queue Cleared." or line == "* Type-ahead queue full.  Command not processed." then
        -- The command was canceled before a result. Allow the next room view to select that corpse.
        if action.kind == "strip" and hunt.grindStrip and not hunt.grindStrip.confirmed then
            local attempt = hunt.grindStrip
            local corpses = hunt.skeletonCorpses[attempt.name] or {}
            if corpses[attempt.slot] == attempt then corpses[attempt.slot] = false end
            hunt.grindStrip = nil
            hunt.needsLook = true
        end
        hunt.grindAction = nil
        return
    end
    if action.kind == "strip" then
        if line:match("^I don't think the .+ appreciates that!$") or line == "I don't see what you are referring to." then
            hunt.grindAction, hunt.grindStrip = nil, nil
        end
    elseif (action.kind == "turn" and line:match("^You call out the name of your deity and point to the .+!$"))
        or (action.kind == "attack" and attackReplyVerbs[line:match("^You (%a+).+!$")])
        or ((action.kind == "attack" or action.kind == "vigor") and line:match("^Weaving those runes cost you %d+ FPs?%.$")) then
        action.began = true
    elseif (action.began and delay) or line == "It's called TURN UNDEAD not TURN DEAD."
        or line == "This power only works against undead." or line == "I don't see what you are referring to."
        or line == "You must move closer to your opponent's rank to engage in combat."
        or line == "You don't have the required runes or charges left to invoke this combination!"
        or line == "Just as you begin to attack, you suddenly lose all desire to engage in aggression for some reason!" then
        hunt.grindAction = nil
    end
end

local function observeRecovery(line, delay)
    local pending = hunt.pendingRecovery
    if not pending then return end
    if line == "* Type-ahead queue full.  Command not processed." then
        hunt.pendingRecovery = nil
        return
    end
    if delay then
        pending.deadline = math.max(pending.deadline, getEpoch() + delay + settings.recoveryQueueGrace)
    end
    local posture = pending.kind == "posture" and pending.posture or pending.kind
    if posture == "sit" and (line == "You sit down." or line == "You sit up."
        or line == "You are already seated!" or line == "You are seated.") then
        sitting, standing, hunt.lyingDown = true, false, false
        hunt.pendingRecovery, hunt.recoveryResetUsed = nil, false
        if pending.kind == "posture" then releaseActionDelay() end
    elseif posture == "stand" and (line == "You stand up." or line == "You are already standing!"
        or line == "You are standing.") then
        sitting, standing, hunt.lyingDown = false, true, false
        hunt.pendingRecovery, hunt.recovering = nil, false
        hunt.recoveryResetUsed = false
        if pending.kind == "posture" then releaseActionDelay() end
    elseif pending.kind == "lay hands" then
        if line == "You place your hands upon your chest and pray for a moment." then
            pending.began = true
        elseif pending.began and line == "Nothing happens." then
            pending.failed = true
        elseif pending.began and (delay or line == ">" or line:match("^%[%d+%].* hp, .* ftg >$")) then
            pending.finished = true
            hunt.recoveryResetUsed = false
            if hunt.lastAction == "lay hands" then releaseActionDelay() end
        end
    elseif pending.kind == "health" then
        local hp, hpMax = line:match("^HP:%s*(%d+)%s*/%s*(%d+)%s+Ftg:")
        if not hp then return end
        local data = vitals()
        hunt.recoveryHealth = { hp = tonumber(hp), hpMax = tonumber(hpMax), gmcpHP = tonumber(data.hp) }
        hunt.pendingRecovery = nil
        if hunt.recoveryQueueReply then
            hunt.recoveryQueueReply = nil
            hunt.needsLook = true
        else
            hunt.recoveryResetUsed = false
        end
        releaseActionDelay()
    end
end

local function requestRecoveryHealth(now)
    local previous = hunt.pendingRecovery
    hunt.pendingRecovery = { kind = "health", deadline = now + settings.recoveryReplyTimeout,
        attempts = (previous and previous.attempts or 0) + 1 }
end

local function waitingForRecovery(now, hp)
    local pending = hunt.pendingRecovery
    if not pending then return false end
    if pending.kind == "health" and hunt.lastAction ~= "health" then
        issue("health", 1, "health")
        return true
    end
    if pending.finished then
        if not pending.failed and hp <= pending.hpBefore and not pending.hpIncreased then
            -- A completed heal can precede the GMCP update. Damage alone cannot confirm the heal.
            requestRecoveryHealth(now)
            issue("health", 1, "health")
            return true
        end
        hunt.pendingRecovery = nil
        return false
    end
    if now >= pending.deadline then
        if pending.kind == "sit" or pending.kind == "stand" then
            hunt.pendingRecovery = { kind = "posture", posture = pending.kind, position = pending.position,
                deadline = now + settings.roomReplyTimeout }
            issue("stat", 0.75, "posture")
        elseif pending.kind == "health" and pending.attempts < 2 then
            requestRecoveryHealth(now)
            issue("health", 1, "health")
        elseif not hunt.recoveryResetUsed then
            hunt.recoveryResetUsed = true
            hunt.recoveryQueueReply = { deadline = now + settings.recoveryReplyTimeout }
            message("No reply to " .. pending.kind .. ". Clearing the queue and resuming recovery.")
            issue("q c", 1, "recovery queue clear")
        elseif not pending.warned then
            pending.warned = true
            message("Waiting for the server to confirm " .. pending.kind .. ". Use q c to clear a stalled command.")
        end
    end
    return true
end

local function invokeSpell(spell, targetName, kind, key, patient)
    if hunt.pendingRuneCast and hunt.pendingRuneCast.failed then invalidateRunes() end
    hunt.pendingRuneCast = { record = spell.record, character = normalized(hunt.character), kind = kind,
        groupmate = patient and patient.key, need = patient and patient[kind],
        replyUntil = getEpoch() + settings.combatReplyTimeout }
    hunt.sendingTrackedCast = true
    if kind == "vigor" and spell.record.name == "dragon vigor" and normalized(targetName) == normalized(hunt.character) then
        hunt.dragonVigorUntil = getEpoch() + settings.dragonVigorPulseWindow
    end
    if kind == "attack" and spell.record.name == "dragon dart" then
        hunt.dragonDartUntil = getEpoch() + settings.dragonDartFlightWindow
    end
    issue("invoke " .. spell.slot .. " at " .. targetName, spell.delay, kind, key)
    hunt.sendingTrackedCast = nil
end

local function observeRighteousGlobe(line)
    local active = line:find("You are suddenly surrounded by a sphere of righteous light!", 1, true) == 1
        or line:match("^You expend %d+ fatigue keeping up the righteous globe on yourself%.$") ~= nil
    if not active and line ~= "The sphere of light about you dims and fades away." then return end
    local _, name = vitals()
    name = normalized(name)
    if name == "" then return end
    local current = hunt.righteousGlobe
    if active and current and current.character == name and current.active then return end
    hunt.righteousGlobe = { character = name, active = active }
    if active and hunt.running and hunt.lastAction == "globe" then releaseActionDelay() end
end

local function updateRoundtime(newValue)
    local value = tonumber(newValue)
    if value and value >= 0 and value ~= hunt.lastRoundtime then
        local previous = hunt.lastRoundtime
        hunt.lastRoundtime = value
        hunt.gmcpReadyAt = getEpoch() + value
        if previous and previous > 0 and value == 0 and serverTimedActions[hunt.lastAction] then
            releaseActionDelay()
        end
    end
end

local function setTarget(numbered, keyword, isUndead, description, ordinal)
    hunt.target, hunt.targetIsUndead = numbered, isUndead
    hunt.targetDescription, hunt.targetOrdinal = description, ordinal
    hunt.targetIdentity = description and (ordinal .. " " .. description)
    targetMob, target = numbered, keyword
    if hunt.highlightKeyword == keyword then return end
    if hunt.highlight then killTrigger(hunt.highlight) end
    hunt.highlight, hunt.highlightKeyword = nil, keyword
    if keyword then
        -- The keyword comes from a fixed mob table and must be a literal word.
        if keyword:match("^[a-z][a-z0-9'-]*$") then
            hunt.highlight = tempRegexTrigger("(?i)\\b(" .. keyword .. ")\\b", function()
                if selectString(matches[2], 1) >= 0 then
                    setBold(true)
                    fg("orange_red")
                    resetFormat()
                end
            end)
        end
    end
end

local function refreshTarget()
    if hunt.inspectBodies then hunt.inspectBodies, hunt.corpse = nil, nil end
    hunt.chaseInspect = nil
    setTarget(nil)
    hunt.roomClear = false
    hunt.rangeCommand, hunt.rankRecovery, hunt.immobilizedTarget, hunt.pendingTurn = nil, nil, nil, nil
    if hunt.inScope then hunt.needsLook = true end
end

local function removeQueuedPickup(keyword)
    if hunt.loot[keyword] and not priorityLoot[keyword] then
        for index, queued in ipairs(hunt.lootOrder) do
            if queued == keyword then table.remove(hunt.lootOrder, index); break end
        end
    end
    hunt.loot[keyword] = nil
end

local function resyncGrindQueue()
    local automatic = hunt.recoveryQueueReply ~= nil
    local readHealth = hunt.pendingRecovery and hunt.pendingRecovery.kind == "health"
    hunt.recoveryQueueReply, hunt.pendingRecovery, hunt.grindAction = nil, nil, nil
    if not automatic then hunt.recoveryResetUsed = false end
    hunt.pendingCoinPickup, hunt.pendingGearPickup, hunt.pendingRuneCast = nil, nil, nil
    hunt.combatRequest, hunt.lastAction, hunt.lastKey = nil, nil, nil
    hunt.readingRoom, hunt.lookDeadline, hunt.retryTargetAt = false, nil, nil
    hunt.roomReadDeadline, hunt.roomReadRetried, hunt.roomReadFailed = nil, nil, nil
    hunt.mobList, hunt.playerList, hunt.groundText = nil, nil, nil
    hunt.corpse, hunt.grindCorpse = nil, nil
    refreshTarget()
    hunt.needsLook = true
    releaseActionDelay()
    if readHealth then requestRecoveryHealth(getEpoch()) end
end

local function resetRoomActions()
    hunt.inspectBodies, hunt.bodySlots, hunt.southExit, hunt.freshCavernDeath = nil, {}, nil, nil
    hunt.peerStripped, hunt.peerRefresh, hunt.stripWindow = nil, nil, nil
    hunt.wanderRank = nil
    hunt.engagedRoom, hunt.engagedIdentity = nil, nil
    if hunt.retrying then
        hunt.retrying.pickup, hunt.retrying.container, hunt.retrying.strip = nil, nil, nil
    end
    hunt.rejectedTargets, hunt.aggressionBlocked, hunt.loot, hunt.liveCounts = {}, {}, {}, {}
    hunt.deadTurnCommands = {}
    hunt.immobilizedTarget, hunt.pendingTurn = nil, nil
    hunt.pickupTried, hunt.stripTried, hunt.lootMisses = {}, {}, {}
    hunt.refusedPickups, hunt.recountPickup, hunt.passiveSlots = {}, nil, nil
    hunt.fixedGroundLoot = hunt.fixedGroundLoot or {}
    hunt.lootReadyAt = hunt.lootReadyAt or 0
    hunt.corpse, hunt.mobList, hunt.lastAction, hunt.lastKey = nil, nil, nil, nil
    hunt.combatRequest, hunt.retryTargetAt = nil, nil
    hunt.rangeCommand, hunt.rankRecovery, hunt.rangeReply, hunt.attackReply = nil, nil, nil, nil
    hunt.attackReplyMisses = 0
    hunt.chaseInspect = nil
    hunt.exits, hunt.lootOrder, hunt.strippedItems = {}, {}, {}
    hunt.autoDroppedLoot, hunt.lootSwap, hunt.swapTarget, hunt.swapTried = {}, nil, nil, nil
    hunt.orkContainers, hunt.groundContainers, hunt.containerWork, hunt.discardedContainers = {}, {}, nil, {}
    hunt.freshOrkDrops, hunt.rogueStow = nil, nil
    hunt.ignoredContainerKeywords = {}
    hunt.checkLoot, hunt.collectDrops, hunt.groundText, hunt.lookDeadline = false, false, nil, nil
    hunt.roomReadDeadline, hunt.roomReadRetried, hunt.roomReadFailed = nil, nil, nil
    hunt.confirmedStripLoot = nil
    hunt.skeletonRoom, hunt.groundCoins, hunt.pendingCoinPickup = false, {}, nil
    hunt.groundGear, hunt.pendingGearPickup, hunt.skippedGear = {}, nil, {}
    hunt.skeletonCorpses, hunt.grindCorpse, hunt.grindStrip = {}, nil, nil
    hunt.grindAction = nil
    hunt.diagnosedClearRoom, hunt.diagnosisAfterCombat = false, false
    hunt.diagnosis, hunt.diagnosedGroup = nil, {}
    hunt.groupHit, hunt.groupDamage, hunt.groupHealth = nil, {}, {}
    hunt.defendAssessment, hunt.nextDefendAssessment = nil, 0
    hunt.strippedCorpses = {}
    hunt.groupNeedsFollowUp = nil
end

local function onRoomChange()
    if not hunt.running then return end
    local id = roomId()
    if id == hunt.room then return end
    hunt.finishDaylightShield()
    hunt.sharedRoom = nil
    local movement = hunt.pendingDirection
    hunt.lastDirection = movement and movement.room == hunt.room and movement.direction or nil
    hunt.scoutPassingThrough = hunt.lastDirection and movement.scoutPassingThrough or nil
    local patrol = hunt.scoutPatrol
    if not hunt.grindTurning and id then
        if hunt.room and hunt.lastDirection then
            patrol.links[hunt.room] = patrol.links[hunt.room] or {}
            patrol.links[hunt.room][hunt.lastDirection] = id
        end
        patrol.recent[#patrol.recent + 1] = id
        if #patrol.recent > settings.scoutRecentRooms then table.remove(patrol.recent, 1) end
    end
    hunt.skippedChaseExits = {}
    local area = hunt.oakPatrol
    if area and hunt.room and id and hunt.lastDirection then
        area.links[hunt.room] = area.links[hunt.room] or {}
        area.links[hunt.room][hunt.lastDirection] = id
        if hunt.patrolContains(hunt.roomTitle, hunt.room) then
            area.returnFrom, area.returnTo, area.returnDirection = id, hunt.room, opposites[hunt.lastDirection]
        end
    end
    hunt.scoutScan, hunt.scoutRetryAt, hunt.scoutResyncAt = nil, nil, nil
    if hunt.lastDirection and (hunt.lastAction == "walk" or hunt.lastAction == "chase" or hunt.lastAction == "return from chase"
        or hunt.lastAction == "escape") then
        releaseActionDelay()
    end
    hunt.pendingDirection = nil
    hunt.yardBlockedExits, hunt.yardCombat, hunt.yardCombatMissed = nil, nil, nil
    hunt.defendRequests, hunt.defendAfter, hunt.defendReply = {}, {}, nil
    hunt.crowdEscape, hunt.escapeTried = nil, {}
    local pursuit = hunt.pursuit
    hunt.cavernReturn = nil
    if pursuit and pursuit.departed and pursuit.origin == hunt.room and pursuit.direction == hunt.lastDirection then
        pursuit.destination = id
        local trail = hunt.chaseReturns
        local moreMobs = hunt.target ~= nil
        if pursuit.cavernSouth and id == 10655 then
            hunt.cavernReturn = { name = pursuit.description }
        elseif trail[#trail] and trail[#trail].room == id then
            table.remove(trail)
        elseif moreMobs or #trail > 0 then
            trail[#trail + 1] = { room = hunt.room, from = id, direction = opposites[pursuit.direction],
                moreMobs = moreMobs, returning = true }
        end
    else
        hunt.pursuit = nil
        if hunt.lastAction ~= "return from chase" then hunt.chaseReturns = {} end
    end
    hunt.room = id
    hunt.lairDoorOpen = nil
    hunt.dragonDartUntil = nil
    hunt.roomTitle = nil
    if hunt.lowHealthRetreat then hunt.lowHealthRetreat.noExitNotice = nil end
    hunt.inScope, hunt.readingRoom = false, false
    hunt.finishedGroupRest = false
    hunt.otherPlayers, hunt.sawOtherPlayer = false, false
    hunt.roomPlayers, hunt.playerList, hunt.restingRoomPlayers, hunt.roomHealers = nil, nil, {}, {}
    hunt.runIns, hunt.runInSlots, hunt.departedPlayers, hunt.arrivedPlayers = {}, {}, {}, {}
    resetRoomActions()
    local remembered = hunt.snarlingCorpses[id]
    if remembered and getEpoch() < remembered.expires then
        for name, count in pairs(remembered.counts) do hunt.strippedCorpses[name] = count end
    elseif id then
        hunt.snarlingCorpses[id] = nil
    end
    hunt.needsLook = true
    hunt.lookAfter = getEpoch() + 0.75 -- Give the normal room view time to arrive.
    refreshTarget()
end

function hunt.patrolContains(title, id)
    local area = hunt.oakPatrol
    if not area then return true end
    if area.kind == "lair" then return hunt.inOrkLair(id) end
    return hunt.isOakRoom(title)
end

function hunt.destinationAllowed(title, id)
    local area = hunt.oakPatrol
    if area and area.kind == "lair" then return hunt.inOrkLair(id) end
    return hunt.huntingRoomAllowed(title, id)
end

function hunt.huntingRoomAllowed(title, id)
    if hunt.allMobs then return hunt.patrolContains(title, id or hunt.room) end
    return normalized(title):gsub("%.$", "") == "old cemetery"
end

function hunt.newOakPatrol(kind)
    return { kind = kind, visits = {}, titles = {}, links = {}, blocked = {}, sequence = 0 }
end

local function onRoomTitle(title)
    if hunt.lookDeadline then releaseActionDelay() end
    onRoomChange()
    local movement = hunt.pendingDirection
    if movement and movement.checkRoom and not hunt.lookDeadline and hunt.room and movement.room == hunt.room
        and hunt.roomTitle == title then
        movement.sameRoomView = true
    end
    if hunt.roomTitle and hunt.roomTitle ~= title then resetRoomActions() end
    hunt.roomTitle = title
    hunt.chaseInspect, hunt.scoutScan = nil, nil
    if not hunt.grindTurning and hunt.isOakRoom(title) then hunt.keepOakContainers = true end
    if not hunt.grindTurning and hunt.allMobs then
        local area = hunt.oakPatrol
        if area == nil and (hunt.inOrkLair(hunt.room) or hunt.isOakRoom(title)) then
            area = hunt.newOakPatrol(hunt.inOrkLair(hunt.room) and "lair" or "oak")
            hunt.oakPatrol = area
            message(huntAreaStatus())
        end
        if area and hunt.room then
            area.titles[hunt.room] = title
            if hunt.patrolContains(title, hunt.room) and area.lastRoom ~= hunt.room then
                area.sequence = area.sequence + 1
                area.visits[hunt.room] = area.sequence
            end
            area.lastRoom = hunt.room
        end
    end
    if hunt.weaponPractice and not hunt.weaponRotationEnabled and not hunt.inMercenaryYard() then
        hunt.weaponPractice.inventory, hunt.weaponPractice.removedHeld = nil, nil
    end
    hunt.inScope = hunt.lowHealthRetreat ~= nil or hunt.huntingRoomAllowed(title, hunt.room)
    hunt.readingRoom, hunt.sawOtherPlayer = true, false
    hunt.playerList = nil
    hunt.roomClear, hunt.roomObscured, hunt.unparsedMobList, hunt.walkPastBlocked = false, false, false, false
    hunt.unknownMonster = nil
    -- An already outstanding look can finish after a peer strip. Drain it,
    -- then accept only a view requested after that notification.
    hunt.needsLook = hunt.peerRefresh == true
    hunt.stripWindow, hunt.confirmedStripLoot, hunt.loot.coin = nil, nil, nil
    hunt.mobList, hunt.corpse, hunt.exits = nil, nil, {}
    hunt.inspectBodies = nil
    hunt.grindCorpse = nil
    hunt.groundText, hunt.checkLoot = nil, false
    hunt.lairDoorOpen = nil
    hunt.groundCoins, hunt.groundGear = {}, {}
    for keyword, queued in pairs(hunt.loot) do
        if type(queued) == "string" then removeQueuedPickup(keyword) end
    end
    for _, item in ipairs(hunt.groundContainers) do removeQueuedPickup(item.keyword) end
    hunt.groundContainers, hunt.ignoredContainerKeywords = {}, {}
    hunt.oakGroundCounts = {}
    hunt.lookDeadline = nil
    hunt.roomReadDeadline = getEpoch() + settings.roomReplyTimeout
    if hunt.roomReadFailed then hunt.roomReadFailed, hunt.roomReadRetried = nil, nil end
    hunt.liveCounts, hunt.livingMobCount, hunt.hasPet = {}, 0, false
    hunt.recoveryMobPresent = false
    hunt.retryTargetAt = nil
    setTarget(nil)
end

local function rememberSnarlingCorpses()
    if not hunt.room then return end
    local counts = {}
    for _, name in ipairs({ "wild snarling beast", "snarling wild beast" }) do
        local count = hunt.strippedCorpses[name] or 0
        if count > 0 then counts[name] = count end
    end
    hunt.snarlingCorpses[hunt.room] = next(counts) and {
        counts = counts, expires = getEpoch() + settings.snarlingCorpseMemory,
    } or nil
end

local function roomMobEntries(list)
    list = list:lower():gsub("%s+", " "):gsub("%s*%.%s*$", "")
    local prefix = "(the %d+%a+%s+)"
    list = list:gsub(",?%s+and%s+" .. prefix, "\n%1"):gsub(",%s+" .. prefix, "\n%1")
    local entries = {}
    for part in list:gmatch("[^\n]+") do
        local ordinal, description = part:match("^%s*the (%d+%a+)%s+(.-)%s*$")
        if not description or description:gsub("%b()", ""):find("[()]") then return nil end
        local pet
        for annotation in description:gmatch("%b()") do
            if annotation:find("%f[%a]collar%f[%A]") then pet = true end
        end
        description = description:gsub("%s*%b()", ""):gsub("%s+$", "")
        local corpse = not monsterKeywords[description] and description:match("^(.-) corpse$")
        local name = corpse or description
        local keyword = cemeteryUndead[name] or (name == "grave robber" and "robber")
            or (hunt.allMobs and monsterKeywords[name])
        entries[#entries + 1] = { name = name, keyword = keyword, ordinal = ordinal, corpse = corpse, pet = pet }
    end
    return entries
end

local function oakTargetPriority(keyword)
    return keyword == "ork" and 1 or 2
end

function hunt.inSpiralingTunnel()
    return not hunt.grindTurning and normalized(hunt.roomTitle):gsub("%.$", "") == "spiraling tunnel"
end

function hunt.crystalCavern(title, id)
    local label = normalized(title):gsub("%.$", "")
    if label ~= "" then return label == "crystal cavern" or label == "crystal caverns" end
    local room = tonumber(id)
    return room and room >= 10655 and room <= 10683
end

function hunt.skipAreaMob(name, oak, cavern)
    if cavern then return name ~= "wide-eyed crazed miner" and not name:match("%f[%a]spider$") end
    return oak and hunt.skipOakMob(name)
end

function hunt.skipOakMob(name)
    local keyword = monsterKeywords[name]
    return keyword == "eagle" or keyword == "shade"
        or name:match("%f[%a]eagle$") ~= nil or name:match("%f[%a]shade$") ~= nil
end

-- Group mode alone is not evidence of another looter. A peer strip is
-- sufficient even if show follow hasn't identified the party yet.
function hunt.verifyBodies()
    if hunt.grindTurning then return false end
    local party = currentParty()
    return hunt.peerStripped or hunt.crystalCavern(hunt.roomTitle, hunt.room)
        or (party and (party.leader ~= nil or next(party.followers) ~= nil)) or false
end

-- Ordinals include living mobs and other species sharing the same keyword.
function hunt.nextInspectBody()
    local bodies = hunt.inspectBodies
    while bodies[1] and hunt.stripTried[bodies[1].selector] do table.remove(bodies, 1) end
    hunt.corpse = bodies[1] and bodies[1].selector
    if not hunt.corpse then hunt.inspectBodies = nil end
end

function hunt.observeInspectBody(line, prompt)
    local body = hunt.inspectBodies and hunt.inspectBodies[1]
    if not body or not body.deadline then return end
    local text = line:lower()
    if line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full")
        or line == "I don't see what you are referring to." or line:match('^I see no ".+" in the room!$') then
        hunt.inspectBodies, hunt.corpse = nil, nil
        hunt.needsLook = true
        return
    end
    local subject = text:match("^%a+ looks like an? (.-)%.$")
    if subject and not body.seen then
        -- The second "looks like" line is descriptive prose.
        local size, species = subject:match("^(%a+) (.+)$")
        body.seen = true
        body.matches = subject == body.name or (species == body.name and
            (size == "average" or size == "large" or size == "small" or size == "huge" or size == "tiny"))
    elseif body.matches and text:match("^%a+ appears to be ") then
        body.dead = text:match("^%a+ appears to be dead%.$") ~= nil
    elseif body.matches and text:match("^fighting %a+ alone ") then
        body.fighting = true
    elseif body.dead and (text:match("^%a+ is also carrying the following items?:$") or text == "visible equipment") then
        body.list = true
    elseif body.matches and body.dead and body.list and
        (text:match("^an? ") or text:match("^some ") or text:match("^%d+ ")) then
        body.deadline, body.confirmed = nil, true
    elseif prompt and body.seen then
        hunt.stripTried[body.selector] = true
        hunt.nextInspectBody()
    end
end

local function parseMobList(list)
    local now = getEpoch()
    local found = roomMobEntries(list)
    if not found then hunt.unparsedMobList = true; return end
    local oakPriority = not hunt.grindTurning and hunt.isOakRoom(hunt.roomTitle)
    local cavern = not hunt.grindTurning and hunt.crystalCavern(hunt.roomTitle, hunt.room)
    local verify = hunt.stripEnabled and hunt.verifyBodies()
    local slots, tried, shifted = {}, {}, {}
    local entries, petKeywords, living = {}, {}, {}
    local unknownPet = false
    for _, entry in ipairs(found) do
        local name, keyword = entry.name, entry.keyword
        -- A living mob can still interfere with recovery when an area rule excludes it from combat.
        if not entry.corpse and not entry.pet and name ~= "mercenary instructor" then
            hunt.recoveryMobPresent = true
        end
        if entry.pet then
            hunt.hasPet = true
            local petKeyword = monsterKeywords[name] or keyword
            if petKeyword then petKeywords[petKeyword] = true else unknownPet = true end
            for word in name:gmatch("[a-z0-9'-]+") do petKeywords[word] = true end
        elseif name ~= "mercenary instructor" and not hunt.skipAreaMob(name, oakPriority, cavern) then
            if hunt.grindTurning and name:match("%f[%a]skeleton%f[%A]") then hunt.skeletonRoom = true end
            if not entry.corpse then
                hunt.livingMobCount = hunt.livingMobCount + 1
                living[name] = (living[name] or 0) + 1
                entry.livingPosition = living[name]
            end
            if keyword then
                entries[#entries + 1] = entry
            elseif hunt.allMobs and not entry.corpse then
                hunt.unknownMonster = hunt.unknownMonster or name
            end
        end
    end

    if unknownPet or hunt.unparsedMobList then return end
    local runIns = hunt.runIns
    hunt.runInSlots = {}
    for name, count in pairs(runIns) do
        local present = living[name] or 0
        runIns[name] = present > 0 and math.min(count, present) or nil
    end
    local keywordCounts, corpseCounts = {}, {}
    local skeletonCorpses = {}
    local pursuit = hunt.pursuit
    local chasing = not hunt.grindTurning and pursuit and pursuit.destination == hunt.room and not hunt.cavernReturn
    local candidates = chasing and {}
    local bestPriority
    for _, entry in ipairs(entries) do
        local keyword = entry.keyword
        local overlapsPet = false
        for word in pairs(petKeywords) do
            if word:sub(1, #keyword) == keyword then overlapsPet = true; break end
        end
        if not overlapsPet then
            local ordinal = tonumber(entry.ordinal:match("^%d+"))
            local position = (keywordCounts[keyword] or 0) + 1
            keywordCounts[keyword] = position
            -- Corpses and living mobs with different descriptions can share one command keyword.
            local suffix = ({ [1] = "st", [2] = "nd", [3] = "rd" })[position % 10] or "th"
            if position % 100 >= 11 and position % 100 <= 13 then suffix = "th" end
            local numbered = position > 1 and position .. suffix .. " " .. keyword or keyword
            local name = entry.name
            if entry.corpse then
                local skipLoot = (oakPriority and keyword == "rabbit")
                    or (hunt.inOrkLair(hunt.room) and name == "cave rat")
                local slot = (corpseCounts[name] or 0) + 1
                corpseCounts[name] = slot
                if hunt.grindTurning and name:match("%f[%a]skeleton%f[%A]") then
                    -- Living skeletons change command ordinals. Track attempts by position among corpses only.
                    local corpses = skeletonCorpses[name] or {}
                    skeletonCorpses[name] = corpses
                    local slot = #corpses + 1
                    local previous = hunt.skeletonCorpses[name]
                    corpses[slot] = previous and previous[slot] or false
                    if hunt.grindStripEnabled and not hunt.corpse and not corpses[slot] then
                        hunt.corpse, hunt.grindCorpse = numbered, { name = name, slot = slot }
                    end
                elseif verify and not skipLoot then
                    local bodies = hunt.inspectBodies or {}
                    hunt.inspectBodies = bodies
                    local selector = position > 1 and position .. " " .. keyword or keyword
                    local body = { name = name, selector = selector }
                    local fresh, previous = hunt.freshCavernDeath, hunt.bodySlots[selector]
                    slots[selector] = { name = name, ordinal = ordinal }
                    if fresh and fresh.name == name and fresh.ordinal == ordinal then
                        table.insert(bodies, 1, body)
                    else
                        bodies[#bodies + 1] = body
                        if previous and previous.name == name and previous.ordinal == ordinal then
                            tried[selector] = hunt.stripTried[selector]
                        end
                    end
                elseif not hunt.grindTurning and hunt.stripEnabled and not hunt.corpse and not hunt.stripTried[numbered]
                    and not skipLoot and slot > (hunt.strippedCorpses[name] or 0) then
                    hunt.corpse = numbered
                end
            else
                hunt.liveCounts[name] = (hunt.liveCounts[name] or 0) + 1
                local isUndead = classifiedUndead(name, keyword)
                local preferred = chasing and pursuit.description == name and hunt.targetDescription ~= name
                local priority = oakPriority and oakTargetPriority(keyword) or 1
                local retryAt = hunt.rejectedTargets[numbered]
                local identity = ordinal .. " " .. name
                -- Running arrivals appear after the mobs of the same name already in the room.
                local runIn = runIns[name] and entry.livingPosition > living[name] - runIns[name]
                if runIn then hunt.runInSlots[identity] = true end
                if (hunt.cavernReturn and name ~= hunt.cavernReturn.name)
                    or runIn or hunt.aggressionBlocked[identity] or hunt.deadTurnCommands[identity] == numbered
                    or (hunt.grindTurning and hunt.notTurnable[name]) or not targetAllowed(isUndead) then
                    hunt.walkPastBlocked = true
                elseif retryAt and retryAt > now then
                    hunt.retryTargetAt = math.min(retryAt, hunt.retryTargetAt or retryAt)
                else
                    local canTurnTarget = cemeteryUndead[name] ~= nil or (hunt.grindTurning and isUndead)
                    if candidates then
                        candidates[#candidates + 1] = { selector = numbered, keyword = keyword, name = name, ordinal = ordinal,
                            undead = canTurnTarget, priority = priority, pursued = pursuit.description == name }
                    end
                    if not hunt.target or not bestPriority or priority < bestPriority or (preferred and priority == bestPriority) then
                        bestPriority = priority
                        hunt.rejectedTargets[numbered] = nil
                        setTarget(numbered, keyword, canTurnTarget, name, ordinal)
                    end
                end
            end
        end
    end
    if not hunt.grindTurning and not hunt.needsLook then
        for description, count in pairs(hunt.strippedCorpses) do
            if count > (corpseCounts[description] or 0) then hunt.strippedCorpses[description] = corpseCounts[description] end
        end
    end
    if verify then
        -- A new death in place preserves old empty slots. A missing corpse
        -- can renumber every remaining duplicate of that species.
        for selector, previous in pairs(hunt.bodySlots) do
            local current = slots[selector]
            if not current or current.name ~= previous.name or current.ordinal ~= previous.ordinal then
                shifted[previous.name] = true
            end
        end
        for selector in pairs(tried) do
            if shifted[slots[selector].name] then tried[selector] = nil end
        end
        hunt.stripTried = tried
    end
    hunt.bodySlots = slots
    if hunt.inspectBodies then hunt.nextInspectBody() end
    hunt.freshCavernDeath = nil
    if candidates and #candidates > 1 then
        hunt.chaseInspect = { candidates = candidates, index = 1 }
    end
    if hunt.grindTurning then hunt.skeletonCorpses = skeletonCorpses end
end

local chaseHealth = {
    ["in perfect health"] = 1, ["in good shape"] = 2, hurt = 3,
    ["pretty mangled"] = 4, ["near death"] = 5,
}

function hunt.observeChaseInspect(line, prompt)
    local scan = hunt.chaseInspect
    if not scan or not scan.deadline then return false end
    local candidate = scan.candidates[scan.index]
    if line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full") then
        hunt.chaseInspect = nil
        refreshTarget()
        return true
    end
    if line == "I don't see what you are referring to." or line:match('^I see no ".+" in the room!$') then
        -- A missing mob can change the selectors of the other mobs with that keyword.
        scan.stale = true
    else
        local subject, state = line:lower():match("^(%a+) appears? to be (.-)[.!]$")
        local condition = (subject == "he" or subject == "she" or subject == "it" or subject == "they") and state
        if condition and chaseHealth[condition] then
            candidate.health = chaseHealth[condition]
            scan.read = true
        elseif line:match("^Fighting [a-z]+ alone ") then
            scan.read = true
        end
    end
    if prompt then
        if scan.read or scan.stale then
            scan.index, scan.deadline, scan.read = scan.index + 1, nil, nil
        end
        return true
    end
    return scan.stale or line:match("^%a+ appears? to be ") ~= nil
end

function hunt.stepChaseInspect(now)
    local scan = hunt.chaseInspect
    if not scan then return false end
    if scan.deadline then
        if now < scan.deadline then return true end
        -- A missing terminator makes it unsafe to assign late replies to the next mob.
        hunt.chaseInspect = nil
        if scan.stale then refreshTarget(); return true end
        return false
    end
    if scan.stale then
        hunt.pursuit = nil
        refreshTarget()
        return true
    end
    local candidate = scan.candidates[scan.index]
    if candidate then
        local position = candidate.selector:match("^(%d+)%a+ ")
        local selector = position and (position .. " " .. candidate.keyword) or candidate.selector
        scan.deadline = now + settings.chaseInspectTimeout
        issue("look at " .. selector, settings.actionReplyDelay, "chase inspect")
        return true
    end
    local best
    for _, option in ipairs(scan.candidates) do
        local health = option.health or 0
        local bestHealth = best and (best.health or 0) or -1
        if health > bestHealth or (health == bestHealth and (option.pursued and not best.pursued
            or (option.pursued == best.pursued and option.priority < best.priority))) then
            best = option
        end
    end
    hunt.chaseInspect = nil
    if best then
        hunt.rangeCommand, hunt.rankRecovery = nil, nil
        setTarget(best.selector, best.keyword, best.undead, best.name, best.ordinal)
    end
    return false
end

function hunt.observeCorpseStrip(line)
    if hunt.grindTurning then return false end
    local peerCorpse = line:match("^" .. characterWord .. " strips the (.+)'s body%.$")
    local corpse = peerCorpse or line:match("^You strip the (.+)'s body%.$")
    if not corpse then return false end

    local name = normalized(corpse):gsub("^%d+%a+ ", "")
    if peerCorpse and hunt.inScope and (hunt.stripEnabled or hunt.lootEnabled) then
        hunt.peerStripped, hunt.peerRefresh, hunt.needsLook = true, true, true
        hunt.corpse, hunt.inspectBodies, hunt.stripWindow = nil, nil, nil
        hunt.confirmedStripLoot, hunt.freshOrkDrops, hunt.loot.coin = nil, nil, nil
        local work = hunt.containerWork
        if work and work.stage == "get" and not work.waiting then hunt.containerWork = nil end
        if hunt.scoutScan then hunt.scoutScan.discard = true end
    end
    if monsterKeywords[name] then
        -- The last room view may predate the kill that produced this corpse.
        hunt.strippedCorpses[name] = (hunt.strippedCorpses[name] or 0) + 1
        if name == "wild snarling beast" or name == "snarling wild beast" then rememberSnarlingCorpses() end
        if hunt.inScope and (hunt.stripEnabled or hunt.lootEnabled) then
            hunt.corpse, hunt.needsLook, hunt.inspectBodies = nil, true, nil
        end
    end
    return peerCorpse ~= nil
end

local function turningEnabled()
    return hunt.canTurn and (hunt.grindTurning or hunt.turnEnabled)
end

-- The game often prints the full description without its room-list ordinal.
local function turnResult(line)
    if not turningEnabled() or not hunt.targetIsUndead then return false end
    local subject = line:match("^The (.+) is suddenly immobilized!$")
    local success = subject ~= nil
    local failed = line:match("^The (.+) is seemingly unimpressed by the attempt to turn it!$")
    subject = subject or line:match("^The (.+) is no longer immobilized!$")
        or line:match("^The (.+) suddenly takes on a very wild%-eyed look!$") or failed
    if not subject then return false end

    subject = subject:lower()
    local ordinal, description = subject:match("^(%d+)%a+ (.+)$")
    if (description or subject) ~= hunt.targetDescription then return true end
    if ordinal and tonumber(ordinal) ~= hunt.targetOrdinal then return true end

    if success then
        if ordinal or hunt.liveCounts[hunt.targetDescription] == 1
            or (hunt.lastAction == "turn" and hunt.pendingTurn == hunt.targetIdentity) then
            hunt.immobilizedTarget = hunt.targetIdentity
            hunt.pendingTurn = nil
        end
    elseif failed then
        hunt.pendingTurn = nil
    else
        -- Fear and release both go back to turning the current target.
        hunt.immobilizedTarget, hunt.pendingTurn = nil, nil
    end
    return true
end

local function combatantIdentity(subject)
    local ordinal, description = subject:match("^(%d+)%a+ (.+)$")
    return (ordinal or "1") .. " " .. (description or subject)
end

local function matchesTarget(subject)
    return combatantIdentity(subject) == hunt.targetIdentity
end

local function confirmAttack(line)
    local request = hunt.combatRequest
    if not request or not request.target then return end
    local subject = line:match("^You try to bite the (.+)!$") or line:match("^You bite at the (.+)!$")
        or line:match("^You claw at the (.+)!$") or line:match("^You swing .- at the (.+)!$")
        or line:match("^You punch at the (.+)!$") or line:match("^You engage the (.+)!$")
    if not subject then return end
    local identity = combatantIdentity(subject:lower())
    if hunt.yardCombat and hunt.yardCombat.kind == "attack" then
        -- Room listings and combat replies can number the same mercenary differently.
        local commandPosition = request.target:match("^(%d+)%a+ ") or "1"
        if identity == request.identity or identity == commandPosition .. " novice mercenary" then
            hunt.yardCombat, hunt.yardCombatMissed = nil, nil
        end
    end
    if identity ~= request.identity then return end

    hunt.attackReply, hunt.attackReplyMisses = nil, 0
    request.awaiting, request.openingGolem = false, nil
    if hunt.grindAction and hunt.grindAction.kind == "attack" then hunt.grindAction.began = true end
    if hunt.rejectedTargets[request.target] then
        hunt.rejectedTargets[request.target] = nil
        if not hunt.target and not hunt.readingRoom then refreshTarget() end
    end
    if hunt.rankRecovery and request.identity == hunt.targetIdentity then hunt.rankRecovery = nil end
end

local function releaseRankDelay()
    -- Replace the estimate for a rejected command. Server roundtime is tracked separately.
    releaseActionDelay(settings.rankReplyDelay)
end

function hunt.forgetRunIn(subject)
    local identity = combatantIdentity(subject)
    local name = subject:gsub("^%d+%a+ ", "")
    if not hunt.runIns[name] then return false end
    if not hunt.runInSlots[identity] and (hunt.liveCounts[name] or 0) > hunt.runIns[name] then return false end
    local remaining = hunt.runIns[name] - 1
    hunt.runIns[name] = remaining > 0 and remaining or nil
    return true
end

local function handleFlee(line)
    local text = line:lower()
    if hunt.grindTurning and text:match("^the .+ turns and runs out via .+!$") then
        hunt.rejectedTargets = {}
        refreshTarget()
        return true
    end
    local subject, direction = text:match("^the (.+) turns and runs (%a+)!$")
    local wandered, wanderDirection = text:match("^the (.+) wanders (%a+)%.$")
    if not opposites[shortDirections[wanderDirection] or wanderDirection] then wandered = nil end
    local leaving = subject or wandered or text:match("^the (.+) turns and runs out via .+!$")
    if leaving and not hunt.grindTurning then
        hunt.wanderRank = nil
        local name = leaving:gsub("^%d+%a+ ", "")
        if hunt.skipAreaMob(name, hunt.isOakRoom(hunt.roomTitle), hunt.crystalCavern(hunt.roomTitle, hunt.room)) then return false end
    end
    if leaving and hunt.forgetRunIn(leaving) then
        refreshTarget()
        return false
    end
    if leaving and hunt.chaseInspect then
        hunt.pursuit = nil
        releaseRankDelay()
        refreshTarget()
        return true
    end
    if wandered then
        if hunt.target and matchesTarget(wandered) then
            hunt.rejectedTargets, hunt.pursuit = {}, nil
            releaseRankDelay()
            refreshTarget()
            return true
        end
        return false
    end
    if not subject then return false end

    direction = shortDirections[direction] or direction
    local description = subject:gsub("^%d+%a+ ", "")
    local roster = hunt.liveCounts[description]
    -- Only chase targets already seen in this room. Departures by pets and ignored run-ins are excluded.
    local keyword = monsterKeywords[description] or cemeteryUndead[description]
    local eligible = (hunt.target and matchesTarget(subject)) or (not hunt.grindTurning and roster and roster > 0
        and keyword and targetAllowed(classifiedUndead(description, keyword))
        and not hunt.runInSlots[combatantIdentity(subject)] and not hunt.aggressionBlocked[combatantIdentity(subject)])
    if not eligible or (not hunt.target and hunt.grindTurning) then return false end
    if hunt.walk and not hunt.grindTurning and hunt.room and opposites[direction] and not hunt.cavernReturn then
        local south = hunt.blockedExit(hunt.room, direction)
        if not south or (hunt.crystalCavern(hunt.roomTitle, hunt.room) and not hunt.skipAreaMob(description, false, true)) then
            hunt.pursuit = hunt.pursuit or { description = description, direction = direction, origin = hunt.room,
                cavernSouth = south }
        end
    end
    hunt.rejectedTargets = {} -- A departure can change the remaining mobs' ordinals.
    refreshTarget()
    return true
end

local function targetAdvanced(line)
    local subject, recipient = line:lower():match("^the (.+) advances towards? ([%a'%-]+)[.!]$")
    if not subject or (recipient ~= "you" and recipient ~= normalized(hunt.character)) then return end
    if hunt.wanderRank and hunt.wanderRank.name == subject then
        -- An advance can close part or all of the gap before our look returns.
        hunt.wanderRank.direction = "retry"
    end
    local recovery = hunt.rankRecovery
    if (hunt.target and matchesTarget(subject)) or (recovery and hunt.readingRoom and not hunt.target
        and combatantIdentity(subject) == recovery.identity) then
        hunt.engagedRoom, hunt.engagedIdentity = hunt.room, combatantIdentity(subject)
        hunt.rankRecovery = { identity = combatantIdentity(subject), tried = "retry" }
        hunt.rangeCommand = nil
        if recovery then releaseRankDelay() end
    end
end

function hunt.cachedTacticalDirection()
    local _, controller = characterHud(normalized(hunt.character))
    local tactical = controller and controller.tactical
    if not tactical or tactical.room ~= hunt.room or type(tactical.status) ~= "function" then return end
    local snapshot = tactical:status()
    if not snapshot or snapshot.stale or snapshot.pending or type(snapshot.age) ~= "number"
        or snapshot.age < 0 or snapshot.age > 5 then return end
    local offset, count = nil, 0
    for _, rank in ipairs(snapshot.ranks or {}) do
        for _, group in ipairs(rank.groups or {}) do
            if normalized(group.name) == hunt.targetDescription then
                local rankOffset, groupCount = tonumber(rank.offset), tonumber(group.count)
                if not rankOffset or not groupCount or (offset ~= nil and offset ~= rankOffset) then return end
                offset, count = rankOffset, count + groupCount
            end
        end
    end
    if offset == nil or count ~= hunt.liveCounts[hunt.targetDescription] then return end
    return offset > 0 and "advance" or offset < 0 and "retreat" or "here"
end

local rankFailure = "You must move closer to your opponent's rank to engage in combat."
local rankDirections = {
    ["You must retreat to that target."] = "retreat",
    ["You must advance to that target."] = "advance",
}
local rangeFailures = {
    [rankFailure] = true,
    ["You're too close."] = true,
    ["I don't see what you are referring to."] = true,
    ["You cannot move in that direction."] = true,
    ["You can't move in that direction."] = true,
}
local function handleRankFailure(line)
    if not hunt.target or hunt.lastKey ~= hunt.targetIdentity then return false end
    if hunt.grindTurning and not hunt.grindAttackEnabled and hunt.lastAction == "attack" then
        return rankDirections[line] ~= nil or rangeFailures[line] == true
    end
    local recovery = hunt.rankRecovery
    local required = rankDirections[line]
    if required and (hunt.lastAction == "attack" or hunt.lastAction == "turn" or hunt.lastAction == "range"
        or (hunt.lastAction == "tactical" and recovery)) then
        if not recovery or recovery.identity ~= hunt.targetIdentity then
            recovery = { identity = hunt.targetIdentity }
            hunt.rankRecovery = recovery
        end
        if recovery.required == required then return true end
        recovery.followedDirections = recovery.followedDirections or {}
        if recovery.followedDirections[required] then
            recovery.pending, recovery.required, recovery.tried = nil, nil, "both"
        else
            recovery.pending, recovery.required, recovery.reportRank = nil, required, nil
        end
        hunt.rangeCommand = nil
        releaseRankDelay()
        return true
    end
    if recovery and recovery.identity == hunt.targetIdentity and hunt.lastAction == "range" then
        if rangeFailures[line] or line:match("^You cannot retreat%f[%A]") or line:match("^You can't retreat%f[%A]")
            or line:match("^You cannot advance%f[%A]") or line:match("^You can't advance%f[%A]") then
            if recovery.tried == "retreat" then
                if recovery.alternateTried then recovery.tried = "both" else recovery.pending = "advance" end
            elseif recovery.tried == "advance" then
                if recovery.tacticalFirst == "advance" and not recovery.alternateTried then
                    recovery.pending, recovery.alternateTried = "retreat", true
                else
                    recovery.tried = "both"
                end
            end
            releaseRankDelay()
            return true
        end
    end
    if line ~= rankFailure or (hunt.lastAction ~= "attack" and hunt.lastAction ~= "turn") then return false end
    if hunt.combatRequest and hunt.combatRequest.openingGolem then
        hunt.combatRequest.openingGolem = nil
        hunt.tunnelMisses = math.min(2, hunt.tunnelMisses + 1)
    end
    if recovery and recovery.identity == hunt.targetIdentity and recovery.tried == "retry" then
        releaseRankDelay()
        return true
    end
    local sameTarget = recovery and recovery.identity == hunt.targetIdentity
    local direction = "retreat"
    local party = currentParty()
    local grouped = not hunt.grindTurning and party and (party.leader or next(party.followers))
    local known
    if not sameTarget and not hunt.hasPet and not hunt.unparsedMobList then
        known = not hunt.grindTurning and hunt.cachedTacticalDirection()
        if known == "advance" or known == "retreat" then
            direction = known
        elseif grouped or hunt.livingMobCount == 1 then
            direction = "tac"
        end
    elseif sameTarget and recovery.tried == "retreat" and not recovery.alternateTried then
        direction = "advance"
    end
    hunt.rangeCommand = nil
    hunt.rankRecovery = { identity = hunt.targetIdentity, pending = direction,
        tacticalFirst = sameTarget and recovery.tacticalFirst or (known == direction and direction or nil),
        alternateTried = sameTarget and (recovery.alternateTried or recovery.tried == "advance") or nil }
    releaseRankDelay()
    return true
end

local function readTacticalRank(line)
    local recovery = hunt.rankRecovery
    if not recovery or hunt.lastAction ~= "tactical" or recovery.tried ~= "tac" or recovery.pending or recovery.required
        or hunt.readingRoom or hunt.targetIdentity ~= recovery.identity then return end

    if line == "Standing in this rank is:" or line == "Standing in this rank are:" then
        recovery.reportRank = "here"
        return
    end
    local side, verb = line:match("^Standing (.-) at %d+ UDs?,%s+([a-z]+):$")
    if side and (verb == "is" or verb == "are") then
        if side == "behind you" then recovery.reportRank = "retreat"
        elseif side == "in front of you" then recovery.reportRank = "advance"
        else recovery.reportRank = nil end
        return
    end

    local rank = recovery.reportRank
    if not rank or normalized(line):find("[^%w%s%-,.'&()]") or line:match("%.$") then return end
    for member in line:gmatch("[^,]+") do
        local mob = normalized(member):gsub("^the%s+", "")
        local count = hunt.liveCounts[hunt.targetDescription] or 0
        if matchesTarget(mob) and (count == 1 or mob:match("^%d+%a+ ")) then
            if rank == "here" then
                if recovery.probe then hunt.tunnelMisses = 1 end
                recovery.tried = "retry"
            else
                recovery.pending, recovery.tacticalFirst = rank, rank
            end
            releaseRankDelay()
            return
        elseif mob == hunt.targetDescription then
            recovery.reportCount = (recovery.reportCount or 0) + 1
            if recovery.reportSide and recovery.reportSide ~= rank then recovery.splitRanks = true end
            recovery.reportSide = rank
        end
    end
end

function hunt.itemLootActive()
    return hunt.itemsEnabled and not hunt.inventoryPaused
end

local function queuePickup(keyword, fresh, name)
    if keyword == "coin" then
        if not hunt.coinsEnabled then return end
    elseif not hunt.itemLootActive() or (name and hunt.autoDroppedLoot[name]) then return end
    local misses = name and hunt.lootMisses[name]
    if misses and misses.exhausted then return end
    if fresh then hunt.pickupTried[keyword] = nil end
    if hunt.pickupTried[keyword] then return end
    if hunt.loot[keyword] then
        local current = hunt.loot[keyword]
        local nextValue, currentValue = lootValues[name], lootValues[current]
        if nextValue and (not currentValue or nextValue.cost > currentValue.cost) then hunt.loot[keyword] = name end
        return
    end
    hunt.loot[keyword] = name or true
    if not priorityLoot[keyword] then hunt.lootOrder[#hunt.lootOrder + 1] = keyword end
end

local function groundItemName(description)
    return normalized(description):gsub("%s+", " "):gsub("^%d+%s+", "")
        :gsub("^a pair of%s+", ""):gsub("^a set of%s+", "")
        :gsub("^a%s+", ""):gsub("^an%s+", ""):gsub("^some%s+", ""):gsub("^the%s+", "")
end

local function groundLootName(description)
    return (groundItemName(description):gsub("^open%s+", ""):gsub("^closed%s+", ""))
end

local function isFoodOrDrink(name)
    name = name:gsub("^half%-eaten%s+", ""):gsub("^partially eaten%s+", "")
        :gsub("^half%-full%s+", "")
    local row = itemSelectors[name]
    if row and (row.food or row.drink) then return true end
    if name:match("%f[%a]barrels?%s+of%s+water$") then return true end
    if consumableLoot[name] then return true end
    local noun = name:match("([%a'-]+)$")
    if noun == "waterskin" or noun == "canteen" or noun == "potion" then return true end
    local vessel = name:match("([%a'-]+)%s+of%s+")
    if not vessel then return false end
    return (vessel == "cup" or vessel == "mug" or vessel == "tankard" or vessel == "bottle"
        or vessel == "barrel" or vessel == "flask" or vessel == "jug" or vessel == "cask"
        or vessel == "glass" or vessel == "flagon") and (noun == "ale" or noun == "beer" or noun == "wine"
        or noun == "water" or noun == "tea" or noun == "coffee" or noun == "juice"
        or noun == "mead" or noun == "cider" or noun == "whiskey" or noun == "brandy" or noun == "rum")
end

local function groundLootKeyword(name)
    if name:match("%f[%a]coins?$") then return "coin" end
    local row = itemSelectors[name]
    local observed = row and ((row.groundExact and row.groundExact[1]) or (row.ground and row.ground[1]))
    if not observed and name:match("^quiver of ") then return "quiver" end
    local lastWord = name:match("%f[%a]([a-z][a-z0-9'-]*)$")
    return observed or groundLootKeywords[name] or objectKeywords[name] or lastWord
end

function hunt.inWetBar()
    return hunt.room == 1776 or hunt.roomTitle == "Haunted House, Wet Bar"
end

local function lootKeyword(name, anyDrop)
    if name == "bar" or (name == "wet bar" and hunt.inWetBar()) or isFoodOrDrink(name) then return end
    if name:match("%f[%a]coins?$") then return "coin" end
    local keyword = groundLootKeyword(name)
    if keyword and not excludedLootWords[keyword] and (priorityLoot[keyword] or anyDrop) then return keyword end
    for _, gear in ipairs(grindGearOrder) do
        if name == gear then return keyword end
    end
end

local function numberedGroundSelector(keyword, name)
    local ordinal = 0
    for _, item in ipairs(hunt.groundGear) do
        local catalog = itemSelectors[item]
        if item == name or groundLootKeyword(item) == keyword
            or (not (catalog and catalog.groundMisses and catalog.groundMisses[keyword])
                and (" " .. item .. " "):find(" " .. keyword .. " ", 1, true)) then
            ordinal = ordinal + 1
        end
        if item == name then return ordinal == 1 and keyword or ordinal .. " " .. keyword end
    end
end

local learnedLootKeywords = sharedLootWords and sharedLootWords.pickup
    or (previousHunt and previousHunt.lootKeywords) or {}
hunt.lootKeywords = learnedLootKeywords

local function maySelectLoot(item, word)
    if groundLootKeyword(item) == word or learnedLootKeywords[item] == word then return true end
    for otherWord in item:gmatch("[a-z][a-z0-9'-]*") do
        if otherWord:sub(1, #word) == word then return true end
    end
    return false
end

function hunt.isDepositBox(name)
    return name and name:match("%f[%a]safety[%s%-]+deposit%s+box%f[%A]") ~= nil
end

function hunt.isFixedGroundLoot(name)
    if hunt.isDepositBox(name) then return true end
    if (name == "bar" or name == "wet bar") and hunt.inWetBar() then return true end
    local fixed = hunt.fixedGroundLoot[hunt.room]
    return fixed and fixed[name] == true
end

function hunt.rememberFixedGroundLoot(name)
    if not hunt.room then return end
    local fixed = hunt.fixedGroundLoot[hunt.room] or {}
    hunt.fixedGroundLoot[hunt.room] = fixed
    fixed[name] = true
end

local function chooseLootWord(name, keyword)
    if hunt.isFixedGroundLoot(name) then return end
    local misses = hunt.lootMisses[name] or {}
    local row = itemSelectors[name]
    local knownMisses = row and row.groundMisses
    if misses.exhausted then return end
    local function usable(word, unique)
        if not word or #word < 2 or misses[word] or (knownMisses and knownMisses[word])
            or excludedLootWords[word] then return false end
        if hunt.inWetBar() and (("bar"):sub(1, #word) == word or ("wet"):sub(1, #word) == word) then return false end
        if sharedLootWords and sharedLootWords.rejected and sharedLootWords.rejected("pickup", name, word) then return false end
        for _, item in ipairs(hunt.groundGear) do
            if item ~= name and (unique or isFoodOrDrink(item)
                or item:match("%f[%a]backpacks?%f[%A]") or hunt.discardedContainers[item])
                and maySelectLoot(item, word) then return false end
        end
        return true
    end
    local learned = learnedLootKeywords[name]
    if type(learned) == "string" and learned:match("^[a-z][a-z0-9'-]+$")
        and usable(learned, learned ~= keyword) then return learned end
    for _, word in ipairs(row and row.groundExact or {}) do
        if usable(word, word ~= keyword) then return word end
    end
    if usable(keyword, false) then return keyword end
    for _, word in ipairs(row and row.ground or {}) do
        if name:find(word, 1, true) and usable(word, true) then
            for fullWord in name:gmatch("[a-z][a-z0-9'-]*") do
                if fullWord:sub(1, #word) == word and usable(fullWord, true) then return fullWord end
            end
        end
    end
    local fallback = groundLootFallbacks[name]
    if usable(fallback, true) then return fallback end
    local words = {}
    for word in name:gmatch("[a-z][a-z0-9'-]*") do words[#words + 1] = word end
    for index = #words, 1, -1 do
        if usable(words[index], true) then return words[index] end
    end
end

function hunt.portableMusicBox(name)
    return name == "delicately crafted gold music box"
end

local function containerInfo(description)
    local name = groundItemName(description):gsub("^your%s+", "")
    local state
    while true do
        local prefix, base = name:match("^(%a+)%s+(.+)$")
        if prefix ~= "open" and prefix ~= "closed" and prefix ~= "broken" and prefix ~= "locked" then break end
        if not state or prefix == "broken" or (prefix == "locked" and state ~= "broken") then state = prefix end
        name = base
    end
    -- A music box is portable loot. Keep it closed and use its catalog
    -- selector for pickup and packing instead of treating it as a chest.
    if hunt.portableMusicBox(name) and state ~= "broken" and state ~= "locked" then return end
    if name == "multicolored patched cotton carry-all" then return name, "carry", state, false end
    local keyword = objectKeywords[name] or name:match("%f[%a]([a-z][a-z0-9'-]*)$")
    local backpack = name:match("%f[%a]backpacks?%f[%A]") ~= nil or keyword == "backpack" or hunt.isDepositBox(name)
    if containerKeywords[keyword] or backpack then return name, keyword, state, backpack end
end

function hunt.isOakRoom(title)
    local name = normalized(title):gsub("%.$", "")
    return name == "oak woods" or name == "woodland clearing" or name == "woodland cleaning"
        or name == "large grassland clearing"
end

function hunt.oakRoomName(id)
    local area = hunt.oakPatrol
    local observed = area.titles[id]
    if observed then return observed end
    local label = type(getRoomUserData) == "function" and getRoomUserData(id, "dghud.room_name")
    if label and label ~= "" then return label end
    return type(getRoomName) == "function" and getRoomName(id) or nil
end

function hunt.oakNeighbors(room)
    local area = hunt.oakPatrol
    local exits = type(getRoomExits) == "function" and getRoomExits(room)
    local known = {}
    if area.kind == "lair" and hunt.lairExits[room] then
        for direction, id in pairs(hunt.lairExits[room]) do known[direction] = id end
    end
    if type(exits) == "table" then
        for key, id in pairs(exits) do
            local direction = shortDirections[key] or key
            if opposites[direction] then known[direction] = tonumber(id) end
        end
    end
    for direction, id in pairs(area.links[room] or {}) do known[direction] = id end
    if room == area.returnFrom and area.returnDirection and not known[area.returnDirection] then
        known[area.returnDirection] = area.returnTo
    end
    return known
end

function hunt.oakReturnDirection(room, choices)
    local visited, queue = { [room] = true }, {}
    for _, choice in ipairs(choices) do
        if not visited[choice.room] then
            visited[choice.room] = true
            queue[#queue + 1] = { room = choice.room, direction = choice.direction }
        end
    end
    local index = 1
    while queue[index] and index <= 128 do
        local current = queue[index]
        if hunt.patrolContains(hunt.oakRoomName(current.room), current.room) then return current.direction end
        local loops = hunt.loopExits[current.room] or {}
        for direction, destination in pairs(hunt.oakNeighbors(current.room)) do
            if not loops[direction] and not visited[destination] then
                visited[destination] = true
                queue[#queue + 1] = { room = destination, direction = current.direction }
            end
        end
        index = index + 1
    end
end

function hunt.oakDirection(preferred, avoid)
    local area, room = hunt.oakPatrol, hunt.room
    if not area or not room then return end
    local neighbors = hunt.oakNeighbors(room)
    local loops = hunt.loopExits[room] or {}
    local blocked = area.blocked[room] or {}
    local inside = hunt.patrolContains(hunt.roomTitle, room)
    local back = opposites[hunt.lastDirection]
    local now = getEpoch()
    local best, bestAge, choices = nil, nil, {}
    for _, direction in ipairs(hunt.exits) do
        local destination = neighbors[direction]
        if destination and destination ~= room and not loops[direction] and not (avoid and avoid[direction])
            and not (hunt.escapeTried and hunt.escapeTried[direction])
            and now >= (blocked[direction] or 0) then
            if not inside then
                choices[#choices + 1] = { room = destination, direction = direction }
            elseif hunt.patrolContains(hunt.oakRoomName(destination), destination) then
                if direction == preferred then return direction end
                local age = area.visits[destination] or 0
                if not best or age < bestAge or (age == bestAge and best == back and direction ~= back) then
                    best, bestAge = direction, age
                end
            end
        end
    end
    if not inside then best = hunt.oakReturnDirection(room, choices) end
    if best then
        area.noRouteRoom = nil
    elseif area.noRouteRoom ~= room then
        message("No confirmed exit within the selected hunting area. Auto-walk is waiting.")
        area.noRouteRoom = room
    end
    return best
end

function hunt.rejectOakWalk(now)
    local area, movement = hunt.oakPatrol, hunt.pendingDirection
    if not area or not movement or hunt.lastAction ~= "walk" then return false end
    if movement.room then
        area.blocked[movement.room] = area.blocked[movement.room] or {}
        area.blocked[movement.room][movement.direction] = now + 8
    end
    hunt.pendingDirection = nil
    hunt.needsLook, hunt.lookAfter = true, now
    releaseActionDelay()
    return true
end

function hunt.rejectChaseExit(now, retry)
    local movement, pursuit = hunt.pendingDirection, hunt.pursuit
    if hunt.lastAction ~= "chase" or not movement or movement.room ~= hunt.room then return false end
    hunt.pendingDirection = nil
    hunt.needsLook, hunt.lookAfter = true, now
    releaseActionDelay()
    if retry and pursuit and not pursuit.retried then
        pursuit.departed, pursuit.retried = false, true
    else
        hunt.pursuit = nil
        local area = hunt.oakPatrol
        if area then
            area.blocked[hunt.room] = area.blocked[hunt.room] or {}
            area.blocked[hunt.room][movement.direction] = now + settings.scoutRetryDelay
        end
    end
    return true
end

function hunt.scoutRoomCount(list, limit, oakRoom, cavern)
    local entries = roomMobEntries(list or "")
    if not entries then return end
    local living, targets = 0, 0
    local bestPriority = math.huge
    local pets = {}
    for _, entry in ipairs(entries) do
        if entry.pet then
            pets[entry.keyword or entry.name] = true
            for word in entry.name:gmatch("[a-z0-9'-]+") do pets[word] = true end
        elseif not entry.corpse and entry.name ~= "mercenary instructor"
            and not hunt.skipAreaMob(entry.name, oakRoom, cavern) then
            living = living + 1
        end
    end
    if living > limit then return nil, nil, true end
    for _, entry in ipairs(entries) do
        if entry.keyword and not entry.pet and not entry.corpse and entry.name ~= "mercenary instructor"
            and not hunt.skipAreaMob(entry.name, oakRoom, cavern)
            and targetAllowed(classifiedUndead(entry.name, entry.keyword)) then
            local overlapsPet = false
            for word in pairs(pets) do
                if word:sub(1, #entry.keyword) == entry.keyword then overlapsPet = true; break end
            end
            if not overlapsPet then
                targets = targets + 1
                if oakRoom then bestPriority = math.min(bestPriority, oakTargetPriority(entry.keyword)) end
            end
        end
    end
    if targets > 0 or living == 0 then return targets, bestPriority, true end
    return nil, nil, true
end

-- Keep the southern passage out of the cavern patrol, even for emergency moves.
function hunt.blockedExit(room, direction)
    return tonumber(room) == 10656 and (shortDirections[direction] or direction) == "south"
end

function hunt.visibleDirections(text, origin)
    local exits, seen = {}, {}
    for word in text:lower():gmatch("%S+") do
        local direction = word:match("^([a-z]+)%*?[.,]?$")
        direction = shortDirections[direction] or direction
        if opposites[direction] and not seen[direction] and not hunt.blockedExit(origin, direction) then
            exits[#exits + 1], seen[direction] = direction, true
        end
    end
    return exits
end

function hunt.startScout(choices, now, limit, pursuit)
    hunt.scoutScan = { exits = choices, index = 1, limit = limit, pursuit = pursuit,
        deadline = now + settings.scoutReplyTimeout }
    hunt.sendingScout = true
    for _, choice in ipairs(choices) do send("look " .. choice.direction) end
    hunt.sendingScout = nil
end

function hunt.readScout(line)
    local scan = hunt.scoutScan
    if not scan or scan.complete then return false end
    local title = line:match("^%[([%a][^%]]*)%]$")
    local exits = line:match("^Obvious paths:%s*(.*)$") or line:match("^Obvious exits:%s*(.*)$")
    local missing = line == "There is nothing in that direction!" or line == "It's too dark there to see anything."
        or line:match("^It's too dark to see anything!")
        or line == "You cannot see in that direction." or line == "You can't see in that direction."
    if line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full") then
        scan.discard = true
        if line == "** Command Queue Cleared." then scan.deadline = getEpoch() end
        return false
    end
    if title then
        if scan.view then scan.discard = true end
        scan.view = { title = title }
        return true
    end
    local view = scan.view
    if missing or exits then
        if exits and not view then scan.discard = true end
        local entry = scan.exits[scan.index]
        entry.occupied = view and view.occupied
        if view and not missing and not view.occupied and not view.incomplete
            and (not view.mobs or view.mobs:match("%.$")) and hunt.destinationAllowed(view.title, entry.destination) then
            if scan.pursuit then
                entry.exitCount = #hunt.visibleDirections(exits)
                if scan.pursuit.retried or scan.pursuit.returning or scan.pursuit.cavernSouth then
                    local oakRoom = hunt.isOakRoom(view.title)
                    local cavern = hunt.crystalCavern(view.title, entry.destination)
                    for _, mob in ipairs(roomMobEntries(view.mobs or "") or {}) do
                        if not mob.pet and not mob.corpse and not hunt.skipAreaMob(mob.name, oakRoom, cavern)
                            and ((scan.pursuit.returning and mob.keyword
                            and targetAllowed(classifiedUndead(mob.name, mob.keyword))) or mob.name == scan.pursuit.description) then
                            entry.pursuedPresent = true
                            break
                        end
                    end
                end
            else
                local targets, priority, complete = hunt.scoutRoomCount(view.mobs, scan.limit, hunt.isOakRoom(view.title),
                    hunt.crystalCavern(view.title, entry.destination))
                if complete then
                    entry.exitCount = #hunt.visibleDirections(exits)
                    entry.targets, entry.priority = targets, priority
                end
            end
        end
        scan.view, scan.index = nil, scan.index + 1
        scan.complete = scan.index > #scan.exits
        scan.deadline = getEpoch() + settings.scoutReplyTimeout
        return true
    end
    if not view then return false end

    if line:match("^In the area is ") or line:match("^In the area are ")
        or line:match("^In the room is ") or line:match("^In the room are ") then
        view.occupied = true
        return true
    end
    local mobs = line:match("^You see (the %d+%a+ .+)$")
    if mobs then
        view.mobs = view.mobs and view.mobs:gsub("%.$", "") .. ", " .. mobs or mobs
        return true
    end
    if view.mobs and not view.mobs:match("%.$") then
        if #view.mobs + #line <= 4096 then view.mobs = view.mobs .. " " .. line
        else view.incomplete = true end
        return true
    end
    -- Keep remote room prose away from the local ground-loot and combat readers.
    return not (line:match("^The .- at you!") or line:match("^Your .+ takes %d+ points? of ")
        or line:match("^An? .+ enters, following ") or line:match("^An? .+ runs in from ")
        or line:match("^An? .+ leaps from the shadows!") or line:match("^%a.- just entered ")
        or (hunt.inSpiralingTunnel() and line:match("^An? .+ just wandered in .+!$"))
        or line:match("^%a.- just went ") or line:match("^%[[%d.]+ sec%. delay%]$"))
end

function hunt.groupCrowdApplies(groupmates, healer)
    if not hunt.crowdEnabled or hunt.monLimitEnabled or hunt.grindTurning or hunt.canTurn or healer then return false end
    local party = currentParty()
    return party and not party.leader and groupmates and next(groupmates) ~= nil
end

function hunt.scoutDirection(now)
    local scan = hunt.scoutScan
    if scan then
        if not scan.complete then return end
        if scan.pursuit then hunt.scoutScan = nil; return end
        local best, fallback
        local back = opposites[hunt.lastDirection]
        local function fallbackPriority(exit)
            return (exit.back and 2 or 0) + (exit.targets == nil and 1 or 0)
        end
        for _, option in ipairs(scan.exits) do
            if option.targets and option.targets > 0 then
                if not best or option.targets > best.targets or (option.targets == best.targets
                    and (option.priority < best.priority or (option.priority == best.priority
                        and (option.age < best.age or (option.age == best.age
                            and best.direction == back and option.direction ~= back))))) then
                    best = option
                end
            end
            if option.exitCount then
                if not fallback or fallbackPriority(option) < fallbackPriority(fallback)
                    or (fallbackPriority(option) == fallbackPriority(fallback) and (option.recent < fallback.recent
                        or (option.recent == fallback.recent and (option.exitCount > fallback.exitCount
                            or (option.exitCount == fallback.exitCount and option.age < fallback.age))))) then
                    fallback = option
                end
            end
        end
        if not scan.discard and now <= scan.deadline then
            for _, option in ipairs(scan.exits) do
                if option.exitCount then hunt.skippedChaseExits[option.direction] = nil end
            end
            if best then return best.direction end
            if fallback then return fallback.direction, fallback.targets == nil and scan.limit or nil end
        end
        hunt.scoutScan = nil
        if scan.discard then
            hunt.needsLook, hunt.lookAfter = true, now
        elseif best or fallback then
            hunt.scoutRetryAt = nil
        else
            hunt.scoutRetryAt = now + settings.scoutRetryDelay
            message("No readable, player-free exit in the hunting area. Waiting to scout again.")
        end
        return
    end
    if now < (hunt.scoutRetryAt or 0) then return end

    local area, room = hunt.oakPatrol, hunt.room
    local neighbors = area and room and hunt.oakNeighbors(room)
    if not neighbors then
        neighbors = {}
        local mapped = room and type(getRoomExits) == "function" and getRoomExits(room)
        if type(mapped) == "table" then
            for direction, id in pairs(mapped) do neighbors[shortDirections[direction] or direction] = tonumber(id) end
        end
    end
    local patrol = hunt.scoutPatrol
    local visited = patrol.links[room] or {}
    local previousRoom = patrol.recent[#patrol.recent - 1]
    local back = opposites[hunt.lastDirection]
    local blocked = area and area.blocked[room] or hunt.yardBlockedExits or {}
    local loops = hunt.loopExits[room] or {}
    local choices = {}
    for _, direction in ipairs(hunt.exits) do
        local destination = visited[direction] or neighbors[direction]
        local title = area and destination and hunt.oakRoomName(destination)
        local allowed = not area or (area.kind == "lair" and hunt.inOrkLair(destination))
            or (area.kind ~= "lair" and (normalized(title) == "" or hunt.patrolContains(title, destination)))
        local blockedUntil = blocked[direction]
        if not loops[direction] and blockedUntil ~= true and now >= (blockedUntil or 0)
            and (not destination or destination ~= room) and allowed then
            local recent = 0
            for index, id in ipairs(patrol.recent) do
                if id == destination then recent = index end
            end
            choices[#choices + 1] = { direction = direction, destination = destination, age = (area and area.visits[destination]) or 0,
                recent = recent, back = direction == back or (destination ~= nil and destination == previousRoom) }
        end
    end
    if #choices == 0 then
        hunt.scoutRetryAt = now + settings.scoutRetryDelay
        message("No eligible exits to scout. Waiting for a route.")
        return
    end
    local limit = hunt.monLimit
    local _, groupmates, healer = roomOccupied()
    if hunt.groupCrowdApplies(groupmates, healer) then limit = math.min(limit, settings.crowdRetreatAt - 1) end
    hunt.startScout(choices, now, limit)
end

function hunt.nestsLootContainers()
    if hunt.grindTurning then return false end
    if hunt.breakBagsEnabled then return false end
    if hunt.inOrkLair(hunt.room) then return true end
    if hunt.isOakRoom(hunt.roomTitle) then hunt.keepOakContainers = true end
    return hunt.keepOakContainers == true or not hunt.breakBagsEnabled
end

function hunt.rigidLoot(keyword)
    return keyword == "coffer" or keyword == "chest" or keyword == "box" or keyword == "strongbox"
end

function hunt.lairPacking()
    if not hunt.itemLootActive() or not hunt.nestsLootContainers() then return end
    hunt.lairLoot = hunt.lairLoot or { pending = {} }
    return hunt.lairLoot
end

function hunt.setLootCount(count, estimated)
    local wasFull = hunt.gearInventoryFull
    hunt.lootInventoryCount = count
    hunt.gearInventoryFull = count >= settings.lootSlotLimit
    hunt.slotEstimate = estimated
    if estimated then return end
    hunt.slotReportAt, hunt.slotReportRoom = getEpoch(), hunt.room
    if wasFull and not hunt.gearInventoryFull then
        hunt.swapTried = nil
        if hunt.lootSwap and hunt.lootSwap.stage == "choose" then hunt.lootSwap = nil end
    end
    local refused = hunt.recountPickup
    if refused then
        hunt.recountPickup, hunt.refreshInventory = nil, nil
        hunt.pickupTried[refused.keyword] = nil
        hunt.needsLook = true
        message(("Inventory checked. %d/%d loot slots used. %s"):format(count, settings.lootSlotLimit,
            hunt.gearInventoryFull and "Keeping the last slot free." or "Checking the floor before retrying."))
    end
end

-- The game omits "Items carried:" when every item is worn. Require a real
-- equipment slot on each row and a money summary before the final weight.
-- Coins and pack contents can affect the weight without using extra slots.
function hunt.observeEquippedReport(scan, line)
    if line:match("^you have %d+ silver pieces? and %d+ gold pieces?%.$")
        or line:match("^you are carrying a total net worth of %d+ silver%.$") then
        scan.moneySummary = true
    elseif line:find(" lb", 1, true) and line:find("[", 1, true) then
        local _, slot = gearReplacement.inventoryItem(line)
        if scan.moneySummary or not slot or not slot:match("^%b()$") then
            scan.unverifiedSlot = true
        else
            scan.equippedRow = true
        end
    end
end

function hunt.validLootReport(scan, line, carried)
    if scan.daggerInterleaved or scan.invalidReport then return false end
    local total = tonumber(line:match("^your inventory totals ([%d.]+) lbs?%.$"))
    if not carried then
        return scan.sawEquipped and scan.equippedRow and scan.moneySummary and total ~= nil
            and not scan.unverifiedSlot
    end
    if scan.sawEquipped then return total ~= nil end
    -- For a carried-only list, verify both hands and the reported weight.
    local data = vitals()
    return data.weapon_readied == false and data.shield_readied == false
        and total and math.abs((scan.carriedWeight or 0) - total) < 0.001
end

function hunt.incompleteLootReport(now)
    local countOnly = hunt.lootSwap and hunt.lootSwap.countOnly
    hunt.lootSwap, hunt.swapTarget, hunt.containerWork = nil, nil, nil
    hunt.retrying.inventory, hunt.retrying.container = nil, nil
    hunt.lootInventoryCount, hunt.refreshInventory = nil, nil
    if hunt.lairLoot then hunt.lairLoot.inventory, hunt.lairLoot.scanned = nil, nil end
    if not hunt.itemLootActive() then return end
    if not hunt.inventoryRetry then
        hunt.inventoryRetry, hunt.refreshInventory = true, countOnly or hunt.recountPickup ~= nil
        hunt.lootReadyAt = now + 1
        hunt.lastRecovery = "Inventory incomplete. Retrying once."
    else
        hunt.inventoryPaused = true
        hunt.lastRecovery = "Item pickup and packing paused. Check inventory, then use thehunt items on to retry."
        hunt.freshOrkDrops, hunt.rogueStow, hunt.orkContainers, hunt.lootOrder = nil, nil, {}, {}
        for key in pairs(hunt.loot) do if key ~= "coin" then hunt.loot[key] = nil end end
    end
    message(hunt.lastRecovery)
end

function hunt.reconcileLairInventory(work)
    local packing = hunt.lairLoot
    if not work.inventoryComplete then return end
    packing.inventory = work.packInventory
    if not packing.active or not hunt.lairBagSelector(packing.inventory,packing.active) then
        packing.active, packing.itemCount = nil, nil
        for _, row in ipairs(packing.inventory) do
            if row.bag and row.carried and not row.backpack and row.state == "open"
                and not hunt.rigidLoot(row.keyword) and hunt.lairBagSelector(packing.inventory,row.bag) then
                packing.active = row.bag
                break
            end
        end
    end
    local previous = packing.pending
    packing.pending = {}
    for _, row in ipairs(work.looseItems) do
        if #packing.pending == 24 then break end
        local prior
        for i, pending in ipairs(previous) do
            if pending.name == row.name then prior = table.remove(previous, i); break end
        end
        packing.pending[#packing.pending + 1] = prior or row
    end
end

hunt.lairPackWords = {
    ["curled millipede exoskeleton"] = "millipede",
    ["elindalian wildflower"] = "elind",
    ["smooth white sharpening stone"] = "sharp",
}

function hunt.lairPackSelector(inventory, item)
    local name = item.name
    if not hunt.packEligible(name) then return end
    if hunt.isPersonalHandGear(name) or isFoodOrDrink(name) or containerInfo(name)
        or name:match("^broken ") or name:match("^ruined ") or name:match("%f[%a]packs?%f[%A]$")
        or name:match("%f[%a]quivers?%f[%A]") or name:match("%f[%a]runes?%f[%A]") then return end
    if not item.picked and (hunt.weaponRotationEnabled or hunt.inMercenaryYard())
        and (name:match("short iron mace$") or name:match("short iron rapier$")
            or name:match("short iron dagger$") or name:match("%f[%a]sword$")) then return end
    local packing = hunt.lairLoot
    local misses = packing.misses and packing.misses[name] or {}
    local catalog = itemSelectors[name] or {}
    local words = {}
    local function add(word)
        if type(word) == "string" and word:match("^[a-z][a-z0-9'-]+$")
            and not excludedLootWords[word] and not misses[word]
            and not (catalog.containerMisses and catalog.containerMisses[word]) then words[#words + 1] = word end
    end
    for _, word in ipairs(catalog.pack or {}) do add(word) end
    add(packing.words and packing.words[name])
    add(hunt.lairPackWords[name])
    -- A successful pickup is stronger evidence than the final word of the description.
    if item.picked then add(item.word) end
    add(learnedLootKeywords[name])
    for _, word in ipairs(catalog.containerExact or {}) do add(word) end
    for _, word in ipairs(catalog.container or {}) do add(word) end
    for _, word in ipairs(catalog.ground or {}) do add(word) end
    add(catalog.word)
    add(item.word)
    for word in name:gmatch("[a-z][a-z0-9'-]*") do add(word) end
    for _, word in ipairs(words) do
        local ordinal, safe = 1, true
        local carried
        for _, row in ipairs(inventory) do
            local exceptions = catalog.packPrefixExceptions and catalog.packPrefixExceptions[word]
            local knownOverlap = not row.carried and exceptions and exceptions[row.name] == true
            if row.name == name or (not knownOverlap and maySelectLoot(row.name, word)) then
                if row.carried and row.name == name then
                    carried = carried or row
                elseif not row.carried and (" " .. row.name .. " "):find(" " .. word .. " ", 1, true) then
                    ordinal = ordinal + row.quantity
                else
                    safe = false
                    break
                end
            end
        end
        if carried and safe then return ordinal == 1 and word or ordinal .. " " .. word, word, carried end
    end
end

function hunt.carriedContainerSelector(inventory, name, state, firstCopy)
    local _, keyword = containerInfo(name)
    if not keyword then return end
    local ordinal, selected, matches, selectedRow = 0, nil, 0, nil
    for _, row in ipairs(inventory) do
        if row.keyword == keyword then
            local matchesState = row.state == state or (state == "locked" and row.state == "closed")
            if row.carried and row.bag == name and matchesState and not row.backpack then
                matches = matches + row.quantity
                if not selected then
                    selected = ordinal == 0 and keyword or (ordinal + 1) .. " " .. keyword
                    selectedRow = row
                end
            end
            ordinal = ordinal + row.quantity
        elseif not selected and maySelectLoot(row.name, keyword) then
            -- A prefix such as "baggy" may change a later bag's ordinal,
            -- but cannot change the ordinal of a bag already counted.
            -- Keep scanning for identical copies even after a match.
            return
        end
    end
    if firstCopy and matches > 0 then return selected, selectedRow end
    if matches == 1 then return selected end
end

function hunt.lairBagSelector(inventory, name)
    return hunt.carriedContainerSelector(inventory, name, "open")
end

-- A hard container is always an outer container. Only compare explicit sizes.
function hunt.nestAllowed(source, destination)
    local _, key, state, protected = containerInfo(source)
    local _, outer, outerState, personal = containerInfo(destination)
    if not key or not outer or protected or personal or source == destination or hunt.rigidLoot(key)
        or state == "broken" or outerState == "broken" then return false end
    local sizes = {tiny=1, small=2, medium=3, average=3, large=4, huge=5}
    local a, b = sizes[source:match("^%a+")], sizes[destination:match("^%a+")]
    return not a or not b or a <= b
end

-- These are item-specific size replies, not limits on every sack or box.
hunt.packFits = {
    ["two-handed longspear"] = {
        ["crafted hemp sack"] = false,
        ["scuffed steelwood box"] = false,
        ["large enchanting bearskin pouch"] = true,
    },
    ["bronze rapier"] = {
        ["small faded burlap bag"] = false,
        ["faded calfhide bag"] = true,
    },
    ["crudely sharpened obsidian spike"] = { ["small faded burlap bag"] = true },
    ["steelwood handled iron flanged mace"] = {
        ["small faded burlap bag"] = false,
        ["faded calfhide bag"] = true,
    },
    ["large discolored burlap bag"] = {
        ["scuffed steelwood box"] = false,
        ["faded calfhide bag"] = false,
        ["large dented titanium box"] = true,
    },
    ["large enchanting bearskin pouch"] = {
        ["scuffed steelwood box"] = false,
        ["faded calfhide bag"] = false,
        ["large shiny titanium chest"] = true,
    },
    ["crafted hemp sack"] = {
        ["small faded burlap bag"] = false,
        ["large discolored burlap bag"] = true,
    },
}

function hunt.rejectPair(p, source, destination, bulky)
    p.rejectedNests = p.rejectedNests or {}
    p.rejectedNests[source] = p.rejectedNests[source] or {}
    p.rejectedNests[source][destination] = true
    if bulky then
        p.bulky = p.bulky or {}
        p.bulky[source] = true
    end
end

-- A reported weight limit applies to this load. A heavy bag can fail
-- where the next loose drop fits. Only a slot refusal retires a hard box.
function hunt.checkFailedFit(p, work, source, full, heavy, tooSmall)
    hunt.rejectPair(p, source, work.name, heavy or tooSmall or work.previous)
    p.retired = p.retired or {}
    p.recheck = p.recheck or {}
    local _, keyword = containerInfo(work.name)
    local hard = hunt.rigidLoot(keyword)
    -- Only learn from an explicit weight reply and one known source item.
    -- Keep the bound on this inventory row, so a fresh scan clears it.
    local row = work.packRow
    local weight = row and row.quantity == 1 and row.weight or (work.previous and work.previous.weight)
    if heavy and weight and weight > 0 and work.destinationRow then
        local dest = work.destinationRow
        dest.rejectedWeight = math.min(dest.rejectedWeight or weight, weight)
    end
    if full and not heavy and not tooSmall then p.retired[work.name] = true end
    if heavy and not hard and work.packItem and ((p.bagCounts or {})[work.name] or 0) > 0 then
        p.heavyBags = p.heavyBags or {}
        p.heavyBags[work.name] = true
    end
    -- Re-read containers changed since the last complete look. Never
    -- repeat a look when that very report led to the rejected put.
    for _, name in ipairs({work.name, work.previous and work.previous.name}) do
        if not (p.inspected and p.inspected[name]) then p.recheck[name] = true end
    end
end

function hunt.resetFitChecks(p)
    p.recheck, p.inspected, p.heavyBags, p.waterBarrels, p.bulky = nil, nil, nil, nil, nil
end

function hunt.packingChanged(p, name, addedWeight)
    if p.inspected then p.inspected[name] = nil end
    if not addedWeight then return end
    for _, row in ipairs(p.inventory or {}) do
        if row.carried and row.bag == name and row.weight then
            row.weight = row.weight + addedWeight
            break
        end
    end
end

-- Only complete, unambiguous carried rows are ever used for a put.
-- Choose soft bags first, with a stable preference for the current bag.
function hunt.packChoices(p)
    local bags, closed = {}, {}
    for _, row in ipairs(p.inventory) do
        if row.bag and row.carried and not row.backpack and row.quantity == 1
            and hunt.packEligible(row.bag)
            and (row.state == "open" or row.state == "closed")
            and not (row.state == "closed" and p.rejectedClosed and p.rejectedClosed[row.bag]) then
            local selector = hunt.carriedContainerSelector(p.inventory, row.bag, row.state)
            if selector then
                local hard = hunt.rigidLoot(row.keyword)
                local bag = {name=row.bag, keyword=row.keyword, selector=selector, hard=hard,
                    count=p.bagCounts[row.bag], full=p.retired[row.bag], weight=row.weight,
                    heavy=p.heavyBags and p.heavyBags[row.bag], row=row}
                local list = row.state == "open" and bags or closed
                list[#list+1] = bag
            end
        end
    end
    return bags, closed
end

function hunt.planPacking(p)
    p.bagCounts, p.retired = p.bagCounts or {}, p.retired or {}
    p.rejectedNests = p.rejectedNests or {}
    p.rejectedClosed = p.rejectedClosed or {}
    local bags, closed = hunt.packChoices(p)
    local pressure = (hunt.lootInventoryCount or 0) > 20
    local function inspect(b)
        return {name=b.name, selector=b.selector, nest=true, stage="inspect bag"}
    end
    if p.recheck then
        for _, b in ipairs(bags) do
            if p.recheck[b.name] then return inspect(b) end
        end
        p.recheck = nil
    end
    local function openBag(b)
        return {name=b.name, keyword=b.keyword, nest=true, lair=true,
            lairAdopt=true, pickedState="closed", coinTakes=0, stage="inventory"}
    end
    local function selectBag(b)
        p.active, p.itemCount = b.name, b.count
        if b.count == nil then return inspect(b) end
    end
    local function destination(source, nesting, hard, weight, preferred)
        local rejected = p.rejectedNests[source] or {}
        local fits = hunt.packFits[source]
        local function eligible(b)
            if b.hard ~= hard or b.full or b.count == false or rejected[b.name] or (fits and fits[b.name] == false) then return false end
            if weight and b.row.rejectedWeight and weight >= b.row.rejectedWeight then return false end
            if p.waterBarrels and p.waterBarrels[b.name] then return false end
            if preferred == "spear" and b.keyword ~= "chest" and b.keyword ~= "coffer" then return false end
            return not nesting or hunt.nestAllowed(source,b.name)
        end
        local function choose(list)
            local chosen, best
            for _, b in ipairs(list) do
                if eligible(b) then
                    local score = b.name == p.active and 1 or 0
                    if hard or nesting then
                        -- Rank by size and load, never infer a fixed capacity.
                        local size = b.name:match("^large ") and 1 or b.name:match("^small ") and -1 or 0
                        score = size * 10 - (b.weight or 0) - (b.count or 0)
                        if b.name == p.active and not nesting then score = score + 4 end
                    end
                    if fits and fits[b.name] then score = score + 50 end
                    if b.heavy then score = score - 100 end
                    if not chosen or score > best then chosen, best = b, score end
                end
            end
            return chosen
        end
        local chosen = choose(bags)
        if chosen then return chosen end
        chosen = choose(closed)
        if chosen then return chosen, true end
    end
    -- Count only for ranking. Five things in a chest do not prove that it is full.
    if pressure and #bags + #closed > 1 then
        for _, b in ipairs(bags) do
            if b.count == nil then return inspect(b) end
        end
    end
    local function nest(fullOnly)
        local source, target, needsOpen
        for _, b in ipairs(bags) do
            if not b.hard and b.count ~= false and not (p.waterBarrels and p.waterBarrels[b.name])
                and (b.full or b.heavy or not fullOnly)
                and (not source or (tonumber(b.count) or 0) > (tonumber(source.count) or 0)) then
                local hardFirst = b.full or b.heavy or (p.bulky and p.bulky[b.name]) or false
                local dest, open = destination(b.name,true,hardFirst,b.weight)
                if not dest or open then
                    local spare, closedSpare = destination(b.name,true,not hardFirst,b.weight)
                    if not dest or (spare and not closedSpare) then dest, open = spare, closedSpare end
                end
                if dest then source, target, needsOpen = b, dest, open end
            end
        end
        if not source then return end
        if needsOpen then return openBag(target) end
        if target.count == nil then return inspect(target) end
        return { name=target.name, selector=target.selector, previous={name=source.name, weight=source.weight},
            destinationRow=target.row,
            previousSelector=source.selector, nest=true, lairRotate=true, stage="nest" }
    end
    local work = nest(true)
    if work then return work end
    -- One oversized item does not make a pouch unusable for smaller loot.
    local i = 1
    while i <= #p.pending do
        local item = p.pending[i]
        local selector, word, row = hunt.lairPackSelector(p.inventory,item)
        if not selector then table.remove(p.pending,i)
        else
            local b, open
            local weight = row.quantity == 1 and row.weight
            if item.name == "two-handed longspear" then
                b, open = destination(item.name,false,true,weight,"spear")
            elseif p.bulky and p.bulky[item.name] then
                b, open = destination(item.name,false,true,weight)
            end
            if not b then b, open = destination(item.name,false,false,weight) end
            if not b then b, open = destination(item.name,false,true,weight) end
            if b then
                if open then return openBag(b) end
                return selectBag(b) or { name=b.name, packItem=item, nest=true, stage="pack item",
                    selector=b.selector, daggerSelector=selector, packWord=word, packRow=row, destinationRow=b.row }
            end
            i = i + 1
        end
    end
    if pressure then
        work = nest(false)
        if work then return work end
        if #bags == 0 and #closed > 1 then
            for _, b in ipairs(closed) do if not b.hard then return openBag(b) end end
        end
    end
    -- Inspect the preferred open bag once, even on an empty loot queue.
    local best
    for _, b in ipairs(bags) do
        if not b.full and b.count ~= false and not (p.waterBarrels and p.waterBarrels[b.name])
            and (not best or (best.hard and not b.hard)
            or (best.hard == b.hard and b.name == p.active)) then best = b end
    end
    if best then return selectBag(best) end
end

function hunt.finishOakContainer(work)
    if work.lair and work.opened then
        local packing = hunt.lairLoot
        packing.inventory = nil
        -- The opening reply changes one known carried row. Keep the ordinal
        -- evidence from that report only when both sections completed.
        if work.packInventory and work.inventoryComplete and not work.daggerInterleaved then
            local selector = hunt.carriedContainerSelector(work.packInventory, work.name, work.pickedState)
            if selector and selector == work.selector then
                for _, row in ipairs(work.packInventory) do
                    if row.carried and row.bag == work.name and row.state == work.pickedState then row.state = "open" end
                end
                packing.inventory = work.packInventory
            end
        end
        if packing.bagCounts then packing.bagCounts[work.name] = nil end
        if packing.retired then packing.retired[work.name] = nil end
        if packing.heavyBags then packing.heavyBags[work.name] = nil end
        if packing.waterBarrels then packing.waterBarrels[work.name] = nil end
        hunt.packingChanged(packing, work.name)
        if not packing.inventory then packing.scanned = nil end
    elseif work.opened then hunt.oakContainer = { name = work.name } end
    if work.opened and work.rogueLoot and work.rogueLoot.dagger then
        hunt.rogueStow = { name = work.name, dagger = work.rogueLoot.dagger }
    end
    hunt.containerWork = nil
end

function hunt.recordOakGroundContainer(name, keyword)
    if hunt.refusedPickups[name] == 2 then return end
    hunt.oakGroundCounts[name] = (hunt.oakGroundCounts[name] or 0) + 1
    local count = 0
    for _, drop in ipairs(hunt.orkContainers) do
        if drop.nest and drop.name == name then count = count + 1 end
    end
    if count < hunt.oakGroundCounts[name] then
        hunt.orkContainers[#hunt.orkContainers + 1] = { name = name, keyword = keyword, nest = true }
    end
end

local function sendLootCommand(command, action, keyword)
    hunt.sendingLoot = true
    issue(command, 0, action, keyword)
    hunt.sendingLoot = nil
end

local function sendGroundPickup(selector, keyword, name)
    hunt.pickupRequest = { selector = selector, keyword = keyword, name = name,
        deadline = getEpoch() + settings.lootReplyTimeout }
    sendLootCommand("get " .. selector, "pickup", keyword)
end

local function observeGroundPickup(line, prompt)
    local pending = hunt.pickupRequest
    local work = hunt.containerWork
    if not pending and not (work and work.waiting) then return end
    local lower = line:lower()
    local inventoryFull = lower == "no room in your inventory for that object!"
    -- A failed put describes a container. Only a rejected ground get
    -- warrants a slot check. Never trade down on the refusal alone.
    local pickup = pending or (work and work.stage == "get" and work)
    if inventoryFull and pickup and not pickup.draining and not pickup.interleaved
        and pickup.keyword and pickup.keyword ~= "coin" then
        local key = pickup.name or pickup.keyword
        if hunt.refusedPickups[key] then
            hunt.refusedPickups[key] = 2
            if pending and pending.name then
                hunt.lootMisses[key] = { exhausted = true }
                hunt.pickupTried[pending.keyword] = nil
            end
            message("Pickup refused again. Skipping " .. key .. " in this room.")
        else
            hunt.refusedPickups[key] = 1
            hunt.recountPickup = { keyword = pickup.keyword }
            if hunt.lairLoot then hunt.lairLoot.scanned, hunt.lairLoot.inventory = nil, nil end
            hunt.lootInventoryCount, hunt.gearInventoryFull, hunt.refreshInventory = nil, false, true
            message("Pickup refused for " .. key .. ". Checking inventory.")
        end
    end
    local cleared = lower == "** command queue cleared."
    local overflow = lower:match("^%* type%-ahead queue full%.")
    if overflow then
        hunt.containerWork = nil
        hunt.pickupRequest = { draining = true, deadline = getEpoch() + settings.lootReplyTimeout }
        message("Server queue full. Waiting for the prompt before refreshing loot.")
        return
    end
    if cleared or (pending and pending.draining and prompt) then
        hunt.pickupRequest, hunt.containerWork, hunt.confirmedStripLoot = nil, nil, nil
        hunt.needsLook = true
        hunt.lootReadyAt = getEpoch() + settings.lootQueueDelay
        return
    end
    if not pending or pending.draining then return end

    local picked = lower:match("^you pick up (.+)[.!]$")
    local name = picked and groundLootName(picked)
    local confirmed = name and (name == pending.name or (not pending.name and
        (groundLootKeyword(name) == pending.keyword or (" " .. name .. " "):find(" " .. pending.keyword .. " ", 1, true))))
    local missing = lower:match('^i see no "(.+)" in the room!$')
    local word = pending.selector:gsub("^%d+%s+", "")
    local notFound = missing == pending.selector or missing == word
        or lower == "i don't see what you are referring to."
    local refused = notFound or inventoryFull
        or lower == "hmmmph!  that's too heavy to lift right now!"
        or lower == "hmmm, it appears to be stuck in place!"
        or lower == "you must stand up first!"
    if not confirmed and not refused then return end
    hunt.retrying.pickup = nil
    hunt.pickupRequest, hunt.confirmedStripLoot = nil, nil
    hunt.lootReadyAt = getEpoch() + settings.lootReplyDelay
    if confirmed then
        hunt.refusedPickups[pending.name or pending.keyword] = nil
        hunt.pickupTried[pending.keyword] = nil
        if not pending.interleaved then hunt.packPickup(name,word) end
        local packing = hunt.lairPacking()
        local rogue = hunt.rogueStow
        if packing and not pending.interleaved and pending.keyword ~= "coin" and not isFoodOrDrink(name) and not containerInfo(name)
            and not (rogue and name == rogue.dagger) and #packing.pending < 24 then
            packing.pending[#packing.pending + 1] = { name = name, word = word, picked = true }
            if packing.inventory then
                packing.inventory[#packing.inventory + 1] = { name = name, quantity = 1, carried = true }
            end
        end
        if rogue and name == rogue.dagger and hunt.packEligible(name) then
            if packing then packing.inventory, packing.scanned = nil, nil end
            hunt.rogueStow = nil
            if not pending.interleaved then
                hunt.containerWork = { name = rogue.name, keyword = "sack", nest = true, pickedState = "open",
                    stowDagger = name, stage = "inventory" }
            end
        end
        -- Yard drops were already scanned after stripping. Keep walking the known list.
        if not hunt.inMercenaryYard() or pending.keyword == "coin" or not pending.name or pending.interleaved then
            hunt.checkLoot = hunt.lootEnabled
        end
        if pending.name then
            hunt.lootMisses[pending.name] = nil
            if not pending.interleaved and #pending.name <= 120 and word:match("^[a-z][a-z0-9'-]+$")
                and not excludedLootWords[word] and learnedLootKeywords[pending.name] ~= word then
                if sharedLootWords then sharedLootWords.remember("pickup", pending.name, word)
                else learnedLootKeywords[pending.name] = word end
            end
        end
    elseif pending.name and refused and not inventoryFull and not notFound then
        hunt.lootMisses[pending.name] = { exhausted = true }
        if lower == "hmmm, it appears to be stuck in place!" then hunt.rememberFixedGroundLoot(pending.name) end
    elseif notFound and pending.contested then
        -- The object was taken while our get was queued. Don't teach the
        -- shared selector catalog that a valid word failed.
        hunt.pickupTried[pending.keyword], hunt.needsLook = nil, true
    elseif notFound and pending.name then
        if not pending.interleaved and sharedLootWords and sharedLootWords.reject then
            sharedLootWords.reject("pickup", pending.name, word)
        end
        local misses = hunt.lootMisses[pending.name] or {}
        misses[word] = true
        hunt.lootMisses[pending.name] = misses
        if chooseLootWord(pending.name, pending.keyword) then
            queuePickup(pending.keyword, true, pending.name)
        else
            misses.exhausted = true
            -- A different object may still be eligible under the same selector.
            for _, item in ipairs(hunt.groundGear) do
                local tried = hunt.lootMisses[item]
                if item ~= pending.name and not (tried and tried.exhausted)
                    and lootKeyword(item, hunt.collectDrops or hunt.strippedItems[item]) == pending.keyword then
                    queuePickup(pending.keyword, true, item)
                    break
                end
            end
        end
    end
end

local function valueForLoot(name)
    return lootValues[name] or lootValues[name:gsub("^light ", "")] or lootValues[name:gsub("^heavy ", "")]
end

local function protectedDrop(name, row)
    if not row or row.kind == 2 or row.kind == 3 or row.kind == 13 or row.kind == 15
        or row.kind == 16 or row.kind == 19 or row.kind == 30 or row.kind == 39 or row.kind == 40
        or isFoodOrDrink(name) then return true end
    if containerInfo(name) or hunt.portableMusicBox(name) or name:match("%f[%a]backpacks?%f[%A]")
        or name:match("%f[%a]packs?%f[%A]$") or name:match("%f[%a]quivers?%f[%A]")
        or name:match("%f[%a]runes?%f[%A]") then return true end
    if hunt.inMercenaryYard() and (name:match("%f[%a]rapier$") or name:match("%f[%a]sword$")) then return true end
    return name == hunt.gear.lastArmor or name == hunt.gear.lastShield
        or name:match("%f[%a]mace%f[%A]") or name:match("%f[%a]spear%f[%A]")
end

function hunt.checkLootCapacity(now)
    if not hunt.itemLootActive() or hunt.lootInventoryCount ~= nil then return false end
    hunt.lootSwap = { stage = "scan", countOnly = true, items = {},
        deadline = now + settings.lootReplyTimeout }
    sendLootCommand("inventory", "loot inventory")
    return true
end

function hunt.packedLoot(line)
    local work = hunt.containerWork
    if not work or not work.waiting then return end
    local stored, outer = line:lower():match("^you place (.+) within (.+)%.$")
    if not stored then return end
    if work.stage ~= "stow dagger" and work.stage ~= "pack item" then return end
    local item = work.stowDagger or work.packItem and work.packItem.name
    local actual = groundLootName(stored)
    if actual == item and containerInfo(outer) == work.name then
        return item
    end
end

function hunt.countLairBagItem(work, lowered)
    if work.daggerInterleaved then return end
    if lowered == "there is nothing inside that." then
        return hunt.recordLairBagCount(work.name, 0)
    end
    local bag, items = lowered:match("^inside (.+) you see (.+)$")
    if bag then
        if containerInfo(bag) ~= work.name then
            return hunt.recordLairBagCount(work.name, false)
        end
        work.contents = items
    elseif work.contents and lowered:match("^[%a%d]") and not lowered:match("^you ") then
        work.contents = work.contents .. " " .. lowered
    end
    if not work.contents then return end
    if #work.contents > 4096 then
        return hunt.recordLairBagCount(work.name, false)
    end
    if work.contents:sub(-1) ~= "." then return end
    if work.contents:find("%f[%a]barrels?%s+of%s+water%f[%A]") then
        local p = hunt.lairLoot
        p.waterBarrels = p.waterBarrels or {}
        p.waterBarrels[work.name] = true
    end
    local text = work.contents:gsub(",?%s+and%s+(an?%s+)", ", %1")
        :gsub(",?%s+and%s+(some%s+)", ", %1"):gsub(",?%s+and%s+(%d+%s+)", ", %1")
    local count = 0
    for item in text:gmatch("[^,]+") do
        count = count + (tonumber(item:match("^%s*(%d+)%s+")) or 1)
    end
    return hunt.recordLairBagCount(work.name, count)
end

function hunt.recordLairBagCount(name, count)
    local packing = hunt.lairLoot
    packing.bagCounts = packing.bagCounts or {}
    packing.bagCounts[name] = count
    if name == packing.active then
        packing.itemCount = count
        -- Item count ranks nesting candidates. Only the server knows
        -- whether a given item fits the remaining slots, size and weight.
    end
    return true
end

function hunt.observeLootCapacity(line)
    local count = hunt.lootInventoryCount
    if not count then return end
    local lower = line:lower()
    local gained = lower:match("^you pick up (.+)[.!]$") or lower:match("^you remove (.+) from your open .+%.$")
        or lower:match("^you remove the (.+) from your .-backpack%.$")
    local dropped = lower:match("^you drop (.+)%.$")
    if dropped and hunt.lairLoot and dropped ~= "your bandages and have to start again" then
        hunt.lairLoot.scanned, hunt.lairLoot.inventory = nil, nil
    end
    local lost = (dropped ~= "your bandages and have to start again" and dropped)
        or lower:match("^you place (.+) within your .+%.$")
        or lower:match("^you throw (.-) which ")
        or hunt.packedLoot(line)
    local work = hunt.containerWork
    if work and work.nest and work.stage == "nest" and work.waiting and work.previous then
        local stored, outer = lower:match("^you place (.+) within (.+)%.$")
        if stored and containerInfo(stored) == work.previous.name and containerInfo(outer) == work.name then
            lost = stored
        end
    end
    if gained and groundLootKeyword(groundLootName(gained)) ~= "coin" then
        count = count + 1
    elseif lost and groundLootKeyword(groundLootName(lost)) ~= "coin" then
        count = math.max(0, count - 1)
    else
        return
    end
    hunt.setLootCount(count, true)
end

-- Share the slot parser with inventory reports requested by the player
-- or HUD. Only a scan requested for a trade-up may supply drop candidates.
function hunt.readSlotReport(swap, lower)
    local section = lower:match("^items (equipped):$") or lower:match("^items (carried):$")
    if section then
        if swap.section and (swap.section == "carried" or section == "equipped") then swap.invalidReport = true end
        swap.section = section
        if section == "equipped" then swap.sawEquipped = true end
        return
    end
    if swap.section == "equipped" then hunt.observeEquippedReport(swap, lower) end
    if lower:match("^your inventory totals ") then
        return hunt.validLootReport(swap, lower, swap.section == "carried") == true
    end
    local item, slot = gearReplacement.inventoryItem(lower)
    if item then
        if not swap.section then swap.invalidReport = true; return end
        if swap.section == "carried" then
            local weight = tonumber(lower:match("%[([%d.]+)%s+lbs?%]"))
            if not weight then swap.invalidReport = true; return end
            swap.carriedWeight = (swap.carriedWeight or 0) + weight
        end
        local quantity = tonumber(item:match("^(%d+)%s+")) or 1
        swap.count = (swap.count or 0) + quantity
        if not swap.items then return end
        swap.items[#swap.items + 1] = { name = groundLootName(item), carried = swap.section == "carried" and quantity == 1 }
        if hunt.inMercenaryYard() or hunt.weaponRotationEnabled then
            swap.yardInventory = swap.yardInventory or { carried = {} }
            hunt.recordYardInventoryItem(swap.yardInventory, swap.section, item, slot)
        end
    end
end

function hunt.observeSlotReport(line, now)
    local work = hunt.containerWork
    if (hunt.lootSwap and hunt.lootSwap.deadline) or (work and work.stage == "inventory" and work.waiting)
        or (hunt.packSession and hunt.packSession.phase ~= "ready")
        or not hunt.itemLootActive() then
        hunt.passiveSlots = nil
        return
    end
    local lower = line:lower()
    local scan = hunt.passiveSlots
    if scan and (now >= scan.deadline or lower:match("^>") or lower:match("^%[%d+%].+ ftg >$")
        or lower:match("^you pick up ") or lower:match("^you place ") or lower:match("^you remove ")
        or lower:match("^you drop ") or lower == "** command queue cleared.") then
        hunt.passiveSlots, scan = nil, nil
    end
    if not scan then
        if lower ~= "items equipped:" and lower ~= "items carried:" then return end
        scan = { deadline = now + settings.lootReplyTimeout }
        hunt.passiveSlots = scan
    end
    local complete = hunt.readSlotReport(scan, lower)
    if complete == nil then return end
    hunt.passiveSlots = nil
    if complete then
        local count = scan.count or 0
        if hunt.lootInventoryCount ~= count and hunt.lairLoot then
            hunt.lairLoot.scanned, hunt.lairLoot.inventory = nil, nil
        end
        hunt.setLootCount(count)
    end
end

local function observeLootSwap(line, now)
    local swap = hunt.lootSwap
    if not swap or not swap.deadline then return end
    local lower = line:lower()
    if lower == "** command queue cleared." or lower:match("^%* type%-ahead queue full%.") then
        hunt.lootSwap, hunt.swapTarget = nil, nil
        hunt.pickupRequest = { draining = lower ~= "** command queue cleared.",
            deadline = now + settings.lootReplyTimeout }
        if not hunt.pickupRequest.draining then
            hunt.pickupRequest = nil
            hunt.needsLook = true
            hunt.lootReadyAt = now + settings.lootQueueDelay
        end
        return
    end
    if swap.stage == "scan" then
        local complete = hunt.readSlotReport(swap, lower)
        if complete == nil then return end
        if not complete then return hunt.incompleteLootReport(now) end
        hunt.retrying.inventory, hunt.inventoryRetry = nil, nil
        local count = swap.count or 0
        hunt.setLootCount(count)
        if swap.yardInventory then
            hunt.weaponPractice = hunt.weaponPractice or { skills = {} }
            hunt.weaponPractice.inventory = swap.yardInventory
            hunt.weaponPractice.removedHeld = nil
        end
        if hunt.gearInventoryFull and hunt.containerWork and hunt.containerWork.stage == "get" then
            table.insert(hunt.orkContainers, 1, hunt.containerWork)
            hunt.containerWork = nil
        end
        if swap.countOnly or not hunt.gearInventoryFull then hunt.lootSwap = nil
        else swap.stage, swap.deadline = "choose", nil end
        hunt.lootReadyAt = now + settings.lootReplyDelay
    elseif swap.stage == "drop" then
        local dropped = lower:match("^you drop (.+)%.$")
        if dropped == "your bandages and have to start again" then return end
        if dropped then
            local name = groundLootName(dropped:gsub("^your%s+", ""))
            hunt.autoDroppedLoot[name] = true
            hunt.lootSwap, hunt.swapTarget, hunt.swapTried = nil, nil, nil
            if name ~= swap.selected.name then
                hunt.stop("Drop reply differed from the inventory report. Check your inventory before restarting.")
                return
            end
            hunt.pickupTried = {}
            hunt.collectDrops, hunt.needsLook = true, true
            hunt.lootReadyAt = now + settings.lootReplyDelay
        elseif lower == "i don't see what you are referring to." or lower:match("^i see no ")
            or lower:match("^you cannot drop") or lower:match("^you can't drop") then
            hunt.lootSwap, hunt.swapTarget = nil, nil
            hunt.lootReadyAt = now + settings.lootReplyDelay
        end
    end
end

local function removeGroundItem(description)
    local name = groundLootName(description)
    for index, item in ipairs(hunt.groundGear) do
        if item == name then table.remove(hunt.groundGear, index); return end
    end
end

function hunt.removeGroundContainer(description)
    local name, keyword, state = containerInfo(description)
    if not name then return end
    for index, item in ipairs(hunt.groundContainers) do
        if item.name == name and item.keyword == keyword and item.state == state then
            table.remove(hunt.groundContainers, index)
            break
        end
    end
end

local function observeContainerWork(line, prompt)
    local work = hunt.containerWork
    if not work or not work.waiting then return end
    local stage = work.stage
    local expected = work.name
    local lowered = line:lower()
    local nextStage
    if stage == "get" then
        local item = lowered:match("^you pick up (.+)%.$")
        if item then
            local name, _, state = containerInfo(item)
            if name == expected and state ~= "broken" then
                hunt.refusedPickups[name] = nil
                if not work.daggerInterleaved then hunt.packPickup(name,work.keyword) end
                hunt.removeGroundContainer(item)
                work.pickedState = state
                if work.lair then hunt.lairLoot.inventory, hunt.lairLoot.scanned = nil, nil end
                nextStage = state == "locked" and "done" or "inventory"
            else
                -- Another pickup may have changed which object this selector selects.
                hunt.needsLook = true
                nextStage = "done"
            end
        end
    elseif stage == "inventory" then
        if lowered == "items equipped:" or lowered == "items carried:" then
            if work.reading and (work.readingCarried or lowered == "items equipped:") then work.invalidReport = true end
            work.reading = true
            work.readingCarried = lowered == "items carried:"
            if not work.readingCarried then work.sawEquipped = true end
        elseif not work.reading and work.packInventory and lowered:match("^your inventory totals ") then
            return hunt.incompleteLootReport(getEpoch())
        elseif not work.reading and lowered:match("%[[%d.]+%s+lbs?%]") then
            work.invalidReport = true
        elseif work.reading then
            if not work.readingCarried then hunt.observeEquippedReport(work, lowered) end
            local item, weight = lowered:match("^(.-)%s+%[([%d%.]+)%s+lbs?%]")
            if item then
                local itemName = groundLootName(item)
                local name, keyword, state, backpack = containerInfo(item)
                local quantity = tonumber(item:match("^(%d+)%s+")) or 1
                if not tonumber(weight) then work.invalidReport = true; return end
                if work.readingCarried then work.carriedWeight = (work.carriedWeight or 0) + tonumber(weight) end
                if work.packInventory then
                    work.packInventory[#work.packInventory + 1] = { name = itemName, bag = name,
                        keyword = keyword, state = state, backpack = backpack, quantity = quantity,
                        carried = work.readingCarried, weight = tonumber(weight) }
                end
                if work.slots ~= nil then work.slots = work.slots + quantity end
                if (work.lairProbe or work.combinedProbe) and work.readingCarried then
                    if not keyword and not itemName:match("%f[%a]coins?$") then
                        local word = itemName:match("([a-z][a-z0-9'-]*)$")
                        if word and not excludedLootWords[word] then
                            for _ = 1, math.min(24, quantity) do
                                work.looseItems[#work.looseItems + 1] = { name = itemName, word = word }
                            end
                        end
                    end
                end
                local stowing = work.stowDagger
                local stowWord = stowing and "dagger"
                if stowWord and maySelectLoot(itemName, stowWord) then
                    work.daggers = work.daggers + 1
                    if work.readingCarried and itemName == stowing then
                        work.daggerMatches = work.daggerMatches + 1
                        if not work.daggerSelector then
                            work.daggerSelector = work.daggers == 1 and stowWord or work.daggers .. " " .. stowWord
                        end
                    end
                    work.daggers = work.daggers + quantity - 1
                end
                if work.nest and keyword then
                    local position = (work.ordinals[keyword] or 0) + 1
                    work.ordinals[keyword] = position + quantity - 1
                    local selector = position == 1 and keyword or position .. " " .. keyword
                    if not backpack and name == expected and state == work.pickedState and work.readingCarried then
                        work.matches, work.selector, work.open = work.matches + quantity, selector, state == "open"
                    end
                    local previous = work.previous
                    if not backpack and previous and name == previous.name and state == "open"
                        and work.readingCarried then
                        work.previousMatches = work.previousMatches + quantity
                        work.previousSelector = selector
                    end
                elseif not work.nest and keyword == work.keyword then
                    work.count = work.count + 1
                    if not backpack and name == expected and (state ~= "broken" or work.recheck) then
                        work.matches = work.matches + 1
                        work.position, work.open, work.broken = work.count, state == "open", state == "broken"
                    end
                end
            elseif lowered:match("^your inventory totals ") or (prompt and not work.packInventory) then
                work.inventoryComplete = hunt.validLootReport(work, lowered, work.readingCarried)
                if work.inventoryComplete and work.slots and lowered:match("^your inventory totals ") then
                    hunt.setLootCount(work.slots)
                end
                if work.packInventory then
                    if not work.inventoryComplete then return hunt.incompleteLootReport(getEpoch()) end
                    hunt.inventoryRetry = nil
                end
                if work.combinedProbe and work.inventoryComplete then
                    hunt.reconcileLairInventory(work)
                    hunt.lairLoot.scanned = true
                    work.combinedProbe = nil
                end
                if work.lairProbe then
                    hunt.reconcileLairInventory(work)
                    nextStage = "done"
                elseif work.stowDagger then
                    if work.matches == 1 and work.daggerMatches == 1 and not work.daggerInterleaved then
                        nextStage = "stow dagger"
                    else
                        message("Could not uniquely identify the carried rogue dagger and sack. Leaving them in inventory.")
                        nextStage = "done"
                    end
                elseif work.matches == 1 and not work.daggerInterleaved then
                    if work.nest then
                        if work.previousMatches ~= 1 or work.previousSelector == work.selector then
                            work.previousSelector = nil
                        end
                        work.opened = work.open
                        nextStage = work.open and (hunt.coinsEnabled and "coins" or (work.lair and "done" or "nest")) or "open"
                    else
                        work.selector = work.position == 1 and work.keyword or work.position .. " " .. work.keyword
                        if work.recheck then nextStage = work.broken and "discard" or "done"
                        else nextStage = work.open and "coins" or "open" end
                    end
                else
                    message("Could not uniquely identify the looted " .. work.keyword .. " in inventory. Leaving it intact.")
                    nextStage = "done"
                end
            end
        end
    elseif stage == "open" then
        local item = lowered:match("^you open (.+)%.$")
        if lowered:match("^it's locked[.!]$") or lowered:match("^it is locked[.!]$") then
            if hunt.lairLoot then
                local p = hunt.lairLoot
                p.rejectedClosed = p.rejectedClosed or {}
                p.rejectedClosed[work.name] = true
            end
            nextStage = "done"
        elseif (item and containerInfo(item) == expected) or lowered == "but it's already opened!" then
            work.opened = true
            nextStage = work.nest and not hunt.coinsEnabled and (work.lair and "done" or "nest") or "coins"
        end
    elseif stage == "coins" then
        local metal, item = lowered:match("^you remove %d+ (%a+) coins? from (.+)%.$")
        if item and containerInfo(item) == expected then
            work.coinTakes = work.coinTakes + 1
            nextStage = metal == "gold" and work.coinTakes == 1 and "coins"
                or (work.lair and "done" or (work.nest and "nest" or "break"))
        elseif lowered:match('^i don\'t see any "coins?" in there!$') then
            nextStage = work.lair and "done" or (work.nest and "nest" or "break")
        end
    elseif stage == "inspect bag" then
        if (work.daggerInterleaved and prompt) or hunt.countLairBagItem(work, lowered) then nextStage = "done" end
    elseif stage == "nest" or stage == "stow dagger" or stage == "pack item" then
        local stored, outer = lowered:match("^you place (.+) within (.+)%.$")
        local heavy = lowered:find("too heavy to put in", 1, true)
            or lowered:find("too heavy to fit", 1, true) or lowered:find("too much weight", 1, true)
            or lowered:find("too heavy for", 1, true) or lowered:find("too heavy.", 1, true)
        local full = heavy
            or lowered:find("would exceed", 1, true) and (lowered:find("weight", 1, true) or lowered:find("capacity", 1, true))
            or lowered:find("can't hold", 1, true) or lowered:find("cannot hold", 1, true)
            or lowered:find("too much to put", 1, true) or lowered:find("too much for", 1, true)
            or lowered:find("no more room", 1, true)
            or lowered:find("is full", 1, true)
            or lowered:find("not enough room", 1, true) or lowered:find("maximum capacity", 1, true)
        local tooSmall = lowered:find("too small to hold", 1, true) or lowered:find("too small to fit", 1, true)
            or lowered:find("too small for", 1, true) or lowered:find("too large", 1, true)
            or lowered:find("too big", 1, true) or lowered:find("won't fit", 1, true)
            or lowered:find("cannot fit", 1, true)
        local storageClosed = lowered:match("^it's closed[.!]$")
        local missing = lowered:match('^you have no "([^"]+)" in your inventory!$')
        if hunt.packedLoot(line) then
            if work.packItem and not work.daggerInterleaved then
                local packing = hunt.lairLoot
                packing.words = packing.words or {}
                packing.words[work.packItem.name] = work.packWord
                hunt.packingChanged(packing, work.name, work.packRow and work.packRow.weight)
                if type(packing.itemCount) == "number" then
                    hunt.recordLairBagCount(work.name, packing.itemCount + 1)
                end
                for index, row in ipairs(packing.inventory or {}) do
                    if row == work.packRow then
                        if row.quantity > 1 then row.quantity = row.quantity - 1
                        else table.remove(packing.inventory, index) end
                        break
                    end
                end
            end
            nextStage = "done"
        elseif stage == "nest" and stored and work.previous and containerInfo(stored) == work.previous.name
            and containerInfo(outer) == expected then
            work.nested = true
            nextStage = "done"
        elseif stage == "nest" and work.lairRotate and stored then
            hunt.lairLoot.scanned, hunt.lairLoot.inventory, hunt.lairLoot.bagCounts = nil, nil, nil
            hunt.lairLoot.itemCount, hunt.lairLoot.active = nil, nil
            work.daggerInterleaved = true
            nextStage = "done"
        elseif stage == "pack item" and not work.daggerInterleaved and (missing == work.daggerSelector or missing == work.packWord) then
            local packing, name = hunt.lairLoot, work.packItem.name
            packing.misses = packing.misses or {}
            packing.misses[name] = packing.misses[name] or {}
            packing.misses[name][work.packWord] = true
            work.keepPackItem = true
            nextStage = "done"
        elseif (stage ~= "nest" and (stored or lowered:match("^you must .- first[!.]$")
            or lowered:find("you are wearing", 1, true) or lowered:find("you are holding", 1, true)
            or lowered == "you need to unready that before putting it away."
            or lowered:find("in your inventory", 1, true)))
            or lowered:match("^you cannot put") or lowered:match("^you can't put")
            or full or tooSmall or storageClosed or lowered:find("into itself", 1, true)
            or lowered:find("within itself", 1, true) then
            if stage == "pack item" then
                if (full or tooSmall or storageClosed) and not stored and not work.daggerInterleaved then
                    local p = hunt.lairLoot
                    if storageClosed then
                        hunt.rejectPair(p, work.packItem.name, work.name)
                        p.inventory, p.scanned = nil, nil
                    else hunt.checkFailedFit(p, work, work.packItem.name, full, heavy, tooSmall) end
                    work.keepPackItem = true
                elseif stored then
                    -- Reconcile an unexpected result before selecting any other item.
                    hunt.lairLoot.scanned, hunt.lairLoot.inventory = nil, nil
                end
            elseif stage == "nest" and work.lairRotate and not work.daggerInterleaved and (full or tooSmall) then
                hunt.checkFailedFit(hunt.lairLoot, work, work.previous.name, full, heavy, tooSmall)
            else
                message(stage == "stow dagger" and "Could not pack the rogue dagger. Check your inventory."
                    or "The new container could not hold the previous one. Keeping both.")
            end
            nextStage = nextStage or "done"
        end
    elseif stage == "break" then
        local item = lowered:match("^your (.+) just broke!$")
        if (item and containerInfo(item) == expected) or lowered == "nothing left to break!" then
            work.count, work.matches, work.reading, work.recheck = 0, 0, nil, true
            nextStage = "inventory"
        end
    elseif stage == "discard" then
        local item = lowered:match("^you drop (.+)%.$") or lowered:match("^you throw (.-) which ")
        if item and containerInfo(item) == expected then
            nextStage = "done"
        elseif not work.drop and lowered == "you cannot do that when you're holding something else." then
            work.drop, nextStage = true, "discard"
        end
    end

    if not nextStage and stage == "get" and lowered == "hmmm, it appears to be stuck in place!" then
        hunt.rememberFixedGroundLoot(expected)
        nextStage = "done"
    end
    if not nextStage and (lowered == "** command queue cleared."
        or lowered == "* type-ahead queue full.  command not processed."
        or lowered == "i don't see what you are referring to."
        or lowered:match('^i see no ".+" in the room!$')
        or lowered:match('^i don\'t see any ".+" to get that from!$')
        or lowered == "no room in your inventory for that object!"
        or lowered == "hmmmph!  that's too heavy to lift right now!"
        or lowered:match("^it's locked[.!]$") or lowered:match("^it is locked[.!]$")) then
        if stage == "get" and #hunt.orkContainers > 0 and not hunt.recountPickup then hunt.needsLook = true end
        nextStage = "done"
    end
    if not nextStage then return end
    if hunt.retrying.container == stage then hunt.retrying.container = nil end
    if stage == "inspect bag" and not work.daggerInterleaved then
        local p = hunt.lairLoot
        if not (p.bagCounts and p.bagCounts[work.name] ~= nil) then hunt.recordLairBagCount(work.name, false) end
        p.inspected = p.inspected or {}
        p.inspected[work.name] = true
        if p.recheck then p.recheck[work.name] = nil end
    end
    work.waiting = nil
    if nextStage == "done" then
        if work.lairRotate and stage == "nest" and not work.daggerInterleaved then
            local p, source = hunt.lairLoot, work.previous.name
            if not work.nested then
                hunt.rejectPair(p, source, work.name)
            else
                -- Confirmed move. Removing the source shifts matching ordinals.
                local inventory = p.inventory
                p.inventory = nil
                if inventory and hunt.lairBagSelector(inventory, source) == work.previousSelector
                    and hunt.lairBagSelector(inventory, work.name) == work.selector then
                    for i, row in ipairs(inventory) do
                        if row.carried and row.bag == source and row.state == "open" then
                            table.remove(inventory, i)
                            p.inventory = inventory
                            hunt.packingChanged(p, work.name, row.weight)
                            break
                        end
                    end
                end
                if not p.inventory then p.scanned = nil end
                p.retired[source], p.rejectedNests[source] = nil, nil
                if p.heavyBags then p.heavyBags[source] = nil end
                if p.bulky then p.bulky[source] = nil end
                hunt.packingChanged(p, source)
                p.active, p.itemCount = work.name, nil
                p.bagCounts = p.bagCounts or {}
                local count = p.bagCounts[work.name]
                p.bagCounts[source], p.bagCounts[work.name] = nil, nil
                if p.inventory and type(count) == "number" then hunt.recordLairBagCount(work.name, count + 1) end
            end
        end
        if work.lairAdopt and not work.opened and hunt.lairLoot.rejectedClosed then
            hunt.lairLoot.rejectedClosed[work.name] = true
        end
        if work.packItem and not work.keepPackItem then
            for i, item in ipairs(hunt.lairLoot.pending) do
                if item == work.packItem then table.remove(hunt.lairLoot.pending,i);break end
            end
        end
        if work.nest then hunt.finishOakContainer(work) else hunt.containerWork = nil end
        if not work.nest and (#hunt.orkContainers > 0
            or (stage == "discard" and not lowered:match("shatters? on impact!$"))) then
            hunt.needsLook = true
        end
    else
        work.stage = nextStage
    end
    hunt.lootReadyAt = getEpoch() + settings.lootReplyDelay
end

function hunt.observeOtherPickup(description)
    local label = groundLootName(description)
    local word = groundLootKeyword(label)
    if word == "coin" then
        -- A selector cannot distinguish denominations or multiple piles.
        hunt.confirmedStripLoot = nil
        if hunt.loot.coin then hunt.checkLoot = true end
        removeQueuedPickup("coin")
    elseif hunt.loot[word] == label then
        removeQueuedPickup(word)
    end
    local pending = hunt.pickupRequest
    if pending and (pending.name == label or pending.keyword == word) then pending.contested = true end
    removeGroundItem(description)
    hunt.removeGroundContainer(description)
    local name = containerInfo(description)
    for index, drop in ipairs(hunt.orkContainers) do
        if drop.name == name then table.remove(hunt.orkContainers, index); break end
    end
    local work = hunt.containerWork
    if work and work.stage == "get" and not work.waiting and work.name == name then
        hunt.containerWork, hunt.needsLook = nil, true
    end
    hunt.stripWindow = nil
    if hunt.stripReply then hunt.stripReply.contested = true end
end

local function scanLoot(line)
    if hunt.grindTurning then
        if not hunt.readingRoom or not (hunt.grindCoinsEnabled or hunt.grindItemsEnabled) then return end
    elseif not hunt.lootEnabled then
        return
    end
    line = line:lower()
    local fresh = hunt.freshOrkDrops
    if fresh and hunt.lastAction == "strip" and (hunt.nestsLootContainers()
        and line:match("^you strip the .+'s body%.$") or line:match("^you strip the .-ork's body%.$")) then
        fresh.confirmed = true
    end
    local drop = not hunt.grindTurning and hunt.lastAction == "strip" and line:match("^you find its (.-)[.!]$")
    if drop then
        local label = groundLootName(drop)
        local strip = hunt.stripReply
        if strip and strip.drops then strip.drops[#strip.drops + 1] = label end
        if isFoodOrDrink(label) then return end
        local name, keyword, state, backpack = containerInfo(drop)
        if backpack then return end
        if name and hunt.refusedPickups[name] == 2 then return end
        local nest = hunt.nestsLootContainers()
        local rogueLoot = fresh and fresh.rogueLoot
        if rogueLoot and label:match("%f[%a]dagger$") then rogueLoot.dagger = label end
        if name and hunt.crystalCavern(hunt.roomTitle, hunt.room) and
            (hunt.isFixedGroundLoot(name) or hunt.discardedContainers[name] or hunt.autoDroppedLoot[name]) then return end
        if hunt.itemLootActive() and name and state ~= "broken"
            and (nest or hunt.inOrkLair(hunt.room) or hunt.lastKey == "ork" or hunt.lastKey and hunt.lastKey:match(" ork$")) then
            removeQueuedPickup(keyword)
            local index = 1
            while hunt.orkContainers[index] and hunt.orkContainers[index].fromStrip do index = index + 1 end
            table.insert(hunt.orkContainers, index, { name = name, keyword = keyword, nest = nest,
                fromStrip = true, rogueLoot = keyword == "sack" and rogueLoot or nil })
            return
        end
        local selector = keyword or lootKeyword(label, true)
        if selector and state ~= "broken" then
            local item = selector ~= "coin" and label or nil
            if hunt.itemLootActive() and item then hunt.strippedItems[item] = true end
            queuePickup(selector, true, item)
            if selector == "coin" and hunt.loot.coin then hunt.confirmedStripLoot = true end
        end
        return
    end

    local text = line
    if hunt.readingRoom then
        text = hunt.groundText and hunt.groundText .. " " .. line or line
        text = text:gsub("^.*[.!?]%s+", "")
        hunt.groundText = #text <= 4096 and not text:match("[.!?]$") and text or nil
    end
    local items = text:match("^(.-)%s+is here[.!]$") or text:match("^(.-)%s+are here[.!]$")
    if not items then return end
    local function separate(separator, article)
        if article == "a" or article == "an" or article == "some" or article:match("^%d+$") then
            return "\n" .. article .. " "
        end
        return separator .. article .. " "
    end
    if hunt.grindTurning then
        items = items:gsub(",?%s+and%s+", "\n"):gsub(",%s+", "\n")
    else
        items = items:gsub("(,?%s+and%s+)(%w+)%s+", separate):gsub("(,%s+)(%w+)%s+", separate)
    end
    for description in items:gmatch("[^\n]+") do
        if hunt.grindTurning then
            local name = groundLootName(description)
            if description:match("%f[%a]coins?%s*$") then
                if hunt.grindCoinsEnabled then hunt.groundCoins[#hunt.groundCoins + 1] = name end
            elseif hunt.grindItemsEnabled and hunt.roomTitle == "Haunted House, Wet Bar" then
                hunt.groundGear[#hunt.groundGear + 1] = name
            end
        else
            local article = description:match("^%s*(%w+)%s+")
            if article == "a" or article == "an" or article == "some" or (article and article:match("^%d+$")) then
                local label = groundLootName(description)
                local name, container, state, backpack = containerInfo(description)
                -- After a reload or another player's strip, only the room description survives.
                local floorLoot = hunt.readingRoom and (hunt.crystalCavern(hunt.roomTitle, hunt.room)
                    or (hunt.inSpiralingTunnel() and hunt.portableMusicBox(label)))
                local keyword = lootKeyword(label, hunt.collectDrops or hunt.strippedItems[label] or floorLoot)
                if hunt.readingRoom or (keyword and not numberedGroundSelector(keyword, label)) then
                    hunt.groundGear[#hunt.groundGear + 1] = label
                end
                local trackedContainer
                if container then
                    for _, drop in ipairs(hunt.orkContainers) do
                        if drop.keyword == container then trackedContainer = true; break end
                    end
                    if hunt.nestsLootContainers() and not backpack then
                        trackedContainer = true
                        if hunt.itemLootActive() and hunt.readingRoom and state ~= "broken"
                            and not hunt.isFixedGroundLoot(name) and not isFoodOrDrink(label) then
                            hunt.recordOakGroundContainer(name, container)
                        end
                    end
                    if backpack or state == "broken" or hunt.discardedContainers[name] then
                        hunt.ignoredContainerKeywords[container] = true
                        removeQueuedPickup(container)
                    end
                end
                if hunt.readingRoom and container then
                    hunt.groundContainers[#hunt.groundContainers + 1] = {
                        name = name, keyword = container, state = state,
                        ignored = backpack or state == "broken"
                            or hunt.isFixedGroundLoot(name) or isFoodOrDrink(label),
                    }
                end
                if keyword and not backpack and not trackedContainer and not hunt.ignoredContainerKeywords[keyword] then
                    queuePickup(keyword, false, keyword ~= "coin" and label or nil)
                end
            end
        end
    end
end

local function handleDeath(line)
    local dropped = line == "With a crash, everything it was carrying falls to the ground before you."
    local snarlingDeath = line:match("^The .-wild snarling beast growls softly and collapses with a final whimper, its head lolling%.$")
        or line:match("^The .-wild snarling beast bares its teeth in a contorted snarl before its stubby legs give out with a nasty thud%.$")
    local orkDeath = line:match("^The .-ork scrabbles at the ground and squeals before becoming still%.$")
    local golem = line:lower():match("^the (.-%f[%a]golem) whirs to a stop%.$")
    local rogue = line:lower():match("^the (.-rogue) clutches %a+ chest and mutters a final curse before collapsing%.$")
    local noviceDeath = hunt.inMercenaryYard() and (
        line:match("^The .-novice mercenary staggers backward, .- before collapsing into the bloodstained sand%.$")
        or line:match("^The .-novice mercenary makes one final, desperate attempt .- crumpling to the ground, training brought to a sudden end%.$"))
    if not dropped and not noviceDeath and not snarlingDeath and not orkDeath and not rogue and not golem
        and not (line:match("^The .+ falls apart%.$") or line:match("^But the .+ is dead!$")
        or line:match("^The .+ just died%.$")
        or line:match("^The .+ clatters into a pile of lifeless bones%.$")
        or line:match("^The .+ writhes in great agony and is turned to dust!$")
        or line:match("^The .+ calls out the name of .+ and falls to the ground in a heap%.$")
        or line:match("^The .+ sags forward, its vacant gaze fixed on nothing as its body falls still%.$")
        or line:match("^The .+ staggers and collapses in a heap, its blood staining the ground%.$")
        or line:match("^The .+ lets out a guttural moan and crashes heavily to the ground%.$")
        or line:match("^The .+ collapses to the ground a final time with a massive THUD%.$")) then return false end
    hunt.engagedIdentity, hunt.wanderRank = nil, nil
    if hunt.session and not dropped and not line:match("^But the ") then hunt.session.kills = hunt.session.kills + 1 end
    hunt.rejectedTargets, hunt.pickupTried = {}, {}
    local dead = golem or rogue or line:lower():match("^but the (.+) is dead!$")
        or line:lower():match("^the (.-) scrabbles at the ground and squeals before becoming still%.$")
    local fallen = dead or line:lower():match("^the (.+) just died%.$")
    if fallen then
        hunt.forgetRunIn(fallen)
        local position, species = fallen:match("^(%d+)%a+ (.+)$")
        species = species or fallen
        if not hunt.grindTurning and hunt.stripEnabled and hunt.crystalCavern(hunt.roomTitle, hunt.room)
            and not hunt.skipAreaMob(species, false, true) then
            hunt.freshCavernDeath = { name = species, ordinal = tonumber(position) or 1 }
        end
        if hunt.cavernReturn and species == hunt.cavernReturn.name then hunt.cavernReturn.finished = true end
    end
    if fallen and hunt.attackReply and combatantIdentity(fallen) == hunt.attackReply.identity then
        hunt.attackReply, hunt.attackReplyMisses = nil, 0
    end
    if not line:match("^But the .+ is dead!$") and not hunt.verifyBodies() then
        hunt.stripTried = {}
    end
    if noviceDeath or line:match("^But the .-novice mercenary is dead!$") then hunt.yardCombat = nil end
    hunt.collectDrops = hunt.lootEnabled and (hunt.collectDrops or dropped)
    refreshTarget()
    return true
end

local function observeReadiedWeapon(line)
    local name = line:match("^The (.+) is now your ready weapon%.$")
        or line:match("^You swing your (.-) at ")
    if not name and hunt.lastAction == "check weapon" then
        name = line:match("^%a+ (.-)%s+%b[]%s+%(right hand%)$")
    end
    if name then hunt.weaponKeyword = name:lower():match("%f[%a]([a-z][a-z0-9'-]*)$") end
end

local function diagnosisSeverity(condition, words)
    for _, entry in ipairs(words) do
        if condition:match("%f[%a]" .. entry[1] .. "%f[%A]") then return entry[2] end
    end
end

local healthConditions = {
    { "near death", 4 }, { "death's door", 4 }, { "critical", 4 }, { "dying", 4 },
    { "very pale", 3 }, { "badly wounded", 3 }, { "in terrible shape", 3 }, { "pale", 1 },
}
local fatigueConditions = {
    { "exhausted", 4 }, { "haggard", 4 }, { "drained", 3 }, { "very fatigued", 3 },
    { "very tired", 2 }, { "fatigued", 2 },
}

local defendingVerbs = {
    attacks = true, bites = true, claws = true, grabs = true, hacks = true, kicks = true,
    lunges = true, punches = true, slashes = true, snaps = true, stabs = true, swipes = true, thrusts = true,
}

function hunt.partyMember(party, member)
    return party and member ~= party.character and (party.leader == member or party.followers[member])
end

local function observeDefense(line, now)
    if hunt.grindTurning then return end

    local reply = hunt.defendReply
    if reply then
        local defended = line:match("^You move in front of (" .. characterWord .. ") and accept all .- attackers%.$")
        if normalized(defended) == reply.member or line == "I don't see what you are referring to."
            or line == "You must stand up first!" or line == "** Command Queue Cleared."
            or line == "You trip while attempting to step back!"
            or line:match("^Whoa!%s+You attempt to step back and almost trip!$")
            or line:match("^%* Type%-ahead queue full") then
            hunt.defendReply = nil
            if hunt.lastAction == "defend" then releaseActionDelay() end
        end
    end

    local advancing, name = line:match("^The (.+) advances towards? (" .. characterWord .. ")[.!]$")
    local attack
    local attacker = advancing
    if not advancing then
        attack, name = line:match("^The (.+) at (" .. characterWord .. ")!$")
        if not attack then return end
        attack = attack:lower()
        local verb = attack:match(" (%a+) with .+$") or attack:match(" (swings) .+$") or attack:match(" (%a+)$")
        if verb ~= "swings" and not defendingVerbs[verb] then return end
        attacker = attack:match("^(.-) " .. verb .. "%f[%A]")
    end
    if attacker then
        attacker = attacker:lower():gsub("^%d+%a+ ", "")
        if hunt.skipAreaMob(attacker, hunt.isOakRoom(hunt.roomTitle), hunt.crystalCavern(hunt.roomTitle, hunt.room)) then return end
    end
    local member = normalized(name)
    if not hunt.partyMember(currentParty(), member) or currentClass(hunt.character) ~= "fighter" then return end
    if not (reply and reply.member == member) and now >= (hunt.defendAfter[member] or 0) then
        local request = hunt.defendRequests[member]
            or { name = name, firstSeen = now, readyAt = now + 0.35 }
        request.attacked = request.attacked or not advancing
        request.expires = now + settings.combatReplyTimeout
        hunt.defendRequests[member] = request
    end
    if hunt.roomClear then refreshTarget() end
end

local function stepDefense(now, occupied)
    if hunt.grindTurning or not hunt.inScope or hunt.readingRoom then return false end
    local party = currentParty()
    if not party then return false end
    local roster = gmcp and gmcp.Room and gmcp.Room.Players
    local candidates, known = {}, 0
    for member, request in pairs(hunt.defendRequests) do
        if request.expires <= now or not hunt.partyMember(party, member) then
            hunt.defendRequests[member] = nil
        else
            if now < request.readyAt then return true end
            local latest = hunt.groupHealth[member]
            local wound = latest and latest.untilAt > now and latest.wound or nil
            local ratio
            for _, player in pairs(type(roster) == "table" and roster or {}) do
                if type(player) == "table" and normalized(player.name) == member then
                    local hp, maximum = tonumber(player.hp), tonumber(player.hp_max)
                    if hp and maximum and maximum > 0 then ratio = hp / maximum end
                end
            end
            if ratio ~= nil or wound ~= nil then known = known + 1 end
            local priority = wound
            if ratio then
                priority = ratio < 0.35 and 4 or ratio < 0.50 and 3 or ratio < 0.70 and 2 or ratio < 0.90 and 1 or 0
            end
            candidates[#candidates + 1] = { member = member, request = request, ratio = ratio or 1,
                priority = priority or -1 }
        end
    end
    if #candidates == 0 then return false end
    if hunt.defendAssessment and now < hunt.defendAssessment.deadline then return true end
    hunt.defendAssessment = nil
    if #candidates > 1 and known < #candidates and not occupied and now >= hunt.nextDefendAssessment then
        hunt.defendAssessment = { deadline = now + settings.diagnosisReplyTimeout }
        hunt.nextDefendAssessment = now + 8
        issue("diag all", settings.actionReplyDelay, "defend diagnosis")
        return true
    end
    table.sort(candidates, function(a, b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        if a.ratio ~= b.ratio then return a.ratio < b.ratio end
        if a.request.attacked ~= b.request.attacked then return a.request.attacked == true end
        if a.request.firstSeen ~= b.request.firstSeen then return a.request.firstSeen < b.request.firstSeen end
        return a.member < b.member
    end)
    local chosen = candidates[1]
    if sitting == true or hunt.lyingDown then
        issue("stand", 2, "stand")
        return true
    end
    hunt.defendRequests[chosen.member] = nil
    hunt.defendAfter[chosen.member] = now + settings.defendRetryDelay
    hunt.defendReply = { member = chosen.member, deadline = now + settings.defendRetryDelay }
    issue("defend " .. chosen.request.name, 2, "defend")
    return true
end

function hunt.observeDefendHealth(line, now, prompt)
    local assessment = hunt.defendAssessment
    if not assessment then return end
    if now >= assessment.deadline or prompt then
        hunt.defendAssessment = nil
        if hunt.lastAction == "defend diagnosis" then releaseActionDelay() end
        return
    end
    local name = line:match("^You examine (" .. characterWord .. ") the .+%.%.%.$")
    if name then
        local member = normalized(name)
        assessment.member = hunt.partyMember(currentParty(), member) and member or nil
        assessment.fragment = nil
        return
    end
    local member = assessment.member
    if not member then return end
    local text = line:lower()
    if assessment.fragment then
        text = assessment.fragment .. " " .. text
    elseif not text:match("^she ") and not text:match("^he ") and not text:match("^they ") and not text:match("^it ") then
        return
    end
    if not text:match("%.$") then
        if #text <= 1024 then assessment.fragment = text else assessment.member = nil end
        return
    end
    local condition = text:match("%f[%a]looks? (.+)") or text:match("%f[%a]appears? to be (.+)") or text
    local wound = diagnosisSeverity(condition, healthConditions)
        or (condition:find("weakened", 1, true) and 0.5) or 0
    -- Reuse the same health ordering as the Heart Cleric diagnostics.
    hunt.groupHealth[member] = { wound = wound, untilAt = now + 8 }
    assessment.member, assessment.fragment = nil, nil
end

local function observeGroupDamage(line)
    if hunt.grindTurning or not hunt.groupEnabled or not hunt.canTurn then return end
    local now = getEpoch()
    local target = line:match("^The .- at (" .. characterWord .. ")!$")
    if target then
        local party, member = currentParty(), normalized(target)
        hunt.groupHit = party and (party.leader == member or party.followers[member])
            and { name = member, expires = now + 1.5 } or nil
        return
    end
    local name, points = line:match("^(" .. characterWord .. ") takes (%d+) points? of .- damage[!.]$")
    if not name then
        name, points = line:match("^(" .. characterWord .. ")'s .- takes (%d+) points? of .- damage[!.]$")
    end
    if name then
        local party, member = currentParty(), normalized(name)
        if party and (party.leader == member or party.followers[member]) and tonumber(points) >= settings.heavyGroupDamage then
            hunt.groupDamage[member] = true
        end
        return
    end
    local hit = hunt.groupHit
    local quality = line:match("^The %a+ is an? (.-) blow to ")
    if quality then
        local heavy = quality == "strong" or quality == "exceptional" or quality == "critical"
            or quality == "nearly perfect" or quality == "devastating" or quality == "powerful"
        local blocked = line:find("completely", 1, true) or line:find("totally", 1, true)
        if hit and now <= hit.expires and heavy and not blocked then hunt.groupDamage[hit.name] = true end
        hunt.groupHit = nil
    elseif line:match("^The %a+ misses%.$") or line:match("^The %a+ fumbles!$") then
        hunt.groupHit = nil
    end
end

local function observeDiagnosis(line, prompt)
    local report = hunt.diagnosis
    if not report or getEpoch() > report.deadline then return end
    if prompt then
        hunt.diagnosis = nil
        releaseActionDelay()
        return
    end

    local name = line:match("^You examine (" .. characterWord .. ") the .+%.%.%.$")
    if name then
        local key = normalized(name)
        report.patient = report.groupmates[key] and { name = name, key = key, expires = report.expires } or nil
        return
    end

    local patient = report.patient
    if not patient then return end
    local subject = line:match("^(%a+) ")
    local description = line:lower()
    if patient.woundLine then
        description = patient.woundLine .. " " .. description
    elseif subject ~= "She" and subject ~= "He" and subject ~= "They" and subject ~= "It" then
        return
    end
    if not line:match("%.$") then
        if #description <= 1024 then patient.woundLine = description else report.patient = nil end
        return
    end
    patient.woundLine = nil
    local condition = description:match("%f[%a]looks? (.+)") or description:match("%f[%a]appears? to be (.+)")
    patient.heal = condition and diagnosisSeverity(condition, healthConditions)
    patient.vigor = condition and diagnosisSeverity(condition, fatigueConditions)
    hunt.diagnosedGroup[patient.key] = patient
    if patient.heal or patient.vigor then hunt.groupNeedsFollowUp = true end
    report.patient = nil
end

local function rejectCrowdExit()
    local movement = hunt.pendingDirection
    if not movement or hunt.lastAction ~= "escape" then return false end
    hunt.escapeTried[movement.direction] = true
    hunt.pendingDirection = nil
    hunt.needsLook, hunt.lookAfter = true, 0
    releaseActionDelay()
    return true
end

do
    -- The first exit in each room follows the outer loop. The rest stay within the Yard.
    local yardRoutes = {
        [10820] = { "north", "east" },
        [10811] = { "east", "south" },
        [10812] = { "east", "south", "west" },
        [10813] = { "east", "south", "west" },
        [10814] = { "east", "south", "west" },
        [10815] = { "south", "west" },
        [10816] = { "west", "north" },
        [10817] = { "west", "north", "east" },
        [10818] = { "west", "north", "east" },
        [10819] = { "west", "north", "east" },
    }

    local yardWeapons = {
        { skill = "piercing weapons", word = "rapier", name = "short iron rapier" },
        { skill = "blunt weapons", word = "mace", name = "short iron mace" },
        { skill = "sharp weapons", word = "sword" },
    }
    local naturalPractice = {
        { skill = "biting", style = "bite", label = "Biting" },
        { skill = "clawing", style = "claws", label = "Clawing" },
        { skill = "breath weapon", style = "breathe", label = "Breath Weapon" },
        { skill = "stinging", style = "sting", label = "Stinging" },
    }
    local naturalSkills = { biting = "biting", clawing = "clawing", ["breath weapon"] = "breath weapon",
        ["breath attack"] = "breath weapon", stinging = "stinging" }

    function hunt.inMercenaryYard()
        return hunt.allMobs and not hunt.grindTurning
            and normalized(hunt.roomTitle):gsub("%.$", "") == "mercenary's guild practice yard"
    end

    function hunt.yardWalkDirection(avoid)
        local route = yardRoutes[hunt.room]
        if not route then return end
        local back = opposites[hunt.lastDirection]
        local blocked, visible = hunt.yardBlockedExits or {}, {}
        for _, direction in ipairs(hunt.exits) do visible[direction] = true end
        local fallback
        for _, direction in ipairs(route) do
            if visible[direction] and not blocked[direction] and not (avoid and avoid[direction]) then
                if direction ~= back then return direction end
                fallback = direction
            end
        end
        return fallback
    end

    function hunt.rejectYardWalk(now)
        local movement = hunt.pendingDirection
        if not movement or hunt.lastAction ~= "walk" or not yardRoutes[movement.room]
            or not hunt.inMercenaryYard() then return false end
        hunt.yardBlockedExits = hunt.yardBlockedExits or {}
        hunt.yardBlockedExits[movement.direction] = true
        hunt.pendingDirection = nil
        hunt.needsLook, hunt.lookAfter = true, now
        releaseActionDelay()
        return true
    end

    local function yardWeaponBase(name)
        return (name:gsub("^broken ", ""):gsub("^ruined ", ""):gsub("^damaged ", ""):gsub("^worn ", ""))
    end

    local function yardWeaponFits(item, choice)
        if not item or item:match("^broken ") or item:match("^ruined ") then return false end
        if choice.name then return yardWeaponBase(item) == choice.name end
        return yardWeaponBase(item) == "short iron dagger" or item:match("%f[%a]sword$") ~= nil
    end

    local function yardHasWord(name, word)
        return name:find("%f[%a]" .. word .. "%f[%A]") ~= nil
    end

    function hunt.recordYardInventoryItem(scan, section, item, slot)
        if section == "carried" then
            scan.carried[#scan.carried + 1] = item
            if yardHasWord(item, "backpack") then
                scan.packs = (scan.packs or 0) + 1
                scan.closed = item:match("^closed ") ~= nil
            end
        elseif slot:match("%(right hand%)") or slot:match("%(both hands%)") then
            scan.held = item
        elseif slot == "(shield arm)" or slot == "(left hand)" then
            if yardHasWord(item, "shield") or yardHasWord(item, "buckler") or yardHasWord(item, "targe") then
                scan.shield = item
            elseif not (yardHasWord(item, "lantern") or yardHasWord(item, "lamp") or yardHasWord(item, "torch")) then
                scan.leftHand = item
            end
        end
    end

    local function yardWeaponSelector(items, expected, word)
        local count, match = 0, nil
        for _, name in ipairs(items) do
            if yardHasWord(name, word) then
                count = count + 1
                if not match and name == expected then match = count end
            end
        end
        return match and (match == 1 and word or match .. " " .. word)
    end

    local function yardReadSkill(work, label, uses, level)
        label = normalized(label)
        if label == "focus force" then
            if uses > 0 then work.focusOff = nil end
            work.focusUses = uses
        elseif naturalSkills[label] then
            work.skills[naturalSkills[label]] = { uses = uses, level = level }
        else
            for _, choice in ipairs(yardWeapons) do
                if choice.skill == label then
                    work.skills[label] = { uses = uses, level = level }
                    return
                end
            end
        end
    end

    local function yardHudSkills(work)
        local state, hud = characterHud(normalized(hunt.character))
        if not state or not hud then return end
        local quiet = hud.quiet_refresh
        local stamp = quiet and quiet.updated and quiet.updated.skill
        local snapshot = hud.collector and hud.collector.snapshot and hud.collector.snapshot.skills
        local clock = os.time()
        if not snapshot or not snapshot.items or snapshot == work.hudSkills
            or type(stamp) ~= "number" or stamp > clock or clock - stamp > 180 then return end
        work.hudSkills = snapshot
        if work.directSkillAt and stamp <= work.directSkillAt then return end
        for _, row in ipairs(snapshot.items) do
            local uses, level = tonumber(row.remain), tonumber(row.level)
            if uses and level then yardReadSkill(work, row.name, uses, level) end
        end
    end

    local function availableWeaponWord(item)
        return item:match("([a-z'-]+)$")
    end

    local function yardIssue(work, command, kind, expected)
        work.pending = { kind = kind, expected = expected, deadline = getEpoch() + 8 }
        work.sending = true
        issue(command, 1, "yard practice")
        work.sending = nil
    end

    local function yardFinish(work)
        if work.pending and hunt.retrying.practice == work.pending.kind then hunt.retrying.practice = nil end
        work.pending = nil
        if hunt.lastAction == "yard practice" then releaseActionDelay() end
    end

    function hunt.observeWeaponPractice(line, now)
        local work = hunt.weaponPractice
        if not work then return end
        local lower = line:lower()
        local label, uses, level = lower:match("^%*?([a-z ]-)%s+(%d+)%s+(%d+)$")
        if label and work.readingSkills then
            yardReadSkill(work, label, tonumber(uses), tonumber(level))
            work.directSkillAt = os.time()
        elseif lower:match("^skill%s+remain%s+level$") then
            work.readingSkills = true
        elseif line == ">" or line:match("^%[%d+%].* hp, .* ftg >$") then
            work.readingSkills = nil
        end
        local ready = lower:match("^you now feel prepared to train further in (.-)[.!]$")
            or lower:match("^you are ready to train your skill in (.-)[.!]$")
        ready = naturalSkills[ready] or ready
        if ready == "focus force" then
            work.focusUses, work.directSkillAt = 0, os.time()
        elseif ready then
            if work.skills[ready] then work.skills[ready].uses = 0
            elseif naturalSkills[ready] then work.skills[ready] = { uses = 0 }
            else ready = nil end
            if ready then work.directSkillAt = os.time() end
        end
        if lower:match("^you get a bonus of .+ because you are focusing your blows") then
            work.focusOff = nil
        end
        if lower == "you no longer concentrate on all your attacks!" then work.focusOff = true end
        local style = hunt.practiceStyle
        if naturalAttackVerbs[style] and hunt.lastAction == "attack"
            and (lower:match("^you haven't developed a breath weapon") or lower:match("^you can't sting")
                or lower:match("^you cannot sting")
                or lower:match("^you don't have .-skill")) then
            work.unavailable = work.unavailable or {}
            work.unavailable[style] = true
            releaseActionDelay()
        end
        if lower:match("^your .+ just broke!") then
            work.inventory, work.removedHeld = nil, nil
        end
        if not work.pending then return end

        local pending = work.pending
        local kind = pending.kind
        local delay = tonumber(lower:match("^%[([%d.]+) sec%. delay%]$"))
        if delay then
            pending.deadline = math.max(pending.deadline, now + delay + 5)
            return
        end
        local prompt = line == ">" or line:match("^%[%d+%].* hp, .* ftg >$")
        if kind == "skill" then
            if prompt and work.skills["piercing weapons"] and work.skills["blunt weapons"] and work.skills["sharp weapons"] then
                yardFinish(work)
            elseif lower:match("^skill%s+remain%s+level$") then
                pending.header = true
            elseif prompt and pending.header then
                hunt.stop("Could not read all three weapon skills. Check skill before restarting.")
            end
        elseif kind == "inventory" then
            if lower == "items equipped:" then pending.section = "equipped"
            elseif lower == "items carried:" then pending.section = "carried"
            elseif lower:match("^your inventory totals ") and pending.section == "carried" then
                work.inventory = pending.inventory or { carried = {} }
                if pending.confirmShield and not work.inventory.shield then
                    return hunt.stop("Could not identify the readied shield before switching to claws.")
                end
                local count = pending.count or 0
                hunt.setLootCount(count)
                yardFinish(work)
            elseif pending.section then
                local item, slot = gearReplacement.inventoryItem(lower)
                if item then
                    local amount = tonumber(item:match("^(%d+)%s+")) or 1
                    pending.count = (pending.count or 0) + amount
                    local scan = pending.inventory or { carried = {} }
                    pending.inventory = scan
                    hunt.recordYardInventoryItem(scan, pending.section, item, slot)
                end
            end
        elseif kind == "focus" then
            if work.focusOff or prompt then work.focusOff = true; yardFinish(work) end
        end
        if not work.pending then return end

        local item
        if kind == "remove" or kind == "free shield hand" then
            item = lower:match("^you remove your (.+)%.$") or lower:match("^you return your (.+)%.$")
                or lower:match("^you sling your (.+)%.$") or lower:match("^you unready your (.+)%.$")
        elseif kind == "get" then
            item = lower:match("^you remove the (.+) from your .-backpack%.$")
        elseif kind == "stow" then
            item = lower:match("^you place the (.+) within your .-backpack%.$")
        elseif kind == "ready" then
            item = lower:match("^the (.+) is now your ready weapon%.$")
        elseif kind == "open" and (lower:match("^you open .-backpack%.$") or lower == "but it's already opened!") then
            work.inventory.closed = false
            return yardFinish(work)
        end
        if item then
            local name = gearReplacement.itemName(item)
            local expected = pending.expected
            if (kind == "get" and not yardWeaponFits(name, expected))
                or (kind ~= "get" and name ~= expected) then
                return hunt.stop("The weapon reply named " .. name .. ". Check your inventory before restarting.")
            end
            local inv = work.inventory
            if not inv then return hunt.stop("Weapon inventory changed during rotation. Check your equipment before restarting.") end
            if kind == "remove" then
                inv.held, work.stow, work.removedHeld = nil, name, true
                inv.carried[#inv.carried+1] = name
            elseif kind == "free shield hand" then
                inv.shield, work.shieldRemoved = nil, true
                inv.carried[#inv.carried+1] = name
            elseif kind == "get" then
                inv.carried[#inv.carried+1] = name
            else
                for i, carried in ipairs(inv.carried) do
                    if carried == name then table.remove(inv.carried, i); break end
                end
                if kind == "ready" then
                    inv.held, work.removedHeld, work.daggerMissing = name, nil, nil
                else
                    work.stow = nil
                end
            end
            return yardFinish(work)
        end

        if kind == "get" and pending.word == "dagger" and (lower == "i don't see what you are referring to."
            or lower:match("^i see no ") or lower:match("^i don't see any ")) then
            work.daggerMissing = true
            return yardFinish(work)
        end
        if lower == "i don't see what you are referring to." or lower:match("^i see no ")
            or lower:match("^i don't see any ")
            or lower:match("^you have no ") or lower:match("^you don't have ")
            or lower:match("^you can't ") or lower:match("^you cannot ")
            or lower:match("^you need to unready ") or lower:match("^no room ")
            or lower:match("^there is not enough room ") or lower:match("^%* type%-ahead queue full")
            or lower == "** command queue cleared." then
            local problem = kind == "get" and ("Could not retrieve a " .. pending.expected.word .. " from your backpack.")
                or ("Weapon practice paused. " .. line)
            hunt.stop(problem)
        end
    end

    local function selectPracticeStyle(style)
        if hunt.practiceStyle ~= style then
            hunt.practiceStyle = style
            syncWset()
            for _, practice in ipairs(naturalPractice) do
                if practice.style == style then message("Practicing " .. practice.label .. "."); break end
            end
        end
    end

    local function stowPracticeWeapon(work)
        local inv = work.inventory
        if not work.stow and not inv.held then return false end
        if inv.packs ~= 1 then
            hunt.stop("Weapon rotation needs one carried backpack for your practice weapons.")
        elseif inv.closed then
            yardIssue(work, "open backpack", "open")
        elseif work.stow then
            local word = availableWeaponWord(work.stow)
            local selector = word and yardWeaponSelector(inv.carried, work.stow, word)
            if selector then yardIssue(work, "put " .. selector .. " in backpack", "stow", work.stow)
            else hunt.stop("Could not identify the previous weapon to put in your backpack.") end
        else
            local word = availableWeaponWord(inv.held)
            if word then yardIssue(work, "remove " .. word, "remove", inv.held)
            else hunt.stop("Could not identify the readied weapon to remove.") end
        end
        return true
    end

    function hunt.stepWeaponPractice(data)
        local inYard = hunt.inMercenaryYard()
        local rotate = hunt.weaponRotationEnabled
        if hunt.grindTurning or (not inYard and rotate ~= true) then
            selectPracticeStyle(nil)
            return false
        end
        local mode = selectedStyle()
        local weaponPractice = mode == "weapon" or (mode == "auto" and
            (rotate == true or data.weapon_readied == true or hunt.weaponPractice and hunt.weaponPractice.rotating))
        if not hunt.weaponPractice then hunt.weaponPractice = { skills = {} } end
        local work = hunt.weaponPractice
        yardHudSkills(work)
        if inYard and work.focusUses == 0 and not work.focusOff then
            yardIssue(work, "focus off", "focus")
            return true
        end
        if not weaponPractice or rotate == false or not hunt.target
            or (rotate == nil and hunt.targetDescription ~= "novice mercenary") then
            if not weaponPractice or rotate == false then work.rotating = nil; selectPracticeStyle(nil) end
            return false
        end
        work.rotating = true
        if work.shieldRemoved and data.shield_readied == false then work.shieldRemoved = nil end

        local choice, lowest
        for _, candidate in ipairs(yardWeapons) do
            local skill = work.skills[candidate.skill]
            if not skill then
                yardIssue(work, "skill", "skill")
                return true
            end
            if skill.uses > 0 and (not lowest or skill.level < lowest) then
                choice, lowest = candidate, skill.level
            end
        end
        local natural
        if choice then
            selectPracticeStyle(nil)
        else
            for _, practice in ipairs(naturalPractice) do
                local skill = work.skills[practice.skill]
                if skill and skill.uses > 0 and not (work.unavailable and work.unavailable[practice.style]) then
                    natural = practice.style
                    break
                end
            end
            if not natural then
                hunt.stop("All available weapon and natural attack practice is complete.")
                return true
            elseif natural ~= "claws" then
                selectPracticeStyle(natural)
                return false
            end
        end

        local inv = work.inventory
        if not inv or (data.weapon_readied == true and not inv.held and not work.stow
            and not work.removedHeld) then
            yardIssue(work, "inventory", "inventory")
            return true
        end

        if natural then
            if stowPracticeWeapon(work) then return true end
            if data.weapon_readied == true and not work.removedHeld then
                hunt.stop("Could not identify the readied weapon before switching to claws.")
                return true
            end
            if data.weapon_readied ~= false then return true end
            local day = hunt.gameIsNight(characterHud(normalized(hunt.character))) == false
            if day and inv.shield then
                local word = availableWeaponWord(inv.shield)
                if word then yardIssue(work, "remove " .. word, "free shield hand", inv.shield)
                else hunt.stop("Could not identify the readied shield before switching to claws.") end
                return true
            end
            if day and data.shield_readied == true and not work.shieldRemoved then
                work.inventory = nil
                yardIssue(work, "inventory", "inventory")
                work.pending.confirmShield = true
                return true
            end
            selectPracticeStyle(natural)
            return false
        end

        if (not inv.held and inv.leftHand and data.weapon_readied == true)
            or (inv.leftHand and inv.held and not yardWeaponFits(inv.held, choice)) then
            hunt.stop("Free your extra weapon hand before rotating practice weapons.")
            return true
        end
        if not work.stow and yardWeaponFits(inv.held, choice) then
            if data.weapon_readied ~= true then return true end
            if work.choice ~= choice then
                work.choice = choice
                message("Practicing " .. choice.skill .. " with " .. inv.held .. ".")
            end
            return false
        end

        if inv.packs ~= 1 then
            hunt.stop("Weapon rotation needs one carried backpack for your practice weapons.")
            return true
        end
        if inv.closed then yardIssue(work, "open backpack", "open"); return true end
        if stowPracticeWeapon(work) then return true end

        for _, item in ipairs(inv.carried) do
            if yardWeaponFits(item, choice) then
                local selector = yardWeaponSelector(inv.carried, item, availableWeaponWord(item))
                yardIssue(work, "ready " .. selector, "ready", item)
                return true
            end
        end
        local word = choice.word == "sword" and not work.daggerMissing and "dagger" or choice.word
        yardIssue(work, "get " .. word .. " from backpack", "get", choice)
        work.pending.word = word
        return true
    end
end

do
    local lightWords = {lantern = true, lantarn = true, lamp = true, torch = true}
    local shieldWords = {shield = true, buckler = true, targe = true}

    local function word(name)
        return name:match("([a-z]+)$")
    end

    local function lightBase(name)
        return (name:gsub("^glowing ", ""):gsub("^flaming ", ""):gsub("^burning ", ""):gsub("^lit ", ""))
    end

    local function shieldBase(name)
        return (name:gsub("^damaged ", ""):gsub("^worn ", ""))
    end

    function hunt.isPersonalHandGear(name)
        return hunt.personalLight[lightBase(name)] or hunt.personalShield == shieldBase(name)
    end

    function hunt.finishDaylightShield(note)
        local work = hunt.daylightShield
        if not work then return end
        hunt.daylightShield = nil
        if hunt.lastAction == "daylight shield" then releaseActionDelay() end
        if work.removed then
            hunt.needsLook, hunt.lookAfter = true, getEpoch() + 0.25
            if hunt.weaponPractice then hunt.weaponPractice.inventory = nil end
        end
        if note then message(note) end
    end

    local function request(work, command, stage, expected)
        work.stage, work.expected, work.deadline = stage, expected, getEpoch() + 8
        work.sending = true
        issue(command, 1, "daylight shield")
        work.sending = nil
        return true
    end

    local function shieldChoice(items)
        local fallback, counts = nil, {}
        for _, item in ipairs(items) do
            local keyword = word(item)
            if shieldWords[keyword] then
                local ordinal = (counts[keyword] or 0) + 1
                counts[keyword] = ordinal
                if not item:match("^broken ") and not item:match("^ruined ") then
                    local candidate = {name = item, selector = ordinal == 1 and keyword or ordinal .. " " .. keyword}
                    if shieldBase(item) == hunt.personalShield then return candidate end
                    fallback = fallback or candidate
                end
            end
        end
        return fallback
    end

    function hunt.stepDaylightShield(data)
        local work = hunt.daylightShield
        local mode = selectedStyle()
        local training = (mode == "weapon" or mode == "auto") and not hunt.practiceStyle
            and (data.weapon_readied == true or hunt.weaponRotationEnabled == true
                or (mode == "weapon" and hunt.inMercenaryYard()))
        if not work.removed and (not training or data.shield_readied == true) then
            hunt.finishDaylightShield()
            return false
        end
        if work.night == nil then return request(work, "time", "time") end
        if not work.removed and (work.night or hunt.daylightPeriod == "Night") then
            hunt.finishDaylightShield()
            return false
        end
        if not work.inventory then
            work.items, work.section, work.light, work.packs = {}, nil, nil, 0
            return request(work, "inventory", "inventory")
        end
        if not work.light and not work.removed then hunt.finishDaylightShield(); return false end
        if work.packs ~= 1 or work.locked then
            hunt.finishDaylightShield("Daylight shield swap needs one accessible backpack.")
            return false
        end
        if work.closed then return request(work, "open backpack", "open") end
        if not work.shield then
            work.shield = shieldChoice(work.items)
            if work.shield then
                work.shieldCarried = true
            elseif not work.inside then
                return request(work, "look in backpack", "pack")
            else
                work.shield = shieldChoice(work.inside)
                if not work.shield then
                    hunt.finishDaylightShield("No usable shield in inventory or backpack. Keeping the light.")
                    return false
                end
            end
        end
        if not work.removed then
            local keyword = word(work.light)
            for _, item in ipairs(work.items) do
                if word(item) == keyword then
                    hunt.finishDaylightShield("Could not distinguish the readied light from a carried copy.")
                    return false
                end
            end
            return request(work, "remove " .. keyword, "remove", work.light)
        end
        if not work.stowed then
            return request(work, "put " .. word(work.removed) .. " in backpack", "stow", work.removed)
        end
        if not work.shieldCarried then
            return request(work, "get " .. work.shield.selector .. " from backpack", "get", work.shield.name)
        end
        return request(work, "wear " .. work.shield.selector, "wear", work.shield.name)
    end

    function hunt.observeDaylightShield(line, now)
        local lower = line:lower()
        local removedLight = lower:match("^you extinguish your (.+)%.$")
        local lit = removedLight or lower:match("^you light the (.+)%.$")
        if lit and lightWords[word(lit)] then hunt.personalLight[lightBase(lit)] = true end
        local worn = lower:match("^you strap the (.+) to your left arm%.$")
        local handGear = worn or lower:match("^you remove your (.+)%.$")
        if handGear and shieldWords[word(handGear)] and not handGear:match("^broken ") then
            hunt.personalShield = shieldBase(handGear)
        end

        local work = hunt.daylightShield
        if not work or not work.deadline then
            local item, slot = gearReplacement.inventoryItem(lower)
            if item and slot == "(left hand)" and lightWords[word(item)] then
                hunt.personalLight[lightBase(item)] = true
            elseif item and slot == "(shield arm)" and shieldWords[word(item)] and not item:match("^broken ") then
                hunt.personalShield = shieldBase(item)
            end
            return
        end
        local stage, expected = work.stage, work.expected
        local delay = tonumber(lower:match("^%[([%d.]+) sec%. delay%]$"))
        if delay then work.deadline = math.max(work.deadline, now + delay + 8); return end
        local confirmed
        if stage == "time" then
            local hour = tonumber(lower:match("^today is .-%. the time is (%d%d?):%d%d%.$"))
            if hour then
                work.night = hour < settings.scoutDayStarts or hour >= settings.scoutNightStarts
                hunt.daylightPeriod = work.night and "Night" or "Daytime"
                confirmed = true
            end
        elseif stage == "inventory" then
            if lower == "items equipped:" then work.section = "equipped"
            elseif lower == "items carried:" and work.section == "equipped" then work.section = "carried"
            elseif lower:match("^your inventory totals ") and work.section == "carried" then
                work.inventory, confirmed = true, true
            elseif work.section then
                local item, slot = gearReplacement.inventoryItem(lower)
                if item and work.section == "equipped" and slot == "(left hand)" and lightWords[word(item)] then
                    work.light = item
                    hunt.personalLight[lightBase(item)] = true
                elseif item and work.section == "carried" then
                    local quantity = tonumber(item:match("^(%d+) ")) or 1
                    item = item:gsub("^%d+%s+", "")
                    if word(item) == "backpack" then
                        work.packs = work.packs + quantity
                        work.closed, work.locked = item:match("^closed "), item:match("^locked ")
                    end
                    for _ = 1, math.min(quantity, 25) do work.items[#work.items + 1] = item end
                end
            end
        elseif stage == "pack" then
            local contents = lower:match("^inside the .-backpack you see (.+)$")
            if contents then work.contents = contents
            elseif work.contents and line:match("^[a-z]") then work.contents = work.contents .. " " .. lower end
            if lower == "there is nothing inside that." then work.inside = {}
            elseif work.contents and work.contents:sub(-1) == "." then
                work.inside = {}
                local list = work.contents:sub(1, -2):gsub(",?%s+and%s+(an?%s+)", ", %1")
                for label in list:gmatch("[^,]+") do
                    local count, name = label:match("^%s*(%d+)%s+(.+)")
                    for _ = 1, math.min(tonumber(count) or 1, 25) do
                        work.inside[#work.inside + 1] = gearReplacement.itemName(name or label)
                    end
                end
            end
            confirmed = work.inside ~= nil
        elseif stage == "open" and (lower:match("^you open .-backpack%.$") or lower == "but it's already opened!") then
            work.closed, confirmed = nil, true
        elseif stage == "remove" then
            local item = removedLight or lower:match("^you remove your (.+)%.$") or lower:match("^you unready your (.+)%.$")
            if item and lightBase(item) == lightBase(expected) then
                work.removed, confirmed = lightBase(item), true
            end
        elseif stage == "stow" and lower:match("^you place the (.+) within your .-backpack%.$") == expected then
            work.stowed, confirmed = true, true
        elseif stage == "get" and lower:match("^you remove the (.+) from your .-backpack%.$") == expected then
            hunt.personalShield = shieldBase(expected)
            -- Read the carried slots again because the pack's ordinal can differ.
            work.inventory, work.shield, work.contents, work.inside, confirmed = nil, nil, nil, nil, true
        elseif stage == "wear" and worn == expected then
            return hunt.finishDaylightShield("Daylight equipment set. Wearing " .. worn .. ".")
        end
        if confirmed then
            work.deadline = nil
            return releaseActionDelay()
        end
        if lower == "i don't see what you are referring to." or lower:match("^you can['n]?t ")
            or lower:match("^you don't have ") or lower:match("^you have no ")
            or lower:match("^you need to unready") or lower:match("^there is not enough room")
            or lower:match("^no room ") or lower:match("^you must stand")
            or lower == "it's locked!" or lower == "** command queue cleared."
            or lower:match("^%* type%-ahead queue full") then
            hunt.finishDaylightShield("Daylight shield swap skipped. " .. line)
        end
    end
end

-- Session accounting uses passive observations only. Never request a HUD
-- refresh or send a game command to populate a report.
do
    function hunt.sampleSession(now, force)
        local s = hunt.session
        if not s or s.ended then return end
        local data, name = vitals()
        if name ~= s.character then return end
        local hp, maximum = tonumber(data.hp), tonumber(data.hp_max)
        if hp and maximum then
            if s.hp and s.maximum == maximum and hp > s.hp then s.healed = s.healed + hp - s.hp end
            s.hp, s.maximum = hp, maximum
        end
        if tonumber(data.gold) and tonumber(data.silver) then
            s.wallet = tonumber(data.gold) * 100 + tonumber(data.silver)
            s.opening = s.opening or s.wallet
        end
        if not force and now < (s.nextSample or 0) then return end
        s.nextSample = now + 1
        local state = characterHud(normalized(name))
        for _, skill in ipairs(state and state.skills and state.skills.items or {}) do
            local level, left = tonumber(skill.level), tonumber(skill.remain)
            if level and left and left >= 0 and skill.name then
                local old = s.skills[skill.name]
                if old and old.level == level and left < old.left then
                    s.uses = s.uses + old.left - left
                end
                if not old or level > old.level or (level == old.level and left < old.left) then
                    s.skills[skill.name] = { level = level, left = left }
                end
            end
        end
    end

    function hunt.countLine(line)
        local s = hunt.session
        if not s or s.ended then return end
        local damage = tonumber(line:match("^Your .+ takes (%d+) points? of .+ damage!$"))
        if damage then s.damage = s.damage + damage; return end
        local amount, metal = line:match("^You pick up (%d+) (%a+) coins?%.$")
        if not amount then amount, metal = line:match("^You remove (%d+) (%a+) coins? from .+%.$") end
        if amount and (metal == "silver" or metal == "gold") then
            s[metal] = s[metal] + tonumber(amount)
            return
        end
        local got = line:match("^You pick up (.+)%.$")
        local lost = line:match("^You drop (.+)%.$") or line:match("^You throw (.-) which ")
        if not got and not lost then return end
        local key = groundLootName((got or lost):gsub("^your ", ""))
        if key:match("%f[%a]coins?$") then return end
        local row = s.retained[key]
        if got then
            local value = valueForLoot(key)
            row = row or { count = 0, sale = value and math.floor(value.cost / 2) }
            s.retained[key], row.count = row, row.count + 1
            s.pickups = s.pickups + 1
        elseif row and row.count > 0 then
            row.count = row.count - 1
        else return end
        local sign = got and 1 or -1
        if row.sale then s.value = s.value + sign * row.sale
        else s.unknown = s.unknown + sign end
    end

    local function box(title, rows)
        if packaged and packaged.statusBox then return packaged.statusBox(title, packaged.version, rows) end
        for _, row in ipairs(rows) do message(row[1] .. "  " .. tostring(row[2])) end
    end

    function hunt.showStats()
        local now, s = getEpoch(), hunt.session
        if not s then return box("TheHunt Stats", {{ "Session", "No hunt recorded yet" }}) end
        hunt.sampleSession(now, true)
        local seconds = math.max(0, math.floor((s.ended or now) - s.started))
        local coins = s.silver + s.gold * 100
        local net = s.wallet and s.wallet - s.opening or coins
        local hourly = seconds > 0 and math.floor((net + s.value) * 3600 / seconds) .. " silver" or "Pending"
        box("TheHunt Stats", {
            { "Character", s.character }, { "Session", s.ended and "Finished" or "Running" },
            { "Elapsed", ("%02d:%02d:%02d"):format(math.floor(seconds/3600), math.floor(seconds/60)%60, seconds%60) },
            { "Kills seen", s.kills }, { "Coins collected", ("%d gold, %d silver"):format(s.gold, s.silver) },
            { "Item pickups", s.pickups }, { "Est. resale held", s.value .. " silver" },
            { "Unpriced items", s.unknown }, { s.wallet and "Wallet change" or "Coins in silver", net },
            { "Est. profit/hour", hourly, "green" }, { "Damage taken", s.damage },
            { "HP regained", s.healed }, { "Skill uses", next(s.skills) and s.uses or "Awaiting HUD skills" },
        })
    end

    local function waiting(now)
        if not hunt.running then return hunt.stopReason or "Stopped" end
        local untilTime = math.max(hunt.textReadyAt, hunt.gmcpReadyAt)
        if untilTime > now then return "Game roundtime", untilTime end
        local scan = hunt.scoutScan
        if scan and not scan.complete then return "Scouting exits", scan.deadline end
        if hunt.postureReply then return "Confirm " .. hunt.postureReply.kind, hunt.postureReply.deadline end
        if hunt.treatReply then return "Confirm " .. hunt.treatReply.kind, hunt.treatReply.deadline end
        if hunt.stripReply then return "Confirm strip", hunt.stripReply.deadline end
        if hunt.exhaustedAt then return "Recover fatigue for Lay Hands" end
        if hunt.waitReason then return hunt.waitReason end
        if hunt.pickupRequest then return "Pickup reply", hunt.pickupRequest.deadline end
        if hunt.lootSwap then return "Inventory " .. hunt.lootSwap.stage, hunt.lootSwap.deadline end
        local work = hunt.containerWork
        if work then return "Container " .. work.stage, work.waiting end
        local p = hunt.weaponPractice and hunt.weaponPractice.pending
        if p then return "Weapon " .. p.kind, p.deadline end
        if hunt.daylightShield and hunt.daylightShield.deadline then return "Daylight gear", hunt.daylightShield.deadline end
        if hunt.rangeReply then return "Rank movement", hunt.rangeReply.deadline end
        local combat = hunt.attackReply or hunt.yardCombat
        if combat then return "Combat reply", combat.deadline end
        if hunt.readingRoom or hunt.lookDeadline then return "Room view", hunt.roomReadDeadline or hunt.lookDeadline end
        if hunt.prayer then return "Strengthen", hunt.prayer.deadline end
        if (hunt.dragonDartUntil or 0) > now and hunt.target then return "Dragon Dart in flight", hunt.dragonDartUntil end
        if hunt.lootReadyAt > now then return "Loot pacing", hunt.lootReadyAt end
        if hunt.readyAt > now then return "Waiting after " .. (hunt.lastAction or "update"), hunt.readyAt end
        if hunt.needsLook then return "Refresh room", hunt.lookAfter end
        if hunt.lowHealthRetreat then return "Looking for recovery room" end
        if hunt.heartRecovery or hunt.treating then return "Recovering HP" end
        if not hunt.inScope then return "Outside hunting area" end
        if hunt.roomObscured then return "Cannot see room" end
        if roomOccupied() then return "Another player in room" end
        if seatedGroupmate() then return "Seated group member" end
        if hunt.target then return "Next combat action" end
        if hunt.unknownMonster and not hunt.walk then return "No matching target keyword" end
        return hunt.walk and "Choosing next room" or "Waiting for a target"
    end

    function hunt.showDebug()
        local now = getEpoch()
        local reason, deadline = waiting(now)
        local packing = hunt.lairLoot
        local rows = {
            { "Session", hunt.running and "Running" or "Stopped" },
            { "Room", hunt.room or "Unknown" }, { "Target", hunt.targetIdentity or "None" },
            { "Last command", hunt.lastCommand or "None" }, { "Waiting for", reason, "yellow" },
            { "Time left", deadline and ("%.2f seconds"):format(math.max(0, deadline - now)) or "-" },
            { "Pending items", packing and #packing.pending or 0 },
            { "Secured containers", hunt.savedBags and #hunt.savedBags or 0 },
            { "Last recovery", hunt.lastRecovery or "None" },
        }
        if packaged and packaged.monsterSource then rows[#rows + 1] = { "Monster catalog", packaged.monsterSource() } end
        if hunt.running and hunt.unknownMonster then rows[#rows + 1] = { "Unrecognized mob", hunt.unknownMonster } end
        local data, name = vitals()
        if name and characterProfile(normalized(name)).dragonRecovery then
            rows[#rows + 1] = { "Fatigue", tostring(data.fatigue or "?") .. "/" .. tostring(data.fatigue_max or "?") }
            rows[#rows + 1] = { "Dragon Vigor", hunt.dragonVigorStatus(normalized(name), data, now) }
        end
        box("TheHunt Debug", rows)
    end
end

local function onOutput(line)
    line = line:match("^[%s%c]*(.-)[%s%c]*$")
    local now = getEpoch()
    if line == "The dragon dart explodes into tiny sparks!" or line == "** Command Queue Cleared."
        or line:match("^%* Type%-ahead queue full") then hunt.dragonDartUntil = nil end
    -- Local events can arrive between the title and exits of a remote view.
    if hunt.observeCorpseStrip(line) then return end
    local taken = not hunt.grindTurning and line:match("^.+ just picked up (.+)%.$")
    if taken then hunt.observeOtherPickup(taken); return end
    if hunt.scoutResyncAt then
        if line:match("^%[([%a][^%]]*)%]$") or line:match("^Obvious paths:") or line:match("^Obvious exits:") then
            hunt.scoutResyncAt = now + settings.scoutDrainDelay
        end
        return
    end
    if hunt.readScout(line) then return end
    hunt.countLine(line)
    hunt.observeDaylightShield(line, now)
    hunt.gear:observe(line, now)
    if not hunt.running then return end
    if hunt.packSession and hunt.character==select(2,vitals()) then hunt.observeBackpacks(line) end
    local wasAtReserve = hunt.gearInventoryFull
    if not hunt.grindTurning then
        hunt.observeSlotReport(line, now)
        hunt.observeLootCapacity(line)
    end
    local practice = hunt.weaponPractice
    if practice and practice.inventory and not practice.pending then
        local gained = line:match("^You pick up (.+)%.$")
        local lost = line:match("^You drop (.+)%.$") or line:match("^You throw (.-) which ")
            or hunt.packedLoot(line)
        if gained and groundLootKeyword(groundLootName(gained)) ~= "coin" then
            local name = gearReplacement.itemName(gained)
            practice.inventory.carried[#practice.inventory.carried + 1] = name
            if name:match("%f[%a]backpack$") then practice.inventory = nil end
        elseif lost and lost ~= "your bandages and have to start again" then
            local name = gearReplacement.itemName((lost:gsub("^your ", "")))
            for index, item in ipairs(practice.inventory.carried) do
                if item == name then table.remove(practice.inventory.carried, index); break end
            end
            if name:match("%f[%a]backpack$") then practice.inventory = nil end
        end
    end
    observeLootSwap(line, now)
    if not hunt.running then return end
    observeReadiedWeapon(line)
    hunt.observeWeaponPractice(line, now)
    if not hunt.running then return end
    observeGroupPosture(line)
    observeDefense(line, now)
    hunt.observeStrengthen(line, now)
    hunt.observeFatigueRecovery(line, now)
    observeGroupDamage(line)
    local delay = tonumber(line:match("^%[([%d.]+) sec%. delay%]$"))
    local strip = hunt.stripReply
    if strip then
        local stripped = line:match("^You strip the (.+)'s body%.$")
        if stripped then
            strip.began, hunt.retrying.strip = true, nil
            local name = normalized(stripped):gsub("^%d+%a+ ", "")
            if strip.expected and strip.expected == name and hunt.crystalCavern(hunt.roomTitle, hunt.room) then
                strip.drops = {}
            elseif hunt.inSpiralingTunnel() and (name == "silver golem" or name == "gnomish tinkerer")
                and strip.selector:match("(%a+)$") == monsterKeywords[name] then
                strip.tunnel, strip.drops = name, {}
            end
        elseif strip.tunnel and line:match("^The .+ turns to dust%.$") then
            strip.dusted = normalized(line:match("^The (.+) turns to dust%.$")):gsub("^%d+%a+ ", "") == strip.tunnel
        elseif (strip.began and delay) or line:match("^I don't think the .+ appreciates that!$")
            or line == "I don't see what you are referring to." or line == "You must stand up first!" then
            if delay and delay > 0 and strip.drops and strip.drops[1] and not strip.contested
                and (not strip.tunnel or strip.dusted) then
                strip.untilAt = now + delay
                hunt.stripWindow = strip
            end
            hunt.stripReply, hunt.retrying.strip = nil, nil
        elseif line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full") then
            hunt.stripTried[strip.selector], hunt.stripReply = nil, nil
        elseif delay then
            strip.deadline = math.max(strip.deadline, now + delay + settings.lootReplyTimeout)
        end
    end
    local treatment = hunt.treatReply
    if treatment and treatment.kind == "lay hands" and line == "You are too tired to lay hands on anyone!" then
        hunt.treatReply, hunt.retrying.treatment = nil, nil
        hunt.exhaustedAt = tonumber(vitals().fatigue) or 0
        hunt.lastRecovery = "Too tired for Lay Hands"
        releaseActionDelay()
        return
    end
    if treatment then
        if (treatment.kind == "lay hands" and line == "You place your hands upon your chest and pray for a moment.")
            or (treatment.kind ~= "lay hands" and line == "You tend your wounds.") then
            treatment.began, hunt.retrying.treatment, hunt.exhaustedAt = true, nil, nil
        elseif (treatment.began and delay) or line == "Target is not injured."
            or line == "Target must be sitting or lying upon the ground to be healed."
            or line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full") then
            hunt.treatReply, hunt.retrying.treatment = nil, nil
            if treatment.kind == "lay hands" and line == "Target must be sitting or lying upon the ground to be healed." then
                sitting, standing, hunt.lyingDown = false, true, false
                releaseActionDelay()
            end
        elseif delay then
            treatment.deadline = math.max(treatment.deadline, now + delay + settings.recoveryReplyTimeout)
        end
    end
    if hunt.grindTurning then
        observeRecovery(line, delay)
        observeGrindAction(line, delay)
        if line == "** Command Queue Cleared." then resyncGrindQueue(); return end
    end
    local queueChanged = line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full")
    if queueChanged then
        hunt.stripWindow = nil
        hunt.postureReply = nil
        if hunt.rangeReply or hunt.attackReply then
            hunt.rangeReply, hunt.attackReply = nil, nil
            refreshTarget()
            hunt.readyAt = now + 0.5
        end
        if line == "** Command Queue Cleared." then hunt.yardCombat, hunt.yardCombatMissed = nil, nil end
    end
    if line:match("^%* Type%-ahead queue full") and hunt.yardCombat then
        hunt.yardCombat = nil
        refreshTarget()
        hunt.readyAt = now + 1
    end
    if delay then
        if hunt.postureReply then
            hunt.postureReply.deadline = math.max(hunt.postureReply.deadline, now + delay + settings.roomReplyTimeout)
        end
        hunt.textReadyAt = math.max(hunt.textReadyAt, now + delay + settings.actionReplyDelay)
        if hunt.rangeReply then
            hunt.rangeReply.deadline = math.max(hunt.rangeReply.deadline, hunt.textReadyAt + 1)
        end
        if hunt.attackReply then
            hunt.attackReply.deadline = math.max(hunt.attackReply.deadline, hunt.textReadyAt + 1)
        end
        if hunt.lootSwap and hunt.lootSwap.deadline then
            hunt.lootSwap.deadline = math.max(hunt.lootSwap.deadline, hunt.textReadyAt + settings.lootReplyTimeout)
        end
        if hunt.pickupRequest then
            hunt.pickupRequest.deadline = math.max(hunt.pickupRequest.deadline, hunt.textReadyAt + settings.lootReplyTimeout)
        end
        if hunt.containerWork and hunt.containerWork.waiting then
            hunt.containerWork.waiting = math.max(hunt.containerWork.waiting, hunt.textReadyAt + settings.lootReplyTimeout)
        end
        if serverTimedActions[hunt.lastAction] then releaseActionDelay() end
        return
    end

    local title = line:match("^%[([%a][^%]]*)%]$")
    if title then onRoomTitle(title); return end
    if hunt.readingRoom and hunt.lairInnerDoor(hunt.room) and line:find("open stone door", 1, true) then
        hunt.lairDoorOpen = true
    end
    if not hunt.grindTurning and hunt.readingRoom and hunt.roomTitle == "Beast's Nest" and hunt.room
        and line:match("^Assorted dead sticks and branches cover the ground here%.") then
        local loops = hunt.loopExits[hunt.room] or {}
        loops.southwest = true
        hunt.loopExits[hunt.room] = loops
    end

    if not hunt.grindTurning then
        local player, action = line:match("^(" .. characterWord .. ") (just .+)$")
        if not player then player, action = line:match("^(" .. characterWord .. "), .-, (just .+)$") end
        if action and action:match("^just went .+%.$") then
            local key = normalized(player)
            hunt.departedPlayers[key], hunt.restingRoomPlayers[key], hunt.arrivedPlayers[key] = true, nil, nil
            if hunt.inScope then
                local listed = hunt.otherPlayers and not hunt.roomPlayers
                for _, resident in ipairs(hunt.roomPlayers or {}) do
                    if normalized(resident) == key then listed = true; break end
                end
                if listed then refreshTarget() end
            end
        elseif action and action:match("^just entered .+%.$") then
            local key = normalized(player)
            hunt.departedPlayers[key], hunt.arrivedPlayers[key] = nil, player
        end

        local runner = line:lower():match("^an? (.-) runs in from the .+!$")
        local arrival = runner or line:lower():match("^an? (.-) enters, following .+%.$")
        if arrival and hunt.skipAreaMob(arrival, hunt.isOakRoom(hunt.roomTitle),
            hunt.crystalCavern(hunt.roomTitle, hunt.room)) then return end
        local pursuit = hunt.pursuit
        local ourTarget = pursuit and pursuit.destination == hunt.room and pursuit.description == runner
        if hunt.inScope and runner and monsterKeywords[runner] and not ourTarget then
            hunt.runIns[runner] = (hunt.runIns[runner] or 0) + 1
            refreshTarget()
            return
        end
    end

    local players = line:match("^In the area is (%S.*)$") or line:match("^In the area are (%S.*)$")
        or line:match("^In the room is (%S.*)$") or line:match("^In the room are (%S.*)$")
    if players then
        hunt.otherPlayers, hunt.sawOtherPlayer = true, true
        if hunt.readingRoom then
            local previous = hunt.playerList
            hunt.playerList = previous and previous:gsub("%.$", "") .. ", " .. players or players
        else
            local names, resting, healers = parseRoomPlayers(players)
            hunt.roomPlayers = names
            hunt.roomHealers = healers or {}
            if resting then hunt.restingRoomPlayers = resting end
        end
        return
    end
    local light = DGAutoLight
    if light and light.waitForLocalLight(hunt, line) then
        hunt.roomReadDeadline, hunt.lookDeadline, hunt.roomReadFailed = nil, nil, nil
        hunt.readingRoom, hunt.roomClear, hunt.needsLook = false, false, true
        return
    end
    if hunt.readingRoom and line:match("^It's too dark to see anything!") then
        hunt.roomObscured = true
    end

    local exits = line:match("^Obvious paths:%s*(.*)$") or line:match("^Obvious exits:%s*(.*)$")
    local prompt = line == ">" or line:match("^%[%d+%] %d+/%d+ hp, %d+/%d+ ftg >$")
    hunt.observeInspectBody(line, prompt)
    if hunt.observeChaseInspect(line, prompt) then return end
    if not hunt.grindTurning then
        if wasAtReserve and hunt.lootInventoryCount and hunt.lootInventoryCount < settings.lootSlotLimit then
            local dropped = line:match("^You drop (.+)%.$")
            if dropped == "your bandages and have to start again" then dropped = nil end
            if dropped or line:match("^You place .+ within .+%.$") or line:match("^You give .+ to .+%.$")
                or line:lower():match("%f[%a]the merchant hands you .+ for .+%.$") then
                hunt.pickupTried, hunt.swapTried = {}, nil
                if dropped then
                    hunt.lootMisses[groundLootName(dropped:gsub("^your%s+", ""))] = { exhausted = true }
                end
                if hunt.itemLootActive() then hunt.collectDrops, hunt.needsLook = true, true end
            end
        end
        observeGroundPickup(line, prompt)
    end
    if hunt.containerWork then observeContainerWork(line, prompt) end
    observeDiagnosis(line, prompt)
    hunt.observeDefendHealth(line, now, prompt)
    if exits or prompt then
        local recovery = hunt.rankRecovery
        if recovery and recovery.tried == "tac" and recovery.reportCount then
            local count = hunt.liveCounts[hunt.targetDescription]
            if count and recovery.reportCount == count and not recovery.splitRanks then
                if recovery.reportSide == "here" then recovery.tried = "retry"
                else recovery.pending, recovery.tacticalFirst = recovery.reportSide, recovery.reportSide end
            elseif prompt and recovery.tacDeadline then
                recovery.tacDeadline = now
            end
        end
        if recovery then recovery.reportRank = nil end
        if hunt.readingRoom and not hunt.roomObscured then
            hunt.otherPlayers = hunt.sawOtherPlayer
            local names, resting, healers = parseRoomPlayers(hunt.playerList)
            hunt.roomPlayers = names
            hunt.roomHealers = healers or {}
            for _, name in ipairs(names or {}) do hunt.arrivedPlayers[normalized(name)] = nil end
            if resting or not hunt.sawOtherPlayer then hunt.restingRoomPlayers = resting or {} end
            if hunt.inScope and not hunt.peerRefresh then
                hunt.currentRoomMobs = hunt.mobList
                parseMobList(hunt.mobList or "")
                if not hunt.grindTurning and hunt.snarlingCorpses[hunt.room] then rememberSnarlingCorpses() end
                hunt.roomClear = hunt.livingMobCount == 0 and not hunt.unparsedMobList and not hunt.needsLook
                if hunt.livingMobCount > 0 then
                    hunt.diagnosedClearRoom, hunt.diagnosisAfterCombat = false, true
                    hunt.finishedGroupRest = false
                end
            end
        end
        if exits and (hunt.inScope or hunt.oakPatrol) then
            hunt.exits = hunt.visibleDirections(exits, hunt.room)
            hunt.southExit = nil
            if hunt.room == 10656 then
                for _, direction in ipairs(hunt.visibleDirections(exits)) do
                    if direction == "south" then hunt.southExit = true end
                end
            end
            if hunt.cavernReturn then
                local route = {}
                for _, direction in ipairs(hunt.exits) do
                    if direction == "north" then route[1] = direction end
                end
                hunt.exits = route
            end
        end
        local pursuit = hunt.pursuit
        if hunt.readingRoom and pursuit then
            if pursuit.destination == hunt.room or pursuit.departed then
                hunt.pursuit = nil
            end
        end
        if hunt.readingRoom then
            if hunt.lastAction == "look" then releaseActionDelay() end
            if not hunt.corpse then hunt.retrying.strip = nil end
            hunt.roomReadDeadline, hunt.roomReadRetried, hunt.roomReadFailed = nil, nil, nil
        end
        hunt.readingRoom, hunt.mobList, hunt.playerList = false, nil, nil
        return
    end

    if hunt.readingRoom and hunt.playerList and not hunt.playerList:match("%.$") then
        if #hunt.playerList + #line <= 4096 then hunt.playerList = hunt.playerList .. " " .. line end
        return
    end

    if hunt.pendingDirection and (line == "You cannot move in that direction." or line:match(" blocks you from leaving!$")) then
        if hunt.rejectChaseExit(now, false) or rejectCrowdExit() or hunt.rejectOakWalk(now) or hunt.rejectYardWalk(now) then return end
        hunt.pendingDirection = nil
        if hunt.lastAction == "chase" then hunt.pursuit = nil end
        if hunt.lastAction == "walk" then
            hunt.walk = false
            message("Auto-walk paused after a blocked exit.")
        end
    end
    if not hunt.inScope then return end
    if hunt.grindTurning then
        local stripped = hunt.grindStrip and line:match("^You strip the (.+)'s body%.$")
        local pickedUp = line:match("^You pick up (.+)%.$") or line:match("^.+ just picked up (.+)%.$")
        local noRoom = line == "No room in your inventory for that object!"
        local tooHeavy = line == "Hmmmph!  That's too heavy to lift right now!"
        local missing = line:match('^I see no "(.+)" in the room!$')
        if stripped and stripped:lower():gsub("^%d+%a+%s+", "") == hunt.grindStrip.name then
            hunt.grindStrip.confirmed = true
        end

    if noRoom or (tooHeavy and hunt.pendingGearPickup) then
            if not hunt.gearInventoryFull then
                message(hunt.grindCoinsEnabled and "Inventory full. Collecting silver only."
                    or "Inventory full. Item pickup paused.")
            end
            hunt.gearInventoryFull = true
        elseif hunt.gearInventoryFull and (line:match("^You drop .+%.$") or line:match("^You place .+ within your .+%.$")
            or line:lower():match("%f[%a]the merchant hands you .+ for .+%.$")) then
            hunt.gearInventoryFull, hunt.skippedGear = false, {}
            if hunt.grindItemsEnabled or hunt.grindCoinsEnabled then hunt.needsLook = true end
        end

        if pickedUp then
            local name = groundItemName(pickedUp)
            local items = name:match("%f[%a]coins?$") and hunt.groundCoins or hunt.groundGear
            local matched = false
            for index, item in ipairs(items) do
                if item == name or (items == hunt.groundCoins and item:gsub("s$", "") == name:gsub("s$", "")) then
                    table.remove(items, index)
                    matched = true
                    break
                end
            end
            if line:match("^You pick up ") then
                if hunt.pendingCoinPickup and items == hunt.groundCoins then
                    hunt.pendingCoinPickup = nil
                    if not matched and hunt.grindCoinsEnabled then hunt.needsLook = true end
                    releaseActionDelay()
                elseif hunt.pendingGearPickup then
                    local pending = hunt.pendingGearPickup
                    if name ~= pending.name then hunt.skippedGear[pending.name] = true end
                    hunt.pendingGearPickup = nil
                    if (not matched or name ~= pending.name) and hunt.grindItemsEnabled then hunt.needsLook = true end
                    releaseActionDelay()
                end
            end
        elseif hunt.pendingCoinPickup and (noRoom or tooHeavy or (missing and missing:match("coins?$"))) then
            hunt.pendingCoinPickup, hunt.groundCoins = nil, {}
            releaseActionDelay()
        elseif hunt.pendingGearPickup and (noRoom or tooHeavy
            or missing == hunt.pendingGearPickup.keyword or missing == hunt.pendingGearPickup.selector) then
            hunt.skippedGear[hunt.pendingGearPickup.name] = true
            hunt.pendingGearPickup = nil
            releaseActionDelay()
        end
    end
    if line == "It's called TURN UNDEAD not TURN DEAD." and hunt.lastAction == "turn" then
        local request = hunt.combatRequest
        if request and request.awaiting then
            request.awaiting = false
            hunt.deadTurnCommands[request.identity] = request.target
            refreshTarget()
            releaseActionDelay()
        end
        return
    end
    confirmAttack(line)
    targetAdvanced(line)
    readTacticalRank(line)
    if turnResult(line) then return end
    if handleRankFailure(line) then
        hunt.yardCombat, hunt.rangeReply, hunt.attackReply = nil, nil, nil
        return
    end
    if handleFlee(line) then
        hunt.yardCombat, hunt.attackReply = nil, nil
        return
    end
    if handleDeath(line) then return end

    if hunt.lastAction == "attack" and hunt.lastAttackStyle and not hunt.grindTurning
        and (line == "Your race does not possess the proper claws to scratch at anything!"
            or line == "You cannot use your claws when both your hands are full."
            or line:match("^Your race does not possess .-fangs")
            or line:match("^Your race does not possess .-teeth")) then
        local data = vitals()
        local style = data.weapon_readied and "weapon" or hunt.dragonHuntStage() == "dragon/1st" and "spells"
            or characterProfile(normalized(hunt.character)).melee or "brawl"
        if style == hunt.lastAttackStyle then style = "brawl" end
        hunt.styleFallback = { from = hunt.lastAttackStyle, to = style, weapon = data.weapon_readied,
            shield = data.shield_readied }
        hunt.attackReply, hunt.attackReplyMisses, hunt.yardCombat = nil, 0, nil
        hunt.lastRecovery = "Style unavailable, using " .. style
        message(hunt.lastRecovery .. " for this setup. Saved wset unchanged.")
        releaseActionDelay()
        return
    end
    if hunt.attackReply and (line == "You're too tired to do that right now." or line == "You must stand up first!") then
        hunt.attackReply, hunt.attackReplyMisses = nil, 0
    end

    if line == "Just as you begin to attack, you suddenly lose all desire to engage in aggression for some reason!"
        and (hunt.lastAction == "attack" or hunt.lastAction == "turn") then
        local request = hunt.combatRequest
        if request and request.identity then
            request.awaiting = false
            hunt.yardCombat, hunt.attackReply = nil, nil
            hunt.aggressionBlocked[request.identity] = true
            refreshTarget()
            releaseActionDelay()
        end
        hunt.pendingRuneCast = nil
        return
    end

    if line == "You must stand up first!" or line == "You sit down."
        or line == "You sit up." or line == "You are already seated!" or line == "You are seated." then
        standing, sitting = false, true
        hunt.fatigueResting = false
        hunt.lyingDown = false
        if line ~= "You must stand up first!" then hunt.confirmPosition("sit") end
        if hunt.lastAction == "sit" and line ~= "You must stand up first!" then releaseActionDelay() end
    elseif line == "You stand up." or line == "You are already standing!" then
        hunt.confirmPosition("stand")
        standing, sitting = true, false
        hunt.fatigueResting = false
        hunt.lyingDown, hunt.knockedDown = false, false
        if hunt.lastAction == "stand" then releaseActionDelay() end
    elseif line == "Target is not injured." and hunt.lastAction == "treat"
        and (hunt.treating or hunt.treatingWithGroup) then
        local data = vitals()
        hunt.noTreatInjuryHP = tonumber(data.hp)
        releaseActionDelay()
    elseif line == "Target must be sitting or lying upon the ground to be healed."
        and hunt.lastAction == "treat" and (hunt.treating or hunt.treatingWithGroup) then
        sitting, standing, hunt.lyingDown = false, true, false
        releaseActionDelay()
    elseif line:match("^Whoa!%s+You attempt to step back and almost trip!$") and hunt.rangeReply then
        hunt.rangeReply, hunt.yardCombat = nil, nil
        hunt.rankRecovery = hunt.targetIdentity and { identity = hunt.targetIdentity, pending = "tac" } or nil
        releaseRankDelay()
    elseif line == "You stumble and fall down!" or line == "You trip while attempting to step back!" then
        hunt.postureReply = nil
        standing, sitting, hunt.lyingDown, hunt.knockedDown = false, false, true, true
        hunt.rankRecovery, hunt.rangeCommand, hunt.rangeReply = nil, nil, nil
        if hunt.lastAction == "chase" and hunt.inSpiralingTunnel() and roomId() == hunt.room then
            hunt.rejectChaseExit(now, true)
        elseif hunt.lastAction == "walk" and hunt.pendingDirection and hunt.pendingDirection.checkRoom
            and hunt.pendingDirection.room == hunt.room and roomId() == hunt.room then
            -- We slipped before leaving. The attempted direction is still a valid exit.
            hunt.pendingDirection, hunt.scoutScan = nil, nil
            hunt.needsLook, hunt.lookAfter = true, now
            releaseActionDelay()
        elseif hunt.lastAction == "range" then
            if hunt.yardCombat and hunt.yardCombat.kind == "range" then hunt.yardCombat = nil end
            releaseRankDelay()
        end
    elseif line == "You lie down." or line == "You settle in to rest." or line == "You are already resting!"
        or line == "You are lying down." or line == "You fall back and lie down." then
        standing, sitting, hunt.lyingDown = false, false, true
    elseif line == "You lose consciousness." or line == "You pass out from blood loss." then
        hunt.knockedDown = false
    elseif line == "You are startled out of your rest!" then
        refreshTarget()
    elseif line == "You're too close." then
        if hunt.target then hunt.rangeCommand = "advance 1" end
    elseif line:match("^You retreat %d+ UDs? to the rear!") or line:match("^You advance another %d+ UDs?!") then
        if hunt.rangeReply then
            hunt.rangeReply = nil
            releaseActionDelay(0.25)
        end
        if hunt.yardCombat and hunt.yardCombat.kind == "range" then
            hunt.yardCombat, hunt.yardCombatMissed = nil, nil
            releaseActionDelay(0.25)
        elseif hunt.lastAction == "range" and hunt.rankRecovery then
            releaseRankDelay()
        end
        hunt.rankRecovery = nil
    elseif line == "I don't see what you are referring to."
        or (line == "This power only works against undead." and hunt.lastAction == "turn") then
        if line == "I don't see what you are referring to." and hunt.rejectChaseExit(now, true) then return end
        -- A fresh room view can select a new mob before the old command fails.
        local request = hunt.combatRequest
        if (hunt.lastAction == "attack" or hunt.lastAction == "range" or hunt.lastAction == "turn")
            and request and request.awaiting and hunt.target and request.identity == hunt.targetIdentity then
            request.awaiting = false
            hunt.yardCombat, hunt.rangeReply, hunt.attackReply = nil, nil, nil
            if hunt.grindTurning and line == "This power only works against undead." then
                hunt.notTurnable[hunt.targetDescription] = true
            end
            hunt.rejectedTargets[hunt.target] = getEpoch() + settings.targetRetryDelay
            refreshTarget()
            releaseActionDelay()
        end
    elseif line:match("^You pick up ") then
        local picked = line:match("^You pick up (.+)%.$")
        if picked and not hunt.grindTurning then removeGroundItem(picked) end
    elseif line:match("^The .+ turns to dust%.$") then
        if hunt.grindTurning then
            local attempt = hunt.grindStrip
            local name = line:match("^The (.+) turns to dust%.$"):lower():gsub("^%d+%a+%s+", "")
            if not attempt or not attempt.confirmed or attempt.name ~= name then return end
            local corpses = hunt.skeletonCorpses[name] or {}
            for slot, corpse in ipairs(corpses) do
                if corpse == attempt then table.remove(corpses, slot); break end
            end
            hunt.grindStrip = nil
            if hunt.grindAction and hunt.grindAction.kind == "strip" then hunt.grindAction = nil end
        else
            local name = normalized(line:match("^The (.+) turns to dust%.$")):gsub("^%d+%a+ ", "")
            local stripped = hunt.strippedCorpses[name] or 0
            if stripped > 0 then hunt.strippedCorpses[name] = stripped - 1 end
            if name == "wild snarling beast" or name == "snarling wild beast" then rememberSnarlingCorpses() end
            if hunt.lastAction == "strip" or (hunt.crystalCavern(hunt.roomTitle, hunt.room) and not hunt.skipAreaMob(name, false, true)) then
                if hunt.verifyBodies() then
                    for selector, body in pairs(hunt.bodySlots) do
                        if body.name == name then hunt.stripTried[selector] = nil end
                    end
                else
                    hunt.stripTried = {}
                end
            elseif stripped == 0 or not (hunt.stripEnabled or hunt.lootEnabled) then
                return
            end
        end
        refreshTarget()
        if hunt.lastAction == "strip" then releaseActionDelay() end
    elseif (line:match("^[%a%d].+ just %a+ in .+!$")
        and not line:match("^An? mercenary instructor just "))
        or line:match("^An? .+ enters, following .+%.$")
        or line:match("^An? .+ leaps from the shadows!")
        or (not hunt.target and hunt.roomClear and (line:match("^The .+ at you!$")
            or line:match("^Your .+ takes %d+ points? of .+ damage!$"))) then
        hunt.wanderRank = nil
        if hunt.inSpiralingTunnel() and hunt.livingMobCount == 0 and not hunt.readingRoom then
            local name, side, distance = line:lower():match("^an? (.-) just wandered in (.-) at (%d+) uds?!$")
            local direction = side == "behind you" and "retreat"
                or (side == "in front of you" or side == "front of you") and "advance"
            if direction and tonumber(distance) > 0 and monsterKeywords[name] then
                hunt.wanderRank = { name = name, direction = direction, expires = now + 5 }
            end
        end
        hunt.rejectedTargets = {}
        refreshTarget()
    end

    scanLoot(line)
    if not hunt.readingRoom then return end
    local list = line:match("^You see (the %d+%a+ .+)$")
    if list then
        hunt.mobList = hunt.mobList and hunt.mobList:gsub("%.$", "") .. ", " .. list or list
    elseif hunt.mobList and hunt.mobList:sub(-1) ~= "." then
        if #hunt.mobList + #line <= 4096 then
            hunt.mobList = hunt.mobList .. " " .. line
        else
            hunt.unparsedMobList = true
        end
    end
end

function hunt.stop(reason)
    if not hunt.running then return end
    hunt.packSession = nil
    hunt.pickupRequest, hunt.scoutScan = nil, nil
    hunt.sampleSession(getEpoch(), true)
    if hunt.session then hunt.session.ended = getEpoch() end
    hunt.stopReason = reason or "Stopped"
    hunt.running = false
    hunt.grindTurning = false
    hunt.sharedRoom, hunt.shareAll = nil, false
    if hunt.timer then killTimer(hunt.timer) end
    hunt.timer = nil
    if packaged and packaged.name == "TheHunt" then
        hunt.practiceStyle = nil
        syncWset()
    end
    for _, name in ipairs(hunt.paused) do enableTrigger(name) end
    hunt.paused = {}
    setTarget(nil)
    message(reason or "Stopped.")
end

local function lookRoom(now)
    hunt.peerRefresh = nil
    hunt.needsLook, hunt.roomClear, hunt.lookDeadline = false, false, now + settings.roomReplyTimeout
    issue("look", 1, "look")
end

function hunt.pickupStripCoins()
    if hunt.peerRefresh or not (hunt.coinsEnabled and hunt.confirmedStripLoot and hunt.loot.coin) then return false end
    hunt.confirmedStripLoot, hunt.loot.coin, hunt.pickupTried.coin = nil, nil, true
    sendGroundPickup("coin", "coin")
    return true
end

local function stripCorpse()
    local corpse, expected = hunt.corpse
    if hunt.inspectBodies or hunt.verifyBodies() then
        local body = hunt.inspectBodies and hunt.inspectBodies[1]
        if not body or body.selector ~= corpse or hunt.needsLook then
            hunt.corpse, hunt.inspectBodies, hunt.needsLook = nil, nil, true
            return
        end
        if not body.confirmed then
            body.deadline = getEpoch() + settings.roomReplyTimeout
            issue("look at " .. corpse, settings.actionReplyDelay, "inspect body")
            return
        end
        expected, hunt.inspectBodies = body.name, nil
    end
    hunt.corpse = nil
    if hunt.grindTurning then
        local attempt = hunt.grindCorpse
        hunt.skeletonCorpses[attempt.name][attempt.slot] = attempt
        hunt.grindStrip, hunt.grindCorpse = attempt, nil
    else
        hunt.stripTried[corpse] = true
        hunt.confirmedStripLoot = nil
        if hunt.itemLootActive() and (hunt.nestsLootContainers() or hunt.inOrkLair(hunt.room)
            or corpse == "ork" or corpse:match(" ork$")) then
            local present = {}
            for _, item in ipairs(hunt.groundContainers) do present[item.keyword] = true end
            hunt.freshOrkDrops = { onGround = present,
                rogueLoot = hunt.isOakRoom(hunt.roomTitle) and (corpse == "rogue" or corpse:match("^%d+%a+ rogue$"))
                    and {} or nil }
        end
    end
    issue("strip " .. corpse, 5.25, "strip", corpse)
    if hunt.stripReply then hunt.stripReply.expected = expected end
    hunt.needsLook = true
end

function hunt.deferPacking()
    if hunt.gearInventoryFull or (hunt.lootInventoryCount or 0) >= settings.lootSlotLimit then return false end
    return (hunt.target and not hunt.roomClear)
        or (hunt.crystalCavern(hunt.roomTitle, hunt.room) and next(hunt.loot) ~= nil)
end

local function lootOrkContainer(now, beforeLook)
    if not hunt.itemLootActive() then return false end
    local work = hunt.containerWork
    local packing = hunt.lairPacking()
    if hunt.gearInventoryFull and (not work or work.stage == "get") then
        if (work or hunt.orkContainers[1]) and not hunt.lootSwap
            and (hunt.slotEstimate or not hunt.slotReportAt
                or (hunt.room ~= hunt.slotReportRoom and now - hunt.slotReportAt >= settings.lootSlotRecheck)) then
            hunt.lootInventoryCount, hunt.gearInventoryFull = nil, false
            return hunt.checkLootCapacity(now)
        end
        return false
    end
    if not work and beforeLook and hunt.freshOrkDrops and not hunt.freshOrkDrops.checked then
        local fresh = hunt.freshOrkDrops
        local drop = hunt.orkContainers[1]
        if drop and drop.fromStrip and not fresh.onGround[drop.keyword] then
            table.remove(hunt.orkContainers, 1)
            drop.stage, drop.count, drop.matches, drop.coinTakes = "get", 0, 0, 0
            if packing then drop.lair = true
            elseif drop.nest then drop.previous = hunt.oakContainer end
            drop.groundSelector = drop.keyword
            work, hunt.containerWork = drop, drop
            fresh.checked = true
        end
    end
    while not work and not beforeLook and #hunt.orkContainers > 0 do
        local drop = table.remove(hunt.orkContainers, 1)
        local index
        local count, matches = 0, 0
        for _, item in ipairs(hunt.groundContainers) do
            if item.keyword == drop.keyword then
                count = count + 1
                if item.name == drop.name and not item.ignored then
                    index, matches = index or count, matches + 1
                end
            end
        end
        if hunt.refusedPickups[drop.name] ~= 2 and (matches == 1 or (drop.nest and matches > 0)) then
            drop.stage, drop.count, drop.matches, drop.coinTakes = "get", 0, 0, 0
            if packing then drop.lair = true
            elseif drop.nest then drop.previous = hunt.oakContainer end
            drop.groundSelector = index == 1 and drop.keyword or index .. " " .. drop.keyword
            work, hunt.containerWork = drop, drop
        end
    end
    if not work then return false end

    local stage = work.stage
    -- Keep the bag in hand. Rebuild all ordinals after combat, even when
    -- more than one container dropped or another pickup changed the order.
    if hunt.deferPacking() and not work.waiting and (work.stowDagger
        or work.lair and not work.lairAdopt and stage ~= "get" and stage ~= "coins") then
        if #hunt.savedBags < 24 then
            hunt.savedBags[#hunt.savedBags + 1] = { name = work.name, keyword = work.keyword,
                nest = work.nest, lair = work.lair, pickedState = work.pickedState, stage = "inventory",
                stowDagger = work.stowDagger, fromStrip = work.fromStrip,
                rogueLoot = work.rogueLoot, coinTakes = work.coinTakes or 0 }
        end
        if packing then packing.scanned, packing.inventory = nil, nil end
        hunt.containerWork = nil
        return false
    end
    -- Yield between confirmed operations when another mob arrives. The
    -- deferred inventory scan will rebuild selectors before any later put.
    if hunt.deferPacking() and not work.waiting and (work.packItem or work.lairProbe
        or work.lairRotate or stage == "inspect bag" or work.lairAdopt and stage == "inventory") then
        if packing then packing.scanned = nil end
        hunt.containerWork = nil
        return false
    end
    local command
    if hunt.breakBagsEnabled and (work.packItem or work.lairRotate or work.lairProbe or work.lairAdopt
        or work.stage == "inspect bag") then
        hunt.containerWork = nil
        return false
    end
    if stage == "break" and not hunt.breakBagsEnabled then
        if work.lair then hunt.finishOakContainer(work) else hunt.containerWork = nil end
        return false
    end
    if stage == "get" and hunt.checkLootCapacity(now) then return true end
    if stage == "get" then command = "get " .. work.groundSelector
    elseif stage == "inventory" then
        work.slots = 0
        work.carriedWeight, work.invalidReport = nil, nil
        work.moneySummary, work.unverifiedSlot, work.equippedRow = nil, nil, nil
        if work.nest then
            work.ordinals, work.matches, work.previousMatches = {}, 0, 0
            work.previousSelector, work.reading = nil, nil
        end
        if work.stowDagger or work.lairProbe or work.lairAdopt then
            work.daggers, work.daggerMatches, work.daggerInterleaved = 0, 0, nil
            work.readingCarried, work.daggerSelector = nil, nil
            if work.lairProbe then
                work.looseItems = {}
                work.count, work.sawEquipped = 0, nil
            end
        end
        if work.lair or work.lairProbe then
            work.packInventory, work.sawEquipped, work.readingCarried = {}, nil, nil
            if work.lair and packing and not packing.scanned and not work.rogueLoot then
                work.combinedProbe = true
                work.looseItems, work.count = {}, 0
            end
        end
        command = "inventory"
    elseif stage == "coins" then command = "get coin from " .. work.selector
    elseif stage == "inspect bag" then
        if packing.bagCounts then packing.bagCounts[work.name] = nil end
        command = "look in " .. work.selector
    elseif stage == "nest" then
        if work.lairRotate and work.daggerInterleaved then hunt.containerWork = nil; return false end
        if not work.previousSelector or not work.previous or not hunt.nestAllowed(work.previous.name, work.name) then
            hunt.finishOakContainer(work)
            return false
        end
        command = "put " .. work.previousSelector .. " in " .. work.selector
    elseif stage == "stow dagger" or stage == "pack item" then
        if work.daggerInterleaved then
            if work.packItem then packing.scanned, packing.inventory = nil, nil end
            hunt.finishOakContainer(work)
            return false
        end
        command = "put " .. work.daggerSelector .. " in " .. work.selector
    elseif stage == "discard" then
        local data = vitals()
        work.drop = work.drop or data.weapon_readied ~= false
        command = (work.drop and "drop " or "throw ") .. work.selector
        hunt.discardedContainers[work.name] = true
    elseif work.lairAdopt and work.daggerInterleaved then
        hunt.containerWork = nil
        return false
    else command = stage .. " " .. work.selector end
    work.waiting = now + settings.lootReplyTimeout
    sendLootCommand(command, "container loot", work.keyword)
    return true
end

-- Use one type-ahead slot only for a drop confirmed by our own strip.
-- Leave the server delay intact and wait for the ordinary pickup reply.
function hunt.queueStripPickup(now, data)
    local strip = hunt.stripWindow
    hunt.stripWindow = nil
    if now >= strip.untilAt or hunt.lastAction ~= "strip" or not hunt.lootEnabled or not hunt.stripEnabled
        or not hunt.inScope or hunt.peerRefresh or (not strip.tunnel and (not hunt.target or hunt.livingMobCount < 1))
        or hunt.roomObscured or hunt.unparsedMobList or hunt.hasPet or hunt.readingRoom or hunt.lookDeadline
        or hunt.pendingDirection or hunt.scoutScan or hunt.lowHealthRetreat or hunt.heartRecovery or hunt.crowdEscape
        or hunt.knockedDown or hunt.lyingDown or sitting or tonumber(data.position) ~= 0
        or hunt.postureReply or hunt.treatReply or hunt.recovering or hunt.refreshInventory
        or hunt.pickupRequest or hunt.containerWork or hunt.lootSwap or hunt.daylightShield
        or now < hunt.lootReadyAt then return end
    local occupied, groupmates, healer = roomOccupied()
    if occupied or (hunt.walk and ((hunt.monLimitEnabled and hunt.livingMobCount > hunt.monLimit)
        or (hunt.livingMobCount >= settings.crowdRetreatAt and hunt.groupCrowdApplies(groupmates, healer)))) then return end

    if strip.tunnel then
        -- The body often turns to dust before the delay. Only queue coins
        -- from this strip. Leave equipment and nesting to the next room view.
        if hunt.inSpiralingTunnel() and hunt.pickupStripCoins() then
            hunt.pickupRequest.deadline = math.max(hunt.textReadyAt, hunt.gmcpReadyAt) + settings.lootReplyTimeout
        end
        return
    end

    -- Without a new room view, neither an old floor match nor a second
    -- matching drop can safely be assigned an ordinal.
    local function unique(name, word)
        for _, item in ipairs(hunt.groundGear) do
            if maySelectLoot(item, word) then return false end
        end
        local found = false
        for _, item in ipairs(strip.drops) do
            if maySelectLoot(item, word) then
                if found or item ~= name then return false end
                found = true
            end
        end
        return found
    end
    local space = hunt.itemLootActive() and not hunt.gearInventoryFull
        and hunt.lootInventoryCount and hunt.lootInventoryCount < settings.lootSlotLimit
    local fresh, drop = hunt.freshOrkDrops, hunt.orkContainers[1]
    if space and fresh and fresh.confirmed and not fresh.checked and drop and drop.fromStrip
        and not fresh.onGround[drop.keyword] and not hunt.ignoredContainerKeywords[drop.keyword]
        and not hunt.discardedContainers[drop.name] and not hunt.autoDroppedLoot[drop.name]
        and chooseLootWord(drop.name, drop.keyword) == drop.keyword and unique(drop.name, drop.keyword) then
        lootOrkContainer(now, true)
    elseif hunt.confirmedStripLoot then
        hunt.pickupStripCoins()
    elseif space then
        local best
        for _, name in ipairs(strip.drops) do
            local keyword = lootKeyword(name, true)
            if keyword and hunt.loot[keyword] == name and not containerInfo(name)
                and not hunt.autoDroppedLoot[name] and not hunt.ignoredContainerKeywords[keyword]
                and not name:match("%f[%a]quivers?%f[%A]") then
                local word, value = chooseLootWord(name, keyword), valueForLoot(name)
                local cost = value and value.cost or 0
                if word and unique(name, word) and (not best or cost > best.cost) then
                    best = { name = name, keyword = keyword, word = word, cost = cost }
                end
            end
        end
        if best then
            removeQueuedPickup(best.keyword)
            hunt.pickupTried[best.keyword] = true
            sendGroundPickup(best.word, best.keyword, best.name)
        end
    end
    local deadline = math.max(hunt.textReadyAt, hunt.gmcpReadyAt) + settings.lootReplyTimeout
    if hunt.pickupRequest then hunt.pickupRequest.deadline = deadline end
    if hunt.containerWork and hunt.containerWork.waiting then hunt.containerWork.waiting = deadline end
end

-- The ledger lives in Core so the seller can use it after the hunt or
-- client has stopped. Only this session's confirmed pickups can be stowed.
function hunt.beginBackpacks()
    hunt.packSession = nil
    if not hunt.backpackEnabled or hunt.grindTurning then return end
    local api = DGCore and DGCore.modules and DGCore.modules.huntPacks
    local book = api and api.load(hunt.character)
    if not book or not book.beginRun or not book:beginCheck() then
        return message("Cannot save backpack history. Check DGCore and run dgcore update.")
    end
    hunt.packSession = {api=api, book=book, initial={}, picked={}, bags={}, checked=0, tried={}, rows={}, phase="start"}
end

function hunt.pauseBackpacks(reason)
    hunt.packSession = nil
    message(reason .. " Hunting continues without backpack storage.")
end

function hunt.packRequest(s, command, phase, job)
    s.phase, s.job, s.deadline = phase, job, getEpoch()+6
    hunt.sendingLoot = true
    issue(command,0.25,"backpack")
    hunt.sendingLoot = nil
    return true
end

function hunt.backpackStep(now)
    local s = hunt.packSession
    if not s or s.phase=="ready" then return false end
    if hunt.lowHealthRetreat or hunt.heartRecovery or (tonumber(vitals().hp) or 0)<=50 then
        if s.deadline then hunt.pauseBackpacks("Recovery interrupted the backpack check.") end
        return false
    end
    if s.deadline then
        if now<s.deadline then return true end
        hunt.pauseBackpacks("Backpack reply timed out.")
        return false
    end
    if hunt.containerWork or hunt.pickupRequest or hunt.lootSwap or hunt.postureReply or hunt.treatReply
        or hunt.stripReply or hunt.scoutScan or hunt.lookDeadline or hunt.lowHealthRetreat
        or hunt.heartRecovery then return false end
    local refresh = DGHUD and DGHUD.controller and DGHUD.controller.quiet_refresh
    if type(refresh)=="table" and (refresh.active or (refresh.pack and refresh.pack.request)) then
        s.waitSince = s.waitSince or now
        if now-s.waitSince >= 8 then hunt.pauseBackpacks("Backpack check delayed by HUD."); return false end
        return true
    end
    s.waitSince = nil
    if s.phase=="start" then return hunt.packRequest(s,"inventory","inventory") end
    local job = table.remove(s.todo,1)
    if job then return hunt.packRequest(s,"look in "..job.selector,"inspect",job) end
    s.book = s.api.load(hunt.character)
    if not s.book or not s.book:beginRun(s.rows,s.bags) then
        hunt.pauseBackpacks("Check all backpacks are open and carried, then restart.")
    else
        s.phase = "ready"
        message("Saved "..s.checked.." starting backpacks and inventory for "..hunt.character..".")
    end
    return false
end

function hunt.observeBackpacks(line)
    local s = hunt.packSession
    local lower = line:lower()
    local api = s.api
    if s.phase=="inventory" then
        if lower=="items equipped:" or lower=="items carried:" then
            if s.carried or (s.sawEquipped and lower=="items equipped:") then
                return hunt.pauseBackpacks("Overlapping inventory reports.")
            end
            s.carried = lower=="items carried:"
            s.sawEquipped = s.sawEquipped or not s.carried
        elseif lower:match("^your inventory totals ") then
            if not hunt.validLootReport(s,lower,s.carried) then
                return hunt.pauseBackpacks("Incomplete starting inventory.")
            end
            s.todo, s.deadline, s.phase = api.list(s.rows), nil, "next"
            s.total = #s.todo
        elseif s.sawEquipped or s.carried then
            if not s.carried then hunt.observeEquippedReport(s, lower) end
            local label,weight = lower:match("^(.-)%s+%[([%d%.]+)%s+lbs?%]")
            if label and tonumber(weight) then
                local name = api.clean(label)
                s.initial[name] = true
                s.rows[#s.rows+1] = {name=name, carried=s.carried, state=select(3,containerInfo(label)),
                    quantity=tonumber(label:match("^(%d+)%s+")) or 1}
                if s.carried then s.carriedWeight = (s.carriedWeight or 0) + tonumber(weight) end
            elseif lower:find("lb",1,true) then return hunt.pauseBackpacks("Unreadable starting inventory.") end
        end
    elseif s.phase=="inspect" then
        local contents = api.contents(s.job,line)
        if contents~=nil then
            if not contents then return hunt.pauseBackpacks("Could not verify the starting backpack.") end
            s.job.items = contents
            s.bags[s.job.selector] = s.job
            s.checked = s.checked+1
            s.job, s.deadline, s.phase = nil, nil, "next"
        end
    elseif s.phase=="put" then
        local ok = s.book:transfer(s.job,line,false)
        if ok==false then return hunt.pauseBackpacks("Backpack deposit could not be verified or saved.") end
        if ok or lower:match("^sorry, but ") or lower:match("^i don't see ") or lower:match("^you can't ")
            or lower:match("^it's too small") or lower:match("^it's closed") or lower:match("^that's too large")
            or lower:match("^that won't fit") or lower:match("^you have no ") then
            if ok then
                s.bags[s.job.selector].items[s.job.item] = 1
                s.picked[s.job.item] = nil
                if hunt.lairLoot then
                    local p = hunt.lairLoot
                    p.scanned, p.inventory, p.active, p.itemCount = nil, nil, nil, nil
                    if p.bagCounts then p.bagCounts[s.job.item] = nil end
                end
            end
            s.job, s.deadline, s.phase = nil, nil, "ready"
        end
    elseif s.phase=="ready" then
        local lost = lower:match("^you place (.-) within ") or lower:match("^you drop (.+)%.$")
            or lower:match("^you throw (.-) which ") or lower:match("^you ready (.+)%.$")
        if lost then s.picked[api.clean(lost)] = nil end
        local removed, outer = lower:match("^you remove (.-) from your (.+)%.$")
        if removed and (api.keyword and api.keyword(outer) or outer:match("backpack$")) then
            s.initial[api.clean(removed)] = true
        end
    end
end

function hunt.packPickup(label,word)
    local s = hunt.packSession
    if not s or s.phase~="ready" then return end
    local name = s.api.clean(label)
    if not s.initial[name] and s.api.allowed(name) and not isFoodOrDrink(name) then
        s.picked[name] = word
    end
end

function hunt.packEligible(name)
    if not hunt.backpackEnabled or hunt.grindTurning then return true end
    local s = hunt.packSession
    if not s then return false end
    name = s.api.clean(name)
    if s.phase~="ready" or s.initial[name] or not s.picked[name] then return false end
    for _,bag in pairs(s.book.data) do
        if bag.base[name] or bag.loot[name] then return false end
    end
    return true
end

function hunt.storeBackpack(p)
    local s = hunt.packSession
    if not s or s.phase~="ready" or not next(s.picked) then return false end
    if hunt.lootSwap or hunt.pickupRequest or hunt.savedBags[1] or hunt.rogueStow then return false end
    local list, counts = s.api.list(p.inventory), {}
    for _,row in ipairs(p.inventory) do
        local name = s.api.clean(row.name)
        counts[name] = (counts[name] or 0)+row.quantity
    end
    for _,row in ipairs(p.inventory) do
        local name = s.api.clean(row.name)
        if row.carried and counts[name]==1 and s.picked[name] and not s.initial[name] and not row.backpack
            and row.state~="broken" and not (p.waterBarrels and p.waterBarrels[name]) then
            local selector
            if row.bag then
                selector = hunt.carriedContainerSelector(p.inventory,row.bag,row.state)
            else
                selector = hunt.lairPackSelector(p.inventory,{name=name,word=s.picked[name],picked=true})
            end
            if selector then
                for _,dest in ipairs(list) do
                    local key = dest.selector.."/"..name
                    local bag = s.bags[dest.selector]
                    if bag and bag.name==dest.name and bag.copies==dest.copies
                        and not s.tried[key] and s.book:canStore(dest.name,name) then
                        s.tried[key],dest.item = true,name
                        return hunt.packRequest(s,"put "..selector.." in "..dest.selector,"put",dest)
                    end
                end
            end
        end
    end
    return false
end

function hunt.packLairLoot(now)
    local packing = hunt.lairPacking()
    if not packing or hunt.containerWork or hunt.deferPacking() then return false end
    -- A verified free slot is enough for a ground get. Rebuild bag selectors
    -- after the pickup, when the inventory order can no longer change under us.
    if #hunt.orkContainers > 0 and hunt.lootInventoryCount and not hunt.slotEstimate and not hunt.gearInventoryFull then return false end
    if not packing.scanned or not packing.inventory then
        -- Do not open a hunt by scanning the pack instead of engaging a live target.
        if hunt.target and not packing.pending[1] and not packing.active and not hunt.gearInventoryFull then return false end
        packing.scanned = true
        hunt.containerWork = { nest = true, lairProbe = true, stage = "inventory" }
        return lootOrkContainer(now)
    end
    if #hunt.orkContainers > 0 and not hunt.gearInventoryFull then return false end
    hunt.containerWork = hunt.planPacking(packing)
    if not hunt.containerWork then return hunt.storeBackpack(packing) end
    return lootOrkContainer(now)
end

local function bestRoomLoot()
    local best
    for _, name in ipairs(hunt.groundGear) do
        local value = valueForLoot(name)
        local misses = hunt.lootMisses[name]
        if value and value.cost > 0 and not hunt.autoDroppedLoot[name] and not (misses and misses.exhausted) then
            local keyword = lootKeyword(name, true)
            local trackedContainer = hunt.nestsLootContainers() and containerKeywords[keyword]
            if containerKeywords[keyword] then
                for _, drop in ipairs(hunt.orkContainers) do
                    if drop.name == name then trackedContainer = true; break end
                end
            end
            if keyword and not trackedContainer and keyword ~= "coin" and not hunt.ignoredContainerKeywords[keyword]
                and not hunt.pickupTried[keyword] and (not best or value.cost > best.cost) then
                local word = chooseLootWord(name, keyword)
                if word then best = { name = name, keyword = keyword, word = word, cost = value.cost } end
            end
        end
    end
    return best
end

local function tryLootSwap(now, target)
    local swap = hunt.lootSwap
    if not swap then
        if hunt.swapTried then return false end
        hunt.swapTried = true
        hunt.lootSwap = { stage = "scan", room = hunt.room, items = {},
            target = target.name, deadline = now + settings.lootReplyTimeout }
        sendLootCommand("inventory", "loot inventory")
        return true
    end
    if swap.stage ~= "choose" or swap.room ~= hunt.room or swap.target ~= target.name
        or not numberedGroundSelector(target.word, target.name) then
        hunt.lootSwap, hunt.swapTarget = nil, nil
        return false
    end

    local candidates = {}
    for _, candidate in ipairs(swap.items) do
        local name = candidate.name
        local value = lootValues[name]
        if candidate.carried and hunt.packEligible(name) and not protectedDrop(name, value) and value.cost < target.cost then
            local bestWord
            for word in name:gmatch("[a-z][a-z0-9'-]*") do
                if #word >= 2 and not excludedLootWords[word] and (not bestWord or #word > #bestWord) then
                    local unique = true
                    for _, other in ipairs(swap.items) do
                        if other ~= candidate and (other.name == name or maySelectLoot(other.name, word)) then
                            unique = false
                            break
                        end
                    end
                    if unique then bestWord = word end
                end
            end
            if bestWord then
                local entry = { name = name, word = bestWord, cost = value.cost }
                if not candidates[1] or entry.cost < candidates[1].cost then table.insert(candidates, 1, entry)
                else candidates[#candidates + 1] = entry end
            end
        end
    end
    local needed = (swap.count or #swap.items) + 1 - settings.lootSlotLimit
    if needed <= 0 then hunt.lootSwap = nil; return false end
    if #candidates < needed then
        hunt.lootSwap = nil
        message("Keeping one inventory slot free. No eligible trade-up.")
        return false
    end
    local cheapest = candidates[1]
    swap.stage, swap.selected, swap.deadline = "drop", cheapest, now + settings.lootReplyTimeout
    message("Dropping " .. cheapest.name .. " (" .. cheapest.cost .. ") for " .. target.name .. " (" .. target.cost .. ").")
    sendLootCommand("drop " .. cheapest.word, "loot drop")
    return true
end

local function lootNext(now, stripFirst)
    if not stripFirst and hunt.containerWork and lootOrkContainer(now) then return true end
    if hunt.stripEnabled and hunt.corpse and (not hunt.lootEnabled or (not next(hunt.loot) and not hunt.orkContainers[1]
        and not (hunt.itemLootActive() and bestRoomLoot()))) then
        stripCorpse()
        return true
    end
    if stripFirst and hunt.containerWork and lootOrkContainer(now) then return true end
    if not hunt.lootEnabled then return false end

    local function pick(keyword, item, word)
        local queued = item or hunt.loot[keyword]
        if not queued then return false end
        if type(queued) == "string" and isFoodOrDrink(queued) then removeQueuedPickup(keyword); return false end
        if keyword ~= "coin" then
            if not hunt.itemLootActive() then return false end
            if hunt.checkLootCapacity(now) then return true end
            if hunt.gearInventoryFull then return false end
        end
        removeQueuedPickup(keyword)
        local name = type(queued) == "string" and queued or nil
        word = word or (name and chooseLootWord(name, keyword)) or (not name and keyword)
        if not word then return false end
        local selector = name and numberedGroundSelector(word, name) or (not name and word)
        if not selector then return false end
        hunt.pickupTried[keyword] = true
        sendGroundPickup(selector, keyword, name)
        return true
    end

    if pick("coin") then return true end
    if hunt.itemLootActive() then
        if hunt.orkContainers[1] and hunt.orkContainers[1].fromStrip and lootOrkContainer(now) then return true end
        if hunt.crystalCavern(hunt.roomTitle, hunt.room) and not hunt.gearInventoryFull then
            local best = bestRoomLoot()
            if best and pick(best.keyword, best.name, best.word) then return true end
            -- Newly stripped gear may not yet have a catalog value.
            for _, name in ipairs(hunt.groundGear) do
                local keyword = hunt.strippedItems[name] and lootKeyword(name, true)
                if keyword and hunt.loot[keyword] == name and pick(keyword) then return true end
            end
        end
        if hunt.savedBags[1] and not hunt.deferPacking() and not hunt.containerWork and not hunt.breakBagsEnabled then
            hunt.containerWork = table.remove(hunt.savedBags, 1)
            if lootOrkContainer(now) then return true end
        end
        if hunt.packLairLoot(now) then return true end
        local rogue = hunt.rogueStow
        if rogue then
            local keyword = groundLootKeyword(rogue.dagger)
            if pick(keyword, rogue.dagger) then return true end
            if not hunt.gearInventoryFull then hunt.rogueStow = nil end
        end
        if hunt.nestsLootContainers() and lootOrkContainer(now) then return true end
        local best = bestRoomLoot()
        if hunt.gearInventoryFull then
            if best and tryLootSwap(now, best) then return true end
        else
            if best and pick(best.keyword, best.name, best.word) then return true end
            if lootOrkContainer(now) then return true end
        end
    end
    for _, keyword in ipairs(pickupOrder) do
        if pick(keyword) then return true end
    end
    while #hunt.lootOrder > 0 do
        local keyword = hunt.lootOrder[1]
        if pick(keyword) then return true end
        if hunt.lootOrder[1] == keyword then table.remove(hunt.lootOrder, 1) end
    end
    if hunt.checkLoot then
        hunt.checkLoot = false
        lookRoom(now)
        return true
    end
    if hunt.stripEnabled and hunt.corpse then stripCorpse(); return true end
    hunt.collectDrops = false
    return false
end

local function grindLootNext(now)
    if hunt.pendingCoinPickup then
        if now < hunt.pendingCoinPickup then return true end
        hunt.pendingCoinPickup, hunt.groundCoins = nil, {}
    end
    local pendingGear = hunt.pendingGearPickup
    if pendingGear then
        if now < pendingGear.deadline then return true end
        hunt.skippedGear[pendingGear.name], hunt.pendingGearPickup = true, nil
    end
    if hunt.grindStripEnabled and hunt.corpse then stripCorpse(); return true end
    if hunt.grindCoinsEnabled and hunt.skeletonRoom then
        for index, coin in ipairs(hunt.groundCoins) do
            if not hunt.gearInventoryFull or coin:match("^silver coins?$") then
                local selector = index == 1 and "coin" or index .. " coin"
                hunt.pendingCoinPickup = now + 3
                issue("get " .. selector, 1.25, "coin pickup")
                return true
            end
        end
    end

    if not hunt.grindItemsEnabled or hunt.gearInventoryFull then return false end
    for _, name in ipairs(grindGearOrder) do
        local keyword = groundLootKeyword(name)
        if not hunt.skippedGear[name] then
            local selector = keyword and numberedGroundSelector(keyword, name)
            if selector then
                hunt.pendingGearPickup = { name = name, deadline = now + 4, keyword = keyword, selector = selector }
                issue("get " .. selector, 1.25, "gear pickup")
                return true
            end
        end
    end
    return false
end

local ensureRighteousGlobe

local function move(direction, kind, scoutPassingThrough)
    if not hunt.walk and not (kind == "escape" and hunt.lowHealthRetreat and not hunt.lowHealthRetreat.monLimit) then return end
    -- A queued scout or chase can outlive the view that supplied its exits.
    local southChase = kind == "chase" and hunt.pursuit and hunt.pursuit.cavernSouth and hunt.pursuit.departed
        and hunt.room == 10656 and roomId() == 10656 and hunt.southExit
    if not southChase and (hunt.blockedExit(hunt.room, direction) or hunt.blockedExit(roomId(), direction)) then
        hunt.pursuit, hunt.scoutScan, hunt.pendingDirection = nil, nil, nil
        hunt.needsLook, hunt.lookAfter = true, getEpoch() + 0.25
        return
    end
    hunt.pendingDirection, hunt.exits = { direction = direction, room = hunt.room, checkRoom = true,
        scoutPassingThrough = scoutPassingThrough }, {}
    hunt.roomClear = false
    issue(direction, 2, kind)
end

local function chaseNext()
    local party = currentParty()
    if (party and party.leader) or seatedGroupmate() then return end
    local pursuit = hunt.pursuit
    if not pursuit or pursuit.departed or pursuit.origin ~= hunt.room or hunt.unparsedMobList or hunt.roomObscured then return end
    if hunt.nightScoutPaused then hunt.pursuit = nil; return end
    if hunt.skippedChaseExits[pursuit.direction] then hunt.pursuit = nil; return end
    if hunt.oakPatrol and hunt.oakDirection(pursuit.direction) ~= pursuit.direction then
        hunt.pursuit = nil
        return
    end

    local choices = hunt.exits
    if pursuit.cavernSouth and hunt.southExit then choices = { "south" } end
    for _, direction in ipairs(choices) do
        if direction == pursuit.direction and not (hunt.loopExits[hunt.room] or {})[direction] then
            if sitting == true or hunt.lyingDown then
                issue("stand", 2, "stand")
                return true
            end
            if ensureRighteousGlobe() then return true end
            local now = getEpoch()
            local scan = hunt.scoutScan
            if not scan or scan.pursuit ~= pursuit then
                local destination = hunt.oakPatrol and hunt.oakNeighbors(hunt.room)[direction]
                hunt.startScout({ { direction = direction, destination = destination } }, now, nil, pursuit)
                return true
            end
            if not scan.complete then return true end
            hunt.scoutScan = nil
            local exit = scan.exits[1]
            if scan.discard or now > scan.deadline or not exit.exitCount
                or ((pursuit.retried or pursuit.cavernSouth) and not exit.pursuedPresent) then
                hunt.pursuit = nil
                hunt.skippedChaseExits[direction] = true
                if exit.occupied then message("Chase skipped. Another player is " .. direction .. ".") end
                return
            end
            pursuit.departed = true
            hunt.needsLook, hunt.lookAfter = true, 0
            move(direction, "chase")
            return true
        end
    end
    hunt.pursuit = nil
end

function hunt.returnFromChase(now)
    local trail = hunt.chaseReturns
    local route = trail[#trail]
    if not route or not hunt.roomClear or hunt.needsLook or route.from ~= hunt.room then return false end
    local party = currentParty()
    if hunt.nightScoutPaused or (party and party.leader) or seatedGroupmate() then return false end
    local destination = route.room
    local neighbors = hunt.oakPatrol and hunt.oakNeighbors(hunt.room) or hunt.scoutPatrol.links[hunt.room]
    local direction = route.direction
    if neighbors and neighbors[direction] and neighbors[direction] ~= destination then
        table.remove(trail)
        return false
    end
    local visible = false
    for _, exit in ipairs(hunt.exits) do if exit == direction then visible = true; break end end
    if not visible or (hunt.loopExits[hunt.room] or {})[direction] then table.remove(trail); return false end
    local scan = hunt.scoutScan
    if not scan or scan.pursuit ~= route then
        hunt.startScout({ { direction = direction, destination = destination } }, now, nil, route)
        return true
    end
    if not scan.complete then return true end
    hunt.scoutScan = nil
    local exit = scan.exits[1]
    if scan.discard or now > scan.deadline or not exit.exitCount
        or (route.moreMobs and #trail == 1 and not exit.pursuedPresent) then
        hunt.chaseReturns = {}
        return false
    end
    if sitting == true or hunt.lyingDown then issue("stand", 2, "stand"); return true end
    table.remove(trail)
    move(direction, "return from chase")
    return true
end

function hunt.returnToCavern(now)
    local trip = hunt.cavernReturn
    if not trip then return false end
    local party = currentParty()
    if (party and party.leader) or seatedGroupmate() or hunt.readingRoom or hunt.needsLook then return true end
    if trip.retryAt and now < trip.retryAt then return true end
    if hunt.exits[1] ~= "north" then
        trip.retryAt = now + settings.scoutRetryDelay
        lookRoom(now)
    elseif sitting == true or hunt.lyingDown then
        issue("stand", 2, "stand")
    else
        move("north", "return from chase")
    end
    return true
end

local function walkNext(occupied)
    if not hunt.walk or (not occupied and not hunt.roomClear and not hunt.walkPastBlocked
        and not hunt.scoutPassingThrough) or #hunt.exits == 0 then return end
    local party = currentParty()
    if (party and party.leader) or seatedGroupmate() then return end
    local function walk(direction, prepareGlobe)
        if sitting == true or hunt.lyingDown then
            issue("stand", 2, "stand")
        elseif occupied or not prepareGlobe or not ensureRighteousGlobe() then
            move(direction, "walk")
        end
    end
    if hunt.scoutEnabled and not hunt.nightScoutPaused and hunt.patrolContains(hunt.roomTitle, hunt.room) then
        if sitting == true or hunt.lyingDown then
            issue("stand", 2, "stand")
        elseif occupied or not ensureRighteousGlobe() then
            local direction, passingThrough = hunt.scoutDirection(getEpoch())
            if direction then
                hunt.scoutScan = nil
                move(direction, "walk", passingThrough)
            end
        end
        return
    end
    if hunt.oakPatrol then
        local direction = hunt.oakDirection(nil, hunt.skippedChaseExits)
        if direction then walk(direction, true) end
        return
    end
    if hunt.inMercenaryYard() and hunt.room and hunt.room >= 10811 and hunt.room <= 10820 then
        local direction = hunt.yardWalkDirection(hunt.skippedChaseExits)
        if direction and not (hunt.loopExits[hunt.room] or {})[direction] then
            walk(direction, false)
        elseif hunt.yardBlockedExits then
            hunt.yardBlockedExits = nil
            hunt.readyAt = getEpoch() + 0.5
        end
        return
    end
    local choices = {}
    local back, fallback = opposites[hunt.lastDirection], nil
    local loops = hunt.loopExits[hunt.room] or {}
    for _, direction in ipairs(hunt.exits) do
        if not loops[direction] and not hunt.skippedChaseExits[direction] then
            if direction == back then fallback = direction else choices[#choices + 1] = direction end
        end
    end
    local direction = #choices > 0 and choices[math.random(#choices)] or fallback
    if direction then walk(direction, true) end
end

function hunt.tryLairDoor()
    local room, area = hunt.room, hunt.oakPatrol
    if not area or area.kind ~= "lair" or not hunt.walk or hunt.pendingDirection or not hunt.lairDoorOpen
        or not hunt.lairInnerDoor(room) then return false end
    local party = currentParty()
    if (party and party.leader) or seatedGroupmate() then return false end
    local destination = hunt.lairInnerDoor(room)
    if room ~= 7958 and area.visits[destination] and area.sequence - area.visits[destination] < 7 then return false end
    area.doorRetryAt = area.doorRetryAt or {}
    if getEpoch() < (area.doorRetryAt[room] or 0) then return false end
    if sitting == true or hunt.lyingDown then
        issue("stand", 2, "stand")
    elseif not ensureRighteousGlobe() then
        area.doorRetryAt[room] = getEpoch() + 12
        move("go door", "walk")
    end
    return true
end

local function backOutOfCrowd()
    if not hunt.crowdEscape then
        hunt.crowdEscape = true
        hunt.pursuit = nil
        message(hunt.livingMobCount .. " living mobs and no group healer. Backing out or waiting for a safe exit.")
    end
    local party = currentParty()
    if (party and party.leader) or seatedGroupmate() then return end

    local back = opposites[hunt.lastDirection]
    local escape
    for _, direction in ipairs(hunt.exits) do
        if not hunt.escapeTried[direction] and not (hunt.loopExits[hunt.room] or {})[direction] then
            escape = escape or direction
            if direction == back then escape = direction; break end
        end
    end
    if not escape then return end
    if sitting == true or hunt.lyingDown then
        issue("stand", 2, "stand")
    else
        move(escape, "escape")
    end
end

local function requestCorridors(now)
    if now >= hunt.nextCorridorCheck then
        hunt.nextCorridorCheck = now + 30
        issue("info runespells", 2, "corridors")
        return true
    end
    return now < hunt.nextCorridorCheck - 20
end

local function runeSupply(name, state, now)
    if hunt.pendingRuneCast and now > hunt.pendingRuneCast.replyUntil then
        hunt.pendingRuneCast = nil
        invalidateRunes()
    end
    local stamp = state and state.runes_read_at
    if type(stamp) == "number" and stamp <= now and now - stamp < settings.runeRefreshInterval
        and stamp > (hunt.runeInvalidatedAt or 0)
        and stamp ~= hunt.runeHudStamp and state.character and normalized(state.character.name) == name
        and state.runes and type(state.runes.items) == "table" then
        hunt.runeHudStamp = stamp
        local counts = {}
        for _, item in ipairs(state.runes.items) do
            if type(item.name) == "string" and type(item.remaining) == "number" and item.remaining >= 0 then
                counts[runeKey(item.name)] = item.remaining
            end
        end
        if not hunt.runeReadAt or stamp > math.floor(hunt.runeReadAt) then
            saveRuneCounts(name, counts)
            hunt.runeReadAt = stamp
            hunt.runeCheckedAt = stamp
            hunt.runeFromHud = true
        end
    end
    local counts = hunt.runeCharacter == name and hunt.runeCounts or nil
    local fresh = counts and hunt.runeReadAt and now - hunt.runeReadAt < settings.runeRefreshInterval
    if now < (hunt.runeCheckUntil or 0) then return nil, true end
    local nearingMinimum = hunt.grindTurning and hunt.runeRefreshNeeded
        and now >= (hunt.runeCheckedAt or 0) + 20
    if fresh and not nearingMinimum then return counts end
    if now >= (hunt.nextRuneCheck or 0) then
        hunt.nextRuneCheck, hunt.runeCheckUntil = now + (nearingMinimum and 20 or settings.runeRefreshInterval), now + 3
        issue("info magick", 1, "runes")
        return nil, true
    end
    return fresh and counts or nil
end

local function requestSpellcastingLevel(now)
    if now >= hunt.nextSkillCheck then
        hunt.nextSkillCheck = now + 30
        issue("skill", 1, "skill")
        return true
    end
    return now < hunt.nextSkillCheck - 27
end

local function requestDragonStage(name, state, now)
    local _, race, path = characterIdentity(name, state)
    if race ~= "dragon" or path ~= "" then return false end
    if now >= hunt.nextDragonCheck then
        hunt.nextDragonCheck = now + 30
        issue("info", 1, "dragon stage")
        return true
    end
    return now < hunt.nextDragonCheck - 27
end

-- A cast request alone does not confirm that the protection is up.
ensureRighteousGlobe = function()
    if hunt.grindTurning then return false end
    local data, name = vitals()
    if not hunt.canTurn or data.weapon_readied ~= false then return false end
    local nameKey = normalized(name)
    local globe = hunt.righteousGlobe
    if not globe or globe.character ~= nameKey then
        globe = { character = nameKey }
        hunt.righteousGlobe = globe
    end
    if globe.active then return false end

    local now = getEpoch()
    if globe.pendingUntil then
        if now < globe.pendingUntil then return true end
        globe.pendingUntil = nil
        if hunt.pendingRuneCast and hunt.pendingRuneCast.kind == "globe" then hunt.pendingRuneCast = nil end
    end
    if globe.retryAt and now < globe.retryAt then return false end

    local state = characterHud(nameKey)
    local _, _, _, subclass = characterProfile(nameKey, state)
    if subclass == "" then
        if not preparedCorridors(nameKey, state) then return requestCorridors(now) end
        return false
    end
    if subclass ~= "cleric/heart" then return false end
    local level = spellcastingLevel(nameKey, state)
    if not level then return requestSpellcastingLevel(now) end
    local record = spellsByName["righteous globe"][1]
    if not level or level < record.level or (tonumber(data.fatigue) or 0) < record.cost then return false end
    local prepared = preparedCorridors(nameKey, state)
    if not prepared then return requestCorridors(now) end
    if characterDeity(nameKey, state) == "" then
        if now >= (hunt.nextReligionCheck or 0) then
            hunt.nextReligionCheck = now + 30
            issue("info religion", 1, "religion")
            return true
        end
        return false
    end
    if not spellEligibility(nameKey, state, level, prepared)(record) then return false end
    for _, item in ipairs(prepared) do
        local slot = validSlot(item.number)
        if slot and normalized(item.name) == record.name then
            local counts, waiting = runeSupply(nameKey, state, now)
            if waiting then return true end
            if not runesAvailable(record, counts) then return false end
            local delay = record.delay + 0.25
            globe.pendingUntil = now + delay + settings.globeReplyGrace
            globe.retryAt = globe.pendingUntil + settings.globeRetryDelay
            invokeSpell({ slot = slot, delay = delay, record = record }, name, "globe")
            return true
        end
    end
    return false
end

-- Inspect existing reports only. Debug must never send a command or spend a weave.
function hunt.dragonVigorStatus(name, data, now)
    local enabled, selected = hunt.vigorPreference(name)
    if not enabled then return "Off" end
    if now < (hunt.dragonVigorUntil or 0) then return "Waiting for pulses" end
    if data.weapon_readied ~= false then return data.weapon_readied and "Weapon readied" or "Weapon state unknown" end
    local state = characterHud(name)
    local level = spellcastingLevel(name, state)
    if not level then return "Check skill" end
    if level < 2 then return "Needs Spellcasting 2" end
    local slot
    for _, item in ipairs(preparedCorridors(name, state) or {}) do
        local n = validSlot(item.number)
        if n and (not selected or n == selected) and normalized(item.name) == "dragon vigor" then slot = n; break end
    end
    if not slot or hunt.vigorNeedsReport then return hunt.vigorLabel(name, selected) .. " - check info runespells" end
    local label = "Slot " .. slot .. " - "
    local counts = hunt.runeCharacter == name and hunt.runeCounts
    if not counts or now - (hunt.runeReadAt or 0) >= settings.runeRefreshInterval then return label .. "check info magick" end
    local supply = ("Dragon %d, Vigor %d"):format(counts.dragon or 0, counts.vigor or 0)
    if math.min(counts.dragon or 0, counts.vigor or 0) < settings.reserveWeaves then
        return label .. supply .. " (need " .. settings.reserveWeaves .. " each)"
    end
    if (tonumber(data.fatigue) or 0) <= hunt.dragonVigorCost() then return label .. "waiting for fatigue" end
    if now < (hunt.nextVigor or 0) then return label .. "cooldown" end
    return label .. supply
end

function hunt.dragonVigorCost()
    return (hunt.spellCosts or {})["dragon vigor"] or 3
end

local function recoverySpell(name, preferred, kind, now, fatigue, minimumWeaves, forAlly)
    local selected
    if kind == "vigor" and not forAlly and not hunt.grindTurning then
        local enabled
        enabled, selected = hunt.vigorPreference(name)
        if not enabled then return end
        if selected and hunt.vigorNeedsReport then return nil, requestCorridors(now) end
    end
    local state = characterHud(name)
    local level = spellcastingLevel(name, state)
    if not level then return nil, requestSpellcastingLevel(now) end
    if requestDragonStage(name, state, now) then return nil, true end
    local prepared = preparedCorridors(name, state)
    if not prepared then return nil, requestCorridors(now) end
    local counts, waiting = runeSupply(name, state, now)
    if waiting then return nil, true end
    if not counts then return end
    minimumWeaves = minimumWeaves or (hunt.grindTurning and kind == "vigor" and 1 or settings.reserveWeaves)
    local eligible = spellEligibility(name, state, level, prepared)
    local effect = kind == "heal" and 19 or 21
    local best, preferredSpell, nearMinimum, matched
    for _, item in ipairs(prepared) do
        local slot = validSlot(item.number)
        if slot and (not selected or slot == selected) then
            for _, record in ipairs(spellsByName[normalized(item.name)] or {}) do
                if (record.event == effect or record.secondaryEvent == effect) and not record.harmful and eligible(record) then
                    if selected then matched, hunt.vigorWarning = true, nil end
                    if hunt.grindTurning and kind == "vigor" and hunt.runeFromHud then
                        for _, rune in ipairs(spellRunes[record]) do
                            if (counts[rune] or 0) <= minimumWeaves + 1 then nearMinimum = true; break end
                        end
                    end
                    local cost = hunt.spellCosts[record.name] or tonumber(record.cost) or 0
                    -- A failed weave still spends fatigue. Never cast away the last point.
                    if record.name == "dragon vigor" then cost = hunt.dragonVigorCost() + 1 end
                    if (not fatigue or cost <= fatigue)
                        and runesAvailable(record, counts, minimumWeaves) then
                        local delay = math.max(record.delay or 0, 3) + 0.25
                        if record.name == preferred then
                            if not (hunt.grindTurning and kind == "vigor") then
                                return { slot = slot, delay = delay, record = record }
                            end
                            preferredSpell = preferredSpell or { slot = slot, delay = delay, record = record }
                        else
                            local average = expectedDamage(record, level)
                            if not best or average > best.average or (average == best.average and delay < best.delay) then
                                best = { slot = slot, delay = delay, record = record, average = average }
                            end
                        end
                    end
                end
            end
        end
    end
    if selected and not matched and hunt.vigorWarning ~= name .. "/" .. selected then
        hunt.vigorWarning = name .. "/" .. selected
        message("Slot " .. selected .. " has no eligible Vigor. Check info runespells or use thehunt vigor auto.")
    end
    if nearMinimum then
        hunt.runeRefreshNeeded = true
        local _, refreshing = runeSupply(name, state, now)
        if refreshing then return nil, true end
    end
    return preferredSpell or best
end

function hunt.prayStrengthen(name, fatigue, now, repeatUntilRecovered)
    if hunt.prayer or (hunt.strengthenSucceeded and not repeatUntilRecovered)
        or now < (hunt.nextStrengthen or 0) then return false end
    local nameKey = normalized(name)
    local state = characterHud(nameKey)
    local deity = characterDeity(nameKey, state)
    local status = gmcp and gmcp.Char and gmcp.Char.Status or {}
    local report = hunt.faithReport
    local hudFaith = state and state.character
    local favors = report and report.name == nameKey and report.deity == deity
        and now - report.checkedAt < 30 and report.favors
        or tonumber(status.favors) or (hudFaith and normalized(hudFaith.deity) == deity and tonumber(hudFaith.favors))
    if deity == "" or favors == 0 then
        if now < (hunt.nextStrengthenReligion or 0) then return false end
        hunt.nextStrengthenReligion = now + 30
        issue("info religion", 1.25, "strengthen religion")
        return true
    end
    if deity == "none" or not deity:match("^[a-z][a-z '%-]*$") then return false end
    hunt.prayer = { deity = deity, fatigue = fatigue, deadline = now + 8, repeatUntilRecovered = repeatUntilRecovered }
    hunt.nextStrengthen = now + 8
    issue("pray " .. deity .. " strengthen me", 7.25, "strengthen")
    return true
end

function hunt.observeFatigueRecovery(line, now)
    if line == "Dozens of sparkling silver lights suddenly swirl around your body!"
        or line:match("^You expend %d+ fatigue keeping up the dragon vigor on yourself%.$") then
        hunt.dragonVigorUntil = now + settings.dragonVigorPulseWindow
    elseif line == "The sparkling silver lights about you quickly fade away." then
        hunt.dragonVigorUntil = nil
    end
    if line == "You settle in to rest." or line == "You are already resting." then
        hunt.fatigueResting, hunt.fatigueRestRequest = true, nil
        standing, sitting, hunt.lyingDown = false, false, true
    elseif line == "You stir from your rest." then
        hunt.fatigueResting, hunt.fatigueRestRequest = false, nil
    end

    if hunt.psiVigorReply then
        local response = line:lower()
        if line:match("^You expend %d+ psi points?%.$") then
            hunt.psiVigorReply = nil
        elseif response:match("^you .-not enough ") or response:match("^you do not have enough ")
            or response:match("^you don't have enough ") or response:match("^you lack ")
            or response:match("^you do not know .-") or response:match("^you don't know .-")
            or response:match("^you .-cannot .-") or response:match("^you can't .-")
            or response:match("^%* type%-ahead queue full") or line == "** Command Queue Cleared." then
            hunt.psiVigorReply, hunt.psiVigorRetry = nil, now + 20
            if hunt.lastAction == "vigor" then releaseActionDelay() end
        end
    end

    local list = hunt.psiPowerRequest
    if not list then return end
    if line:match("^Code%s+Name%s+Code%s+Name") then
        list.reading = true
    elseif list.reading and line:lower():match("%f[%w]vigor%s+vigor self%f[%W]") then
        list.hasVigor = true
    elseif list.reading and (line == ">" or line:match("^%[%d+%].* hp, .* ftg >$")) then
        hunt.psiVigorKnown = list.hasVigor == true
        hunt.nextPsiPowerCheck = now + 120
        hunt.psiPowerRequest = nil
        if hunt.lastAction == "psi powers" then releaseActionDelay() end
    end
end

function hunt.recoverFatigue(name, fatigue, canCast, now, repeatUntilRecovered)
    local nameKey = normalized(name)
    hunt.waitReason = "Recovering fatigue"
    local profile, class, race = characterProfile(nameKey)
    local psionic = class == "psion" or race == "psycian" or race == "psychian"
    local runicVigor = profile.vigor or class == "cleric" or class == "runemage"
        or class == "bard" or class == "forester" or race == "dragon"
    if class == "psion" or (psionic and not runicVigor) then
        if hunt.psiVigorReply then
            if now < hunt.psiVigorReply then return true end
            hunt.psiVigorReply, hunt.psiVigorRetry = nil, now + 20
        end
        if hunt.psiPowerRequest and now < hunt.psiPowerRequest.deadline then return true end
        if now >= (hunt.nextPsiPowerCheck or 0) then
            hunt.nextPsiPowerCheck = now + 30
            hunt.psiPowerRequest = { deadline = now + settings.roomReplyTimeout }
            issue("info psion", 1.25, "psi powers")
            return true
        end
        local data = vitals()
        if hunt.psiVigorKnown and (tonumber(data.psi) or 0) > 0 and now >= (hunt.psiVigorRetry or 0) then
            if now < hunt.nextVigor then return repeatUntilRecovered == true end
            hunt.nextVigor = now + settings.spellRetry
            hunt.psiVigorReply = now + settings.combatReplyTimeout
            issue("psi vigor", 7.25, "vigor")
            return true
        end
    elseif runicVigor then
        if race == "dragon" and now < (hunt.dragonVigorUntil or 0) then return true end
        if canCast then
            if now < hunt.nextVigor then return repeatUntilRecovered == true end
            local heartLow = profile.groupHealer and not hunt.grindTurning and fatigue and fatigue < settings.clearRoomFatigue
            local spell, waiting = recoverySpell(nameKey, profile.vigor, "vigor", now,
                fatigue, heartLow and 1 or nil)
            if waiting then return true end
            if spell then
                hunt.nextVigor = now + settings.spellRetry
                invokeSpell(spell, name, "vigor")
                return true
            end
        end
    elseif class ~= "" then
        return hunt.prayStrengthen(name, fatigue, now, repeatUntilRecovered)
    end

    if not hunt.roomClear then return false end
    if not hunt.fatigueResting and now >= (hunt.fatigueRestRequest or 0) then
        hunt.fatigueRestRequest = now + settings.roomReplyTimeout
        issue("rest", 1.25, "rest fatigue")
    end
    return true
end

function hunt.recoverClearRoomFatigue(name, fatigue, fatigueMax, canCast, now)
    if not fatigue or not fatigueMax or fatigueMax <= 0
        or fatigue >= math.min(settings.clearRoomFatigue, fatigueMax) then
        hunt.clearFatigueNotice = nil
        return false
    end
    if not hunt.clearFatigueNotice then
        message(("Recovering to %d fatigue before moving."):format(math.min(settings.clearRoomFatigue, fatigueMax)))
        hunt.clearFatigueNotice = true
    end
    hunt.recoverFatigue(name, fatigue, canCast, now, true)
    return true
end

function hunt.observeStrengthen(line, now)
    local prayer = hunt.prayer
    if not prayer then return end
    local key = normalized(hunt.character)
    local speaker, title, deity, reply = line:match("^You see (%S+) call out to the (%a+) (.-)%.%s*(.*)$")
    if speaker then
        if normalized(speaker) ~= key or normalized(deity) ~= prayer.deity
            or (title ~= "god" and title ~= "goddess" and title ~= "deity") then return end
        prayer.answeredAt = now
    elseif prayer.answeredAt and now - prayer.answeredAt < 2 then
        reply = line
    end
    local response = normalized(reply or line)
    if reply == "Unfortunately, nothing happens!" then
        hunt.prayer, hunt.nextStrengthen = nil, now + 0.25
        if hunt.lastAction == "strengthen" then releaseActionDelay(0.25) end
    elseif reply and normalized(reply:match("^You see a fog cover the head of (.-)%.$")) == key then
        hunt.strengthenSucceeded = true
        if prayer.repeatUntilRecovered or prayer.beforeMoving then
            prayer.answeredAt = now
            prayer.confirmed = true
        else
            hunt.prayer = nil
        end
        if hunt.lastAction == "strengthen" then releaseActionDelay(0.25) end
    elseif line == "** Command Queue Cleared." or line:match("^%* Type%-ahead queue full") then
        hunt.prayer, hunt.nextStrengthen = nil, now + 1
    elseif response:find("favor", 1, true)
        and (response:find("not enough", 1, true) or response:find("insufficient", 1, true)
            or response:find("lack", 1, true) or response:find("don't have enough", 1, true)) then
        hunt.prayer, hunt.nextStrengthen = nil, now + 30
        message("Strengthen needs more favor.")
        if hunt.lastAction == "strengthen" then releaseActionDelay() end
    end
end

local function nextGroupPatient(groupmates, kind, now)
    local chosen
    for key, patient in pairs(hunt.diagnosedGroup) do
        if groupmates[key] and patient.expires > now and patient[kind]
            and now >= (hunt.groupSpellRetry[kind][key] or 0)
            and (not chosen or patient[kind] > chosen[kind] or (patient[kind] == chosen[kind] and key < chosen.key)) then
            chosen = patient
        end
    end
    return chosen
end

local function careForGroup(groupmates, name, profile, canCast, now)
    local roster = hunt.diagnosisRoster or {}
    local hurt = false
    for member in pairs(groupmates) do
        if not roster[member] then hunt.diagnosisJoinPending[member] = true end
        if hunt.groupDamage[member] then hurt = true end
    end
    for member in pairs(hunt.diagnosisJoinPending) do
        if not groupmates[member] then hunt.diagnosisJoinPending[member] = nil end
    end
    hunt.diagnosisRoster = groupmates
    for member in pairs(hunt.diagnosedGroup) do
        if not groupmates[member] then hunt.diagnosedGroup[member] = nil end
    end
    if hunt.diagnosis and now < hunt.diagnosis.deadline then return true end
    hunt.diagnosis = nil

    if canCast then
        for _, kind in ipairs({ "heal", "vigor" }) do
            local patient = nextGroupPatient(groupmates, kind, now)
            if patient then
                local spell, waiting = recoverySpell(name, profile[kind], kind, now, nil, nil, true)
                if waiting then return true end
                if spell then
                    hunt.groupSpellRetry[kind][patient.key] = now + settings.spellRetry
                    invokeSpell(spell, patient.name, kind, nil, patient)
                    patient[kind] = nil
                    return true
                end
            end
        end
    end

    local firstClear = hunt.roomClear and hunt.diagnosisAfterCombat and not hunt.diagnosedClearRoom
    local sinceLast = hunt.lastDiagnosisAt and now - hunt.lastDiagnosisAt or math.huge
    local interval = hunt.groupNeedsFollowUp and settings.diagnosisFollowUpInterval
        or (hunt.roomClear and settings.quietDiagnosisInterval or settings.groupDiagnosisInterval)
    local urgent = (next(hunt.diagnosisJoinPending) or hurt) and sinceLast >= settings.urgentDiagnosisInterval
    if firstClear or urgent or sinceLast >= interval then
        if hunt.roomClear then hunt.diagnosedClearRoom, hunt.diagnosisAfterCombat = true, false end
        hunt.lastDiagnosisAt = now
        hunt.groupDamage, hunt.diagnosisJoinPending, hunt.groupNeedsFollowUp = {}, {}, nil
        hunt.diagnosedGroup = {}
        hunt.diagnosis = { groupmates = groupmates, deadline = now + settings.diagnosisReplyTimeout,
            expires = now + settings.spellRetry }
        issue("diag all", 0.75, "diagnose")
        return true
    end
    return false
end

function hunt.layHands(name)
    local data = vitals()
    local fatigue = tonumber(data.fatigue)
    if not fatigue then return end
    if not hunt.grindTurning and (hunt.exhaustedAt or fatigue == 0) then
        -- Do not repeat Lay Hands on the same exhausted vitals. A rejected
        -- invocation can teach us the actual FP cost for this character.
        if fatigue <= (hunt.exhaustedAt or 0) or fatigue < settings.combatFatigue then
            local now = getEpoch()
            if now < (hunt.exhaustedRetry or 0) then return end
            if hunt.recoverFatigue(name, fatigue, data.weapon_readied == false, now, true) then return end
            hunt.exhaustedRetry = now + 0.5
            if fatigue <= (hunt.exhaustedAt or 0) then return end
        end
        hunt.exhaustedAt = nil
    end
    issue("lay hands on " .. name, 5.5, "lay hands")
end

function hunt.healUpAction(name, fatigue)
    local _, class, _, path = characterProfile(normalized(name))
    if sitting ~= true then
        issue("sit", 2, "sit")
    elseif class == "cleric" and path == "cleric/heart" then
        hunt.layHands(name)
    elseif not fatigue or fatigue > 0 then
        issue("treat " .. name, 7.25, "treat")
    end
end

function hunt.startHeartRecovery()
    hunt.heartRecovery, hunt.recovering = true, true
    hunt.lowHealthRetreat, hunt.pursuit, hunt.crowdEscape = nil, nil, nil
    hunt.rankRecovery, hunt.rangeCommand = nil, nil
    hunt.treating, hunt.treatingWithGroup = false, false
    message(("Low HP. Sitting and using Lay Hands here until over %g%% HP."):format(settings.resumeAt * 100))
end

function hunt.recoverHeartInPlace(name, health)
    if health <= settings.resumeAt then
        if sitting == true then
            hunt.layHands(name)
        else
            issue("sit", 2, "sit")
        end
        return true
    end
    if standing ~= true or sitting == true then
        issue("stand", 2, "stand")
        return true
    end
    hunt.heartRecovery, hunt.recovering, hunt.exhaustedAt = nil, false, nil
    return false
end

local function treatAfterCombat(name, needsTreatment, fatigue)
    if not hunt.roomClear or not needsTreatment then
        if hunt.treating then
            if sitting == true or hunt.lyingDown then issue("stand", 2, "stand"); return true end
            hunt.treating = false
        end
        return false
    end

    if not hunt.treating then
        message("Room clear. Healing until HP is above 85%.")
    end
    hunt.treating = true
    hunt.healUpAction(name, fatigue)
    return true
end

local function restWithGroup(name, hp, hpMax, fatigue)
    if hunt.grindTurning or not hunt.inScope or hunt.readingRoom or hunt.needsLook then return false end

    local resting = hunt.roomClear and seatedGroupmate()
    if resting then
        if not hunt.treatingWithGroup then
            hunt.treatingWithGroup, hunt.treating, hunt.finishedGroupRest = true, false, false
            if hp < hpMax and not hunt.noTreatInjuryHP then
                message(resting .. " is resting. Healing to full HP while the group rests.")
            end
        end
        if hp >= hpMax or hunt.noTreatInjuryHP then
            if sitting == true or hunt.lyingDown then
                issue("stand", 2, "stand")
                return true
            end
        else
            hunt.healUpAction(name, fatigue)
            return true
        end
    elseif hunt.treatingWithGroup then
        hunt.treatingWithGroup = false
        -- A departing group should not have to wait on the usual clear-room recovery.
        hunt.finishedGroupRest = hunt.roomClear
        if sitting == true or hunt.lyingDown then
            issue("stand", 2, "stand")
            return true
        end
    end
    return false
end

function hunt.retreatForHealth(name, hp, hpMax, fatigue, now, occupied, overMonsterLimit)
    local retreat = hunt.lowHealthRetreat
    if not retreat then return false end
    if hunt.pendingDirection or hunt.readingRoom or hunt.lookDeadline then return true end
    local health = hp / hpMax
    if not occupied and hunt.inScope and hunt.needsLook and sitting ~= true and not hunt.lyingDown
        and hunt.pickupStripCoins() then return true end
    if hunt.needsLook or not hunt.inScope then
        if now >= hunt.lookAfter then lookRoom(now) end
        return true
    end

    if retreat.monLimit and not retreat.reachedClearRoom
        and (not hunt.monLimitEnabled or (hunt.room == retreat.origin and not overMonsterLimit))
        and hp > settings.retreatAtHP then
        hunt.lowHealthRetreat, hunt.escapeTried = nil, {}
        return false
    end
    if hunt.target and hp > settings.retreatAtHP and health > settings.fightWhileRecoveringAbove and not overMonsterLimit
        and (not retreat.monLimit or retreat.reachedClearRoom)
        and not occupied and hunt.huntingRoomAllowed(hunt.roomTitle) then
        hunt.lowHealthRetreat, hunt.escapeTried = nil, {}
        hunt.finishEmergencyHealUp, hunt.treating = true, false
        message("HP above 50%. Fighting here, then finishing recovery.")
        return false
    end

    -- Room sharing restricts fighting and looting. A player alone does not block self-care.
    if hunt.roomClear and not hunt.recoveryMobPresent and not hunt.roomObscured then
        retreat.reachedClearRoom = true
        if health > settings.emptyRoomGoal then
            if treatAfterCombat(name, false, fatigue) then return true end
            hunt.lowHealthRetreat, hunt.escapeTried = nil, {}
            hunt.finishEmergencyHealUp = false
            hunt.inScope = hunt.huntingRoomAllowed(hunt.roomTitle)
            if not hunt.inScope and not hunt.oakPatrol then
                hunt.stop("Recovered outside the selected hunting area.")
                return true
            end
            message("Recovered above 85% HP. Resuming the hunt.")
            return false
        end
        if hunt.noTreatInjuryHP and hp >= hunt.noTreatInjuryHP then
            if not retreat.noInjuryNotice then
                message("The game reports no treatable injury. Waiting here to recover above 85% HP.")
                retreat.noInjuryNotice = true
            end
            return true
        end
        hunt.noTreatInjuryHP = nil
        treatAfterCombat(name, true, fatigue)
        return true
    end

    if sitting == true or hunt.lyingDown then
        issue("stand", 2, "stand")
        return true
    end

    local party = currentParty()
    if retreat.monLimit and hp > settings.retreatAtHP
        and ((party and party.leader) or seatedGroupmate()) then return true end

    if not occupied and lootNext(now, true) then return true end
    if hunt.oakPatrol then
        local direction = hunt.oakDirection()
        if direction then move(direction, "escape"); return true end
        if hunt.oakPatrol.kind == "lair" and hunt.inOrkLair(hunt.room) then
            if hunt.lairInnerDoor(hunt.room) and hunt.lairDoorOpen and not hunt.escapeTried["go door"] then
                move("go door", "escape")
            else
                if next(hunt.escapeTried) then hunt.escapeTried = {} end
                hunt.needsLook, hunt.lookAfter = true, now + 2
            end
            return true
        end
    end

    local best, fewest
    local back = opposites[hunt.lastDirection]
    local roomKey = hunt.room or hunt.roomTitle or "unknown"
    local fromRoom = retreat.routes[roomKey] or {}
    retreat.routes[roomKey] = fromRoom
    for _, direction in ipairs(hunt.exits) do
        if not hunt.escapeTried[direction] and not (hunt.loopExits[hunt.room] or {})[direction] then
            local passes = fromRoom[direction] or 0
            local score = passes * 2 + (direction == back and 1 or 0)
            if not fewest or score < fewest then best, fewest = direction, score end
        end
    end
    if best then
        fromRoom[best] = (fromRoom[best] or 0) + 1
        move(best, "escape")
    elseif next(hunt.escapeTried) then
        -- A mercenary can block the same exit on one attempt and let you pass on the next.
        hunt.escapeTried = {}
        hunt.readyAt = now + 0.5
    else
        if not retreat.noExitNotice then
            message("No visible exit. Waiting and checking the room again.")
            retreat.noExitNotice = true
        end
        hunt.needsLook, hunt.lookAfter = true, now + 2
    end
    return true
end

-- Finish restoring the selected style if an older version switched it before updating.
local function restoreFatigueStyle(energy, readied)
    local fallback = hunt.fatigueFallback
    if fallback and (fallback.removing or (energy and energy > settings.restoreStyleAbove)) then
        if not fallback.unarmed or readied == false then
            hunt.setWset(fallback.mode)
        elseif readied == true and not fallback.removeFailed then
            if hunt.weaponKeyword and not fallback.removing then
                fallback.removing = true
                issue("remove " .. hunt.weaponKeyword, 3.5, "remove weapon")
                return true
            end
            if not hunt.weaponKeyword and not fallback.checkedInventory then
                fallback.checkedInventory = true
                issue("inventory", 2, "check weapon")
                return true
            end
            fallback.removing, fallback.removeFailed = false, true
            message("Could not confirm the weapon was removed. Keeping weapon mode.")
        end
    end
    return false
end

local function chooseAttackSpell(name, fatigue)
    local state, controller = characterHud(name)
    local level = spellcastingLevel(name, state)
    local prepared = preparedCorridors(name, state)
    local now = getEpoch()
    if not level then return nil, requestSpellcastingLevel(now) end
    if requestDragonStage(name, state, now) then return nil, true end
    if not prepared then
        return nil, requestCorridors(now)
    end
    local counts, waiting = runeSupply(name, state, now)
    if waiting then return nil, true end
    if not counts then return end
    local budget = fatigue
    if fatigue and not hunt.grindTurning and characterProfile(name).dragonRecovery then
        budget = fatigue - hunt.dragonVigorCost() - 1
    elseif fatigue and not hunt.grindTurning and now >= (hunt.dragonVigorUntil or 0) then
        -- Use the same eligible and prepared recovery spell the next action would use.
        local profile = characterProfile(name)
        local vigor = recoverySpell(name, profile.vigor, "vigor", now, nil, profile.groupHealer and 1 or nil)
        if vigor then
            budget = fatigue - (hunt.spellCosts[vigor.record.name] or tonumber(vigor.record.cost) or 0)
        end
    end
    local ranged, touch = bestSpells(name, state, level, prepared, counts, budget)
    if not ranged and not touch and budget and budget < fatigue then
        local payable, close = bestSpells(name, state, level, prepared, counts, nil)
        if payable or close then
            hunt.recoverFatigue(hunt.character, fatigue, true, now, true)
            return nil, true
        end
    end
    local chosen = ranged
    if touch and hunt.betterAttackSpell(touch, ranged) then
        local sameRank, pending = sameTacticalRank(controller)
        if sameRank then
            chosen = touch
        elseif sameRank == nil then
            local tactical = controller and controller.tactical
            if tactical and hunt.room and not pending and now >= hunt.nextTacticalCheck then
                -- DGHUD can reload in the same room without receiving a new room event.
                if tactical.room ~= hunt.room and type(tactical.onRoom) == "function" then
                    tactical:onRoom(hunt.room)
                end
                hunt.nextTacticalCheck = now + 12
                hunt.touchRankDeadline = now + settings.tacticalReplyTimeout + 1
                issue("tac", 1, "tactical")
                return nil, true
            end
            if pending and (not ranged or now < (hunt.touchRankDeadline or 0)) then
                return nil, true
            end
        end
    end
    return chosen, false
end

local function needsTurn(fatigue)
    return turningEnabled() and hunt.targetIsUndead
        and (hunt.grindTurning or (fatigue and fatigue >= 6))
        and (hunt.immobilizedTarget ~= hunt.targetIdentity or (hunt.grindTurning and not hunt.grindAttackEnabled))
end

-- Skip spell queries when there is enough fatigue for any known Vigor.
function hunt.reserveVigor(cost, readied, fatigue, now)
    if hunt.grindTurning or readied ~= false or not fatigue or fatigue < cost
        or now < (hunt.dragonVigorUntil or 0) then return false end
    local name = normalized(hunt.character)
    local profile = characterProfile(name)
    if not profile.vigor then return false end
    local short = false
    for _, spell in ipairs(hunt.vigorRecords) do
        if fatigue < cost + (hunt.spellCosts[spell.name] or tonumber(spell.cost) or 0) then
            short = true
            break
        end
    end
    if not short then return false end
    local vigor, waiting = recoverySpell(name, profile.vigor, "vigor", now, nil, profile.groupHealer and 1 or nil)
    if waiting then return true end
    return vigor and fatigue < cost + (hunt.spellCosts[vigor.record.name] or tonumber(vigor.record.cost) or 0)
        and hunt.recoverFatigue(hunt.character, fatigue, true, now, true)
end

local function attackNext(readied, fatigue, now)
    if needsTurn(fatigue) then
        if hunt.reserveVigor(6, readied, fatigue, now) then return end
        if ensureRighteousGlobe() then return end
        hunt.pendingTurn = hunt.targetIdentity
        issue("turn " .. hunt.target, 5.25, "turn", hunt.targetIdentity)
        return
    end
    if hunt.grindTurning and not hunt.grindAttackEnabled then return end

    local style = effectiveStyle(selectedStyle(), readied)
    local name = normalized(hunt.character)
    if not style and readied == false then
        requestDragonStage(name, characterHud(name), now)
        return
    end
    local fallback = hunt.styleFallback
    if fallback and (fallback.weapon ~= readied or fallback.shield ~= vitals().shield_readied) then
        hunt.styleFallback, fallback = nil, nil
    end
    if fallback and fallback.from == style then style = fallback.to end
    if style == "claws" and readied and vitals().shield_readied then style = "weapon" end
    -- The early combat check already tried Vigor. Keep enough for a new weave
    -- plus one spare even during a pulse, after a fizzle, or with no usable slot.
    if not hunt.grindTurning and (style == "claws" or style == "bite" or naturalAttackVerbs[style] or style == "spells")
        and characterProfile(name).dragonRecovery and (not fatigue or fatigue <= 4 + hunt.dragonVigorCost()) then
        hunt.waitReason = "Saving fatigue - " .. hunt.dragonVigorStatus(name, vitals(), now)
        return
    end
    if style == "spells" then
        if now < (hunt.dragonDartUntil or 0) then return end
        local profile = characterProfile(name)
        local spell, waiting = chooseAttackSpell(name, fatigue)
        if waiting then return end
        if spell then
            hunt.lastAttackStyle = nil
            invokeSpell(spell, hunt.target, "attack", hunt.targetIdentity)
            return
        end
        if hunt.dragonHuntStage() == "dragon/1st" then
            hunt.waitReason = "No eligible prepared attack spell"
            if now >= (hunt.spellUnavailableNoticeAt or 0) then
                message("No eligible attack spell. Check your prepared spells and rune charges.")
                hunt.spellUnavailableNoticeAt = now + 30
            end
            return
        end
        style = profile.melee or "claws"
    end
    if hunt.styleFallback and hunt.styleFallback.from == style then style = hunt.styleFallback.to end
    local verb = attackVerbs[style] or naturalAttackVerbs[style]
    if not verb then return end
    if verb == "claw" or naturalAttackVerbs[style] then
        if not fatigue then return end
        if verb == "claw" and fatigue >= settings.combatFatigue
            and hunt.reserveVigor(4, readied, fatigue, now) then return end
        if fatigue < settings.combatFatigue then
            hunt.recoverFatigue(hunt.character, fatigue, readied == false, now, true)
            return
        end
        if hunt.prayer or (hunt.psiVigorReply and now < hunt.psiVigorReply) then return end
    end

    -- Only pre-position on the first short-range action. Never replay a
    -- cached offset after moving, a monster advance, or an explicit rank reply.
    local melee = style == "claws" or style == "bite" or style == "brawl" or style == "ma"
        or (style == "weapon" and not (hunt.wsetWeaponType or ""):match("^pole"))
    local openingGolem = false
    if melee and not hunt.grindTurning and not hunt.hasPet and not hunt.unparsedMobList
        and not hunt.rankRecovery and not hunt.rangeCommand
        and (hunt.engagedRoom ~= hunt.room or hunt.engagedIdentity ~= hunt.targetIdentity) then
        local direction = hunt.cachedTacticalDirection()
        if not direction and hunt.livingMobCount == 1 and hunt.inSpiralingTunnel() then
            local arrival = hunt.wanderRank
            if arrival and now < arrival.expires and arrival.name == hunt.targetDescription then
                direction = arrival.direction
            elseif hunt.targetDescription == "silver golem" then
                -- Only probe a new encounter after repeated opening range failures.
                if hunt.tunnelMisses >= 2 then
                    hunt.engagedRoom, hunt.engagedIdentity = hunt.room, hunt.targetIdentity
                    hunt.rankRecovery = { identity = hunt.targetIdentity, tried = "tac", probe = true,
                        tacDeadline = now + settings.tacticalReplyTimeout }
                    issue("tac", settings.rankReplyDelay, "tactical", hunt.targetIdentity)
                    return
                end
                openingGolem = true
            end
        end
        if direction == "advance" or direction == "retreat" then
            if ensureRighteousGlobe() then return end
            hunt.rankRecovery = { identity = hunt.targetIdentity, tried = direction, tacticalFirst = direction }
            issue(direction .. " " .. hunt.target, settings.rangeReplyTimeout, "range", hunt.targetIdentity)
            return
        end
    end
    hunt.lastAttackStyle = style
    -- Match the player profile's missile setup while keeping both sends paced.
    if verb == "fire" and hunt.lastAction ~= "nock" then
        issue("nock dart", 1, "nock")
        return
    end
    issue(verb .. " " .. hunt.target, 4.5, "attack", hunt.targetIdentity)
    if openingGolem then hunt.combatRequest.openingGolem = true end
end

-- Retry by returning to the normal decision tree, never by resending the
-- old selector. A second missing response ends the session.
function hunt.resync(kind, operation, now)
    -- An unanswered put may have succeeded. Re-read inventory and suppress
    -- that direction instead of repeating a stale selector or stopping combat.
    local work = hunt.containerWork
    if (kind == "container" and operation == "inventory" and work and work.packInventory)
        or (kind == "inventory" and operation == "scan") then
        return hunt.incompleteLootReport(now)
    end
    if kind == "container" and operation == "inspect bag" and work and hunt.lairLoot then
        -- A missing look reply is not evidence of free space. Bypass
        -- this container until inventory changes instead of stopping a hunt.
        local p = hunt.lairLoot
        if p.recheck then p.recheck[work.name] = nil end
        hunt.recordLairBagCount(work.name, false)
        hunt.containerWork, hunt.retrying.container = nil, nil
        return
    end
    if kind == "container" and operation == "nest" and work and work.previous and hunt.lairLoot then
        local p = hunt.lairLoot
        hunt.rejectPair(p, work.previous.name, work.name)
        p.scanned, p.inventory, p.bagCounts, p.itemCount = nil, nil, nil, nil
        hunt.containerWork, hunt.retrying.container = nil, nil
        hunt.lootInventoryCount, hunt.gearInventoryFull = nil, false
        hunt.collectDrops = true
        message("Unconfirmed nest. Rechecking inventory and skipping that pair.")
        lookRoom(now)
        return
    end
    if hunt.retrying[kind] == operation then
        hunt.stop("No confirmation after retrying " .. operation .. ". Check the last command.")
        return
    end
    hunt.retrying[kind] = operation
    hunt.lastRecovery = "Rechecking " .. operation
    message(hunt.lastRecovery .. " after a missing reply.")
    if kind == "posture" or kind == "treatment" then
        local position = tonumber(vitals().position)
        if kind == "treatment" and hunt.treatReply.began then hunt.retrying.treatment = nil end
        if kind == "posture" and ((position == 2 and operation == "sit") or (position == 0 and operation == "stand")) then
            hunt.retrying.posture = nil
        end
        if position == 0 or position == 2 then
            standing, sitting, hunt.lyingDown = position == 0, position == 2, false
            if standing then hunt.knockedDown = false end
        end
        hunt.postureReply, hunt.treatReply = nil, nil
        return
    end
    if kind == "strip" then
        local strip = hunt.stripReply
        if not strip.began then hunt.stripTried[strip.selector] = nil else hunt.retrying.strip = nil end
        hunt.stripReply = nil
    else
        if operation == "drop" or operation == "break" or operation == "discard" then
            hunt.stop("Unconfirmed " .. operation .. ". Check your inventory before restarting.")
            return
        end
        if hunt.pickupRequest and hunt.pickupRequest.keyword then hunt.pickupTried[hunt.pickupRequest.keyword] = nil end
        hunt.pickupRequest, hunt.containerWork, hunt.lootSwap, hunt.swapTarget = nil, nil, nil, nil
        hunt.lootInventoryCount, hunt.gearInventoryFull = nil, false
        if hunt.lairLoot then
            local p = hunt.lairLoot
            p.inventory, p.scanned, p.active, p.bagCounts, p.itemCount = nil, nil, nil, nil, nil
        end
        hunt.collectDrops, hunt.refreshInventory = true, true
    end
    hunt.freshOrkDrops, hunt.orkContainers = nil, {}
    lookRoom(now)
end

local function tick()
    if not hunt.running then return end
    hunt.waitReason = nil
    if not hunt.grindTurning then
        local paused = hunt.scoutBlockedAtNight()
        if hunt.nightScoutPaused ~= paused then
            if hunt.scoutEnabled and (paused or hunt.nightScoutPaused) then
                message(paused and "Nightfall. Switching to normal walking." or "Daybreak. Resuming exit scouting.")
            end
            hunt.nightScoutPaused, hunt.scoutRetryAt = paused, nil
        end
    end
    local light = DGAutoLight
    if light then
        local waiting, finished = light.waiting(hunt)
        if waiting then hunt.waitReason = "Changing light source"; return end
        if finished and hunt.needsLook then hunt.lookAfter = getEpoch() + 0.5 end
    end

    local data, name = vitals()
    if name ~= hunt.character then hunt.stop("Character changed."); return end
    local hp, hpMax = tonumber(data.hp), tonumber(data.hp_max)
    local fatigue, fatigueMax = tonumber(data.fatigue), tonumber(data.fatigue_max)
    if not hp or not hpMax or hpMax <= 0 then return end
    if hp <= 0 then
        hunt.righteousGlobe = nil
        hunt.stop("HP reached zero.")
        return
    end

    local cleric = hunt.canTurn
    if hunt.grindTurning and cleric then
        hunt.clericVigorActive = combatProfiles.clericVigorActive(fatigue, fatigueMax, hunt.clericVigorActive)
    end

    onRoomChange()
    local health = hp / hpMax
    local healingInterrupted = hunt.treating and hunt.target and not hunt.readingRoom and not hunt.needsLook
        and health <= settings.fightWhileRecoveringAbove
    if not hunt.grindTurning and not hunt.heartRecovery and (hunt.inScope or hunt.lowHealthRetreat)
        and (hp <= settings.retreatAtHP or healingInterrupted
            or (hunt.lowHealthRetreat and not hunt.lowHealthRetreat.monLimit)) then
        local _, class, _, path = characterProfile(normalized(name))
        if class == "cleric" and path == "cleric/heart" then hunt.startHeartRecovery() end
    end
    -- Clear stale routes on walk off, including routes restored by an update.
    -- Low HP takes precedence over a crowd retreat already in progress.
    if hunt.lowHealthRetreat and hunt.lowHealthRetreat.monLimit and (not hunt.walk or hp <= settings.retreatAtHP) then
        hunt.lowHealthRetreat, hunt.escapeTried = nil, {}
    end
    if not hunt.walk then
        hunt.pursuit, hunt.cavernReturn, hunt.crowdEscape = nil, nil, nil
        if next(hunt.chaseReturns) then hunt.chaseReturns = {} end
    end
    if not hunt.grindTurning and hunt.inScope and not hunt.lowHealthRetreat and not hunt.heartRecovery
        and (hp <= settings.retreatAtHP or healingInterrupted) then
        hunt.lowHealthRetreat = { routes = {} }
        hunt.pursuit, hunt.recovering = nil, false
        hunt.rankRecovery, hunt.rangeCommand = nil, nil
        hunt.lootSwap, hunt.swapTarget = hunt.lootSwap and hunt.lootSwap.deadline and hunt.lootSwap or nil, nil
        message(hp <= settings.retreatAtHP and ("HP at %d or less. Emergency recovery in the first mob-free room, even with walking off."):format(settings.retreatAtHP)
            or "A hostile mob interrupted treatment at 50% HP or less. Finding a clear room to recover.")
    end
    local now = getEpoch()
    if now >= (hunt.session.nextSample or 0) then hunt.sampleSession(now) end
    if hunt.scoutResyncAt then
        if now < hunt.scoutResyncAt then return end
        hunt.scoutResyncAt = nil
        hunt.needsLook, hunt.lookAfter = true, now
    end
    local scan = hunt.scoutScan
    if scan and (not hunt.walk or hunt.nightScoutPaused or hunt.heartRecovery) then scan.discard = true end
    if scan and not scan.complete then
        if now < scan.deadline then return end
        hunt.scoutScan, hunt.scoutResyncAt = nil, now + settings.scoutDrainDelay
        if scan.pursuit and hunt.pursuit == scan.pursuit then
            hunt.skippedChaseExits[scan.pursuit.direction] = true
            hunt.pursuit = nil
        elseif scan.pursuit and scan.pursuit.returning and hunt.chaseReturns[#hunt.chaseReturns] == scan.pursuit then
            table.remove(hunt.chaseReturns)
        end
        message("Exit scouting reply incomplete. Refreshing the current room.")
        return
    elseif scan and (hunt.nightScoutPaused or hunt.needsLook or hunt.lowHealthRetreat or hunt.heartRecovery
        or (scan.pursuit and scan.pursuit ~= hunt.pursuit and scan.pursuit ~= hunt.chaseReturns[#hunt.chaseReturns])
        or (not scan.pursuit and (not hunt.scoutEnabled or not hunt.walk))) then
        hunt.scoutScan = nil
        if scan.discard then hunt.needsLook, hunt.lookAfter = true, now end
    end
    local prayer = hunt.prayer
    if prayer and (prayer.confirmed or (not (prayer.repeatUntilRecovered or prayer.beforeMoving) and prayer.answeredAt))
        and fatigue and fatigue > prayer.fatigue then
        hunt.prayer, hunt.strengthenSucceeded = nil, true
    elseif prayer and now >= prayer.deadline then
        hunt.prayer = nil
    end
    local energy = fatigue and fatigueMax and fatigueMax > 0 and fatigue / fatigueMax
    local lowFatigue = fatigue and fatigue < settings.combatFatigue
    if fatigue and fatigue >= settings.combatFatigue then
        hunt.strengthenSucceeded = false
    end
    if hunt.stripWindow and now >= hunt.readyAt then hunt.queueStripPickup(now, data) end
    if now < math.max(hunt.readyAt, hunt.gmcpReadyAt, hunt.textReadyAt, hunt.lootReadyAt) then return end
    if hunt.packSession and hunt.backpackStep(now) then return end
    if hunt.postureReply then
        if now >= hunt.postureReply.deadline then hunt.resync("posture", hunt.postureReply.kind, now) end
        return
    end
    if hunt.treatReply then
        if now >= hunt.treatReply.deadline then
            hunt.resync("treatment", hunt.treatReply.kind, now)
        end
        return
    end
    local body = hunt.inspectBodies and hunt.inspectBodies[1]
    if body and body.deadline then
        if now < body.deadline then return end
        -- A completed description can lack a prompt. An incomplete reply
        -- cannot safely be assigned to the next body.
        if body.fighting and not body.list then
            hunt.stripTried[body.selector] = true
            hunt.nextInspectBody()
        else
            hunt.inspectBodies, hunt.corpse = nil, nil
        end
    end
    if hunt.stripReply then
        if now >= hunt.stripReply.deadline then
            hunt.resync("strip", "strip", now)
        end
        return
    end
    if hunt.heartRecovery and not hunt.pickupRequest and not (hunt.containerWork and hunt.containerWork.waiting)
        and hunt.recoverHeartInPlace(name, health) then return end
    local yardPending = hunt.weaponPractice and hunt.weaponPractice.pending
    if yardPending then
        if now >= yardPending.deadline then
            local kind = yardPending.kind
            if (kind == "inventory" or kind == "skill") and hunt.retrying.practice ~= kind then
                hunt.retrying.practice, hunt.lastRecovery = kind, "Retrying weapon " .. kind
                hunt.weaponPractice.pending = { kind = kind, confirmShield = yardPending.confirmShield, deadline = now + 8 }
                issue(kind, 1, "yard practice")
            else
                hunt.stop("Weapon practice timed out waiting for " .. kind .. ".")
            end
        end
        return
    end
    local pendingLoot = hunt.pickupRequest
    local equipment = hunt.daylightShield
    if equipment and equipment.deadline then
        if now < equipment.deadline then return end
        hunt.finishDaylightShield("Daylight shield swap timed out on " .. equipment.stage .. ". Check inventory.")
    end
    local lootDeadline = (pendingLoot and pendingLoot.deadline) or (hunt.lootSwap and hunt.lootSwap.deadline)
        or (hunt.containerWork and hunt.containerWork.waiting)
    if lootDeadline then
        if now >= lootDeadline then
            if pendingLoot then hunt.resync("pickup", "pickup", now)
            elseif hunt.lootSwap and hunt.lootSwap.deadline then hunt.resync("inventory", hunt.lootSwap.stage, now)
            else hunt.resync("container", hunt.containerWork.stage, now) end
        end
        return
    end
    if hunt.lootSwap and hunt.lootSwap.stage == "choose" and hunt.readingRoom then return end
    local movement = hunt.pendingDirection
    if movement and movement.sameRoomView and not hunt.readingRoom and hunt.room == movement.room then
        local loops = hunt.loopExits[hunt.room] or {}
        loops[movement.direction] = true
        hunt.loopExits[hunt.room] = loops
        hunt.pendingDirection = nil
        if hunt.lastAction == "chase" then hunt.pursuit = nil end
        if hunt.lastAction == "return from chase" then
            hunt.chaseReturns = {}
            if hunt.cavernReturn then
                loops[movement.direction] = nil
                hunt.cavernReturn.retryAt = now + settings.scoutRetryDelay
            end
        end
        message("Skipping " .. movement.direction .. ". It led back to the same room.")
    end
    if hunt.lastAction == "escape" and hunt.pendingDirection then rejectCrowdExit() end
    if hunt.pendingDirection and hunt.lastAction == "walk" then
        if hunt.inSpiralingTunnel() and movement.checkRoom and movement.room == hunt.room
            and not hunt.readingRoom and not hunt.lookDeadline then
            -- Walk timed out without a new room or even a fall message.
            hunt.pendingDirection = nil
            hunt.needsLook, hunt.lookAfter = true, now
        elseif not hunt.rejectOakWalk(now) and hunt.inMercenaryYard() then hunt.rejectYardWalk(now) end
    end
    if hunt.defendReply then
        if not hunt.lowHealthRetreat and now < hunt.defendReply.deadline then return end
        hunt.defendReply = nil
    end
    local pendingCombat = hunt.rangeReply or hunt.attackReply
    if pendingCombat then
        if not hunt.lowHealthRetreat and not hunt.knockedDown and now < pendingCombat.deadline then return end
        if hunt.attackReply and not hunt.lowHealthRetreat and not hunt.knockedDown then
            hunt.attackReplyMisses = hunt.attackReplyMisses + 1
            if hunt.attackReplyMisses >= 2 then
                hunt.stop("No reply to two attacks. Check combat before restarting.")
                return
            end
        end
        hunt.rangeReply, hunt.attackReply = nil, nil
        if not hunt.lowHealthRetreat and not hunt.knockedDown then refreshTarget() end
    end
    if hunt.yardCombat then
        if not hunt.lowHealthRetreat and now < hunt.yardCombat.deadline then return end
        hunt.yardCombat = nil
        if not hunt.lowHealthRetreat then
            if hunt.yardCombatMissed then
                hunt.stop("No reply to two Yard combat commands. Check combat before restarting.")
                return
            end
            hunt.yardCombatMissed = true
            refreshTarget()
        end
    end
    local queueReply = hunt.recoveryQueueReply
    if queueReply then
        if now >= queueReply.deadline then
            if not queueReply.probed then
                queueReply.probed, queueReply.deadline = true, now + settings.recoveryReplyTimeout
                requestRecoveryHealth(now)
                issue("health", 1, "health")
            elseif not queueReply.warned then
                queueReply.warned = true
                message("Queue clear and health check were not confirmed. Use q c to resync GrindTurning.")
            end
        end
        return
    end
    if hunt.grindTurning and waitingForRecovery(now, hp) then return end
    if not hunt.grindTurning and hunt.knockedDown and hunt.inScope and not hunt.lowHealthRetreat then
        issue("stand", 2, "stand")
        return
    end
    local canRecoverWithoutRoom = hunt.grindTurning and hunt.inScope
        and (hunt.recovering or hp / hpMax < 0.40)
    local roomDeadline = hunt.roomReadDeadline or hunt.lookDeadline
    if roomDeadline then
        if now < roomDeadline then return end
        hunt.readingRoom, hunt.mobList, hunt.playerList = false, nil, nil
        hunt.roomReadDeadline, hunt.lookDeadline = nil, nil
        if not hunt.roomReadRetried then
            hunt.roomReadRetried, hunt.needsLook, hunt.lookAfter = true, true, 0
            if not canRecoverWithoutRoom then lookRoom(now); return end
        else
            if not hunt.grindTurning then hunt.stop("Room view incomplete after retry. Check the room."); return end
            hunt.roomReadFailed, hunt.needsLook = true, true
            message("Room view incomplete after retry. Send look or move to refresh it.")
        end
    end
    if hunt.roomReadFailed and not canRecoverWithoutRoom then
        if hunt.lowHealthRetreat then hunt.roomReadFailed, hunt.roomReadRetried = nil, nil
        else return end
    end
    if hunt.grindAction then
        if now < hunt.grindAction.deadline and hp / hpMax >= 0.40 and not hunt.recovering then return end
        hunt.grindAction = nil
    end
    local occupied, groupmates, groupHealerPresent = roomOccupied()
    local withGroup = groupmates and next(groupmates) ~= nil
    if not withGroup and hunt.diagnosisRoster then hunt.diagnosisRoster, hunt.diagnosisJoinPending = nil, {} end
    local party = currentParty()
    local following = party and party.leader ~= nil
    -- Group information may be missing after a reload. Ask once before walking past a
    -- potential teammate. Never infer membership from a shared room or an unanswered query.
    if occupied and hunt.groupEnabled and not hunt.grindTurning and party and not following
        and not next(party.followers) and not hunt.readingRoom and not hunt.needsLook
        and not hunt.lookDeadline and hunt.inScope and not hunt.lowHealthRetreat and not hunt.heartRecovery then
        if hunt.rosterDeadline and now < hunt.rosterDeadline then return end
        if not hunt.rosterChecked then
            hunt.rosterChecked, hunt.rosterDeadline = true, now + settings.roomReplyTimeout
            issue("show follow", settings.actionReplyDelay, "roster")
            return
        end
    end
    if hunt.scoutPassingThrough and (not hunt.walk or not hunt.scoutEnabled) then hunt.scoutPassingThrough = nil end
    if hunt.scoutPassingThrough and not hunt.lowHealthRetreat and not following
        and hunt.inScope and not hunt.readingRoom and not hunt.needsLook and not hunt.roomObscured then
        local targets = hunt.scoutRoomCount(hunt.currentRoomMobs, hunt.scoutPassingThrough, hunt.isOakRoom(hunt.roomTitle),
            hunt.crystalCavern(hunt.roomTitle, hunt.room))
        if targets ~= nil then
            hunt.scoutPassingThrough = nil
        else
            walkNext(occupied)
            return
        end
    end
    local overMonsterLimit = hunt.walk and not hunt.grindTurning and not following and hunt.monLimitEnabled
        and not occupied and hunt.inScope and not hunt.readingRoom and not hunt.needsLook
        and hunt.livingMobCount > hunt.monLimit
    if overMonsterLimit and not hunt.lowHealthRetreat then
        hunt.lowHealthRetreat = { routes = {}, monLimit = true, origin = hunt.room }
        hunt.pursuit, hunt.rankRecovery, hunt.rangeCommand = nil, nil, nil
        message(("%d living mobs exceeds your limit of %d. Finishing enabled loot before leaving to heal.")
            :format(hunt.livingMobCount, hunt.monLimit))
    end
    if hunt.lowHealthRetreat
        and hunt.retreatForHealth(name, hp, hpMax, fatigue, now, occupied, overMonsterLimit) then return end
    if hunt.daylightShield and not hunt.needsLook and not hunt.readingRoom and not occupied
        and not hunt.lowHealthRetreat and not hunt.knockedDown and not sitting
        and not hunt.containerWork and hunt.stepDaylightShield(data) then return end
    if hunt.oakPatrol and not hunt.inScope and hunt.roomTitle and not hunt.readingRoom
        and hunt.walk and not following then
        if hunt.needsLook then
            if now >= hunt.lookAfter then lookRoom(now) end
        elseif not seatedGroupmate() then
            local direction = hunt.oakDirection()
            if direction then
                if sitting == true or hunt.lyingDown then issue("stand", 2, "stand")
                else move(direction, "walk") end
            end
        end
        return
    end
    if hunt.walk and hunt.inScope and not hunt.needsLook and not hunt.lookDeadline and not hunt.readingRoom
        and hunt.livingMobCount >= settings.crowdRetreatAt and hunt.groupCrowdApplies(groupmates, groupHealerPresent) then
        backOutOfCrowd()
        return
    end
    local report = hunt.recoveryHealth
    if report and hp == report.gmcpHP and report.hpMax > 0 then hp, hpMax = report.hp, report.hpMax end
    if hunt.noTreatInjuryHP and hp < hunt.noTreatInjuryHP then hunt.noTreatInjuryHP = nil end

    if stance and hunt.inScope and not hunt.readingRoom and not hunt.needsLook
        and not hunt.lowHealthRetreat and not hunt.recovering then
        local desired
        if hunt.grindTurning then
            desired = "defensive"
        elseif not occupied then
            if hunt.huntStance ~= "auto" then
                desired = hunt.huntStance
            elseif party and (party.leader or next(party.followers)) then
                desired = "frenzied"
            end
        end
        if stance.step(desired, now) then return end
    end

    if stepDefense(now, occupied) then return end

    if occupied then
        hunt.pursuit = nil
        if restWithGroup(name, hp, hpMax, fatigue) then return end
        local party = currentParty()
        local checkGroup = not hunt.grindTurning and party and (party.leader or next(party.followers))
        if hunt.needsLook and not hunt.roomReadFailed
            and (hunt.inScope or checkGroup or hunt.treatingWithGroup or seatedGroupmate()) then
            if now >= hunt.lookAfter then lookRoom(now) end
        elseif not hunt.grindTurning and hunt.inScope and not hunt.needsLook then
            if not hunt.returnToCavern(now) then walkNext(true) end
        end
        return
    end
    health = hp / hpMax
    local canCast = data.weapon_readied == false
    local nameKey = normalized(name)
    local profile = characterProfile(nameKey)
    local grindTurning = hunt.grindTurning
    local pursuing = not grindTurning and hunt.pursuit and hunt.pursuit.origin == hunt.room
        and not hunt.pursuit.departed and not hunt.nightScoutPaused and not following and not seatedGroupmate()
    -- Unrelated players are handled above. Do not let the next attack in a
    -- group race the pickup of coins or gear from a kill.
    local canLoot = not grindTurning
    local isDragon = profile.dragonRecovery
    local sitBelow = grindTurning and 0.40 or settings.sitBelow
    local useLayHands = profile.layHands or (grindTurning and cleric)
    local recoverBeforeLook = grindTurning and hunt.inScope and useLayHands
        and (hunt.recovering or health < sitBelow)
    local healingUrgently = useLayHands and (hunt.recovering or ((grindTurning or hunt.target) and health < sitBelow))

    if not hunt.target and hunt.retryTargetAt and now >= hunt.retryTargetAt then
        hunt.retryTargetAt, hunt.needsLook = nil, true
    end
    local fresh = hunt.freshOrkDrops
    if canLoot and hunt.itemLootActive() and hunt.inScope and not hunt.peerRefresh
        and (hunt.containerWork or (fresh and fresh.confirmed and not fresh.checked and hunt.orkContainers[1]
            and not fresh.onGround[hunt.orkContainers[1].keyword])) then
        if lootOrkContainer(now, true) then return end
    end
    if canLoot and hunt.inScope and hunt.pickupStripCoins() then return end
    if hunt.needsLook and not recoverBeforeLook then
        if hunt.roomReadFailed then return end
        if now < hunt.lookAfter then return end
        lookRoom(now)
        return
    end
    if not hunt.inScope then return end

    if hunt.crowdEscape then
        hunt.crowdEscape, hunt.escapeTried = nil, {}
    end

    if canLoot and hunt.refreshInventory then
        hunt.refreshInventory = nil
        -- Reuse a single complete scan for both the recount and packing.
        -- During combat, get just the count and defer packing as usual.
        if hunt.recountPickup and not hunt.containerWork and not hunt.deferPacking()
            and hunt.lairPacking() and hunt.packLairLoot(now) then return end
        if hunt.checkLootCapacity(now) then return end
    end
    if canLoot and lootNext(now, pursuing) then return end
    if hunt.cavernReturn and (hunt.cavernReturn.finished or hunt.cavernReturn.name ~= hunt.targetDescription)
        and hunt.returnToCavern(now) then return end
    if not grindTurning and hunt.inScope and not healingUrgently then
        if hunt.prayer or (hunt.psiVigorReply and now < hunt.psiVigorReply) then return end
        local heartNeedsVigor = profile.groupHealer and fatigue and fatigue < settings.clearRoomFatigue
        if hunt.target and not hunt.roomClear and not hunt.needsLook and (not pursuing or lowFatigue or heartNeedsVigor) then
            if heartNeedsVigor then
                if hunt.recoverFatigue(name, fatigue, canCast, now, true) then return end
            elseif lowFatigue then
                hunt.recoverFatigue(name, fatigue, canCast, now, true)
                return
            elseif isDragon and fatigue and fatigue <= settings.dragonCombatVigorFatigue and canCast
                and now >= math.max(hunt.dragonVigorUntil or 0, hunt.nextVigor)
                and hunt.recoverFatigue(name, fatigue, canCast, now, false) then
                return
            end
        end
    end

    if hunt.diagnosis and now >= hunt.diagnosis.deadline then hunt.diagnosis = nil end
    if hunt.inScope and not (lowFatigue and not grindTurning) and not healingUrgently and not hunt.containerWork and not hunt.diagnosis
        and not hunt.pendingCoinPickup and not hunt.pendingGearPickup then
        hunt.gear:checkShield(data.shield_readied)
        if hunt.gear:step(now) then return end
    end

    if pursuing and not healingUrgently and chaseNext() then return end
    if not grindTurning and hunt.roomClear
        and hunt.recoverClearRoomFatigue(name, fatigue, fatigueMax, canCast, now) then return end
    if restWithGroup(name, hp, hpMax, fatigue) then return end
    local groupHealer = not grindTurning and profile.groupHealer and cleric and withGroup
    if hunt.roomClear and health > settings.emptyRoomGoal then hunt.finishEmergencyHealUp = false end
    local needsRoomTreat = not grindTurning and hunt.roomClear and not hunt.treatingWithGroup
        and (hunt.finishEmergencyHealUp or (hunt.healUpEnabled and not hunt.finishedGroupRest))
        and health <= settings.emptyRoomGoal and not hunt.noTreatInjuryHP
    if not grindTurning and not lowFatigue and restoreFatigueStyle(energy, data.weapon_readied) then return end

    if (grindTurning or hunt.target) and cleric and useLayHands and health < sitBelow and not hunt.recovering then
        hunt.recovering = true
        if grindTurning then
            hunt.immobilizedTarget, hunt.pendingTurn, hunt.rankRecovery, hunt.rangeCommand = nil, nil, nil, nil
            message("GrindTurning is recovering with Lay Hands until 80% HP.")
        else
            message(string.format("Recovering seated until over %g%% HP.", settings.resumeAt * 100))
        end
    end

    if cleric and hunt.recovering then
        if health > settings.resumeAt or (grindTurning and health >= settings.resumeAt) then
            if standing ~= true or sitting == true then
                issue("stand", 2, "stand")
                return
            end
            hunt.recovering = false
            if grindTurning then hunt.immobilizedTarget, hunt.pendingTurn = nil, nil end
        elseif sitting ~= true then
            issue("sit", 2, "sit")
            return
        else
            hunt.recoveryHealth = nil
            hunt.layHands(name)
            return
        end
    end

    if hunt.needsLook then return end
    if hunt.stepChaseInspect(now) then return end
    if grindTurning and grindLootNext(now) then return end
    local canEngage = not grindTurning or hunt.grindAttackEnabled or needsTurn(fatigue)
    local recovery = hunt.rankRecovery
    if canEngage and recovery and recovery.identity == hunt.targetIdentity and recovery.required then
        if ensureRighteousGlobe() then return end
        local direction = recovery.required
        recovery.followedDirections[direction] = true
        recovery.tried, recovery.pending, recovery.required = direction, nil, nil
        issue(direction .. " " .. hunt.target, settings.rangeReplyTimeout, "range", hunt.targetIdentity)
        return
    end

    if groupHealer then
        if careForGroup(groupmates, nameKey, profile, canCast, now) then return end
    end

    if not grindTurning and treatAfterCombat(name, needsRoomTreat, fatigue) then return end

    if not hunt.target then
        if needsRoomTreat and canCast and cleric then
            local spell, waiting = recoverySpell(nameKey, profile.heal, "heal", now)
            if waiting then return end
            if spell then
                if now >= hunt.nextHeal then
                    hunt.nextHeal = now + settings.spellRetry
                    invokeSpell(spell, name, "heal")
                end
                return
            end
        end
    elseif sitting == true or hunt.lyingDown then
        issue("stand", 2, "stand")
        return
    end

    if grindTurning and cleric and canCast and hunt.clericVigorActive and now >= hunt.nextVigor then
        local spell, waiting = recoverySpell(nameKey, profile.vigor, "vigor", now)
        if waiting then return end
        if spell then
            hunt.nextVigor = now + settings.spellRetry
            invokeSpell(spell, name, "vigor")
            return
        end
    end
    if not lowFatigue and hunt.stepWeaponPractice(data) then return end
    if not hunt.target then
        if not grindTurning and hunt.returnFromChase(now) then return end
        if not grindTurning and hunt.roomClear and hunt.tryLairDoor() then return end
        if not grindTurning then walkNext() end
        return
    end
    if not canEngage then return end

    if recovery and recovery.identity == hunt.targetIdentity and (recovery.tried == "retry" or recovery.tried == "both") then
        hunt.rankRecovery = nil
        attackNext(data.weapon_readied, fatigue, now)
    elseif recovery and recovery.identity == hunt.targetIdentity and recovery.pending == "tac" then
        recovery.tried, recovery.pending, recovery.tacDeadline = "tac", nil, now + settings.tacticalReplyTimeout
        issue("tac", settings.rankReplyDelay, "tactical", hunt.targetIdentity)
    elseif recovery and recovery.identity == hunt.targetIdentity and recovery.pending then
        if ensureRighteousGlobe() then return end
        local direction = recovery.pending
        recovery.tried, recovery.pending = direction, nil
        issue(direction .. " " .. hunt.target, settings.rangeReplyTimeout, "range", hunt.targetIdentity)
    elseif recovery and recovery.identity == hunt.targetIdentity and recovery.tried == "tac" then
        if now >= recovery.tacDeadline then
            if recovery.probe then
                -- No rank response. Let an ordinary attack establish range.
                hunt.rankRecovery, hunt.tunnelMisses = nil, 0
                attackNext(data.weapon_readied, fatigue, now)
                return
            end
            if ensureRighteousGlobe() then return end
            recovery.tried = "retreat"
            issue("retreat " .. hunt.target, settings.rangeReplyTimeout, "range", hunt.targetIdentity)
        end
    elseif hunt.rangeCommand then
        if ensureRighteousGlobe() then return end
        local command = hunt.rangeCommand
        hunt.rangeCommand = nil
        issue(command, 2, "range", hunt.targetIdentity)
    else
        attackNext(data.weapon_readied, fatigue, now)
    end
end

function hunt.start(allMobs, readyAt, grindTurning, previous)
    hunt.refreshSpellCatalog()
    local anyArea = allMobs == true
    local data, name = vitals()
    if type(name) ~= "string" or not name:match("^[A-Za-z][A-Za-z'%-]*$") then
        message("Wait for your character name to arrive over GMCP, then try again.")
        return
    end
    if previous and previous.dragonPath then dragonPaths[normalized(name)] = previous.dragonPath end
    if packaged and not hunt.running and not packaged.loadSettings() and packaged.name == "TheHunt" then
        return message("Wait for the character's race and class to load before starting TheHunt.")
    end
    hunt.canTurn = currentClass(name) == "cleric"
    if grindTurning and not hunt.canTurn then
        message("GrindTurning requires the Cleric class.", "GrindTurning")
        return
    end
    if hunt.running and hunt.grindTurning ~= (grindTurning == true) then
        readyAt = math.max(readyAt or 0, hunt.readyAt, hunt.gmcpReadyAt, hunt.textReadyAt)
        hunt.stop("Switching combat modes.")
    end
    if hunt.running then
        if hunt.allMobs == anyArea then message("Already running."); return end
        hunt.allMobs, hunt.needsLook = anyArea, true
        refreshTarget()
        message(huntAreaStatus())
        return
    end
    if packaged and not packaged.claim() then return end
    if GrindShield and GrindShield.isRunning and GrindShield.isRunning() then
        GrindShield.stop(grindTurning and "Stopped for GrindTurning." or "Stopped for TheHunt.")
    end
    if isActive("Hunting", "trigger") > 0 then disableTrigger("Hunting") end
    for _, group in ipairs(competingTriggers) do
        if isActive(group, "trigger", true) > 0 then
            disableTrigger(group)
            hunt.paused[#hunt.paused + 1] = group
        end
    end

    if hunt.character ~= name then hunt.fatigueFallback, hunt.weaponKeyword, hunt.oakContainer = nil, nil, nil end
    hunt.lairLoot = previous and previous.lairLoot or (hunt.character == name and hunt.lairLoot) or nil
    if hunt.lairLoot then
        hunt.lairLoot.scanned, hunt.lairLoot.inventory, hunt.lairLoot.itemCount, hunt.lairLoot.active = nil, nil, nil, nil
        hunt.lairLoot.bagCounts, hunt.lairLoot.rejectedNests = nil, nil
        hunt.lairLoot.rejectedClosed, hunt.lairLoot.retired = nil, nil
        hunt.resetFitChecks(hunt.lairLoot)
    end
    if hunt.character ~= name then hunt.dragonVigorUntil, hunt.dragonDartUntil = nil, nil end
    local class, race = characterIdentity(normalized(name), characterHud(normalized(name)))
    hunt.personalLight = previous and previous.personalLight or (hunt.character == name and hunt.personalLight) or {}
    hunt.personalShield = previous and previous.personalShield or (hunt.character == name and hunt.personalShield) or nil
    hunt.daylightShield = not grindTurning and class == "fighter" and race == "monitanian" and {} or nil
    hunt.character, hunt.room = name, roomId()
    hunt.session = previous and previous.session or {
        started = getEpoch(), character = name, kills = 0, silver = 0, gold = 0, pickups = 0,
        value = 0, unknown = 0, retained = {}, damage = 0, healed = 0, uses = 0, skills = {},
    }
    hunt.stopReason, hunt.session.ended = nil, nil
    hunt.sampleSession(getEpoch(), true)
    hunt.spellCosts = previous and previous.spellCosts or {}
    hunt.postureReply = previous and previous.postureReply or nil
    hunt.retrying = previous and previous.retrying or {}
    hunt.savedBags = previous and previous.savedBags or {}
    hunt.refreshInventory, hunt.inventoryRetry, hunt.inventoryPaused = nil, nil, nil
    hunt.slotEstimate, hunt.slotReportAt, hunt.slotReportRoom = nil, nil, nil
    hunt.lastCommand, hunt.lastRecovery, hunt.exhaustedAt, hunt.lastAttackStyle = nil, nil, nil, nil
    hunt.exhaustedRetry = nil
    hunt.engagedRoom, hunt.engagedIdentity, hunt.styleFallback = nil, nil, nil
    hunt.tunnelMisses, hunt.wanderRank = 0, nil
    hunt.sharedRoom, hunt.shareAll = nil, false
    hunt.rosterChecked, hunt.rosterDeadline = nil, nil
    hunt.allMobs = anyArea
    hunt.keepOakContainers = previous and previous.keepOakContainers or false
    hunt.oakPatrol = previous and previous.oakPatrol
    if not grindTurning and anyArea and hunt.oakPatrol == nil then
        local room = gmcp and gmcp.Room and gmcp.Room.Info
        if hunt.inOrkLair(hunt.room) then hunt.oakPatrol = hunt.newOakPatrol("lair")
        elseif room and hunt.isOakRoom(room.name) then hunt.oakPatrol = hunt.newOakPatrol("oak") end
    end
    hunt.weaponPractice = previous and (previous.weaponPractice or previous.yardPractice) or nil
    hunt.practiceStyle = previous and previous.practiceStyle or nil
    if hunt.weaponPractice then
        hunt.weaponPractice.inventory, hunt.weaponPractice.pending, hunt.weaponPractice.removedHeld = nil, nil, nil
    end
    hunt.grindTurning = grindTurning == true
    hunt.notTurnable = {}
    hunt.walk = not grindTurning and allMobs and hunt.walkPreference == true
    hunt.lastDirection, hunt.pendingDirection, hunt.roomTitle = nil, nil, nil
    hunt.scoutScan, hunt.scoutRetryAt, hunt.scoutResyncAt = nil, nil, nil
    hunt.daylightPeriod = previous and previous.daylightPeriod or hunt.daylightPeriod
    hunt.nightScoutPaused = nil
    hunt.scoutPatrol = previous and previous.scoutPatrol or { recent = hunt.room and { hunt.room } or {}, links = {} }
    hunt.skippedChaseExits = {}
    hunt.scoutPassingThrough = previous and previous.room == hunt.room and previous.scoutPassingThrough
    hunt.loopExits = previous and previous.confirmedLoopExits or {}
    hunt.yardBlockedExits, hunt.yardCombat, hunt.yardCombatMissed = nil, nil, nil
    hunt.defendRequests, hunt.defendAfter, hunt.defendReply = {}, {}, nil
    hunt.crowdEscape, hunt.escapeTried = nil, {}
    hunt.lowHealthRetreat = previous and previous.lowHealthRetreat or nil
    hunt.heartRecovery = previous and previous.heartRecovery or nil
    hunt.finishEmergencyHealUp = previous and previous.finishEmergencyHealUp or false
    hunt.pursuit = nil
    hunt.chaseReturns = previous and previous.room == hunt.room and previous.chaseReturns or {}
    hunt.cavernReturn = previous and previous.room == hunt.room and previous.cavernReturn or nil
    hunt.running, hunt.needsLook = true, true
    hunt.inScope, hunt.readingRoom, hunt.roomClear = false, false, false
    hunt.otherPlayers, hunt.sawOtherPlayer = false, false
    hunt.roomPlayers, hunt.playerList, hunt.restingRoomPlayers, hunt.roomHealers = nil, nil, {}, {}
    local sameRoom = previous and previous.room == hunt.room
    hunt.runIns = sameRoom and previous.runIns or {}
    hunt.runInSlots, hunt.departedPlayers, hunt.arrivedPlayers = {}, {}, {}
    hunt.recovering, hunt.clericVigorActive, hunt.treating = false, false, false
    hunt.treatingWithGroup, hunt.finishedGroupRest = false, false
    hunt.noTreatInjuryHP = nil
    hunt.treatReply = previous and previous.treatReply or nil
    hunt.stripReply = previous and previous.stripReply or nil
    hunt.pendingRecovery, hunt.recoveryHealth = nil, nil
    hunt.recoveryQueueReply, hunt.recoveryResetUsed = nil, false
    hunt.gearInventoryFull = previous and previous.gearInventoryFull or false
    hunt.lootInventoryCount = nil
    hunt.fixedGroundLoot = previous and previous.fixedGroundLoot or {}
    hunt.swapTarget, hunt.swapTried = nil, nil
    hunt.lyingDown = false
    hunt.knockedDown = previous and previous.knockedDown or false
    hunt.lastPosition = tonumber(data.position)
    if hunt.knockedDown then
        standing, sitting, hunt.lyingDown = false, false, true
    elseif hunt.lastPosition == 0 or hunt.lastPosition == 2 then
        standing, sitting = hunt.lastPosition == 0, hunt.lastPosition == 2
    end
    hunt.target, hunt.rangeCommand, hunt.lastRoundtime, hunt.mobList = nil, nil, nil, nil
    resetRoomActions()
    hunt.snarlingCorpses = previous and previous.snarlingCorpses or {}
    hunt.lastDiagnosisAt = nil
    hunt.diagnosisRoster, hunt.diagnosisJoinPending = nil, {}
    hunt.nextHeal, hunt.nextVigor = 0, 0
    hunt.fatigueResting = previous and previous.fatigueResting or false
    if hunt.fatigueResting then standing, sitting, hunt.lyingDown = false, false, true end
    hunt.fatigueRestRequest = nil
    hunt.psiVigorKnown = previous and previous.psiVigorKnown
    hunt.nextPsiPowerCheck = previous and previous.nextPsiPowerCheck or 0
    hunt.psiPowerRequest = nil
    hunt.psiVigorReply = previous and previous.psiVigorReply
    hunt.psiVigorRetry = previous and previous.psiVigorRetry
    hunt.prayer = previous and previous.prayer or nil
    hunt.nextStrengthen = previous and previous.nextStrengthen or 0
    hunt.strengthenSucceeded = previous and previous.strengthenSucceeded or false
    hunt.nextStrengthenReligion, hunt.clearFatigueNotice = nil, nil
    hunt.groupSpellRetry = { heal = {}, vigor = {} }
    hunt.nextTacticalCheck, hunt.nextSkillCheck, hunt.nextCorridorCheck, hunt.nextReligionCheck = 0, 0, 0, 0
    hunt.touchRankDeadline = nil
    hunt.nextDragonCheck, hunt.spellUnavailableNoticeAt = 0, nil
    hunt.nextRuneCheck, hunt.runeCheckUntil, hunt.pendingRuneCast = 0, nil, nil
    hunt.runeBlockedUntil = {}
    hunt.readyAt, hunt.gmcpReadyAt, hunt.textReadyAt, hunt.lookAfter = readyAt or 0, 0, 0, 0
    updateRoundtime(data.roundtime)
    hunt.gear = gearReplacement.new(objectKeywords, function(command, _, delay)
        issue(command, delay, "gear replacement")
    end, function()
        if hunt.lastAction == "gear replacement" then releaseActionDelay() end
    end, message)
    if previous then
        hunt.oakContainer = previous.oakContainer
        hunt.gear:restore(previous.gear)
        hunt.walk, hunt.lastDirection = previous.walk, previous.lastDirection
        hunt.shareAll, hunt.namedHealer = previous.shareAll, previous.namedHealer
        if previous.room == hunt.room then
            hunt.sharedRoom = previous.sharedRoom
            hunt.treating = previous.treating or false
            hunt.treatingWithGroup, hunt.finishedGroupRest = previous.treatingWithGroup, previous.finishedGroupRest
            hunt.pickupRequest, hunt.containerWork = previous.pickupRequest, previous.containerWork
            -- An older release can hand over an inventory scan halfway through.
            if hunt.containerWork and hunt.containerWork.stage == "inventory" and hunt.containerWork.waiting
                and hunt.containerWork.slots == nil then
                hunt.containerWork.invalidReport = true
            end
            hunt.rogueStow = previous.rogueStow
            hunt.lootSwap, hunt.swapTried, hunt.swapTarget = previous.lootSwap, previous.swapTried, previous.swapTarget
            hunt.autoDroppedLoot = previous.autoDroppedLoot or {}
            hunt.strippedCorpses = previous.strippedCorpses or previous.externalStrips or {}
            if not hunt.grindTurning then rememberSnarlingCorpses() end
        end
        hunt.party = previous.party
        hunt.righteousGlobe = previous.righteousGlobe
        hunt.fatigueFallback, hunt.weaponKeyword = previous.fatigueFallback, previous.weaponKeyword
        hunt.dragonVigorUntil = previous.dragonVigorUntil
        hunt.dragonDartUntil = previous.dragonDartUntil
        hunt.recovering, hunt.clericVigorActive = previous.recovering, previous.clericVigorActive
    end
    if grindTurning then
        local mode = hunt.grindAttackEnabled and "Turn undead, then attack with wset." or "Attacking off."
        message("GrindTurning started. " .. mode .. " Type grindturning stop to stop.")
    else
        syncWset()
        message(huntAreaStatus() .. (hunt.walk and " Auto-walk on." or " Auto-walk off.")
            .. " Type thehunt stop to stop.")
    end
    hunt.beginBackpacks()
    hunt.timer = tempTimer(0.125, tick, true)
    tick()
end

function hunt.recoveryState()
    if not hunt.running then return end
    return {
        room = hunt.room, allMobs = hunt.allMobs, grindTurning = hunt.grindTurning,
        readyAt = math.max(hunt.readyAt, hunt.gmcpReadyAt, hunt.textReadyAt, hunt.lootReadyAt),
        walk = hunt.walk, lastDirection = hunt.lastDirection, shareAll = hunt.shareAll,
        confirmedLoopExits = hunt.loopExits,
        lowHealthRetreat = hunt.lowHealthRetreat,
        heartRecovery = hunt.heartRecovery,
        finishEmergencyHealUp = hunt.finishEmergencyHealUp,
        sharedRoom = hunt.sharedRoom, namedHealer = hunt.namedHealer, party = hunt.party,
        righteousGlobe = hunt.righteousGlobe, fatigueFallback = hunt.fatigueFallback,
        weaponKeyword = hunt.weaponKeyword, recovering = hunt.recovering, weaponPractice = hunt.weaponPractice,
        practiceStyle = hunt.practiceStyle,
        pickupRequest = hunt.pickupRequest, containerWork = hunt.containerWork,
        rogueStow = hunt.rogueStow,
        oakContainer = hunt.oakContainer,
        lairLoot = hunt.lairLoot,
        keepOakContainers = hunt.keepOakContainers,
        oakPatrol = hunt.oakPatrol,
        scoutPatrol = hunt.scoutPatrol, scoutPassingThrough = hunt.scoutPassingThrough,
        daylightPeriod = hunt.daylightPeriod, personalLight = hunt.personalLight, personalShield = hunt.personalShield,
        chaseReturns = hunt.chaseReturns, cavernReturn = hunt.cavernReturn,
        runIns = hunt.runIns,
        gearInventoryFull = hunt.gearInventoryFull, lootSwap = hunt.lootSwap, fixedGroundLoot = hunt.fixedGroundLoot,
        swapTried = hunt.swapTried, swapTarget = hunt.swapTarget, autoDroppedLoot = hunt.autoDroppedLoot,
        strippedCorpses = hunt.strippedCorpses,
        snarlingCorpses = hunt.snarlingCorpses,
        clericVigorActive = hunt.clericVigorActive, gear = hunt.gear:snapshot(),
        treating = hunt.treating,
        treatingWithGroup = hunt.treatingWithGroup, finishedGroupRest = hunt.finishedGroupRest,
        session = hunt.session, postureReply = hunt.postureReply, retrying = hunt.retrying, spellCosts = hunt.spellCosts,
        savedBags = hunt.savedBags,
        treatReply = hunt.treatReply,
        stripReply = hunt.stripReply,
        fatigueResting = hunt.fatigueResting,
        dragonVigorUntil = hunt.dragonVigorUntil,
        dragonDartUntil = hunt.dragonDartUntil,
        dragonPath = dragonPaths[normalized(hunt.character)],
        psiVigorKnown = hunt.psiVigorKnown, nextPsiPowerCheck = hunt.nextPsiPowerCheck,
        psiVigorReply = hunt.psiVigorReply, psiVigorRetry = hunt.psiVigorRetry,
        knockedDown = hunt.knockedDown,
        prayer = hunt.prayer, nextStrengthen = hunt.nextStrengthen, strengthenSucceeded = hunt.strengthenSucceeded,
    }
end

function hunt.resume(previous)
    if previous then
        hunt.start(previous.allMobs, previous.readyAt, previous.grindTurning, previous)
    else
        hunt.start(true, nil, packaged and packaged.name == "GrindTurning")
    end
end

local function turnStatus()
    local _, name = vitals()
    if currentClass(name) ~= "cleric" then return "Turn Undead off (requires Cleric)." end
    return (hunt.grindTurning or hunt.turnEnabled) and "Turn Undead on." or "Turn Undead off."
end

local function groupStatus()
    return hunt.groupEnabled and "Group combat on." or "Group combat off."
end

local function shareRoom(value)
    if value == "off" or (value == "" and hunt.shareAll) then
        hunt.sharedRoom, hunt.shareAll = nil, false
        message("Room sharing off.")
    elseif value == "status" then
        local shared = hunt.sharedRoom
        message(hunt.shareAll and "Room sharing on for anyone."
            or (shared and ("Sharing this room with " .. shared.displayName .. ".") or "Room sharing off."))
    elseif not hunt.running or not roomId() then
        message("Start TheHunt in the room you want to share, then run thehunt share.")
    elseif value == "" or value == "on" then
        hunt.sharedRoom, hunt.shareAll = nil, true
        message("Room sharing on for anyone until you turn it off or stop TheHunt.")
    elseif not value:match("^" .. characterWord .. "$") or value == normalized(hunt.character) then
        message("Use thehunt share, thehunt share on|off, or thehunt share NAME.")
    else
        onRoomChange()
        local displayName = value:gsub("^%l", string.upper)
        hunt.sharedRoom, hunt.shareAll = { room = hunt.room, name = value, displayName = displayName }, false
        message("Sharing this room with " .. displayName .. " until you leave or stop TheHunt.")
    end
end

local function updateHuntLoot()
    hunt.lootEnabled = hunt.coinsEnabled or hunt.itemsEnabled
    if not hunt.running or hunt.grindTurning then return end
    if not hunt.coinsEnabled then hunt.loot.coin, hunt.confirmedStripLoot = nil, nil end
    if not hunt.itemsEnabled then
        for keyword in pairs(hunt.loot) do
            if keyword ~= "coin" then hunt.loot[keyword] = nil end
        end
        hunt.lootOrder, hunt.orkContainers, hunt.freshOrkDrops, hunt.rogueStow = {}, {}, nil, nil
        hunt.savedBags = {}
        if hunt.containerWork and not hunt.containerWork.waiting then hunt.containerWork = nil end
        hunt.strippedItems = {}
    end
    if not hunt.lootEnabled then
        hunt.collectDrops, hunt.groundText = false, nil
    end
    hunt.checkLoot = hunt.lootEnabled
end

local function huntLootStatus()
    return "Looting " .. (hunt.lootEnabled and "on." or "off.")
        .. "\nCorpse stripping " .. (hunt.stripEnabled and "on." or "off.")
        .. "\nCoin pickup " .. (hunt.coinsEnabled and "on." or "off.")
        .. "\nItem pickup " .. (hunt.itemsEnabled
            and (hunt.gearInventoryFull and "on (one inventory slot reserved)." or "on.") or "off.")
end

-- Register new switches here to give them the same toggle and on/off commands.
local huntToggles = {
    backpack = {
        field = "backpackEnabled",
        status = function()
            if not hunt.backpackEnabled then return "Backpack storage off." end
            if not (DGCore and DGCore.modules and DGCore.modules.huntPacks) then
                return "Backpack storage needs DGCore. Run dgcore update."
            end
            return "Backpack storage on. Open your backpacks before starting. Enable items and turn breakbags off."
        end,
        changed = function(enabled)
            if not enabled then hunt.packSession = nil
            elseif hunt.running then hunt.beginBackpacks() end
        end,
    },
    breakbags = {
        field = "breakBagsEnabled",
        status = function() return hunt.breakBagsEnabled and "Break empty loot bags on." or "Break empty loot bags off." end,
    },
    turn = {
        field = "turnEnabled",
        available = function()
            local _, name = vitals()
            return currentClass(name) == "cleric"
        end,
        status = turnStatus,
    },
    walking = {
        field = "walk",
        status = function()
            if not hunt.running then return hunt.walkPreference and "Auto-walk on for next hunt." or "Auto-walk off for next hunt." end
            return hunt.walk and "Auto-walk on." or "Auto-walk off."
        end,
    },
    scout = {
        field = "scoutEnabled",
        status = function()
            if not hunt.scoutEnabled then return "Exit scouting off." end
            return hunt.scoutBlockedAtNight() and "Exit scouting paused at night." or "Exit scouting on."
        end,
        changed = function() hunt.scoutRetryAt = nil end,
    },
    rotate = {
        field = "weaponRotationEnabled",
        status = function()
            if hunt.weaponRotationEnabled == nil then return "Weapon rotation automatic in the Practice Yard." end
            return hunt.weaponRotationEnabled and "Weapon rotation on." or "Weapon rotation off."
        end,
    },
    monlimit = {
        field = "monLimitEnabled",
        status = function()
            return ("Monster limit %s. Maximum %d living monsters."):format(
                hunt.monLimitEnabled and "on" or "off", hunt.monLimit)
        end,
    },
    group = {
        field = "groupEnabled", status = groupStatus,
        changed = function() hunt.rosterChecked, hunt.rosterDeadline = nil, nil end,
    },
    crowd = {
        field = "crowdEnabled",
        status = function()
            return ("Group retreat %s (%d+ living mobs without a healer)."):format(
                hunt.crowdEnabled and "on" or "off", settings.crowdRetreatAt)
        end,
        changed = function(enabled)
            if not enabled and hunt.crowdEscape then
                hunt.crowdEscape = nil
                if not hunt.lowHealthRetreat then hunt.escapeTried = {} end
            end
            if hunt.scoutScan and not hunt.scoutScan.pursuit then hunt.scoutScan.discard = true end
        end,
    },
    healup = {
        field = "healUpEnabled",
        status = function() return hunt.healUpEnabled and "Heal up to 85% on." or "Heal up to 85% off." end,
    },
    strip = {
        field = "stripEnabled",
        status = function() return hunt.stripEnabled and "Corpse stripping on." or "Corpse stripping off." end,
        changed = function(enabled)
            if not hunt.running or hunt.grindTurning then return end
            hunt.inspectBodies = nil
            if enabled then hunt.needsLook = true else hunt.corpse = nil end
        end,
    },
    coins = {
        field = "coinsEnabled",
        status = function() return hunt.coinsEnabled and "Coin pickup on." or "Coin pickup off." end,
        changed = updateHuntLoot,
    },
    items = {
        field = "itemsEnabled",
        status = function() return hunt.itemsEnabled and "Item pickup on." or "Item pickup off." end,
        changed = updateHuntLoot,
    },
}
huntToggles.walk = huntToggles.walking

local grindToggles = {
    group = {
        field = "grindGroupEnabled",
        status = function() return hunt.grindGroupEnabled and "Group combat on." or "Group combat off." end,
    },
    attack = {
        field = "grindAttackEnabled",
        status = function() return hunt.grindAttackEnabled and "Attacking on." or "Attacking off." end,
        changed = function(enabled)
            if not enabled and hunt.grindTurning and hunt.lastAction == "attack" then
                hunt.rankRecovery, hunt.rangeCommand = nil, nil
            end
        end,
    },
    coins = {
        field = "grindCoinsEnabled",
        status = function()
            if not hunt.grindCoinsEnabled then return "Coin pickup off." end
            return hunt.gearInventoryFull and "Coin pickup on (silver only while inventory is full)." or "Coin pickup on."
        end,
        changed = function(enabled)
            if not hunt.grindTurning then return end
            hunt.groundCoins, hunt.pendingCoinPickup = {}, nil
            if enabled then hunt.needsLook = true end
        end,
    },
    items = {
        field = "grindItemsEnabled",
        status = function()
            if not hunt.grindItemsEnabled then return "Item pickup off." end
            return hunt.gearInventoryFull and "Item pickup on (paused while inventory is full)." or "Item pickup on."
        end,
        changed = function(enabled)
            if not hunt.grindTurning then return end
            hunt.groundGear, hunt.pendingGearPickup, hunt.skippedGear = {}, nil, {}
            if enabled then hunt.needsLook = true end
        end,
    },
    strip = {
        field = "grindStripEnabled",
        status = function() return "Skeleton corpse stripping " .. (hunt.grindStripEnabled and "on." or "off.") end,
        changed = function(enabled)
            if not hunt.grindTurning then return end
            hunt.corpse, hunt.grindCorpse = nil, nil
            if enabled then hunt.needsLook = true end
        end,
    },
}

local function setHuntToggle(toggle, enabled)
    if toggle.field == "itemsEnabled" and (hunt.inventoryPaused or hunt.inventoryRetry) then
        hunt.inventoryRetry, hunt.inventoryPaused = nil, nil
        if enabled and hunt.running then hunt.needsLook = true end
    end
    if hunt[toggle.field] == enabled then return end
    hunt[toggle.field] = enabled
    if toggle.changed then toggle.changed(enabled) end
end

local function showStatusBox(grindCommand)
    local active = hunt.running and hunt.grindTurning == grindCommand
    local state, detail = "STOPPED", nil
    if active then
        state = "RUNNING"
        if hunt.lowHealthRetreat then
            state, detail = "RECOVERING", (hunt.lowHealthRetreat.monLimit and "Monster limit. " or "Low HP. ")
                .. (hunt.roomClear and not hunt.recoveryMobPresent and "Healing here to above 85%."
                    or "Emergency movement to a mob-free room.")
        elseif hunt.heartRecovery then
            state, detail = "RECOVERING", "Lay Hands here until over 80% HP."
        elseif hunt.crowdEscape then state, detail = "WAITING", "Too many mobs without a group healer."
        elseif hunt.knockedDown then state, detail = "RECOVERING", "Standing after a fall."
        elseif hunt.treatingWithGroup then state, detail = "RECOVERING", "Resting with the group."
        elseif roomOccupied() then
            local party = currentParty()
            detail = hunt.walk and not (party and party.leader) and "Another player is here. Walking only."
                or "Another player is in the room."
            state = "PAUSED"
        elseif hunt.roomReadFailed then state, detail = "PAUSED", "Room view incomplete. Use look or move."
        elseif hunt.recoveryQueueReply and hunt.recoveryQueueReply.warned then
            state, detail = "PAUSED", "Queue clear unconfirmed. Use q c to resync."
        elseif hunt.scoutResyncAt then state, detail = "WAITING", "Refreshing after an incomplete exit scan."
        elseif hunt.scoutScan and not hunt.scoutScan.complete then
            local pursuit = hunt.scoutScan.pursuit
            state, detail = "WAITING", pursuit and ("Checking %s before chasing."):format(pursuit.direction)
                or ("Scouting exit %d of %d."):format(hunt.scoutScan.index, #hunt.scoutScan.exits)
        elseif not hunt.inScope or hunt.readingRoom or hunt.lookDeadline then state, detail = "WAITING", "Reading the room."
        elseif hunt.recovering or hunt.clericVigorActive or hunt.treating then state = "RECOVERING"
        else
            local now = getEpoch()
            local roundtime = math.max(hunt.textReadyAt, hunt.gmcpReadyAt) - now
            if roundtime > 0 then state, detail = "WAITING", ("Game roundtime %.1fs."):format(roundtime)
            elseif hunt.attackReply or hunt.rangeReply then state, detail = "WAITING", "Waiting for a combat reply."
            elseif hunt.scoutEnabled and not hunt.nightScoutPaused and (hunt.scoutRetryAt or 0) > now then
                state, detail = "WAITING", "Checking nearby rooms again shortly."
            end
        end
    end
    local color = state == "RUNNING" and "green" or state == "STOPPED" and "red" or "yellow"
    local rows = { { "Session", state, color } }
    if detail then rows[#rows + 1] = { "Activity", detail } end
    if active then
        rows[#rows + 1] = { "Target", hunt.target or "None" }
        local gearStatus = hunt.gear:status()
        if gearStatus then rows[#rows + 1] = { "Gear", gearStatus, "yellow" } end
    end
    local _, name = vitals()
    local _, class, race, path = characterProfile(normalized(name))
    rows[#rows + 1] = { "Profile", combatProfiles.describe(class, race, path) }
    local style = wsetStatus():gsub("^wset ", ""):gsub(" %-> ", " / ")
    rows[#rows + 1] = { "Attack style", style }
    if active and hunt.styleFallback then rows[#rows + 1] = { "Temporary fallback", hunt.styleFallback.to, "yellow" } end
    if stance then
        local current, eligible = stance.status()
        rows[#rows + 1] = { "Stance eligible", eligible }
        rows[#rows + 1] = { "Combat stance", current }
        if not grindCommand then rows[#rows + 1] = { "Hunting stance", stance.label(hunt.huntStance) } end
    end
    if grindCommand then
        rows[#rows + 1] = { "Attacking", hunt.grindAttackEnabled }
        rows[#rows + 1] = { "Group combat", hunt.grindGroupEnabled }
        rows[#rows + 1] = { "Corpse stripping", hunt.grindStripEnabled }
        rows[#rows + 1] = { "Coin pickup", hunt.grindCoinsEnabled }
        rows[#rows + 1] = { "Item pickup", hunt.grindItemsEnabled }
    else
        local patrol = hunt.oakPatrol
        rows[#rows + 1] = { "Area", patrol and (patrol.kind == "lair" and "Ork Lair (7953–7963)" or "Oak Woods and clearings") or "Any area" }
        if packaged and packaged.monsterSource then rows[#rows + 1] = { "Monster catalog", packaged.monsterSource() } end
        if active and hunt.crystalCavern(hunt.roomTitle, hunt.room) then
            rows[#rows + 1] = { "Local targets", "Spiders + crazed miner" }
        end
        rows[#rows + 1] = { "Target mode", hunt.targetMode }
        rows[#rows + 1] = { "Walking", (not hunt.running and hunt.walkPreference == true) or (hunt.running and hunt.walk == true) }
        if hunt.scoutEnabled and hunt.scoutBlockedAtNight() then
            rows[#rows + 1] = { "Exit scouting", "Paused at night", "yellow" }
        else
            rows[#rows + 1] = { "Exit scouting", hunt.scoutEnabled }
        end
        local rotating = hunt.weaponRotationEnabled
        if rotating == nil then rotating = "Practice Yard only" end
        rows[#rows + 1] = { "Weapon rotation", rotating }
        rows[#rows + 1] = { "Turn Undead", class == "cleric" and hunt.turnEnabled == true }
        rows[#rows + 1] = { "Group combat", hunt.groupEnabled }
        rows[#rows + 1] = { ("Group retreat (%d+)"):format(settings.crowdRetreatAt), hunt.crowdEnabled }
        rows[#rows + 1] = { "Room sharing", hunt.shareAll or hunt.sharedRoom ~= nil }
        rows[#rows + 1] = { "Monster limit", hunt.monLimitEnabled }
        rows[#rows + 1] = { "Max living monsters", hunt.monLimit }
        rows[#rows + 1] = { "Coin pickup", hunt.coinsEnabled }
        rows[#rows + 1] = { "Item pickup", active and hunt.inventoryPaused and "Paused (inventory)" or hunt.itemsEnabled }
        if active and hunt.itemsEnabled then
            local count = hunt.lootInventoryCount
            rows[#rows + 1] = { "Loot slots used", count and ("%d/%d"):format(count, settings.lootSlotLimit)
                or "Awaiting inventory", hunt.gearInventoryFull and "yellow" or nil }
        end
        rows[#rows + 1] = { "Break empty loot bags", hunt.breakBagsEnabled }
        local packStatus = hunt.backpackEnabled == true
        if packStatus and (not hunt.itemLootActive() or hunt.breakBagsEnabled or active and not hunt.packSession) then
            packStatus = "Paused"
        end
        rows[#rows + 1] = { "Backpack storage", packStatus }
        local bags = hunt.packSession
        if bags and bags.total then
            rows[#rows + 1] = { "Backpack check", bags.checked.."/"..bags.total.." checked" }
        end
        rows[#rows + 1] = { "Corpse stripping", hunt.stripEnabled }
        rows[#rows + 1] = { "Heal up to 85%", hunt.healUpEnabled }
        local enabled, slot = hunt.vigorPreference(name)
        rows[#rows + 1] = { "Self Vigor", enabled }
        rows[#rows + 1] = { "Vigor slot", hunt.vigorLabel(name, slot) }
        if hunt.sharedRoom then rows[#rows + 1] = { "Sharing with", hunt.sharedRoom.displayName } end
        if hunt.namedHealer then rows[#rows + 1] = { "Group healer", hunt.namedHealer } end
        local party = currentParty()
        local resting = seatedGroupmate()
        if party and party.leader then rows[#rows + 1] = { "Following", party.leader } end
        if party and next(party.followers) then
            local names = {}
            for follower in pairs(party.followers) do names[#names + 1] = follower end
            table.sort(names)
            rows[#rows + 1] = { "Followers", table.concat(names, ", ") }
        end
        if resting then rows[#rows + 1] = { "Waiting to move", resting .. " is resting.", "yellow" } end
    end
    packaged.statusBox(grindCommand and "GrindTurning" or "TheHunt", packaged.version, rows)
end

function hunt.command(action, commandName)
    action = (action or ""):lower():match("^%s*(.-)%s*$"):gsub("%s+", " ")
    local grindCommand = commandName == "grindturning"
    if action == "stats" and not grindCommand then return hunt.showStats() end
    if action == "debug" and not grindCommand then return hunt.showDebug() end
    if action == "status" and packaged and packaged.statusBox then return showStatusBox(grindCommand) end
    if action == "" then
        action = hunt.running and hunt.grindTurning == grindCommand and "stop" or "start"
    end
    local command, value = action:match("^(%S+) ?(.*)$")
    if command == "vigor" and not grindCommand and packaged and packaged.saveVigor then
        return hunt.configureVigor(value)
    end
    local combinedLootCommand = command == "loot" or command == "looting"
    if combinedLootCommand then
        local category, setting = value:match("^(%S+) ?(.*)$")
        if category == "coin" then category = "coins" end
        if category == "coins" or category == "items" then
            command, value = category, setting
            combinedLootCommand = false
        end
    end
    local toggles = grindCommand and grindToggles or huntToggles
    local toggle = toggles[command]
    local validToggle = toggle and (value == "" or value == "on" or value == "off")
    if action == "help" then
        if grindCommand then
            message("grindturning toggles the session. Explicit commands: start, stop, status, help.\n"
                .. "Toggles: attack, group, loot coins, loot items, strip. Add on or off to set a toggle.\n"
                .. "Use wset to select the attack style.", "GrindTurning")
        else
            message("thehunt toggles the session. Explicit commands: start, stop, status, stats, debug, help.\n"
                .. "Toggles: turn, walking, scout, rotate, monlimit, group, crowd, share, loot, loot coins, loot items, strip, healup, breakbags, backpack. Add on or off to set a toggle.\n"
                .. "Use thehunt vigor NUMBER|auto|on|off|status for your own Vigor. A bare vigor toggles it.\n"
                .. "Use thehunt crowd [on|off] for group retreat at 5+ living mobs without a healer. Defaults off. Monlimit takes precedence.\n"
                .. "Use thehunt monlimit NUMBER to set the maximum living monsters.\n"
                .. "Use thehunt stance auto|normal|aggressive|frenzied|careful|defensive. Short names work too.\n"
                .. "Use thehunt area lair|oak|any|auto to choose a patrol area.\n"
                .. "Other commands: targets undead|living|both, healer NAME|off, share NAME, wset.")
        end
    elseif grindCommand and action == "start" then
        hunt.start(true, nil, true)
    elseif grindCommand and action == "stop" and not (hunt.running and hunt.grindTurning) then
        message("GrindTurning is stopped.", "GrindTurning")
    elseif commandName == "thehunt" and action == "stop" and hunt.running and hunt.grindTurning then
        message("TheHunt is stopped. GrindTurning is active.", "TheHunt")
    elseif commandName == "thehunt" and action == "status" and hunt.running and hunt.grindTurning then
        message("TheHunt is stopped. Use grindturning status for the active session.", "TheHunt")
    elseif grindCommand and action == "status" and not (hunt.running and hunt.grindTurning) then
        message(table.concat({ "GrindTurning is stopped. Type grindturning to start.",
            grindToggles.attack.status(), grindToggles.group.status(), grindToggles.coins.status(), grindToggles.items.status(),
            grindToggles.strip.status() }, "\n"), "GrindTurning")
    elseif combinedLootCommand and (value == "" or value == "on" or value == "off") then
        local anyEnabled = hunt[toggles.coins.field] or hunt[toggles.items.field]
            or (not grindCommand and hunt.stripEnabled)
        local enabled = value == "on" or (value == "" and not anyEnabled)
        setHuntToggle(toggles.coins, enabled)
        setHuntToggle(toggles.items, enabled)
        if not grindCommand then setHuntToggle(toggles.strip, enabled) end
        message(grindCommand and (toggles.coins.status() .. "\n" .. toggles.items.status()) or huntLootStatus(),
            grindCommand and "GrindTurning" or "TheHunt")
    elseif (grindCommand and action ~= "status" and action ~= "stop" and command ~= "share" and not validToggle)
        or (hunt.grindTurning and (command == "turn" or command == "walking" or command == "walk" or command == "targets" or command == "monlimit" or command == "crowd" or command == "area" or command == "rotate" or command == "scout")) then
        message("Use grindturning start, stop, status, attack, group, share, loot coins, loot items, or strip. Use wset to select the attack style.")
    elseif validToggle then
        if not toggle.available or toggle.available() then
            local current = hunt[toggle.field]
            if toggle.field == "walk" and not hunt.running then current = hunt.walkPreference end
            if command == "rotate" and current == nil then current = hunt.inMercenaryYard() end
            local enabled = value == "on" or (value == "" and not current)
            if toggle.field == "walk" then hunt.walkPreference = enabled end
            setHuntToggle(toggle, enabled)
        end
        message(toggle.status(), grindCommand and "GrindTurning" or "TheHunt")
    elseif command == "stance" and stance then
        if value ~= "" and value ~= "status" then
            local selected = stance.resolve(value)
            if not selected then
                message("Use thehunt stance auto, normal, aggressive, frenzied, careful, or defensive.")
                return
            end
            hunt.huntStance = selected
        end
        message("Hunting stance: " .. stance.label(hunt.huntStance) .. ".")
    elseif command == "area" and commandName == "thehunt" then
        if not hunt.running or not hunt.allMobs then message("Start TheHunt before selecting an area."); return end
        if value == "oak" then
            if not hunt.oakPatrol or hunt.oakPatrol.kind == "lair" then hunt.oakPatrol = hunt.newOakPatrol("oak") end
        elseif value == "lair" or value == "ork lair" then
            if not hunt.oakPatrol or hunt.oakPatrol.kind ~= "lair" then hunt.oakPatrol = hunt.newOakPatrol("lair") end
        elseif value == "any" then
            hunt.oakPatrol = false
        elseif value == "auto" then
            hunt.oakPatrol = nil
        elseif value ~= "" then
            message("Use thehunt area lair, oak, any, or auto.")
            return
        end
        if value ~= "" then refreshTarget(); hunt.needsLook = true end
        message(huntAreaStatus())
    elseif command == "monlimit" then
        local limit = value:match("^%d+$") and tonumber(value)
        if limit and limit <= 9999 then
            hunt.monLimit = limit
            message(huntToggles.monlimit.status())
        else
            message("Use thehunt monlimit on, off, or a whole number from 0 to 9999.")
        end
    elseif action == "start" then hunt.start(commandName == "thehunt")
    elseif action == "start all" then hunt.start(true)
    elseif action == "stop" then
        if hunt.running then hunt.stop() else message("Already stopped.") end
    elseif command == "healer" and (value == "" or value:match("^" .. characterWord .. "$")) then
        if value == "off" then hunt.namedHealer = nil
        elseif value ~= "" then hunt.namedHealer = value end
        message(hunt.namedHealer and "Designated group healer: " .. hunt.namedHealer .. "."
            or "Using class and room titles to identify group healers.")
    elseif command == "share" then
        if hunt.grindTurning then message("GrindTurning can run with other players present.")
        else shareRoom(value) end
    elseif command == "targets" and (value == "" or value == "undead" or value == "living"
        or value == "non-undead" or value == "both") then
        if value == "non-undead" then value = "living" end
        if value ~= "" and value ~= hunt.targetMode then
            hunt.targetMode = value
            if hunt.running then refreshTarget() end
        end
        message("Targets: " .. hunt.targetMode .. ".")
    elseif action == "status" then
        local status
        if not hunt.running then status = "Stopped."
        elseif hunt.lowHealthRetreat then
            status = (hunt.lowHealthRetreat.monLimit and "Monster limit retreat. " or "Low-HP retreat. ")
                .. "Finding a clear room and recovering above 85%."
        elseif hunt.heartRecovery then status = "Using Lay Hands here until over 80% HP."
        elseif hunt.crowdEscape then status = "Too many living mobs without a group healer. Waiting to leave."
        elseif hunt.treatingWithGroup then status = "Taking a recovery break with the group."
        elseif roomOccupied() then
            local party = currentParty()
            status = hunt.walk and not (party and party.leader) and "Another player is in the room. Walking only."
                or "Paused while another player is in the room."
        elseif hunt.roomReadFailed then status = "Room view incomplete after retry. Send look or move to refresh it."
        elseif hunt.recoveryQueueReply and hunt.recoveryQueueReply.warned then status = "Queue clear was not confirmed. Send q c to resync."
        elseif not hunt.inScope or hunt.readingRoom or hunt.lookDeadline then status = "Waiting for a room view in the selected mode."
        elseif hunt.recovering or hunt.clericVigorActive or hunt.treating or hunt.treatingWithGroup then status = "Recovering."
        else status = "Target: " .. (hunt.target or "none") .. "." end
        local gearStatus = hunt.running and hunt.gear:status()
        if gearStatus then status = status .. " " .. gearStatus .. "." end
        local lines = {
            status,
            turnStatus(),
            "Walking " .. (hunt.walk and "on." or "off."),
            hunt.grindTurning and grindToggles.group.status() or groupStatus(),
        }
        if hunt.grindTurning then
            table.insert(lines, 1, "GrindTurning active.")
            lines[#lines + 1] = grindToggles.attack.status()
            lines[#lines + 1] = grindToggles.coins.status()
            lines[#lines + 1] = grindToggles.items.status()
            lines[#lines + 1] = grindToggles.strip.status()
            lines[#lines + 1] = "Other players are allowed in the room."
        else
            lines[#lines + 1] = huntLootStatus()
            lines[#lines + 1] = huntToggles.monlimit.status()
            lines[#lines + 1] = huntToggles.crowd.status()
            lines[#lines + 1] = huntToggles.rotate.status()
            lines[#lines + 1] = huntToggles.backpack.status()
            if hunt.namedHealer then lines[#lines + 1] = "Designated group healer: " .. hunt.namedHealer .. "." end
            local resting = seatedGroupmate()
            if resting then lines[#lines + 1] = "Movement waiting for " .. resting .. " to stand." end
            if hunt.shareAll then
                lines[#lines + 1] = "Room sharing on for anyone."
            elseif hunt.sharedRoom then
                lines[#lines + 1] = "Sharing this room with " .. hunt.sharedRoom.displayName .. "."
            end
        end
        lines[#lines + 1] = "Targets: " .. (hunt.grindTurning and "undead" or hunt.targetMode) .. "."
        lines[#lines + 1] = wsetStatus()
        local _, name = vitals()
        local _, class, race, path = characterProfile(normalized(name))
        lines[#lines + 1] = "Profile: " .. combatProfiles.describe(class, race, path) .. "."
        message(table.concat(lines, "\n"))
    else
        message("Use thehunt start, status, stop, turn, walking, scout, rotate, monlimit, group, crowd, healer, share, loot, loot coins, loot items, strip, healup, or targets undead|living|both. Add on or off to set a switch explicitly.")
    end
end

-- Take over an existing wset alias with the legacy name.
local legacyWset = "set weapon type"

function hunt.unload()
    hunt.stop("Reloading script.")
    if hunt.alias then killAlias(hunt.alias) end
    if hunt.anywhereAlias then killAlias(hunt.anywhereAlias) end
    if hunt.wsetAlias then killAlias(hunt.wsetAlias) end
    if hunt.pausedWset then enableAlias(legacyWset) end
    if hunt.trigger then killTrigger(hunt.trigger) end
    for _, id in ipairs(hunt.events) do killAnonymousEventHandler(id) end
end

local function registered(id, reason)
    if type(id) ~= "number" or id <= 0 then error(reason or "Mudlet could not register a hunt handler", 0) end
    return id
end

local ok, err = pcall(function()
    hunt.trigger = registered(tempRegexTrigger([[^(.+)$]], function()
        local line = matches[2]
        local trimmed = line:match("^[%s%c]*(.-)[%s%c]*$")
        if trimmed:match("^%[%s*Night falls%. The sun has set%.%s*%]$") then
            hunt.daylightPeriod = "Night"
            return
        elseif trimmed:match("^%[%s*Daybreak%. The sun has just risen%.%s*%]$") then
            hunt.daylightPeriod = "Daytime"
            return
        end
        -- Switching to the menu does not disconnect or immediately clear GMCP.
        if hunt.running and trimmed == "Dragon's Gate Menu" then
            hunt.stop("Stopped at character selection.")
            return
        end
        observeCharacter(trimmed)
        observeCorridors(trimmed)
        observeParty(trimmed)
        if stance then stance.observe(trimmed) end
        observeRighteousGlobe(trimmed)
        if observeRunes(trimmed) and hunt.running then releaseActionDelay() end
        if not hunt.grindTurning and trimmed:match("^You remove .- from your .+%.$") then
            local api = DGCore and DGCore.modules and DGCore.modules.huntPacks
            local selling = DGItemTools and DGItemTools.activeMode and DGItemTools.activeMode()=="sellhunt"
            if api and not selling then
                local _,player = vitals()
                local session = hunt.packSession
                local ledger = session and hunt.character==player and session.book or api.load(player)
                if ledger then ledger:manualRemoval(trimmed) end
            end
        end
        if hunt.running then onOutput(line) end
    end))
    local function addEvent(event, handler)
        hunt.events[#hunt.events + 1] = registered(registerAnonymousEventHandler(event, handler))
    end
    addEvent("gmcp.Room.Info", onRoomChange)
    addEvent("gmcp.Room.WrongDir", function()
        if not hunt.running or hunt.scoutScan then return end
        if hunt.rejectChaseExit(getEpoch(), false) or rejectCrowdExit() or hunt.rejectYardWalk(getEpoch()) then return end
        hunt.pendingDirection = nil
        if hunt.lastAction == "chase" then hunt.pursuit = nil end
    end)
    addEvent("gmcp.Char.Status", function()
        local _, name = vitals()
        if packaged and packaged.name == "TheHunt" then packaged.loadSettings() end
        if hunt.corridorCharacter and hunt.corridorCharacter ~= normalized(name) then
            hunt.invalidateCorridors()
        end
        if hunt.righteousGlobe and hunt.righteousGlobe.character ~= normalized(name) then
            hunt.righteousGlobe = nil
        end
        currentParty()
        if hunt.running and name == hunt.character then hunt.canTurn = currentClass(name) == "cleric" end
    end)
    addEvent("sysDataSendRequest", function(_, command)
        command = normalized(command)
        local verb = command:match("^%a+")
        local direction = shortDirections[command] or command
        local session = hunt.packSession
        if session and not hunt.sendingLoot then
            if session.deadline and (command:match("^l%a*%s+in%s") or command=="inv" or command=="inventory"
                or verb=="put" or verb=="get" or verb=="take" or verb=="drop" or verb=="give") then
                hunt.pauseBackpacks("Another inventory command interrupted the backpack check.")
            elseif verb=="get" or verb=="take" or verb=="give" or verb=="drop" or verb=="put" then
                session.picked = {}
                if hunt.containerWork then hunt.containerWork.daggerInterleaved = true end
            end
        end
        -- A manual command may have used the available type-ahead slot.
        hunt.stripWindow = nil
        if hunt.stripReply and hunt.stripReply.began then hunt.stripReply.contested = true end
        local swap = hunt.daylightShield
        if hunt.running and swap and swap.stage and not swap.sending
            and (verb == "get" or verb == "put" or verb == "wear" or verb == "ready" or verb == "remove"
                or verb == "unready" or verb == "open" or verb == "close" or verb == "drop"
                or verb == "take" or verb == "give" or verb == "throw" or verb == "shop") then
            hunt.finishDaylightShield("Another inventory command interrupted the daylight shield swap.")
        end
        if hunt.scoutScan and not hunt.sendingScout
            and (verb == "look" or verb == "l" or opposites[direction] or verb == "go" or command == "q c") then
            hunt.scoutScan.discard = true
        end
        if not hunt.sendingLoot and (verb == "get" or verb == "take" or verb == "drop" or verb == "put"
            or verb == "give" or verb == "throw" or verb == "shop" or verb == "ready"
            or verb == "remove" or verb == "unready" or verb == "wear"
            or verb == "open" or verb == "close" or verb == "break") then
            hunt.passiveSlots = nil
            if hunt.lootSwap and hunt.lootSwap.stage == "scan" then hunt.lootSwap = nil end
            hunt.lootInventoryCount, hunt.gearInventoryFull = nil, false
            if hunt.lairLoot then
                hunt.lairLoot.scanned, hunt.lairLoot.inventory, hunt.lairLoot.itemCount, hunt.lairLoot.active = nil, nil, nil, nil
                hunt.lairLoot.bagCounts, hunt.lairLoot.rejectedNests = nil, nil
                hunt.lairLoot.rejectedClosed, hunt.lairLoot.retired = nil, nil
                hunt.resetFitChecks(hunt.lairLoot)
            end
            local work = hunt.containerWork
            if work and (work.lair or work.stowDagger or work.packItem or work.lairRotate or work.lairProbe or work.lairAdopt
                or work.stage == "inspect bag") then
                work.daggerInterleaved = true
            end
        end
        if not hunt.sendingLoot and (command:match("^look%s+in%s") or command:match("^l%s+in%s")) then
            local work = hunt.containerWork
            if work and work.stage == "inspect bag" then
                work.daggerInterleaved = true
                hunt.lootReadyAt = math.max(hunt.lootReadyAt, getEpoch() + 1)
            end
        end
        local practice = hunt.weaponPractice
        if practice and not practice.sending and not hunt.sendingLoot and
            (verb == "get" or verb == "take" or verb == "drop" or verb == "put"
                or verb == "wear" or verb == "ready" or verb == "remove" or verb == "unready"
                or verb == "give" or verb == "throw" or verb == "shop" or verb == "open"
                or verb == "close" or verb == "break") then
            if practice.pending and practice.pending.kind ~= "focus" and practice.pending.kind ~= "skill" then
                hunt.stop("Another inventory command interrupted weapon rotation.")
                return
            end
            practice.inventory, practice.removedHeld = nil, nil
        end
        if hunt.lootSwap and hunt.lootSwap.stage ~= "drop" and not hunt.sendingLoot
            and (verb == "get" or verb == "take" or verb == "drop" or verb == "give" or verb == "put"
                or verb == "wear" or verb == "ready" or verb == "remove" or verb == "unready" or verb == "shop") then
            hunt.lootSwap, hunt.swapTarget = nil, nil
        end
        if hunt.pickupRequest and not hunt.sendingLoot and (command:match("^get%s") or command:match("^take%s")) then
            hunt.pickupRequest.interleaved = true
        end
        if (command:match("^invoke%s") or command:match("^cast%s")) and not hunt.sendingTrackedCast then
            invalidateRunes()
            hunt.pendingRuneCast = nil
        end
        if hunt.running and opposites[direction] then
            local movement = hunt.pendingDirection
            if not (movement and movement.checkRoom and movement.direction == direction and movement.room == hunt.room) then
                hunt.pendingDirection = { direction = direction, room = hunt.room }
            end
        elseif hunt.pendingDirection and (command == "look" or command == "l") then
            hunt.pendingDirection.checkRoom, hunt.pendingDirection.sameRoomView = nil, nil
        elseif command == "info runespells" or verb == "weave" or verb == "forget" then
            hunt.invalidateCorridors()
        end
    end)
    addEvent("gmcp.Char.Vitals", function()
        syncWset()
        if hunt.running then
            local data = vitals()
            hunt.sampleSession(getEpoch())
            local pending = hunt.pendingRecovery
            local hp = tonumber(data.hp)
            if pending and pending.kind == "lay hands" and hp then
                local previousHP = pending.lastHP or pending.hpBefore
                if pending.began and previousHP and hp > previousHP then pending.hpIncreased = true end
                pending.lastHP = hp
            end
            local position = tonumber(data.position)
            if position ~= nil and position ~= hunt.lastPosition then
                hunt.lastPosition = position
                if position == 0 or position == 2 then hunt.confirmPosition(position == 0 and "stand" or "sit") end
                if position == 0 then
                    standing, sitting, hunt.lyingDown, hunt.knockedDown = true, false, false, false
                    if hunt.lastAction == "stand" then releaseActionDelay() end
                elseif position == 2 then
                    standing, sitting, hunt.lyingDown = false, true, false
                    if hunt.lastAction == "sit" then releaseActionDelay() end
                end
            end
            if pending and position ~= pending.position then
                local posture = pending.kind == "posture" and pending.posture or pending.kind
                if posture == "sit" and position == 2 then
                    sitting, standing, hunt.lyingDown = true, false, false
                    hunt.pendingRecovery, hunt.recoveryResetUsed = nil, false
                    releaseActionDelay()
                elseif posture == "stand" and position == 0 then
                    sitting, standing, hunt.lyingDown = false, true, false
                    hunt.pendingRecovery, hunt.recovering, hunt.recoveryResetUsed = nil, false, false
                    releaseActionDelay()
                end
            end
            if hunt.lastWeaponReadied == true and data.weapon_readied == false then
                hunt.weaponKeyword = nil
            end
            if hunt.lastAction == "remove weapon" and data.weapon_readied == false then
                releaseActionDelay()
            end
            hunt.lastWeaponReadied = data.weapon_readied
            updateRoundtime(data.roundtime)
        end
    end)
    addEvent("sysDisconnectionEvent", function()
        hunt.invalidateCorridors()
        if stance then stance.reset() end
        discardRuneCounts()
        hunt.righteousGlobe = nil
        hunt.daylightPeriod, hunt.nightScoutPaused = nil, nil
        hunt.dragonVigorUntil, hunt.dragonDartUntil = nil, nil
        hunt.party = { followers = {} }
        hunt.stop("Disconnected.")
        if packaged and packaged.name == "TheHunt" then
            for name in pairs(dragonPaths) do dragonPaths[name] = nil end
        end
    end)

    if not permanentAlias then
        hunt.alias = registered(tempAlias([[^cemhunt(?:[ \t]+(.*))?$]], function() hunt.command(matches[2], "cemhunt") end))
    end
    if not packaged and exists("TheHunt anywhere", "alias") == 0 then
        hunt.anywhereAlias = registered(tempAlias([[^thehunt(?:[ \t]+(.*))?$]], function() hunt.command(matches[2], "thehunt") end))
    end
    if not packaged then
        hunt.wsetAlias = registered(tempAlias([[(?i)^wset[ \t]+(auto|status|claws?|bite|weapon|spells?|ma|brawl|missile)(?:[ \t]+([a-z0-9_-]+))?[ \t]*$]], function()
            hunt.setWset(matches[2], matches[3])
        end))
    end
end)

if not ok then
    hunt.unload()
    error(err, 0)
end
if previousHunt and type(previousHunt.unload) == "function" then
    local unloaded, unloadError = pcall(previousHunt.unload)
    if not unloaded then
        hunt.unload()
        error(unloadError, 0)
    end
end
if not packaged and isActive(legacyWset, "alias") == 1 then
    disableAlias(legacyWset)
    hunt.pausedWset = true
end
syncWset()
if packaged then return hunt end
OldCemeteryHunt = hunt
message("Loaded. Hunt is stopped. Use thehunt status or thehunt start.")
