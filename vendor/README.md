# vendor/

OpenOS 不带 `tar`，而安装脚本必须先有 `tar` 才能解包 `NIDAS.tar`。
原版 `setup.lua` 是从 gitee 上另一个仓库临时拉这两个文件的，一旦那个仓库不可用，安装就直接失败。
所以这里直接把它们收进本仓库，安装时从本仓库的 raw 地址取，自给自足。

| 文件 | 安装到 | 来源 |
| --- | --- | --- |
| `tar.man` | `/usr/man/tar.man` | mpmxyz/ocprograms `usr/man/tar.man` |
| `tar.lua` | `/bin/tar.lua` | mpmxyz/ocprograms `home/bin/tar.lua`（作者 mpmxyz） |

这两个文件由原作者 mpmxyz 发布，仅作原样分发，未做修改。
