A small checklist for what you are doing right now, in the macOS menu bar.

## What's new in 0.5.0

- **Mendo now updates itself.** It looks for a new version once a day and installs it when you're not using it: no open window, no timer and no paused reminders. To turn this off, open Settings.
- **This is the last update to install by hand.** Download it below as before.
- Mendo now connects to GitHub to look for updates. It sends nothing about your tasks.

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

You only do this once, because Mendo then updates itself. It opens in the menu bar, at the top of the screen, not in the Dock.

Mendo has no account, only connects to GitHub to look for updates, and all its code is public in this repository. If you'd rather not bypass the message, you can [build it yourself](https://github.com/clemmbn/mendo#build-it-yourself).
