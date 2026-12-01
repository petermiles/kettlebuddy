import AVFoundation

/// Spoken cues during a session.
/// - "System voice": runs `/usr/bin/say`, which speaks with whatever System Settings › Accessibility ›
///   Spoken Content › System voice is set to, including Siri voices that apps can't use directly.
/// - Otherwise an installed voice by identifier, or the best installed English voice.
final class Speech {
    static let shared = Speech()
    static let systemVoiceID = "system"

    private let synth = AVSpeechSynthesizer()
    private var sayProcess: Process?
    /// Debug flag (--mute) only; the dashboard setting lives in Program.settings.voiceEnabled.
    var enabled = true

    /// English voices, best quality first.
    static var englishVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .sorted { ($0.quality.rawValue, $0.language == "en-US" ? 1 : 0) > ($1.quality.rawValue, $1.language == "en-US" ? 1 : 0) }
    }

    static var hasNaturalVoice: Bool { englishVoices.first.map { $0.quality != .default } ?? false }

    static func label(_ v: AVSpeechSynthesisVoice) -> String {
        let q = v.quality == .premium ? "Premium" : v.quality == .enhanced ? "Enhanced" : "Basic"
        return "\(v.name) (\(q), \(v.language))"
    }

    /// Default when you haven't picked one: a Premium/Enhanced voice if installed, else the system voice.
    private var choice: String {
        Program.settings.voiceID ?? (Self.hasNaturalVoice ? "" : Self.systemVoiceID)
    }

    func say(_ text: String, force: Bool = false) {
        guard force || (enabled && Program.settings.voiceEnabled) else { return }
        stop()
        if choice == Self.systemVoiceID {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/say")
            p.arguments = [text]
            try? p.run()
            sayProcess = p
            return
        }
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(identifier: choice) ?? Self.englishVoices.first
        synth.speak(u)
    }

    func stop() {
        if let p = sayProcess, p.isRunning { p.terminate() }
        sayProcess = nil
        if synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
    }
}
