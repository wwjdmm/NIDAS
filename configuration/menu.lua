local gui = require("lib.graphics.gui")
local graphics = require("lib.graphics.graphics")
local renderer = require("lib.graphics.renderer")
local serialization = require("serialization")
local colors = require("lib.graphics.colors")
local descriptions = require("configuration.descriptions")
local parser = require("lib.utils.parser")

local component = require("component")

local selectionBoxWidth = 20
local location = {x = 2, y = 1}
local configurationData = {}

local modules = {
    {name = "抬头显示", module = "hud", desc = descriptions.hud},
    {name = "主服务器", module = "server", desc = descriptions.server},
    {name = "电力控制", module = "modules.tools.powerControl", desc = descriptions.powerControl},
    {name = "机器显示", module = "modules.displays.machineDisplay", desc = descriptions.machineDisplay},
    {name = "注魔", module = "modules.infusion", desc = descriptions.infusion},
    {name = "自动补货", module = "modules.tools.autostocker", desc = descriptions.autostocker},
    {name = "流体选择", module = "modules.displays.fluidSelector", desc = descriptions.fluidSelector},
    {name = "矿物处理", module = "modules.tools.OreProcessing", desc = descriptions.OreProcessing}
}
local processes = {}

local activatorVar = nil
local selector = nil
local deselector = nil

local function save()
    configurationData.modules = {}
    configurationData.processes = {}
    for i = 1, #modules do
        table.insert(
            configurationData.modules,
            {name = modules[i].name, module = modules[i].module, desc = modules[i].desc}
        )
    end
    for i = 1, #processes do
        table.insert(
            configurationData.processes,
            {name = processes[i].name, module = processes[i].module, desc = processes[i].desc}
        )
    end
    local file = io.open("/home/NIDAS/settings/enabledModules", "w")
    file:write(serialization.serialize(configurationData))
    file:close()
end

local deactivateVar = nil

local windows = {}
local windowOffset = 40
local function activate(module, displayName, desc, skipRendering)
    displayName = displayName or module
    if module == "server" or module == "local" then --Server or primary process is always #1
        table.insert(
            processes,
            1,
            {func = require(module), returnValue = nil, name = displayName, module = module, desc = desc}
        )
    else
        local moduleFunctions = require(module)
        table.insert(
            processes,
            {func = moduleFunctions, returnValue = nil, name = displayName, module = module, desc = desc}
        )
        if moduleFunctions.windowButton then
            table.insert(windows, moduleFunctions.windowButton())
        end
    end
    local found = 0
    for i = 1, #modules do
        if modules[i].module == module then
            found = i
        end
    end
    if found ~= 0 then
        table.remove(modules, found)
    end
    selector =
        activatorVar(
        location.x,
        location.y,
        selectionBoxWidth,
        graphics.context().height - 5,
        "启用",
        activate,
        modules,
        "可用",
        selector
    )
    deselector =
        activatorVar(
        location.x + selectionBoxWidth + 1,
        location.y,
        selectionBoxWidth,
        graphics.context().height - 5,
        "禁用",
        deactivateVar,
        processes,
        "已启用",
        deselector
    )
    if not skipRendering then
        renderer.update()
    end
end

local function deactivate(module)
    local found = 0
    for i = 1, #processes do
        if processes[i].module == module then
            table.insert(modules, {name = processes[i].name, module = processes[i].module, desc = processes[i].desc})
            found = i
        end
    end
    if found ~= 0 then
        table.remove(processes, found)
    end
    selector =
        activatorVar(
        location.x,
        location.y,
        selectionBoxWidth,
        graphics.context().height - 5,
        "启用",
        activate,
        modules,
        "可用",
        selector
    )
    deselector =
        activatorVar(
        location.x + selectionBoxWidth + 1,
        location.y,
        selectionBoxWidth,
        graphics.context().height - 5,
        "禁用",
        deactivate,
        processes,
        "已启用",
        deselector
    )
    renderer.update()
end
deactivateVar = deactivate

local function addWindowButtons()
    for i = 1, #windows do
        local data = windows[i]
        gui.bigButton(windowOffset, graphics.context().height - 4, data.name, data.func, _, _, true)
        windowOffset = windowOffset + #data.name + 2
    end
end

