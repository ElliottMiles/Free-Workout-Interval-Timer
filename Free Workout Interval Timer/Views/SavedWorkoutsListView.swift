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

    var body: some View {
        NavigationStack {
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
                WorkoutSetupView(existingPlan: plan)
            }
            .navigationDestination(isPresented: $showingNewWorkout) {
                WorkoutSetupView(existingPlan: nil)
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
        }
    }
}

#Preview {
    SavedWorkoutsListView()
        .modelContainer(for: WorkoutPlan.self, inMemory: true)
        .preferredColorScheme(.dark)
}
