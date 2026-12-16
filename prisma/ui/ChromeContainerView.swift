import UIKit

/// Chrome layout that keeps the web content as large as possible:
/// - the address bar sits on top, the toolbar at the bottom, so the page
///   itself fills the middle,
/// - both can slide away and come back on a downward swipe,
/// - a thin grab handle stays visible so hidden chrome can always be restored.
final class ChromeContainerView: UIView {
    let addressBar: UIView
    let toolbar: UIView
    let contentContainer = UIView()

    private let addressSlot = UIView()
    private let toolbarSlot = UIView()
    private let homeSlot = UIView()
    private let revealHandle = UIView()
    private(set) var isChromeHidden = false

    private var layoutConstraints: [NSLayoutConstraint] = []
    private var shownContentConstraints: [NSLayoutConstraint] = []
    private var hiddenContentConstraints: [NSLayoutConstraint] = []
    private var handleConstraint: NSLayoutConstraint?

    init(addressBar: UIView, toolbar: UIView) {
        self.addressBar = addressBar
        self.toolbar = toolbar
        super.init(frame: .zero)

        for view in [addressSlot, toolbarSlot, homeSlot, contentContainer, revealHandle] {
            addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        addressSlot.clipsToBounds = true
        toolbarSlot.clipsToBounds = true
        homeSlot.clipsToBounds = true
        addressBar.translatesAutoresizingMaskIntoConstraints = false
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        addressSlot.addSubview(addressBar)
        toolbarSlot.addSubview(toolbar)

        revealHandle.backgroundColor = Theme.secondaryText
        revealHandle.layer.cornerRadius = 2
        revealHandle.alpha = 0
        revealHandle.isUserInteractionEnabled = false

        NSLayoutConstraint.activate([
            revealHandle.centerXAnchor.constraint(equalTo: centerXAnchor),
            revealHandle.widthAnchor.constraint(equalToConstant: 36),
            revealHandle.heightAnchor.constraint(equalToConstant: 4),

            addressBar.topAnchor.constraint(equalTo: addressSlot.topAnchor),
            addressBar.bottomAnchor.constraint(equalTo: addressSlot.bottomAnchor),
            addressBar.leadingAnchor.constraint(equalTo: addressSlot.leadingAnchor),
            addressBar.trailingAnchor.constraint(equalTo: addressSlot.trailingAnchor),

            toolbar.topAnchor.constraint(equalTo: toolbarSlot.topAnchor),
            toolbar.bottomAnchor.constraint(equalTo: toolbarSlot.bottomAnchor),
            toolbar.leadingAnchor.constraint(equalTo: toolbarSlot.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: toolbarSlot.trailingAnchor),

            contentContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
        applyLayout()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func applyLayout() {
        isChromeHidden = false
        NSLayoutConstraint.deactivate(layoutConstraints + shownContentConstraints + hiddenContentConstraints)
        handleConstraint?.isActive = false

        layoutConstraints = [
            addressSlot.topAnchor.constraint(equalTo: topAnchor),
            addressSlot.leadingAnchor.constraint(equalTo: leadingAnchor),
            addressSlot.trailingAnchor.constraint(equalTo: trailingAnchor),
            addressSlot.heightAnchor.constraint(equalToConstant: 56),
            toolbarSlot.leadingAnchor.constraint(equalTo: leadingAnchor),
            toolbarSlot.trailingAnchor.constraint(equalTo: trailingAnchor),
            toolbarSlot.heightAnchor.constraint(equalToConstant: 50),
            homeSlot.leadingAnchor.constraint(equalTo: leadingAnchor),
            homeSlot.trailingAnchor.constraint(equalTo: trailingAnchor)
        ]

        // URL on top, web content in the middle, toolbar at the bottom; the
        // start page sits under the URL bar, at the top of the content area.
        layoutConstraints.append(toolbarSlot.bottomAnchor.constraint(equalTo: bottomAnchor))
        layoutConstraints.append(homeSlot.topAnchor.constraint(equalTo: addressSlot.bottomAnchor))
        layoutConstraints.append(homeSlot.bottomAnchor.constraint(equalTo: bottomAnchor))
        shownContentConstraints = [
            contentContainer.topAnchor.constraint(equalTo: addressSlot.bottomAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: toolbarSlot.topAnchor)
        ]
        handleConstraint = revealHandle.bottomAnchor.constraint(equalTo: bottomAnchor)
        hiddenContentConstraints = [
            contentContainer.topAnchor.constraint(equalTo: topAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]
        NSLayoutConstraint.activate(layoutConstraints + shownContentConstraints)
        handleConstraint?.isActive = true
        layoutIfNeeded()
    }

    /// Hosts the start page under the bars so it never covers them.
    func addHomeView(_ view: UIView) {
        homeSlot.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: homeSlot.topAnchor),
            view.bottomAnchor.constraint(equalTo: homeSlot.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: homeSlot.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: homeSlot.trailingAnchor)
        ])
    }

    func setChromeHidden(_ hidden: Bool, animated: Bool) {
        guard hidden != isChromeHidden else { return }
        isChromeHidden = hidden
        let apply = {
            NSLayoutConstraint.deactivate(hidden ? self.shownContentConstraints : self.hiddenContentConstraints)
            NSLayoutConstraint.activate(hidden ? self.hiddenContentConstraints : self.shownContentConstraints)
            self.addressSlot.alpha = hidden ? 0 : 1
            self.toolbarSlot.alpha = hidden ? 0 : 1
            self.homeSlot.alpha = hidden ? 0 : 1
            self.revealHandle.alpha = hidden ? 1 : 0
            self.layoutIfNeeded()
        }
        if animated {
            UIView.animate(withDuration: 0.22, animations: apply)
        } else {
            apply()
        }
    }

    func toggleChrome(animated: Bool = true) {
        setChromeHidden(!isChromeHidden, animated: animated)
    }

    /// Follows a drag on the page: upward hides, downward reveals.
    func followDrag(translation: CGFloat) {
        if translation > 24 {
            setChromeHidden(false, animated: false)
        } else if translation < -24 {
            setChromeHidden(true, animated: false)
        }
    }
}
