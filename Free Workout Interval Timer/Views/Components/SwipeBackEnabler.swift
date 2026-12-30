//
//  SwipeBackEnabler.swift
//  Free Workout Interval Timer
//
//  Hiding the system back button (to show a custom one) also turns off the
//  swipe-from-the-left-edge "back" gesture. Attach `.background(SwipeBackEnabler())`
//  to a screen that hides its back button to put the gesture back.
//

import SwiftUI
import UIKit

/// Re-enables the interactive swipe-back gesture for the screen it's attached
/// to, and hands the gesture back to UIKit when that screen goes away, so
/// other screens behave exactly as before.
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private weak var originalDelegate: UIGestureRecognizerDelegate?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let gesture = navigationController?.interactivePopGestureRecognizer else { return }
            if gesture.delegate !== self {
                originalDelegate = gesture.delegate
            }
            gesture.delegate = self
            gesture.isEnabled = true
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            navigationController?.interactivePopGestureRecognizer?.delegate = originalDelegate
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
