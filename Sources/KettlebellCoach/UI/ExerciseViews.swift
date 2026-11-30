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
                            .font(.title2.bold())
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)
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
            .clipShape(RoundedRectangle(cornerRadius: 14))

            HStack {
                Picker("View", selection: $mode) {
                    ForEach(modes, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: CGFloat(modes.count) * 62)
                .opacity(modes.count > 1 ? 1 : 0)
                .accessibilityLabel("Show 3D figure, photos or video")

                Spacer()
                switch mode {
                case .model:
                    Text("Drag to rotate").font(.system(size: 14)).foregroundStyle(Color.primary.opacity(0.7)).lineLimit(1)
                        .layoutPriority(-1) // first thing to truncate when the pane is narrow
                    Picker("Speed", selection: $speed) {
                        Text("¼×").tag(0.25)
                        Text("½×").tag(0.5)
                        Text("1×").tag(1.0)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 120)
                    .accessibilityLabel("Animation speed")
                    Button(paused ? "Play" : "Pause") { paused.toggle() }
                        .accessibilityLabel(paused ? "Play animation" : "Pause animation")
                case .photos:
                    Text("Photos: free-exercise-db").font(.system(size: 14)).foregroundStyle(Color.primary.opacity(0.7)).lineLimit(1)
                case .video:
                    if let videoID {
                        Link("Open in browser", destination: Videos.watchURL(videoID))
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
                Text(exercise.why).foregroundStyle(Color.primary.opacity(0.7))
            }
            section("Set up", exercise.setup, symbol: "1.circle", color: .blue)
            section("Do it", exercise.cues, symbol: "checkmark.circle", color: .green)
            section("Avoid", exercise.mistakes, symbol: "xmark.circle", color: .orange)
            section("Safety", exercise.safety, symbol: "exclamationmark.shield", color: .red)
        }
    }

    private func section(_ title: String, _ lines: [String], symbol: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            ForEach(lines, id: \.self) { line in
                Label {
                    Text(line).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: symbol).foregroundStyle(color)
                }
            }
        }
    }
}
