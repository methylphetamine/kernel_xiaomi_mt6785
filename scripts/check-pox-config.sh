#!/usr/bin/env bash
# Static sanity checks for the Pox config fragments and build entry point.
# Runs on every CI dispatch before any toolchain or kernel compile starts.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

fail=0
err() {
    echo "::error::$*" >&2
    fail=1
}

FRAGMENTS=(
    arch/arm64/configs/pox_core.config
    arch/arm64/configs/droidspaces.config
    arch/arm64/configs/miui.config
)

# 1. Fragments and merge wiring must exist.
for frag in "${FRAGMENTS[@]}"; do
    [[ -f "$frag" ]] || err "missing config fragment: $frag"
    if ! grep -q "$(basename "$frag")" build.sh; then
        err "build.sh does not merge $frag"
    fi
done

# 2. Every symbol in every fragment must exist in Kconfig, and fragments must
#    not assign conflicting values to the same symbol.
declare -A seen_value=()
declare -A seen_origin=()
for frag in "${FRAGMENTS[@]}"; do
    [[ -f "$frag" ]] || continue
    while IFS= read -r line; do
        sym="${line%%=*}"
        val="${line#*=}"
        if [[ -n "${seen_value[$sym]+x}" && "${seen_value[$sym]}" != "$val" ]]; then
            err "conflicting value for $sym: ${seen_origin[$sym]}='${seen_value[$sym]}' vs $frag='$val'"
        fi
        seen_value[$sym]="$val"
        seen_origin[$sym]="$frag"
    done < <(grep -E '^CONFIG_[A-Za-z0-9_]+=' "$frag" || true)
done

# Kconfig definitions can live in the main tree or in variant patches that add
# root-specific configs, so resolve symbols against the whole Kconfig set.
sym_list="$(grep -hE '^CONFIG_[A-Za-z0-9_]+=' "${FRAGMENTS[@]}" | sed 's/=.*//' | sort -u)"
defined="$(grep -rhoE '^[[:space:]]*(menu)?config[[:space:]]+[A-Za-z0-9_]+' --include='Kconfig*' . 2>/dev/null | awk '{print $2}' | sort -u)"
while IFS= read -r sym; do
    [[ -n "$sym" ]] || continue
    name="${sym#CONFIG_}"
    if ! grep -qx "$name" <<<"$defined"; then
        err "$sym has no Kconfig definition"
    fi
done <<<"$sym_list"

# 3. Critical features must stay enabled by the fragments (not just by one
#    variant's defconfig), so every root flavor gets them.
REQUIRED=(
    CONFIG_POX_MANAGER_ACCESS
    CONFIG_KALLSYMS_ALL
    CONFIG_WIREGUARD
    CONFIG_DEFAULT_BBR
    CONFIG_NET_SCH_FQ
    CONFIG_NET_SCH_FQ_CODEL
    CONFIG_SECURITYFS
    CONFIG_NF_NAT_MASQUERADE_IPV6
    CONFIG_CRYPTO_ZSTD
    CONFIG_NOMOUNT
)
fragment_values="$(cat "${FRAGMENTS[@]}")"
for sym in "${REQUIRED[@]}"; do
    if ! grep -qE "^${sym}=y$" <<<"$fragment_values"; then
        err "$sym=y missing from merged fragments"
    fi
done

# 4. build.sh must stay syntactically valid and keep the runtime network
#    defaults aligned with the kernel config defaults.
bash -n build.sh || err "build.sh failed bash -n"
if ! grep -q 'write /proc/sys/net/core/default_qdisc fq' build.sh; then
    err "build.sh no longer sets default_qdisc=fq in the boot rc"
fi
if ! grep -q 'write /proc/sys/net/ipv4/tcp_congestion_control bbr' build.sh; then
    err "build.sh no longer sets tcp_congestion_control=bbr in the boot rc"
fi

# 5. Workflow matrix roots must map to existing variant patches (vanilla has
#    no patch).
for root in vanilla apatch folkpatch ksu; do
    if [[ "$root" != vanilla && ! -f "patches/${root}.patch" ]]; then
        err "matrix root '$root' has no patches/${root}.patch"
    fi
done
if ! grep -q 'config-check' .github/workflows/pox-build.yml; then
    err "pox-build.yml is missing the config-check job"
fi

if [[ "$fail" -ne 0 ]]; then
    echo "Pox config check failed." >&2
    exit 1
fi
echo "Pox config check passed: ${#REQUIRED[@]} required symbols, ${#FRAGMENTS[@]} fragments."
