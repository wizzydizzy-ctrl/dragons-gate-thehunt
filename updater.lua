local package, digest = ...
local limit = 10 * 1024 * 1024
local root = "https://github.com/wizzydizzy-ctrl/" .. package.repository .. "/releases/"
local asset = package.name .. ".mpackage"

local function version(value)
    if type(value) ~= "string" then return end
    local a, b, c = value:match("^(%d+)%.(%d+)%.(%d+)$")
    if a and #a <= 6 and #b <= 6 and #c <= 6 then
        return tonumber(a) * 1e12 + tonumber(b) * 1e6 + tonumber(c)
    end
end

local function archiveURL(v)
    return root .. "download/v" .. v .. "/" .. asset
end

local function read(path, maximum)
    local file = io.open(path, "rb")
    if not file then return end
    local data = file:read(maximum + 1)
    file:close()
    if data and #data <= maximum then return data end
end

local function validate(raw, expected)
    local ok, manifest = pcall(yajl.to_value, raw)
    if not ok or type(manifest) ~= "table" or manifest.package ~= package.name then
        return nil, "Unexpected release manifest."
    end
    if not version(manifest.version) or (expected and manifest.version ~= expected)
        or not version(manifest.minimum_mudlet) or manifest.archive_url ~= archiveURL(manifest.version) then
        return nil, "Invalid release version or archive URL."
    end
    if type(manifest.archive_size) ~= "number" or manifest.archive_size % 1 ~= 0
        or manifest.archive_size < 1 or manifest.archive_size > limit
        or type(manifest.sha256) ~= "string" or #manifest.sha256 ~= 64
        or not manifest.sha256:match("^%x+$") then
        return nil, "Invalid archive size or checksum."
    end
    local installed = version((getMudletVersion("string") or ""):match("^%d+%.%d+%.%d+"))
    if not installed or installed < version(manifest.minimum_mudlet) then
        return nil, "Mudlet " .. manifest.minimum_mudlet .. " or newer is required."
    end
    return manifest
end

local function verified(path, manifest)
    local data = read(path, limit)
    return data and #data == manifest.archive_size and digest.hex(data) == manifest.sha256:lower()
end

local pending
local function cleanup()
    if not pending then return end
    for _, id in ipairs(pending.handlers) do killAnonymousEventHandler(id) end
    if pending.timer then killTimer(pending.timer) end
    pending = nil
end

local function fail(message)
    cleanup()
    package.say(message)
end

local function replace(candidate, backup, targetVersion)
    cleanup()
    local session
    if package.pauseForUpdate then session = package.pauseForUpdate() end
    local function resume(entry)
        if session then entry.resumeAfterUpdate(session) end
    end
    local function restore(message)
        for _, name in ipairs(getPackages()) do
            if name == package.name then uninstallPackage(package.name); break end
        end
        local ok, reason = installPackage(backup)
        local restored = ok and not reason and DGCombatPackages and DGCombatPackages.entries[package.name]
        if restored and restored.version == package.version then
            package.say(message .. " Restored version " .. restored.version .. ".")
            resume(restored)
        else
            package.say(message .. " Install the saved package manually from " .. backup .. ".")
        end
    end
    local removed, errorText = uninstallPackage(package.name)
    if not removed then
        package.say("Could not replace the installed package. " .. tostring(errorText))
        return resume(package)
    end
    local ok, reason = installPackage(candidate)
    local installed = DGCombatPackages and DGCombatPackages.entries[package.name]
    if not ok or reason or not installed or installed.version ~= targetVersion then
        return restore("The new package did not load.")
    end
    package.savePrevious(backup, package.version)
    installed.say("Installed version " .. installed.version .. ".")
    resume(installed)
end

local function fetch(action)
    if pending then return package.say("A release check is already running.") end
    if action == "update" and package.isRunning() and not package.pauseForUpdate then
        return package.say("Stop the script before updating.")
    end
    if not package.ensureDirectory() then return package.say("Could not create the package data directory.") end
    local work = { handlers = {}, folder = package.directory .. "/request-" .. tostring(getEpoch()):gsub("[^%d]", "") }
    if not lfs.mkdir(work.folder) then return package.say("Could not create an update staging directory.") end
    pending = work

    local function download(path, url, callback)
        work.path, work.callback, work.url = path, callback, url
        local ok, reason = downloadFile(path, url)
        if pending == work and (ok == false or (ok == nil and reason)) then fail(tostring(reason)) end
    end
    local function fetchRelease(v, callback)
        local folder = package.directory .. "/" .. v
        lfs.mkdir(folder)
        download(work.folder .. "/release-" .. v .. ".json", root .. "download/v" .. v .. "/manifest.json", function(path)
            local manifest, message = validate(read(path, 65536), v)
            if not manifest then return fail(message) end
            local archive = folder .. "/" .. asset
            if verified(archive, manifest) then return callback(archive, manifest) end
            download(work.folder .. "/" .. asset, manifest.archive_url, function(staged)
                if not verified(staged, manifest) then return fail("Release archive failed size or checksum verification.") end
                if not os.rename(staged, archive) then return fail("Could not save the verified archive.") end
                callback(archive, manifest)
            end)
        end)
    end
    work.handlers[1] = registerAnonymousEventHandler("sysDownloadDone", function(_, path)
        if pending == work and path == work.path then work.callback(path) end
    end)
    work.handlers[2] = registerAnonymousEventHandler("sysDownloadError", function(_, message, path, url)
        if pending == work and (path == work.path or url == work.url) then fail(tostring(message)) end
    end)
    work.timer = tempTimer(90, function() if pending == work then fail("Release download timed out.") end end)
    download(work.folder .. "/latest.json", root .. "latest/download/manifest.json?check=" .. os.time(), function(path)
        local manifest, message = validate(read(path, 65536))
        if not manifest then return fail(message) end
        if package.version and version(manifest.version) <= version(package.version) then
            cleanup()
            return package.say("Version " .. package.version .. " is current.")
        end
        if action == "check" then
            cleanup()
            return package.say("Version " .. manifest.version .. " is available. Use " .. package.commandName .. " update.")
        end
        local function downloadUpdate(backup)
            fetchRelease(manifest.version, function(candidate, official)
                if official.sha256:lower() ~= manifest.sha256:lower() or official.archive_size ~= manifest.archive_size then
                    return fail("Latest and versioned release manifests disagree.")
                end
                if not package.version then
                    cleanup()
                    return package.installFirst(candidate, official.version)
                end
                replace(candidate, backup, official.version)
            end)
        end
        if package.version then fetchRelease(package.version, downloadUpdate) else downloadUpdate() end
    end)
end

return {
    fetch = fetch,
    cancel = cleanup,
    rollback = function()
        if pending or package.isRunning() then return package.say("Stop the script and wait for any release check first.") end
        local previous = package.previous()
        if not previous or not version(previous.version) then return package.say("No previous release has been saved.") end
        local backup = package.directory .. "/" .. previous.version .. "/" .. asset
        local current = package.directory .. "/" .. package.version .. "/" .. asset
        local previousData, currentData = read(backup, limit), read(current, limit)
        if not previousData or not currentData or type(previous.sha256) ~= "string"
            or digest.hex(previousData) ~= previous.sha256:lower() then
            return package.say("The previous release could not be verified.")
        end
        replace(backup, current, previous.version)
    end,
}
