#!/usr/bin/env bash
# 从当前提交(HEAD)生成 dist/NIDAS.tar。
#
# 为什么不用 git archive：它会往包首写一个 pax 全局头（typeflag 'g'，内容是
# commit id），OpenOS 的 tar.lua 不认这个类型，解包时报 `Unknown type flag "g"`。
# 所以用干净克隆 + GNU tar，克隆时关掉 autocrlf 保证包里是 LF 行尾。
#
# 注意：必须先 commit，未提交的改动不会进包。
set -euo pipefail

cd "$(dirname "$0")/.."
TMP="${TMPDIR:-/tmp}/nidas-dist-$$"

git -c core.autocrlf=false clone -q . "$TMP"
(cd "$TMP" && tar -cf NIDAS.tar --exclude-from=tar-exclude.txt .shrc *)

mkdir -p dist
cp "$TMP/NIDAS.tar" dist/NIDAS.tar
rm -rf "$TMP" 2>/dev/null || true

COUNT=$(tar -tf dist/NIDAS.tar | wc -l)
SIZE=$(du -h dist/NIDAS.tar | cut -f1)
FIRST=$(head -c 32 dist/NIDAS.tar | tr -d '\0')
echo "dist/NIDAS.tar 已生成：${SIZE}，${COUNT} 个文件，首条 ${FIRST}"
echo "记得 git add -f dist/NIDAS.tar 再提交（.gitignore 里忽略了 *.tar）"
