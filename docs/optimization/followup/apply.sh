#!/bin/bash
# apply.sh — 把 followup/patch/ 的 4 处对比度修复落到 ipa-dispatch/Sources/
#
# 用法:
#   bash apply.sh                          # 落到 <repo>/ipa-dispatch/Sources/
#   SRC_DIR=/tmp/sim/Sources bash apply.sh # 落到自定义目录（演练/自测）
#   bash apply.sh --dry-run                # 只校验不写入
#
# 兼容性：按 macOS 自带的 bash 3.2 编写，不使用关联数组（declare -A）。
# 设计要点:
#   1) 写入前逐文件比对 sha256：目标必须等于 base（#16 终态）。不等于就报错退出，绝不半途改。
#   2) 落盘用 cp 到临时名 + mv 覆盖 —— 不读取被覆盖文件的旧内容（Sources 里可能是 iCloud
#      dataless 文件，直接 cp 覆盖进已存在文件会触发读取导致挂起；mv 只做目录项替换）。
#   3) 成功后打印每个文件的 sha256 与字节数，供人工核对。
#   4) 只碰本脚本列出的文件，不做通配复制。

set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
IPA_ROOT="$(cd "${HERE}/../../.." && pwd)"          # → ipa-dispatch/
SRC_DIR="${SRC_DIR:-${IPA_ROOT}/Sources}"
PATCH_DIR="${HERE}/patch"
DRY_RUN=0
[ "${1:-}" = "--dry-run" ] && DRY_RUN=1

FILES="ContentView.swift Theme.swift"

base_sha() {
  case "$1" in
    ContentView.swift) echo "b8e4b363cceeb3149a974dc87fff88f0707421857043f90333a2650292871191" ;;
    Theme.swift)       echo "56482a8baec1e6fcb26ff38989c2affceb43fa591191ed69bcf8bc561269b57d" ;;
  esac
}
new_sha() {
  case "$1" in
    ContentView.swift) echo "55ee08ae415eeba2d0b293c7d01d577cede831a3f2984265474e15008a7cd43e" ;;
    Theme.swift)       echo "092c25cd41c875f4a020dd9aa8d51cae8d0c7b62e855e53f30729082ee8efd44" ;;
  esac
}
sha() { shasum -a 256 "$1" | awk '{print $1}'; }

echo "== 目标目录: ${SRC_DIR}"
[ -d "${SRC_DIR}" ] || { echo "ERROR: 目录不存在: ${SRC_DIR}" >&2; exit 2; }

echo "== 步骤 1/3 校验 patch 自身完整性"
fail=0
for f in ${FILES}; do
  p="${PATCH_DIR}/${f}"
  if [ ! -f "${p}" ]; then echo "ERROR: 缺补丁文件 ${p}" >&2; fail=1; continue; fi
  got="$(sha "${p}")"
  want="$(new_sha "${f}")"
  if [ "${got}" != "${want}" ]; then
    echo "ERROR: 补丁文件被改动过 ${f}（期望 ${want}, 实得 ${got}）" >&2; fail=1
  else
    echo "   ok  patch/${f}  ${got}"
  fi
done
[ "${fail}" -eq 0 ] || { echo "ERROR: 补丁校验失败，未做任何写入" >&2; exit 1; }

echo "== 步骤 2/3 校验目标文件是否为本批的 base"
fail=0
for f in ${FILES}; do
  t="${SRC_DIR}/${f}"
  if [ ! -f "${t}" ]; then echo "ERROR: 目标缺文件 ${t}" >&2; fail=1; continue; fi
  got="$(sha "${t}")"
  want="$(base_sha "${f}")"
  if [ "${got}" != "${want}" ]; then
    echo "ERROR: ${f} 不是本批的 base（期望 ${want}, 实得 ${got}）" >&2
    echo "       目标已被别的改动动过，先人工确认再重跑；本脚本不做覆盖式强写。" >&2
    fail=1
  else
    echo "   ok  Sources/${f}  ${got}"
  fi
done
[ "${fail}" -eq 0 ] || { echo "ERROR: base 校验失败，未做任何写入" >&2; exit 3; }

if [ "${DRY_RUN}" -eq 1 ]; then
  echo "== --dry-run：校验通过，未写入。"
  exit 0
fi

echo "== 步骤 3/3 落盘（cp 到临时名 + mv 覆盖）"
for f in ${FILES}; do
  t="${SRC_DIR}/${f}"
  tmp="${SRC_DIR}/.apply-${f}.$$"
  cp "${PATCH_DIR}/${f}" "${tmp}"
  chmod 644 "${tmp}"
  mv "${tmp}" "${t}"
  got="$(sha "${t}")"
  want="$(new_sha "${f}")"
  if [ "${got}" != "${want}" ]; then
    echo "ERROR: 落盘后哈希不符 ${f}（期望 ${want}, 实得 ${got}）" >&2; exit 4
  fi
  printf '   落盘 Sources/%-18s %s  %s bytes\n' "${f}" "${got}" "$(wc -c < "${t}" | tr -d ' ')"
done

echo "== 完成：4 处对比度修复已写入。回滚用 rollback.sh。"
