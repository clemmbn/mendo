# Next task in the reminder: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** After ticking a task in the reminder, the bubble names the next one, so the user does not have to open the list.

**Architecture:** `BubbleView` shows one more line while its task is ticked, in place of the timer row. It reports its height, and `ReminderController` passes it to `BubblePresenter.resize(to:)`, as the end-of-timer bubble already does. The next task is `AppModel.currentTask`, which already skips ticked tasks.

**Tech stack:** Swift, SwiftUI in AppKit panels, macOS 14 or later.

**Spec:** [2026-12-26-next-task-line-design.md](../specs/2026-12-26-next-task-line-design.md). **Linear:** CLE-360.

> **Changed while building it (2026-12-26):** the line is larger, and both bubbles now animate their height. The diffs in Task 1 are the first version: the spec and the code are up to date. Task 2 was run on an isolated copy of the app, with its own tasks and settings, because the tools could not control the installed one.

## Before starting

- Create a Linear issue in the Mendo project, "Show the next task after ticking in the reminder", and put its number in the spec's `Linear:` line.
- Ask before each commit. The commit steps give the message to propose.
- `./scripts/check.sh` runs the tests, the build and the linter at the same time.
- The code below was built, tested and linted in a throwaway copy. It has not been seen running: Task 2 covers that.

## Why there is no automated test

`MendoCore` holds the tested rules, and none of them change. The new code is a view and its wiring in the app, which has no test target. Adding one for a single line of text is not worth it, so Task 2 checks the behavior by hand.

## Files

| File | Change |
|---|---|
| `Mendo/Views/BubbleView.swift` | The line, and reporting the height |
| `Mendo/ReminderController.swift` | Resizing the bubble, and logging which line was shown |
| `README.md`, first design spec | Documentation |

---

### Task 1: Show the next task

**Files:** modify `Mendo/Views/BubbleView.swift` and `Mendo/ReminderController.swift`. They change together, because the view's parameters change.

- [ ] **Change the view**

`BubbleView` loses its `timer` parameter. It was there to keep the bubble's height fixed, which is no longer needed.

````diff
--- a/Mendo/Views/BubbleView.swift
+++ b/Mendo/Views/BubbleView.swift
@@ -1,6 +1,7 @@
 // BubbleView.swift
 // Purpose: the reminder bubble's content: the current task, its checkbox, the time left if a timer is
-// active, and a close button. Or, if the user hides task text, a general message instead of the task.
+// active, and a close button. Once the task is ticked, what comes next. Or, if the user hides task
+// text, a general message instead of the task.
 // Also holds the parts shared with the end-of-timer bubble.
 import MendoCore
 import SwiftUI
@@ -11,16 +12,15 @@
     let task: TaskItem
     /// Leaves out the task's text, for people who share their screen. Hiding the window from screen
     /// sharing instead (`NSWindow.sharingType`) is not reliable since macOS 15, so the text must not
-    /// be drawn at all. Fixed when the bubble appears, because the panel is sized for its content.
+    /// be drawn at all. Fixed when the bubble appears, so a change in Settings waits for the next one.
     let hidesText: Bool
-    /// The timer when the bubble appeared, if any. Decides whether its row is there, for the same
-    /// reason. The row then follows the model, for example when the timer is paused.
-    let timer: FocusTimer?
     let onOpen: () -> Void
     let onDismiss: () -> Void
     let onHover: (Bool) -> Void
     /// Called when the task is ticked, or the tick undone.
     let onTick: (Bool) -> Void
+    /// Reports the content's height, which changes when the task is ticked or the timer stops.
+    let onHeightChange: (CGFloat) -> Void
 
     var body: some View {
         VStack(alignment: .leading, spacing: 6) {
@@ -32,9 +32,16 @@
             } else {
                 BubbleTask(model: model, task: task)
             }
-            if let timer { timerRow(model.timer ?? timer) }
+            // In place of the timer, which stops with its task. If the tick is undone in time, the
+            // timer is still running and its row comes back.
+            if model.isTicked(task.id), !hidesText {
+                NextTaskLine(next: model.currentTask)
+            } else if let timer = model.timer {
+                timerRow(timer)
+            }
         }
         .bubbleLayout()
+        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }, action: onHeightChange)
         .onTapGesture(perform: onOpen)
         .onHover(perform: onHover)
         .onChange(of: model.isTicked(task.id)) { _, isTicked in onTick(isTicked) }
