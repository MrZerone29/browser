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
    private let addressBar = UIView()
    private let addressFieldContainer = UIView()
    private let addressField = UITextField()
    private let lockIcon = UIImageView()
    private let reloadButton = UIButton(type: .system)
    private let backButton = UIButton(type: .system)
    private let forwardButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private let tabsButton = UIButton(type: .system)
    private let newTabButton = UIButton(type: .system)
    private let homeButton = UIButton(type: .system)
    private let menuButton = UIButton(type: .system)
    private let floatingButton = FloatingMenuButton()
    private var currentWebView: BrowserWebView?
    private let startPage = StartPageView(frame: .zero)
    private lazy var chrome = ChromeContainerView(addressBar: addressSlot, toolbar: buildToolbar())
    private let addressSlot = UIView()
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
        chrome.setToolbarAtTop(true)
        floatingButton.onTap = { [weak self] in self?.showQuickMenu() }
        floatingButton.onToggleChrome = { [weak self] in
            self?.chrome.toggleChrome()
            self?.updateFloatingButton()
        }
        restoreOrCreateTabs()
        registerNotifications()
        installGestures()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadSettingsIfNeeded()
    }

    private func buildLayout() {
        view.addSubview(chrome)
        chrome.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            chrome.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            chrome.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chrome.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chrome.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        buildAddressBar()
        let contentContainer = chrome.contentContainer

        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.progressTintColor = Theme.accent
        progressBar.trackTintColor = .clear
        contentContainer.addSubview(progressBar)

        startPage.translatesAutoresizingMaskIntoConstraints = false
        startPage.onSubmit = { [weak self] text in
            self?.hideStartPage()
            self?.load(address: text)
        }
        contentContainer.addSubview(startPage)

        floatingButton.place(in: contentContainer, above: contentContainer.bottomAnchor)
        floatingButton.update(chromeHidden: false)

        NSLayoutConstraint.activate([
            progressBar.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            progressBar.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 2),
            startPage.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            startPage.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
            startPage.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            startPage.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor)
        ])
    }

    private func buildAddressBar() {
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

        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.setImage(UIImage(systemName: "ellipsis"), for: .normal)
        menuButton.tintColor = Theme.text
        menuButton.addTarget(self, action: #selector(showMenu), for: .touchUpInside)

        [lockIcon, addressField, reloadButton, menuButton].forEach(addressBar.addSubview)
        addressSlot.addSubview(addressBar)
        addressBar.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            addressBar.topAnchor.constraint(equalTo: addressSlot.topAnchor, constant: 6),
            addressBar.bottomAnchor.constraint(equalTo: addressSlot.bottomAnchor, constant: -6),
            addressBar.leadingAnchor.constraint(equalTo: addressSlot.leadingAnchor, constant: 12),
            addressBar.trailingAnchor.constraint(equalTo: addressSlot.trailingAnchor, constant: -12),
            lockIcon.leadingAnchor.constraint(equalTo: addressBar.leadingAnchor, constant: 12),
            lockIcon.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            lockIcon.widthAnchor.constraint(equalToConstant: 14),
            addressField.leadingAnchor.constraint(equalTo: lockIcon.trailingAnchor, constant: 8),
            addressField.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            reloadButton.leadingAnchor.constraint(equalTo: addressField.trailingAnchor, constant: 6),
            reloadButton.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            reloadButton.widthAnchor.constraint(equalToConstant: 28),
            menuButton.leadingAnchor.constraint(equalTo: reloadButton.trailingAnchor, constant: 4),
            menuButton.trailingAnchor.constraint(equalTo: addressBar.trailingAnchor, constant: -8),
            menuButton.centerYAnchor.constraint(equalTo: addressBar.centerYAnchor),
            menuButton.widthAnchor.constraint(equalToConstant: 28)
        ])
    }

    private func buildToolbar() -> UIView {
        let toolbar = UIView()
        toolbar.backgroundColor = Theme.background
        let stack = UIStackView(arrangedSubviews: [backButton, forwardButton, homeButton,
                                                  shareButton, tabsButton, newTabButton])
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
        tabsButton.addTarget(self, action: #selector(showTabs), for: .touchUpInside)
        newTabButton.addTarget(self, action: #selector(openBlankTab), for: .touchUpInside)
        for button in [backButton, forwardButton, homeButton, shareButton, tabsButton, newTabButton] {
            button.tintColor = Theme.text
            button.setContentHuggingPriority(.required, for: .horizontal)
        }
        backButton.setImage(UIImage(systemName: "chevron.left"), for: .normal)
        forwardButton.setImage(UIImage(systemName: "chevron.right"), for: .normal)
        shareButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
        homeButton.setImage(UIImage(systemName: "house"), for: .normal)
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
        chrome.setToolbarAtTop(true)
        applyZoom()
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
        let contentContainer = chrome.contentContainer
        contentContainer.insertSubview(wk, belowSubview: startPage)
        NSLayoutConstraint.activate([
            wk.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            wk.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
            wk.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            wk.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor)
        ])
        currentWebView = webView
        wk.pageZoom = CGFloat(config.pageZoom)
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
        }
    }

    func load(address: String) {
        guard let tab = tabManager.selectedTab else { return }
        guard let url = AddressBar.url(from: address, engine: config.searchEngine) else { return }
        let webView = host.ensureWebView(for: tab)
        webView.load(url)
        attach(webView)
    }

    // MARK: - Quick menu

    private func updateFloatingButton() {
        floatingButton.update(chromeHidden: chrome.isChromeHidden)
    }

    private func showQuickMenu() {
        let sections: [[MenuEntry]] = [
            [
                MenuEntry(title: chrome.isChromeHidden ? "Show bars" : "Hide bars") { [weak self] in
                    self?.chrome.toggleChrome()
                    self?.updateFloatingButton()
                },
                MenuEntry(title: config.desktopSiteByDefault ? "Request mobile site" : "Request desktop site") { [weak self] in
                    self?.toggleDesktopSite()
                }
            ],
            [
                MenuEntry(title: "Run saved JavaScript...", enabled: config.javaScriptEnabled) { [weak self] in
                    self?.chooseSavedScript()
                },
                MenuEntry(title: "Run JavaScript...", enabled: config.javaScriptEnabled) { [weak self] in
                    self?.promptJavaScript()
                },
                MenuEntry(title: "Web inspector",
                          enabled: config.javaScriptEnabled && currentWebView?.webView.isInspectable == true) { [weak self] in
                    self?.openWebInspector()
                }
            ],
            [
                MenuEntry(title: "DNS: \(dnsSummary)", checked: config.dns.mode == .custom) { [weak self] in
                    self?.chooseDNS()
                },
                MenuEntry(title: "Block ads", checked: config.dns.blockAds) { [weak self] in
                    self?.toggleBlocking(ads: true)
                },
                MenuEntry(title: "Block trackers", checked: config.dns.blockTrackers) { [weak self] in
                    self?.toggleBlocking(ads: false)
                }
            ],
            [
                MenuEntry(title: "Zoom in") { [weak self] in self?.zoomIn() },
                MenuEntry(title: "Zoom out") { [weak self] in self?.zoomOut() },
                MenuEntry(title: "Search engine: \(config.searchEngine.name)") { [weak self] in
                    self?.chooseSearchEngine()
                },
                MenuEntry(title: "Settings...") { [weak self] in self?.showSettings() }
            ]
        ]
        let menu = QuickMenuViewController(sections: sections,
                                           titles: ["Browser", "Tools", "Network", "View"])
        menu.popoverPresentationController?.sourceView = floatingButton
        menu.popoverPresentationController?.sourceRect = floatingButton.bounds
        present(menu, animated: true)
    }

    private var dnsSummary: String {
        config.dns.mode == .custom ? "custom" : "system"
    }

    private func chooseSavedScript() {
        let scripts = scriptStore.scripts
        guard !scripts.isEmpty else {
            alert(title: "No saved scripts", message: "Add a userscript in Settings first.")
            return
        }
        let sheet = UIAlertController(title: "Run saved JavaScript", message: nil, preferredStyle: .actionSheet)
        for script in scripts {
            sheet.addAction(UIAlertAction(title: script.name, style: .default) { [weak self] _ in
                self?.runJavaScript(script.source)
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = floatingButton
        present(sheet, animated: true)
    }

    private func promptJavaScript() {
        let alert = UIAlertController(title: "Run JavaScript", message: nil, preferredStyle: .alert)
        alert.addTextField { field in
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.placeholder = "document.title"
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Run", style: .default) { [weak self, weak alert] _ in
            self?.runJavaScript(alert?.textFields?.first?.text ?? "")
        })
        present(alert, animated: true)
    }

    private func runJavaScript(_ source: String) {
        let code = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty, let webView = currentWebView?.webView else { return }
        webView.evaluateJavaScript(code) { [weak self] result, error in
            if let error = error {
                self?.alert(title: "JavaScript error", message: error.localizedDescription)
            } else if let result = result, !(result is NSNull) {
                self?.alert(title: "Result", message: String(describing: result))
            }
        }
    }

    private func openWebInspector() {
        guard let webView = currentWebView?.webView, webView.isInspectable else {
            alert(title: "Web inspector", message: "Connect the device to a Mac and open Safari > Develop to inspect this page.")
            return
        }
        // Inspectable pages show up in Safari's Develop menu; there is no
        // in-app inspector to open, so point the user at the right place.
        alert(title: "Web inspector", message: "Attach the device to a Mac and pick this page under Safari > Develop.")
    }

    private func chooseDNS() {
        let sheet = UIAlertController(title: "DNS", message: nil, preferredStyle: .actionSheet)
        let options: [(String, DNSConfig.Mode, String)] = [
            ("System default", .automatic, ""),
            ("Cloudflare 1.1.1.1", .custom, DNSConfig.cloudflare),
            ("Google 8.8.8.8", .custom, DNSConfig.google),
            ("Quad9 9.9.9.9", .custom, DNSConfig.quad9),
            ("AdGuard", .custom, DNSConfig.adGuard)
        ]
        for (title, mode, server) in options {
            sheet.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                guard let self = self else { return }
                self.config.dns.mode = mode
                if mode == .custom { self.config.dns.primaryServer = server }
                self.saveNetworkSettings()
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = floatingButton
        present(sheet, animated: true)
    }

    private func toggleBlocking(ads: Bool) {
        if ads {
            config.dns.blockAds.toggle()
        } else {
            config.dns.blockTrackers.toggle()
        }
        saveNetworkSettings()
    }

    private func saveNetworkSettings() {
        configStore.save(config)
        BrowserEngine.shared.apply(config: config, matcher: BlocklistSource.matcher())
        BrowserEngine.shared.updateContentBlocker { _ in }
        host.reloadConfig()
        NotificationCenter.default.post(name: .prismaSettingsChanged, object: nil)
    }

    private func chooseSearchEngine() {
        let sheet = UIAlertController(title: "Search engine", message: nil, preferredStyle: .actionSheet)
        for engine in SearchEngine.all {
            sheet.addAction(UIAlertAction(title: engine.name, style: .default) { [weak self] _ in
                guard let self = self else { return }
                self.config.searchEngineName = engine.name
                self.configStore.save(self.config)
            })
        }
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = floatingButton
        present(sheet, animated: true)
    }

    private func alert(title: String, message: String?) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    @objc private func toggleDesktopSite() {
        config.desktopSiteByDefault.toggle()
        configStore.save(config)
        host.reloadConfig()
        currentWebView?.webView.reload()
        NotificationCenter.default.post(name: .prismaSettingsChanged, object: nil)
    }

    // MARK: - Zoom

    @objc private func zoomIn() {
        changeZoom(by: 1.25)
    }

    @objc private func zoomOut() {
        changeZoom(by: 0.8)
    }

    private func changeZoom(by factor: Double) {
        var updated = config
        updated.zoomBy(factor)
        guard updated.pageZoom != config.pageZoom else { return }
        config = updated
        configStore.save(config)
        applyZoom()
    }

    /// The configured level applies to every tab, so a reload keeps it.
    private func applyZoom() {
        for tab in tabManager.tabs {
            host.webView(for: tab.id)?.webView.pageZoom = CGFloat(config.pageZoom)
        }
    }

    // MARK: - Gestures and chrome visibility

    private func installGestures() {
        let edgeBack = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleEdgeBack(_:)))
        edgeBack.edges = .left
        let edgeForward = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleEdgeForward(_:)))
        edgeForward.edges = .right
        view.addGestureRecognizer(edgeBack)
        view.addGestureRecognizer(edgeForward)
    }

    @objc private func handleEdgeBack(_ gesture: UIScreenEdgePanGestureRecognizer) {
        if gesture.state == .ended { goBack() }
    }

    @objc private func handleEdgeForward(_ gesture: UIScreenEdgePanGestureRecognizer) {
        if gesture.state == .ended { goForward() }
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
