#!/usr/bin/env bash
# Smoke-test an image: tests/smoke.sh IMAGE
# The Silicon Labs HAL is only ever downloaded into throwaway containers and a
# temporary Docker volume.
set -euo pipefail

image=$1
here=$(cd "$(dirname "$0")" && pwd)
cache=silabs-hal-smoke-$$
trap 'docker volume rm -f "$cache" >/dev/null' EXIT
docker volume create "$cache" >/dev/null

run() { docker run --rm -i -v "$here:/tests:ro" -v "$cache:/opt/zephyrproject/modules/hal/.cache" "$@"; }

echo "::group::No restricted content, tools, offline Arm build with MCUboot"
run --network none "$image" bash -euo pipefail -s <<'EOF'
cd /opt/zephyrproject
[[ -z $(ls -A modules/hal/silabs modules/hal/silabs_extra modules/hal/.cache | grep -v ':$' || true) ]]
[[ -z $(find / -xdev \( -name libbgcommon.a -o -path '*/modules/hal/silabs*/.git' -o -iname '*MSLA.*' -o -iname '*Secure-IC*' \) -print) ]]
# Pins must match the manifest.
for project in hal_silabs zephyr-hal-silabs-extra; do
  grep -q "/tar.gz/$(west list -f '{revision}' "$project")$" /opt/silabs-blobs/runtime-downloads.txt
done
(cd /opt/silabs-blobs && sha256sum -c blobs.sha256)
test -s /opt/silabs-blobs/licenses/silabs-blobs-Zlib.txt
west list
west topdir
imgtool version
git --version; zip -v | head -1; openssl version
pip check
if fetch-silabs-hal --offline; then echo "accepted an invalid cache"; exit 1; fi
west build -p -b qemu_cortex_m3 -d /tmp/hello zephyr/samples/hello_world
EOF
echo "::endgroup::"

echo "::group::Fetch HAL (cold cache)"
run "$image" fetch-silabs-hal
echo "::endgroup::"

echo "::group::Offline BGM240PA32VNA build of an external application, as non-root"
run --network none -u 1234:1234 "$image" bash -euo pipefail -s <<'EOF'
# Stray cache content must be ignored.
mkdir -p /opt/zephyrproject/modules/hal/.cache/silabs/.git
touch /opt/zephyrproject/modules/hal/silabs/stale
fetch-silabs-hal --offline
test ! -e /opt/zephyrproject/modules/hal/silabs/.git
test ! -e /opt/zephyrproject/modules/hal/silabs/stale
# The xG24 blobs must match the SHA-256 values in the upstream module.yml.
cd /opt/zephyrproject
west blobs list hal_silabs -f '{status} {path}' | tee /tmp/status
[[ $(grep -c '^A ' /tmp/status) == 4 && $(wc -l < /tmp/status) == 4 ]]

# An external application with its own manifest, which is also a Zephyr module
# that provides the board.
mkdir -p /tmp/work/app/zephyr && cd /tmp/work
cp /opt/zephyrproject/manifest/west.yml app/
cp -r "$ZEPHYR_BASE"/samples/bluetooth/peripheral_hr/. app/
cp -r /tests/board-root/boards app/
printf 'name: app\nbuild:\n  settings:\n    board_root: .\n' > app/zephyr/module.yml
west config manifest.path "$(realpath --relative-to=/opt/zephyrproject app)"
[[ $(realpath "$(west list -f '{abspath}' manifest)") == /tmp/work/app ]]
west build --sysbuild -p -b smoke_bgm240p app -- -DSB_CONFIG_BOOTLOADER_MCUBOOT=y
grep -E 'CONFIG_BT_SILABS_EFR32=y|CONFIG_SOC="bgm240pa32vna"' build/app/zephyr/.config
for lib in liblinklayer.a libbgcommon.a librail_module_efr32xg24_gcc_release.a librail_config_bgm240pa32vna_gcc.a; do
  grep -q "$lib" build/app/zephyr/zephyr.map
done
imgtool verify build/app/zephyr/zephyr.signed.bin
test -s build/mcuboot/zephyr/zephyr.hex
EOF
echo "::endgroup::"

echo "::group::Corrupt cache is rejected"
run --network none "$image" bash -euo pipefail -s <<'EOF'
echo x >> /opt/zephyrproject/modules/hal/.cache/hal_silabs.tar.gz
if fetch-silabs-hal --offline; then echo "accepted an invalid cache"; exit 1; fi
EOF
echo "::endgroup::"
echo "Smoke test passed"
