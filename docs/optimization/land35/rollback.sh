#!/bin/bash
set -u
REPO=""
while [ $# -gt 0 ]; do
  case "$1" in --repo) REPO="$2"; shift 2 ;; *) echo "未知参数 $1"; exit 2 ;; esac
done
[ -n "${REPO}" ] || { echo "用法: rollback.sh --repo <仓库根>"; exit 2; }
SRC="${REPO}/ipa-dispatch/Sources"; SNAP="${REPO}/ipa-dispatch/docs/optimization/snapshot-before-35"
F=Theme.swift
PRE_HASH=857b37a82e754dcb262515bde22aa0a2375294f65f169ba98ca86a1bb0969607
POST_HASH=bbe107f4312cc09723210f0e76fafaf4829dbdbce2b9be4b0e0ed030c13d414a
[ -f "${SNAP}/sha256.txt" ] || { echo "[FAIL] 缺快照 ${SNAP}/sha256.txt"; exit 3; }
want=$(cut -d' ' -f1 "${SNAP}/sha256.txt" | head -1)
got=$(shasum -a 256 "${SRC}/${F}" | cut -d' ' -f1)
if [ "${got}" = "${want}" ]; then echo "[OK]   已是改前态，无需回滚"; exit 0; fi
if [ "${got}" != "${POST_HASH}" ]; then echo "[WARN] 当前 sha=${got} 既非改前也非 #35 态"; fi
cp "${SNAP}/${F}" "${SRC}/.tmp-${F}" && mv "${SRC}/.tmp-${F}" "${SRC}/${F}"
got2=$(shasum -a 256 "${SRC}/${F}" | cut -d' ' -f1)
[ "${got2}" = "${want}" ] || { echo "[FAIL] 回滚后 sha 不符"; exit 4; }
echo "[OK]   已回到改前 ${want}"
exit 0
