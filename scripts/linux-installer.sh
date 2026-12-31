#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Carol and Josh (jhdrummer3).
# Amazing History Linux installer. Download it from the GitHub release page, then run:
#   bash AmazingHistory-Linux-Installer.sh
# It downloads the newest AmazingHistory-Linux.tar.gz and installs Amazing History for you,
# with a menu entry. It works on Arch, Debian, Ubuntu, Fedora and NixOS (Sona).
# It asks for your password with sudo only if something the app needs is missing.
set -euo pipefail
ASSET=AmazingHistory-Linux.tar.gz
say() { printf '%s\n' "$*"; }
[ "$(uname -s)" = Linux ] || { say "This installer is for Linux. Windows has AmazingHistory-Setup.exe on the release page."; exit 1; }
command -v curl >/dev/null || { say "curl is missing. Install curl, then run this again."; exit 1; }
WORK=$(mktemp -d "${TMPDIR:-/tmp}/history-with-sona-install.XXXXXX")
trap 'rm -rf "${WORK:?}"' EXIT
say "Downloading the newest Amazing History for Linux."
# The newest release of all the copies on GitHub is used. If that copy has no Linux file, the others are tried.
REPOS="sona-groop/history-with-sona carol-weeks/history-with-sona jhdrummer3/history-with-sona"
GITHUB=${INSTALLER_GITHUB:-https://github.com}
best=""; best_tag=""
for repo in $REPOS; do
  tag=$(curl -fsSIL --retry 2 -o /dev/null -w '%{url_effective}' "$GITHUB/$repo/releases/latest" 2>/dev/null | sed -n 's|.*/releases/tag/||p') || true
  [ -n "$tag" ] || continue
  if [ -z "$best" ] || [ "$(printf '%s\n%s\n' "${best_tag#v}" "${tag#v}" | sort -V | tail -1)" != "${best_tag#v}" ]; then best=$repo; best_tag=$tag; fi
done
got=""
for repo in $best $REPOS; do
  if curl -fsSL --retry 3 -o "$WORK/$ASSET" "$GITHUB/$repo/releases/latest/download/$ASSET" 2>/dev/null; then got=$repo; break; fi
done
[ -n "$got" ] || { say "Could not download $ASSET from GitHub. Check the internet connection and try again."; exit 1; }
tar xzf "$WORK/$ASSET" -C "$WORK"
say "Installing."
bash "$WORK/AmazingHistory/scripts/build-linux.sh"
