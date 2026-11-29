#!/usr/bin/env bash
# 从当前提交(HEAD)重新生成 dist/NIDAS.tar。
# 必须在源码改动已经 commit 之后运行：脚本用干净克隆来打包，保证里面的文件是 LF 行尾，
# 未提交的改动不会被包含进去。
set -euo pipefail

cd "$(dirname "$0")/.."
BUILD=".dist-build"

rm -rf "$BUILD"
# 关掉 autocrlf，避免把 CRLF 打进包（OpenOS 解析 Lua 会直接报错）
git -c core.autocrlf=false clone -q . "$BUILD"

mkdir -p "$BUILD/dist"
(cd "$BUILD" && tar -cf dist/NIDAS.tar --exclude-from=tar-exclude.txt .shrc *)

mkdir -p dist
cp "$BUILD/dist/NIDAS.tar" dist/NIDAS.tar
rm -rf "$BUILD"

COUNT=$(tar -tf dist/NIDAS.tar | wc -l)
SIZE=$(du -h dist/NIDAS.tar | cut -f1)
echo "dist/NIDAS.tar 已生成：${SIZE}，${COUNT} 个文件"
echo "记得 git add -f dist/NIDAS.tar 再提交（.gitignore 里忽略了 *.tar）"
