import SwiftUI

/// Start-of-day check-in: energy and where it hurts. Today's sessions are tailored from it.
struct CheckInView: View {
    let day: String
    let recent: [CheckIn]
    let finish: (CheckIn) -> Void
    let minimize: () -> Void

    private static let helperText = Color.white.opacity(0.7)
    @State private var checkIn: CheckIn

    init(day: String, existing: CheckIn?, recent: [CheckIn], minimize: @escaping () -> Void, finish: @escaping (CheckIn) -> Void) {
        self.minimize = minimize
        self.day = day
        self.recent = recent
        self.finish = finish
        _checkIn = State(initialValue: existing ?? CheckIn(day: day))
    }

    var body: some View {
        ZStack {
            Color(white: 0.08).ignoresSafeArea()
            // Scrolls when the window is shorter than the form (small screens, a resized window).
            ScrollView {
                HStack(alignment: .top, spacing: 56) {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("Morning check-in").font(.title3).foregroundStyle(Self.helperText)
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
                            Text("Where does it hurt?").font(.title3.bold())
                            BodyDiagram(checkIn: $checkIn)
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
                                .font(.system(size: 14))
                                .foregroundStyle(Self.helperText)
                        }
                        ForEach(recent.suffix(5).reversed(), id: \.day) { c in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.day).font(.headline.monospacedDigit())
                                Text(c.summary).font(.system(size: 14)).foregroundStyle(Self.helperText).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(width: 340, alignment: .leading)
                    .padding(20)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
                }
                .padding(48)
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(.white)
        .overlay(alignment: .topTrailing) { MinimizeButton(minimize: minimize) }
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
