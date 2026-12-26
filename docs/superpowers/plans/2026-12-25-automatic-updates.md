# Automatic updates implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mendo updates itself from GitHub Releases when it is not in use, with a toggle in Settings.

**Architecture:** Sparkle downloads and installs. `UpdatePolicy`, in `MendoCore`, decides when a restart is harmless. `UpdateController`, in the app, connects the two and gives Settings its controls. Only builds made by `release.sh` have a feed address, so no other build updates itself.

**Tech stack:** Swift, SwiftUI in AppKit, Swift Testing, Sparkle 2.11.1, bash.

**Spec:** [2026-12-25-automatic-updates-design.md](../specs/2026-12-25-automatic-updates-design.md). **Linear:** CLE-359.

## Before starting

- Ask before each commit. The commit steps give the message to propose.
- Never commit the private signing key, and never print it.
- `./scripts/check.sh` runs the tests, the build and the linter. Run it with a timeout of 5 minutes: the first run downloads Sparkle.
- The code below was built, linted and tested in a disposable clone, and `release.sh` ran there with a throwaway key. What was not tried is Mendo itself updating: Task 7 covers it.

## Choices the spec leaves open

- **Update already downloaded when the toggle is turned off:** Mendo no longer restarts for it, but Sparkle still installs it when Mendo quits.
- **Button while an update waits:** Sparkle ignores new checks then, so **Check Now** becomes **Restart to Update** and installs right away.

## Files

| File | Change |
|---|---|
| `Packages/MendoCore/Sources/MendoCore/UpdatePolicy.swift` | New: when an update may install |
| `Packages/MendoCore/Tests/MendoCoreTests/UpdatePolicyTests.swift` | New: its tests |
| `Packages/MendoCore/Sources/MendoCore/Log.swift` | `update` category |
| `Config/Info.plist` | New: Sparkle's settings and the public key |
| `Config/Mendo.entitlements` | New: allows loading Sparkle |
| `Mendo.xcodeproj` | Sparkle package and the two files above |
| `Mendo/UpdateController.swift` | New: runs Sparkle |
| `Mendo/ReminderController.swift` | Tells whether the reminder is visible |
| `Mendo/MendoApp.swift` | Starts and calls `UpdateController` |
| `Mendo/Views/SettingsView.swift` | "Updates" section |
| `scripts/release.sh` | Signs Sparkle, checks the build number, creates the feed |
| `README.md`, `docs/release-notes.md`, first design spec | Documentation |

---

### Task 1: When an update may install

**Files:** create `Packages/MendoCore/Sources/MendoCore/UpdatePolicy.swift` and `Packages/MendoCore/Tests/MendoCoreTests/UpdatePolicyTests.swift`, modify `Packages/MendoCore/Sources/MendoCore/Log.swift`

- [ ] **Write the failing tests** in `Packages/MendoCore/Tests/MendoCoreTests/UpdatePolicyTests.swift`

````swift
// UpdatePolicyTests.swift
// Purpose: check when a downloaded update installs, and each reason for it to wait.
import Testing

@testable import MendoCore

@Suite struct UpdatePolicyTests {
    /// A situation where nothing prevents the update.
    var idle: UpdatePolicy.Context {
        .init(
            isAutomatic: true, isWindowOpen: false, isSettingsOpen: false, hasTimer: false,
            areRemindersPaused: false, isReminderVisible: false, hasPendingTicks: false)
    }

    @Test func installsWhenMendoIsNotInUse() {
        #expect(UpdatePolicy.decide(idle) == .install)
    }

    @Test func waitsForEachReason() {
        /// Changes one input and returns the decision.
        func decision(_ change: (inout UpdatePolicy.Context) -> Void) -> UpdatePolicy.Decision {
            var context = idle
            change(&context)
            return UpdatePolicy.decide(context)
        }
        #expect(decision { $0.isAutomatic = false } == .turnedOff)
        #expect(decision { $0.isWindowOpen = true } == .windowOpen)
        #expect(decision { $0.isSettingsOpen = true } == .settingsOpen)
        #expect(decision { $0.hasTimer = true } == .timer)
        #expect(decision { $0.areRemindersPaused = true } == .remindersPaused)
        #expect(decision { $0.isReminderVisible = true } == .reminderVisible)
        #expect(decision { $0.hasPendingTicks = true } == .tickPending)
    }
}
````

- [ ] **Check that they fail**

Run: `swift test --package-path Packages/MendoCore --filter UpdatePolicyTests`
Expected: the build fails with "cannot find 'UpdatePolicy' in scope".

- [ ] **Write `Packages/MendoCore/Sources/MendoCore/UpdatePolicy.swift`**

````swift
// UpdatePolicy.swift
// Purpose: decide whether a downloaded update may be installed now.
// Constraint: pure function of its inputs, so every reason to wait can be tested. Installing restarts
// Mendo, so it must never lose something that is not saved, or close something in use.
import Foundation

public enum UpdatePolicy {
    /// What the decision depends on.
    public struct Context: Sendable {
        /// Whether "Update automatically" is on.
        public var isAutomatic: Bool
        public var isWindowOpen: Bool
        public var isSettingsOpen: Bool
        /// Whether a timer or break is active. It is not saved.
        public var hasTimer: Bool
        /// Whether the user paused reminders. The pause is not saved.
        public var areRemindersPaused: Bool
        public var isReminderVisible: Bool
        /// Whether a ticked task is still waiting to move to the history.
        public var hasPendingTicks: Bool

        public init(
            isAutomatic: Bool, isWindowOpen: Bool, isSettingsOpen: Bool, hasTimer: Bool,
            areRemindersPaused: Bool, isReminderVisible: Bool, hasPendingTicks: Bool
        ) {
            self.isAutomatic = isAutomatic
            self.isWindowOpen = isWindowOpen
            self.isSettingsOpen = isSettingsOpen
            self.hasTimer = hasTimer
            self.areRemindersPaused = areRemindersPaused
            self.isReminderVisible = isReminderVisible
            self.hasPendingTicks = hasPendingTicks
        }
    }

