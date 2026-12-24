A small checklist for what you are doing right now, in the macOS menu bar.

## What's new in 0.2.0

- The reminder is larger and slides into the top right corner of your main screen. It stays for 10 seconds, and you can close it.
- Long text wraps while you type a new task.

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
