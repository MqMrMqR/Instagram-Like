import SwiftUI
import UIKit

@MainActor final class CommentPresenter: ObservableObject {
    @Published var post: Int?
    func show(_ post: Int) {
        KeyboardDismissal.dismiss()
        var transaction = Transaction(); transaction.disablesAnimations = true
        withTransaction(transaction) { self.post = post }
    }
}
extension View {
    func fullWidthComments(_ presenter: CommentPresenter) -> some View {
        modifier(FullWidthCommentsModifier(presenter: presenter))
    }
}
private struct FullWidthCommentsModifier: ViewModifier {
    @ObservedObject var presenter: CommentPresenter
    @EnvironmentObject private var accounts: AccountStore
    @EnvironmentObject private var social: PreviewSocialStore
    @EnvironmentObject private var router: PreviewRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.ignoresSafeArea(presenter.post == nil ? [] : .keyboard, edges: .bottom)
            .fullScreenCover(item: Binding(
            get: { presenter.post.map(CommentTarget.init) },
            set: { if $0 == nil { presenter.post = nil } }
        )) { target in
            CommentsPanelHost(post: target.id, accounts: accounts, social: social, router: router, reduceMotion: reduceMotion) {
                var transaction = Transaction(); transaction.disablesAnimations = true
                withTransaction(transaction) { presenter.post = nil }
            }
            // UIKit's keyboard guide owns avoidance once, so this outer host never shrinks.
            .ignoresSafeArea().presentationBackground(.clear).preferredColorScheme(.dark)
        }
    }
}
private struct CommentTarget: Identifiable { let id: Int }

// SwiftUI owns modal lifetime (also in Previews); UIKit only anchors the SwiftUI panel.
private struct CommentsPanelHost: UIViewControllerRepresentable {
    let post: Int
    let accounts: AccountStore
    let social: PreviewSocialStore
    let router: PreviewRouter
    let reduceMotion: Bool
    let didClose: () -> Void
    func makeUIViewController(context: Context) -> CommentsPanelController {
        CommentsPanelController(post: post, accounts: accounts, social: social, router: router, reduceMotion: reduceMotion, didClose: didClose)
    }
    func updateUIViewController(_ controller: CommentsPanelController, context: Context) {}
}

private final class CommentsPanelController: UIViewController {
    private let post: Int
    private let accounts: AccountStore
    private let social: PreviewSocialStore
    private let router: PreviewRouter
    private let reduceMotion: Bool
    private let didClose: () -> Void
    private let dim = UIButton(type: .custom)
    private let panel = UIView()
    private var hosting: UIHostingController<AnyView>?
    private var height: NSLayoutConstraint!
    private var expanded = false
    private var closing = false
    private var appeared = false
    private var lastWidth: CGFloat = 0
    private var lastHeight: CGFloat = 0

    init(post: Int, accounts: AccountStore, social: PreviewSocialStore, router: PreviewRouter, reduceMotion: Bool, didClose: @escaping () -> Void) {
        self.post = post; self.accounts = accounts; self.social = social
        self.router = router
        self.reduceMotion = reduceMotion; self.didClose = didClose
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }
    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.48)
        dim.alpha = 0
        dim.accessibilityLabel = "Close comments"
        dim.addTarget(self, action: #selector(close), for: .touchUpInside)
        view.addSubview(dim); view.addSubview(panel)
        dim.translatesAutoresizingMaskIntoConstraints = false
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.backgroundColor = UIColor(Palette.commentsBackground)
        panel.layer.cornerRadius = 26
        panel.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        panel.clipsToBounds = true
        // With no keyboard this guide reaches the physical bottom, not the home-indicator inset.
        view.keyboardLayoutGuide.usesBottomSafeArea = false
        height = panel.heightAnchor.constraint(equalToConstant: 600)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            dim.leadingAnchor.constraint(equalTo: view.leadingAnchor), dim.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dim.topAnchor.constraint(equalTo: view.topAnchor), dim.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor), panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            panel.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 8), height
        ])
        let content = CommentsSheet(post: post, onClose: { [weak self] in self?.close() },
            onExpand: { [weak self] in self?.expand() },
            onDrag: { [weak self] value in self?.drag(value) },
            onDragEnd: { [weak self] actual, predicted in self?.finishDrag(actual, predicted) })
            .environmentObject(accounts).environmentObject(social).environmentObject(router)
            .environment(\.layoutDirection, .leftToRight).foregroundStyle(.white).preferredColorScheme(.dark)
        let host = UIHostingController(rootView: AnyView(content))
        // The keyboard layout guide above is the ONLY keyboard avoidance mechanism.
        // Container safe areas still protect the home indicator when the keyboard is hidden.
        host.safeAreaRegions = .container
        host.view.backgroundColor = UIColor(Palette.commentsBackground)
        hosting = host
        addChild(host); panel.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: panel.leadingAnchor), host.view.trailingAnchor.constraint(equalTo: panel.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: panel.topAnchor), host.view.bottomAnchor.constraint(equalTo: panel.bottomAnchor)
        ])
        host.didMove(toParent: self)
        view.accessibilityViewIsModal = true
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if view.bounds.width != lastWidth || view.bounds.height != lastHeight {
            lastWidth = view.bounds.width; lastHeight = view.bounds.height
            height.constant = restingHeight
        }
        if !appeared { panel.transform = CGAffineTransform(translationX: 0, y: view.bounds.height) }
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !appeared else { return }
        appeared = true
        animate(duration: 0.26) { self.panel.transform = .identity; self.dim.alpha = 1 }
    }
    private var maximumHeight: CGFloat { max(0, view.bounds.height - view.safeAreaInsets.top - 8) }
    private var restingHeight: CGFloat { expanded ? maximumHeight : min(maximumHeight, (view.window?.bounds.height ?? view.bounds.height) * 0.70) }
    private func expand() { expanded = true; height.constant = restingHeight; animate(duration: 0.25) { self.view.layoutIfNeeded() } }
    private func drag(_ value: CGFloat) {
        guard !closing else { return }
        if value >= 0 { panel.transform = CGAffineTransform(translationX: 0, y: value) }
        else { height.constant = min(maximumHeight, restingHeight - value); view.layoutIfNeeded() }
    }
    private func finishDrag(_ value: CGFloat, _ projected: CGFloat) {
        if value > 100 || projected > 180 { close() }
        else {
            if value < -40 || projected < -90 { expanded = true }
            height.constant = restingHeight
            animate(duration: 0.24) { self.panel.transform = .identity; self.view.layoutIfNeeded() }
        }
    }
    @objc func close() {
        guard !closing else { return }
        closing = true
        view.endEditing(true)
        UIView.animate(withDuration: reduceMotion ? 0.12 : 0.20, delay: 0, options: [.beginFromCurrentState, .curveEaseIn], animations: {
            self.dim.alpha = 0
            if self.reduceMotion { self.panel.alpha = 0 }
            else { self.panel.transform = CGAffineTransform(translationX: 0, y: self.view.bounds.height) }
        }) { _ in self.didClose() }
    }
    private func animate(duration: TimeInterval, changes: @escaping () -> Void) {
        if reduceMotion { UIView.performWithoutAnimation(changes) }
        else { UIView.animate(withDuration: duration, delay: 0, usingSpringWithDamping: 0.96, initialSpringVelocity: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: changes) }
    }
}
