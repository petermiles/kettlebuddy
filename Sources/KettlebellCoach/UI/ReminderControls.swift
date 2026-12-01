import SwiftUI

/// Pause reminders for an hour, the rest of today, or until you turn them back on. Used in the menu bar and settings.
struct PauseControls: View {
    let store: Store

    var body: some View {
        if let until = store.settings.pausedUntil, Date() < until {
            HStack {
                Label(Self.pausedText(until), systemImage: "pause.circle.fill").foregroundStyle(.orange)
                Spacer()
                Button("Resume") { store.updateSettings { $0.pausedUntil = nil } }
            }
        } else {
            Menu("Pause reminders") {
                Button("For 1 hour") { pause(Date().addingTimeInterval(3600)) }
                Button("For the rest of today") {
                    pause(Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))!)
                }
                Button("Until I turn them back on") { pause(.distantFuture) }
            }
            .fixedSize()
        }
    }

    private func pause(_ until: Date) {
        store.updateSettings { $0.pausedUntil = until }
    }

    static func pausedText(_ until: Date) -> String {
        if until == .distantFuture { return "Reminders paused" }
        if !Calendar.current.isDateInToday(until) { return "Reminders paused for today" }
        return "Reminders paused until \(until.formatted(date: .omitted, time: .shortened))"
    }
}

/// The exact-times schedule: your reminder times, each removable, plus a time picker to add one.
struct ExactTimesEditor: View {
    let store: Store
    @State private var newTime = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!

    var body: some View {
        let times = store.settings.slotTimes
        VStack(alignment: .leading, spacing: 10) {
            FlowRow(spacing: 8) {
                ForEach(times, id: \.self) { t in
                    HStack(spacing: 6) {
                        Text(Settings.timeText(t)).monospacedDigit()
                        Button { remove(t) } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove \(Settings.timeText(t))")
                    }
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Color.secondary.opacity(0.15), in: Capsule())
                }
            }
            HStack {
                DatePicker("Add a time", selection: $newTime, displayedComponents: .hourAndMinute)
                    .fixedSize()
                Button("Add", action: add).disabled(times.count >= Settings.maxSlots)
            }
        }
    }

    private func add() {
        let c = Calendar.current.dateComponents([.hour, .minute], from: newTime)
        let minute = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        store.updateSettings { if !$0.exactTimes.contains(minute) { $0.exactTimes.append(minute) } }
    }

    private func remove(_ minute: Int) {
        store.updateSettings { $0.exactTimes.removeAll { $0 == minute } }
    }
}
