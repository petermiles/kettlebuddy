import SwiftUI

/// Start-of-day check-in: energy and where it hurts. Today's snacks are tailored from it.
struct CheckInView: View {
    let day: String
    let recent: [CheckIn]
    let finish: (CheckIn) -> Void
    @State private var checkIn: CheckIn

    init(day: String, existing: CheckIn?, recent: [CheckIn], finish: @escaping (CheckIn) -> Void) {
        self.day = day
        self.recent = recent
        self.finish = finish
        _checkIn = State(initialValue: existing ?? CheckIn(day: day))
    }

    private let colors: [Color] = [.gray.opacity(0.35), .yellow, .orange, .red]

    var body: some View {
        ZStack {
            Color(white: 0.08).ignoresSafeArea()
            HStack(alignment: .top, spacing: 56) {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Morning check-in").font(.title3).foregroundStyle(.secondary)
                    Text("How's your body today?").font(.system(size: 48, weight: .bold))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Energy").font(.title3.bold())
                        HStack {
                            ForEach(Energy.allCases, id: \.self) { e in
                                chip(e.label, selected: checkIn.energy == e, color: .orange) { checkIn.energy = e }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Anything sore or painful?").font(.title3.bold())
                        Text("Click an area to cycle: mild → moderate → severe → none.").foregroundStyle(.secondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(190), alignment: .leading), count: 3), alignment: .leading, spacing: 10) {
                            ForEach(PainArea.allCases) { area in
                                let level = checkIn.level(area)
                                Button {
                                    let next = (level + 1) % 4
                                    checkIn.pain[area.rawValue] = next == 0 ? nil : next
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(area.label).font(.headline)
                                        Text(CheckIn.levels[level]).font(.caption)
                                    }
                                    .frame(width: 170, alignment: .leading)
                                    .padding(10)
                                    .background(colors[level].opacity(level == 0 ? 1 : 0.85), in: RoundedRectangle(cornerRadius: 10))
                                    .foregroundStyle(level == 0 ? .white : .black)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Toggle("Sharp, shooting, numb or tingling pain anywhere", isOn: $checkIn.nerve)
                        .toggleStyle(.checkbox)
                        .font(.title3)

                    TextField("Anything else? (optional)", text: $checkIn.note)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 560)

                    Button {
                        checkIn.at = Date()
                        finish(checkIn)
                    } label: {
                        Text("Build today's plan").font(.title2.bold()).frame(width: 260, height: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Recent days").font(.title3.bold())
                    if recent.isEmpty {
                        Text("Your first check-in. From tomorrow, earlier days show here and feed into the plan.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(recent.suffix(5).reversed(), id: \.day) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.day).font(.headline.monospacedDigit())
                            Text(c.summary).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(width: 340, alignment: .leading)
                .padding(20)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(48)
        }
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }

    private func chip(_ text: String, selected: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text).font(.headline)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(selected ? color : .gray.opacity(0.35), in: Capsule())
                .foregroundStyle(selected ? .black : .white)
        }
        .buttonStyle(.plain)
    }
}
