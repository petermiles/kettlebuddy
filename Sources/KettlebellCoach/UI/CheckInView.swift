import SwiftUI

/// Start-of-day check-in: energy and where it hurts. Today's sessions are tailored from it.
struct CheckInView: View {
    let day: String
    let recent: [CheckIn]
    let finish: (CheckIn) -> Void
    let minimize: () -> Void

    @State private var checkIn: CheckIn

    init(day: String, existing: CheckIn?, recent: [CheckIn], minimize: @escaping () -> Void, finish: @escaping (CheckIn) -> Void) {
        self.minimize = minimize
        self.day = day
        self.recent = recent
        self.finish = finish
        _checkIn = State(initialValue: existing ?? CheckIn(day: day))
    }

    var body: some View {
        // Scrolls when the window is shorter than the form (small screens, a resized window).
        ScrollView {
            // Side by side when the window is wide enough, stacked when it isn't.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 40) {
                    form
                    recentDays
                }
                VStack(alignment: .leading, spacing: 32) {
                    form
                    recentDays
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
        }
        .themeGround()
        .overlay(alignment: .topTrailing) { MinimizeButton(minimize: minimize) }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Caps("Morning check-in", size: 13)
                Text("how's your body today?")
                    .font(Theme.font(44, .light))
                    .accessibilityAddTraits(.isHeader)
            }

            VStack(alignment: .leading, spacing: 10) {
                Caps("Energy", size: 13)
                HStack(spacing: 10) {
                    ForEach(Energy.allCases, id: \.self) { e in
                        let selected = checkIn.energy == e
                        Button { checkIn.energy = e } label: {
                            Text(e.label.lowercased())
                        }
                        .buttonStyle(KeyStyle(tone: selected ? .signal : .plain, radius: 12, minHeight: 40))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Caps("Where does it hurt?", size: 13)
                BodyDiagram(checkIn: $checkIn)
            }

            Toggle(isOn: $checkIn.nerve) {
                Text("Sharp, shooting, numb or tingling pain anywhere")
                    .font(Theme.font(17))
            }
            .toggleStyle(.checkbox)

            HStack(spacing: 16) {
                TextField("Anything else? (optional)", text: $checkIn.note)
                    .textFieldStyle(.plain)
                    .font(Theme.font(16))
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.key))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.hair, lineWidth: 1))
                    .frame(width: 340)

                Button {
                    checkIn.at = Date()
                    finish(checkIn)
                } label: {
                    Text("build today's plan").font(Theme.font(20, .medium))
                }
                .buttonStyle(KeyStyle(tone: .signal, radius: 16, minWidth: 260, minHeight: 56))
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var recentDays: some View {
        VStack(alignment: .leading, spacing: 14) {
            Caps("Recent days", size: 13)
            if recent.isEmpty {
                Text("Your first check-in. From tomorrow, earlier days show here and feed into the plan.")
                    .font(Theme.font(14))
                    .foregroundStyle(Theme.soft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(recent.suffix(5).reversed().enumerated()), id: \.element.day) { n, c in
                if n > 0 { Rectangle().fill(Theme.hair).frame(height: 1) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.day).font(Theme.font(16, .medium).monospacedDigit())
                    Text(c.summary).font(Theme.font(14)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(width: 300, alignment: .leading)
        .card(padding: 20)
    }
}