    /// The outcome, with the reason when the update waits. Raw values are used in logs.
    public enum Decision: String, Sendable {
        case install, turnedOff, windowOpen, settingsOpen, timer, remindersPaused, reminderVisible
        case tickPending
    }

    /// Decides whether to install now.
    /// - Parameter context: the current situation.
    /// - Returns: `.install`, or the first reason to wait.
    public static func decide(_ context: Context) -> Decision {
        // The user may turn updates off after one was downloaded.
        guard context.isAutomatic else { return .turnedOff }
        if context.isWindowOpen { return .windowOpen }
        if context.isSettingsOpen { return .settingsOpen }
        if context.hasTimer { return .timer }
        if context.areRemindersPaused { return .remindersPaused }
        if context.isReminderVisible { return .reminderVisible }
        if context.hasPendingTicks { return .tickPending }
        return .install
    }
}
````

- [ ] **Add the log category**

````diff
--- a/Packages/MendoCore/Sources/MendoCore/Log.swift
+++ b/Packages/MendoCore/Sources/MendoCore/Log.swift
@@ -12,4 +12,5 @@
     public static let storage = Logger(subsystem: subsystem, category: "storage")
     public static let reminder = Logger(subsystem: subsystem, category: "reminder")
     public static let timer = Logger(subsystem: subsystem, category: "timer")
+    public static let update = Logger(subsystem: subsystem, category: "update")
 }
````

- [ ] **Check that the tests pass**

Run: `swift test --package-path Packages/MendoCore --filter UpdatePolicyTests`
Expected: 2 tests pass.

- [ ] **Commit** (ask first)

````bash
git add Packages/MendoCore
git commit -m "feat: decide when an update may install" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 2: Add Sparkle to the project

**Files:** create `Config/Info.plist` and `Config/Mendo.entitlements`, modify `Mendo.xcodeproj/project.pbxproj`

Both new files are in `Config`, not `Mendo`: Xcode copies everything in `Mendo` into the app.

- [ ] **Create `Config/Info.plist`**. The public key is added in Task 3.

````xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<!-- Info.plist: the keys that Xcode cannot generate from build settings, all of them for Sparkle,
     which updates Mendo. Xcode adds the generated keys to these.
     SUFeedURL is empty unless release.sh sets it, which turns updates off in every other build. -->
<plist version="1.0">
<dict>
	<key>SUFeedURL</key>
	<string>$(MENDO_FEED_URL)</string>
	<key>SUEnableAutomaticChecks</key>
	<true/>
	<key>SUAutomaticallyUpdate</key>
	<true/>
	<key>SUVerifyUpdateBeforeExtraction</key>
	<true/>
	<key>SURequireSignedFeed</key>
	<true/>
	<key>SURequireFeedBundleIdentifier</key>
	<true/>
</dict>
</plist>
````

- [ ] **Create `Config/Mendo.entitlements`**

````xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<!-- Mendo.entitlements: lets Mendo load Sparkle. Library validation only accepts code signed by the
     same team, and an app signed ad hoc has no team, so macOS would refuse Sparkle and Mendo would
     not start. The rest of the hardened runtime stays on. -->
<plist version="1.0">
<dict>
	<key>com.apple.security.cs.disable-library-validation</key>
	<true/>
</dict>
</plist>
````

- [ ] **Edit the project file**, with Xcode closed

````diff
--- a/Mendo.xcodeproj/project.pbxproj
+++ b/Mendo.xcodeproj/project.pbxproj
@@ -9,6 +9,7 @@
 /* Begin PBXBuildFile section */
 		A10000000000000000000001 /* MendoCore in Frameworks */ = {isa = PBXBuildFile; productRef = A10000000000000000000020 /* MendoCore */; };
 		A10000000000000000000042 /* KeyboardShortcuts in Frameworks */ = {isa = PBXBuildFile; productRef = A10000000000000000000041 /* KeyboardShortcuts */; };
+		A10000000000000000000052 /* Sparkle in Frameworks */ = {isa = PBXBuildFile; productRef = A10000000000000000000051 /* Sparkle */; };
 /* End PBXBuildFile section */
 
 /* Begin PBXFileReference section */
@@ -31,6 +32,7 @@
 			files = (
 				A10000000000000000000001 /* MendoCore in Frameworks */,
 				A10000000000000000000042 /* KeyboardShortcuts in Frameworks */,
+				A10000000000000000000052 /* Sparkle in Frameworks */,
 			);
 			runOnlyForDeploymentPostprocessing = 0;
 		};
@@ -84,6 +86,7 @@
 			packageProductDependencies = (
 				A10000000000000000000020 /* MendoCore */,
 				A10000000000000000000041 /* KeyboardShortcuts */,
+				A10000000000000000000051 /* Sparkle */,
 			);
 			productName = Mendo;
 			productReference = A10000000000000000000002 /* Mendo.app */;
@@ -116,6 +119,7 @@
 			packageReferences = (
 				A10000000000000000000021 /* XCLocalSwiftPackageReference "Packages/MendoCore" */,
 				A10000000000000000000040 /* XCRemoteSwiftPackageReference "KeyboardShortcuts" */,
+				A10000000000000000000050 /* XCRemoteSwiftPackageReference "Sparkle" */,
 			);
 			preferredProjectObjectVersion = 77;
 			productRefGroup = A10000000000000000000006 /* Products */;
@@ -194,11 +198,13 @@
 			baseConfigurationReference = A10000000000000000000030 /* Signing.xcconfig */;
 			buildSettings = {
 				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
+				CODE_SIGN_ENTITLEMENTS = Config/Mendo.entitlements;
 				CODE_SIGN_STYLE = Automatic;
 				COMBINE_HIDPI_IMAGES = YES;
 				CURRENT_PROJECT_VERSION = 4;
 				ENABLE_HARDENED_RUNTIME = YES;
 				GENERATE_INFOPLIST_FILE = YES;
+				INFOPLIST_FILE = Config/Info.plist;
 				INFOPLIST_KEY_CFBundleDisplayName = Mendo;
 				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.productivity";
 				INFOPLIST_KEY_LSUIElement = YES;
@@ -208,6 +214,7 @@
 					"@executable_path/../Frameworks",
 				);
 				MARKETING_VERSION = 0.4.0;
