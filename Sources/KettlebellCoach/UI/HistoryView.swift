import SwiftUI

/// Every logged session and workout, newest day first, with what it contained. Any scheduled session can be
/// done (again) from here: today's in its own slot, an earlier day's as an extra session today.
struct HistoryTab: View {
    let store: Store
    let startSlot: (Slot) -> Void
    @State private var filter = Filter.all

    enum Filter: String, CaseIterable { case all = "All", done = "Done", skipped = "Not done" }

    var body: some View {
        let shown = store.records.filter {
            switch filter {
            case .all: true
            case .done: $0.status == .done
            case .skipped: $0.status != .done
            }
        }
        let days = Dictionary(grouping: shown, by: \.day).sorted { $0.key > $1.key }
        // That day's planned sessions, to redo them and to list what older records didn't save.
        let plans = Dictionary(uniqueKeysWithValues: days.map { day, _ in
            (day, Self.date(day).map { store.plan(for: $0).slots } ?? [])
        })

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("History").font(.largeTitle.bold())
                    Spacer()
                    Picker("", selection: $filter) {
                        ForEach(Filter.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                }
                if days.isEmpty {
                    Text("Nothing logged yet. Finished, skipped and missed sessions show up here.").foregroundStyle(.secondary)
                }
                ForEach(days, id: \.key) { day, records in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(Self.dayTitle(day)).font(.title3.bold())
                            let done = records.filter { $0.status == .done }
                            Text("\(done.count) done · \(done.reduce(0) { $0 + $1.minutes }) min · \(done.reduce(0) { $0 + $1.swingReps }) swings")
                                .foregroundStyle(.secondary)
                            Spacer()
                            if let c = store.checkIns.last(where: { $0.day == day }) {
                                Text(c.summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        ForEach(records.sorted { $0.at < $1.at }) { record in
                            let planned = record.slot < Store.extraSlotBase ? plans[day]?.first { $0.index == record.slot } : nil
                            HistoryRow(record: record, planned: planned, redo: planned.map { slot in { redo(slot, day: day) } })
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private func redo(_ slot: Slot, day: String) {
        if day == Store.dayKey(Date()) {
            startSlot(slot)
        } else {
            startSlot(.now(slot.session))
        }
    }

    static func date(_ key: String) -> Date? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: key)
    }

    static func dayTitle(_ key: String) -> String {
        guard let d = date(key) else { return key }
        if Calendar.current.isDateInToday(d) { return "Today" }
        if Calendar.current.isDateInYesterday(d) { return "Yesterday" }
        return d.formatted(.dateTime.weekday(.wide).month().day())
    }
}

/// One logged session: time, title, status, and (expanded) its exercises, rating or skip reason.
struct HistoryRow: View {
    let record: SessionRecord
    /// The session as planned for that slot (nil for extra sessions).
    var planned: Slot?
    var redo: (() -> Void)?
    @State private var open = false

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    // Scheduled sessions show their slot time; extras show when they were done.
                    Text(record.slot < Store.extraSlotBase
                         ? (planned?.timeText ?? "")
                         : record.at.formatted(date: .omitted, time: .shortened)).monospacedDigit()
                        .frame(width: 80, alignment: .leading).foregroundStyle(.secondary)
                    Text(record.title).font(.headline)
                    if record.slot >= Store.extraSlotBase {
                        Text("Extra").font(.caption).padding(.horizontal, 8).padding(.vertical, 2).background(.quaternary, in: Capsule())
                    }
                    Spacer()
                    switch record.status {
                    case .done: Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case .skipped: Label("Skipped", systemImage: "forward.circle.fill").foregroundStyle(.orange)
                    case .missed: Label("Missed", systemImage: "minus.circle").foregroundStyle(.secondary)
                    }
                    if let redo {
                        Button(record.status == .done ? "Redo" : "Do it now", action: redo)
                            .buttonStyle(.borderedProminent)
                            .tint(record.status == .done ? .gray : .accentColor)
                            .controlSize(.small)
                    }
                    Button { open.toggle() } label: { Image(systemName: open ? "chevron.up" : "chevron.down") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(open ? "Hide details" : "Show details")
                }
                if open {
                    if let items = record.items ?? planned?.session.itemLines, !items.isEmpty {
                        ForEach(items, id: \.self) { Text($0).padding(.leading, 92) }
                    } else {
                        Text("No exercise details saved for this session.").foregroundStyle(.secondary).padding(.leading, 92)
                    }
                    if let r = record.rating { Text("Felt: \(r.label)").foregroundStyle(.secondary).padding(.leading, 92) }
                    ForEach(record.feedback ?? [], id: \.exerciseID) { Text($0.summary).foregroundStyle(.secondary).padding(.leading, 92) }
                    if let reason = record.reason { Text("Reason: \(reason)").foregroundStyle(.secondary).padding(.leading, 92) }
                }
            }
        }
    }
}
