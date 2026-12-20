#!/usr/bin/env bash
# Runs inside the Ubuntu 18.04 WSL build distro; new-build-distro.ps1 calls it.
#
#   bash build-distro-setup.sh [user] [hostname]   # as root: one-time setup
#   bash -l build-distro-setup.sh --check          # as the build user: health check
#
# Setup creates the build user, installs the LineageOS 14.1 build tools, and writes
# /etc/wsl.conf so the distro uses a neutral hostname and leaves the Windows PATH out.
set -euo pipefail

if [[ "${1:-}" == "--check" ]]; then
  echo "user:      $(whoami)"
  echo "hostname:  $(hostname)"
  echo "java:      $(java -version 2>&1 | head -1)"
  echo "python:    $(python --version 2>&1)"
  echo "repo:      $(repo version 2>&1 | grep -m1 -i 'launcher version' || echo 'not working')"
  echo "ccache:    $(ccache -s 2>/dev/null | grep -i 'max cache size' || echo 'not set')"
  echo "build id:  ${BUILD_USERNAME:-unset}@${BUILD_HOSTNAME:-unset} (kernel: ${KBUILD_BUILD_USER:-unset}@${KBUILD_BUILD_HOST:-unset})"
  if echo "$PATH" | grep -q '/mnt/[a-z]/'; then echo "PATH:      WARNING - Windows directories present"; else echo "PATH:      Linux only"; fi
  echo "free:      $(df -h "$HOME" | awk 'NR==2 {print $4 " free of " $2}')"
  exit 0
fi

[[ $EUID -eq 0 ]] || { echo "run setup as root (wsl -u root)" >&2; exit 1; }
user="${1:-builder}"
host="${2:-lineage-build}"
export DEBIAN_FRONTEND=noninteractive

# From the LineageOS v521 build guide: the common list, the extras for Ubuntu older than
# 20.04, and OpenJDK 8 + Python 2 for LineageOS 14.1. Packages bionic lacks are skipped
# (e.g. lz4 there is only a name; the lz4 tool comes from liblz4-tool).
packages=(
  bc bison build-essential ccache curl erofs-utils flex g++-multilib gcc-multilib git git-lfs
  gnupg gperf imagemagick kmod protobuf-compiler python3-protobuf lib32readline-dev lib32z1-dev
  libdw-dev libelf-dev libgnutls28-dev lz4 liblz4-tool libsdl1.2-dev libssl-dev libxml2 libxml2-utils lzop
  pngcrush rsync schedtool squashfs-tools xsltproc xxd zip zlib1g-dev
  lib32ncurses5-dev libncurses5 libncurses5-dev libwxgtk3.0-dev
  openjdk-8-jdk python unzip vim-common sudo ca-certificates
)

echo "== apt: refreshing and upgrading"
apt-get update -q
apt-get upgrade -y -q

available=() skipped=()
for p in "${packages[@]}"; do
  candidate="$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/ {print $2}')"
  if [[ -n "$candidate" && "$candidate" != "(none)" ]]; then available+=("$p"); else skipped+=("$p"); fi
done
echo "== apt: installing ${#available[@]} packages${skipped[*]:+ (not in Ubuntu 18.04, skipped: ${skipped[*]})}"
apt-get install -y -q "${available[@]}"

# LineageOS 14.1's Jack compiler talks TLSv1/1.1 to its local server; the wiki says to re-enable them.
sec=/etc/java-8-openjdk/security/java.security
if [[ -f "$sec" ]]; then
  sed -i -E '/^jdk\.tls\.disabledAlgorithms=/ s/TLSv1(\.1)?, ?//g' "$sec"
  echo "== java: $(grep -m1 '^jdk.tls.disabledAlgorithms=' "$sec")"
fi

echo "== repo"
curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o /usr/local/bin/repo
chmod a+x /usr/local/bin/repo

echo "== user '$user'"
id "$user" >/dev/null 2>&1 || useradd -m -s /bin/bash -G sudo "$user"
# Anyone who can run wsl.exe can already become root (wsl -u root), so a sudo password adds nothing here.
echo "$user ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/90-$user"
chmod 0440 "/etc/sudoers.d/90-$user"

cat > /etc/wsl.conf <<EOF
[user]
default=$user

[network]
hostname=$host

[interop]
appendWindowsPath=false
EOF

cat > /etc/profile.d/lg-x-pad-build.sh <<EOF
# lg-v521-nethunter build environment (written by build-distro-setup.sh)
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
export ANDROID_JACK_VM_ARGS="-Dfile.encoding=UTF-8 -XX:+TieredCompilation -Xmx4G"
# Neutral build identity, so no real name or PC name ends up in ro.build.host or /proc/version.
export BUILD_USERNAME=builder BUILD_HOSTNAME=$host
export KBUILD_BUILD_USER=builder KBUILD_BUILD_HOST=$host
EOF
grep -q lg-x-pad-build /etc/bash.bashrc || \
  echo '[ -f /etc/profile.d/lg-x-pad-build.sh ] && . /etc/profile.d/lg-x-pad-build.sh' >> /etc/bash.bashrc

sudo -u "$user" -H bash -c '
  git config --global user.name builder
  git config --global user.email builder@example.com
  git config --global color.ui auto
  ccache -M 50G >/dev/null
  mkdir -p ~/android
'
echo "== done: restart the distro (wsl --terminate $host) so /etc/wsl.conf applies"
