# Mendo: design spec

Date: 2026-12-23
Status: design approved, spec awaiting review

## Purpose

Mendo is a macOS menu bar checklist for the current work session. It answers "what am I doing right now, and what is left today?" It starts clean every day, keeps a local history, and regularly reminds the user of the current task.

It replaces a checklist kept in Raycast Notes, which is a large window detached from the menu bar, keeps finished tasks in place, and never reminds.

Built for one user. It may later be published on GitHub under the MIT license.

## Main window

### Opening and closing

- Opens from the menu bar icon or the global shortcut, just below the icon.
- Floats above other apps, on every Space and over full-screen apps.
- Closes with a click anywhere outside Mendo, the shortcut, a click on the icon, or Esc. The click still reaches the app it was aimed at. Switching apps with the keyboard leaves it open.
- Always opens on today's list, with the input field focused.
- If the icon is hidden (for example behind the notch), opens at the top right of the active screen.

### Appearance

- Fixed width of about 340 pt. Height follows the content up to about 60% of the screen, then the list scrolls.
- Slightly transparent system material with rounded corners. Follows light and dark mode.
- Checkboxes are rounded squares with an outline in the Mac's accent color.
- The top task is the current one, shown larger and bolder than the others, with a divider below it when other tasks follow.

### Tasks

| Action | Result |
|---|---|
| Type in the input field, press Return | Adds the task at the bottom and keeps the field focused. Blank text is ignored. |
| Click the checkbox | Fills it with the accent color, with a white check, and strikes the text through. After 1 second the task moves to history. |
| Click the checkbox again within that second | Cancels the tick. |
| Click the text | Edits it in place. Return or clicking elsewhere saves. Esc restores the original and leaves the window open. Saving blank text deletes the task, and so does Backspace once the text is empty. |
| Press ↑ or ↓ in a text field | Moves to the task above or below. The input field for new tasks sits below the last task. In wrapped text, the arrows go through its lines first. |
| Hover a task | Shows a six-dot handle to the left of the checkbox. |
| Drag the six-dot handle | Reorders the task. Dropping it at the top makes it the current task. |
| Right-click | Offers Delete, which removes the task permanently without adding it to history. |

- Space for the handle is always reserved, so hovering never shifts the text.
- Only the handle starts a drag, so it cannot conflict with clicking the text to edit.
- Tasks are single-line entries: pasted line breaks become spaces. Long text wraps.
- Closing the window during the 1-second delay completes the tick immediately.

## History

- An icon at the top right opens history. A back icon in the same place returns to the list.
- Tasks are grouped by day, newest first: Today, Yesterday, then dates.
- Finished tasks show a filled accent-color checkbox with a check. Unfinished tasks show a grey checkbox with a cross. Both have grey, struck-through text.
- Finished tasks belong to the day they were ticked. Unfinished tasks belong to the last day they were on the list.
- Clicking either checkbox moves the task to the bottom of today's list and removes it from history.
- Right-click offers Delete.
- History is kept until the user deletes it.

## Day change

- A day runs from 4:00 am to 3:59 am, local time.
- At the change, every remaining task moves to history as unfinished, under the day that just ended.
- The check runs at 4:00 am, at launch, when the Mac wakes, and when the window opens.
- If several days passed, tasks go under the last day Mendo was active. Empty days are not shown.

## Reminders

- By default, a bubble slides into the top right corner of the main screen every 15 minutes, for about 7 seconds. The main screen is the one chosen in System Settings, wherever the user is working.
- It shows the current task and its checkbox. Ticking works as in the main list. A close button dismisses it. Clicking elsewhere on the bubble opens the main window.
- It never takes keyboard focus. Hovering keeps it visible.
- Once its task is ticked, a line below it names the next task, or says "All done" (see [next task](2026-12-26-next-task-line-design.md)). The bubble then closes after 3 seconds, even under the pointer. Undoing the tick cancels both.
- The interval restarts whenever the bubble is shown or the main window closes.
- It is skipped when the window is open, the list is empty, reminders are paused, the screen is locked, or there has been no input for 5 minutes.
- Interval choices: 5, 10, 15, 30 or 60 minutes, or off.
- A setting hides the task text, for people who share their screen. The bubble then shows a general message and no checkbox. Clicking it still opens the main window.

Accepted limitation: the bubble does not follow Focus modes and may be visible while sharing the screen. The user can pause it first, or hide the task text. Excluding the window from capture with `NSWindow.sharingType` was rejected: since macOS 15, apps that use ScreenCaptureKit can still capture it.

## Timer

A countdown for the current task, with optional Pomodoro breaks. Added on 2026-12-25.

### In the window

- A timer icon sits to the right of the current task and opens the timer page. While a timer is active, the time left replaces the icon, with a sun during a break.
- To start, the user types the minutes in a large field, from 1 to 180, or picks 5, 15, 25, 45 or 60. The placeholder is the last duration, 25 at first.
- A switch turns breaks on, with a length of 5, 10 or 15 minutes. Mendo remembers both. There is no long break.
- While the timer runs, the page shows the time left, a progress bar, Pause and Stop.

### When time is up

