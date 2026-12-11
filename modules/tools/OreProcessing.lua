local OreProcessing = {}

local component = require("component")
local serialization = require("serialization")
local colors = require("lib.graphics.colors")
local gui = require("lib.graphics.gui")
local graphics = require("lib.graphics.graphics")
local renderer = require("lib.graphics.renderer")
local event = require("event")
local sides = require("sides")

local transposer = {}
local drawn = false
local idPages
local oreAddr = {help = true, legacy = false}
local oreFilters = {}
local search = {}
local windowRefresh
local refreshFilters
local searchKey = {keyword = ""}
local logoPage
local pageBuffer = {}
local input = {}
local savingMode
local shouldListen = {listen = false, args = {}}
local orientation
local transposerSides = {}

local debugnumber = 0
local function debugnum(num, y, type)
    local screenY
    if y then screenY = y else screenY = 1 end
    require("term").setCursor(1,screenY)
    if num ~= nil then
        if type == "table" then
            for k, v in pairs(num) do print(k, v) end
        else
            print(num)
        end
    else
        print(debugnumber)
        debugnumber = debugnumber + 1
    end
end

local function save()
    local file = io.open("/home/NIDAS/settings/oreFilters", "w")
    file:write(serialization.serialize(oreFilters))
    file:close()
    local file = io.open("/home/NIDAS/settings/oreAddr", "w")
    file:write(serialization.serialize(oreAddr))
    file:close()
end

local function load()
    local file = io.open("/home/NIDAS/settings/oreFilters", "r")
    if file then
        oreFilters = serialization.unserialize(file:read("*a")) or {}
        file:close()
        renderer.update()
    end
    local file = io.open("/home/NIDAS/settings/oreAddr", "r")
    if file then
        oreAddr = serialization.unserialize(file:read("*a")) or {}
        file:close()
        if oreAddr[1] and oreAddr[2] then
            transposer = {component.proxy(component.get(oreAddr[1])), component.proxy(component.get(oreAddr[2]))}
        end
        orientation = oreAddr[3] or "North"
    end
end

local function filterByLabel(data, keyword)
    local filtered = {}
    for key, value in pairs(data) do
        if string.find(string.lower(value.name), string.lower(keyword)) ~= nil then
            filtered[key] = value
        end
    end
    return filtered
end

local function searchFilter(keyword)
    if type(keyword) == "string" then
        for ID, entry in pairs(oreFilters) do
            if entry.name == keyword then
                return ID
            end
        end
    elseif type(keyword) == "number" then
        for ID, entry in pairs(oreFilters) do
            if entry.damage == keyword then
                return ID
            end
        end
    end
    return false
end

local function addFilter(name, filter, damage)
    if not searchFilter(name) then
        table.insert(oreFilters, {name = name, damage = damage, filter = filter})
        save()
        refreshFilters(searchKey.keyword)
        return true
    else
        return false
    end
end

local function modifyFilter(filter, desired)
    local target = searchFilter(filter)
    if target then
        oreFilters[target].filter = desired
        save()
        refreshFilters(searchKey.keyword)
        return true
    else
        return false
    end
end

local function removeFilter(name)
    local target = searchFilter(name)
    if target then
        table.remove(oreFilters, target)
        save()
        refreshFilters(searchKey.keyword)
        return true
    else
        return false
    end
end

--- Generates a 10x3 button at reference coordinates for confirmation purposes
---@param x number @ reference coordinate
---@param y number @ reference coordinate
---@return boolean
local function confirm(x, y)
    local context = graphics.context()
    local buttonpage
    local function yes()
        removeFilter(input["name"])
        windowRefresh()
        return true
    end
    buttonpage = gui.bigButton(x, y, "确认？", yes)
    table.insert(pageBuffer, buttonpage)
    renderer.update()
end

--- prepares the right side pane for a new page
local function pagePrep()
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    if #pageBuffer > 0 then
        renderer.removeObject(pageBuffer)
        pageBuffer = {}
    end
    input = {}
    shouldListen.listen = false
    savingMode = nil
    context.gpu.fill(middle + 1, 1, context.width - middle, context.height - 2, " ")
end