local function load()
    local file = io.open("/home/NIDAS/settings/enabledModules", "r")
    graphics.setContext({gpu = component.gpu, width = 125, height = 35})
    if file ~= nil then
        configurationData = serialization.unserialize(file:read("*a"))
        if configurationData ~= nil then
            for i = 1, #configurationData.processes do
                activate(
                    configurationData.processes[i].module,
                    configurationData.processes[i].name,
                    configurationData.processes[i].desc,
                    true
                )
            end
            local primaryScreen = configurationData.primaryScreen or component.screen.address
            gui.setColors(configurationData.primaryColor, configurationData.accentColor, configurationData.borderColor)
            graphics.setContext(
                {gpu = component.gpu, width = configurationData.xRes or 125, height = configurationData.yRes or 35}
            )
            graphics.context().width = graphics.context().width
            graphics.context().height = graphics.context().height
            renderer.setPrimaryScreen(primaryScreen)
            DEBUG = configurationData.debug or false
            legacyScaling = configurationData.legacyScaling or false
            renderer.setMulticasting(configurationData.multicasting and true)
        else
            configurationData = {}
        end
        file:close()
    end
end

local currentTab = nil
local function flush()
    if currentTab ~= nil then
        renderer.removeObject(currentTab)
    end
    currentTab = nil
end

local function infoScreen(x, y, width, height, text, title)
    flush()
    currentTab = gui.wrappedTextBox(x, y, width, height, text, title)
    renderer.update()
end

local function configScreen(x, y, width, height, title, data)
    flush()
    currentTab = gui.configMenu(x, y, width, height, title, data)
    graphics.context().gpu.setActiveBuffer(currentTab)
    local configurationTab = data.configure(x, y, gui, graphics, renderer, currentTab)
    currentTab = {currentTab}
    if configurationTab ~= nil then
        for i = 1, #configurationTab do
            table.insert(currentTab, configurationTab[i])
        end
    end
end

