import UIKit

/// Chrome layout that keeps the web content as large as possible:
/// - the address bar and toolbar can sit at the top or the bottom,
/// - both can slide away and come back on a downward swipe,
/// - a thin grab handle stays visible so hidden chrome can always be restored.
final class ChromeContainerView: UIView {
    let addressBar: UIView
    let toolbar: UIView
    let contentContainer = UIView()

    private let addressSlot = UIView()
    private let toolbarSlot = UIView()
    private let revealHandle = UIView()
    private(set) var toolbarAtTop = false
    private(set) var isChromeHidden = false

    private var layoutConstraints: [NSLayoutConstraint] = []
    private var shownContentConstraints: [NSLayoutConstraint] = []
    private var hiddenContentConstraints: [NSLayoutConstraint] = []
    private var handleConstraint: NSLayoutConstraint?

    init(addressBar: UIView, toolbar: UIView) {
        self.addressBar = addressBar
        self.toolbar = toolbar
        super.init(frame: .zero)

        for view in [addressSlot, toolbarSlot, contentContainer, revealHandle] {
            addSubview(view)
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        addressSlot.clipsToBounds = true
        toolbarSlot.clipsToBounds = true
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
        applyLayout(toolbarAtTop: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Switches between the classic bottom toolbar and a top-heavy layout.
    func setToolbarAtTop(_ top: Bool) {
        guard top != toolbarAtTop else { return }
        applyLayout(toolbarAtTop: top)
    }

    private func applyLayout(toolbarAtTop top: Bool) {
        toolbarAtTop = top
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
            toolbarSlot.heightAnchor.constraint(equalToConstant: 50)
        ]

        if top {
            layoutConstraints.append(toolbarSlot.topAnchor.constraint(equalTo: addressSlot.bottomAnchor))
            shownContentConstraints = [
                contentContainer.topAnchor.constraint(equalTo: toolbarSlot.bottomAnchor),
                contentContainer.bottomAnchor.constraint(equalTo: bottomAnchor)
            ]
            handleConstraint = revealHandle.topAnchor.constraint(equalTo: topAnchor)
        } else {
            layoutConstraints.append(toolbarSlot.bottomAnchor.constraint(equalTo: bottomAnchor))
            shownContentConstraints = [
                contentContainer.topAnchor.constraint(equalTo: addressSlot.bottomAnchor),
                contentContainer.bottomAnchor.constraint(equalTo: toolbarSlot.topAnchor)
            ]
            handleConstraint = revealHandle.bottomAnchor.constraint(equalTo: bottomAnchor)
        }
        hiddenContentConstraints = [
            contentContainer.topAnchor.constraint(equalTo: topAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: bottomAnchor)
        ]
        NSLayoutConstraint.activate(layoutConstraints + shownContentConstraints)
        handleConstraint?.isActive = true
        layoutIfNeeded()
    }

    func setChromeHidden(_ hidden: Bool, animated: Bool) {
        guard hidden != isChromeHidden else { return }
        isChromeHidden = hidden
        let apply = {
            NSLayoutConstraint.deactivate(hidden ? self.shownContentConstraints : self.hiddenContentConstraints)
            NSLayoutConstraint.activate(hidden ? self.hiddenContentConstraints : self.shownContentConstraints)
            self.addressSlot.alpha = hidden ? 0 : 1
            self.toolbarSlot.alpha = hidden ? 0 : 1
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
