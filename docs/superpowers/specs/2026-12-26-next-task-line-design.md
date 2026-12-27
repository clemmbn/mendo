# Next task in the reminder: design spec

Date: 2026-12-26
Status: built, first released in 0.6.0
Linear: CLE-360

## Purpose

After ticking a task in the reminder, the user has to open the list to see what comes next. The bubble should tell them.

This comes from a user on Reddit: "When I tick something off I'd like the next item to pop up for a second, so I don't have to open the list."

Mendo still shows one task at a time: the next one appears only once the current one is ticked.

## What the user sees

Before the tick, the reminder is the same as today. Once its task is ticked, a line appears below it:

```
Current task                 ✕
☑ Send the invoice              (struck through)
  Next: Call the bank
```

| Situation | Line |
|---|---|
| Another task is open | "Next: " and its text |
| No task is left | "All done" |
| The tick is undone | The line disappears |
| Task text is hidden in Settings | Never shown, because that bubble has no checkbox |

- The line appears at the moment of the tick, without waiting for the 1-second delay.
- It is a little smaller than the task (15 points instead of 17) and starts where the task's text starts. "Next:" is in the secondary color, the task itself in the primary one.
- It stays on one line. Long text is cut with "…".
- It has no checkbox. Clicking it opens the main window, like the rest of the bubble.
- The bubble grows downward to make room, over about a third of a second, while the line fades in and comes down from the task. Undoing the tick plays this backward. The top edge does not move.
- It still closes 3 seconds after the tick, even under the pointer.
- There is no new setting.

### With a timer

The line takes the place of the row that shows the time left. That row has no more use: finishing the task stops its timer after the 1-second delay. If the tick is undone within that second, the timer is still running and the row comes back.

A reminder never has to choose between the next task and a break. Reminders are silent during breaks and while the end of the timer waits for an answer, and the end-of-timer bubble replaces any reminder on screen.

## Approach

Add the line to the existing bubble. Rejected:

- **Replacing the ticked task with the next one:** removes the chance to undo, and a quick second click could tick the wrong task.
- **A second bubble for the next task:** one more thing appearing on screen, for the same information.

### Changes

| Unit | Change |
|---|---|
| `BubbleView` | Shows the line when its task is ticked, otherwise the timer row if a timer is active. |
| `bubbleLayout` | Reports the bubble's height on every frame while it animates, as the main window does. The end-of-timer bubble uses it too, so it now shrinks smoothly. |
| `HeightReporter` | Moves from `MainView` to `Components`, to be shared. |
| `ReminderController` | Passes the height to `BubblePresenter.resize(to:)`, as `TimerController` already does. Logs which line was shown. |
| `BubblePresenter` | `resize(to:)` replaces the slide if it is still running. The slide would otherwise end by putting the first height back. |

`AppModel.currentTask` already skips ticked tasks, so it is the next task as soon as the tick happens. `MendoCore` and `AppModel` do not change.

The bubble was sized once, when it appeared, so the timer row turned invisible instead of leaving when the timer stopped. As the bubble now follows its content, the row can simply be removed. The comments that explain the fixed size need updating too.

## Accepted limitations

- Undoing after the 1-second delay puts the task at the bottom of the list, as it does today. The task named by the line is then the current one, although the bubble shows the restored task again.
- If a reminder is on screen at the 4:00 am day change, its task leaves the list and already looks ticked. It would now also say "All done". This lasts 3 seconds at most.

## Logging

In the existing `reminder` category: whether the line showed a next task or "All done", with the next task's id. Never its text.

## Documentation

- [Main design spec](2026-12-23-mendo-design.md), "Reminders": describe the line.
- README, "Gentle reminders": mention that ticking shows the next task.
- Release notes of the version that includes it.

## Testing

No new automated tests: the rules in `MendoCore` do not change, and the app's views have no tests. `./scripts/check.sh` must still pass.

By hand, in the running app:

- tick with several tasks left, then with only one
- undo within 1 second, and after it
- next task with a very long text
- tick with the pointer staying on the bubble: it closes after 3 seconds
- click the line: the main window opens
- timer running, then paused: the line replaces the row, and undoing within 1 second brings it back
- stop the timer from the menu bar while the reminder is visible: the row leaves and the bubble shrinks
- tick while the bubble is still sliding in: it ends in the right place, at the right size
- task text hidden: nothing changes
- light and dark mode

## Out of scope

- A shortcut to finish the current task from any app
- The next task in the end-of-timer bubble
- More than one upcoming task
- A bubble after ticking in the main window, where the next task is already visible
