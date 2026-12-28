-- Shared by the independently installable combat packages.
local Gear = {}
Gear.__index = Gear

function Gear.new(objectKeywords, issue, release, message, onFinish)
    return setmetatable({ objectKeywords = objectKeywords, issue = issue, release = release, pendingGear = {}, wornSlots = {},
        message = message, onFinish = onFinish }, Gear)
end

local function itemName(value)
    local name = type(value) == "string" and value:lower():match("^%s*(.-)%s*$"):gsub("%s+", " ") or ""
    return name:gsub("^an? ", ""):gsub("^some ", ""):gsub("^the ", "")
end

local function inventoryItem(line)
    local item, slot = line:match("^(.-)%s+%[[%d%.]+%s+lbs?%]%s*(.*)$")
    if item then return itemName(item), slot end
end

local function armorType(item)
    return item:gsub("^broken ", ""):gsub("^ruined ", ""):gsub("^damaged ", ""):gsub("^worn ", "")
end

local function isBroken(item)
    return item:match("^broken ") or item:match("^ruined ")
end

local function intactArmor(item, wanted)
    return not isBroken(item) and armorType(item) == wanted
end

local function numbered(keyword, index)
    return index == 1 and keyword or index .. " " .. keyword
end

local function matchesKeyword(item, keyword)
    return item:find("%f[%a]" .. keyword:gsub("%-", "%%-")) ~= nil
end

