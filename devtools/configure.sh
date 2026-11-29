#!/usr/bin/env bash
# 把仓库里的下载地址换成你自己的 GitHub 账号。
# 用法: bash tools/configure.sh <github用户名> [仓库名] [分支]
set -euo pipefail

OWNER="${1:-}"
REPO="${2:-NIDAS}"
BRANCH="${3:-master}"

if [ -z "$OWNER" ]; then
    echo "用法: bash tools/configure.sh <github用户名> [仓库名] [分支]" >&2
    echo "例如: bash tools/configure.sh yourname" >&2
    exit 1
fi

case "$REPO" in
    */*)
        echo "仓库名只写名字，不要带斜杠: $REPO" >&2
        exit 1
        ;;
esac

cd "$(dirname "$0")/.."

sedi() {
    if sed --version >/dev/null 2>&1; then
        sed -i "$@"
    else
        sed -i '' "$@"
    fi
}

# 1. 安装脚本里的三个常量
sedi -E \
    -e "s|^local REPO_OWNER = \".*\"|local REPO_OWNER = \"${OWNER}\"|" \
    -e "s|^local REPO_NAME = \".*\"|local REPO_NAME = \"${REPO}\"|" \
    -e "s|^local REPO_BRANCH = \".*\"|local REPO_BRANCH = \"${BRANCH}\"|" \
    setup.lua

RAW="https://raw.githubusercontent.com/${OWNER}/${REPO}/${BRANCH}/"

# 2. 设置菜单里的检查更新地址（按模式替换，重复执行也安全）
sedi -E "s|https://raw\.githubusercontent\.com/[^/\"' ]+/[^/\"' ]+/[^/\"' ]+/nidas_version\.lua|${RAW}nidas_version.lua|" \
    configuration/menu.lua

# 3. README 里的占位符与安装链接（按模式替换，重复执行也安全）
sedi "s|YOUR_GITHUB_USERNAME|${OWNER}|g" README.md
sedi -E "s|https://raw\.githubusercontent\.com/[^/\"' ]+/[^/\"' ]+/[^/\"' ]+/setup\.lua|${RAW}setup.lua|g" README.md

# 4. 把 origin 指到你的新仓库（不在 git 仓库里就跳过）
if git rev-parse --git-dir >/dev/null 2>&1; then
    REMOTE="https://github.com/${OWNER}/${REPO}.git"
    git remote set-url origin "$REMOTE" 2>/dev/null || git remote add origin "$REMOTE"
fi

echo "已写入："
echo "  仓库      ${OWNER}/${REPO}"
echo "  分支      ${BRANCH}"
echo "  安装命令  wget -f ${RAW}setup.lua && setup"
if git rev-parse --git-dir >/dev/null 2>&1; then
    echo "  远端      $(git remote get-url origin 2>/dev/null)"
fi

if [ "$REPO" != "NIDAS" ] || [ "$BRANCH" != "master" ]; then
    echo
    echo "注意: 你改了仓库名或分支，README 里其余链接仍需手动核对。"
fi
