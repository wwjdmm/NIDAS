local parser = {}

-- Returns given number formatted as XXX,XXX,XXX
function parser.splitNumber(number, delim)
    delim = delim or ","
    if delim == "" then return tostring(number) end
    -- 先把数字转成整数字符串。用 "%0.f" 强制定点输出，避免 Lua 的 tostring 对
    -- 6e15 这类大浮点数输出 "6e+15" 或 "1500000000000000.0"（完全显示模式会
    -- 混入小数点或科学计数 e）。
    local intPart = math.floor(math.abs(number) + 0.5)
    local string = string.format("%.0f", intPart)
    local sign = (number < 0) and -1 or 1
    local formattedNumber = {}
    for i = 1, #string do
        local n = string:sub(i, i)
        formattedNumber[i] = n
        if ((#string - i) % 3 == 0) and (#string - i > 0) then
            formattedNumber[i] = formattedNumber[i] .. delim
        end
    end
    if (sign < 0) then table.insert(formattedNumber, 1, "-") end
    return table.concat(formattedNumber, "")
end

function parser.metricNumber(number, format)
    format = format or "%.1f"
    if math.abs(number) < 1000 then return tostring(math.floor(number)) end
    -- 先处理非有限数，避免下面除以 1000^power 时得到 nan 或一直越界。
    if number ~= number then return "nan" end
    if number == math.huge then return "inf" end
    if number == -math.huge then return "-inf" end
    local suffixes = {"k", "M", "G", "T", "P", "E", "Z", "Y"}
    local power = 1
    -- 后缀表到 Y 为止；更大的数（例如 LSC 的 EU 超过 1e27）没有对应后缀，
    -- 改用科学计数法，否则 power 会越界、suffixes[power] 为 nil 导致拼接崩溃。
    while power < #suffixes and math.abs((number / 1000 ^ power)) > 1000 do power = power + 1 end
    if math.abs((number / 1000 ^ power)) > 1000 then
        return string.format("%.2e", number)
    end
    return tostring(string.format(format, (number / 1000 ^ power)))..suffixes[power]
end

function parser.getInteger(string)
    if type(string) == "string" then
        local numberString = string.gsub(string, "([^0-9]+)", "")
        if tonumber(numberString) then
            return math.floor(tonumber(numberString) + 0)
        end
        return 0
    else
        return 0
    end
end

function parser.split(string, sep)
    if sep == nil then sep = "%s" end
    local words = {}
    for str in string.gmatch(string, "([^"..sep.."]+)") do
        table.insert(words, str)
    end
    return words
end

function parser.percentage(number) return
    (math.floor(number * 1000) / 10) .. "%" end

-- 按点号逐段比较版本号，避免 tonumber("1.7") > tonumber("1.68") 之类的误判。
-- 返回 1 表示 a 更新，-1 表示 b 更新，0 表示相同。
-- 逐段按数字比较，这样 "1.10" 会正确大于 "1.9"。
function parser.compareVersions(a, b)
    a = tostring(a or "")
    b = tostring(b or "")
    local aParts, bParts = {}, {}
    for part in a:gmatch("%d+") do table.insert(aParts, tonumber(part)) end
    for part in b:gmatch("%d+") do table.insert(bParts, tonumber(part)) end
    local n = math.max(#aParts, #bParts)
    for i = 1, n do
        local av = aParts[i] or 0
        local bv = bParts[i] or 0
        if av > bv then return 1 end
        if av < bv then return -1 end
    end
    return 0
end

-- 估算文本在 OpenGlasses 上的显示宽度：ASCII 记 1 单位，CJK（UTF-8 多字节）记 2 单位。
-- 用于按文字宽度反推位置；直接用 #（字节数）会把中文算得过宽。
function parser.displayWidth(text)
    local width = 0
    for i = 1, #text do
        local byte = text:byte(i)
        if byte < 0x80 then
            width = width + 1
        elseif byte >= 0xC0 then
            width = width + 2
        end
    end
    return width
end

function parser.stripColors(string)
    return string.gsub(string, "§.", "")
end

return parser
