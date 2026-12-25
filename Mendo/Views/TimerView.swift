// TimerView.swift
// Purpose: the timer page of the main window: choose a duration, then follow and control it.
import MendoCore
import SwiftUI

struct TimerView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 14) {
            subject
            if let timer = model.timer {
                ActiveTimerView(model: model, timer: timer)
            } else {
                TimerSetupView(model: model)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 14)
    }

    /// What the timer is for: the current task, or the break.
    private var subject: some View {
        Text(model.timer?.isBreak == true ? "Break" : model.currentTask?.text ?? "No current task")
            .font(.system(size: 13, weight: .semibold))
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .frame(maxWidth: .infinity)
    }
}

/// Size of the time, shared so that it does not jump when the timer starts.
private let timeFont = Font.system(size: 52, weight: .semibold, design: .rounded).monospacedDigit()

/// The duration, typed or picked, and the breaks.
private struct TimerSetupView: View {
    let model: AppModel
    /// Empty until the user types. The last duration then shows as a placeholder.
    @State private var typed = ""
    @FocusState private var isFocused: Bool
    @AppStorage(Preferences.timerMinutesKey) private var lastMinutes = FocusTimer.defaultMinutes
    @AppStorage(Preferences.usesBreaksKey) private var usesBreaks = false
    @AppStorage(Preferences.breakMinutesKey) private var breakMinutes = FocusTimer.defaultBreakMinutes

    /// The chosen length, or nil if what is typed is not valid.
    private var minutes: Int? { typed.isEmpty ? lastMinutes : FocusTimer.minutes(from: typed) }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 0) {
                field
                Text("minutes").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ForEach(FocusTimer.presets, id: \.self) { preset in
                    Button("\(preset)") { typed = "\(preset)" }
                        .buttonStyle(TimerButtonStyle(isProminent: minutes == preset))
                        .accessibilityLabel("\(preset) minutes")
                }
            }
            breaks
            Button("Start", action: start)
                .buttonStyle(TimerButtonStyle(isProminent: true))
                .disabled(minutes == nil || model.currentTask == nil)
        }
        // Deferred: the field is not in the window yet, so an immediate request is ignored.
        .onAppear { Task { isFocused = true } }
        .onChange(of: model.focusRequest) { isFocused = true }
    }

    private var field: some View {
        TextField("Minutes", text: $typed, prompt: Text("\(lastMinutes)"))
            .textFieldStyle(.plain)
            .font(timeFont)
            .multilineTextAlignment(.center)
            .focused($isFocused)
            // The placeholder is centered, so the text cursor would stand in the middle of its digits.
            .tint(typed.isEmpty ? .clear : Color(nsColor: .controlAccentColor))
            .onChange(of: typed) { _, text in
                // Three digits are enough for the longest duration.
                let digits = String(text.filter { ("0"..."9").contains($0) }.prefix(3))
                if digits != text { typed = digits }
            }
            .onKeyPress(.return) {
                start()
                return .handled
            }
    }

    /// Turns breaks on or off, and sets their length.
    private var breaks: some View {
        VStack(spacing: 8) {
            Toggle(isOn: $usesBreaks) {
                Text("Breaks").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .font(.system(size: 13))
            if usesBreaks {
                HStack(spacing: 6) {
                    ForEach(FocusTimer.breakChoices, id: \.self) { choice in
                        Button("\(choice) min") { breakMinutes = choice }
                            .buttonStyle(TimerButtonStyle(isProminent: breakMinutes == choice))
                    }
                }
            }
        }
    }

    /// Starts the timer and remembers its length. Does nothing if what is typed is not valid.
    private func start() {
        guard let minutes, model.currentTask != nil else { return }
        lastMinutes = minutes
        model.startTimer(minutes: minutes, breakMinutes: usesBreaks ? breakMinutes : nil)
    }
}

/// The countdown and its controls, or what to do once time is up.
private struct ActiveTimerView: View {
    let model: AppModel
    let timer: FocusTimer

    var body: some View {
        VStack(spacing: 14) {
            CountdownReader(timer: timer) { Text(FocusTimer.clock(timer.remaining(at: $0))) }
                .font(timeFont)
                .foregroundStyle(timer.status == .paused ? .secondary : .primary)
            TimerProgressBar(timer: timer)
            if timer.status == .timeUp {
                TimerEndActions(model: model, timer: timer, task: timer.isTaskDone ? nil : model.session.currentTask)
                Button("Stop") { model.stopTimer() }.buttonStyle(TimerButtonStyle())
            } else {
                HStack(spacing: 6) {
                    Button(timer.status == .paused ? "Resume" : "Pause") { model.toggleTimerPause() }
                        .buttonStyle(TimerButtonStyle(isProminent: true))
                    Button("Stop") { model.stopTimer() }.buttonStyle(TimerButtonStyle())
                }
            }
        }
    }
}
