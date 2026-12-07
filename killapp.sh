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
# TERM goes to every process in the scope, so the application can still save
# and exit. KILL uses the cgroup's own `cgroup.kill`, which takes the whole
# tree at once, children forked in the meantime included.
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

if [[ "$sig" == KILL && -w "$dir/cgroup.kill" ]]; then
  echo 1 > "$dir/cgroup.kill"
  exit 0
fi

while read -r pid; do
  [[ "$pid" =~ ^[0-9]+$ ]] && kill -s "$sig" -- "$pid" 2>/dev/null
done < "$dir/cgroup.procs"
exit 0
