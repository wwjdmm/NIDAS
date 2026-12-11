--Naming scheme: Use American naming of "Colors"
--Internally, use Hex values for all data "0x000000"
--The default colors.lua installed by OpenOS needs to be deleted
local colors = {
    red = 0xFF0000,
    lime = 0x00FF00,
    blue = 0x0000FF,
    magenta = 0xFF00FF,
    yellow = 0xFFFF00,
    cyan = 0x00FFFF,
    greenYellow = 0xADFF2F,
    green = 0x008000,
    darkOliveGreen = 0x556B2F,
    indigo = 0x4B0082,
    purple = 0x800080,
    electricBlue = 0x00A6FF,
    dodgerBlue = 0x1E90FF,
    steelBlue = 0x4682B4,
    darkSlateBlue = 0x483D8B,
    midnightBlue = 0x191970,
    darkBlue = 0x000080,
    darkOrange = 0xFFA500,
    rosyBrown = 0xBC8F8F,
    golden = 0xDAA520,
    maroon = 0x800000,
    black = 0x000000,
    white = 0xFFFFFF,
    gray = 0x3C5B72,
    lightGray = 0xA9A9A9,
    darkGray = 0x181828,
    darkSlateGrey = 0x2F4F4F
}

for name, value in pairs(colors) do
    if type(value) == "number" then
        colors[value] = name
    end
end

-- 颜色中文显示名（英文 key -> 中文），用于 GUI 下拉与当前值显示。
colors.cn = {
    red = "红色",
    lime = "青柠色",
    blue = "蓝色",
    magenta = "品红色",
    yellow = "黄色",
    cyan = "青色",
    greenYellow = "黄绿色",
    green = "绿色",
    darkOliveGreen = "深橄榄绿",
    indigo = "靛蓝色",
    purple = "紫色",
    electricBlue = "电光蓝",
    dodgerBlue = "道奇蓝",
    steelBlue = "钢蓝色",
    darkSlateBlue = "深石板蓝",
    midnightBlue = "午夜蓝",
    darkBlue = "深蓝色",
    darkOrange = "深橙色",
    rosyBrown = "玫瑰棕",
    golden = "金色",
    maroon = "栗色",
    black = "黑色",
    white = "白色",
    gray = "灰色",
    lightGray = "浅灰色",
    darkGray = "深灰色",
    darkSlateGrey = "深石板灰"
}

colors.display = function(name)
    return colors.cn[name] or name
end

return colors
