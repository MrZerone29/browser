import UIKit

/// Small round button that can be dragged anywhere and snaps to the nearest
/// side, like a chat bubble. A tap opens the menu; a drag only moves it.
final class FloatingMenuButton: UIView {
    var onTap: (() -> Void)?
    var onToggleChrome: (() -> Void)?

    private let button = UIButton(type: .system)
    private let size: CGFloat = 44
    private let inset: CGFloat = 12
    private var position: CGPoint?
    private var panStart: CGPoint?

    init() {
        super.init(frame: .zero)

        backgroundColor = Theme.surface
        layer.cornerRadius = size / 2
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)

        button.translatesAutoresizingMaskIntoConstraints = false
        button.tintColor = Theme.text
        button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)
        addSubview(button)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: size),
            button.topAnchor.constraint(equalTo: topAnchor),
            button.bottomAnchor.constraint(equalTo: bottomAnchor),
            button.leadingAnchor.constraint(equalTo: leadingAnchor),
            button.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:))))
        addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:))))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The icon doubles as the chrome state: open menu vs. eye to bring the
    /// bars back.
    func update(chromeHidden: Bool) {
        let name = chromeHidden ? "eye" : "circle.grid.2x2.fill"
        button.setImage(UIImage(systemName: name), for: .normal)
        accessibilityLabel = chromeHidden ? "Show bars" : "Menu"
    }

    func place(in parent: UIView, above anchor: NSLayoutYAxisAnchor) {
        translatesAutoresizingMaskIntoConstraints = false
        parent.addSubview(self)
        NSLayoutConstraint.activate([
            bottomAnchor.constraint(equalTo: anchor, constant: -inset)
        ])
        move(to: CGPoint(x: parent.bounds.maxX - inset - size, y: parent.bounds.maxY - inset - size))
    }

    private func move(to point: CGPoint) {
        position = point
        center = CGPoint(x: point.x + size / 2, y: point.y + size / 2)
    }

    @objc private func handleTap() {
        onTap?()
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began { onToggleChrome?() }
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let superview = superview else { return }
        switch gesture.state {
        case .began:
            panStart = position
        case .changed:
            let translation = gesture.translation(in: superview)
            let start = panStart ?? position ?? .zero
            let maxX = superview.bounds.maxX - inset - size
            let maxY = superview.bounds.maxY - inset - size
            move(to: CGPoint(x: min(max(start.x + translation.x, inset), maxX),
                             y: min(max(start.y + translation.y, inset), maxY)))
        case .ended, .cancelled:
            snapToNearestSide(in: superview)
        default:
            break
        }
    }

    private func snapToNearestSide(in parent: UIView) {
        guard let current = position else { return }
        let maxX = parent.bounds.maxX - inset - size
        let x = current.x + size / 2 < parent.bounds.midX ? inset : maxX
        UIView.animate(withDuration: 0.2) {
            self.move(to: CGPoint(x: x, y: current.y))
        }
    }
}
