import SwiftUI

/// The 3D mannequin, start/end photos, or the short demo video, for one exercise.
struct ExerciseVisual: View {
    let exercise: Exercise
    /// Debug: `--photos` opens on the photos view.
    @State private var mode = CommandLine.arguments.contains("--photos") ? Mode.photos : Mode.model
    @State private var speed = 1.0
    @State private var paused = false
    @State private var phase = ""

    enum Mode: String, CaseIterable { case model = "3D", photos = "Photos", video = "Video" }

    private var videoID: String? { Videos.youtubeID(for: exercise.id) }
    private var modes: [Mode] {
        Mode.allCases.filter {
            switch $0 {
            case .model: true
            case .photos: Photos.datasetIDs[exercise.id] != nil
            case .video: videoID != nil
            }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                switch mode {
                case .model:
                    MannequinView(exercise: exercise, speed: speed, paused: paused, phase: $phase)
                    if !phase.isEmpty {
                        Text(phase)
                            .font(Theme.font(22, .medium))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.screen))
                            .foregroundStyle(Theme.screenText)
                            .padding(14)
                    }
                case .photos:
                    PhotoView(exerciseID: exercise.id)
                case .video:
                    if let videoID {
                        VideoView(youtubeID: videoID)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hair, lineWidth: 1))

            HStack {
                Picker("View", selection: $mode) {
                    ForEach(modes, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .tint(Theme.ink)
                .labelsHidden()
                .frame(width: CGFloat(modes.count) * 62)
                .opacity(modes.count > 1 ? 1 : 0)
                .accessibilityLabel("Show 3D figure, photos or video")

                Spacer()
                switch mode {
                case .model:
                    Caps("Drag to rotate", size: 13).lineLimit(1)
                        .layoutPriority(-1) // first thing to truncate when the pane is narrow
                    Picker("Speed", selection: $speed) {
                        Text("¼×").tag(0.25)
                        Text("½×").tag(0.5)
                        Text("1×").tag(1.0)
                    }
                    .pickerStyle(.segmented)
                    .tint(Theme.ink)
                    .labelsHidden()
                    .frame(width: 120)
                    .accessibilityLabel("Animation speed")
                    Button { paused.toggle() } label: {
                        Text(paused ? "play" : "pause").font(Theme.font(15, .medium)).lineLimit(1).fixedSize()
                    }
                    .buttonStyle(KeyStyle(tone: .plain, radius: 9, minWidth: 56, minHeight: 30))
                    .layoutPriority(2)
                    .accessibilityLabel(paused ? "Play animation" : "Pause animation")
                case .photos:
                    Caps("Photos: free-exercise-db", size: 13).lineLimit(1)
                case .video:
                    if let videoID {
                        Link("Open in browser", destination: Videos.watchURL(videoID))
                            .font(Theme.font(15, .medium))
                            .foregroundStyle(Theme.ink)
                            .underline()
                            .accessibilityLabel("Open video in browser")
                    }
                }
            }
        }
        .onChange(of: exercise.id) { mode = .model; phase = "" }
    }
}

/// How to do the move: why, setup, cues, mistakes, safety.
struct ExerciseInfo: View {
    let exercise: Exercise
    var showWhy = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showWhy {
                Text(exercise.why).foregroundStyle(Theme.soft)
            }
            section("Set up", exercise.setup, symbol: "1.circle")
            section("Do it", exercise.cues, symbol: "checkmark.circle")
            section("Avoid", exercise.mistakes, symbol: "xmark.circle")
            section("Safety", exercise.safety, symbol: "exclamationmark.shield")
        }
        .foregroundStyle(Theme.ink)
    }

    private func section(_ title: String, _ lines: [String], symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Caps(title, size: 13, color: Theme.ink)
            ForEach(lines, id: \.self) { line in
                Label {
                    Text(line).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: symbol).foregroundStyle(Theme.ink)
                }
            }
        }
    }
}
