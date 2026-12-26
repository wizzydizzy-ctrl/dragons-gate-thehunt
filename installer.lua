local config, makeUpdater, makeDigest = ...
local name = config.name
local root = getMudletHomeDir() .. "/DragonGateCombat"
local package = { name = name, repository = config.repository, directory = root .. "/" .. name }

local function current()
    return DGCombatPackages and DGCombatPackages.entries[name]
end

local function hasPackage(packageName)
    for _, installed in ipairs(getPackages()) do
        if installed == packageName then return true end
    end
    return false
end

function package.say(message)
    echo("\n[" .. name .. "] " .. message .. "\n")
end

function package.ensureDirectory()
    lfs.mkdir(root)
    lfs.mkdir(package.directory)
    return lfs.attributes(package.directory, "mode") == "directory"
end

function package.isRunning()
    if name == "GrindShield" then return GrindShield and GrindShield.isRunning and GrindShield.isRunning() end
    return OldCemeteryHunt and OldCemeteryHunt.running
end

function package.installFirst(path, version)
    if current() then return current().run("update") end
    local legacy = hasPackage(name)
    local standaloneHuntAlias = name == "TheHunt" and isActive("TheHunt anywhere", "alias") > 0
    local backup

    local function apply()
        if current() then return current().run("update") end
        if hasPackage(name) ~= legacy then return package.say("The installed package changed. Run the installer again.") end
        if package.isRunning() then return package.say("Stop the old script and run the installer again.") end
        if legacy then
            local removed, reason = uninstallPackage(name)
            if not removed then return package.say("Could not replace the old package. " .. tostring(reason)) end
        end
        local installed, reason = installPackage(path)
        local entry = current()
        if not installed or reason or not entry or entry.version ~= version then
            if hasPackage(name) then uninstallPackage(name) end
            package.say("The release did not load. " .. tostring(reason or "Package runtime unavailable."))
            if backup then package.say("The previous profile is saved at " .. backup) end
            return
        end
        if standaloneHuntAlias and isActive("TheHunt anywhere", "alias") > 0 then disableAlias("TheHunt anywhere") end
        if name ~= "GrindShield" and OldCemeteryHunt then
            local old = OldCemeteryHunt
            if entry.adoptSettings then entry.adoptSettings(old) end
            local other = name == "TheHunt" and "GrindTurning" or "TheHunt"
            if not hasPackage(other) or DGCombatPackages.entries[other] then
                if old.unload then old.unload() end
                OldCemeteryHunt = nil
                if DGCombatPackages.ensureStyleAlias then DGCombatPackages.ensureStyleAlias() end
            end
        end
        if standaloneHuntAlias then saveProfile() end
        entry.say((legacy and "Updated to version " or "Installed version ") .. version .. ".")
        if backup then entry.say("Previous profile saved at " .. backup) end
    end

    if not legacy and not standaloneHuntAlias then return apply() end
    if package.isRunning() then return package.say("Stop the old script and run the installer again.") end
    local filename = "before-upgrade-" .. tostring(getEpoch()):gsub("[^%d]", "")
    local saved, result = saveProfile(package.directory, filename)
    if not saved then return package.say("Could not back up the profile. " .. tostring(result)) end
    backup = result or package.directory .. "/" .. filename .. ".xml"
    local function waitForBackup(attempt)
        local file = io.open(backup, "rb")
        if file then
            local size = file:seek("end")
            if size and size >= 64 then file:seek("end", -64) end
            local tail = file:read("*a")
            file:close()
            if tail and tail:match("</MudletPackage>%s*$") then return apply() end
        end
        if attempt == 40 then return package.say("The profile backup did not finish. Try the installer again.") end
        tempTimer(0.25, function() waitForBackup(attempt + 1) end)
    end
    tempTimer(0.25, function() waitForBackup(1) end)
end

local entry = current()
if entry then return entry.run("update") end

local hash
local digest = { hex = function(bytes)
    hash = hash or makeDigest()
    return hash.hex(bytes)
end }
makeUpdater(package, digest).fetch("update")
