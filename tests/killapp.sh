#!/usr/bin/env bash
# Regression test for killapp.sh: it must refuse everything but an application scope,
# in particular a bare pid (which could have been reused by an unrelated process).
#   bash tests/killapp.sh
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
uid=$(id -u)
base="/user.slice/user-$uid.slice/user@$uid.service"
fail=0

sleep 30 & victim=$!
trap 'kill "$victim" 2>/dev/null' EXIT

expect() {  # expect <rc> <group> <signal>
  bash "$here/killapp.sh" -- "$2" "$3"
  local rc=$?
  if [[ $rc -ne $1 ]]; then echo "FAIL: '$2' $3 -> rc=$rc, wanted $1"; fail=1; fi
}

expect 2 "pid:$victim" KILL
expect 2 "pid:$victim" TERM
kill -0 "$victim" 2>/dev/null || { echo "FAIL: a pid: group ended the process"; fail=1; }
expect 2 "/user.slice/x.scope" KILL
expect 2 "$base/app.slice/../session.slice/a.scope" KILL
expect 2 "$base/session.slice/app.slice/x.scope" KILL
expect 2 "$base/app.slice/x.scope" HUP
expect 0 "$base/app.slice/does-not-exist.scope" TERM

# Real scopes (skipped without systemd --user): both signals end the whole scope through the scope-level path.
if command -v systemd-run >/dev/null 2>&1 && systemctl --user is-system-running >/dev/null 2>&1; then
  for sig in TERM KILL; do
    unit="killapp-test-$sig-$$"
    systemd-run --user --scope --slice=app-graphical.slice --unit="$unit" -- sleep 60 >/dev/null 2>&1 &
    for _ in 1 2 3 4 5 6 7 8 9 10; do systemctl --user is-active --quiet "$unit.scope" && break; sleep 0.3; done
    group=$(systemctl --user show -p ControlGroup --value "$unit.scope")
    expect 0 "$group" "$sig"
    sleep 1
    if systemctl --user is-active --quiet "$unit.scope"; then
      echo "FAIL: $sig left scope $unit.scope running"; fail=1
      systemctl --user kill --signal=SIGKILL "$unit.scope" 2>/dev/null
    fi
  done
fi

[[ $fail -eq 0 ]] && echo "killapp: all checks passed"
exit $fail
