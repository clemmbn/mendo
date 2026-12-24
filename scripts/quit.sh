#!/usr/bin/env bash
# quit.sh: ask a running Mendo to quit, and wait until it has. Used by install.sh and run.sh.
# Mendo saves the edit or tick in progress when it receives this signal, so replacing or
# reopening the app before it is gone could lose the last action.
set -euo pipefail

if ! pkill -x Mendo; then
    echo "[quit] Mendo was not running"
    exit 0
fi
# Up to 10 seconds: a last backup to a slow folder can take a moment.
for _ in $(seq 100); do
    if ! pgrep -x Mendo >/dev/null; then
        echo "[quit] Mendo has quit"
        exit 0
    fi
    sleep 0.1
done
# Never force it: that would lose what it is still saving.
echo "[quit] FAILED: Mendo is still running. Quit it from its menu, then try again." >&2
exit 1
