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
