//
//  WorkoutSetupView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData

struct WorkoutSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WorkoutPlan.sortOrder) private var allPlans: [WorkoutPlan]
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration

    let existingPlan: WorkoutPlan?

    @State private var draft: WorkoutDraft
    @State private var startingBlueprint: WorkoutBlueprint?
    @FocusState private var isTextFieldFocused: Bool

    @MainActor
    init(existingPlan: WorkoutPlan?) {
        self.existingPlan = existingPlan
        _draft = State(initialValue: existingPlan.map(WorkoutDraft.init(plan:)) ?? WorkoutDraft())
    }

    var body: some View {
        Form {
            Section("Workout Name") {
                TextField("e.g. Leg Day", text: $draft.name)
                    .focused($isTextFieldFocused)
            }

            Section("Structure") {
                Stepper("Exercises: \(draft.numberOfSets)", value: $draft.numberOfSets, in: WorkoutDraft.setsRange)
                    .onChange(of: draft.numberOfSets) {
                        draft.syncExerciseNamesCount()
                        isTextFieldFocused = false
                    }
                Stepper("Rounds: \(draft.numberOfRounds)", value: $draft.numberOfRounds, in: WorkoutDraft.roundsRange)
                    .onChange(of: draft.numberOfRounds) {
                        isTextFieldFocused = false
                    }
                Text("\(draft.numberOfSets * draft.numberOfRounds) total exercises")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Timing") {
                DurationWheelField(title: "Work Time", duration: $draft.workDuration)
                    .onChange(of: draft.workDuration) {
                        isTextFieldFocused = false
                    }
                DurationWheelField(title: "Rest Between Sets", duration: $draft.restBetweenSets, minuteRange: 0...5)
                    .onChange(of: draft.restBetweenSets) {
                        isTextFieldFocused = false
                    }
                DurationWheelField(title: "Rest Between Rounds", duration: $draft.restBetweenRounds, minuteRange: 0...10)
                    .onChange(of: draft.restBetweenRounds) {
                        isTextFieldFocused = false
                    }
            }

            Section {
                ForEach(draft.exerciseNames.indices, id: \.self) { index in
                    TextField("Set \(index + 1)", text: $draft.exerciseNames[index])
                        .focused($isTextFieldFocused)
                }
            } header: {
                Text("Exercises")
            } footer: {
                Text("Same circuit repeats every round. Leave a field blank to just show \"Set 1\", \"Set 2\", etc.")
            }

            Section {
                LabeledContent("Total workout time", value: draft.totalDuration(warmupDuration: warmupDuration, cooldownDuration: cooldownDuration).approximateDurationString)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(existingPlan == nil ? "New Workout" : "Edit Workout")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            bottomBar
        }
        .fullScreenCover(item: $startingBlueprint) { blueprint in
            ActiveWorkoutView(blueprint: blueprint)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button {
                save()
            } label: {
                Text("Save")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(!draft.isValidForSave)

            Button {
                startingBlueprint = draft.blueprint
            } label: {
                Text("Start Workout")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!draft.isValidForStart)
        }
        .padding()
        .background(.bar)
    }

    private func save() {
        if let existingPlan {
            WorkoutRepository.update(existingPlan, with: draft, in: modelContext)
        } else {
            let sortOrder = (allPlans.map(\.sortOrder).max() ?? -1) + 1
            WorkoutRepository.createPlan(from: draft, sortOrder: sortOrder, in: modelContext)
        }
        dismiss()
    }
}

#Preview {
    NavigationStack {
        WorkoutSetupView(existingPlan: nil)
    }
    .modelContainer(for: WorkoutPlan.self, inMemory: true)
}
