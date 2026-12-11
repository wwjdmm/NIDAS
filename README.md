# **NIDAS** - Networked Information Display & Automation Software

    NIDAS runs as a program over the OpenOS shell.

    The program is mostly developed for use with the GregTech: New Horizons modpack.

> 本仓库是 [S4mpsa/NIDAS](https://github.com/S4mpsa/NIDAS) 的个人维护版。
> 安装脚本已改为从本仓库的 GitHub Releases 拉取，**不再依赖 gitee**：
> `tar.man` / `tar.lua` 两个依赖也已放进 `vendor/`，原作者的 gitee 仓库挂掉也不影响安装。

# **Installation**

游戏内（OpenOS 终端）执行下面**任意一条**，能下下来就行：

```shell
# 推荐：gcore.jsdelivr 镜像（快、稳，按 tag 取不会被旧缓存挡）
wget -f https://gcore.jsdelivr.net/gh/wwjdmm/NIDAS@v1.74/setup.lua && setup

# 备选：ghfast 镜像
wget -f https://ghfast.top/https://raw.githubusercontent.com/wwjdmm/NIDAS/master/setup.lua && setup

# 直连 GitHub raw（海外或能上 github 的网络）
wget -f https://raw.githubusercontent.com/wwjdmm/NIDAS/master/setup.lua && setup
```

> **不要用 `@master`**：jsDelivr 对分支名有约 12 小时的解析缓存，可能一直发很旧的版本。
> 用 `@v1.74` 这种 tag 地址，第一次请求就回源，内容也不会变。

下完之后先确认拿到的是脚本而不是网页，再执行：

```shell
head -n 1 /home/setup.lua    # 应该是 -- NIDAS installer for OpenOS / OpenComputers
setup
```

脚本会自动：下载 `tar` → 取 `NIDAS.tar` → 解包到 `/home/NIDAS` → 替换 `boot.lua`、`profile.lua` → 重启。
每一步都会依次尝试 GitHub raw 原站和 gcore.jsdelivr / ghfast / jsDelivr 几个镜像，并且会**校验拿到的内容不是网页**
（OpenOS 的 `wget` 不检查状态码，被拦截时会把跳转页、认证页当成功存下来，这是最常见的安装失败原因）。
升级时保留 `settings/` 目录，配置不会丢。

## 把这个仓库发布到你自己的 GitHub 账号

1. 在 GitHub 新建一个**空仓库**（不要勾选 README / .gitignore / license），名字用 `NIDAS`，可见性选 Public。
2. 在本目录把占位符换成你的用户名（同时会把 `origin` 指向新仓库），然后推上去：

    ```shell
    bash devtools/configure.sh 你的GitHub用户名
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

发一次版要走完下面五步（漏了第 2 步游戏里会一直拿到旧骨架，漏了第 4 步 jsDelivr 上的安装包会落后）：

```shell
# 1. 改版本号：nidas_version.lua 里 1.60 -> 1.61
# 2. 同步两处引用：setup.lua 的 REPO_REF = "v1.61"，本文件上面的 @v1.68
git add -A && git commit -m "说明"      # 3. 先提交源码
bash devtools/build-dist.sh                # 4. 重新生成 dist/NIDAS.tar
git add -f dist/NIDAS.tar && git commit -m "dist: 同步 v1.61"
git ghpush origin master                # 5. 推送，CI 会打 tag 并生成 release
```

`git ghpush` 是本仓库配置的别名，等价于
`git -c http.schannelCheckRevoke=false -c http.sslBackend=schannel push`。
之所以要带这两个参数：校园网/公司网络通常连不上证书吊销服务器，Windows 的 Schannel 会直接拒绝握手，
报 `CRYPT_E_NO_REVOCATION_CHECK`；这两个参数只跳过吊销状态查询，证书链本身仍然验证。

同步上游改动：`git fetch upstream && git merge upstream/master`。

## 常见问题

**`unexpected symbol near '<'`（`setup.lua:1` 或 `setup:1`）**

存下来的不是脚本，是网页。OpenOS 的 `wget.lua` 只看连接是否成功、**不检查 HTTP 状态码**，
所以域名被劫持、被网关拦截、或服务器返回 302 跳转页时，它都会写进文件并打印 `Downloading... success.`。
先确认拿到的是什么：

```shell
head -n 3 /home/setup.lua
```

看到 `<!DOCTYPE html>` 就换安装命令里的镜像（raw / gcore.jsdelivr / jsDelivr 任选），换完删掉坏的再下：

```shell
rm /home/setup.lua
wget -f https://raw.githubusercontent.com/wwjdmm/NIDAS/master/setup.lua
head -n 1 /home/setup.lua     # 应该是 -- NIDAS installer for OpenOS / OpenComputers
setup
```

**`HTTP request failed: /bin/wget.lua:72: Connection reset`**

TLS 握手或读响应时被重置，多半是网络出口把 GitHub 相关域名拦了。直接换镜像即可，脚本本身会依次回退。
如果换了镜像还不行，检查游戏那台机器的 hosts 文件里有没有把 `github.com` / `raw.githubusercontent.com`
指向 `127.0.0.1` 的行——有的话 Java 会连本机，永远拿不到内容（浏览器走 DoH 时不受影响，容易误判"网络是好的"）。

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
