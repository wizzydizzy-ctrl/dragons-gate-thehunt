-- Starter spell names, ranks, runes, and restrictions from the public player manual.
-- https://www.dragons-gate.com/manual/characters/classes/spells/
-- Delay and damage values are local pacing and ranking estimates.
local records = {}
local function add(name, level, class, path, runes, effect, shape, average, delay, attack, touch, gods, race)
    local labels = {}
    for index, rune in ipairs(runes) do labels[index] = index .. " – " .. rune end
    records[#records + 1] = {
        name = name, level = level, class = class, subclass = path or "Any", race = race or "Any",
        gods = gods or "Any", runes = labels, shape = shape, event = effect,
        dice = 0, sides = 0, base = average, perLevel = 0, cap = average,
        cost = 4, delay = delay, castChance = 50, attack = attack, harmful = attack, touch = touch,
    }
end

local dragon = "Dragon/1st  Dragon/2nd  Dragon/3rd  Dragon/4th"
local heart = "Cleric/Heart"
local hand = "Cleric/Hand"
local heartOrSword = "Cleric/Heart  Cleric/Sword"
add("righteous globe", 5, "Cleric", heart, {"light"}, 122, "25 – globe", 5, 8, false, false,
    "Odarous  Sa  Set  Unknown  Rinanni  Elindale")
add("healer's touch", 1, "Cleric", heartOrSword, {"heal"}, 19, "44 – touch", 14, 5)
add("vigor touch", 1, "Cleric", heartOrSword, {"vigor"}, 21, "44 – touch", 18, 8)
add("spirit vigor", 2, "Cleric", hand, {"vigor"}, 21, "63 – spirit", 18, 8)
add("touch of illness", 3, "Cleric", heart, {"illness"}, 19, "44 – touch", 14, 5, true, true)
add("light dart", 4, "Cleric", heart, {"light"}, 188, "16 – dart", 13, 5, true, false,
    "Odarous  Sa  Unknown  Rinanni  Elindale")
add("darkness dart", 4, "Cleric", heart, {"darkness"}, 188, "16 – dart", 13, 5, true, false,
    "Sa  Set  Taath")
records[#records].excludeRace = "secian"
add("holy water", 5, "Cleric", "Cleric/Hand  Cleric/Heart  Cleric/Sword", {"holy"}, 19, "47 – mist", 14, 6, true)
add("dragon dart", 1, "Any", dragon, {"dragon"}, 190, "16 – dart", 15, 5, true, false, nil, "Dragon")
add("dragon vigor", 2, "Any", dragon, {"dragon", "vigor"}, 21, "3 – aura", 18, 8, false, false, nil, "Dragon")
records[#records].cost = 3
add("force fist", 1, "Fighter", nil, {"force"}, 192, "20 – fist", 7, 6, true, true)
add("crushing fist", 1, "Barbarian", nil, {"war"}, 192, "20 – fist", 7, 6, true, true)
add("poison dart", 1, "Thief", nil, {"poison"}, 190, "16 – dart", 7, 6, true)
add("pain chant", 1, "Bard", nil, {"pain"}, 19, "chant", 7, 6, true)
add("vibration chant", 3, "Bard", nil, {"vibration"}, 19, "chant", 11, 6, true)
add("vigor song", 2, "Bard", nil, {"vigor"}, 21, "36 – song", 18, 10)
add("plant spike", 1, "Forester", nil, {"plant"}, 190, "spike", 7, 6, true)
add("nature's renewal", 2, "Forester", nil, {"nature", "vigor"}, 21, "3 – aura", 15, 10)
add("telekinetic blast", 2, "Psion", nil, {"psi", "pain"}, 19, "16 – dart", 9, 6, true)
add("secian forgiveness", 1, "Any", nil, {"cure"}, 19, "3 – aura", 14, 3, false, false, nil, "Secian")

local schools = {
    {"Earth", "dust", "touch of dust", "stone", "stone dart", "earth"},
    {"Air", "cold", "chill touch", "lightning", "lightning dart", "air"},
    {"Fire", "fire", "touch of fire", "fire", "fire dart", "fire"},
    {"Water", "ice", "touch of ice", "ice", "ice dart", "water"},
    {"Non-Elemental", "acid", "touch of acid", "magick", "magick dart", "magick"},
}
for _, school in ipairs(schools) do
    local path = "Mage/" .. school[1]
    add(school[3], 1, "RuneMage", path, {school[2]}, 19, "44 – touch", 8, 6, true, true)
    add("vigor of " .. school[6], 3, "RuneMage", path, {school[6], "vigor"}, 21, "3 – aura", 18, 8)
    add(school[5], 4, "RuneMage", path, {school[4]}, 190, "16 – dart", 13, 6, true)
end

return { records = records }