local function armorChoices(items, wanted, keyword)
    local choices, index = {}, 0
    for _, item in ipairs(items) do
        if matchesKeyword(item, keyword) then
            index = index + 1
            if intactArmor(item, wanted) then choices[#choices + 1] = numbered(keyword, index) end
        end
    end
    return choices
end

local spareGear = {
    ["(body armor)"] = { "leather mail", "light soft leather breastplate", "light bearskin pelt" },
    ["(shield arm)"] = { "light leather buckler" },
}

local function gearKeyword(item, objectKeywords)
    return objectKeywords[item] or item:match("([a-z][a-z%-]*)$")
end

local function acceptsReplacement(work, item)
    if intactArmor(item, work.wanted) then return true end
    for _, spare in ipairs(spareGear[work.slot] or {}) do
        if intactArmor(item, spare) then return true end
    end
    return false
end

local function replacementChoices(items, work, objectKeywords)
    local choices = armorChoices(items, work.wanted, work.keyword)
    for _, spare in ipairs(spareGear[work.slot] or {}) do
        if spare ~= work.wanted then
            for _, selector in ipairs(armorChoices(items, spare, gearKeyword(spare, objectKeywords))) do
                choices[#choices + 1] = selector
            end
        end
    end
    return choices
end

local function isShield(item)
    return item:match("%f[%a]shield%f[%A]") or item:match("%f[%a]buckler%f[%A]")
        or item:match("%f[%a]targe%f[%A]")
end

local armorSlots = {
    armor = "(body armor)", mail = "(body armor)", breastplate = "(body armor)", pelt = "(body armor)",
    cuirass = "(body armor)", hauberk = "(body armor)", brigandine = "(body armor)",
    helm = "(on head)", helmet = "(on head)", barbuta = "(on head)", coif = "(on head)",
}

local armorKeywords = {
    greaves = true, gauntlets = true, vambraces = true, bracers = true,
    pauldrons = true, sabatons = true,
}

local function protectiveSlot(item)
    return isShield(item) and "(shield arm)" or armorSlots[item:match("([a-z]+)$")]
end

local function brokenCarriedSelector(inventory, work)
    local index = 0
    for _, item in ipairs(inventory.worn) do
        if matchesKeyword(item, work.keyword) then index = index + 1 end
    end
    for _, item in ipairs(inventory.carried) do
        if matchesKeyword(item, work.keyword) then
            index = index + 1
            if isBroken(item) and armorType(item) == work.wanted then
                return numbered(work.keyword, index)
            end
        end
    end
end

function Gear:status()
    local work = self.gearReplacement or self.pendingGear["(shield arm)"] or self.pendingGear["(body armor)"]
    if not work then local _, pending = next(self.pendingGear); work = pending end
    return work and (self.action or ("Replacing " .. work.wanted))
end

function Gear:snapshot()
    local pending = {}
    for slot, work in pairs(self.pendingGear) do pending[slot] = work.wanted end
    local work = self.gearReplacement
    if work then pending[work.slot] = work.wanted end
    return { pending = pending, lastShield = self.lastShield, lastArmor = self.lastArmor,
        shieldChecked = self.shieldChecked, replacementArmor = self.replacementArmor }
end

function Gear:restore(previous)
    if not previous then return end
    self.lastShield, self.lastArmor = previous.lastShield, previous.lastArmor
    self.shieldChecked, self.replacementArmor = previous.shieldChecked, previous.replacementArmor
    -- Reconfirm inventory before reissuing any interrupted equipment command.
    for slot, item in pairs(previous.pending or {}) do self:queue(item, slot) end
end

function Gear:queue(item, slot)
    local wanted = armorType(itemName(item))
    local keyword = gearKeyword(wanted, self.objectKeywords)
    if not wanted:match("^[a-z][a-z0-9 '%-]*$") or not keyword or not keyword:match("^[a-z][a-z%-]*$") then return end
    if self.gearReplacement and self.gearReplacement.slot == slot then return end
    if self.pendingGear[slot] then return end
    self.pendingGear[slot] = {
        wanted = wanted, keyword = keyword, slot = slot, tried = {}, opened = {}, packIndex = 1, stowTried = {},
    }
    self.message("Replacing ruined " .. wanted .. ".")
end

function Gear:checkShield(readied)
    if readied == false and not self.gearReplacement and self.lastShield and not self.shieldChecked then
        self.shieldChecked = true
        self:queue(self.lastShield, "(shield arm)")
    elseif readied == true and not self.gearReplacement and not self.pendingGear["(shield arm)"] then
        self.shieldChecked = false
    end
end

function Gear:finish(note)
    self.gearReplacement = nil
    self.action = nil
    self.message(note)
    if self.onFinish then self.onFinish() end
end

function Gear:observe(line, now)
    local usedShield = line:match(" by your (.-), and is ruined!$") or line:match(" by your (.-)[!.]$")
    if usedShield and isShield(itemName(usedShield)) then self.lastShield = itemName(usedShield) end
    local strapped = line:match("^You strap the (.+) to your [%a ]+ arm%.$")
    if strapped then self.lastShield = itemName(strapped) end
    local removed = line:match("^You remove your (.+)%.$")
    local work = self.gearReplacement
    if removed and isShield(itemName(removed)) and (not work or work.slot ~= "(shield arm)") then
        self.lastShield = nil
    end
    if removed then
        local base = armorType(itemName(removed))
        if base == self.replacementArmor then self.replacementArmor = nil end
        if base == self.lastArmor then self.lastArmor = nil end
    end

    if line == "Items equipped:" then
        self.readingEquipped, self.sawShield = true, false
    elseif self.readingEquipped and (line == "Items carried:" or line:match("^Your inventory totals ")) then
        self.readingEquipped = false
        if not self.sawShield and not (work and work.slot == "(shield arm)")
            and not self.pendingGear["(shield arm)"] then self.lastShield = nil end
    end
    if self.readingEquipped then
        local item, slot = inventoryItem(line)
        if slot == "(body armor)" or slot == "(shield arm)" or (item and armorKeywords[item:match("([a-z]+)$")]) then
            self.wornSlots[armorType(item)] = slot
        end
        if slot == "(shield arm)" then self.lastShield, self.sawShield = item, true end
        if slot == "(body armor)" then self.lastArmor = armorType(item) end
    end

    local broken = line:match("^Your (.+) absorbs .- and is ruined!$")
    local failedGear = line:match(" by your (.-), and is ruined!$")
        or line:match("^Your (.-) just broke!$") or line:match("^Your (.-) breaks!$")
        or line:match("^Your (.-) shatters[!.]$") or line:match("^Your (.-) is ruined!$")
        or line:match("^Your (.-) falls apart!$")
    if broken or failedGear then
        local item = armorType(itemName(broken or failedGear))
        local slot = self.wornSlots[item] or protectiveSlot(item)
        if not slot and (broken or item == self.lastArmor) then slot = "(body armor)" end
        if slot == "(shield arm)" then
            self.shieldChecked = true
        end
        if item == self.replacementArmor then self.replacementArmor = nil end
        if slot then self:queue(item, slot) end
    end

    if not work then return end
    if line == "Items equipped:" then
        work.report = { equipped = true, carried = {}, packs = {}, backIndex = 0, worn = {} }
    elseif line == "Items carried:" and not work.report then
        work.report = { equipped = false, carried = {}, packs = {}, backIndex = 0, worn = {} }
    elseif work.report then
        local report = work.report
        local item, slot = inventoryItem(line)
        if item then
            if report.equipped and slot == work.slot then report.equippedItem = item end
            local items = report.equipped and report.worn or report.carried
            items[#items + 1] = item
            if matchesKeyword(item, "back") then
                report.backIndex = report.backIndex + 1
                if item:match("%f[%a]backpack%f[%A]") then
                    report.packs[#report.packs + 1] = {
                        command = numbered("back", report.backIndex),
                        closed = item:match("^closed ") ~= nil and not work.opened[numbered("back", report.backIndex)],
                    }
                end
            end
        elseif line == "Items carried:" then
            report.equipped = false
        elseif line:match("^Your inventory totals ") then
            work.inventory, work.report = report, nil
            work.waiting, work.deadline = nil, nil
            if self.action == "Checking replacement gear inventory" then self.release(now) end
            return
        end
    end

    if work.waiting == "open" or work.waiting == "stow open" then
        if line:match("^You open the .+%.$") or line == "But it's already opened!" then
            work.waiting = nil
            self.release(now)
        end
    elseif work.waiting == "stow" then
        local item = line:match("^You place the (.+) within your .-backpack%.$")
        if item then
            item = itemName(item)
            local matched = isBroken(item) and armorType(item) == work.wanted
            work.waiting, work.inventory = nil, nil
            if matched then
                work.stowTried = {}
                work.tried, work.packIndex, work.inside = {}, 1, nil
            else
                self.message("Backpack placement did not match the broken " .. work.wanted .. ". Check inventory.")
                work.stowUnconfirmed = true
            end
            self.release(now)
        elseif line == "I don't see what you are referring to." or line:match("^You see no ")
            or line:match("^You need to unready ") or line:match("^You can't ")
            or line:match("^You cannot ") or line:match("^There is not enough room ") then
            work.waiting = nil
            self.release(now)
        end
    elseif work.waiting == "look" then
        local contents = line:match("^Inside the .-backpack you see (.+)$")
        if contents then
            work.contents = contents
        elseif line == ">" or line:match("^%[%d+%].->%s*$") or line == "I don't see what you are referring to." then
            work.contents, work.waiting = nil, nil
            work.packIndex = work.packIndex + 1
            self.release(now)
        elseif work.contents and not line:match("^%*%*") and not line:match("^[A-Z]")
            and #work.contents < 8192 then
            work.contents = work.contents .. " " .. line
        end
        if work.contents and work.contents:match("%.$") then
            local items = {}
            local list = work.contents:gsub("%.$", ""):gsub("%s+and%s+", ",")
            for entry in list:gmatch("[^,]+") do items[#items + 1] = itemName(entry) end
            work.inside = replacementChoices(items, work, self.objectKeywords)
            work.contents, work.waiting = nil, nil
            self.release(now)
        end
    elseif work.waiting == "get" then
        local item = line:match("^You remove the (.+) from your .-backpack%.$")
        if item or line == "I don't see what you are referring to." or line:match("^You see no ") then
            work.waiting, work.inventory = nil, nil
            if not work.inside or #work.inside == 0 then work.packIndex, work.inside = work.packIndex + 1, nil
            elseif item then work.inside = nil end -- Removing an item can change the remaining ordinals.
            self.release(now)
            if item and acceptsReplacement(work, itemName(item)) then
                work.tried = {}
                -- A spare taken from the backpack can make room for the broken piece.
                if work.stowBlocked then work.stowTried = {} end
            end
        end
    elseif work.waiting == "wear" then
        local item = strapped or line:match("^You put on the (.+)%.$")
        if item or line == "I don't see what you are referring to." or line:match("^You can't wear ")
            or line:match("^You cannot wear ") or line:match("^You are already wearing ")
            or line:match("^You don't have .* in your inventory!$") or line:match("^You are already using a shield")
            or line:match("^.+ too damaged to wear[!.]$") then
            work.justWorn = item and itemName(item)
            work.waiting, work.inventory = nil, nil
            self.release(now)
        end
    elseif work.waiting == "remove" then
        local item = line:match("^You remove your (.+)%.$")
        if item and itemName(item) == work.justWorn then
            work.waiting, work.inventory, work.justWorn = nil, nil, nil
            self.release(now)
        end
    end
end

function Gear:step(now)
    local work = self.gearReplacement
    local pending = self.pendingGear
    if not work and pending then
        work = pending["(shield arm)"] or pending["(body armor)"]
        if not work then local _, other = next(pending); work = other end
        if work then pending[work.slot], self.gearReplacement = nil, work end
    end
    if not work then return false end
    if work.waiting then
        if now < work.deadline then return true end
        if work.waiting == "inventory" or work.waiting == "remove" then
            local phase = work.waiting == "inventory" and "verify inventory" or "confirm removal"
            self:finish("Could not " .. phase .. " while replacing " .. work.wanted .. ".")
            return next(pending) ~= nil
        elseif work.waiting == "stow" then
            work.inventory = nil
        elseif work.waiting == "stow open" then
            work.stowTried[work.openingForStow] = true
        elseif work.waiting == "wear" or work.waiting == "get" then
            work.inventory = nil
            if work.waiting == "get" and not (work.inside and #work.inside > 0) then
                work.packIndex = work.packIndex + 1
            end
        elseif work.waiting == "look" then
            work.packIndex = work.packIndex + 1
        end
        if work.waiting ~= "get" or not (work.inside and #work.inside > 0) then work.inside = nil end
        work.waiting, work.contents = nil, nil
    end

    local function request(command, waiting, action)
        work.waiting, work.deadline = waiting, now + 5
        self.action = action
        self.issue(command, action, 1.25)
        return true
    end
    local inventory = work.inventory
    if not inventory then return request("inventory", "inventory", "Checking replacement gear inventory") end
    local equippedItem = inventory.equippedItem
    local slotName = work.slot:sub(2, -2)
    local brokenEquipped = equippedItem and isBroken(equippedItem) and armorType(equippedItem) == work.wanted
    if not brokenEquipped and not work.stowUnconfirmed then
        local selector = brokenCarriedSelector(inventory, work)
        if selector then
            for _, pack in ipairs(inventory.packs) do
                if not work.stowTried[pack.command] then
                    if pack.closed then
                        pack.closed = false
                        work.opened[pack.command] = true
                        work.openingForStow = pack.command
                        return request("open " .. pack.command, "stow open", "Opening backpack for broken " .. work.wanted)
                    end
                    work.stowTried[pack.command] = true
                    return request("put " .. selector .. " in " .. pack.command, "stow",
                        "Stowing broken " .. work.wanted)
                end
            end
            if not work.stowBlocked then
                work.stowBlocked = true
                self.message("Could not stow the broken " .. work.wanted .. " yet. Looking for a spare.")
            end
        end
    end
    if equippedItem then
        if acceptsReplacement(work, equippedItem) then
            if work.slot == "(shield arm)" then self.shieldChecked = true end
            if work.slot == "(body armor)" then
                self.replacementArmor = not intactArmor(equippedItem, work.wanted) and armorType(equippedItem) or nil
            end
            self:finish("Verified " .. equippedItem .. " in the " .. slotName .. " slot.")
        else
            local worn = equippedItem == work.justWorn and armorType(equippedItem)
                or (armorType(equippedItem) == work.wanted and not intactArmor(equippedItem, work.wanted) and work.wanted)
            local keyword = worn and gearKeyword(worn, self.objectKeywords)
            if keyword and keyword:match("^[a-z][a-z%-]*$") then
                local index, selector = 0, nil
                for _, item in ipairs(inventory.worn) do
                    if matchesKeyword(item, keyword) then
                        index = index + 1
                        if item == equippedItem then selector = numbered(keyword, index); break end
                    end
                end
                if selector then
                    work.justWorn = equippedItem
                    return request("remove " .. selector, "remove", "Removing " .. equippedItem)
                end
            end
            self:finish("The " .. slotName .. " slot contains " .. equippedItem .. ". Check equipment manually.")
        end
        return next(pending) ~= nil
    end

    local choices = replacementChoices(inventory.carried, work, self.objectKeywords)
    for _, selector in ipairs(choices) do
        if not work.tried[selector] then
            work.tried[selector] = true
            local command = work.slot == "(shield arm)" and "ready " or "wear "
            return request(command .. selector, "wear", "Trying " .. selector .. " for " .. work.wanted)
        end
    end

    local pack = inventory.packs[work.packIndex]
    if not pack then
        if work.slot == "(shield arm)" then self.shieldChecked = true end
        self:finish("Could not equip a spare " .. work.wanted .. " from inventory or backpacks.")
        return next(pending) ~= nil
    end
    if work.inside then
        local selector = table.remove(work.inside, 1)
        if selector then
            return request("get " .. selector .. " from " .. pack.command, "get", "Retrieving spare " .. work.wanted)
        end
        work.inside = nil
        work.packIndex = work.packIndex + 1
        return true
    end
    if pack.closed then
        pack.closed = false
        work.opened[pack.command] = true
        return request("open " .. pack.command, "open", "Opening backpack to check for a spare " .. work.wanted)
    end
    return request("look in " .. pack.command, "look", "Looking in backpack for " .. work.wanted)
end

Gear.itemName = itemName
Gear.inventoryItem = inventoryItem
Gear.intactArmor = intactArmor
Gear.armorChoices = armorChoices

return Gear
