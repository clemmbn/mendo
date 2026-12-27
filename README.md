<div align="center">
  <img src="docs/images/icon.png" width="128" alt="Mendo app icon">
  <h1>Mendo</h1>
  <p>A small checklist for what you are doing right now, in the macOS menu bar.</p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14 or later">
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
  </p>
  <img src="docs/images/screenshot.png" width="820" alt="Mendo's task list, with the current task and its time left on top, next to the history of finished tasks">
</div>

## Features

- **One current task.** The top task stands out from the rest. Drag the six dots to reorder.
- **Always one shortcut away.** Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd> in any app, even in full screen. Click anywhere else to close it.
- **Gentle reminders.** Your current task slides into the corner of your main screen every 15 minutes. Tick it there to see the next one. Change how often, or turn it off. If you share your screen, you can hide the task's text.
- **A Pomodoro timer for your current task.** Pick how long to focus, with or without breaks. The time left shows in the menu bar. [See how it works](#focus-with-the-timer).
- **A clean start every day.** At 4:00 am, unfinished tasks move to the history. Uncheck one to bring it back.
- **Backups where you want them.** Choose a folder in Settings, such as iCloud Drive. Mendo keeps one copy per day, for 30 days.
- **Up to date by itself.** Mendo installs new versions when you're not using it. You can turn that off.
- **Private.** No account. Your tasks stay in one file on your Mac, plus the backups if you turn them on. Mendo only connects to GitHub, to look for updates.

## Focus with the timer

<div align="center">
  <img src="docs/images/timer.png" width="820" alt="The timer page with a 25-minute focus and 5-minute breaks, a reminder showing the time left, and the choices offered when time is up">
</div>

1. **Pick a duration.** Click the timer icon next to your current task. Choose 5, 15, 25, 45 or 60 minutes, or type any length up to 180.
2. **Turn on breaks if you want them.** They last 5, 10 or 15 minutes. Mendo remembers your choices. Then click **Start**.
3. **Focus.** The time left shows next to the task, in the menu bar and in reminders.
4. **Choose what's next.** When time is up, Mendo plays a sound and asks: finish the task, start the break, restart or add a few minutes. Nothing starts by itself.

Reminders stay silent during breaks. The timer keeps counting while your Mac sleeps, but quitting Mendo stops it.

## Install

You need a Mac with Apple silicon and macOS 14 or later.

1. Download the `.dmg` file from the [latest release](https://github.com/clemmbn/mendo/releases/latest) and open it.
2. Drag Mendo onto the Applications folder.
3. Open Mendo from Applications.

Mendo then launches at login and updates itself. You can turn off both in Settings.

> [!NOTE]
> **The first time, macOS says it can't verify Mendo. This is expected.** Mendo is free and isn't registered with Apple's paid developer program, so Apple hasn't checked the download. macOS shows this message for any such app. It doesn't mean that it found a problem.
>
> To open Mendo, click **Done** in the message, then go to **System Settings > Privacy & Security**, scroll down to **Security** and click **Open Anyway**. You only do this once: Mendo then updates itself.

### Build it yourself

If you'd rather not bypass that message, build Mendo from its code. You need Xcode.

```sh
git clone https://github.com/clemmbn/mendo.git
cd mendo
./scripts/install.sh
```

This builds Mendo, copies it to your Applications folder and opens it. A copy you build yourself doesn't update itself: run `git pull` and `./scripts/install.sh` again.

## Use

| To | Do this |
|---|---|
| Open or close Mendo | <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd>, or click the menu bar icon |
| Add a task | Type it and press <kbd>Return</kbd> |
| Edit a task | Click its text, or use <kbd>↑</kbd> and <kbd>↓</kbd> |
| Delete a task | Empty its text, or right-click it |
| Finish a task | Click its checkbox |
| Start a timer | Click the timer icon next to the current task |
| Take breaks | Turn on **Breaks** before you start the timer |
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
./scripts/release.sh # build the .dmg and the update feed for a GitHub release (needs uv)
log stream --predicate 'subsystem == "dev.mendo"' --level debug
```

The app is SwiftUI inside AppKit panels. Its rules live in a separate package, `Packages/MendoCore`, with the unit tests. Logs never contain the text of your tasks.

Tasks are saved in `~/Library/Application Support/Mendo/tasks.json`.

### Release an update

Raise both the version and the build number in Xcode, update `docs/release-notes.md`, then run `./scripts/release.sh`. Installed copies compare build numbers, so the script stops if yours is not higher than the published one.

Updates are signed with a private key kept in the maintainer's Keychain. **If it is lost, installed copies can't update anymore**, and everyone has to download Mendo again. To copy it to a file, then store that file in a password manager and delete it:

```sh
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account mendo -x mendo-update-key.txt
```

To restore it on another Mac, use `-f` instead of `-x`.

### Credits

Mendo uses [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus, and [Sparkle](https://sparkle-project.org) for updates.

## License

[MIT](LICENSE)
