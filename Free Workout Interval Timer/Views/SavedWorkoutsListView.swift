//
//  SavedWorkoutsListView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData

struct SavedWorkoutsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \WorkoutPlan.sortOrder) private var plans: [WorkoutPlan]

    @State private var showingSettings = false
    @State private var showingNewWorkout = false
    @State private var importErrorMessage: String?
    @State private var navigationPath = NavigationPath()

    var body: some View {
        NavigationStack(path: $navigationPath) {
            List {
                Section {
                    newWorkoutButton
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                if !plans.isEmpty {
                    Section {
                        ForEach(plans) { plan in
                            NavigationLink(value: plan) {
                                WorkoutRow(plan: plan) {
                                    WorkoutRepository.duplicate(plan, sortOrder: nextSortOrder(), in: modelContext)
                                }
                            }
                            .listRowBackground(AppTheme.surface)
                        }
                        .onDelete(perform: deletePlans)
                        .onMove(perform: movePlans)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .listSectionSpacing(.compact)
            .listRowSeparatorTint(AppTheme.divider)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Workouts")
            .navigationDestination(for: WorkoutPlan.self) { plan in
                WorkoutSetupView(existingPlan: plan, onReturnToRoot: resetToRoot)
            }
            .navigationDestination(isPresented: $showingNewWorkout) {
                WorkoutSetupView(existingPlan: nil, onReturnToRoot: resetToRoot)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(AppTheme.textPrimary)
                    }
                }
                if !plans.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        EditButton()
                            .tint(AppTheme.flare)
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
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

    /// Clears every way an Edit Workout screen could currently be pushed —
    /// regardless of whether it (or anything stacked above it) got there by
    /// tapping a row, tapping New Workout, or importing a shared link —
    /// dropping straight back to this list. Each Edit Workout screen that
    /// gets torn down as a result still runs its own existing
    /// autosave-on-disappear, so nothing in them gets lost; it's just
    /// finally allowed to actually disappear instead of staying stacked.
    private func resetToRoot() {
        navigationPath = NavigationPath()
        showingNewWorkout = false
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
            // previous screen was still showing).
            navigationPath.append(newPlan)
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }

    private func deletePlans(at offsets: IndexSet) {
        for index in offsets {
            WorkoutRepository.delete(plans[index], in: modelContext)
        }
    }

    private func movePlans(from source: IndexSet, to destination: Int) {
        var reordered = plans
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, plan) in reordered.enumerated() {
            plan.sortOrder = index
        }
    }

    private func nextSortOrder() -> Int {
        (plans.map(\.sortOrder).max() ?? -1) + 1
    }

    private var newWorkoutButton: some View {
        Button {
            showingNewWorkout = true
        } label: {
            Text("New Workout")
                .font(.system(.body, design: .rounded).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(AppTheme.background)
                .background(AppTheme.flareGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: AppTheme.flare.opacity(0.4), radius: 14, y: 6)
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 6)
    }
}

private struct WorkoutRow: View {
    let plan: WorkoutPlan
    let onDuplicate: () -> Void
    @Environment(\.modelContext) private var modelContext
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration
    @State private var shareErrorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(plan.name)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
            Text("\(plan.roundCount) rounds · \(plan.setCount) sets · \(plan.totalDuration(warmupDuration: warmupDuration, cooldownDuration: cooldownDuration).approximateDurationString)")
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
        }
        .padding(.vertical, 2)
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                WorkoutRepository.delete(plan, in: modelContext)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading) {
            Button(action: onDuplicate) {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            .tint(AppTheme.voltDeep)

            switch WorkoutShareLink.result(for: plan.sharedPayload) {
            case .success(let shareURL):
                ShareLink(
                    item: shareURL,
                    subject: Text(plan.name),
                    message: Text("Check out my \"\(plan.name)\" workout!")
                ) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .tint(AppTheme.flare)
            case .failure(let error):
                Button {
                    shareErrorMessage = error.localizedDescription
                } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .tint(AppTheme.flare)
            }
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
}

#Preview {
    SavedWorkoutsListView()
        .modelContainer(for: WorkoutPlan.self, inMemory: true)
        .preferredColorScheme(.dark)
}
