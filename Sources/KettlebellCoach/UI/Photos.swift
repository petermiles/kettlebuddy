import SwiftUI

/// Start and end photos of a real person doing the move, from free-exercise-db
/// (github.com/yuhonas/free-exercise-db, public domain / Unlicense). Only moves with a close match are listed.
enum Photos {
    static let datasetIDs: [String: String] = [
        "goblet_squat": "Goblet_Squat",
        "supported_row": "One-Arm_Kettlebell_Row",
        "upper_trap_stretch": "Side_Neck_Stretch",
        "hip_flexor_stretch": "Kneeling_Hip_Flexor",
        "calf_stretch": "Calf_Stretch_Hands_Against_Wall",
        "one_arm_swing": "One-Arm_Kettlebell_Swings",
        "kb_clean": "One-Arm_Kettlebell_Clean",
        "kb_high_pull": "Kettlebell_Sumo_High_Pull",
        "romanian_deadlift": "Stiff-Legged_Dumbbell_Deadlift",
        "suitcase_deadlift": "Kettlebell_One-Legged_Deadlift",
        "kb_glute_bridge": "Butt_Lift_Bridge",
        "rack_front_squat": "Front_Squats_With_Two_Kettlebells",
        "goblet_reverse_lunge": "Dumbbell_Rear_Lunge",
        "goblet_step_up": "Dumbbell_Step_Ups",
        "floor_press": "One-Arm_Kettlebell_Floor_Press",
        "strict_press": "Alternating_Kettlebell_Press",
        "push_press": "One-Arm_Kettlebell_Push_Press",
        "two_hand_row": "Two-Arm_Kettlebell_Row",
        "single_arm_row": "Alternating_Kettlebell_Row",
        "kb_pullover": "Bent-Arm_Dumbbell_Pullover",
        "upright_row": "Standing_Dumbbell_Upright_Row",
        "farmer_carry": "Farmers_Walk",
        "figure_8": "Kettlebell_Figure_8",
        "russian_twist": "Russian_Twist",
        "dead_bug_bell": "Dead_Bug",
        "turkish_get_up": "Kettlebell_Turkish_Get-Up_Lunge_style",
        "windmill": "Kettlebell_Windmill",
        "goblet_thruster": "Kettlebell_Thruster",
    ]

    /// Photo `index` (0 = start position, 1 = end position) for an exercise, if there is one.
    static func url(for exerciseID: String, index: Int) -> URL? {
        datasetIDs[exerciseID].flatMap {
            URL(string: "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/\($0)/\(index).jpg")
        }
    }
}

/// Cross-fades between the start and end photo every couple of seconds.
struct PhotoView: View {
    let exerciseID: String
    static let interval = 1.8

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.interval)) { context in
            let showing = Int(context.date.timeIntervalSinceReferenceDate / Self.interval) % 2
            ZStack {
                Color(white: 0.12)
                ForEach(0..<2, id: \.self) { index in
                    AsyncImage(url: Photos.url(for: exerciseID, index: index)) { phase in
                        switch phase {
                        case .success(let image): image.resizable().scaledToFit()
                        case .failure: Text("Photo unavailable offline").foregroundStyle(.secondary)
                        default: ProgressView()
                        }
                    }
                    .opacity(index == showing ? 1 : 0)
                }
                Text(showing == 0 ? "Start" : "End")
                    .font(.title2.bold())
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(.white)
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
            .animation(.easeInOut(duration: 0.5), value: showing)
        }
    }
}
