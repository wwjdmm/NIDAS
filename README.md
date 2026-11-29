# **NIDAS** - Networked Information Display & Automation Software

    NIDAS runs as a program over the OpenOS shell.

    The program is mostly developed for use with the GregTech: New Horizons modpack.

> 本仓库是 [S4mpsa/NIDAS](https://github.com/S4mpsa/NIDAS) 的个人维护版。
> 安装脚本已改为从本仓库的 GitHub Releases 拉取，**不再依赖 gitee**：
> `tar.man` / `tar.lua` 两个依赖也已放进 `vendor/`，原作者的 gitee 仓库挂掉也不影响安装。

# **Installation**

游戏内（OpenOS 终端）执行：

```shell
wget -f https://raw.githubusercontent.com/wwjdmm/NIDAS/master/setup.lua && setup
```

脚本会自动：下载 `tar` → 从 Releases 取 `NIDAS.tar` → 解包到 `/home/NIDAS` → 替换 `boot.lua`、`profile.lua` → 重启。
升级时保留 `settings/` 目录，配置不会丢。

## 把这个仓库发布到你自己的 GitHub 账号

1. 在 GitHub 新建一个**空仓库**（不要勾选 README / .gitignore / license），名字用 `NIDAS`，可见性选 Public。
2. 在本目录把占位符换成你的用户名（同时会把 `origin` 指向新仓库），然后推上去：

    ```shell
    bash tools/configure.sh 你的GitHub用户名
    git add -A
    git commit -m "指向我的 GitHub 仓库"
    git push -u origin master
    ```

3. 打开仓库的 **Actions** 页，等 `CI-master` 跑完；**Releases** 里出现 `NIDAS.tar` 后，上面的 `wget` 命令就能用了。

## 为什么仓库必须是 Public

OpenOS 自带的 `wget` 不能携带自定义请求头，而 GitHub 私有仓库的 raw / release 链接一律要求 `Authorization` 头，
所以仓库设为 Private 后，游戏内只会拿到 404 或空文件。NIDAS 本身是 GPLv3 开源项目、不含任何密钥，
"私人"体现在仓库属于你自己、与上游彻底解耦，而不是访问控制。

## 日常维护

改完代码后改一下 `nidas_version.lua` 的版本号，然后：

```shell
git add -A && git commit -m "说明"
git ghpush origin master
```

`git ghpush` 是本仓库配置的别名，等价于
`git -c http.schannelCheckRevoke=false -c http.sslBackend=schannel push`。
之所以要带这两个参数：校园网/公司网络通常连不上证书吊销服务器，Windows 的 Schannel 会直接拒绝握手，
报 `CRYPT_E_NO_REVOCATION_CHECK`；这两个参数只跳过吊销状态查询，证书链本身仍然验证。

同步上游改动：`git fetch upstream && git merge upstream/master`。

## 常见问题

**`HTTP request failed: /bin/wget.lua:72: Connection reset`**

游戏内的 HTTP 客户端比较老，网络质量差或被墙时会在 TLS 握手阶段被重置。依次尝试：

- 多重试几次，或换个时间/网络（OC 的请求走游戏所在机器的网络）。
- 确认电脑装了 Internet Card，且 OpenOS 版本不太旧（`wget` 需要 HTTPS 支持）。
- 仍然失败时，可以套一个 GitHub 加速前缀，例如
  `wget -f https://ghproxy.net/https://raw.githubusercontent.com/wwjdmm/NIDAS/master/setup.lua && setup`
  （只是把下载地址换个入口，仓库内容不用改）。

**改完代码后游戏里没提示更新**

版本比较读的是 `nidas_version.lua`，发版前把里面的号往上加（比如 `1.58` → `1.59`），
`CI-master` 才会生成新的 release tag。

Check out [our wiki](https://github.com/S4mpsa/NIDAS/wiki) for more information!

# **Main Features**
## **AR HUD (OpenGlasses)**
### **Power monitor**
* Displays current power status: 
  * Total capacity
  * Current capacity
  * Input / Output rate
  * Time to full or empty based on the rate.
### **Toolbar decoration**
* Provides an overlay for the toolbar, displaying both the in game time and real world time.

### **Notifications**
* Displays a HUD notification of important events, such as machines needing maintenance.

### **Gregtech machine maintenance overlay**
* Notifies of maintenance need on the HUD and displays an in-world location helper.

## **Machine monitoring**
Tracks machine information:
  * Names 
  * Recipe progress 
  * Efficiency
  * Power usage
  * Number of issues.

  * Locations
    
        Each machine has to be individually configured for location support.

    `Local servers` can display the data on a connected screen, while the `main server` provides HUD notifications of maintenace from all `local servers`.

## **Automated Infusions**
  * Checks for a pattern that maches the items in an ME subnetwork
  * Checks for the required essentia for the infusion
  * Infuses

# **Configuration options**
## **System**
* Color scheme with support for custom colors. Each of the three colors are configurable.
* Screen resolution.
* Primary screen: Choose which one of the screens connected to the computer is the primary screen.
* Autorun: Choose whether the program should run as soon as the computer boots. There is a `run` button for running it manually.
* Multicasting: Choose whether you want to have all connected screens display the same image.
* Developer mode: Show debug information such as allocated memory.

## **Server**
* Choose if the server is the central server in the system, the one that is connected to the power buffer and controls the glasses.
* Choose which of the connected machines is the power buffer. We will soon suggest a power buffer based on the `sensorInformation` the machines gives us.

## **HUD**
* Name the owner of the glasses.
* Change the rendering resolution.
* Chose GUI scale on the video options of the game: 1 for Small, 2 for Medium, ,3 for Large and 4 for Auto.
* Choose your timezone offset so the real world clock displays your time correctly.

    (If the offset is negative, you must type the number first and then press -, blame @S4mpsa for that)

## **Power**
* Set the redstone component which controls the power.
* Configure the thresholds at which the power generators whould be turned on or off.