@@ -54,8 +61,6 @@
         .padding(.leading, hidesText ? 3 : BubbleTask.textInset)
         .padding(.trailing, 6)
         .padding(.top, 4)
-        // The timer was stopped while the bubble was visible.
-        .opacity(model.timer == nil ? 0 : 1)
     }
 }
 
@@ -112,6 +117,21 @@
     }
 }
 
+/// What comes after a ticked task, in a bubble. Only text: a checkbox here would invite the user to
+/// tick a task they have not started.
+private struct NextTaskLine: View {
+    /// The task that is now the current one, or nil if none is left.
+    let next: TaskItem?
+
+    var body: some View {
+        Text(next.map { "Next: \($0.text)" } ?? "All done")
+            .font(.system(size: 12))
+            .foregroundStyle(.secondary)
+            .lineLimit(1)
+            .padding(.leading, BubbleTask.textInset)
+    }
+}
+
 /// A message in place of the task, in the same size.
 struct BubbleTitle: View {
     let text: String
````

- [ ] **Connect it in the controller**

````diff
--- a/Mendo/ReminderController.swift
+++ b/Mendo/ReminderController.swift
@@ -97,7 +97,7 @@
         }
         let hidesText = Preferences.hidesReminderText
         let view = BubbleView(
-            model: model, task: task, hidesText: hidesText, timer: model.timer,
+            model: model, task: task, hidesText: hidesText,
             onOpen: { [weak self] in
                 self?.hide()
                 self?.onOpen()
@@ -111,14 +111,26 @@
             },
             onTick: { [weak self] isTicked in
                 self?.isTicked = isTicked
+                // Without the task's text there is no line, see `BubbleView`.
+                if isTicked, !hidesText { self?.logNextTask() }
                 self?.scheduleHide()
-            })
+            },
+            onHeightChange: { [weak self] in self?.bubble.resize(to: $0) })
         isHovered = false
         isTicked = false
         bubble.show(view, on: screen)
         lastReset = Date()
         scheduleHide()
         Log.reminder.info("Shown for \(task.id, privacy: .public), text hidden: \(hidesText)")
+    }
+
+    /// Logs what the bubble says comes next, without the task's text.
+    private func logNextTask() {
+        guard let next = model.currentTask else {
+            Log.reminder.info("Ticked, showing all done")
+            return
+        }
+        Log.reminder.info("Ticked, showing next \(next.id, privacy: .public)")
     }
 
     /// Hides the bubble after the display time, replacing any earlier schedule. The pointer keeps an
````

- [ ] **Run the checks**

Run: `./scripts/check.sh`
Expected: `core_tests`, `app_build` and `lint` all say `ok`.

- [ ] **Commit** (ask first)

````bash
git add Mendo/Views/BubbleView.swift Mendo/ReminderController.swift
git commit -m "feat: show the next task after ticking in the reminder" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 2: Check it in the running app

The debug copy uses the same tasks and settings as the installed app, so save them first. If a backup folder is set, today's backup will also contain the test tasks until the next change after restoring.

- [ ] **Quit Mendo and save its data**

````bash
./scripts/quit.sh
mkdir build/before-test
cp ~/Library/"Application Support"/Mendo/tasks.json build/before-test/
defaults export dev.mendo.Mendo build/before-test/settings.plist
````

`mkdir` fails if the folder exists. In that case, stop: it may hold the real tasks from an earlier test.

- [ ] **Show reminders every minute**, which Settings does not offer

````bash
defaults write dev.mendo.Mendo reminderMinutes -int 1
./scripts/run.sh
````

- [ ] **Watch the logs** in another terminal

````bash
log stream --predicate 'subsystem == "dev.mendo" AND category == "reminder"' --level debug
````

A reminder appears between 60 and 80 seconds after the window closes or the last reminder appeared, as long as the keyboard or mouse is in use.

- [ ] **Check each case**

