#!/bin/bash
# Install Omamark on Omarchy / Arch Linux.
#   curl -fsSL https://raw.githubusercontent.com/FabianJ-L/omamark/main/install.sh | bash
set -euo pipefail

REPO="https://github.com/FabianJ-L/omamark"

if ! command -v pacman >/dev/null 2>&1; then
  echo "Omamark installs with pacman (Omarchy / Arch Linux). On other systems the terminal version works: $REPO#other-linux-systems" >&2
  exit 1
fi
if [ "$(id -u)" -eq 0 ]; then
  echo "Run this as your normal user, not root. It asks for sudo when it needs it." >&2
  exit 1
fi

echo "Installing build tools, Qt 6 and the benchmark tools..."
sudo pacman -S --needed --noconfirm base-devel git qt6-base qt6-declarative qt6-wayland python 7zip fio gcc glmark2 uv

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "Downloading Omamark..."
git clone --depth 1 "$REPO" "$WORK/omamark"

echo "Building and installing..."
cd "$WORK/omamark/pkgbuild"
makepkg -fsi --noconfirm

echo
echo "Done. Open Omamark from the app launcher (Super + Space), or run: omamark"