+				MENDO_FEED_URL = "";
 				PRODUCT_BUNDLE_IDENTIFIER = dev.mendo.Mendo;
 				PRODUCT_NAME = "$(TARGET_NAME)";
 				SWIFT_VERSION = 5.0;
@@ -219,11 +226,13 @@
 			baseConfigurationReference = A10000000000000000000030 /* Signing.xcconfig */;
 			buildSettings = {
 				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
+				CODE_SIGN_ENTITLEMENTS = Config/Mendo.entitlements;
 				CODE_SIGN_STYLE = Automatic;
 				COMBINE_HIDPI_IMAGES = YES;
 				CURRENT_PROJECT_VERSION = 4;
 				ENABLE_HARDENED_RUNTIME = YES;
 				GENERATE_INFOPLIST_FILE = YES;
+				INFOPLIST_FILE = Config/Info.plist;
 				INFOPLIST_KEY_CFBundleDisplayName = Mendo;
 				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.productivity";
 				INFOPLIST_KEY_LSUIElement = YES;
@@ -233,6 +242,7 @@
 					"@executable_path/../Frameworks",
 				);
 				MARKETING_VERSION = 0.4.0;
+				MENDO_FEED_URL = "";
 				PRODUCT_BUNDLE_IDENTIFIER = dev.mendo.Mendo;
 				PRODUCT_NAME = "$(TARGET_NAME)";
 				SWIFT_VERSION = 5.0;
@@ -278,6 +288,14 @@
 				minimumVersion = 3.1.0;
 			};
 		};
+		A10000000000000000000050 /* XCRemoteSwiftPackageReference "Sparkle" */ = {
+			isa = XCRemoteSwiftPackageReference;
+			repositoryURL = "https://github.com/sparkle-project/Sparkle";
+			requirement = {
+				kind = upToNextMajorVersion;
+				minimumVersion = 2.11.1;
+			};
+		};
 /* End XCRemoteSwiftPackageReference section */
 
 /* Begin XCSwiftPackageProductDependency section */
@@ -286,6 +304,11 @@
 			package = A10000000000000000000040 /* XCRemoteSwiftPackageReference "KeyboardShortcuts" */;
 			productName = KeyboardShortcuts;
 		};
