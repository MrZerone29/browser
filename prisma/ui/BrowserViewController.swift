import UIKit
import WebKit

/// Main browser screen: address bar, web content, toolbar and a tab switcher.
final class BrowserViewController: UIViewController {
    private let configStore: ConfigStoring
    private let scriptStore: UserScriptStore
    private let gmStore: GMValueStore
    private let tabManager: TabManager
    private let host: TabWebViewHost
    private var config: AppConfig

    private let progressBar = UIProgressView(progressViewStyle: .bar)
    private let addressField = UITextField()
    private let lockIcon = UIImageView()
    private let reloadButton = UIButton(type: .system)
    private let contentContainer = UIView()
    private let backButton = UIButton(type: .system)
    private let forwardButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private let tabsButton = UIButton(type: .system)
    private let newTabButton = UIButton(type: .system)
    private let homeButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private var currentWebView: BrowserWebView?
    private let startPage = StartPageView(frame: .zero)
    var settingsPresenter: SettingsPresenter?

    init(configStore: ConfigStoring, scriptStore: UserScriptStore, gmStore: GMValueStore) {
        self.configStore = configStore
        self.scriptStore = scriptStore
        self.gmStore = gmStore
        self.config = configStore.load()
        let snapshotStore = UserDefaultsTabSnapshotStore()
        self.tabManager = TabManager(snapshotStore: snapshotStore, config: config)
        self.host = TabWebViewHost(tabManager: tabManager, configStore: configStore,
                                   scriptStore: scriptStore, gmStore: gmStore)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        buildLayout()
        applyTheme()

        BrowserEngine.shared.apply(config: config, matcher: BlocklistSource.matcher())
        host.onActiveWebViewChange = { [weak self] webView in self?.attach(webView) }
        host.onOpenNewTab = { [weak self] url in self?.openNewTab(url: url) }

        BrowserEngine.shared.updateContentBlocker { _ in }
        restoreOrCreateTabs()
        registerNotifications()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadSettingsIfNeeded()
    }

