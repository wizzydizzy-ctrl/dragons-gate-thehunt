-- Shared by the player packages in this Mudlet profile.
local words = { pickup = {}, sale = {} }
local path = getMudletHomeDir() .. "/DragonGateLootWords.json"
local file = io.open(path, "rb")
if file then
    local text = file:read(524289)
    file:close()
    if text and #text <= 524288 then
        local ok, saved = pcall(yajl.to_value, text)
        if ok and type(saved) == "table" then
            for _, kind in ipairs({ "pickup", "sale" }) do
                if type(saved[kind]) == "table" then words[kind] = saved[kind] end
            end
        end
    end
end

local forbidden = { all = true, everything = true, anything = true, confirm = true, coin = true, coins = true }
local shared = { pickup = words.pickup, sale = words.sale }
function shared.remember(kind, name, word)
    local entries = words[kind]
    if entries and type(name) == "string" and #name <= 120 and type(word) == "string"
        and word:match("^[a-z][a-z0-9'-]+$") and not forbidden[word] and entries[name] ~= word then
        entries[name] = word
        local target = io.open(path .. ".tmp", "wb")
        if not target then return end
        local written = target:write(yajl.to_string(words))
        local closed = target:close()
        if written and closed then os.rename(path .. ".tmp", path) end
    end
end

return shared
