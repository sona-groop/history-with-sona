#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Amazing History for Linux: install it for your user, with a menu entry.
# Copyright (C) 2026 Carol and Josh (jhdrummer3).
#
# From a copy of the source:   bash scripts/build-linux.sh
#
# With Nix (Sona, NixOS) it builds with Nix and adds it to your Nix profile.
# Elsewhere (Arch, Debian, Ubuntu, Fedora) it installs what the app needs with the
# system's own package manager, asking for your password with sudo only when something
# is missing. Then it copies the app into ~/.local/share/history-with-sona-program.
# Your saved progress is not touched.
set -euo pipefail

REPO=sona-groop/history-with-sona
APP=history-with-sona
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
BIN=$HOME/.local/bin
say() { printf '%s\n' "$*"; }
die() { say "Error: $*" >&2; exit 1; }
[ "$(uname -s)" = Linux ] || die "this script is for Linux. Windows has AmazingHistory-Setup.exe on the GitHub release page."

# Run from a copy of the source? Then install that copy; else download it.
HERE=$(dirname "${BASH_SOURCE[0]:-/nonexistent/x}")
if [ -f "$HERE/../www/history.js" ]; then
  SRC=$(cd "$HERE/.." && pwd)
else
  WORK=$(mktemp -d "${TMPDIR:-/tmp}/$APP-build.XXXXXX")
  trap 'rm -rf "${WORK:?}"' EXIT
  say "Downloading Amazing History from GitHub."
  curl -fsSL --retry 3 "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar xz -C "$WORK"
  SRC=$(echo "$WORK"/*/); SRC=${SRC%/}
fi

if command -v nix-build >/dev/null && [ -z "${APP_NO_NIX:-}" ]; then
  say "Nix found. Building with Nix. This can take a few minutes."
  OUT=$(nix-build -Q "$SRC" --no-out-link)
  NIX="nix --extra-experimental-features nix-command"
  if [ -f "$HOME/.nix-profile/manifest.json" ] && command -v nix >/dev/null; then
    $NIX profile remove "$APP" >/dev/null 2>&1 || true
    $NIX profile add "$OUT" 2>/dev/null || $NIX profile install "$OUT"
  else
    nix-env -i "$OUT" >/dev/null
  fi
  say "Installed. Open Amazing History from the menu, or run: $APP"
  exit 0
fi

family=$( [ -r /etc/os-release ] && . /etc/os-release; echo " ${ID:-} ${ID_LIKE:-} " )
SU=none
# install_packages "arch names" "debian names" "fedora names"
# It asks for the password only when there is a terminal to type it in, so Daily Updater never waits.
install_packages() {
  local pkgs
  case $family in
    *" arch "*) pkgs=$1 ;;
    *" debian "*|*" ubuntu "*) pkgs=$2 ;;
    *" fedora "*|*" rhel "*) pkgs=$3 ;;
    *) say "This Linux is not one this script knows. Please install these, or what they are called here: $2"; return 0 ;;
  esac
  say "Amazing History needs these programs from your system's packages: $pkgs"
  if [ "$SU" = none ]; then
    if [ "$(id -u)" = 0 ]; then SU=""
    elif { true </dev/tty; } 2>/dev/null; then say "Installing them needs your password."; SU=sudo
    else SU="sudo -n"; fi
  fi
  # shellcheck disable=SC2086
  case $family in
    *" arch "*) $SU pacman -S --needed --noconfirm $pkgs 2>/dev/null || $SU pacman -Sy --needed --noconfirm $pkgs ;;
    *" debian "*|*" ubuntu "*) $SU apt-get update -qq || true; $SU env DEBIAN_FRONTEND=noninteractive apt-get install -y $pkgs ;;
    *) $SU dnf install -y $pkgs ;;
  esac || say "They could not be installed by this script."
}
have() { command -v "$1" >/dev/null 2>&1; }

gi_ok() {
  have gjs && gjs -c 'imports.gi.versions.Gtk = "3.0"; imports.gi.Gtk; imports.gi.versions.Gst = "1.0"; const Gst = imports.gi.Gst; Gst.init(null); if (!Gst.ElementFactory.find("playbin") || !Gst.ElementFactory.find("wavparse")) throw new Error("plugins");' >/dev/null 2>&1
}
if ! gi_ok || ! have python3 || ! have espeak-ng || ! have pgrep; then
  install_packages "gjs gtk3 gst-plugins-base gst-plugins-good python espeak-ng procps-ng" \
    "gjs gir1.2-gtk-3.0 gir1.2-gstreamer-1.0 gstreamer1.0-plugins-base gstreamer1.0-plugins-good python3 espeak-ng procps" \
    "gjs gtk3 gstreamer1-plugins-base gstreamer1-plugins-good python3 espeak-ng procps-ng"
fi
gi_ok || die "GJS with GTK 3 and GStreamer is missing. Install it, then run this again."
have python3 || die "python3 is missing. Install it, then run this again."

# ---- The natural voices of Cristy and Marshall: Piper, in a private Python -----------------------
# They are kept in a folder of their own, so an update does not download them again.
PIPER=1.9.3 ONNX=1.32.0
V=$DATA/$APP-voices
HF=https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US
voice_python() {   # the voice engine is ready-made for Python 3.11 to 3.14
  local p
  for p in python3 python3.14 python3.13 python3.12 python3.11; do
    have $p && $p -c 'import sys, venv, ensurepip; sys.exit(not (3, 11) <= sys.version_info[:2] <= (3, 14))' 2>/dev/null && { echo $p; return 0; }
  done
  return 1
}
get() {   # name, address, sha256: download once, and check it
  if [ -f "$V/$1" ] && echo "$3  $V/$1" | sha256sum -c --quiet - >/dev/null 2>&1; then return 0; fi
  curl -fsSL --retry 3 -o "$V/$1.part" "$HF/$2" && echo "$3  $V/$1.part" | sha256sum -c --quiet - && mv "$V/$1.part" "$V/$1"
}
voices_speak() { [ -x "$V/python/bin/python" ] && "$V/python/bin/python" "$SRC/linux/voice_helper.py" --check "$V/cristy.onnx" "$V/marshall.onnx" >/dev/null 2>&1; }
get_voices() {
  local py; mkdir -p "$V" || return 1
  get cristy.onnx kristin/medium/en_US-kristin-medium.onnx 5849957f929cbf720c258f8458692d6103fff2f0e3d3b19c8259474bb06a18d4 &&
  get cristy.onnx.json kristin/medium/en_US-kristin-medium.onnx.json 5681426d4aead22195de70531eeeeddb46493cfaffc5764b2ea3db73428b651c &&
  get marshall.onnx joe/medium/en_US-joe-medium.onnx abf4b998e34045cbd00eaf050de2de620f81ded6eb8b85a24b022a1c2b3f08d2 &&
  get marshall.onnx.json joe/medium/en_US-joe-medium.onnx.json 9b91a652090ffa8a49e36569afa9acc8ead2b3a22a950e8e6ca11914f3e85d56 || return 1
  voices_speak && return 0
  voice_python >/dev/null || install_packages "python" "python3-venv" "python3.14" || true
  py=$(voice_python) || return 1
  $py -m venv --clear "$V/python" &&
  "$V/python/bin/python" -m pip install -q --disable-pip-version-check --only-binary=:all: "piper-tts==$PIPER" "onnxruntime==$ONNX" &&
  voices_speak
}
NATURAL=0
if [ -z "${APP_NO_VOICES:-}" ]; then
  [ -f "$V/marshall.onnx.json" ] || say "Downloading the voices of Cristy and Marshall, about 200 megabytes. This can take a few minutes."
  if get_voices; then NATURAL=1; say "The voices of Cristy and Marshall are ready."
  else say "The natural voices could not be set up, so eSpeak talks for now. Run this again later to try once more."; fi
fi

D=$DATA/$APP-program
say "Installing into $D."
rm -rf "${D:?}.new"
mkdir -p "$D.new" "$BIN" "$DATA/applications" "$DATA/icons/hicolor/scalable/apps"
cp -r "$SRC/www" "$SRC/linux" "$SRC/content" "$SRC/data" "$SRC/LICENSE" "$SRC/VOICES.md" "$D.new/"
if [ $NATURAL = 1 ]; then
  cat > "$D.new/linux/voices" <<SH
#!/bin/sh
exec "$V/python/bin/python" "$D/linux/voice_helper.py" "\$@"
SH
  chmod +x "$D.new/linux/voices"
  printf 'helper=%s\ncristy=%s\nmarshall=%s\n' "$D/linux/voices" "$V/cristy.onnx" "$V/marshall.onnx" > "$D.new/linux/natural_voices.cfg"
fi
rm -rf "${D:?}"; mv "$D.new" "$D"
cat > "$D/start" <<SH
#!/bin/sh
exec gjs "$D/linux/main.js" "\$@"
SH
# It may be a link: --remove-destination never writes through a link.
cp --remove-destination "$D/start" "$BIN/$APP"
cp "$D/data/org.sona.History.svg" "$DATA/icons/hicolor/scalable/apps/"
chmod +x "$BIN/$APP"
sed "s|^Exec=.*|Exec=$BIN/$APP|" "$D/data/org.sona.History.desktop" > "$DATA/applications/org.sona.History.desktop"
if have update-desktop-database; then update-desktop-database "$DATA/applications" 2>/dev/null || true; fi
say "Installed. Open Amazing History from the menu, or run: $BIN/$APP"
case ":$PATH:" in *":$BIN:"*) ;; *) say "Note: $BIN is not on your PATH, so use the menu or the full path above." ;; esac