| Do this | Expect |
|---|---|
| Tick with several tasks left | "Next: " and the next task at once. The bubble grows downward, its top edge stays in place, and it closes after 3 seconds. The log says `Ticked, showing next` and an id, without any text. |
| Tick the last task | "All done". The log says `Ticked, showing all done`. |
| Tick, then undo within 1 second | The line goes, the bubble shrinks and stays open. |
| Tick, then undo after 2 seconds | Same, and the task is now at the bottom of the list. |
| Next task with 200 characters | One line, cut with "…". |
| Tick and leave the pointer on the bubble | It still closes after 3 seconds. |
| Click the "Next" line | The main window opens. |
| Timer running, then tick | The line replaces the time left. |
| Timer paused, tick, undo within 1 second | The line replaces the time left, then the row comes back with its pause icon. |
| Stop the timer from the menu bar while the reminder is visible | The row leaves and the bubble shrinks, without an empty space. |
| Tick while the bubble is sliding in (0.35 seconds) | It ends 16 points from the top right corner, with the whole line visible. |
| Turn on "Hide task text" in Settings | A general message, no checkbox and no line. |
| Light mode, then dark mode | The line is readable in both. |

If a case fails, stop and find the cause before changing anything. The sliding case is the least certain: `resize(to:)` changes the frame while an animation is still moving it. A fix there would go in `BubblePresenter`, which the end-of-timer bubble also uses, so agree on it first.

- [ ] **Restore the data**

````bash
./scripts/quit.sh
cp build/before-test/tasks.json ~/Library/"Application Support"/Mendo/tasks.json
defaults delete dev.mendo.Mendo
defaults import dev.mendo.Mendo build/before-test/settings.plist
open /Applications/Mendo.app
````

The settings are deleted first because importing may not remove those added during the test, such as the 1-minute interval.

Check that the real tasks are back. Only then delete `build/before-test`.

---

### Task 3: Document it

**Files:** modify `README.md`, `docs/superpowers/specs/2026-12-23-mendo-design.md` and `docs/superpowers/specs/2026-12-26-next-task-line-design.md`

- [ ] **Update the README and the first design spec**

````diff
--- a/README.md
+++ b/README.md
@@ -13,7 +13,7 @@
 
 - **One current task.** The top task stands out from the rest. Drag the six dots to reorder.
 - **Always one shortcut away.** Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd> in any app, even in full screen. Click anywhere else to close it.
-- **Gentle reminders.** Your current task slides into the corner of your main screen every 15 minutes. Change how often, or turn it off. If you share your screen, you can hide the task's text.
+- **Gentle reminders.** Your current task slides into the corner of your main screen every 15 minutes. Tick it there to see the next one. Change how often, or turn it off. If you share your screen, you can hide the task's text.
 - **A Pomodoro timer for your current task.** Pick how long to focus, with or without breaks. The time left shows in the menu bar. [See how it works](#focus-with-the-timer).
 - **A clean start every day.** At 4:00 am, unfinished tasks move to the history. Uncheck one to bring it back.
 - **Backups where you want them.** Choose a folder in Settings, such as iCloud Drive. Mendo keeps one copy per day, for 30 days.
--- a/docs/superpowers/specs/2026-12-23-mendo-design.md
+++ b/docs/superpowers/specs/2026-12-23-mendo-design.md
@@ -68,7 +68,7 @@
 - By default, a bubble slides into the top right corner of the main screen every 15 minutes, for about 7 seconds. The main screen is the one chosen in System Settings, wherever the user is working.
 - It shows the current task and its checkbox. Ticking works as in the main list. A close button dismisses it. Clicking elsewhere on the bubble opens the main window.
 - It never takes keyboard focus. Hovering keeps it visible.
-- Once its task is ticked, it closes after 3 seconds, even under the pointer. Undoing the tick cancels that.
+- Once its task is ticked, a line below it names the next task, or says "All done" (see [next task](2026-12-26-next-task-line-design.md)). The bubble then closes after 3 seconds, even under the pointer. Undoing the tick cancels both.
 - The interval restarts whenever the bubble is shown or the main window closes.
 - It is skipped when the window is open, the list is empty, reminders are paused, the screen is locked, or there has been no input for 5 minutes.
 - Interval choices: 5, 10, 15, 30 or 60 minutes, or off.
````

- [ ] **Mark the feature as built:** in `docs/superpowers/specs/2026-12-26-next-task-line-design.md`, change `Status: approved, not built` to `Status: built, not released`.

- [ ] **Commit** (ask first)

````bash
git add README.md docs/superpowers/specs
git commit -m "docs: describe the next task line" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

- [ ] **Update the Linear issue** with the result of Task 2, and mark it as done.

## At the next release

`docs/release-notes.md` still describes 0.5.0, so it changes with the version number, not here. Add this line then:

> - **See what's next without opening the list.** When you tick a task in the reminder, it now shows the next one.
