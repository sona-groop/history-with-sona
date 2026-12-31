#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright (C) 2026 Carol and Josh (jhdrummer3).
# Run by distro-test.sh, inside a container, as an ordinary user. Never by hand.
[ -d /srv/gh ] && [ "$(id -un)" = t ] || exit 1
bad=0; ok() { if [ "$2" = 0 ]; then echo "ok: $1"; else echo "FAILED: $1"; bad=1; fi; }
Xvfb :5 -screen 0 1100x800x24 -nolisten tcp >/dev/null 2>&1 & sleep 2
export DISPLAY=:5 NO_AT_BRIDGE=1 GDK_BACKEND=x11
INSTALLER_GITHUB=file:///srv/gh bash /dist/AmazingHistory-Linux-Installer.sh > ~/install.log 2>&1; r=$?; ok "the installer" $r; [ $r = 0 ] || tail -20 ~/install.log
grep -E '^(Note|Error|They could|The voices|The natural|Installed)' ~/install.log
B=~/.local/bin/history-with-sona
grep -qx "Exec=$B" ~/.local/share/applications/org.sona.History.desktop; ok "the menu entry" $?
window() {   # the window opens; then stop only what was started here
  dbus-run-session -- bash -c '"$0" & p=$!; for i in $(seq 60); do xdotool search --name "Amazing History" >/dev/null 2>&1 && { kill $p; exit 0; }; sleep 0.5; done; kill $p; exit 1' "$1" > ~/window.log 2>&1
}
P=~/.local/share/history-with-sona-program
grep -q '^helper=' $P/linux/natural_voices.cfg; ok "the natural voices are set up" $?
mkdir ~/v; c=$(sed -n 's/^cristy=//p' $P/linux/natural_voices.cfg); m=$(sed -n 's/^marshall=//p' $P/linux/natural_voices.cfg)
{ echo '{"id":1,"who":"cristy","speed":100,"text":"Welcome to Amazing History."}'; echo '{"id":2,"who":"marshall","speed":100,"text":"Let us read the first chapter."}'; sleep 12; } | $P/linux/voices ~/v $c $m > ~/said 2>/dev/null
grep -q natural ~/said && [ "$(grep -c '\.wav"' ~/said)" = 2 ]; r=$?; ok "Cristy and Marshall speak" $r; [ $r = 0 ] || cat ~/said
HISTORY_SILENT=1 HISTORY_SELFTEST=1 timeout 300 dbus-run-session -- $B > ~/self.log 2>&1
grep -q 'SELFTEST OK' ~/self.log; r=$?; ok "the self test of every page" $r; [ $r = 0 ] || tail -15 ~/self.log
export HISTORY_FAKE_AUDIO=1
window $B; r=$?; ok "the installed app opens its window" $r; [ $r = 0 ] || tail -15 ~/window.log
# The unpacked download, started through a link, as Daily Updater does.
mkdir ~/u && tar xzf /dist/AmazingHistory-Linux.tar.gz -C ~/u && ln -s ~/u/AmazingHistory/history-with-sona ~/link
window ~/link; r=$?; ok "the unpacked download opens its window" $r; [ $r = 0 ] || tail -15 ~/window.log
exit $bad