- A sound plays once, and a bubble in the style of the reminders stays until the user answers.
- After a focus period it offers Done, Restart, 2, 5, 10 or 15 more minutes, and Start break if breaks are on. After a break it offers Start focus and the same extra time.
- Nothing starts by itself. The close button stops everything.
- While the window is open there is no bubble, because the two would overlap. The current task shows "Time's up", the timer page offers the same choices, and the bubble appears if the window closes without an answer.
- The bubble appears even when reminders are paused, because the user started the timer. If task text is hidden, it leaves out the task and Done.

### Rules

- The timer belongs to the current task, whichever that is. After a reorder it continues for the new one.
- Finishing or deleting the current task stops the timer, once the 1-second delay has passed. A break that is offered or in progress is kept.
- The timer counts to a point in time, so it continues while the Mac sleeps. If it ends then, the bubble appears on waking.
- The day change stops it. It is not saved, so quitting Mendo also stops it.
- Reminders continue during focus and show the time left. There are none during a break or while the end waits for an answer, and the interval restarts afterwards.

## Menu bar and settings

- The menu bar icon shows the number of open tasks inside the logo, or the empty logo at zero. Above 99, the number goes next to the icon.
- While a timer is active, the time left shows next to the icon, and the inside of the logo shows the state instead of the number: clock hands for focus, bars for paused, a sun for a break, and a filled square when time is up.
- Right-clicking the icon offers: Pause or Resume Timer and Stop Timer while one is active, Pause reminders for 1 hour (or Resume reminders), Settings, Quit.
- Settings contains only:
  - Global shortcut, ⌃⌥M by default, using the key that types M on the current keyboard layout
  - Reminder interval, 15 minutes by default
  - Hide task text in reminders, off by default, with a note that explains why it exists
  - Launch at login, on by default
  - Backup folder, off by default
  - Update automatically, on by default, with the version (see [automatic updates](2026-12-25-automatic-updates-design.md))
- There is no Dock icon.

## Architecture

Native Swift app for macOS 14 or later: SwiftUI views inside AppKit panels. `MenuBarExtra` was rejected because it gives poor control over opening from a shortcut and closing.

| Unit | Responsibility | Depends on |
|---|---|---|
| `MendoCore` (local Swift package) | Tasks, ordering, history, day change, timer, reminder decisions. No interface code. The current time is passed in, so rules can be tested. | Foundation |
| Task store (in `MendoCore`) | Loads and saves the JSON file | Foundation |
| App controller | Connects the rules to timers, wake events and windows | `MendoCore` |
| Menu bar item and panels | Icon, count, main window, reminder bubble | AppKit |
| Views | List, history, bubble, settings | SwiftUI |

The external dependencies are [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), for the global shortcut and the control that changes it, and [Sparkle](https://sparkle-project.org), for updates.

### Data

Tasks are stored in `~/Library/Application Support/Mendo/tasks.json`:

- the current day
- an ordered list of open tasks: id, text, creation date
- history entries: id, text, creation date, day, and state (finished or unfinished)

Settings are stored in UserDefaults. Every change is saved at once with an atomic write, so a crash cannot leave a half-written file. Tasks never leave the Mac, unless the user chooses a synced backup folder.

### Backups

- The user chooses a folder in Settings. The picker opens in iCloud Drive.
- Every change also saves a copy there, in the same format as the task file: `Mendo 2026-12-24.json`, one per day. The latest 30 are kept.
- The task file itself stays local, so Mendo never waits for iCloud and a sync conflict cannot damage it.
- Mendo only replaces or deletes files named like its own backups.
- When the task file is missing or unreadable at launch, today's backup is first renamed `Mendo 2026-12-24 kept <timestamp>.json`, so the empty list cannot replace it. Mendo never deletes these.
- Restoring is manual: quit Mendo and copy a backup over `tasks.json`.

### Errors

- **Unreadable file:** Mendo renames it with a timestamp, starts with an empty list, and shows a message naming the saved copy.
- **Failed save:** the change stays in memory, the window shows a message, and Mendo tries again at the next change.
- **Failed backup:** Settings shows a message, and Mendo tries again at the next change. The task file is not affected.
- **Shortcut unavailable:** the icon still opens Mendo, and the shortcut can be changed in Settings.

### Logging

Unified logging covers launch, load and save, day changes, task actions, timer actions, shown or skipped reminders with the reason, and errors. Logs contain ids and counts, never task text.

## Testing

Automated tests on `MendoCore`:

- add, edit, reorder, tick, cancel a tick, delete, restore
- day change: before and after 4:00 am, after several days away, across a daylight saving change
- reminders: each reason to skip, and interval restarts
- timer: countdown, pause, extra time, breaks, end of the task, typed durations
- storage: save and reload, missing file, unreadable file
- backups: one file per day, old ones deleted, other files untouched, a kept backup never replaced, missing folder

Checked by hand in the running app: floating over full-screen apps, focus, dragging by the handle, clicking to edit, light and dark mode, accent color changes, and multiple displays.

## Out of scope for v1

Sync, accounts, projects, due dates, tags, multiple lists, history search, Focus integration, and signed public releases.
