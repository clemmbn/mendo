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
- **Gentle reminders.** Your current task slides into the corner of your main screen every 15 minutes. Change how often, or turn it off. If you share your screen, you can hide the task's text.
- **A timer for your current task.** Type how long or pick a duration, with or without Pomodoro breaks. The time left shows in the menu bar and in reminders. When time is up, finish the task, take a break or add a few minutes.
- **A clean start every day.** At 4:00 am, unfinished tasks move to the history. Uncheck one to bring it back.
- **Backups where you want them.** Choose a folder in Settings, such as iCloud Drive. Mendo keeps one copy per day, for 30 days.
- **Private.** No account and no network access. Your tasks stay in one file on your Mac, plus the backups if you turn them on.

## Install

You need a Mac with Apple silicon and macOS 14 or later.

1. Download the `.dmg` file from the [latest release](https://github.com/clemmbn/mendo/releases/latest) and open it.
2. Drag Mendo onto the Applications folder.
3. Open Mendo from Applications.

Mendo then launches at login, which you can turn off in Settings.

> [!NOTE]
> **The first time, macOS says it can't verify Mendo. This is expected.** Mendo is free and isn't registered with Apple's paid developer program, so Apple hasn't checked the download. macOS shows this message for any such app. It doesn't mean that it found a problem.
>
> To open Mendo, click **Done** in the message, then go to **System Settings > Privacy & Security**, scroll down to **Security** and click **Open Anyway**. You only do this once for each version you download.

### Build it yourself

If you'd rather not bypass that message, build Mendo from its code. You need Xcode.

```sh
git clone https://github.com/clemmbn/mendo.git
cd mendo
./scripts/install.sh
```

This builds Mendo, copies it to your Applications folder and opens it.

## Use

| To | Do this |
|---|---|
| Open or close Mendo | <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd>, or click the menu bar icon |
| Add a task | Type it and press <kbd>Return</kbd> |
| Edit a task | Click its text, or use <kbd>↑</kbd> and <kbd>↓</kbd> |
| Delete a task | Empty its text, or right-click it |
| Finish a task | Click its checkbox |
| Start a timer | Click the timer icon next to the current task |
| Pause or stop the timer | Click the time left next to the task, or right-click the menu bar icon |
| See finished tasks | Click the box icon at the top right |
| Pause reminders or open Settings | Right-click the menu bar icon |

### Restore a backup

1. Quit Mendo.
2. In Finder, choose Go > Go to Folder and enter `~/Library/Application Support/Mendo`.
3. Copy the backup there and rename it `tasks.json`, replacing the existing file.
4. Open Mendo.

If Mendo could not read its task file, it starts with an empty list and keeps that day's earlier backup under a name containing `kept`. Use that one.

## Develop

```sh
./scripts/check.sh   # tests, build and lint
./scripts/run.sh     # build and open a debug copy
./scripts/release.sh # build the .dmg for a GitHub release (needs uv)
log stream --predicate 'subsystem == "dev.mendo"' --level debug
```

The app is SwiftUI inside AppKit panels. Its rules live in a separate package, `Packages/MendoCore`, with the unit tests. Logs never contain the text of your tasks.

Tasks are saved in `~/Library/Application Support/Mendo/tasks.json`.

Mendo uses [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus.

## License

[MIT](LICENSE)
