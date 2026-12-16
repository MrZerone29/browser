import UIKit

/// Start page shown for a new tab or the home button. It is a native overlay
/// rather than a web page, so it opens instantly and carries no history entry.
final class StartPageView: UIView, UITextFieldDelegate {
    var onSubmit: ((String) -> Void)?

    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let searchField = UITextField()

    override convenience init() {
        self.init(frame: .zero)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.background

        titleLabel.text = "Prisma"
        titleLabel.font = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: .systemFont(ofSize: 34, weight: .bold))
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = Theme.text
        titleLabel.textAlignment = .center

        subtitleLabel.text = "No history saved · Cookies kept"
        subtitleLabel.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .systemFont(ofSize: 13))
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textColor = Theme.secondaryText
        subtitleLabel.textAlignment = .center

        searchField.placeholder = "Search or enter address"
        searchField.delegate = self
        searchField.returnKeyType = .go
        searchField.keyboardType = .URL
        searchField.autocapitalizationType = .none
        searchField.autocorrectionType = .no
        searchField.clearButtonMode = .whileEditing
        searchField.textColor = Theme.text
        searchField.backgroundColor = Theme.surface
        searchField.layer.cornerRadius = 14
        searchField.layer.cornerCurve = .continuous
        searchField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 14))
        searchField.leftViewMode = .always
        searchField.attributedPlaceholder = NSAttributedString(
            string: "Search or enter address",
            attributes: [.foregroundColor: Theme.secondaryText])

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, searchField])
        stack.axis = .vertical
        stack.spacing = 10
        stack.setCustomSpacing(26, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -40),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -24),
            searchField.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func focus() { _ = searchField.becomeFirstResponder() }
    func reset() { searchField.text = "" }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        let text = textField.text ?? ""
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        _ = textField.resignFirstResponder()
        onSubmit?(text)
        return true
    }
}
