# Automatic updates: design spec

Date: 2026-12-25
Status: built, first released in 0.5.0
Linear: CLE-359

## Purpose

Today, updating Mendo means downloading the `.dmg`, replacing the app and clicking **Open Anyway** again. Mendo should update itself, without interrupting the user, and let them turn that off.

## What the user sees

Settings gets an "Updates" section:

- **Update automatically**, a toggle, on by default.
- The current version, next to a **Check Now** button.
- A note: "Mendo connects to GitHub to look for updates. It sends nothing about your tasks."

| Toggle | Behavior |
|---|---|
| On | Mendo checks once a day, downloads in the background and installs when it is not in use. No window appears. |
| Off | Mendo never goes online by itself. **Check Now** still works. |

**Check Now** uses Sparkle's standard windows: up to date, update available with its release notes, or an error.

### When an update installs

Installing restarts Mendo, so it waits until nothing would be lost or interrupted. All of these must be true:

- the main window and Settings are closed
- no timer or break is active, because the timer is not saved
- reminders are not paused, because the pause is not saved
- no reminder is on screen
- no tick is waiting for its 1-second delay

This is checked every 15 seconds, by the check that already runs. If the user quits Mendo first, the update installs then.

## Approach

[Sparkle](https://sparkle-project.org) 2, as a Swift package. Rejected:

- **Checking GitHub and showing a link:** still a manual download, and **Open Anyway** each time.
- **Homebrew cask:** only reaches Homebrew users, and gives no toggle.

### Units

| Unit | Responsibility | Depends on |
|---|---|---|
| `UpdatePolicy` (in `MendoCore`) | Decides whether an update may install now, and gives the reason if not | Foundation |
| `UpdateController` (in the app) | Starts Sparkle, holds a downloaded update until `UpdatePolicy` allows it, and exposes the toggle and **Check Now** | Sparkle, `UpdatePolicy` |
| `SettingsView` | The "Updates" section | `UpdateController` |
| `release.sh` | Signs the update and creates the feed | Sparkle's command-line tools |

The toggle sets both of Sparkle's settings, checking and downloading. Sparkle saves them itself, so Mendo keeps no copy in `Preferences`.

### Builds that must not update

The feed address is a build setting, empty in the project and set only by `release.sh`. Without an address, `UpdateController` does not start Sparkle and Settings shows only the version. Copies made with `install.sh`, `run.sh` or Xcode are therefore never replaced by a public release.

## Publishing

Everything is hosted on GitHub Releases. Each release has two files:

- `Mendo-<version>.dmg`, the same file for new users and for updates
- `appcast.xml`, the feed, which Mendo reads from `https://github.com/clemmbn/mendo/releases/latest/download/appcast.xml`

`release.sh` also:

- signs Sparkle's helper programs inside the app, from the inside out, then the app
- stops if the build number is not higher than that of the published feed, because Sparkle compares build numbers, not versions
- adds `appcast.xml` to the publish command it prints

## Security

- **Signing key:** an EdDSA key signs the update and the feed. The private key stays in the maintainer's Keychain with a backup elsewhere, and is never committed. The public key is in the app.
- **No recovery if the key is lost:** an ad hoc app has no Developer ID to fall back on, so users would have to update by hand once.
- **Strict checks:** Mendo requires a signed feed made for its own bundle identifier, and checks an update before opening it.
- **Library validation is off:** macOS otherwise refuses to load Sparkle in an app signed ad hoc. The rest of the hardened runtime stays on.
- **Privacy:** Sparkle's system profile stays off. GitHub sees the IP address and the Mendo version, as for any download.

## Errors

- **Offline or GitHub unavailable:** logged, no message, and tried again at the next check. **Check Now** shows the error.
- **Invalid signature:** the update is refused, and the current version keeps running.
- **Failed installation:** the current version stays in place.

## Logging

A new `update` category covers starting or not starting Sparkle and why, each check with its outcome, downloads, waiting with the reason (only when it changes), installing, changes to the toggle, and errors.

## Documentation

- README and release notes: replace "no network access" with "only connects to GitHub, to look for updates", and say how to turn it off.
- README: **Open Anyway** is needed only for the first installation.
- README, "Develop": where the key is and how to back it up.
- Release notes for the first version with this feature: people on earlier versions update by hand one last time.

## Testing

Automated, on `UpdatePolicy`: each reason to wait, and installing when there is none.

By hand, before building the feature: done on 2026-12-25, see below.

By hand, before the first release, with Mendo itself: done on 2026-12-26, see below.

- an update of a copy downloaded from GitHub and opened with **Open Anyway**
- launch at login after an update, by logging out and back in

### Results of the first test

Two throwaway apps, signed ad hoc with the hardened runtime like Mendo, updated themselves in `/Applications` from a local feed, with Sparkle 2.11.1 on macOS 27.2.1.

| Check | Result |
|---|---|
| Update and restart, twice in a row | Works. The app is back in about a second. |
| "Can't verify" message | None. The new version has no quarantine flag. |
| Permission prompt | None seen in the recorded windows during a first update. |
| Keyboard focus | Stays in the app being used. |
| Login item | Still reported as enabled after each update. A real login was not tested. |
| Download changed by one byte | Refused, current version kept. |
| Feed signed with another key | Refused, current version kept. |
| Library validation left on | The app does not start: macOS refuses to load Sparkle. |

Not covered: the test apps were copied into place, so they never had the quarantine flag of a real download. The second test covers it.

### Results of the second test

Mendo itself, on 2026-12-26: 0.5.0 (build 5) downloaded in a browser from a GitHub prerelease, then updated to 0.5.1 (build 6) from a feed in the same prerelease.

| Check | Result |
|---|---|
| Download opened with **Open Anyway** | Works. The update was found, downloaded and verified within 2 seconds of the start. |
| Timer running or window open | The update waits, and the log gives the reason. |
| Timer stopped and windows closed | Mendo restarts by itself as 0.5.1, within a second of the decision. |
| Installed app | Same files as the published 0.5.1, valid signature, no quarantine flag. |
| Tasks | All kept. |
| Log out and back in | Mendo opens by itself, still 0.5.1. |

Sparkle logged two messages that had no effect here: a "stale" bookmark for the download, and a warning that alerts from a background app can go unnoticed. The second would matter only if an update could not install silently.

Not covered: **Restart to Update** with a real update, and the message **Check Now** shows when a check fails.

## Out of scope

Notarization, beta versions, partial (delta) updates, and going back to an earlier version.
