#!/bin/bash
# rollback.sh — 把本批 4 处对比度修复回滚到 #16 终态
#
# 用法:
#   bash rollback.sh                          # 回滚 <repo>/ipa-dispatch/Sources/
#   SRC_DIR=/tmp/sim/Sources bash rollback.sh # 演练
#   bash rollback.sh --from snapshot-before   # 回到「#16 之前」的原始态（会连 #16 的 P0 改动一起撤掉）
#   bash rollback.sh --dry-run
#
# 为什么默认不用 snapshot-before:
#   ipa-dispatch/docs/optimization/snapshot-before/ 存的是 **#16 开工前** 的原件
#   （ContentView.swift e5d3752a…、Theme.swift 58de2b80…），而本批的起点是 **#16 终态**
#   （ContentView b8e4b363…、Theme 56482a8b…）。用 snapshot-before 回滚本批会顺带撤掉
#   #16 修好的 P0 三条。故默认从 followup/base/（= #16 终态）恢复；要回原始态须显式加参数。
#
# 兼容性：按 macOS 自带的 bash 3.2 编写，不使用关联数组（declare -A）。

set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
IPA_ROOT="$(cd "${HERE}/../../.." && pwd)"
SRC_DIR="${SRC_DIR:-${IPA_ROOT}/Sources}"
FROM="${HERE}/base"
DRY_RUN=0
prev=""
for a in "$@"; do
  case "${a}" in
    --dry-run) DRY_RUN=1 ;;
    --from) : ;;                                  # 值由下一轮循环取
    snapshot-before) FROM="${IPA_ROOT}/docs/optimization/snapshot-before" ;;
    *) [ "${prev}" = "--from" ] && FROM="${a}" ;;
  esac
  prev="${a}"
done

FILES="ContentView.swift Theme.swift"

patched_sha() {
  case "$1" in
    ContentView.swift) echo "55ee08ae415eeba2d0b293c7d01d577cede831a3f2984265474e15008a7cd43e" ;;
    Theme.swift)       echo "092c25cd41c875f4a020dd9aa8d51cae8d0c7b62e855e53f30729082ee8efd44" ;;
  esac
}
target_sha() {   # 回滚后的期望值：base 目录 → #16 终态；snapshot-before → 原始态
  case "${FROM}:$1" in
    */base:ContentView.swift)          echo "b8e4b363cceeb3149a974dc87fff88f0707421857043f90333a2650292871191" ;;
    */base:Theme.swift)                echo "56482a8baec1e6fcb26ff38989c2affceb43fa591191ed69bcf8bc561269b57d" ;;
    */snapshot-before:ContentView.swift) echo "e5d3752ad90ea8b20a8bda6ae208079beb6633574c869a9a2f574d1c6b24a98e" ;;
    */snapshot-before:Theme.swift)       echo "58de2b8037da44e9956f2ba49f64520b7075ea7e77aa532e3663c5cf59628c75" ;;
  esac
}
sha() { shasum -a 256 "$1" | awk '{print $1}'; }

echo "== 目标目录: ${SRC_DIR}"
echo "== 恢复来源: ${FROM}"
case "${FROM}" in
  */snapshot-before) echo "   ⚠️  警告：snapshot-before 是 #16 之前的原始态，回滚会连同 #16 的 P0 修复一起撤掉。" ;;
esac

echo "== 步骤 1/3 校验来源文件"
fail=0
for f in ${FILES}; do
  s="${FROM}/${f}"
  if [ ! -f "${s}" ]; then echo "ERROR: 来源缺文件 ${s}" >&2; fail=1; continue; fi
  echo "   ok  $(basename "${FROM}")/${f}  $(sha "${s}")"
done
[ "${fail}" -eq 0 ] || { echo "ERROR: 来源校验失败，未做任何写入" >&2; exit 1; }

echo "== 步骤 2/3 校验目标是否为「本批改后」状态"
fail=0
for f in ${FILES}; do
  t="${SRC_DIR}/${f}"
  if [ ! -f "${t}" ]; then echo "ERROR: 目标缺文件 ${t}" >&2; fail=1; continue; fi
  got="$(sha "${t}")"
  want="$(patched_sha "${f}")"
  if [ "${got}" != "${want}" ]; then
    echo "ERROR: ${f} 不是本批改后状态（期望 ${want}, 实得 ${got}）" >&2
    echo "       若它已是 base/原始态，说明本批没应用过或已回滚。" >&2
    fail=1
  else
    echo "   ok  Sources/${f}  ${got}"
  fi
done
[ "${fail}" -eq 0 ] || { echo "ERROR: 状态校验失败，未做任何写入" >&2; exit 3; }

if [ "${DRY_RUN}" -eq 1 ]; then
  echo "== --dry-run：校验通过，未写入。"
  exit 0
fi

echo "== 步骤 3/3 恢复（cp 到临时名 + mv 覆盖）"
for f in ${FILES}; do
  t="${SRC_DIR}/${f}"
  tmp="${SRC_DIR}/.rollback-${f}.$$"
  cp "${FROM}/${f}" "${tmp}"
  chmod 644 "${tmp}"
  mv "${tmp}" "${t}"
  got="$(sha "${t}")"
  want="$(target_sha "${f}")"
  if [ "${got}" != "${want}" ]; then
    echo "ERROR: 恢复后哈希不符 ${f}（期望 ${want}, 实得 ${got}）" >&2; exit 4
  fi
  printf '   恢复 Sources/%-18s %s  %s bytes\n' "${f}" "${got}" "$(wc -c < "${t}" | tr -d ' ')"
done

echo "== 完成：已回到 $( [ "${FROM}" = "${HERE}/base" ] && echo '#16 终态' || echo '原始态' )。"