    private func buildLayout() {
        let safe = view.safeAreaLayoutGuide

        let addressBar = UIView()
        addressBar.translatesAutoresizingMaskIntoConstraints = false
        addressBar.backgroundColor = Theme.surface
        addressBar.layer.cornerRadius = 14
        addressBar.layer.cornerCurve = .continuous

        lockIcon.image = UIImage(systemName: "lock.fill")
        lockIcon.tintColor = Theme.secondaryText
        lockIcon.contentMode = .scaleAspectFit
        lockIcon.translatesAutoresizingMaskIntoConstraints = false
        lockIcon.setContentHuggingPriority(.required, for: .horizontal)

        addressField.translatesAutoresizingMaskIntoConstraints = false
        addressField.delegate = self
        addressField.returnKeyType = .go
        addressField.keyboardType = .URL
        addressField.autocapitalizationType = .none
        addressField.autocorrectionType = .no
        addressField.clearButtonMode = .whileEditing
        addressField.placeholder = "Search or enter address"

        reloadButton.translatesAutoresizingMaskIntoConstraints = false
        reloadButton.addTarget(self, action: #selector(reloadOrStop), for: .touchUpInside)

        [lockIcon, addressField, reloadButton].forEach(addressBar.addSubview)

        NSLayoutConstraint.activate([
            addressBar.heightAnchor.constraint(equalToConstant: 44),
            lockIcon.leadingAnchor.constraint(equalTo: addressBar.leadingAnchor, constant: 12),
            lockIcon.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            lockIcon.widthAnchor.constraint(equalToConstant: 14),
            addressField.leadingAnchor.constraint(equalTo: lockIcon.trailingAnchor, constant: 8),
            addressField.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            reloadButton.leadingAnchor.constraint(equalTo: addressField.trailingAnchor, constant: 6),
            reloadButton.trailingAnchor.constraint(equalTo: addressBar.trailingAnchor, constant: -10),
            reloadButton.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            reloadButton.widthAnchor.constraint(equalToConstant: 28)
        ])

        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.progressTintColor = Theme.accent
        progressBar.trackTintColor = .clear
        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.clipsToBounds = true

        startPage.translatesAutoresizingMaskIntoConstraints = false
        startPage.onSubmit = { [weak self] text in
            self?.hideStartPage()
            self?.load(address: text)
        }
        contentContainer.addSubview(startPage)

        let toolbar = buildToolbar()
        view.addSubview(addressBar)
        view.addSubview(progressBar)
        view.addSubview(contentContainer)
        view.addSubview(toolbar)
        toolbar.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            addressBar.topAnchor.constraint(equalTo: safe.topAnchor, constant: 6),
            addressBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 12),
            addressBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -12),
            progressBar.topAnchor.constraint(equalTo: addressBar.bottomAnchor, constant: 4),
            progressBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 2),
            contentContainer.topAnchor.constraint(equalTo: progressBar.bottomAnchor),
            contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: toolbar.topAnchor),
            startPage.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            startPage.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
            startPage.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            startPage.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            toolbar.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 50)
        ])
    }

    private func buildToolbar() -> UIView {
        let toolbar = UIView()
        toolbar.backgroundColor = Theme.background
        let stack = UIStackView(arrangedSubviews: [backButton, forwardButton, shareButton,
                                                  homeButton, settingsButton, tabsButton, newTabButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.distribution = .equalCentering
        stack.alignment = .center
        toolbar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: toolbar.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: toolbar.trailingAnchor, constant: -16),
            stack.centerYAnchor.constraint(equalTo: toolbar.centerYAnchor)
        ])

        backButton.addTarget(self, action: #selector(goBack), for: .touchUpInside)
        forwardButton.addTarget(self, action: #selector(goForward), for: .touchUpInside)
        shareButton.addTarget(self, action: #selector(sharePage), for: .touchUpInside)
        homeButton.addTarget(self, action: #selector(goHome), for: .touchUpInside)
        settingsButton.addTarget(self, action: #selector(showSettings), for: .touchUpInside)
        tabsButton.addTarget(self, action: #selector(showTabs), for: .touchUpInside)
        newTabButton.addTarget(self, action: #selector(openBlankTab), for: .touchUpInside)
        for button in [backButton, forwardButton, shareButton, homeButton, settingsButton, tabsButton, newTabButton] {
            button.tintColor = Theme.text
            button.setContentHuggingPriority(.required, for: .horizontal)
        }
        backButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        forwardButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        shareButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
        homeButton.setImage(UIImage(systemName: "house"), for: .normal)
        settingsButton.setImage(UIImage(systemName: "gearshape"), for: .normal)
        tabsButton.setImage(UIImage(systemName: "square.on.square"), for: .normal)
        newTabButton.setImage(UIImage(systemName: "plus"), for: .normal)
        backButton.isEnabled = false
        forwardButton.isEnabled = false
        return toolbar
    }

    private func applyTheme() {
        view.backgroundColor = Theme.background
        addressField.textColor = Theme.text
        addressField.attributedPlaceholder = NSAttributedString(
            string: "Search or enter address",
            attributes: [.foregroundColor: Theme.secondaryText])
    }

    private func registerNotifications() {
        NotificationCenter.default.addObserver(self, selector: #selector(reloadSettingsIfNeeded),
                                               name: .prismaSettingsChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChange(_:)),
                                               name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)),
                                               name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    private func restoreOrCreateTabs() {
        tabManager.restore()
        if tabManager.tabs.isEmpty {
            tabManager.newTab(url: URL(string: config.homePage))
        } else {
            tabManager.select(tabManager.selectedID ?? tabManager.tabs[0].id)
        }
    }

    @objc private func reloadSettingsIfNeeded() {
        let latest = configStore.load()
        guard latest != config else { return }
        config = latest
        host.reloadConfig()
        BrowserEngine.shared.apply(config: config, matcher: BlocklistSource.matcher())
        BrowserEngine.shared.updateContentBlocker { _ in }
        tabManager.apply(config: config)
    }

    private func attach(_ webView: BrowserWebView?) {
        guard let webView = webView else {
            addressField.text = ""
            return
        }
        guard currentWebView !== webView else {
            updateChrome()
            return
        }
        currentWebView?.webView.removeFromSuperview()
        let wk = webView.webView
        wk.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.insertSubview(wk, belowSubview: startPage)
        NSLayoutConstraint.activate([
            wk.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            wk.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
            wk.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            wk.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor)
        ])
        currentWebView = webView
        bindChromeUpdates(webView)
        updateStartPageVisibility()
        updateChrome()
    }

    /// The host owns the web view, so the browser screen re-attaches its own
    /// observers whenever a different web view becomes active.
    private func bindChromeUpdates(_ webView: BrowserWebView) {
        webView.onTitleChange = { [weak self] _ in self?.updateChrome() }
        webView.onURLChange = { [weak self] _ in
            self?.updateStartPageVisibility()
            self?.updateChrome()
        }
        webView.onLoadingChange = { [weak self] _, progress in
            self?.progressBar.progress = Float(progress)
            self?.updateChrome()
        }
        webView.onCanGoBackForward = { [weak self] _, _ in self?.updateChrome() }
    }

    /// The start page is an overlay, so it never becomes a history entry.
    private func updateStartPageVisibility() {
        let url = currentWebView?.webView.url
        let showStart = url == nil || url?.absoluteString == "about:home"
        startPage.isHidden = !showStart
        if showStart {
            currentWebView?.webView.isHidden = true
            startPage.focus()
        } else {
            currentWebView?.webView.isHidden = false
        }
    }

    private func hideStartPage() {
        startPage.isHidden = true
        currentWebView?.webView.isHidden = false
    }

    private func updateChrome() {
        let wk = currentWebView?.webView
        backButton.isEnabled = wk?.canGoBack ?? false
        forwardButton.isEnabled = wk?.canGoForward ?? false
        reloadButton.setImage(UIImage(systemName: wk?.isLoading == true ? "xmark" : "arrow.clockwise"), for: .normal)
        if !addressField.isFirstResponder {
            addressField.text = AddressBar.displayText(for: wk?.url)
        }
        if let title = wk?.title, !title.isEmpty {
            navigationItem.title = title
        }
        progressBar.progress = Float(wk?.estimatedProgress ?? 0)
        progressBar.isHidden = !(wk?.isLoading ?? false)
        lockIcon.image = UIImage(systemName: (wk?.url?.scheme == "https") ? "lock.fill" : "exclamationmark.triangle.fill")
        tabsButton.accessibilityLabel = "\(tabManager.tabs.count) tabs"
    }

    // MARK: - Actions

    @objc private func reloadOrStop() {
        guard let wk = currentWebView?.webView else { return }
        if wk.isLoading { wk.stopLoading() } else { _ = wk.reload() }
    }

    @objc private func goBack() {
        guard let webView = currentWebView, let tab = tabManager.selectedTab else { return }
        // WKWebView's own list covers same-tab navigations; the tab history
        // covers entries restored after an app relaunch.
        if webView.webView.canGoBack {
            _ = webView.webView.goBack()
        } else if let entry = tab.history.back() {
            host.ensureWebView(for: tab).load(entry.url)
        }
    }

    @objc private func goForward() {
        guard let webView = currentWebView, let tab = tabManager.selectedTab else { return }
        if webView.webView.canGoForward {
            _ = webView.webView.goForward()
        } else if let entry = tab.history.forward() {
            host.ensureWebView(for: tab).load(entry.url)
        }
    }

    @objc private func goHome() {
        startPage.reset()
        addressField.text = ""
        updateStartPageVisibility()
    }

    @objc private func sharePage() {
        guard let url = currentWebView?.webView.url else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = shareButton
        present(activity, animated: true)
    }

    @objc private func showSettings() {
        guard let presenter = settingsPresenter else { return }
        let nav = UINavigationController(rootViewController: presenter.makeViewController())
        nav.modalPresentationStyle = .formSheet
        present(nav, animated: true)
    }

    @objc private func openBlankTab() {
        openNewTab(url: nil)
    }

    @objc private func showTabs() {
        let sheet = TabSwitcherViewController(tabManager: tabManager, host: host)
        sheet.loadViewIfNeeded()
        sheet.onSelect = { [weak self] id in
            guard let self = self else { return }
            self.tabManager.select(id)
            self.dismiss(animated: true) { self.attach(self.host.activeWebView) }
        }
        sheet.onClose = { [weak self] id in
            guard let self = self else { return }
            self.tabManager.close(id)
            self.host.closeWebView(for: id)
            self.attach(self.host.activeWebView)
        }
        sheet.onNewTab = { [weak self] in
            self?.dismiss(animated: true) { self?.openNewTab(url: nil) }
        }
        sheet.onCloseAll = { [weak self] in
            self?.tabManager.closeAll()
            self?.dismiss(animated: true) { self?.openNewTab(url: nil) }
        }
        let nav = UINavigationController(rootViewController: sheet)
        nav.modalPresentationStyle = .pageSheet
        present(nav, animated: true)
    }

    func openNewTab(url: URL?) {
        tabManager.newTab(url: url)
        attach(host.activeWebView)
        if let url = url, let tab = tabManager.selectedTab {
            host.ensureWebView(for: tab).load(url)
        } else {
            startPage.focus()
        }
    }

    func load(address: String) {
        guard let tab = tabManager.selectedTab else { return }
        guard let url = AddressBar.url(from: address, engine: config.searchEngine) else { return }
        let webView = host.ensureWebView(for: tab)
        webView.load(url)
        attach(webView)
    }

    @objc private func keyboardWillChange(_ note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let overlap = max(0, view.bounds.maxY - view.convert(frame, from: nil).minY)
        additionalSafeAreaInsets.bottom = max(0, overlap - view.safeAreaInsets.bottom)
    }

    @objc private func keyboardWillHide(_ note: Notification) {
        additionalSafeAreaInsets.bottom = 0
    }
}

extension BrowserViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        let text = textField.text ?? ""
        _ = textField.resignFirstResponder()
        load(address: text)
        return true
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        textField.selectAll(nil)
    }
}

enum Theme {
    static let background = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.055, green: 0.067, blue: 0.086, alpha: 1)
                                          : UIColor(red: 0.97, green: 0.975, blue: 0.985, alpha: 1)
    }
    static let surface = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.11, green: 0.13, blue: 0.16, alpha: 1)
                                          : UIColor.white
    }
    static let text = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.9, green: 0.93, blue: 0.97, alpha: 1)
                                          : UIColor(red: 0.09, green: 0.1, blue: 0.12, alpha: 1)
    }
    static let secondaryText = UIColor.secondaryLabel
    static let accent = UIColor(red: 0.12, green: 0.61, blue: 0.94, alpha: 1)
    static let danger = UIColor.systemRed
}

extension Notification.Name {
    static let prismaSettingsChanged = Notification.Name("prisma.settings.changed")
}
