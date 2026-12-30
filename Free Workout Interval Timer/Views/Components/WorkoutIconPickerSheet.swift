//
//  WorkoutIconPickerSheet.swift
//  Free Workout Interval Timer
//
//  Lets the user pick a workout's icon by hand, or leave it on Automatic
//  (guessed from the workout's name).
//

import SwiftUI

/// The rounded square an icon sits in, shared by the picker, the Edit Workout
/// row and the Home screen cards.
struct WorkoutIconBadge: View {
    let symbol: String
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.48, weight: .bold))
            .foregroundStyle(AppTheme.flare)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(AppTheme.flare.opacity(0.16))
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                            .strokeBorder(AppTheme.flare.opacity(0.35), lineWidth: 1)
                    )
            )
            .accessibilityHidden(true)
    }
}

struct WorkoutIconPickerSheet: View {
    /// The user's pick, or nil for Automatic.
    @Binding var selection: String?
    /// What Automatic currently resolves to, so it can be previewed.
    let automaticSymbol: String

    @Environment(\.dismiss) private var dismiss

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 5)

    var body: some View {
        NavigationStack {
            ZStack {
                Rectangle()
                    .fill(WorkoutMood.work.background)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        automaticRow

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(WorkoutIcon.choices) { choice in
                                Button {
                                    selection = choice.symbol
                                    dismiss()
                                } label: {
                                    Image(systemName: choice.symbol)
                                        .font(.system(size: 24, weight: .bold))
                                        .foregroundStyle(selection == choice.symbol ? AppTheme.background : AppTheme.flare)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 58)
                                        .background(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .fill(selection == choice.symbol
                                                      ? AnyShapeStyle(AppTheme.flareGradient)
                                                      : AnyShapeStyle(AppTheme.surface))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                        .strokeBorder(AppTheme.surfaceBorder, lineWidth: 1)
                                                )
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(choice.label)
                                .accessibilityAddTraits(selection == choice.symbol ? .isSelected : [])
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Workout Icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.bold)
                        .tint(AppTheme.flare)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var automaticRow: some View {
        Button {
            selection = nil
            dismiss()
        } label: {
            HStack(spacing: 14) {
                WorkoutIconBadge(symbol: automaticSymbol, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Automatic")
                        .font(.system(.body, design: .rounded).weight(.bold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text("Chosen from the workout's name")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer()
                if selection == nil {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(AppTheme.flare)
                }
            }
            .themedCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == nil ? .isSelected : [])
    }
}
