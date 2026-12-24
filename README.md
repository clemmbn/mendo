# Mendo

A small checklist for the current work session, in the macOS menu bar.

- Press ⌃⌥M anywhere to open or close it. A click outside the window also closes it. You can change the shortcut in Settings.
- The top task is the one you are working on. Drag the six dots to reorder.
- Click a task to edit it, or use ↑ and ↓. Emptying its text deletes it.
- Ticked tasks move to the history. Unchecking one brings it back.
- The list starts clean every day at 4:00 am. Unfinished tasks go to the history with a cross.
- A small bubble regularly reminds you of the current task. Right-click the icon to pause it.

## Install

Requires macOS 14 or later and Xcode.

```sh
./scripts/install.sh
```

## Develop

```sh
./scripts/check.sh   # tests, build and lint
./scripts/run.sh     # build and launch a debug copy
log stream --predicate 'subsystem == "dev.mendo"' --level debug
```

## Privacy

Everything stays on your Mac, in `~/Library/Application Support/Mendo/tasks.json`.
Logs never contain task text.
