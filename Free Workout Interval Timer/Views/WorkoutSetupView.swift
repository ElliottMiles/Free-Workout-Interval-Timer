//
//  WorkoutSetupView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData
import UIKit
import UserNotifications

private enum TimingSheet: Identifiable, Hashable {
    case workTime
    case restBetweenSets
    case restBetweenRounds

    var id: Self { self }
}

struct WorkoutSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \WorkoutPlan.sortOrder) private var allPlans: [WorkoutPlan]
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration

    let existingPlan: WorkoutPlan?

    @State private var draft: WorkoutDraft
    @State private var persistedPlan: WorkoutPlan?
    @State private var autosaveTask: Task<Void, Never>?
    @State private var startingBlueprint: WorkoutBlueprint?
    @State private var activeSheet: TimingSheet?
    @State private var isBreakdownExpanded = false
    @State private var draggingExerciseIndex: Int?
    @State private var exerciseRowFrames: [Int: CGRect] = [:]
    @State private var exerciseDragOriginY: CGFloat?
    @State private var activeReminderDay: Weekday?
    @State private var notificationAuthorizationStatus: UNAuthorizationStatus = .notDetermined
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
        _persistedPlan = State(initialValue: existingPlan)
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
                                    .background(
                                        GeometryReader { geo in
                                            Color.clear.preference(
                                                key: ExerciseRowFramePreferenceKey.self,
                                                value: [index: geo.frame(in: .named("exercisesList"))]
                                            )
                                        }
                                    )
                                    .gesture(exerciseDragGesture(for: index))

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
                        }
                    }
                    .themedCard()
                    .coordinateSpace(name: "exercisesList")
                    .onPreferenceChange(ExerciseRowFramePreferenceKey.self) { exerciseRowFrames = $0 }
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

                    sectionLabel("Reminders").padding(.top, 8)
                    VStack(spacing: 14) {
                        ForEach(Weekday.allCases) { day in
                            if day != .sunday {
                                Rectangle().fill(AppTheme.divider).frame(height: 1)
                            }
                            HStack(spacing: 12) {
                                Text(day.name)
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                Spacer()

                                if let time = draft.reminders[day.rawValue] {
                                    Button {
                                        isTextFieldFocused = false
                                        activeReminderDay = day
                                    } label: {
                                        HStack(spacing: 6) {
                                            ValueChip(text: time.displayString)
                                            Image(systemName: "chevron.right")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(AppTheme.textFaint)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }

                                Toggle("", isOn: reminderEnabledBinding(for: day))
                                    .labelsHidden()
                                    .tint(AppTheme.flare)
                            }
                        }
                    }
                    .themedCard()

                    if notificationAuthorizationStatus == .denied {
                        notificationsOffBanner
                    }

                    Text("Pick any days you'd like a nudge to work out. Tap the time to change it.")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)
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
        .sheet(item: $activeReminderDay) { day in
            ReminderTimePickerSheet(title: "\(day.name) Reminder", time: reminderTimeBinding(for: day))
        }
        .task {
            await refreshNotificationAuthorizationStatus()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await refreshNotificationAuthorizationStatus() }
            }
        }
        .onChange(of: draft) { _, _ in
            scheduleAutosave()
        }
        .onDisappear {
            // Flush immediately on exit instead of waiting out the debounce,
            // so navigating away right after a change never loses it.
            autosaveTask?.cancel()
            performSave()
        }
    }

    private var notificationsOffBanner: some View {
        Button {
            openNotificationSettings()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "bell.slash.fill")
                    .foregroundStyle(AppTheme.flare)
                Text("Notifications are off. Enable them in Settings to receive reminders.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textFaint)
            }
            .padding(12)
            .background(AppTheme.flare.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(AppTheme.flare.opacity(0.4), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func refreshNotificationAuthorizationStatus() async {
        notificationAuthorizationStatus = await ReminderScheduler.authorizationStatus()
    }

    private func reminderTimeBinding(for day: Weekday) -> Binding<ReminderTime> {
        Binding(
            get: { draft.reminders[day.rawValue] ?? .defaultTime },
            set: { draft.reminders[day.rawValue] = $0 }
        )
    }

    private func reminderEnabledBinding(for day: Weekday) -> Binding<Bool> {
        Binding(
            get: { draft.reminders[day.rawValue] != nil },
            set: { isOn in
                isTextFieldFocused = false
                if isOn {
                    draft.reminders[day.rawValue] = .defaultTime
                    activeReminderDay = day
                    Task {
                        await ReminderScheduler.requestAuthorizationIfNeeded()
                        await refreshNotificationAuthorizationStatus()
                    }
                } else {
                    draft.reminders[day.rawValue] = nil
                }
            }
        )
    }

    private func openNotificationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    /// A plain SwiftUI gesture (rather than the system onDrag/onDrop
    /// machinery) so `.onEnded` is guaranteed to fire the instant the finger
    /// lifts, regardless of where — no dependence on hitting a drop target,
    /// so the dimmed "dragging" state can never get stuck.
    private func exerciseDragGesture(for index: Int) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("exercisesList"))
            .onChanged { value in
                if draggingExerciseIndex == nil {
                    isTextFieldFocused = false
                    draggingExerciseIndex = index
                    exerciseDragOriginY = exerciseRowFrames[index]?.midY
                }
                guard let sourceIndex = draggingExerciseIndex,
                      let originY = exerciseDragOriginY else { return }

                // originY is captured once, at the start of this drag, and
                // never moves — value.translation is always relative to that
                // same starting touch point, so this is the finger's true
                // current position regardless of how many swaps have
                // happened so far. Recomputing the origin from the row's
                // post-swap slot on every change (the previous bug) double-
                // counts the translation and cascades the item to one end
                // of the list almost instantly.
                let currentY = originY + value.translation.height
                if let targetIndex = exerciseRowFrames.first(where: { $0.value.minY <= currentY && currentY <= $0.value.maxY })?.key,
                   targetIndex != sourceIndex {
                    draft.exerciseNames.move(
                        fromOffsets: IndexSet(integer: sourceIndex),
                        toOffset: targetIndex > sourceIndex ? targetIndex + 1 : targetIndex
                    )
                    draggingExerciseIndex = targetIndex
                }
            }
            .onEnded { _ in
                draggingExerciseIndex = nil
                exerciseDragOriginY = nil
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
        Button("Start Workout") {
            startingBlueprint = draft.blueprint
        }
        .buttonStyle(GlowButtonStyle())
        .disabled(!draft.isValidForStart)
        .opacity(draft.isValidForStart ? 1 : 0.4)
        .padding()
        .background(AppTheme.background)
    }

    /// Debounces autosave so rapid edits (e.g. typing a name) collapse into
    /// one write instead of rebuilding the whole plan on every keystroke.
    private func scheduleAutosave() {
        autosaveTask?.cancel()
        autosaveTask = Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            performSave()
        }
    }

    private func performSave() {
        if let persistedPlan {
            WorkoutRepository.update(persistedPlan, with: draft, in: modelContext)
        } else if draft.isValidForSave {
            let sortOrder = (allPlans.map(\.sortOrder).max() ?? -1) + 1
            persistedPlan = WorkoutRepository.createPlan(from: draft, sortOrder: sortOrder, in: modelContext)
        }
    }
}

private struct ExerciseRowFramePreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]

    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

#Preview {
    NavigationStack {
        WorkoutSetupView(existingPlan: nil)
    }
    .modelContainer(for: WorkoutPlan.self, inMemory: true)
    .preferredColorScheme(.dark)
}
