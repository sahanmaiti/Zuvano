import SwiftUI
import UIKit

extension View {
    /// Restores the edge swipe on a pushed screen. UIKit turns it off when the navigation bar is hidden,
    /// and every Zuvano screen hides it. Pass `false` while leaving would lose unsaved work.
    func zuvanoSwipeBack(isEnabled: Bool = true) -> some View {
        background(SwipeBackBridge(isEnabled: isEnabled).accessibilityHidden(true))
    }
}

private struct SwipeBackBridge: UIViewControllerRepresentable {
    let isEnabled: Bool

    func makeUIViewController(context: Context) -> SwipeBackController { SwipeBackController() }

    func updateUIViewController(_ controller: SwipeBackController, context: Context) {
        controller.isSwipeEnabled = isEnabled
    }
}

private final class SwipeBackController: UIViewController, UIGestureRecognizerDelegate {
    var isSwipeEnabled = true
    /// UIKit's own delegate, put back when the last pushed screen goes away so the root never pops.
    private weak var systemDelegate: UIGestureRecognizerDelegate?
    private weak var gesture: UIGestureRecognizer?

    override func loadView() {
        view = UIView()
        view.isUserInteractionEnabled = false
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let gesture = navigationController?.interactivePopGestureRecognizer, gesture.delegate !== self else { return }
        systemDelegate = (gesture.delegate as? SwipeBackController)?.systemDelegate ?? gesture.delegate
        gesture.delegate = self
        self.gesture = gesture
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if gesture?.delegate === self { gesture?.delegate = systemDelegate }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard isSwipeEnabled, let navigationController else { return false }
        return navigationController.viewControllers.count > 1 && navigationController.transitionCoordinator == nil
    }
}
