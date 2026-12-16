#!/bin/bash
# #35 落盘：把 Theme.swift 换成「ButtonStyle 读 isEnabled」版。
# 前置：#33 已落盘（Theme 必须是 pre_hash 那一版）。
set -u
REPO=""
DRY=0
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) REPO="$2"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    *) echo "未知参数 $1"; exit 2 ;;
  esac
done
[ -n "${REPO}" ] || { echo "用法: apply.sh --repo <仓库根> [--dry-run]"; exit 2; }
SRC="${REPO}/ipa-dispatch/Sources"
SNAP="${REPO}/ipa-dispatch/docs/optimization/snapshot-before-35"
KIT="$(cd "$(dirname "$0")" && pwd)"
F=Theme.swift
PRE_HASH=857b37a82e754dcb262515bde22aa0a2375294f65f169ba98ca86a1bb0969607
POST_HASH=bbe107f4312cc09723210f0e76fafaf4829dbdbce2b9be4b0e0ed030c13d414a

echo "== 1/3 校验当前 Theme.swift =="
[ -f "${SRC}/${F}" ] || { echo "  [FAIL] 缺 ${SRC}/${F}"; exit 3; }
got=$(shasum -a 256 "${SRC}/${F}" | cut -d' ' -f1)
if [ "${got}" = "${PRE_HASH}" ]; then
  echo "  [OK]   与 #33 落盘后的基线一致"
elif [ "${got}" = "${POST_HASH}" ]; then
  echo "  [OK]   已经是 #35 版态（重复执行不再写入）"; exit 0
else
  echo "  [FAIL] Theme.swift 当前 sha=${got}"
  echo "         期望 ${PRE_HASH}（#33 落盘后）"
  echo "         先确认 #33 是否已落盘，别用 --force"
  exit 3
fi

echo "== 2/3 存快照 =="
if [ "${DRY}" -eq 0 ]; then
  mkdir -p "${SNAP}"; cp "${SRC}/${F}" "${SNAP}/${F}"
  ( cd "${SNAP}" && shasum -a 256 "${F}" > sha256.txt )
  echo "  已写入 ${SNAP}"
else
  echo "  [dry-run] 将写入 ${SNAP}"
fi

echo "== 3/3 落盘（新文件 + rename）=="
if [ "${DRY}" -eq 0 ]; then
  cp "${KIT}/patched/${F}" "${SRC}/.tmp-${F}"
  mv "${SRC}/.tmp-${F}" "${SRC}/${F}"
  got2=$(shasum -a 256 "${SRC}/${F}" | cut -d' ' -f1)
  [ "${got2}" = "${POST_HASH}" ] || { echo "  [FAIL] 落盘后 sha 不符 ${got2}"; exit 4; }
  echo "  [OK]   ${F} → ${POST_HASH}"
  echo "== 完成（编译请另跑 swiftc）=="
else
  echo "  [dry-run] 将替换 ${F}"
fi
exit 0
