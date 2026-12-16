import UIKit
import WebKit

/// In-page search bar: type to highlight matches, step between them and close.
final class FindBarView: UIView, UITextFieldDelegate {
    var onSearch: ((String, Bool) -> Void)?
    var onClose: (() -> Void)?

    private let field = UITextField()
    private let statusLabel = UILabel()
    private let previousButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.surface
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous

        field.translatesAutoresizingMaskIntoConstraints = false
        field.placeholder = "Find in page"
        field.returnKeyType = .search
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.clearButtonMode = .whileEditing
        field.textColor = Theme.text
        field.delegate = self
        field.addTarget(self, action: #selector(textChanged), for: .valueChanged)
        field.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: 15))
        field.adjustsFontForContentSizeCategory = true

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: .systemFont(ofSize: 11))
        statusLabel.adjustsFontForContentSizeCategory = true
        statusLabel.textColor = Theme.secondaryText
        statusLabel.textAlignment = .right
        statusLabel.setContentHuggingPriority(.required, for: .horizontal)
        statusLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        for button in [previousButton, nextButton, closeButton] {
            button.translatesAutoresizingMaskIntoConstraints = false
            button.tintColor = Theme.text
        }
        previousButton.setImage(UIImage(systemName: "chevron.up"), for: .normal)
        nextButton.setImage(UIImage(systemName: "chevron.down"), for: .normal)
        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        previousButton.addTarget(self, action: #selector(goPrevious), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(goNext), for: .touchUpInside)
        closeButton.addTarget(self, action: #selector(close), for: .touchUpInside)

        [field, statusLabel, previousButton, nextButton, closeButton].forEach(addSubview)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 44),
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            field.centerYAnchor.constraint(equalTo: centerYAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: field.trailingAnchor, constant: 6),
            statusLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            previousButton.leadingAnchor.constraint(equalTo: statusLabel.trailingAnchor, constant: 4),
            previousButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            previousButton.widthAnchor.constraint(equalToConstant: 28),
            nextButton.leadingAnchor.constraint(equalTo: previousButton.trailingAnchor),
            nextButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            nextButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.leadingAnchor.constraint(equalTo: nextButton.trailingAnchor),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 28)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func show(on view: UIView, top: NSLayoutYAxisAnchor) {
        translatesAutoresizingMaskIntoConstraints = false
        if superview == nil {
            view.addSubview(self)
            NSLayoutConstraint.activate([
                leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
                trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
                topAnchor.constraint(equalTo: top, constant: 6)
            ])
        }
        isHidden = false
        field.becomeFirstResponder()
    }

    func hide() {
        isHidden = true
        statusLabel.text = ""
        field.text = ""
        _ = field.resignFirstResponder()
    }

    /// `found` is nil while the query is empty.
    func update(found: Bool?) {
        switch found {
        case nil:
            statusLabel.text = ""
        case true?:
            statusLabel.text = "Found"
            statusLabel.textColor = Theme.secondaryText
        case false?:
            statusLabel.text = "No results"
            statusLabel.textColor = Theme.danger
        }
    }

    @objc private func textChanged() {
        onSearch?(field.text ?? "", false)
    }

    @objc private func goNext() {
        onSearch?(field.text ?? "", true)
    }

    @objc private func goPrevious() {
        onSearch?(field.text ?? "", false)
    }

    @objc private func close() {
        hide()
        onClose?()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        onSearch?(textField.text ?? "", true)
        return true
    }
}
