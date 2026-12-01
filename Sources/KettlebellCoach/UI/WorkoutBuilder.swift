import SwiftUI

/// Sheet for building (or editing) your own workout: pick moves on the left, set them up on the right.
struct WorkoutBuilder: View {
    let store: Store
    @State private var draft: CustomWorkout
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    init(store: Store, workout: CustomWorkout) {
        self.store = store
        _draft = State(initialValue: workout)
    }

    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty && !draft.items.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                TextField("Workout name", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
                    .font(.title3)
                    .frame(maxWidth: 360)
                Spacer()
                if !draft.items.isEmpty {
                    Text("\(draft.items.count) move\(draft.items.count == 1 ? "" : "s") · about \(draft.estimatedMinutes) min")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            Divider()
            HStack(spacing: 0) {
                library.frame(width: 340)
                Divider()
                workout.frame(maxWidth: .infinity)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    draft.name = draft.name.trimmingCharacters(in: .whitespaces)
                    store.saveCustomWorkout(draft)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding(16)
        }
        .frame(width: 900, height: 700)
    }

    // MARK: Exercise list

    private var library: some View {
        VStack(spacing: 0) {
            TextField("Search exercises", text: $query)
                .textFieldStyle(.roundedBorder)
                .padding(12)
            let q = query.trimmingCharacters(in: .whitespaces)
            List {
                ForEach(ExerciseCategory.allCases, id: \.self) { category in
                    let matches = Library.all
                        .filter { $0.category == category && (q.isEmpty || $0.name.localizedCaseInsensitiveContains(q)) }
                        .sorted { ($0.level, $0.name) < ($1.level, $1.name) }
                    if !matches.isEmpty {
                        Section(category.rawValue) {
                            ForEach(matches) { e in libraryRow(e) }
                        }
                    }
                }
            }
        }
    }

    private func libraryRow(_ e: Exercise) -> some View {
        let added = draft.items.contains { $0.exerciseID == e.id }
        return HStack(spacing: 8) {
            Text(e.name)
            Text(e.level.label).font(.caption2).foregroundStyle(.secondary)
                .padding(.horizontal, 6).padding(.vertical, 1)
                .background(.quaternary, in: Capsule())
            Spacer()
            Button {
                draft.items.append(CustomItem(e, progress: store.progress))
            } label: {
                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(added ? Color.green : Color.orange)
            }
            .buttonStyle(.borderless)
            .disabled(added)
            .help(added ? "Already in your workout" : "Add to your workout")
        }
    }

    // MARK: Workout items

    private var workout: some View {
        Group {
            if draft.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "plus.circle").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Add moves from the list").font(.headline)
                    Text("Tap + next to an exercise. Then set the sets, reps and weight here.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach($draft.items) { $item in
                            itemRow($item)
                        }
                    }
                    .padding(16)
                }
            }
        }
    }

    private func itemRow(_ item: Binding<CustomItem>) -> some View {
        let id = item.wrappedValue.id
        let index = draft.items.firstIndex { $0.id == id } ?? 0
        return GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.wrappedValue.exercise?.name ?? "Removed exercise").font(.headline)
                    Spacer()
                    Button { move(id, by: -1) } label: { Image(systemName: "chevron.up") }
                        .disabled(index == 0)
                    Button { move(id, by: 1) } label: { Image(systemName: "chevron.down") }
                        .disabled(index == draft.items.count - 1)
                    Button { draft.items.removeAll { $0.id == id } } label: { Image(systemName: "trash") }
                        .help("Remove from workout")
                }
                .buttonStyle(.borderless)
                if let e = item.wrappedValue.exercise {
                    HStack(spacing: 18) {
                        Stepper(value: item.sets, in: 1...10) {
                            Text("Sets: \(item.wrappedValue.sets)").monospacedDigit()
                        }
                        if e.timed {
                            Stepper(value: item.amount, in: 10...120, step: 5) {
                                Text("Seconds: \(item.wrappedValue.amount)").monospacedDigit()
                            }
                        } else {
                            Stepper(value: item.amount, in: 1...50) {
                                Text("Reps: \(item.wrappedValue.amount)").monospacedDigit()
                            }
                        }
                        if e.perSide { Text("each side").foregroundStyle(.secondary) }
                        if e.kind == .bell {
                            Picker("Weight", selection: weightBinding(item, e)) {
                                ForEach(0...Kettlebell.maxIndex, id: \.self) { i in
                                    Text(Kettlebell.label(i)).tag(i)
                                }
                            }
                            .frame(width: 170)
                        }
                        Spacer()
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func weightBinding(_ item: Binding<CustomItem>, _ e: Exercise) -> Binding<Int> {
        Binding(
            get: { item.wrappedValue.weightIndex ?? Kettlebell.startIndex(e.startWeight) },
            set: { item.wrappedValue.weightIndex = $0 }
        )
    }

    private func move(_ id: UUID, by delta: Int) {
        guard let i = draft.items.firstIndex(where: { $0.id == id }), draft.items.indices.contains(i + delta) else { return }
        draft.items.swapAt(i, i + delta)
    }
}
