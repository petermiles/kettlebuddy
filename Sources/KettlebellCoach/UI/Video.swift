import SwiftUI
import WebKit

/// Short real-person demo per move. Defaults below were picked for being under ~2 minutes and from
/// coaches or physical therapists. Override any of them in
/// ~/Library/Application Support/KettlebellCoach/videos.json: {"kb_deadlift": "YouTubeID", ...}
enum Videos {
    static let defaults: [String: String] = [
        "hinge_drill": "seMtcXDB3uQ",         // Hip Hinge on Wall, House of Physical Therapy (0:25)
        "kb_deadlift": "bej53DFL4WQ",         // Kettlebell Deadlift: The Most Common Mistakes, StrongFirst (1:44)
        "goblet_squat": "EkSAynpQxuo",        // Kettlebell Goblet Squats, Kettlebell Athletes (0:37)
        "supported_row": "j2OdaGOmHlM",       // Kettlebell One-Arm Row Instruction, Breaking Muscle (1:04)
        "suitcase_march": "a9HkuLYNyJ0",      // Kettlebell Suitcase March, Fight Fitness (0:30)
        "two_hand_swing": "aSYap2yhW8s",      // The BEST Kettlebell Swing Tutorial, Squat University (0:58)
        "chin_tuck": "7rnlAVhAK-8",           // Chin Tucks Sitting, AskDoctorJo (0:29)
        "wall_angel": "cvx06snMQ3A",          // Wall Angel, Rehab My Patient (0:31)
        "thoracic_rotation": "PWmNVcs8rJY",   // Standing Thoracic Rotation, Garrett McLaughlin (0:40)
        "standing_cat_cow": "AEzaktW_v8U",    // Standing Cat Cow Stretch, Made Possible PT (0:16)
        "upper_trap_stretch": "-r0eoFS7_5Q",  // Upper Trapezius Stretch, AskDoctorJo (0:32)
        "scap_squeeze": "b1snr_g3MZY",        // Standing Scapular Retraction, Medbridge (0:36)
        "hip_flexor_stretch": "ktgtEWGhFd8",  // Kneeling Hip Flexor Stretch, Gerardi Performance (0:20)
        "quad_stretch": "j-KreYRNOCc",        // Standing Quad Stretch, MGH Orthopaedics (0:33)
        "hamstring_stretch": "5f5aHVj-f9Q",   // Standing Hamstring Stretch, Hinge Health (1:02)
        "ankle_rock": "ElrpduJn92Y",          // Knee To Wall Exercise for Ankle Mobility, Dr. Jess Harvey (0:53)
        "calf_stretch": "tUA4MO1kXV8",        // Wall calf stretch, The Running PTs (0:33)
    ]

    static let overrides: [String: String] = {
        let file = Store.directory.appendingPathComponent("videos.json")
        guard let data = try? Data(contentsOf: file) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()

    static func youtubeID(for exerciseID: String) -> String? {
        overrides[exerciseID] ?? defaults[exerciseID] ?? Library.lowerBodyVideos[exerciseID] ?? Library.upperBodyVideos[exerciseID]
            ?? Library.coreFullBodyVideos[exerciseID]
    }

    static func watchURL(_ id: String) -> URL {
        URL(string: "https://www.youtube.com/watch?v=\(id)")!
    }
}

/// Plays a YouTube clip in place. YouTube refuses embeds without a referring page, so the iframe
/// lives in a small HTML page with an https base URL.
struct VideoView: NSViewRepresentable {
    let youtubeID: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        let view = WKWebView(frame: .zero, configuration: config)
        view.setValue(false, forKey: "drawsBackground")
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        guard context.coordinator.loaded != youtubeID else { return }
        context.coordinator.loaded = youtubeID
        let html = """
        <!doctype html><html><head><meta name="referrer" content="strict-origin-when-cross-origin">
        <style>html,body{margin:0;height:100%;background:#1f1f1f}iframe{border:0;width:100%;height:100%}</style></head>
        <body><iframe src="https://www.youtube-nocookie.com/embed/\(youtubeID)?autoplay=1&mute=1&loop=1&playlist=\(youtubeID)&rel=0&modestbranding=1&playsinline=1"
        allow="autoplay; encrypted-media; picture-in-picture" referrerpolicy="strict-origin-when-cross-origin" allowfullscreen></iframe></body></html>
        """
        view.loadHTMLString(html, baseURL: URL(string: "https://kettlebell-coach.local/"))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var loaded: String?
    }

    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.loadHTMLString("", baseURL: nil)
    }
}