local function activator(x, y, width, height, functionName, mainFunction, dataSource, listName, storageVariable)
    if storageVariable ~= nil then
        renderer.removeObject(storageVariable)
    end
    local buttons = {}
    for i = 1, #dataSource do
        local onActivation = {
            {
                displayName = functionName,
                value = mainFunction,
                args = {dataSource[i].module, dataSource[i].name, dataSource[i].desc}
            },
            {
                displayName = "信息",
                value = infoScreen,
                args = {
                    location.x + 2 * selectionBoxWidth + 2,
                    location.y,
                    graphics.context().width - (location.x + 2 * selectionBoxWidth + 2),
                    graphics.context().height - 5,
                    dataSource[i].desc,
                    dataSource[i].name
                }
            },
            {
                displayName = "配置",
                value = configScreen,
                args = {
                    location.x + 2 * selectionBoxWidth + 2,
                    location.y,
                    graphics.context().width - (location.x + 2 * selectionBoxWidth + 2),
                    graphics.context().height - 5,
                    dataSource[i].name,
                    require(dataSource[i].module)
                }
            }
        }
        table.insert(
            buttons,
            {name = dataSource[i].name, func = gui.selectionBox, args = {x + width / 2, y + i, onActivation}}
        )
    end
    return gui.multiButtonList(x, y, buttons, width, height, listName .. " " .. "(" .. math.floor(#buttons) .. ")")
end
activatorVar = activator

local menuVariable = nil
local menu = {}
local function saveSettings()
    save()
    gui.setColors(configurationData.primaryColor, configurationData.accentColor, configurationData.borderColor)
    renderer.clear()
    component.gpu.setResolution(configurationData.xRes or 125, configurationData.yRes or 35)
    graphics.setContext(
        {gpu = component.gpu, width = configurationData.xRes or 125, height = configurationData.yRes or 35}
    )
    graphics.context().width = graphics.context().width
    graphics.context().height = graphics.context().height
    local primaryScreen = configurationData.primaryScreen or component.screen.address
    component.gpu.bind(primaryScreen, false)
    renderer.setPrimaryScreen(primaryScreen)
    DEBUG = configurationData.debug or false
    renderer.setMulticasting(configurationData.multicasting and true)
    windowOffset = 40
    menuVariable()
    graphics.context().gpu.fill(1, 1, 160, 50, " ")
    configScreen(
        location.x + 2 * selectionBoxWidth + 2,
        location.y,
        graphics.context().width - (location.x + 2 * selectionBoxWidth + 2),
        graphics.context().height - 5,
        "NIDAS 设置",
        menu
    )
    renderer.update()
end

function menu.configure(x, y, _, _, _, page)
    local _, ySize = graphics.context().gpu.getBufferSize(page)
    graphics.context().gpu.setActiveBuffer(page)
    local currentConfigWindow = {}
    local attributeChangeList = {
        {
            name = "主屏幕",
            attribute = "primaryScreen",
            type = "component",
            defaultValue = component.screen.address,
            componentType = "screen"
        },
        {
            name = "分辨率 (X)",
            attribute = "xRes",
            type = "number",
            defaultValue = 125,
            minValue = 80,
            maxValue = 160
        },
        {name = "分辨率 (Y)", attribute = "yRes", type = "number", defaultValue = 35, minValue = 20, maxValue = 50},
        {name = "主色", attribute = "primaryColor", type = "color", defaultValue = colors.electricBlue},
        {name = "强调色", attribute = "accentColor", type = "color", defaultValue = colors.magenta},
        {name = "边框色", attribute = "borderColor", type = "color", defaultValue = colors.gray},
        {name = "", attribute = nil, type = "header", defaultValue = nil},
        {name = "自启动", attribute = "autorun", type = "boolean", defaultValue = false},
        {name = "旧版文字缩放", attribute = "legacyScaling", type = "boolean", defaultValue = false},
        {name = "多播", attribute = "multicasting", type = "boolean", defaultValue = true},
        {name = "开发者模式", attribute = "debug", type = "boolean", defaultValue = false}
    }
    gui.multiAttributeList(x + 3, y + 3, page, currentConfigWindow, attributeChangeList, configurationData)
    table.insert(currentConfigWindow, gui.bigButton(x + 2, y + tonumber(ySize) - 4, "保存配置", saveSettings))
    renderer.update()
    return currentConfigWindow
end

local running = false
local serverData = nil
local interrupted = false
local function switchRunStatus()
    running = not running
end

local function interrupt()
    graphics.rectangle(1, 1, graphics.context().width, 2 * (graphics.context().height - 5), 0x000000)
    interrupted = true
end

local function update()
    require("shell").execute("cd /home")
    require("shell").execute("setup")
end

local function updateAvailable()
    local version = require("nidas_version")
    local availableURLs = {
        "https://gcore.jsdelivr.net/gh/wwjdmm/NIDAS@master/nidas_version.lua",
        "https://ghfast.top/https://raw.githubusercontent.com/wwjdmm/NIDAS/master/nidas_version.lua",
        "https://raw.githubusercontent.com/wwjdmm/NIDAS/master/nidas_version.lua"
    }
    for i = 1, #availableURLs do
        require("shell").execute("wget -f -q " .. availableURLs[i] .. " /home/NIDAS/available_version.lua")
        if io.open("/home/NIDAS/available_version.lua", "r") then
            break
        end
    end
    -- A failed download must not break the settings menu, so the version file is
    -- loaded defensively: no network simply means "no update available".
    local loaded, availableVersion = pcall(require, "available_version")
    return loaded and parser.compareVersions(availableVersion, version) > 0
end

local function reboot()
    graphics.context().gpu.fill(1, 1, 160, 50, " ")
    renderer.multicast()
    require("computer").shutdown(true)
end
local windowButtons = {}
local function generateMenu()
    selector =
        activator(
        location.x,
        location.y,
        selectionBoxWidth,
        graphics.context().height - 5,
        "启用",
        activate,
        modules,
        "可用",
        selector
    )
    deselector =
        activator(
        location.x + selectionBoxWidth + 1,
        location.y,
        selectionBoxWidth,
        graphics.context().height - 5,
        "禁用",
        deactivate,
        processes,
        "已启用",
        deselector
    )
    gui.bigButton(location.x, location.y + graphics.context().height - 5, "运行", switchRunStatus)
    gui.bigButton(location.x + 5, location.y + graphics.context().height - 5, "保存", save)
    gui.bigButton(location.x + 11, location.y + graphics.context().height - 5, "重启", reboot)
    gui.bigButton(location.x + 19, location.y + graphics.context().height - 5, "命令行", interrupt)
    gui.bigButton(
        location.x + 26,
        location.y + graphics.context().height - 5,
        "设置",
        configScreen,
        {
            location.x + 2 * selectionBoxWidth + 2,
            location.y,
            graphics.context().width - (location.x + 2 * selectionBoxWidth + 2),
            graphics.context().height - 5,
            "NIDAS 设置",
            menu
        }
    )
    if updateAvailable() then
        gui.smallButton(graphics.context().width - 21, graphics.context().height, "发现更新！", update)
    end
    gui.smallLogo(graphics.context().width - 20, graphics.context().height - 4, require("nidas_version"))
    addWindowButtons()
    component.gpu.fill(1, 1, 160, 50, " ")
    renderer.update()
end
menuVariable = generateMenu
local function main()
    if #processes > 0 and running then
        serverData = processes[1].func.update()
        for i = 2, #processes do
            local p = processes[i]
            processes[i].returnValue = p.func.update(serverData, table.unpack(p.args or {}))
        end
    end
    -- OpenComputers 1.8.x 的 event.pull(0) 会直接返回、不让出执行权；
    -- 这里必须用正数超时，否则主循环会被 OC 的看门狗判为 too long without yielding。
    os.sleep(0.05)
end

local function update()
    load()
    generateMenu()
    if configurationData.autorun then
        switchRunStatus()
    end
    while not interrupted do
        main()
    end
end

return update
