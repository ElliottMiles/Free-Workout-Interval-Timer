//
//  HistoryView.swift
//  Free Workout Interval Timer
//
//  Past workouts: a range picker, headline totals, a bar chart, and a list of
//  recent sessions. Only workouts that ran for at least a minute are logged
//  (see `WorkoutSession`).
//

import SwiftUI
import SwiftData

struct HistoryView: View {
    /// How many sessions the Recent card shows before "See all".
    private static let recentLimit = 5

    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]

    @State private var range: HistoryRange = .week
    @State private var selectedBucket: Int?
    /// How far back from the current week / month / year the chart is showing.
    @State private var periodsBack = 0
    @State private var sessionsToDelete: [WorkoutSession] = []

    var body: some View {
        let entries = sessions.map(\.historyEntry)
        // Clamp so deleting the oldest entries can't leave the view stranded
        // on a period that no longer exists.
        let furthestBack = HistoryCalculator.maxPeriodsBack(range: range, entries: entries)
        let back = min(periodsBack, furthestBack)
        let summary = HistoryCalculator.summary(range: range, entries: entries, periodsBack: back)

        ScrollView {
            VStack(spacing: 14) {
                if sessions.isEmpty {
                    emptyState
                } else {
                    rangePicker
                    if range != .all {
                        periodNavigator(summary, back: back, furthestBack: furthestBack)
                    }
                    statCards(summary)
                    chartCard(summary, back: back, furthestBack: furthestBack)
                    recentSection
                }
            }
            .padding()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.large)
        .confirmingEntryDeletion($sessionsToDelete)
    }

    // MARK: Range picker

    private var rangePicker: some View {
        HStack(spacing: 2) {
            ForEach(HistoryRange.allCases) { option in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        range = option
                        selectedBucket = nil
                        periodsBack = 0
                    }
                } label: {
                    Text(option.title)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(range == option ? AppTheme.background : AppTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background {
                            if range == option {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(AppTheme.flareGradient)
                                    .shadow(color: AppTheme.flare.opacity(0.3), radius: 5, y: 3)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(range == option ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(AppTheme.surfaceBorder, lineWidth: 1)
                )
        )
    }

    // MARK: Period navigation

    /// "‹  This week  ›": names the period the numbers below are for. The
    /// arrows do the same thing as swiping the chart.
    private func periodNavigator(_ summary: HistorySummary, back: Int, furthestBack: Int) -> some View {
        HStack {
            arrowButton("chevron.left", label: "Earlier", enabled: back < furthestBack) {
                step(1, from: back, furthestBack: furthestBack)
            }
            Spacer()
            Text(summary.periodTitle)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(AppTheme.textPrimary)
                .id(summary.periodTitle)
                .transition(.opacity)
            Spacer()
            arrowButton("chevron.right", label: "Later", enabled: back > 0) {
                step(-1, from: back, furthestBack: furthestBack)
            }
        }
        .padding(.horizontal, 2)
    }

    private func arrowButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(enabled ? AppTheme.flare : AppTheme.textFaint.opacity(0.5))
                .frame(width: 40, height: 34)
                .background(Circle().fill(AppTheme.surface))
                .overlay(Circle().strokeBorder(AppTheme.surfaceBorder, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    /// Moves `delta` periods (+1 = one earlier), staying within the history.
    private func step(_ delta: Int, from back: Int, furthestBack: Int) {
        let target = min(max(back + delta, 0), furthestBack)
        guard target != back else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            periodsBack = target
            selectedBucket = nil
        }
    }

    // MARK: Headline numbers

    private func statCards(_ summary: HistorySummary) -> some View {
        let reservesDelta = summary.range == .week || summary.range == .month
        return HStack(spacing: 12) {
            statCard(
                title: "Workouts",
                delta: summary.comparison.map { countDelta($0) },
                reserveDeltaSpace: reservesDelta
            ) {
                BigNumberText(value: summary.workoutCount, size: 40)
            }
            statCard(
                title: "Total time",
                delta: summary.comparison.map { timeDelta($0) },
                reserveDeltaSpace: reservesDelta
            ) {
                BigDurationText(seconds: summary.totalSeconds, size: 40)
            }
        }
    }

    private func statCard<Value: View>(
        title: String,
        delta: (text: String, isGain: Bool)?,
        reserveDeltaSpace: Bool,
        @ViewBuilder value: () -> Value
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(AppTheme.textSecondary)
            value()
            // On Week/Month the comparison line always takes the same room
            // (two lines), so the cards — and the chart below — don't change
            // height as you swipe between periods that do and don't have one.
            if delta != nil || reserveDeltaSpace {
                Text(delta?.text ?? " ")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(delta?.isGain == true ? AppTheme.volt : AppTheme.textSecondary)
                    .lineLimit(2, reservesSpace: true)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .themedCard()
    }

    private func countDelta(_ comparison: HistoryComparison) -> (text: String, isGain: Bool) {
        let delta = comparison.countDelta
        if delta > 0 { return ("▲ +\(delta) vs \(comparison.periodName)", true) }
        if delta < 0 { return ("▼ −\(-delta) vs \(comparison.periodName)", false) }
        return ("Same as \(comparison.periodName)", false)
    }

    private func timeDelta(_ comparison: HistoryComparison) -> (text: String, isGain: Bool) {
        let minutes = HistoryFormat.wholeMinutes(abs(comparison.secondsDelta))
        if minutes == 0 { return ("Same as \(comparison.periodName)", false) }
        let amount = HistoryFormat.duration(abs(comparison.secondsDelta))
        if comparison.secondsDelta > 0 { return ("▲ +\(amount) vs \(comparison.periodName)", true) }
        return ("▼ −\(amount) vs \(comparison.periodName)", false)
    }

    // MARK: Chart

    private func chartCard(_ summary: HistorySummary, back: Int, furthestBack: Int) -> some View {
        let selection = min(selectedBucket ?? summary.defaultSelection, summary.buckets.count - 1)
        let bucket = summary.buckets[selection]

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.chartTitle.uppercased())
                    .font(.system(.caption, design: .rounded).weight(.heavy))
                    .tracking(1.2)
                    .foregroundStyle(AppTheme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("\(bucket.caption) · \(bucket.seconds > 0 ? HistoryFormat.duration(bucket.seconds) : "No workouts")")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(AppTheme.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HistoryBarChart(buckets: summary.buckets, selection: selection) { selectedBucket = $0 }
        }
        .themedCard()
        // Swipe right for earlier periods, left to come back toward today.
        // Simultaneous so the page still scrolls vertically and bars still tap.
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    let dx = value.translation.width
                    guard abs(dx) > 50, abs(dx) > abs(value.translation.height) * 1.5 else { return }
                    step(dx > 0 ? 1 : -1, from: back, furthestBack: furthestBack)
                }
        )
    }

    // MARK: Recent

    @ViewBuilder
    private var recentSection: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Recent")
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(AppTheme.textPrimary)
            Spacer()
            if sessions.count > Self.recentLimit {
                NavigationLink(value: HomeRoute.allSessions) {
                    Text("See all")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.flare)
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)

        let recent = Array(sessions.prefix(Self.recentLimit))
        VStack(spacing: 0) {
            ForEach(recent.indices, id: \.self) { index in
                let session = recent[index]
                WorkoutSessionRow(session: session)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .contextMenu {
                        Button(role: .destructive) {
                            sessionsToDelete = [session]
                        } label: {
                            Label("Delete Entry", systemImage: "trash")
                        }
                    }
                if index < recent.count - 1 {
                    Rectangle().fill(AppTheme.divider).frame(height: 1)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(AppTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(AppTheme.surfaceBorder, lineWidth: 1)
                )
        )

        Text("Touch and hold an entry to delete it.")
            .font(.system(.caption, design: .rounded))
            .foregroundStyle(AppTheme.textFaint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppTheme.flare.opacity(0.16))
                    .frame(width: 88, height: 88)
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(AppTheme.flareGradient)
            }
            Text("No workouts yet")
                .font(.system(.title2, design: .rounded).weight(.heavy))
                .foregroundStyle(AppTheme.textPrimary)
            Text("Workouts you do for at least a minute show up here.")
                .font(.system(.body, design: .rounded))
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.horizontal, 24)
    }
}

// MARK: - Bar chart

private struct HistoryBarChart: View {
    let buckets: [HistoryBucket]
    let selection: Int
    let onSelect: (Int) -> Void

    private let chartHeight: CGFloat = 150
    private let barSpacing: CGFloat = 8

    var body: some View {
        let maxSeconds = max(buckets.map(\.seconds).max() ?? 0, 1)

        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                gridLines

                HStack(alignment: .bottom, spacing: barSpacing) {
                    ForEach(buckets) { bucket in
                        Button {
                            onSelect(bucket.id)
                        } label: {
                            VStack(spacing: 0) {
                                Spacer(minLength: 0)
                                bar(for: bucket, maxSeconds: maxSeconds)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(bucket.caption), \(bucket.seconds > 0 ? HistoryFormat.duration(bucket.seconds) : "no workouts")")
                        .accessibilityAddTraits(bucket.id == selection ? .isSelected : [])
                    }
                }
                .animation(.easeOut(duration: 0.35), value: buckets)
                .animation(.easeOut(duration: 0.2), value: selection)
            }
            .frame(height: chartHeight)

            HStack(spacing: barSpacing) {
                ForEach(buckets) { bucket in
                    Text(bucket.axisLabel)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(bucket.id == selection ? AppTheme.textPrimary : AppTheme.textFaint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var gridLines: some View {
        VStack(spacing: 0) {
            Spacer()
            Rectangle()
                .stroke(AppTheme.divider, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .frame(height: 1)
            Spacer()
            Rectangle()
                .fill(AppTheme.divider)
                .frame(height: 1)
        }
    }

    private func bar(for bucket: HistoryBucket, maxSeconds: TimeInterval) -> some View {
        let hasWork = bucket.seconds > 0
        let isSelected = bucket.id == selection
        let height = hasWork ? max(6, chartHeight * bucket.seconds / maxSeconds) : 4

        return UnevenRoundedRectangle(
            topLeadingRadius: 8, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 8,
            style: .continuous
        )
        .fill(hasWork ? AnyShapeStyle(AppTheme.flareGradient) : AnyShapeStyle(Color.white.opacity(0.14)))
        .frame(maxWidth: 30)
        .frame(height: height)
        .opacity(hasWork && !isSelected ? 0.45 : 1)
        .shadow(color: hasWork && isSelected ? AppTheme.flare.opacity(0.55) : .clear, radius: 7)
    }
}

// MARK: - Rows

/// One logged workout: name, when, and how long. Not tappable.
struct WorkoutSessionRow: View {
    let session: WorkoutSession

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.completed ? "checkmark" : "minus")
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(session.completed ? AppTheme.volt : AppTheme.textSecondary)
                .frame(width: 38, height: 38)
                .background((session.completed ? AppTheme.volt : Color.white).opacity(session.completed ? 0.14 : 0.08), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(session.workoutName)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Text("\(HistoryFormat.dayLabel(for: session.startedAt)) · \(session.startedAt.formatted(date: .omitted, time: .shortened))\(session.completed ? "" : " · Ended early")")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 8)

            Text(HistoryFormat.duration(session.activeSeconds))
                .font(.system(.subheadline, design: .rounded).weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(AppTheme.amber)
        }
    }
}

/// Every logged workout, newest first. Swipe a row to delete it, or tap Edit
/// to select several and delete them together. Either way nothing is removed
/// until the confirmation alert's Delete button is tapped.
struct AllSessionsView: View {
    @Query(sort: \WorkoutSession.startedAt, order: .reverse) private var sessions: [WorkoutSession]
    @State private var sessionsToDelete: [WorkoutSession] = []
    @State private var selection = Set<WorkoutSession.ID>()
    @State private var editMode: EditMode = .inactive

    private var isEditing: Bool { editMode.isEditing }

    var body: some View {
        List(selection: $selection) {
            ForEach(sessions) { session in
                WorkoutSessionRow(session: session)
                    .padding(.vertical, 4)
                    .listRowBackground(AppTheme.surface)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        // Not `role: .destructive` — that role removes the row
                        // the moment it's tapped, before the confirmation shows.
                        Button {
                            sessionsToDelete = [session]
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                    }
            }
        }
        .environment(\.editMode, $editMode)
        .scrollContentBackground(.hidden)
        .listRowSeparatorTint(AppTheme.divider)
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("All Workouts")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if sessions.isEmpty {
                Text("No workouts yet")
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .toolbar {
            if !sessions.isEmpty {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Done" : "Edit") {
                        withAnimation {
                            editMode = isEditing ? .inactive : .active
                        }
                        if !isEditing { selection = [] }
                    }
                    .fontWeight(isEditing ? .bold : .regular)
                    .tint(AppTheme.flare)
                }
            }
            ToolbarItemGroup(placement: .bottomBar) {
                if isEditing {
                    Button(selection.count == sessions.count ? "Deselect All" : "Select All") {
                        selection = selection.count == sessions.count ? [] : Set(sessions.map(\.id))
                    }
                    .tint(AppTheme.flare)

                    Spacer()

                    Button(role: .destructive) {
                        sessionsToDelete = sessions.filter { selection.contains($0.id) }
                    } label: {
                        Text(selection.isEmpty ? "Delete" : "Delete (\(selection.count))")
                            .fontWeight(.bold)
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
        .toolbar(isEditing ? .visible : .hidden, for: .bottomBar)
        .confirmingEntryDeletion($sessionsToDelete) {
            selection = []
            withAnimation { editMode = .inactive }
        }
        .onChange(of: sessions.isEmpty) { _, isEmpty in
            if isEmpty { editMode = .inactive }
        }
    }
}

// MARK: - Delete confirmation

private struct EntryDeletionAlert: ViewModifier {
    @Environment(\.modelContext) private var modelContext
    @Binding var sessions: [WorkoutSession]
    let onDeleted: () -> Void

    func body(content: Content) -> some View {
        content.alert(
            sessions.count == 1 ? "Delete This Entry?" : "Delete \(sessions.count) Entries?",
            isPresented: Binding(
                get: { !sessions.isEmpty },
                set: { if !$0 { sessions = [] } }
            ),
            presenting: sessions.isEmpty ? nil : sessions
        ) { entries in
            Button("Delete", role: .destructive) {
                for entry in entries {
                    modelContext.delete(entry)
                }
                try? modelContext.save()
                onDeleted()
            }
            Button("Cancel", role: .cancel) {}
        } message: { entries in
            if entries.count == 1, let entry = entries.first {
                Text("\"\(entry.workoutName)\" (\(HistoryFormat.dayLabel(for: entry.startedAt)), \(HistoryFormat.duration(entry.activeSeconds))) will be permanently removed from your history and totals. This can't be undone.")
            } else {
                Text("The \(entries.count) selected workouts will be permanently removed from your history and totals. This can't be undone.")
            }
        }
    }
}

extension View {
    /// Shows a confirmation whenever `sessions` is non-empty, and deletes
    /// them only if the user confirms. Cancelling leaves everything alone.
    fileprivate func confirmingEntryDeletion(
        _ sessions: Binding<[WorkoutSession]>,
        onDeleted: @escaping () -> Void = {}
    ) -> some View {
        modifier(EntryDeletionAlert(sessions: sessions, onDeleted: onDeleted))
    }
}

#Preview {
    NavigationStack {
        HistoryView()
    }
    .modelContainer(for: WorkoutSession.self, inMemory: true)
    .preferredColorScheme(.dark)
}
