//
//  SavedWorkoutsListView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData

/// The "My Workouts" screen. It's pushed from Home, which owns the navigation
/// stack, the settings sheet and link importing.
struct SavedWorkoutsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutPlan.sortOrder) private var plans: [WorkoutPlan]

    /// Pushes the New Workout screen (Home owns the navigation path).
    var onNewWorkout: () -> Void = {}
    /// Returns to the Home screen.
    var onHome: () -> Void = {}

    var body: some View {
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
                        NavigationLink(value: HomeRoute.plan(plan)) {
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
        .navigationTitle("My Workouts")
        .navigationBarBackButtonHidden(true)
        .background(SwipeBackEnabler())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    onHome()
                } label: {
                    Image(systemName: "house.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppTheme.flare)
                }
                .accessibilityLabel("Home")
            }
            if !plans.isEmpty {
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                        .tint(AppTheme.flare)
                }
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
            onNewWorkout()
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
    NavigationStack {
        SavedWorkoutsListView()
    }
    .modelContainer(for: WorkoutPlan.self, inMemory: true)
    .preferredColorScheme(.dark)
}
