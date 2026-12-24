<div align="center">
  <img src="docs/images/icon.png" width="128" alt="Mendo app icon">
  <h1>Mendo</h1>
  <p>A small checklist for what you are doing right now, in the macOS menu bar.</p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
  </p>
  <img src="docs/images/screenshot.png" width="820" alt="Mendo's task list, with the current task on top, next to its history of finished tasks">
</div>

## Features

- **One current task.** The top task stands out from the rest. Drag the six dots to reorder.
- **Always one shortcut away.** Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd> in any app, even in full screen. Click anywhere else to close it.
- **Gentle reminders.** A small bubble shows your current task every 15 minutes. Change how often, or turn it off.
- **A clean start every day.** At 4:00 am, unfinished tasks move to the history. Uncheck one to bring it back.
- **Private.** No account and no network. Your tasks stay in one file on your Mac.

## Install

You need a Mac with Apple silicon, macOS 14 or later, and Xcode.

```sh
git clone https://github.com/clemmbn/mendo.git
cd mendo
./scripts/install.sh
```

This builds Mendo, copies it to your Applications folder and opens it. It then launches at login, which you can turn off in Settings.

## Use

| To | Do this |
|---|---|
| Open or close Mendo | <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd>, or click the menu bar icon |
| Add a task | Type it and press <kbd>Return</kbd> |
| Edit a task | Click its text, or use <kbd>↑</kbd> and <kbd>↓</kbd> |
| Delete a task | Empty its text, or right-click it |
| Finish a task | Click its checkbox |
| See finished tasks | Click the box icon at the top right |
| Pause reminders or open Settings | Right-click the menu bar icon |

## Develop

```sh
./scripts/check.sh   # tests, build and lint
./scripts/run.sh     # build and open a debug copy
log stream --predicate 'subsystem == "dev.mendo"' --level debug
```

The app is SwiftUI inside AppKit panels. Its rules live in a separate package, `Packages/MendoCore`, with the unit tests. Logs never contain the text of your tasks.

Tasks are saved in `~/Library/Application Support/Mendo/tasks.json`.

Mendo uses [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus.

## License

[MIT](LICENSE)