+		A10000000000000000000051 /* Sparkle */ = {
+			isa = XCSwiftPackageProductDependency;
+			package = A10000000000000000000050 /* XCRemoteSwiftPackageReference "Sparkle" */;
+			productName = Sparkle;
+		};
 		A10000000000000000000020 /* MendoCore */ = {
 			isa = XCSwiftPackageProductDependency;
 			package = A10000000000000000000021 /* XCLocalSwiftPackageReference "Packages/MendoCore" */;
````

- [ ] **Check the project and the build**

Run: `plutil -lint Mendo.xcodeproj/project.pbxproj && ./scripts/check.sh`
Expected: `OK`, then `ok` for the tests, the build and the linter. `Package.resolved` now also lists `sparkle` 2.11.1.

- [ ] **Check the built app**

````bash
APP=build/DerivedData/Build/Products/Debug/Mendo.app
ls "$APP/Contents/Frameworks"
plutil -extract SUFeedURL raw "$APP/Contents/Info.plist"
plutil -extract LSUIElement raw "$APP/Contents/Info.plist"
codesign -d --entitlements - "$APP" 2>/dev/null | grep disable-library-validation
````

Expected: `Sparkle.framework`, an empty line, `true`, and the entitlement. `LSUIElement` shows that the generated keys are still there.

- [ ] **Commit** (ask first)

````bash
git add Config Mendo.xcodeproj
git commit -m "build: add Sparkle for automatic updates" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 3: Signing key

**Files:** modify `Config/Info.plist`

The private key goes into the maintainer's Keychain, and macOS may ask for permission. **The maintainer runs the first two commands.** The account name `mendo` keeps it apart from keys of other apps.

- [ ] **Create the key**

````bash
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account mendo
````

- [ ] **Back it up:** export it, store the file in a password manager, then delete the file

````bash
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account mendo -x ~/Desktop/mendo-update-key.txt
````

- [ ] **Add the public key to the app**

````bash
export KEY="$(build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account mendo -p)"
perl -pi -e 'print "\t<key>SUPublicEDKey</key>\n\t<string>$ENV{KEY}</string>\n" if /SUEnableAutomaticChecks/' Config/Info.plist
plutil -lint Config/Info.plist && git diff Config/Info.plist
````

Expected: one new key, with a value of 44 characters ending in `=`. `plutil -insert` is not used because it would delete the comment at the top.

- [ ] **Check that no private key is in the repository**

Run: `git status --short`
Expected: only `Config/Info.plist`.

- [ ] **Commit** (ask first)

````bash
git add Config/Info.plist
git commit -m "build: add the public key that checks updates" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 4: Run Sparkle and install when idle

**Files:** create `Mendo/UpdateController.swift`, modify `Mendo/ReminderController.swift` and `Mendo/MendoApp.swift`

- [ ] **Create `Mendo/UpdateController.swift`**

````swift
// UpdateController.swift
// Purpose: keep Mendo up to date with Sparkle. Holds a downloaded update until UpdatePolicy allows the
// restart, and gives Settings its toggle and button.
// Constraints:
// - Only builds made by release.sh have a feed address. In any other, Sparkle never starts, so a
//   public release cannot replace a copy built from the code.
// - Sparkle saves the user's choice itself, so it is not in Preferences.
import Foundation
import MendoCore
import Observation
import Sparkle

@MainActor
@Observable
final class UpdateController: NSObject {
    /// Nil when this build does not update itself.
    @ObservationIgnored private var sparkle: SPUStandardUpdaterController?
    /// Restarts Mendo into the downloaded update. Nil when none is waiting.
    private var install: (() -> Void)?
    @ObservationIgnored private var lastDecision: UpdatePolicy.Decision?

    /// Whether Mendo looks for updates and installs them by itself.
    var isAutomatic = false {
        didSet {
            guard isAutomatic != oldValue, let updater = sparkle?.updater else { return }
            // Both: checking alone would open a window for each new version.
            updater.automaticallyChecksForUpdates = isAutomatic
            updater.automaticallyDownloadsUpdates = isAutomatic
            Log.update.info("Automatic: \(self.isAutomatic)")
        }
    }

    /// Whether this build can update itself.
    var isAvailable: Bool { sparkle != nil }
    /// Whether an update is downloaded and waits for a restart.
    var isReady: Bool { install != nil }

    /// The version shown to the user, for example "0.5.0".
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// Starts Sparkle if this build has a feed address. Call once, after launch.
    func start() {
        let feed = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String ?? ""
        guard !feed.isEmpty else {
            Log.update.info("Not started: this build has no feed address")
            return
        }
        let sparkle = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
        // Read before `sparkle` is set, so that `didSet` does not write the same value back.
        isAutomatic =
            sparkle.updater.automaticallyChecksForUpdates
            && sparkle.updater.automaticallyDownloadsUpdates
        self.sparkle = sparkle
        Log.update.info("Started, version \(Self.version, privacy: .public), automatic: \(self.isAutomatic)")
    }

    /// Looks for an update now and shows the result. If one is already downloaded, restarts into it.
    func checkNow() {
        // Sparkle ignores new checks while an update waits, so the button would do nothing.
        if let install {
            Log.update.info("Installing now, asked by the user")
            install()
            return
        }
        Log.update.info("Check asked by the user")
        sparkle?.checkForUpdates(nil)
    }

    /// Installs the waiting update, if any, when nothing prevents it. Called every few seconds.
    /// - Parameter context: what Mendo is doing now. Only read when an update is waiting.
    func installIfIdle(_ context: @autoclosure () -> UpdatePolicy.Context) {
        guard let install else { return }
        let decision = UpdatePolicy.decide(context())
        // Log changes only: this runs several times a minute.
        if decision != lastDecision {
            Log.update.info("Decision: \(decision.rawValue, privacy: .public)")
            lastDecision = decision
        }
        if decision == .install { install() }
    }
}

extension UpdateController: SPUUpdaterDelegate {
    /// Takes charge of a downloaded update instead of waiting for Mendo to quit, which can take weeks.
    /// Sparkle still installs it if Mendo quits first.
    /// - Returns: true, to tell Sparkle that Mendo will restart itself.
    func updater(
        _ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        Log.update.info("Build \(item.versionString, privacy: .public) is ready to install")
        lastDecision = nil
        install = immediateInstallHandler
        return true
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        Log.update.info("Found build \(item.versionString, privacy: .public)")
    }

    func updater(_ updater: SPUUpdater, didDownloadUpdate item: SUAppcastItem) {
        Log.update.info("Downloaded build \(item.versionString, privacy: .public)")
    }

    /// Logs how each check ended.
    func updater(
        _ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?
    ) {
        guard let error = error as NSError? else {
            Log.update.info("Check finished")
            return
        }
        // Sparkle reports "no update" as an error.
        guard error.domain != SUSparkleErrorDomain || error.code != Int(SUError.noUpdateError.rawValue)
        else {
            Log.update.info("Up to date")
            return
        }
        // Not the message: it can contain the path of the home folder.
        Log.update.error("Check failed: \(error.domain, privacy: .public) \(error.code)")
    }
}
````

- [ ] **Expose whether the reminder is visible**

````diff
--- a/Mendo/ReminderController.swift
+++ b/Mendo/ReminderController.swift
@@ -43,6 +43,9 @@
     /// first. `NSScreen.main` is something else: the screen that has the keyboard focus, so the
     /// bubble would move from one screen to another.
     static var screen: NSScreen? { NSScreen.screens.first }
+
+    /// Whether the bubble is on screen.
+    var isVisible: Bool { bubble.isVisible }
 
     var isPaused: Bool { pausedUntil.map { $0 > Date() } ?? false }
 
````

- [ ] **Start it, and call it from the regular check**

````diff
--- a/Mendo/MendoApp.swift
+++ b/Mendo/MendoApp.swift
@@ -24,6 +24,7 @@
 
     let model = AppModel(
         store: TaskStore(fileURL: TaskStore.standardFileURL), backups: BackupController())
+    let updates = UpdateController()
     private var settingsWindow: NSWindow?
     /// Kept alive to keep listening for the signal.
     private var quitSignal: DispatchSourceSignal?
@@ -70,6 +71,7 @@
         let shortcut = KeyboardShortcuts.getShortcut(for: .toggleMendo)
         Log.app.info("Shortcut key code \(shortcut?.carbonKeyCode ?? -1)")
         startChecks()
+        updates.start()
     }
 
     /// Turns the signal sent by `kill` and `pkill` into a normal quit. By default it ends the app at
@@ -119,12 +121,22 @@
         }
     }
 
-    /// Starts a new day if needed, then shows the reminder if it is due.
+    /// Starts a new day if needed, shows the reminder if it is due, and installs a waiting update.
     private func check() {
         model.startNewDayIfNeeded()
         // The timer has its own ticks. This catches up right after the Mac wakes.
         timerController.tick()
         reminders.check()
+        updates.installIfIdle(updateContext)
+    }
+
+    /// What Mendo is doing now, to decide whether a restart would lose or interrupt anything.
+    private var updateContext: UpdatePolicy.Context {
+        .init(
+            isAutomatic: updates.isAutomatic, isWindowOpen: mainPanel.isOpen,
+            isSettingsOpen: settingsWindow?.isVisible ?? false, hasTimer: model.timer != nil,
+            areRemindersPaused: reminders.isPaused, isReminderVisible: reminders.isVisible,
+            hasPendingTicks: model.pendingTicks.count > 0)
     }
 
     /// Keeps the menu bar and the end-of-timer bubble up to date with the model.
