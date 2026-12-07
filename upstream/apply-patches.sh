#!/bin/bash
# Apply the MU300 patch series from the kernel source directory. Any unmatched patch is a build failure.
set -euo pipefail
patches=${1:?usage: apply-patches.sh PATCH_DIR KV}
kv=${2:?usage: apply-patches.sh PATCH_DIR KV}
series=$(printf '%s\n' "$kv" | cut -d. -f1,2)

# .mu300-patches records the exact variant applied. A later patch may build on it (0009 under 0012), so
# reversing a patch to check for it is only safe as a fallback for an unrecorded tree.
apply_one() {
    local primary=$1 candidate sum i
    local -a candidates=() sums=()
    for candidate in "$primary" "${primary%/*}/variants/${primary##*/}"; do
        [ -f "$candidate" ] || continue
        sum=$(sha256sum < "$candidate" | cut -d' ' -f1)
        if grep -qx "$sum" .mu300-patches 2>/dev/null; then return 0; fi
        candidates+=("$candidate")
        sums+=("$sum")
    done
    for i in "${!candidates[@]}"; do
        if patch -p1 -N -s --dry-run < "${candidates[i]}" >/dev/null 2>&1; then
            patch -p1 -N -s < "${candidates[i]}"
            printf '%s\n' "${sums[i]}" >> .mu300-patches
            return 0
        fi
    done
    for i in "${!candidates[@]}"; do
        if patch -p1 -R -s -f --dry-run < "${candidates[i]}" >/dev/null 2>&1; then
            printf '%s\n' "${sums[i]}" >> .mu300-patches
            return 0
        fi
    done
    echo "patch does not apply to $kv: $primary" >&2
    return 1
}

for p in "$patches"/*.patch "$patches/$series"/*.patch; do
    [ -f "$p" ] || continue
    apply_one "$p"
done
