local descriptions = {
    hud = "在你的屏幕上叠加显示 HUD。每块 AR 眼镜都可独立配置。X/Y 分辨率为游戏窗口的渲染分辨率。缩放为 GUI 缩放：1=小、2=普通、3=大、4-10=自动",
    server = "更新所有数据并处理与其他服务器之间的通信，是大多数模块运行所必需的。",
    powerControl = "当电量低于设定值时输出红石信号。数值按电池百分比设定，范围 0.00 - 1.00。",
    machineDisplay = "在屏幕上显示格雷科技机器的信息。",
    infusion = "在条件允许时自动注魔。应有独立电脑，并运行在 ME 子系统中，无需 server 模块运行。祭坛搭建详见 GitHub 上的 README。",
    autostocker = "将物品自动补货到设定数量。",
    fluidDisplay = "配置显示在 HUD 上的流体等级，必须由每位用户单独配置。",
    OreProcessing = "自动将输入的矿物分拣到各自可配置的矿物处理线中。"
}

return descriptions
