-- Shared by the player packages in this Mudlet profile.
local words = { pickup = {}, sale = {}, pickupMisses = {}, saleMisses = {} }
local path = getMudletHomeDir() .. "/DragonGateLootWords.json"
local file = io.open(path, "rb")
if file then
    local text = file:read(1048577)
    file:close()
    if text and #text <= 1048576 then
        local ok, saved = pcall(yajl.to_value, text)
        if ok and type(saved) == "table" then
            for kind in pairs(words) do
                if type(saved[kind]) == "table" then words[kind] = saved[kind] end
            end
        end
    end
end

local forbidden = { all = true, everything = true, anything = true, confirm = true, coin = true, coins = true }
local shared = { pickup = words.pickup, sale = words.sale }
local function valid(kind, name, word)
    return (kind == "pickup" or kind == "sale") and type(name) == "string" and #name <= 120
        and type(word) == "string" and word:match("^[a-z][a-z0-9'-]+$") and not forbidden[word]
end

local function save()
    local target = io.open(path .. ".tmp", "wb")
    if not target then return end
    local written = target:write(yajl.to_string(words))
    local closed = target:close()
    if written and closed then os.rename(path .. ".tmp", path) end
end

function shared.rejected(kind, name, word)
    local section = words[kind .. "Misses"]
    local misses = section and section[name]
    return type(misses) == "table" and misses[word] == true
end

function shared.reject(kind, name, word)
    if not valid(kind, name, word) or shared.rejected(kind, name, word) then return end
    local section = words[kind .. "Misses"]
    local misses = type(section[name]) == "table" and section[name] or {}
    misses[word] = true
    section[name] = misses
    if words[kind][name] == word then words[kind][name] = nil end
    save()
end

function shared.remember(kind, name, word)
    if not valid(kind, name, word) then return end
    local misses = words[kind .. "Misses"][name]
    local rejected = type(misses) == "table" and misses[word] == true
    if words[kind][name] == word and not rejected then return end
    if rejected then misses[word] = nil end
    words[kind][name] = word
    save()
end

return shared
