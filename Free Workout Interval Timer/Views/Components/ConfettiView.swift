//
//  ConfettiView.swift
//  Free Workout Interval Timer
//
//  A one-shot confetti burst — pieces fall and fade out over ~1.5s, then
//  the view just sits empty. Not a continuous effect.
//

import SwiftUI

struct ConfettiView: View {
    private struct Piece: Identifiable {
        let id = UUID()
        let color: Color
        let xFraction: CGFloat
        let width: CGFloat
        let height: CGFloat
        let rotation: Double
        let delay: Double
        let fallDuration: Double
        let horizontalDrift: CGFloat
    }

    private static let colors: [Color] = [
        AppTheme.flare, AppTheme.amber, AppTheme.volt, AppTheme.voltDeep, AppTheme.textPrimary,
    ]

    @State private var pieces: [Piece] = []
    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(pieces) { piece in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(piece.color)
                        .frame(width: piece.width, height: piece.height)
                        .rotationEffect(.degrees(animate ? piece.rotation : 0))
                        .position(
                            x: geo.size.width * piece.xFraction + (animate ? piece.horizontalDrift : 0),
                            y: animate ? geo.size.height * 0.7 : -20
                        )
                        .opacity(animate ? 0 : 1)
                        .animation(
                            .easeOut(duration: piece.fallDuration).delay(piece.delay),
                            value: animate
                        )
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            pieces = Self.makePieces()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                animate = true
            }
        }
    }

    private static func makePieces(count: Int = 48) -> [Piece] {
        (0..<count).map { _ in
            Piece(
                color: colors.randomElement() ?? AppTheme.flare,
                xFraction: CGFloat.random(in: 0...1),
                width: CGFloat.random(in: 5...10),
                height: CGFloat.random(in: 8...16),
                rotation: Double.random(in: 180...720) * (Bool.random() ? 1 : -1),
                delay: Double.random(in: 0...0.2),
                fallDuration: Double.random(in: 1.0...1.6),
                horizontalDrift: CGFloat.random(in: -50...50)
            )
        }
    }
}
