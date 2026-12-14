#!/bin/sh
# 르엘 UI 통합판에 Leel Frame 단독판(/home/claude/leelframe)을 그대로 담아요. 단독판을 고친 뒤 다시 돌리면 돼요.
set -e
SRC=${1:-/home/claude/leelframe}
DST=$(dirname "$0")/../LeelFrame
rm -rf "$DST"; mkdir -p "$DST"
(cd "$SRC" && tar cf - --exclude=.git --exclude=.github --exclude=tools --exclude=README.md --exclude=CHANGELOG.md --exclude=.pkgmeta --exclude='*.bak' .) | (cd "$DST" && tar xf -)
# 통합판 안에서는 커스포지 프로젝트 번호를 빼요 (르엘 UI 프로젝트로만 올라가게)
sed -i '/^## X-Curse-Project-ID/d' "$DST/LeelFrame.toc"
echo "LeelFrame synced from $SRC"
