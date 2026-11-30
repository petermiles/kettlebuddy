import SwiftUI

/// Every logged snack and workout, newest day first, with what it contained.
struct HistoryTab: View {
    let store: Store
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
                    Text("Nothing logged yet. Finished, skipped and missed snacks show up here.").foregroundStyle(.secondary)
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
                        ForEach(records.sorted { $0.at < $1.at }) { HistoryRow(record: $0) }
                    }
                }
            }
            .padding(24)
        }
    }

    static func dayTitle(_ key: String) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: key) else { return key }
        if Calendar.current.isDateInToday(d) { return "Today" }
        if Calendar.current.isDateInYesterday(d) { return "Yesterday" }
        return d.formatted(.dateTime.weekday(.wide).month().day())
    }
}

/// One logged snack: time, title, status, and (expanded) its exercises, rating or skip reason.
struct HistoryRow: View {
    let record: SnackRecord
    @State private var open = false

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    // Scheduled snacks show their slot time; extras show when they were done.
                    Text(record.slot < Store.extraSlotBase
                         ? Settings.hourText(Program.settings.startHour + record.slot).replacingOccurrences(of: " ", with: ":00 ")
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
                    Button { open.toggle() } label: { Image(systemName: open ? "chevron.up" : "chevron.down") }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(open ? "Hide details" : "Show details")
                }
                if open {
                    if let items = record.items, !items.isEmpty {
                        ForEach(items, id: \.self) { Text($0).padding(.leading, 92) }
                    } else {
                        Text("No exercise details (logged before details were recorded).").foregroundStyle(.secondary).padding(.leading, 92)
                    }
                    if let r = record.rating { Text("Felt: \(r.label)").foregroundStyle(.secondary).padding(.leading, 92) }
                    if let reason = record.reason { Text("Reason: \(reason)").foregroundStyle(.secondary).padding(.leading, 92) }
                }
            }
        }
    }
}
