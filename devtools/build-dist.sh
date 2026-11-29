#!/usr/bin/env bash
# 从当前提交(HEAD)生成 dist/NIDAS.tar。
# 用 git archive 而不是 tar：内容由 .gitattributes 里的 export-ignore 决定，
# 行尾由 eol=lf 保证，也不需要先克隆一份到临时目录再删。
# 注意：必须先 commit，未提交的改动不会进包。
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p dist
git archive --format=tar HEAD -o dist/NIDAS.tar

COUNT=$(tar -tf dist/NIDAS.tar | wc -l)
SIZE=$(du -h dist/NIDAS.tar | cut -f1)
echo "dist/NIDAS.tar 已生成：${SIZE}，${COUNT} 个文件"
echo "记得 git add -f dist/NIDAS.tar 再提交（.gitignore 里忽略了 *.tar）"