````

- [ ] **Run the checks**

Run: `./scripts/check.sh`
Expected: `ok` three times.

- [ ] **Commit** (ask first)

````bash
git add Mendo
git commit -m "feat: install updates when Mendo is not in use" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 5: Settings

**Files:** modify `Mendo/Views/SettingsView.swift` and `Mendo/MendoApp.swift`

- [ ] **Add the section**

````diff
--- a/Mendo/Views/SettingsView.swift
+++ b/Mendo/Views/SettingsView.swift
@@ -1,6 +1,6 @@
 // SettingsView.swift
 // Purpose: the settings: global shortcut, launch at login, reminder interval and privacy, backup
-// folder.
+// folder, updates.
 import AppKit
 import KeyboardShortcuts
 import MendoCore
@@ -8,6 +8,7 @@
 
 struct SettingsView: View {
     let model: AppModel
+    @Bindable var updates: UpdateController
     @AppStorage(Preferences.reminderMinutesKey) private var reminderMinutes =
         ReminderPolicy.defaultInterval
     @AppStorage(Preferences.hidesReminderTextKey) private var hidesReminderText = false
@@ -32,6 +33,14 @@
                 backupFolder
             } footer: {
                 backupNote
+            }
+            Section {
+                version
+            } footer: {
+                if updates.isAvailable {
+                    Text("Mendo connects to GitHub to look for updates. It sends nothing about your tasks.")
+                        .foregroundStyle(.secondary)
+                }
             }
         }
         .formStyle(.grouped)
@@ -60,6 +69,21 @@
             .onChange(of: hidesReminderText) { _, isOn in
                 Log.reminder.info("Hide task text: \(isOn)")
             }
+    }
+
+    /// The current version, and how it is updated. Copies built from the code only show the version.
+    @ViewBuilder private var version: some View {
+        if updates.isAvailable {
+            Toggle("Update automatically", isOn: $updates.isAutomatic)
+        }
+        LabeledContent("Version") {
+            HStack {
+                Text(UpdateController.version)
+                if updates.isAvailable {
+                    Button(updates.isReady ? "Restart to Update" : "Check Now", action: updates.checkNow)
+                }
+            }
+        }
     }
 
     /// The chosen folder, with buttons to change it or turn backups off.
````

- [ ] **Pass the controller to both places that show Settings**

````diff
--- a/Mendo/MendoApp.swift
+++ b/Mendo/MendoApp.swift
@@ -13,7 +13,7 @@
     var body: some Scene {
         // Also gives the app a standard main menu, without which copy, paste and undo
         // would not work in text fields.
-        Settings { SettingsView(model: appDelegate.model) }
+        Settings { SettingsView(model: appDelegate.model, updates: appDelegate.updates) }
     }
 }
 
@@ -184,7 +184,8 @@
     /// when the app has no Dock icon.
     private func openSettings() {
         if settingsWindow == nil {
-            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
+            let settings = SettingsView(model: model, updates: updates)
+            let window = NSWindow(contentViewController: NSHostingController(rootView: settings))
             window.title = "Mendo Settings"
             window.styleMask = [.titled, .closable]
             window.isReleasedWhenClosed = false
````

- [ ] **Run the checks**

Run: `./scripts/check.sh`
Expected: `ok` three times.

- [ ] **Look at a build without updates**

Run: `./scripts/run.sh`, then open Settings from the menu bar icon. This replaces the running Mendo with a debug copy that uses the same tasks.
Expected: the last section shows only "Version 0.4.0".

- [ ] **Look at a build with updates**

````bash
xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Debug \
    -destination "platform=macOS,arch=arm64" -derivedDataPath build/DerivedData -quiet build \
    MENDO_FEED_URL=https://github.com/clemmbn/mendo/releases/latest/download/appcast.xml
./scripts/quit.sh
open build/DerivedData/Build/Products/Debug/Mendo.app
````

Expected, in Settings: the toggle is on, and the note is below. **Check Now** opens a Sparkle window with an error, because no feed is published yet. Turn the toggle off, quit and reopen Mendo: it is still off. Turn it back on, because the installed Mendo shares this setting. Check the section in light and dark mode.

- [ ] **Go back to the installed Mendo**

````bash
./scripts/quit.sh
open /Applications/Mendo.app
````

- [ ] **Commit** (ask first)

````bash
git add Mendo
git commit -m "feat: add automatic updates to Settings" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 6: Release script

**Files:** modify `scripts/release.sh`

- [ ] **Edit the script**

````diff
--- a/scripts/release.sh
+++ b/scripts/release.sh
@@ -1,7 +1,16 @@
 #!/usr/bin/env bash
-# release.sh: build the .dmg that people download from GitHub Releases.
-# Output: build/release/Mendo-<version>.dmg, the version being MARKETING_VERSION in Xcode.
+# release.sh: build the two files of a GitHub release.
+# Output, in build/release/publish:
+# - Mendo-<version>.dmg, for new users and for updates, the version being MARKETING_VERSION in Xcode
+# - appcast.xml, the signed feed that installed copies read to find the update
 # It publishes nothing: it prints the command that does.
+#
+# Usage: ./scripts/release.sh [BUILD_SETTING=value ...]
+# The settings go to xcodebuild. FEED_URL and DOWNLOAD_URL replace the public addresses, to test an
+# update without publishing it to everyone.
+#
+# Needs the private key that signs updates, in the Keychain under the account "mendo". README.md
+# says how to back it up and restore it.
 #
 # Constraint: the app is signed ad hoc (identity "-"), not notarized, because notarization needs
 # a paid Apple developer account. macOS therefore blocks the first launch, which README.md and
@@ -19,6 +28,12 @@
 APP="$DERIVED/Build/Products/Release/Mendo.app"
 # Pinned, so that a new version cannot change the download unnoticed.
 DMGBUILD="dmgbuild==2.0.0"
+REPO_URL="https://github.com/clemmbn/mendo"
+# GitHub always redirects this address to the latest release, so it never changes.
+FEED_URL="${FEED_URL:-$REPO_URL/releases/latest/download/appcast.xml}"
+KEY_ACCOUNT="mendo"
+# Sparkle's tools come with the package, so they always match the version inside the app.
+SPARKLE="$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/bin"
 
 # Checked first, so that a missing tool does not show up only after the long build.
 if ! command -v uvx >/dev/null; then
@@ -26,21 +41,58 @@
     exit 1
 fi
 
+# Installed copies compare build numbers, not versions: without a higher one, nobody gets the update.
+BUILD="$(xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release -showBuildSettings "$@" \
+    2>/dev/null | awk '$1 == "CURRENT_PROJECT_VERSION" { print $3; exit }')"
+OLD_FEED="$(mktemp)"
+STATUS="$(curl -sSL -o "$OLD_FEED" -w '%{http_code}' "$FEED_URL")"
+case "$STATUS" in
+    200) PUBLISHED="$(sed -n 's:.*<sparkle\:version>\([0-9]*\)</sparkle\:version>.*:\1:p' "$OLD_FEED" | head -1)" ;;
+    404) PUBLISHED=0 ;; # No feed yet: this is the first release that has one.
+    *) PUBLISHED="" ;;
+esac
+rm -f "$OLD_FEED"
+if [[ -z "$PUBLISHED" ]]; then
+    echo "[release] FAILED: cannot read the published build number (HTTP $STATUS from $FEED_URL)" >&2
+    exit 1
+fi
+if ((BUILD <= PUBLISHED)); then
+    echo "[release] FAILED: build $BUILD is not higher than the published build $PUBLISHED." >&2
+    echo "[release] Raise CURRENT_PROJECT_VERSION in Xcode." >&2
+    exit 1
+fi
+echo "[release] build $BUILD, published build $PUBLISHED"
+
 # Start clean, so that no file from an earlier build ends up in the download.
 rm -rf "$OUT"
