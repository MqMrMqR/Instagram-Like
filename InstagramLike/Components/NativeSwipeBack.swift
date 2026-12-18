import SwiftUI
import UIKit

// Restore the navigation controller's own interactive edge gesture with our custom header.
// The delegate is scoped to the hosting navigation stack and is restored on exit.
struct NativeSwipeBack: UIViewControllerRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIViewController(context: Context) -> ProbeController {
        let controller = ProbeController()
        controller.onVisible = { [weak coordinator = context.coordinator] controller in
            coordinator?.install(on: controller.navigationController)
        }
        controller.onHidden = { [weak coordinator = context.coordinator] in coordinator?.restore() }
        return controller
    }
    func updateUIViewController(_ controller: ProbeController, context: Context) {
        DispatchQueue.main.async { [weak controller, weak coordinator = context.coordinator] in
            guard let controller, controller.viewIfLoaded?.window != nil else { return }
            coordinator?.install(on: controller.navigationController)
        }
    }
    static func dismantleUIViewController(_ controller: ProbeController, coordinator: Coordinator) { coordinator.restore() }
    final class ProbeController: UIViewController {
        var onVisible: ((UIViewController) -> Void)?
        var onHidden: (() -> Void)?
        override func loadView() { view = UIView(); view.isUserInteractionEnabled = false; view.backgroundColor = .clear }
        override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); onVisible?(self) }
        override func viewDidDisappear(_ animated: Bool) { super.viewDidDisappear(animated); onHidden?() }
    }
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var navigation: UINavigationController?
        weak var gesture: UIGestureRecognizer?
        weak var previousDelegate: UIGestureRecognizerDelegate?
        func install(on navigation: UINavigationController?) {
            guard let navigation, let recognizer = navigation.interactivePopGestureRecognizer else { return }
            if gesture !== recognizer { restore(); self.navigation = navigation; gesture = recognizer }
            if recognizer.delegate !== self { previousDelegate = recognizer.delegate; recognizer.delegate = self }
            recognizer.isEnabled = navigation.viewControllers.count > 1
        }
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let navigation else { return false }
            return navigation.viewControllers.count > 1 && navigation.transitionCoordinator == nil
        }
        func restore() {
            if gesture?.delegate === self { gesture?.delegate = previousDelegate }
            gesture = nil; previousDelegate = nil; navigation = nil
        }
    }
}
extension View {
    func nativeSwipeBack() -> some View { background(NativeSwipeBack().frame(width: 0, height: 0)) }
}
