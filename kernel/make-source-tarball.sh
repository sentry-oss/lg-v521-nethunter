#!/usr/bin/env bash
# Pack the complete source of the NetHunter kernel build, as GPL-2.0 asks of anyone who hands out
# the binary: the patched tree exactly as build-kernel.sh --nethunter left it, plus its .config.
#
#   bash kernel/build-kernel.sh --nethunter
#   bash kernel/make-source-tarball.sh
#
# Output: downloads/linux-<release>-source.tar.xz and a .sha256 beside it.
set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
build_dir="${KERNEL_DIR:-$HOME/android/kernel-v521}-nethunter"
out="$build_dir/out"
release=$(cat "$out/include/config/kernel.release")
name="linux-$release-source"
dest="$repo_dir/downloads/$name.tar.xz"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/$name"
# The tree as built: tracked files with the patches applied, plus the files the patches add.
( cd "$build_dir" && git ls-files -z --cached --others --exclude-standard -- . ':!out' |
    tar --null -T - -cf - ) | tar -xf - -C "$stage/$name"
cp "$out/.config" "$stage/$name/.config"
cat > "$stage/$name/BUILD-INFO.txt" <<EOF
Linux $release for the LG G Pad X 8.0 (T-Mobile V521).
Base: https://github.com/LineageOS/android_kernel_lge_msm8952 cm-14.1 @ $(git -C "$build_dir" rev-parse HEAD)
Patches: Kali NetHunter kernel builder 3.10 patches and the patches/ of
https://github.com/sentry-oss/lg-v521-nethunter, already applied here; .config is the exact configuration.
Build: ARCH=arm, CROSS_COMPILE=arm-linux-androidkernel- (GCC 4.9 from AOSP, linked with GNU ld),
make zImage-dtb modules, as in kernel/build-kernel.sh.
EOF
tar -C "$stage" --owner=0 --group=0 --numeric-owner --sort=name --mtime='2020-01-01 00:00:00' \
  -cf - "$name" | xz -T0 -6 > "$dest"
( cd "$repo_dir/downloads" && sha256sum "$name.tar.xz" | tee "$name.tar.xz.sha256" )
echo "== done: downloads/$name.tar.xz ($(stat -c %s "$dest") bytes)"