--first arg is ignored, as it's the signal name
local function saveButton(_, mode)
    local context = graphics.context()
    local savemode
    if mode == "save" then
        savemode = addFilter
    elseif mode == "modify" then
        savemode = modifyFilter
    end
    table.insert(pageBuffer, gui.bigButton(context.width - 13, 1, "保存过滤器", savemode, {input["name"], input["filter"], input["damage"]}))
    renderer.update()
end

local function cancel()
    pagePrep()
    windowRefresh()
    event.ignore("filter_manipulation", saveButton)
end

local function cancelButton()
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    table.insert(pageBuffer, gui.bigButton(context.width - 8, context.height - 5, "取消", cancel))
end

local function drawLogo(logo)
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    renderer.removeObject(logoPage)
    logoPage = renderer.createObject(middle + 2, 1, #logo[1], 3)
    context.gpu.setActiveBuffer(logoPage)
    graphics.outline(1, 1, logo, gui.primaryColor())
    context.gpu.setActiveBuffer(0)
    return logoPage
end

local function addPage()
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    local length = context.width - middle - 5
    local logo = {
        "◢█◣ ██◣ ██◣   ███ ◥█◤ █   ◥█◤ ███ ██◣",
        "█▃█ █ █ █ █   █▅   █  █    █  █▄  █ ◤",
        "◤ ◥ ██◤ ██◤   █   ◢█◣ ███  █  █▆▆ █◥◣"
    }
    pagePrep()
    drawLogo(logo)
    local editor = renderer.createObject(middle + 2, 5, length, context.height - 7)
    local nameInput = {}
    table.insert(pageBuffer, editor)
    context.gpu.setActiveBuffer(editor)
    graphics.text(math.floor(length / 2) - 6, 1, "过滤器条目", gui.primaryColor())
    graphics.text(1, 4, "过滤器名称:", colors.white, true)
    graphics.text(1, 5, "过滤器输出:", colors.white, true)
    local attributeData = {
         {name = "", attribute = "name", type = "string", defaultValue = "None"},
         {name = "", attribute = "filter", type = "number", defaultValue = "None"}
    }
    local information = {
        {text = "可用的过滤器如下："},
        {text = "1: 主要副产物"},
        {text = "2: 洗矿机清洗（次要副产物）"},
        {text = "3: 化学浸洗 + 汞（次要副产物）"},
        {text = "4: 三级副产物"},
        {text = "5: 熔炼"},
        {text = "6: 宝石筛分"},
        {text = "7: 特殊用途"}
    }
    if oreAddr.legacy then
        table.insert(information, {text = nil})
        table.insert(information, {text = "检测到旧版模式；使用需要伤害值", color = gui.primaryColor()})
        table.insert(information, {text = "GT++ 矿物：伤害值输入 0 或 -1"})
        table.insert(information, {text = "设为 0 时会自动转换为 -1"})
        graphics.text(1, 6, "伤害值:", colors.white, true)
        table.insert(attributeData, {name = "", attribute = "damage", type = "number", defaultValue = "None"})
    else
        input["damage"] = -1
    end
    gui.multiLineText(1, 7, information, colors.white)
    gui.multiAttributeList(middle + 16, 7, editor, nameInput, attributeData, input, _, context.width - middle + 16)

    shouldListen.listen = true
    savingMode = "save"
    table.insert(pageBuffer, nameInput)
    context.gpu.setActiveBuffer(0)
    event.listen("filter_manipulation", saveButton)
    
    cancelButton()
    renderer.update()
end

local function modifyPage(id)
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    local length = context.width - middle - 5
    local filter = oreFilters[id]
    local logo = {
        "███ ██◣ ◥█◤ ◥█◤   ███ ◥█◤ █   ◥█◤ ███ ██◣",
        "█▄  █ █  █   █    █▅   █  █    █  █▄  █ ◤",
        "█▆▆ ██◤ ◢█◣  █    █   ◢█◣ ███  █  █▆▆ █◥◣"
    }
    pagePrep()
    drawLogo(logo)
    local editor = renderer.createObject(middle + 2, 5, length, context.height - 7)
    local nameInput = {}
    table.insert(pageBuffer, editor)
    context.gpu.setActiveBuffer(editor)
    graphics.text(math.floor(length / 2) - 6, 1, "过滤器条目", gui.primaryColor())
    graphics.text(1, 4, "过滤器名称:   "..(filter.name or "错误"), colors.white, true)
    graphics.text(1, 5, "过滤器输出:", colors.white, true)
    local attributeData = {
        {name = "", attribute = "filter", type = "number", defaultValue = filter.filter or "ERROR"}
    }
    input["name"] = filter.name
    input["damage"] = filter.damage
    local information = {
        {text = "可用的过滤器如下：", color = colors.white},
        {text = "1: 主要副产物"},
        {text = "2: 洗矿机清洗（次要副产物）"},
        {text = "3: 化学浸洗 + 汞（次要副产物）"},
        {text = "4: 三级副产物"},
        {text = "5: 熔炼"},
        {text = "6: 宝石筛分"},
        {text = "7: 特殊用途"}
    }
    if oreAddr.legacy then
        table.insert(information, {text = nil})
        table.insert(information, {text = "Legacy Mode detected; damage values required for use", color = gui.primaryColor()})
        graphics.text(1, 6, "伤害值:  "..(filter.damage or "错误"), colors.white, true)
    end
    information[filter.filter + 1].color = gui.primaryColor()
    gui.multiLineText(1, 7, information, gui.borderColor())
    gui.multiAttributeList(middle + 16, 8, editor, nameInput, attributeData, input, _, context.width - middle + 16)
    shouldListen.listen = true
    savingMode = "modify"
    event.listen("filter_manipulation", saveButton)
    context.gpu.setActiveBuffer(0)
    
    cancelButton()
    table.insert(pageBuffer, gui.bigButton(middle + 2, context.height - 5, "移除过滤器", confirm, {middle + 18,context.height - 5}))
    renderer.update()
end

local function page2()
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    local logo = {
        "◥█◤ █◣█ ███ ◢█◣",
        " █  ███ █▅  █ █",
        "◢█◣ █◥█ █   ◥█◤"
    }
    pagePrep()
    drawLogo(logo)
    local infoPanel = renderer.createObject(middle + 2, 5, context.width - middle - 2, context.height - 7)
    table.insert(pageBuffer, infoPanel)
    context.gpu.setActiveBuffer(infoPanel)
    local secondPage = {
        {text = "可用的过滤器如下：", color = gui.primaryColor()},
        {text = "1: 主产物 (macerate-centrifuge-output)"},
        {text = "2: 洗矿机清洗 (orewash-recycle)"},
        {text = "3: 化学浸洗 + 汞 (chembath-recycle)"},
        {text = "4: 三级产物 (thermal centrifuge-macerate-output)"},
        {text = "5: 主熔炼 (smelt-macerate-package-output)"},
        {text = "6: 筛分 (sift-output)"},
        {text = "7: 特殊 (special)"},
        {text = "8: 溢出/无过滤 (output)"},
        {}, 
        {text = "「Recycle」表示物品送回工作存储。", color = gui.primaryColor()},
        {text = "「Output」表示物品送往你的 ME 系统等。", color = gui.primaryColor()},
        {},
        {text = "输出可以按你的喜好自定义。"},
        {},
        {text = "建议优先处理回收的物品，"},
        {text = "再处理新进来的物品。"}
    }
    if oreAddr.legacy then
        table.insert(secondPage, {text = nil})
        table.insert(secondPage, {text = "检测到旧版模式；使用需要伤害值", color = gui.primaryColor()})
        table.insert(secondPage, {text = "按 F3+H 或在 NEI 中开启物品 ID 即可查看伤害值。"})
        table.insert(secondPage, {text = "它就是那个第二个数字。"})
    end
    gui.multiLineText(1, 1, secondPage, colors.white)
    context.gpu.setActiveBuffer(0)
    table.insert(pageBuffer, gui.bigButton(context.width - 12, 1, "添加过滤器", addPage))
    table.insert(pageBuffer, gui.bigButton(middle + 2, context.height - 5, "返回", windowRefresh))
    renderer.update()
end

local function aboutPage()
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    local logo = {
        "◥█◤ █◣█ ███ ◢█◣",
        " █  ███ █▅  █ █",
        "◢█◣ █◥█ █   ◥█◤"
    }
    pagePrep()
    drawLogo(logo)
    --draw other information here
    local infoPanel = renderer.createObject(middle + 2, 5, context.width - middle - 2, context.height - 7)
    table.insert(pageBuffer, infoPanel)
    context.gpu.setActiveBuffer(infoPanel)
    local aboutText = {
        {text = "此模块需要特定的物理摆放才能运行。", color = gui.primaryColor()},
        {text = "此模块靠一对转运器（transposer）从中央的"},
        {text = "「工作存储」把物品抽到 8 个输出箱中。"},
        {text = "注意：所有用到的箱子都只能有 1 格。之后", color = colors.red},
        {text = "如果我在意且不影响性能的话可能会改。合法", color = colors.red},
        {text = "的箱子包括小箱子、泥土箱子等。", color = colors.red},
        {text = "请按如下方式放置转运器和箱子："},
        {},
        {text = "    [1]     [6]"},
        {text = "[2][T/8][W][T/7][5]"},
        {text = "    [3]     [4]"},
        {},
        {text = "其中 [T] = 转运器，[W] = 工作存储，"},
        {text = "[数字] = 输出箱。"},
        {text = "输出 7 和 8 放在转运器上方。", color = gui.primaryColor()},
        {text = "电缆走底部。把每个箱子连到对应的"},
        {text = "处理流水线。强烈建议使用快速、整组"},
        {text = "抽取的方式。"},
        {text = "在配置窗口里根据上面的图选择你的转运器", color = gui.primaryColor()},
        {text = "和朝向。1 是左，2 是右。", color = gui.primaryColor()},
        {text = "在配置里设置并识别转运器之前，你无法", color = colors.red},
        {text = "添加过滤器或运行此模块。", color = colors.red},
        {},
        {text = "此信息可通过关闭「安装辅助」来隐藏。", color = gui.borderColor()}
    }
    if oreAddr.help then
        gui.multiLineText(1, 1, aboutText, colors.white)
        table.insert(pageBuffer, gui.bigButton(context.width - 8, context.height - 5, "第 2 页", page2))
    end
    context.gpu.setActiveBuffer(0)
    table.insert(pageBuffer, gui.bigButton(context.width - 12, 1, "添加过滤器", addPage))
    renderer.update()
end

--- draws the list of filters, filtered by param filterString
---@param filterString string @ search keyword
local function displayFilters(filterString)
    filterString = filterString or ""
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    local topHeight = 4
    local height = context.height - topHeight - 1
    local maxEntries = height - topHeight - 3
    context.gpu.fill(1, topHeight, middle - 1, height, " ")
    local function formCurrentView(filters)
        if idPages ~= nil then
            renderer.removeObject(idPages)
        end
        local buttons = {}
        for k, entry in pairs(filters) do
            table.insert(
                buttons,
                {name = filters[k].name, func = modifyPage, args = {k}}
            )
            if k > maxEntries then break end
        end
        idPages = gui.multiButtonList(1, topHeight, buttons, middle - 1, height, "过滤器", colors.white, true)
        context.gpu.setActiveBuffer(0)
    end
    local filteredFilters = filterByLabel(oreFilters, filterString)
    formCurrentView(filteredFilters)
    renderer.update(idPages)
end
refreshFilters = displayFilters

local function searchBox()
    local context = graphics.context()
    local middle = math.floor(context.width / 2)
    local searchFrame = renderer.createObject(1, 1, middle - 1, 3)
    local top = "╭"
    local mid = "│"
    local bottom = "╰"
    for i = 1, middle - 4 do
        top = top .. "─"
        mid = mid .. " "
        bottom = bottom .. "─"
    end
    top = top .. "╮"
    mid = mid .. "│"
    bottom = bottom .. "╯"
    context.gpu.setActiveBuffer(searchFrame)
    graphics.text(1, 1, top, gui.primaryColor())
    graphics.text(1, 3, mid, gui.primaryColor())
    graphics.text(1, 5, bottom, gui.primaryColor())
    graphics.text(3, 3, "搜索:", colors.white)
    gui.multiAttributeList(2, 1, searchFrame, search, {{name = "搜索: ", attribute = "keyword", type = "string", defaultValue = ""}}, searchKey, nil, 35)
end

--[[
oreFilters is a table with the following format:
oreFilters {
    {name="[name of ore]",filter=[number]}
}
the filters are:
1: primary output (macerate-centrifuge-output)
2: purify with orewasher (orewash-recycle)
3: purify with chembath with mercury (chembath-recycle)
4: tertiary output (thermal centrifuge-macerate-output)
5: primary-smelt (smelt-macerate-package-output)
6: sift (sift-output)
7: special (output)
8: excess (output)

--]]

local function returnToMenu()
    drawn = false
    shouldListen.listen = false
    shouldListen.args = {}
    input = {}
    renderer.switchWindow("main")
    renderer.clearWindow("OreProcessing")
    renderer.update()
    debugnumber = 0 --debug line
end

---main window draw
local function displayWindow()
    drawn = true
    load()
    local context = graphics.context()
    local height = context.height
    local middle = math.floor(context.width / 2)
    renderer.switchWindow("OreProcessing")
    gui.smallButton(1, context.height, "< < < Return", returnToMenu, {}, nil, gui.primaryColor())
    --draw lower divider
    local divider = renderer.createObject(1, context.height - 1, context.width, 1)
    context.gpu.setActiveBuffer(divider)
    local bar = "▂▂▂"
    for i = 1, context.width - 6 do bar = bar .. "▄" end
    local bar = bar .. "▂▂▂"
    graphics.text(1, 1, bar, gui.borderColor())
    graphics.text(middle, 1, "▟", gui.borderColor())
    --draw middle divider
    local dividervert = renderer.createObject(middle, 1, 1, height - 2)
    context.gpu.setActiveBuffer(dividervert)
    for i = 1, height - 2 do
        graphics.text(1, i * 2 - 1, "▐", gui.borderColor())
    end
    context.gpu.setActiveBuffer(0)
    --function calls to draw extra stuff
    displayFilters(nil)            --refer to line 466
    searchBox()
    aboutPage()
    renderer.update()
end

--[[
physical section of the code
how I want to do this
     1    6
  2[t1]w[t2]5
    3    4
where w is the working storage

]]

local function setSides()
    if orientation == "North" then
        transposerSides[1] = sides.north
        transposerSides[2] = sides.west
        transposerSides[3] = sides.south
        transposerSides[4] = sides.south
        transposerSides[5] = sides.east
        transposerSides[6] = sides.north
        transposerSides[7] = sides.up
        transposerSides[8] = sides.up
        transposerSides["work"] = {sides.east, sides.west}
    elseif orientation == "South" then
        transposerSides[1] = sides.south
        transposerSides[2] = sides.east
        transposerSides[3] = sides.north
        transposerSides[4] = sides.north
        transposerSides[5] = sides.west
        transposerSides[6] = sides.south
        transposerSides[7] = sides.up
        transposerSides[8] = sides.up
        transposerSides["work"] = {sides.west, sides.east}
    elseif orientation == "East" then
        transposerSides[1] = sides.east
        transposerSides[2] = sides.north
        transposerSides[3] = sides.west
        transposerSides[4] = sides.west
        transposerSides[5] = sides.south
        transposerSides[6] = sides.east
        transposerSides[7] = sides.up
        transposerSides[8] = sides.up
        transposerSides["work"] = {sides.south, sides.north}
    elseif orientation == "West" then
        transposerSides[1] = sides.west
        transposerSides[2] = sides.south
        transposerSides[3] = sides.east
        transposerSides[4] = sides.east
        transposerSides[5] = sides.north
        transposerSides[6] = sides.west
        transposerSides[7] = sides.up
        transposerSides[8] = sides.up
        transposerSides["work"] = {sides.north, sides.south}
    end
end

local function checkInventory(inventory)
    local output
    local toUse
    if transposer[1] == nil or transposer[2] == nil then
        return nil
    end
    if inventory == 0 then
        output = transposer[1].getStackInSlot(transposerSides["work"][1], 1)
    elseif inventory <= 3 or inventory == 8 then
        output = transposer[1].getStackInSlot(transposerSides[inventory], 1)
        toUse = 1
    else
        output = transposer[2].getStackInSlot(transposerSides[inventory], 1)
        toUse = 2
    end
    if output then
        if string.sub(output.name, 1, 4) == "greg" or "bart" and oreAddr.legacy then
            output = output.damage
        else
            output = output.label
        end
    end
    return {output, toUse}
end

local function checkDatabase()
    local item, _ = table.unpack(checkInventory(0))
    if item and searchFilter(item) then
        return oreFilters[searchFilter(item)].filter
    elseif item then
        return 8
    end
    return false
end

local function moveItem(output)
    local label, _ = table.unpack(checkInventory(0))
    local used, toUse = table.unpack(checkInventory(output))
    if not used then
        transposer[toUse].transferItem(transposerSides["work"][toUse], transposerSides[output])
        return true
    end
    return false
end

windowRefresh = aboutPage
local refresh
local currentConfigWindow = {}

local function changeSetting(settingData, indexNumber, data)
    if indexNumber == 3 then
        oreAddr[indexNumber] = settingData
        orientation = settingData    
    elseif settingData == "None" then
        oreAddr[indexNumber] = "None"
        transposer[indexNumber] = nil
    else
        oreAddr[indexNumber] = settingData
        transposer[indexNumber] = component.proxy(component.get(settingData))
    end
    local x, y, gui, graphics, renderer, page = table.unpack(data)
    setSides()
    renderer.removeObject(currentConfigWindow)
    refresh(x, y, gui, graphics, renderer, page) --alias for OreProcessing.configure()
end

function OreProcessing.windowButton()
    return {name = "OreFilters", func = displayWindow}
end

function OreProcessing.configure(x, y, gui, graphics, renderer, page)
    local renderingData = {x, y, gui, graphics, renderer, page}
    graphics.context().gpu.setActiveBuffer(page)
    local function findTransposers(index)
        local onActivationTransposer = {}
        table.insert(onActivationTransposer, {displayName = "无", value = changeSetting, args = {"None", index, renderingData}})
        for address, componentType in component.list() do
            if componentType == "transposer" then
                table.insert(onActivationTransposer, {displayName = address, value = changeSetting, args = {address, index, renderingData}})
            end
        end
        return onActivationTransposer
    end
    for i=1, 2 do
        graphics.text(3, (i * 2) + 3, "转运器 "..tostring(i)..":")
    end
    graphics.text(3, 11, "朝向:")
    for i=1, 2 do
        local transLabel = oreAddr[i]
        if transLabel == "None" or transLabel == nil then transLabel = "无" end
        table.insert(currentConfigWindow, gui.smallButton(x+15, y+1+i, transLabel, gui.selectionBox, {x+16, y+i+1, findTransposers(i)}))
    end
    local onActivationOrientation = {
        {displayName = "北", value = changeSetting, args = {"North", 3, renderingData}},
        {displayName = "南", value = changeSetting, args = {"South", 3, renderingData}},
        {displayName = "东", value = changeSetting, args = {"East", 3, renderingData}},
        {displayName = "西", value = changeSetting, args = {"West", 3, renderingData}},
    }
    local orientationLabels = {North = "北", South = "南", East = "东", West = "西"}
    table.insert(currentConfigWindow, gui.smallButton(x+15, y+5, orientationLabels[orientation] or orientation, gui.selectionBox, {x+15, y+5, onActivationOrientation}))
    gui.multiAttributeList(x + 3, y + 6, page, currentConfigWindow, {{name = "安装辅助:", attribute = "help", type = "boolean", defaultValue = true},{name = "旧版模式:", attribute = "legacy", type = "boolean", defaultValue = true}}, oreAddr)
    local _, ySize = graphics.context().gpu.getBufferSize(page)
    table.insert(currentConfigWindow, gui.bigButton(x+2, y+tonumber(ySize)-4, "保存配置", save))
    renderer.update()
    return currentConfigWindow
end
refresh = OreProcessing.configure

local lastKeyword = searchKey.keyword

--- main loop
load()
setSides()
local item
function OreProcessing.update()
    item = checkDatabase()
    if item then
        moveItem(item)
    end
    if drawn then
        graphics.context().gpu.setActiveBuffer(0)
    end
    if drawn and lastKeyword ~= searchKey.keyword then      --since there's a bigger bug when displayWindow() calls displayFilters() WITH the proper arg rather than without,
        displayFilters(searchKey.keyword)                   --I'm not going to have it called with said arg to avoid said bug
        lastKeyword = searchKey.keyword                     --even though it makes this section of code useless, /shrug
    end
    if shouldListen.listen then
        if input["name"] and input["filter"] and input["damage"] then
            if string.match(tostring(input["filter"]), "[1234567]") then
                if input["damage"] == 0 then input["damage"] = -1 end
                event.push("filter_manipulation", savingMode)
                shouldListen.listen = false
            end
        end
    end
end

return OreProcessing