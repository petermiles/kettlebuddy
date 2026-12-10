import AppKit
import CoreText
import SwiftUI

/// The look the app shares with the website: a studio-grey ground, near-black ink, one signal orange for the
/// thing to press, Albert Sans (light, lowercase headlines), small uppercase captions, rounded-square keys like a
/// synth's, and black "display" panels for the numbers you read from across the room.
enum Theme {
    static let ground = Color(red: 0.929, green: 0.929, blue: 0.922)  // #EDEDEB
    static let ink = Color(red: 0.078, green: 0.078, blue: 0.078)  // #141414
    static let soft = Color(red: 0.361, green: 0.361, blue: 0.345)  // #5C5C58, 5.7:1 on ground
    static let hair = Color(red: 0.776, green: 0.776, blue: 0.757)  // #C6C6C1, rules and idle dots
    static let key = Color(red: 0.969, green: 0.969, blue: 0.961)  // #F7F7F5, key caps and cards
    static let signal = Color(red: 1, green: 0.353, blue: 0)  // #FF5A00, the one thing to press; ink text on it
    static let screen = Color(red: 0.051, green: 0.051, blue: 0.051)  // #0D0D0D, display panels
    static let screenText = Color(red: 0.949, green: 0.949, blue: 0.937)
    static let screenSoft = Color(red: 0.659, green: 0.659, blue: 0.635)
    static let screenRule = Color(red: 0.165, green: 0.165, blue: 0.157)

    /// Albert Sans at a size and weight. Headlines are light; body text regular.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom("Albert Sans", size: size).weight(weight)
    }

    /// Small uppercase caption face (pair with `.textCase(.uppercase)` and `.tracking(0.4)`, or use `Caps`).
    static func capsFont(_ size: CGFloat = 12) -> Font { font(size, .regular) }

    /// Registers the bundled font once. The .app has it in Contents/Resources; `swift build` runs read it
    /// from the source tree.
    static func registerFonts() {
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../Resources/AlbertSans.ttf").standardizedFileURL
        guard
            let url = Bundle.main.url(forResource: "AlbertSans", withExtension: "ttf")
                ?? (FileManager.default.fileExists(atPath: source.path) ? source : nil)
        else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

/// A small uppercase caption in the soft ink, like the annotations on the website.
struct Caps: View {
    let text: String
    var size: CGFloat = 12
    var color: Color = Theme.soft

    init(_ text: String, size: CGFloat = 12, color: Color = Theme.soft) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        Text(text)
            .font(Theme.capsFont(size))
            .textCase(.uppercase)
            .tracking(size * 0.04)
            .foregroundStyle(color)
    }
}

/// A rounded-square hardware key: a light cap with a darker bottom edge that sinks 2 pt when pressed.
/// `.signal` is the orange key for the main action on a screen; `.plain` for everything else; `.ink` for a dark key.
struct KeyStyle: ButtonStyle {
    enum Tone { case signal, plain, ink }

    var tone: Tone = .plain
    var radius: CGFloat = 14
    var minWidth: CGFloat? = nil
    var minHeight: CGFloat = 44
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .font(Theme.font(17, .medium))
            .foregroundStyle(tone == .ink ? Theme.screenText : Theme.ink)
            .padding(.horizontal, 20)
            .frame(minWidth: minWidth, minHeight: minHeight)
            .background(
                // The key's darker lower edge shows under the cap and flattens as it goes down.
                ZStack(alignment: .top) {
                    shape.fill(Color.black.opacity(0.16))
                    shape.fill(fill).padding(.bottom, pressed ? 1 : 3)
                }
            )
            .shadow(color: .black.opacity(pressed ? 0.12 : 0.22), radius: pressed ? 1 : 0, y: 1)
            .shadow(
                color: .black.opacity(pressed ? 0.12 : 0.28), radius: pressed ? 3 : 8,
                y: pressed ? 2 : 6
            )
            .offset(y: pressed ? 2 : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(shape)
            .animation(.easeOut(duration: 0.09), value: pressed)
    }

    private var fill: Color {
        switch tone {
        case .signal: Theme.signal
        case .plain: Theme.key
        case .ink: Theme.ink
        }
    }
}

extension View {
    /// A black display panel (like a synth's screen) for big numbers and the current move.
    func displayPanel(padding: CGFloat = 24, radius: CGFloat = 18) -> some View {
        self.padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.screen)
            )
            .foregroundStyle(Theme.screenText)
    }

    /// A light card on the ground: key-cap white with a hairline, for grouped content.
    func card(padding: CGFloat = 20, radius: CGFloat = 16) -> some View {
        self.padding(padding)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.key))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(
                    Theme.hair, lineWidth: 1))
    }

    /// The studio-grey ground in light mode, with Albert Sans and ink as the defaults below it.
    func themeGround() -> some View {
        self.font(Theme.font(17))
            .foregroundStyle(Theme.ink)
            .tint(Theme.signal)
            .background(Theme.ground.ignoresSafeArea())
            .environment(\.colorScheme, .light)
    }
}
