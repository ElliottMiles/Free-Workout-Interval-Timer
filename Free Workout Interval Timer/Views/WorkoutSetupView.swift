//
//  WorkoutSetupView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

private enum TimingSheet: Identifiable, Hashable {
    case workTime
    case restBetweenSets
    case restBetweenRounds

    var id: Self { self }
}

struct WorkoutSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WorkoutPlan.sortOrder) private var allPlans: [WorkoutPlan]
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration

    let existingPlan: WorkoutPlan?

    @State private var draft: WorkoutDraft
    @State private var startingBlueprint: WorkoutBlueprint?
    @State private var activeSheet: TimingSheet?
    @State private var isBreakdownExpanded = false
    @State private var draggingExerciseIndex: Int?
    @FocusState private var isTextFieldFocused: Bool

    private var workoutSegments: [WorkoutSegment] {
        WorkoutBuilder.segments(for: draft.blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }

    private var totalWorkoutDuration: TimeInterval {
        draft.totalDuration(warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }

    @MainActor
    init(existingPlan: WorkoutPlan?) {
        self.existingPlan = existingPlan
        _draft = State(initialValue: existingPlan.map(WorkoutDraft.init(plan:)) ?? WorkoutDraft())
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    sectionLabel("Workout Name")
                    TextField("", text: $draft.name, prompt: Text("e.g. Leg Day").foregroundStyle(AppTheme.textFaint))
                        .focused($isTextFieldFocused)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .tint(AppTheme.flare)
                        .themedCard()

                    sectionLabel("Structure").padding(.top, 8)
                    VStack(spacing: 14) {
                        Stepper(value: $draft.numberOfSets, in: WorkoutDraft.setsRange) {
                            HStack {
                                Text("Exercises")
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                ValueChip(text: "\(draft.numberOfSets)")
                            }
                        }
                        .onChange(of: draft.numberOfSets) {
                            draft.syncExerciseNamesCount()
                            isTextFieldFocused = false
                        }

                        Rectangle().fill(AppTheme.divider).frame(height: 1)

                        Stepper(value: $draft.numberOfRounds, in: WorkoutDraft.roundsRange) {
                            HStack {
                                Text("Rounds")
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                Spacer()
                                ValueChip(text: "\(draft.numberOfRounds)")
                            }
                        }
                        .onChange(of: draft.numberOfRounds) {
                            isTextFieldFocused = false
                        }
                    }
                    .tint(AppTheme.flare)
                    .themedCard()

                    Text("\(draft.numberOfSets * draft.numberOfRounds) total exercises")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)

                    sectionLabel("Timing").padding(.top, 8)
                    VStack(spacing: 14) {
                        DurationRow(label: "Work Time", duration: draft.workDuration) {
                            isTextFieldFocused = false
                            activeSheet = .workTime
                        }
                        Rectangle().fill(AppTheme.divider).frame(height: 1)
                        DurationRow(label: "Rest Between Sets", duration: draft.restBetweenSets) {
                            isTextFieldFocused = false
                            activeSheet = .restBetweenSets
                        }
                        if draft.numberOfRounds > 1 {
                            Rectangle().fill(AppTheme.divider).frame(height: 1)
                            DurationRow(label: "Rest Between Rounds", duration: draft.restBetweenRounds) {
                                isTextFieldFocused = false
                                activeSheet = .restBetweenRounds
                            }
                        }
                    }
                    .themedCard()

                    sectionLabel("Exercises").padding(.top, 8)
                    VStack(spacing: 14) {
                        ForEach(draft.exerciseNames.indices, id: \.self) { index in
                            if index > 0 {
                                Rectangle().fill(AppTheme.divider).frame(height: 1)
                            }
                            HStack(spacing: 12) {
                                Image(systemName: "line.3.horizontal")
                                    .foregroundStyle(AppTheme.textFaint)
                                    .frame(width: 24, height: 24)
                                    .contentShape(Rectangle())
                                    .onDrag {
                                        draggingExerciseIndex = index
                                        return NSItemProvider(object: "\(index)" as NSString)
                                    }

                                TextField(
                                    "",
                                    text: $draft.exerciseNames[index],
                                    prompt: Text("Set \(index + 1)").foregroundStyle(AppTheme.textFaint)
                                )
                                .focused($isTextFieldFocused)
                                .font(.system(.body, design: .rounded).weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                                .tint(AppTheme.flare)

                                Button {
                                    isTextFieldFocused = false
                                    draggingExerciseIndex = nil
                                    draft.deleteExercise(at: index)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(draft.exerciseNames.count > 1 ? AppTheme.flare : AppTheme.textFaint)
                                }
                                .buttonStyle(.plain)
                                .disabled(draft.exerciseNames.count <= 1)
                            }
                            .opacity(draggingExerciseIndex == index ? 0.5 : 1)
                            .onDrop(
                                of: [.text],
                                delegate: ExerciseReorderDropDelegate(
                                    targetIndex: index,
                                    exerciseNames: $draft.exerciseNames,
                                    draggingIndex: $draggingExerciseIndex
                                )
                            )
                        }
                    }
                    .themedCard()
                    Text("Edit the name of each set here. Drag the handle to reorder, or tap − to delete.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)

                    DisclosureGroup(isExpanded: $isBreakdownExpanded) {
                        VStack(spacing: 10) {
                            ForEach(Array(workoutSegments.enumerated()), id: \.offset) { _, segment in
                                HStack(spacing: 10) {
                                    Circle()
                                        .fill(segment.phase == .work ? AppTheme.flare : AppTheme.volt)
                                        .frame(width: 8, height: 8)
                                    Text(segment.title)
                                        .font(.system(.subheadline, design: .rounded).weight(.medium))
                                        .foregroundStyle(AppTheme.textPrimary)
                                    Spacer()
                                    Text(segment.duration.minutesSecondsString)
                                        .font(.subheadline)
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.textSecondary)
                                }
                            }
                        }
                        .padding(.top, 12)
                    } label: {
                        HStack {
                            Text("Total Workout Time")
                                .font(.system(.body, design: .rounded).weight(.semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            ValueChip(text: totalWorkoutDuration.exactDurationString)
                        }
                    }
                    .tint(AppTheme.textPrimary)
                    .themedCard()
                    .padding(.top, 8)
                }
                .padding()
                .padding(.bottom, 90)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .navigationTitle(existingPlan == nil ? "New Workout" : "Edit Workout")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            bottomBar
        }
        .fullScreenCover(item: $startingBlueprint) { blueprint in
            ActiveWorkoutView(blueprint: blueprint)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .workTime:
                DurationPickerSheet(title: "Work Time", duration: $draft.workDuration)
            case .restBetweenSets:
                DurationPickerSheet(title: "Rest Between Sets", duration: $draft.restBetweenSets, minuteRange: 0...5)
            case .restBetweenRounds:
                DurationPickerSheet(title: "Rest Between Rounds", duration: $draft.restBetweenRounds, minuteRange: 0...10)
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(.caption, design: .rounded).weight(.bold))
            .tracking(1)
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 4)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button("Save") {
                save()
            }
            .buttonStyle(OutlinedButtonStyle())
            .disabled(!draft.isValidForSave)
            .opacity(draft.isValidForSave ? 1 : 0.4)

            Button("Start Workout") {
                startingBlueprint = draft.blueprint
            }
            .buttonStyle(GlowButtonStyle())
            .disabled(!draft.isValidForStart)
            .opacity(draft.isValidForStart ? 1 : 0.4)
        }
        .padding()
        .background(AppTheme.background)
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

private struct ExerciseReorderDropDelegate: DropDelegate {
    let targetIndex: Int
    @Binding var exerciseNames: [String]
    @Binding var draggingIndex: Int?

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingIndex = nil
        return true
    }

    func dropEntered(info: DropInfo) {
        guard let draggingIndex,
              draggingIndex != targetIndex,
              exerciseNames.indices.contains(draggingIndex),
              exerciseNames.indices.contains(targetIndex) else { return }

        exerciseNames.move(
            fromOffsets: IndexSet(integer: draggingIndex),
            toOffset: targetIndex > draggingIndex ? targetIndex + 1 : targetIndex
        )
        self.draggingIndex = targetIndex
    }
}

#Preview {
    NavigationStack {
        WorkoutSetupView(existingPlan: nil)
    }
    .modelContainer(for: WorkoutPlan.self, inMemory: true)
    .preferredColorScheme(.dark)
}