-mkdir -p "$OUT"
+mkdir -p "$OUT/publish"
 
 echo "[release] building"
 # CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO leaves out the entitlement that lets debuggers attach.
 xcodebuild -project Mendo.xcodeproj -scheme Mendo -configuration Release \
     -destination "platform=macOS,arch=arm64" -derivedDataPath "$DERIVED" -quiet build \
-    ARCHS=arm64 CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
+    ARCHS=arm64 CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
+    MENDO_FEED_URL="$FEED_URL" "$@"
+
+# With another key, installed copies would refuse every later update.
+if [[ "$(plutil -extract SUPublicEDKey raw "$APP/Contents/Info.plist")" \
+    != "$("$SPARKLE/generate_keys" --account "$KEY_ACCOUNT" -p)" ]]; then
+    echo "[release] FAILED: the key in Config/Info.plist is not the one in the Keychain" >&2
+    exit 1
+fi
 
 # Debug symbols hold the full paths of the build folder, so the user name too: remove them.
 # This breaks the signature, so the app is signed again, with the same hardened runtime.
 echo "[release] removing debug symbols and signing"
 strip -S -x "$APP/Contents/MacOS/Mendo"
-codesign --force --options runtime --sign - "$APP"
+# From the inside out, because each signature covers what is inside. Xcode signs Sparkle itself but not
+# the helper programs in it, which install the update.
+FRAMEWORK="$APP/Contents/Frameworks/Sparkle.framework"
+for part in "$FRAMEWORK"/Versions/B/XPCServices/*.xpc "$FRAMEWORK/Versions/B/Autoupdate" \
+    "$FRAMEWORK/Versions/B/Updater.app" "$FRAMEWORK"; do
+    codesign --force --options runtime --preserve-metadata=entitlements --sign - "$part"
+done
+codesign --force --options runtime --entitlements Config/Mendo.entitlements --sign - "$APP"
 codesign --verify --deep --strict "$APP"
 # Safety net: the download is public, so stop if the home folder still shows up anywhere.
 if grep -raqF "$HOME" "$APP"; then
@@ -49,7 +101,7 @@
 fi
 
 VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
-DMG="$OUT/Mendo-$VERSION.dmg"
+DMG="$OUT/publish/Mendo-$VERSION.dmg"
 
 # The disk image shows the app next to a link to Applications, to drag one onto the other, over a
 # picture that says so.
@@ -60,6 +112,20 @@
     -D app="$APP" -D background="$OUT/background.png" "Mendo" "$DMG"
 hdiutil verify -quiet "$DMG"
 
+# The feed embeds the notes shown by "Check Now". Only what is new: the rest is about installing.
+echo "[release] signing the update and its feed"
+NOTES="$OUT/publish/Mendo-$VERSION.md"
+awk '/^## / { keep = /^## What.s new/ } keep' docs/release-notes.md >"$NOTES"
+if [[ ! -s "$NOTES" ]]; then
+    echo "[release] FAILED: docs/release-notes.md has no \"What's new\" section" >&2
+    exit 1
+fi
+"$SPARKLE/generate_appcast" --account "$KEY_ACCOUNT" --embed-release-notes --link "$REPO_URL" \
+    --download-url-prefix "${DOWNLOAD_URL:-$REPO_URL/releases/download/v$VERSION}/" "$OUT/publish"
+rm "$NOTES"
+FEED="$OUT/publish/appcast.xml"
+"$SPARKLE/sign_update" --account "$KEY_ACCOUNT" --verify "$FEED"
+
 echo "[release] ready: $DMG ($(du -h "$DMG" | cut -f1 | tr -d ' '))"
 echo "[release] to publish, once the code is pushed:"
-echo "gh release create v$VERSION $DMG --title \"Mendo $VERSION\" --notes-file docs/release-notes.md"
+echo "gh release create v$VERSION $DMG $FEED --title \"Mendo $VERSION\" --notes-file docs/release-notes.md"
````

- [ ] **Try it without publishing**

````bash
./scripts/release.sh MARKETING_VERSION=0.5.0 CURRENT_PROJECT_VERSION=5
````

Allow 5 minutes. macOS may ask to let Sparkle's tools use the key.
Expected: `[release] build 5, published build 0`, then `ready`, and a `gh release create` command with two files. `build/release/publish` holds `Mendo-0.5.0.dmg` and `appcast.xml` only.

- [ ] **Check that a build number already published is refused**

````bash
mkdir -p build/feed && cp build/release/publish/appcast.xml build/feed/
python3 -m http.server 8766 --bind 127.0.0.1 --directory build/feed & SERVER=$!
sleep 1
FEED_URL=http://127.0.0.1:8766/appcast.xml ./scripts/release.sh CURRENT_PROJECT_VERSION=5
kill $SERVER
````

Expected: `FAILED: build 5 is not higher than the published build 5.`

- [ ] **Commit** (ask first)

````bash
git add scripts/release.sh
git commit -m "build: sign updates and create their feed" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

---

### Task 7: Update Mendo itself, from a real download

Needs the maintainer: it publishes a test release, opens a downloaded app and logs out. **Ask before publishing and before deleting the test release.** A prerelease is public but never "latest", so nobody is offered it.

- [x] **Build an old and a new version that read a test feed**

````bash
export FEED_URL=https://github.com/clemmbn/mendo/releases/download/update-test/appcast.xml
export DOWNLOAD_URL=https://github.com/clemmbn/mendo/releases/download/update-test
mkdir -p build/update-test
./scripts/release.sh MARKETING_VERSION=0.5.0 CURRENT_PROJECT_VERSION=5
cp build/release/publish/Mendo-0.5.0.dmg build/update-test/
./scripts/release.sh MARKETING_VERSION=0.5.1 CURRENT_PROJECT_VERSION=6
cp build/release/publish/* build/update-test/
unset FEED_URL DOWNLOAD_URL
````

- [x] **Publish them as a prerelease**, once the maintainer agrees

````bash
gh release create update-test build/update-test/Mendo-0.5.0.dmg build/update-test/Mendo-0.5.1.dmg build/update-test/appcast.xml --prerelease --title "Update test, do not install" --notes "Temporary files for testing automatic updates."
````

- [x] **Protect the tasks, and forget the last check** so that Mendo looks for an update at once

````bash
./scripts/quit.sh
# Never in build/update-test: that folder is published, and tasks are private.
mkdir -p ~/Library/Application\ Support/Mendo\ Backups
cp ~/Library/Application\ Support/Mendo/tasks.json ~/Library/Application\ Support/Mendo\ Backups/before-update-test.json
defaults delete dev.mendo.Mendo SULastCheckTime
````

The last command reports an error if Mendo never checked before. That is fine.

- [x] **Watch the log** in another terminal

````bash
log stream --predicate 'subsystem == "dev.mendo" AND category == "update"' --level info
````

- [x] **Install the old version like a user:** download `Mendo-0.5.0.dmg` from the test release in a browser, drag it to Applications, open it and click **Open Anyway**. Start a timer at once.

Expected in the log: started, found build 6, downloaded, ready to install, then `Decision: timer`.

- [x] **Stop the timer and close Mendo's windows**

Expected within 15 seconds: `Decision: install`, then Mendo restarts by itself. Settings shows 0.5.1 and the tasks are all there. macOS shows no message and asks for no permission.

- [x] **Log out and back in**

Expected: Mendo opens by itself, still 0.5.1.

- [ ] **Clean up**, once the maintainer agrees to delete the test release

````bash
gh release delete update-test --cleanup-tag
./scripts/install.sh
````

- [x] **Record the results** in the spec's "Results" section and on CLE-359. If a check failed, stop and re-plan before Task 8.

---

### Task 8: Documentation

**Files:** modify `README.md`, `docs/release-notes.md` and `docs/superpowers/specs/2026-12-23-mendo-design.md`

- [ ] **README**

````diff
--- a/README.md
+++ b/README.md
@@ -17,7 +17,8 @@
 - **A timer for your current task.** Type how long or pick a duration, with or without Pomodoro breaks. The time left shows in the menu bar and in reminders. When time is up, finish the task, take a break or add a few minutes.
 - **A clean start every day.** At 4:00 am, unfinished tasks move to the history. Uncheck one to bring it back.
 - **Backups where you want them.** Choose a folder in Settings, such as iCloud Drive. Mendo keeps one copy per day, for 30 days.
-- **Private.** No account and no network access. Your tasks stay in one file on your Mac, plus the backups if you turn them on.
+- **Up to date by itself.** Mendo installs new versions when you're not using it. You can turn that off.
+- **Private.** No account. Your tasks stay in one file on your Mac, plus the backups if you turn them on. Mendo only connects to GitHub, to look for updates.
 
 ## Install
 
@@ -27,12 +28,12 @@
 2. Drag Mendo onto the Applications folder.
 3. Open Mendo from Applications.
 
-Mendo then launches at login, which you can turn off in Settings.
+Mendo then launches at login and updates itself. You can turn off both in Settings.
 
 > [!NOTE]
 > **The first time, macOS says it can't verify Mendo. This is expected.** Mendo is free and isn't registered with Apple's paid developer program, so Apple hasn't checked the download. macOS shows this message for any such app. It doesn't mean that it found a problem.
 >
-> To open Mendo, click **Done** in the message, then go to **System Settings > Privacy & Security**, scroll down to **Security** and click **Open Anyway**. You only do this once for each version you download.
+> To open Mendo, click **Done** in the message, then go to **System Settings > Privacy & Security**, scroll down to **Security** and click **Open Anyway**. You only do this once: Mendo then updates itself.
 
 ### Build it yourself
 
@@ -44,7 +45,7 @@
 ./scripts/install.sh
 ```
 
-This builds Mendo, copies it to your Applications folder and opens it.
+This builds Mendo, copies it to your Applications folder and opens it. A copy you build yourself doesn't update itself: run `git pull` and `./scripts/install.sh` again.
 
 ## Use
 
@@ -74,7 +75,7 @@
 ```sh
 ./scripts/check.sh   # tests, build and lint
 ./scripts/run.sh     # build and open a debug copy
-./scripts/release.sh # build the .dmg for a GitHub release (needs uv)
+./scripts/release.sh # build the .dmg and the update feed for a GitHub release (needs uv)
 log stream --predicate 'subsystem == "dev.mendo"' --level debug
 ```
 
@@ -82,7 +83,21 @@
 
 Tasks are saved in `~/Library/Application Support/Mendo/tasks.json`.
 
-Mendo uses [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus.
+### Release an update
+
+Raise both the version and the build number in Xcode, update `docs/release-notes.md`, then run `./scripts/release.sh`. Installed copies compare build numbers, so the script stops if yours is not higher than the published one.
+
+Updates are signed with a private key kept in the maintainer's Keychain. **If it is lost, installed copies can't update anymore**, and everyone has to download Mendo again. To copy it to a file, then store that file in a password manager and delete it:
+
+```sh
+build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account mendo -x mendo-update-key.txt
+```
+
+To restore it on another Mac, use `-f` instead of `-x`.
+
+### Credits
+
+Mendo uses [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus, and [Sparkle](https://sparkle-project.org) for updates.
 
 ## License
 
````

- [ ] **Release notes**

````diff
--- a/docs/release-notes.md
+++ b/docs/release-notes.md
@@ -1,12 +1,10 @@
 A small checklist for what you are doing right now, in the macOS menu bar.
 
-## What's new in 0.4.0
+## What's new in 0.5.0
 
-- **A timer for your current task.** Click the timer icon next to it, then type how long or pick a duration. The time left shows in the menu bar and in reminders. When time is up, finish the task, restart or add a few minutes.
-- **Pomodoro breaks, if you want them.** Turn on breaks to be offered 5, 10 or 15 minutes when time is up. Reminders stay silent during a break.
-- The number of open tasks now shows inside the menu bar icon, so it takes less room.
-- Reminders stay for 7 seconds instead of 10, and close 3 seconds after you tick the task.
-- Fixed: a task's text no longer flashes when you start editing it, and a deleted task no longer shows another task's text while it fades out.
+- **Mendo now updates itself.** It looks for a new version once a day and installs it when you're not using it: no open window, no timer and no paused reminders. To turn this off, open Settings.
+- **This is the last update to install by hand.** Download it below as before.
+- Mendo now connects to GitHub to look for updates. It sends nothing about your tasks.
 
 ## Install
 
@@ -26,6 +24,6 @@
 2. Open **System Settings > Privacy & Security** and scroll down to **Security**.
 3. Next to the line about Mendo, click **Open Anyway**, then confirm.
 
-You only do this once for each version you download. Mendo then opens in the menu bar, at the top of the screen, not in the Dock.
+You only do this once: Mendo then updates itself. Mendo then opens in the menu bar, at the top of the screen, not in the Dock.
 
-Mendo has no account and no network access, and all its code is public in this repository. If you'd rather not bypass the message, you can [build it yourself](https://github.com/clemmbn/mendo#build-it-yourself).
+Mendo has no account, only connects to GitHub to look for updates, and all its code is public in this repository. If you'd rather not bypass the message, you can [build it yourself](https://github.com/clemmbn/mendo#build-it-yourself).
````

- [ ] **First design spec**

````diff
--- a/docs/superpowers/specs/2026-12-23-mendo-design.md
+++ b/docs/superpowers/specs/2026-12-23-mendo-design.md
@@ -114,6 +114,7 @@
   - Hide task text in reminders, off by default, with a note that explains why it exists
   - Launch at login, on by default
   - Backup folder, off by default
+  - Update automatically, on by default, with the version (see [automatic updates](2026-12-25-automatic-updates-design.md))
 - There is no Dock icon.
 
 ## Architecture
@@ -128,7 +129,7 @@
 | Menu bar item and panels | Icon, count, main window, reminder bubble | AppKit |
 | Views | List, history, bubble, settings | SwiftUI |
 
-The only external dependency is [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), for the global shortcut and the control that changes it.
+The external dependencies are [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), for the global shortcut and the control that changes it, and [Sparkle](https://sparkle-project.org), for updates.
 
 ### Data
 
@@ -138,7 +139,7 @@
 - an ordered list of open tasks: id, text, creation date
 - history entries: id, text, creation date, day, and state (finished or unfinished)
 
-Settings are stored in UserDefaults. Every change is saved at once with an atomic write, so a crash cannot leave a half-written file. Nothing leaves the Mac, unless the user chooses a synced backup folder.
+Settings are stored in UserDefaults. Every change is saved at once with an atomic write, so a crash cannot leave a half-written file. Tasks never leave the Mac, unless the user chooses a synced backup folder.
 
 ### Backups
 
````

- [ ] **Check that no old promise is left**

Run: `grep -rn "no network access" README.md docs/release-notes.md docs/superpowers/specs/2026-12-23-mendo-design.md`
Expected: nothing.

- [ ] **Run the checks one last time**

Run: `./scripts/check.sh`
Expected: `ok` three times.

- [ ] **Commit** (ask first)

````bash
git add README.md docs
git commit -m "docs: explain automatic updates" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>"
````

- [ ] **Update CLE-359** with what was done. Close it once 0.5.0 is published.

Publishing 0.5.0 is a separate decision for the maintainer: raise the version to 0.5.0 and the build to 5 in Xcode, run `./scripts/release.sh`, then the command it prints.
