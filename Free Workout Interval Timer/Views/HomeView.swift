//
//  HomeView.swift
//  Free Workout Interval Timer
//
//  The app's front door: a Quick Start card that replays the last workout,
//  My Workouts, and a This week summary. Owns the navigation stack (so My
//  Workouts, History and the workout editor all sit on top of it), the
//  settings sheet, reminder syncing, and importing shared workout links.
//

import SwiftUI
import SwiftData

/// Everything that can be pushed on top of Home.
enum HomeRoute: Hashable {
    case workouts
    case history
    case allSessions
    case newWorkout
    case plan(WorkoutPlan)
}

private struct QuickStartLaunch: Identifiable {
    let id = UUID()
    let blueprint: WorkoutBlueprint
    let name: String
    let planID: UUID
}

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \WorkoutPlan.sortOrder) private var plans: [WorkoutPlan]
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    @AppStorage(AppSettingsKeys.lastStartedWorkoutID) private var lastStartedWorkoutID = ""
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration

    @State private var path: [HomeRoute] = []
    @State private var showingSettings = false
    @State private var quickStart: QuickStartLaunch?
    @State private var importErrorMessage: String?

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Rectangle()
                    .fill(WorkoutMood.work.background)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        header
                            .padding(.bottom, 8)
                        quickStartCard
                        myWorkoutsCard
                        thisWeekCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle("Home")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HomeRoute.self) { route in
                destination(for: route)
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        .fullScreenCover(item: $quickStart) { launch in
            ActiveWorkoutView(blueprint: launch.blueprint, workoutName: launch.name, planID: launch.planID)
        }
        .task {
            await ReminderScheduler.resyncAll(in: modelContext)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await ReminderScheduler.resyncAll(in: modelContext) }
            }
        }
        .onOpenURL { url in
            // The custom-scheme fallback — the landing page's manual
            // "Open in App" button, for whenever Universal Links haven't
            // intercepted (app not installed yet, or the domain
            // association isn't verified yet).
            importWorkout(from: url)
        }
        .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
            // The primary path: a Universal Link that iOS intercepted and
            // handed straight to the app before any webpage ever loaded.
            guard let url = activity.webpageURL else { return }
            importWorkout(from: url)
        }
        .alert(
            "Couldn't Import Workout",
            isPresented: Binding(
                get: { importErrorMessage != nil },
                set: { if !$0 { importErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importErrorMessage ?? "")
        }
    }

    // MARK: Navigation

    @ViewBuilder
    private func destination(for route: HomeRoute) -> some View {
        switch route {
        case .workouts:
            SavedWorkoutsListView(onNewWorkout: { path.append(.newWorkout) }, onHome: { path = [] })
        case .history:
            HistoryView()
        case .allSessions:
            AllSessionsView()
        case .newWorkout:
            WorkoutSetupView(existingPlan: nil, onReturnToRoot: resetToWorkouts)
        case .plan(let plan):
            WorkoutSetupView(existingPlan: plan, onReturnToRoot: resetToWorkouts)
        }
    }

    /// Clears every way an Edit Workout screen could currently be pushed —
    /// regardless of whether it (or anything stacked above it) got there by
    /// tapping a row, tapping New Workout, or importing a shared link —
    /// dropping straight back to the My Workouts list. Each Edit Workout
    /// screen that gets torn down as a result still runs its own existing
    /// autosave-on-disappear, so nothing in them gets lost.
    private func resetToWorkouts() {
        path = [.workouts]
    }

    private func importWorkout(from url: URL) {
        do {
            let payload = try WorkoutShareLink.payload(from: url)
            let uniqueName = WorkoutRepository.uniqueName(for: payload.name, avoiding: plans.map(\.name))
            let draft = WorkoutDraft(sharedPayload: payload, name: uniqueName)
            let newPlan = WorkoutRepository.createPlan(from: draft, sortOrder: nextSortOrder(), in: modelContext)
            // Push through the navigation path so it always slides in on top
            // of whatever is open, even another imported workout (a separate
            // "imported plan" destination wouldn't re-present while its
            // previous screen was still showing). From anywhere that isn't
            // already inside My Workouts, that list goes underneath so Back
            // lands on it.
            var newPath = path
            if !newPath.contains(.workouts) {
                newPath = [.workouts]
            }
            newPath.append(.plan(newPlan))
            path = newPath
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }

    private func nextSortOrder() -> Int {
        (plans.map(\.sortOrder).max() ?? -1) + 1
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting)
                    .font(.system(.subheadline, design: .rounded).weight(.medium))
                    .foregroundStyle(AppTheme.textSecondary)
                Text("Workout Timer")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 19))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(AppTheme.surface)
                            .overlay(Circle().strokeBorder(AppTheme.surfaceBorder, lineWidth: 1))
                    )
            }
            .buttonStyle(CardPressStyle(scale: 0.94))
            .accessibilityLabel("Settings")
        }
    }

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 4..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    // MARK: Quick Start

    /// The workout last started, if it still exists; otherwise the most
    /// recently logged one that still exists; otherwise the first in the list.
    private var quickStartPlan: WorkoutPlan? {
        if let id = UUID(uuidString: lastStartedWorkoutID),
           let plan = plans.first(where: { $0.id == id }) {
            return plan
        }
        for session in sessions {
            if let id = session.planID, let plan = plans.first(where: { $0.id == id }) {
                return plan
            }
        }
        return plans.first
    }

    @ViewBuilder
    private var quickStartCard: some View {
        if let plan = quickStartPlan {
            let rounds = plan.roundCount
            let duration = plan.totalDuration(warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
            let lastDone = sessions.first(where: { $0.planID == plan.id })?.startedAt

            Button {
                start(plan)
            } label: {
                QuickStartCardLabel(
                    tag: "Quick Start",
                    title: plan.name,
                    detail: "\(rounds) \(rounds == 1 ? "round" : "rounds") · \(duration.approximateDurationString)",
                    footnote: lastDone.map { HistoryFormat.lastDoneLabel(for: $0) } ?? "Ready when you are",
                    icon: "play.fill"
                )
            }
            .buttonStyle(CardPressStyle())
            .accessibilityLabel("Quick Start, \(plan.name)")
            .accessibilityHint("Starts this workout now")
        } else {
            Button {
                path = [.workouts, .newWorkout]
            } label: {
                QuickStartCardLabel(
                    tag: "Get Started",
                    title: "Create your first workout",
                    detail: "Set up your own intervals",
                    footnote: nil,
                    icon: "plus"
                )
            }
            .buttonStyle(CardPressStyle())
        }
    }

    private func start(_ plan: WorkoutPlan) {
        // A saved workout should always be startable, but if it somehow
        // isn't (e.g. no exercises), open it for editing instead of
        // launching an empty timer.
        guard WorkoutDraft(plan: plan).isValidForStart else {
            path = [.workouts, .plan(plan)]
            return
        }
        quickStart = QuickStartLaunch(blueprint: plan.blueprint, name: plan.name, planID: plan.id)
    }

    // MARK: My Workouts

    private var myWorkoutsCard: some View {
        NavigationLink(value: HomeRoute.workouts) {
            HStack(spacing: 14) {
                Image(systemName: "list.bullet")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(AppTheme.flare)
                    .frame(width: 46, height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(AppTheme.flare.opacity(0.16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(AppTheme.flare.opacity(0.35), lineWidth: 1)
                            )
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text("My Workouts")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(workoutCountText)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(AppTheme.textFaint)
            }
            .themedCard()
        }
        .buttonStyle(CardPressStyle())
    }

    private var workoutCountText: String {
        switch plans.count {
        case 0: "Nothing saved yet"
        case 1: "1 saved workout"
        default: "\(plans.count) saved workouts"
        }
    }

    // MARK: This week

    private var thisWeekCard: some View {
        let week = HistoryCalculator.summary(range: .week, entries: sessions.map(\.historyEntry))

        return NavigationLink(value: HomeRoute.history) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("THIS WEEK")
                        .font(.system(.caption, design: .rounded).weight(.heavy))
                        .tracking(1.2)
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer()
                    HStack(spacing: 6) {
                        Text("History")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppTheme.flare)
                }

                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 5) {
                        BigNumberText(value: week.workoutCount)
                        Text(week.workoutCount == 1 ? "workout" : "workouts")
                            .font(.system(.footnote, design: .rounded).weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        BigDurationText(seconds: week.totalSeconds)
                        Text("total time")
                            .font(.system(.footnote, design: .rounded).weight(.medium))
                            .foregroundStyle(AppTheme.textSecondary)
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 18)

                HStack(spacing: 0) {
                    ForEach(week.buckets) { day in
                        WeekDayDot(letter: day.axisLabel, name: day.caption, isDone: day.seconds > 0, isToday: day.isCurrent)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .themedCard()
        }
        .buttonStyle(CardPressStyle())
    }
}

// MARK: - Pieces

/// The big gradient Quick Start card face.
private struct QuickStartCardLabel: View {
    let tag: String
    let title: String
    let detail: String
    let footnote: String?
    let icon: String

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                Text(tag.uppercased())
                    .font(.system(.caption, design: .rounded).weight(.heavy))
                    .tracking(1.4)
                    .opacity(0.72)
                Text(title)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
                Text(detail)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .opacity(0.82)
                if let footnote {
                    Text(footnote)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .opacity(0.62)
                        .padding(.top, 3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: icon)
                .font(.system(size: 24, weight: .black))
                .foregroundStyle(AppTheme.flare)
                .offset(x: icon == "play.fill" ? 2 : 0)
                .frame(width: 64, height: 64)
                .background(AppTheme.background, in: Circle())
                .shadow(color: AppTheme.background.opacity(0.35), radius: 8, y: 6)
        }
        .foregroundStyle(AppTheme.background)
        .padding(22)
        .background {
            ZStack(alignment: .topTrailing) {
                AppTheme.flareGradient
                Circle()
                    .fill(Color.white.opacity(0.17))
                    .frame(width: 190, height: 190)
                    .offset(x: 50, y: -60)
                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: 90, height: 90)
                    .offset(x: -40, y: 70)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: AppTheme.flare.opacity(0.38), radius: 15, y: 10)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// One day of the week on the This week card.
private struct WeekDayDot: View {
    let letter: String
    let name: String
    let isDone: Bool
    let isToday: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text(letter)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(isToday ? AppTheme.textPrimary : AppTheme.textFaint)

            ZStack {
                if isDone {
                    Circle()
                        .fill(AppTheme.flareGradient)
                        .shadow(color: AppTheme.flare.opacity(0.35), radius: 6, y: 4)
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(AppTheme.background)
                } else if isToday {
                    Circle().strokeBorder(AppTheme.flare, lineWidth: 2)
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.06))
                        .overlay(Circle().strokeBorder(AppTheme.divider, lineWidth: 1))
                }
            }
            .frame(width: 34, height: 34)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name)\(isToday ? ", today" : ""), \(isDone ? "workout done" : "no workout")")
    }
}

/// Dips slightly while pressed, like a tapped card.
private struct CardPressStyle: ButtonStyle {
    var scale: CGFloat = 0.985

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

#Preview {
    HomeView()
        .modelContainer(for: [WorkoutPlan.self, WorkoutSession.self], inMemory: true)
        .preferredColorScheme(.dark)
}
