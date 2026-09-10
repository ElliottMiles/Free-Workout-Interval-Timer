//
//  SavedWorkoutsListView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData

struct SavedWorkoutsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WorkoutPlan.sortOrder) private var plans: [WorkoutPlan]

    @State private var showingSettings = false
    @State private var showingNewWorkout = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showingNewWorkout = true
                    } label: {
                        Label("New Workout", systemImage: "plus.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets())
                    .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                }

                if !plans.isEmpty {
                    Section {
                        ForEach(plans) { plan in
                            NavigationLink(value: plan) {
                                WorkoutRow(plan: plan) {
                                    WorkoutRepository.duplicate(plan, sortOrder: nextSortOrder(), in: modelContext)
                                }
                            }
                        }
                        .onDelete(perform: deletePlans)
                        .onMove(perform: movePlans)
                    }
                }
            }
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
                        Image(systemName: "gearshape")
                    }
                }
                if !plans.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        EditButton()
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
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
}

private struct WorkoutRow: View {
    let plan: WorkoutPlan
    let onDuplicate: () -> Void
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(plan.name)
                .font(.headline)
            Text("\(plan.roundCount) rounds · \(plan.setCount) sets · \(plan.totalDuration.approximateDurationString)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
            .tint(.blue)
        }
    }
}

#Preview {
    SavedWorkoutsListView()
        .modelContainer(for: WorkoutPlan.self, inMemory: true)
}
