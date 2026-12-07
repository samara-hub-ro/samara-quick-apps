#!/usr/bin/env bash
# Ends one application, for the Quick Apps "Force quit" button.
#
#   killapp.sh -- <group> TERM|KILL
#
# <group> is what procstats.sh reported: an application scope's cgroup path.
# Only that shape is honoured, and it is checked here rather than trusted from
# the caller: a cgroup under this user's own `app.slice`, ending in `.scope` —
# never `session.slice`, which is where Hyprland and the shell itself live, so
# there is no value that can take the desktop down with the application.
#
# There is deliberately no bare-pid path (`pid:<pid>` is refused): a pid can be
# reused by an unrelated process between the click and the signal, while a
# scope names the application itself and goes away with it.
#
# The signal is delivered to the scope as a whole, never to pids read from the
# cgroup: enumerating pids and signalling them one by one leaves a window in
# which a process can exit and its pid be reused by another application.
#
#   * KILL uses the cgroup's own `cgroup.kill`, which takes the whole tree at
#     once, children forked in the meantime included (or, when that file is not
#     writable, `systemctl --user kill`);
#   * TERM uses `systemctl --user kill --signal=SIGTERM` on the scope unit, so
#     the application can still save and exit and systemd signals the scope's
#     own processes.
#
# If neither scope-level path is available the script fails closed (exit 1):
# it never falls back to signalling individual pids.
set -u
export LC_ALL=C

[[ "${1:-}" == "--" ]] && shift
group="${1:-}"
sig="${2:-}"
[[ "$sig" == TERM || "$sig" == KILL ]] || exit 2

uid=$(id -u)

prefix="/user.slice/user-$uid.slice/user@$uid.service/app.slice/"
[[ "$group" == "$prefix"*.scope && "$group" != *..* && "$group" != */session.slice/* ]] || exit 2

dir="/sys/fs/cgroup$group"
[[ -d "$dir" ]] || exit 0

unit=${group##*/}
[[ "$unit" =~ ^[A-Za-z0-9:_.@\\-]+\.scope$ ]] || exit 2

if [[ "$sig" == KILL && -w "$dir/cgroup.kill" ]]; then
  echo 1 > "$dir/cgroup.kill" || exit 1
  exit 0
fi

command -v systemctl >/dev/null 2>&1 || exit 1
systemctl --user kill --kill-whom=all --signal="SIG$sig" -- "$unit" 2>/dev/null || exit 1
exit 0
