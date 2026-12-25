A small checklist for what you are doing right now, in the macOS menu bar.

## What's new in 0.4.0

- **A timer for your current task.** Click the timer icon next to it, then type how long or pick a duration. The time left shows in the menu bar and in reminders. When time is up, finish the task, restart or add a few minutes.
- **Pomodoro breaks, if you want them.** Turn on breaks to be offered 5, 10 or 15 minutes when time is up. Reminders stay silent during a break.
- The number of open tasks now shows inside the menu bar icon, so it takes less room.
- Reminders stay for 7 seconds instead of 10, and close 3 seconds after you tick the task.
- Fixed: a task's text no longer flashes when you start editing it, and a deleted task no longer shows another task's text while it fades out.

## Install

You need a Mac with Apple silicon and macOS 14 or later.

1. Download the `.dmg` file below and open it.
2. Drag Mendo onto the Applications folder.
3. Open Mendo from Applications. macOS blocks it the first time: see below.

## macOS says it can't verify Mendo: this is expected

Mendo is free and isn't registered with Apple's paid developer program, so Apple hasn't checked this download. macOS shows this message for any such app. It doesn't mean that it found a problem.

To open Mendo:

1. In the message, click **Done**, not **Move to Trash**.
2. Open **System Settings > Privacy & Security** and scroll down to **Security**.
3. Next to the line about Mendo, click **Open Anyway**, then confirm.

You only do this once for each version you download. Mendo then opens in the menu bar, at the top of the screen, not in the Dock.

Mendo has no account and no network access, and all its code is public in this repository. If you'd rather not bypass the message, you can [build it yourself](https://github.com/clemmbn/mendo#build-it-yourself).
