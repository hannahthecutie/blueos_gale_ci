#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROM_DIR="${1:?Usage: build.sh <rom_dir>}"
PRECHECK_TARGETS="${PRECHECK_TARGETS:-}"
BUILD_TARGET="${BUILD_TARGET:-bootimage vendorbootimage dtboimage}"
BUILD_TYPE="${BUILD_TYPE:-userdebug}"
WITH_DEXPREOPT_FLAG="${WITH_DEXPREOPT_FLAG:-false}"

cd "$ROM_DIR"

echo "==> Applying BlueOS patches before pruning .repo..."
bash vendor/blueos/scripts/apply-patches.sh



rm -rf \
    prebuilts/*/darwin-x86 \
    prebuilts/clang/host/darwin-x86 \
    prebuilts/go/darwin-x86 \
    prebuilts/rust/darwin-x86 \
    hardware/qcom-caf/* \
    2>/dev/null || true

echo "==> Disk space after pruning:"
df -h .

export BUILD_USERNAME="${BUILD_USERNAME:-hannahthecutie}"
export BUILD_HOSTNAME="github-actions"
export USE_CCACHE="${USE_CCACHE:-1}"
export CCACHE_EXEC="${CCACHE_EXEC:-$(command -v ccache || true)}"
export CCACHE_DIR="${CCACHE_DIR:-/home/runner/.ccache}"
export CCACHE_COMPILERCHECK=content
export CCACHE_SLOPPINESS=time_macros,include_file_mtime,file_macro
export CCACHE_NOHASHDIR=1
export WITHOUT_CHECK_API=true

if [[ "$USE_CCACHE" == "1" ]] && [[ -n "$CCACHE_EXEC" ]]; then
    mkdir -p "$CCACHE_DIR"
    "$CCACHE_EXEC" -M 4.5G >/dev/null
    "$CCACHE_EXEC" -o compression=true -o compression_level=6 >/dev/null
    "$CCACHE_EXEC" -s || true
fi

if [[ "$WITH_DEXPREOPT_FLAG" == "false" ]]; then
    export WITH_DEXPREOPT=false
fi

JOBS="$(nproc --all)"
free -h || true

set +u
set +e
source build/envsetup.sh
set -e
echo "==> Capturing pinned manifest snapshot before pruning .repo..."
if [[ -f .repo/repo/repo ]]; then
  python3 .repo/repo/repo manifest -o .build-manifest-snapshot.xml -r
else
repo manifest -o .build-manifest-snapshot.xml -r
fi
rm -rf .repo/projects .repo/project-objects .repo/manifests .repo/manifests.git .repo/local_manifests .repo/manifest.xml
echo "==> Shallow-syncing kernel sources to out-kernel/xiaomi_gale..."
rm -rf out-kernel/xiaomi_gale
mkdir -p out-kernel/xiaomi_gale/.repo
cp -r .repo/repo out-kernel/xiaomi_gale/.repo/repo
touch out-kernel/xiaomi_gale/.out-dir
pushd out-kernel/xiaomi_gale >/dev/null
python3 .repo/repo/repo init -u https://github.com/LineageOS/android_kernel_xiaomi_gale_manifest.git -b lineage-24.0 --depth=1 --no-clone-bundle
python3 .repo/repo/repo sync -c -j4 --force-sync --no-clone-bundle --no-tags --optimized-fetch
popd >/dev/null
rm -rf out-kernel/xiaomi_gale/.repo
export SKIP_KERNEL_SYNC=true
set +o pipefail
breakfast "gale" "${BUILD_TYPE}"
set -o pipefail

echo "==> Pruning .repo and non-Linux/unused directories to maximize runner disk space..."
rm -rf out-kernel .repo
mkdir -p .repo/repo
cat > .repo/repo/repo << 'PY'
#!/usr/bin/env python3
from pathlib import Path
print((Path(__file__).resolve().parents[2] / ".build-manifest-snapshot.xml").read_text(), end="")
PY
chmod +x .repo/repo/repo
run_mka() {
    m -j"${JOBS}" "$@"
}
rm -rf tools/tradefederation
find packages/modules -type d \( -name cts -o -name mcts -o -name mts \) -path '*/tests/*' -prune -exec rm -rf {} +
grep -rlE '"cts_defaults"|"cts_support_defaults"|"tradefed_defaults"|"tradefed_errorprone_defaults"|"mts-target-sdk-version-current"' --include='Android.bp' packages/ tools/ test/ 2>/dev/null | xargs -r rm -f

if [[ -n "$PRECHECK_TARGETS" ]]; then
    echo "==> Building precheck targets first: ${PRECHECK_TARGETS} with -j${JOBS}"
    run_mka ${PRECHECK_TARGETS}
fi

echo "==> Building target(s): ${BUILD_TARGET} with -j${JOBS}"
run_mka ${BUILD_TARGET}

echo "==> Build finished. Disk usage:"
df -h .
if [[ "$USE_CCACHE" == "1" ]] && [[ -n "$CCACHE_EXEC" ]]; then
    "$CCACHE_EXEC" -s || true
fi
ls -lh out/target/product/gale/*.img out/target/product/gale/*.zip 2>/dev/null || true
