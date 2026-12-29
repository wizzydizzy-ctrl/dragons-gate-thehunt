-- Each row is { label, value, optional color }. Boolean values use ON and OFF.
return function(name, version, rows)
    local colored = type(cecho) == "function"
    local add = colored and cecho or echo
    local function paint(color, value)
        return colored and ("<" .. color .. ">" .. value .. "<reset>") or value
    end

    local function safe(value)
        return tostring(value):gsub("[%c]", " "):gsub("[<>]", { ["<"] = "[", [">"] = "]" })
    end
    local function width(value)
        local _, count = value:gsub("[^\128-\191]", "")
        return count
    end
    local labelWidth, valueWidth = 23, 37
    local frame = "+" .. string.rep("-", labelWidth + valueWidth + 3) .. "+"
    local border = paint("grey", frame)
    local edge = paint("grey", "|")
    local function wrap(value)
        local lines, line = {}, ""
        for token in safe(value):gmatch("%S+") do
            local word = token
            if line ~= "" and width(line) + width(word) + 1 > valueWidth then
                lines[#lines + 1], line = line, ""
            end
            while width(word) > valueWidth do
                local cut, columns = 0, 0
                for char in word:gmatch("[^\128-\191][\128-\191]*") do
                    if columns == valueWidth then break end
                    cut, columns = cut + #char, columns + 1
                end
                lines[#lines + 1], word = word:sub(1, cut), word:sub(cut + 1)
            end
            if word ~= "" then line = line == "" and word or line .. " " .. word end
        end
        if line ~= "" or #lines == 0 then lines[#lines + 1] = line end
        return lines
    end
    local title = safe(name) .. (version and "  v" .. safe(version) or "")
    local out = {
        "", border,
        edge .. " " .. paint("cyan", title) .. string.rep(" ", #frame - width(title) - 3) .. edge,
        border,
    }
    for _, row in ipairs(rows) do
        local value, color = row[2], row[3]
        if type(value) == "boolean" then
            color = value and "green" or "red"
            value = value and "ON" or "OFF"
        end
        for index, line in ipairs(wrap(value == nil and "Unknown" or value)) do
            local label = index == 1 and row[1] or ""
            local padding = string.rep(" ", valueWidth - width(line))
            out[#out + 1] = edge .. " " .. label .. string.rep(" ", labelWidth - width(label) + 1)
                .. (color and paint(color, line) or line) .. padding .. " " .. edge
        end
    end
    out[#out + 1] = border
    out[#out + 1] = ""
    add(table.concat(out, "\n"))
end
