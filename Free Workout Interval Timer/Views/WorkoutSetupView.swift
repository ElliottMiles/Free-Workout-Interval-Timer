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
    case customRestBetweenRounds

    var id: Self { self }
}

private struct IntervalDurationTarget: Identifiable {
    let index: Int
    let kind: CustomIntervalKind
    var id: Int { index }
}

struct WorkoutSetupView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \WorkoutPlan.sortOrder) private var allPlans: [WorkoutPlan]
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration

    let existingPlan: WorkoutPlan?
    /// Called instead of relying on the system back button's default
    /// "pop one level" behavior — always returns to the workouts list
    /// directly, however many Edit Workout screens happen to currently be
    /// stacked (e.g. one already open when a shared link gets imported on
    /// top of it). Defaults to a no-op so previews don't need to supply one.
    var onReturnToRoot: () -> Void = {}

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
    @State private var draggingIntervalIndex: Int?
    @State private var intervalRowFrames: [Int: CGRect] = [:]
    @State private var intervalDragOriginY: CGFloat?
    @State private var activeIntervalTarget: IntervalDurationTarget?
    @State private var showingDeleteConfirmation = false
    @State private var showingImportConfirmation = false
    @State private var showingIconPicker = false
    @State private var isDeleted = false
    @State private var shareErrorMessage: String?
    @FocusState private var isTextFieldFocused: Bool

    private var workoutSegments: [WorkoutSegment] {
        WorkoutBuilder.segments(for: draft.blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }

    private var totalWorkoutDuration: TimeInterval {
        draft.totalDuration(warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }

    @MainActor
    init(existingPlan: WorkoutPlan?, onReturnToRoot: @escaping () -> Void = {}) {
        self.existingPlan = existingPlan
        self.onReturnToRoot = onReturnToRoot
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

                    iconRow

                    sectionLabel("Mode").padding(.top, 8)
                    Picker("Mode", selection: customIntervalsModeBinding) {
                        Text("Structured").tag(false)
                        Text("Custom Intervals").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .tint(AppTheme.flare)

                    if draft.usesCustomIntervals {
                        importFromStructuredButton
                        customIntervalsSections
                    } else {
                        structuredSections
                    }

                    totalWorkoutTimeSection

                    remindersSection

                    workoutActionsSection
                }
                .padding()
                .padding(.bottom, 90)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .navigationTitle(existingPlan == nil ? "New Workout" : "Edit Workout")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .background(SwipeBackEnabler())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    isTextFieldFocused = false
                    onReturnToRoot()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.flare)
                }
                .accessibilityLabel("Back to My Workouts")
            }
        }
        .safeAreaInset(edge: .bottom) {
            bottomBar
        }
        .fullScreenCover(item: $startingBlueprint) { blueprint in
            ActiveWorkoutView(blueprint: blueprint, workoutName: draft.trimmedName, planID: persistedPlan?.id)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .workTime:
                DurationPickerSheet(title: "Work Time", duration: $draft.workDuration)
            case .restBetweenSets:
                DurationPickerSheet(title: "Rest Between Sets", duration: $draft.restBetweenSets, minuteRange: 0...5)
            case .restBetweenRounds:
                DurationPickerSheet(title: "Rest Between Rounds", duration: $draft.restBetweenRounds, minuteRange: 0...10)
            case .customRestBetweenRounds:
                DurationPickerSheet(title: "Rest Between Rounds", duration: $draft.customRestBetweenRounds, minuteRange: 0...10)
            }
        }
        .sheet(isPresented: $showingIconPicker) {
            WorkoutIconPickerSheet(selection: $draft.iconName, automaticSymbol: automaticIconSymbol)
        }
        .sheet(item: $activeReminderDay) { day in
            ReminderTimePickerSheet(title: "\(day.name) Reminder", time: reminderTimeBinding(for: day))
        }
        .sheet(item: $activeIntervalTarget) { target in
            DurationPickerSheet(
                title: target.kind == .work ? "Interval Duration" : "Rest Duration",
                duration: intervalDurationBinding(for: target.index),
                minuteRange: 0...15
            )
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
            guard !isDeleted else { return }
            performSave()
        }
        .alert("Delete \"\(draft.trimmedName)\"?", isPresented: $showingDeleteConfirmation) {
            Button("Delete", role: .destructive) {
                deleteAndDismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This can't be undone.")
        }
        .alert("Replace Custom Intervals?", isPresented: $showingImportConfirmation) {
            Button("Replace", role: .destructive) {
                draft.importCustomIntervalsFromStructure()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will replace your custom workout with a copy of the Structured one. This can't be undone.")
        }
        .alert(
            "Can't Share Workout",
            isPresented: Binding(
                get: { shareErrorMessage != nil },
                set: { if !$0 { shareErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(shareErrorMessage ?? "")
        }
    }

    // MARK: - Share / Delete

    @ViewBuilder
    private var workoutActionsSection: some View {
        if persistedPlan != nil {
            sectionLabel("Workout").padding(.top, 8)
            VStack(spacing: 14) {
                shareWorkoutRow

                Rectangle().fill(AppTheme.divider).frame(height: 1)

                Button {
                    isTextFieldFocused = false
                    showingDeleteConfirmation = true
                } label: {
                    HStack {
                        Text("Delete Workout")
                            .font(.system(.body, design: .rounded).weight(.semibold))
                            .foregroundStyle(.red)
                        Spacer()
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .themedCard()
        }
    }

    @ViewBuilder
    private var shareWorkoutRow: some View {
        switch WorkoutShareLink.result(for: draft.sharedPayload) {
        case .success(let shareURL):
            ShareLink(
                item: shareURL,
                subject: Text(draft.trimmedName),
                message: Text("Check out my \"\(draft.trimmedName)\" workout!")
            ) {
                HStack {
                    Text("Share Workout")
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        case .failure(let error):
            Button {
                isTextFieldFocused = false
                shareErrorMessage = error.localizedDescription
            } label: {
                HStack {
                    Text("Share Workout")
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func deleteAndDismiss() {
        isDeleted = true
        autosaveTask?.cancel()
        if let persistedPlan {
            WorkoutRepository.delete(persistedPlan, in: modelContext)
        }
        // Matches the home button, not a plain dismiss: if this screen was
        // stacked on top of another Edit Workout screen (e.g. imported while
        // one was already open), a plain dismiss would only pop back to
        // that one rather than the list.
        onReturnToRoot()
    }

    // MARK: - Structured mode

    @ViewBuilder
    private var structuredSections: some View {
        sectionLabel("Structure").padding(.top, 8)
        VStack(spacing: 14) {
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

        addRowButton("Exercise", tint: AppTheme.flare) {
            draft.addExercise()
        }
        .disabled(!draft.canAddExercise)
        .opacity(draft.canAddExercise ? 1 : 0.4)

        Text("Edit the name of each set here. Drag the handle to reorder, or tap − to delete.")
            .font(.footnote)
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 4)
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

    // MARK: - Custom Intervals mode

    private var customIntervalsModeBinding: Binding<Bool> {
        Binding(
            get: { draft.usesCustomIntervals },
            set: { newValue in
                isTextFieldFocused = false
                if newValue {
                    draft.seedCustomIntervalsFromSimpleStructureIfNeeded()
                }
                // Structured and Custom Intervals are independent
                // configurations that are both always kept up to date, so
                // switching is never destructive and needs no confirmation.
                draft.usesCustomIntervals = newValue
            }
        )
    }

    @ViewBuilder
    private var customIntervalsSections: some View {
        sectionLabel("Rounds").padding(.top, 8)
        VStack(spacing: 14) {
            Stepper(value: $draft.customNumberOfRounds, in: WorkoutDraft.roundsRange) {
                HStack {
                    Text("Rounds")
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Spacer()
                    ValueChip(text: "\(draft.customNumberOfRounds)")
                }
            }
            .onChange(of: draft.customNumberOfRounds) {
                isTextFieldFocused = false
            }

            if draft.customNumberOfRounds > 1 {
                Rectangle().fill(AppTheme.divider).frame(height: 1)
                DurationRow(label: "Rest Between Rounds", duration: draft.customRestBetweenRounds) {
                    isTextFieldFocused = false
                    activeSheet = .customRestBetweenRounds
                }
            }
        }
        .tint(AppTheme.flare)
        .themedCard()

        sectionLabel("Intervals").padding(.top, 8)
        VStack(spacing: 14) {
            ForEach(draft.customIntervals.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle().fill(AppTheme.divider).frame(height: 1)
                }
                customIntervalRow(at: index)
            }
        }
        .themedCard()
        .coordinateSpace(name: "customIntervalsList")
        .onPreferenceChange(CustomIntervalRowFramePreferenceKey.self) { intervalRowFrames = $0 }

        HStack(spacing: 10) {
            addRowButton("Exercise", tint: AppTheme.flare) {
                draft.customIntervals.append(CustomInterval(kind: .work, name: "", duration: 30))
            }
            addRowButton("Rest", tint: AppTheme.volt) {
                draft.customIntervals.append(CustomInterval(kind: .rest, name: "", duration: 15))
            }
        }

        Text("Each interval plays with its own exact duration — nothing is auto-inserted between them. Drag the handle to reorder.")
            .font(.footnote)
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 4)
    }

    @ViewBuilder
    private func customIntervalRow(at index: Int) -> some View {
        let interval = draft.customIntervals[index]
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(AppTheme.textFaint)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: CustomIntervalRowFramePreferenceKey.self,
                            value: [index: geo.frame(in: .named("customIntervalsList"))]
                        )
                    }
                )
                .gesture(customIntervalDragGesture(for: index))

            if interval.kind == .work {
                TextField(
                    "",
                    text: $draft.customIntervals[index].name,
                    prompt: Text("Interval \(index + 1)").foregroundStyle(AppTheme.textFaint)
                )
                .focused($isTextFieldFocused)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .tint(AppTheme.flare)
            } else {
                Text("Rest")
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
                Spacer()
            }

            Button {
                isTextFieldFocused = false
                activeIntervalTarget = IntervalDurationTarget(index: index, kind: interval.kind)
            } label: {
                ValueChip(text: interval.duration.minutesSecondsString)
            }
            .buttonStyle(.plain)

            Button {
                isTextFieldFocused = false
                draggingIntervalIndex = nil
                draft.customIntervals.remove(at: index)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(draft.customIntervals.count > 1 ? AppTheme.flare : AppTheme.textFaint)
            }
            .buttonStyle(.plain)
            .disabled(draft.customIntervals.count <= 1)
        }
        .opacity(draggingIntervalIndex == index ? 0.5 : 1)
    }

    private func intervalDurationBinding(for index: Int) -> Binding<TimeInterval> {
        Binding(
            get: { draft.customIntervals.indices.contains(index) ? draft.customIntervals[index].duration : 0 },
            set: { newValue in
                guard draft.customIntervals.indices.contains(index) else { return }
                draft.customIntervals[index].duration = newValue
            }
        )
    }

    /// Same approach as `exerciseDragGesture`, applied to the custom
    /// intervals list.
    private func customIntervalDragGesture(for index: Int) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("customIntervalsList"))
            .onChanged { value in
                if draggingIntervalIndex == nil {
                    isTextFieldFocused = false
                    draggingIntervalIndex = index
                    intervalDragOriginY = intervalRowFrames[index]?.midY
                }
                guard let sourceIndex = draggingIntervalIndex,
                      let originY = intervalDragOriginY else { return }

                let currentY = originY + value.translation.height
                if let targetIndex = intervalRowFrames.first(where: { $0.value.minY <= currentY && currentY <= $0.value.maxY })?.key,
                   targetIndex != sourceIndex {
                    draft.customIntervals.move(
                        fromOffsets: IndexSet(integer: sourceIndex),
                        toOffset: targetIndex > sourceIndex ? targetIndex + 1 : targetIndex
                    )
                    draggingIntervalIndex = targetIndex
                }
            }
            .onEnded { _ in
                draggingIntervalIndex = nil
                intervalDragOriginY = nil
            }
    }

    // MARK: - Shared sections

    /// A "+" button under an editable list. Fills whatever width it's given,
    /// so one spans the list's card and two side by side split it evenly.
    private func addRowButton(_ title: String, tint: Color, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            isTextFieldFocused = false
            action()
        } label: {
            Label(title, systemImage: "plus.circle.fill")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(tint.opacity(0.14), in: shape)
                .overlay(shape.strokeBorder(tint.opacity(0.4), lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(AddRowButtonStyle())
    }

    /// Shown under the mode picker on the Custom Intervals tab. Copies the
    /// Structured workout over the custom one, after a confirmation.
    private var importFromStructuredButton: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            isTextFieldFocused = false
            showingImportConfirmation = true
        } label: {
            Label("Import from Structured", systemImage: "square.and.arrow.down")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(AppTheme.flare)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(AppTheme.flare.opacity(0.14), in: shape)
                .overlay(shape.strokeBorder(AppTheme.flare.opacity(0.4), lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(AddRowButtonStyle())
        .padding(.top, 4)
    }

    @ViewBuilder
    private var totalWorkoutTimeSection: some View {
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

    @ViewBuilder
    private var remindersSection: some View {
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

    // MARK: - Icon

    /// The names the automatic icon is guessed from, besides the workout name.
    private var exerciseNamesForIcon: [String] {
        draft.usesCustomIntervals
            ? draft.customIntervals.filter { $0.kind == .work }.map(\.name)
            : draft.exerciseNames
    }

    private var automaticIconSymbol: String {
        WorkoutIcon.automaticSymbol(name: draft.trimmedName, exerciseNames: exerciseNamesForIcon)
    }

    private var iconRow: some View {
        Button {
            isTextFieldFocused = false
            showingIconPicker = true
        } label: {
            HStack(spacing: 14) {
                WorkoutIconBadge(
                    symbol: WorkoutIcon.symbol(custom: draft.iconName, name: draft.trimmedName, exerciseNames: exerciseNamesForIcon),
                    size: 40
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text("Icon")
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(draft.iconName == nil ? "Automatic" : "Custom")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(AppTheme.textFaint)
            }
            .themedCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .accessibilityLabel("Workout icon, \(draft.iconName == nil ? "automatic" : "custom")")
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
            // Save now rather than waiting out the autosave delay, so a
            // brand-new workout already exists (and can be logged and
            // replayed from Home) by the time it starts.
            autosaveTask?.cancel()
            performSave()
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

/// Dims while pressed, with no animation. These buttons move down as soon as
/// they add a row, and an animated press release (as in `.plain`) carries
/// that move along with it, leaving the button overlapping the new row.
private struct AddRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .transaction { $0.animation = nil }
    }
}

private struct ExerciseRowFramePreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]

    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private struct CustomIntervalRowFramePreferenceKey: PreferenceKey {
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
