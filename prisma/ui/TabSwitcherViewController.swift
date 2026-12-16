import UIKit

/// Grid of open tabs. Selecting, closing or opening a tab happens through the
/// callbacks so the browser screen stays the single owner of tab state.
final class TabSwitcherViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private let tabManager: TabManager
    private let host: TabWebViewHost
    private var collectionView: UICollectionView!
    private let emptyLabel = UILabel()

    var onSelect: ((UUID) -> Void)?
    var onClose: ((UUID) -> Void)?
    var onNewTab: (() -> Void)?
    var onCloseAll: (() -> Void)?

    init(tabManager: TabManager, host: TabWebViewHost) {
        self.tabManager = tabManager
        self.host = host
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        title = "Tabs"
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done,
                                                           target: self, action: #selector(done))
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(newTab)),
            UIBarButtonItem(title: "Close all", style: .plain, target: self, action: #selector(closeAll))
        ]

        let layout = UICollectionViewFlowLayout()
        layout.minimumLineSpacing = 14
        layout.minimumInteritemSpacing = 14
        layout.sectionInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(TabCell.self, forCellWithReuseIdentifier: TabCell.reuseID)
        view.addSubview(collectionView)

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.text = "No open tabs"
        emptyLabel.textColor = Theme.secondaryText
        emptyLabel.isHidden = !tabManager.tabs.isEmpty
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    @objc private func done() { dismiss(animated: true) }
    @objc private func newTab() { onNewTab?() }
    @objc private func closeAll() { onCloseAll?() }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        tabManager.tabs.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: TabCell.reuseID, for: indexPath) as! TabCell
        let tab = tabManager.tabs[indexPath.item]
        let isSelected = tab.id == tabManager.selectedID
        cell.configure(tab: tab, isSelected: isSelected, preview: previewImage(for: tab))
        cell.onClose = { [weak self] in self?.onClose?(tab.id) }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        onSelect?(tabManager.tabs[indexPath.item].id)
    }

    private func previewImage(for tab: BrowserTab) -> UIImage? {
        guard let webView = host.webView(for: tab.id)?.webView,
              webView.bounds.width > 0, webView.bounds.height > 0 else { return nil }
        let size = webView.bounds.size
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            webView.layer.render(in: context.cgContext)
        }
    }
}

extension TabSwitcherViewController: UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = (collectionView.bounds.width - 16 * 2 - 14) / 2
        return CGSize(width: max(120, width), height: max(120, width) * 1.25)
    }
}

final class TabCell: UICollectionViewCell {
    static let reuseID = "TabCell"

    private let preview = UIImageView()
    private let titleLabel = UILabel()
    private let hostLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private let placeholder = UIView()

    var onClose: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 16
        contentView.layer.cornerCurve = .continuous
        contentView.clipsToBounds = true
        contentView.backgroundColor = Theme.surface

        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.contentMode = .scaleAspectFill
        preview.clipsToBounds = true
        preview.backgroundColor = Theme.surface

        placeholder.translatesAutoresizingMaskIntoConstraints = false
        placeholder.backgroundColor = Theme.background.withAlphaComponent(0.4)

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: 13, weight: .semibold))
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = Theme.text
        titleLabel.numberOfLines = 1

        hostLabel.translatesAutoresizingMaskIntoConstraints = false
        hostLabel.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(for: .systemFont(ofSize: 11))
        hostLabel.adjustsFontForContentSizeCategory = true
        hostLabel.textColor = Theme.secondaryText
        hostLabel.numberOfLines = 1

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = Theme.secondaryText
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        [preview, placeholder, titleLabel, hostLabel, closeButton].forEach(contentView.addSubview)
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: contentView.topAnchor),
            preview.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            preview.bottomAnchor.constraint(equalTo: titleLabel.topAnchor, constant: -8),
            placeholder.topAnchor.constraint(equalTo: preview.topAnchor),
            placeholder.leadingAnchor.constraint(equalTo: preview.leadingAnchor),
            placeholder.trailingAnchor.constraint(equalTo: preview.trailingAnchor),
            placeholder.bottomAnchor.constraint(equalTo: preview.bottomAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor, constant: -4),
            titleLabel.bottomAnchor.constraint(equalTo: hostLabel.topAnchor, constant: -2),
            hostLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            hostLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
            hostLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            closeButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -8),
            closeButton.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 22),
            closeButton.heightAnchor.constraint(equalToConstant: 22)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(tab: BrowserTab, isSelected: Bool, preview image: UIImage?) {
        titleLabel.text = tab.title.isEmpty ? "New Tab" : tab.title
        hostLabel.text = tab.url?.host ?? "Start page"
        preview.image = image
        placeholder.isHidden = image != nil
        contentView.layer.borderWidth = isSelected ? 2 : 0
        contentView.layer.borderColor = Theme.accent.cgColor
    }

    @objc private func closeTapped() { onClose?() }
}
