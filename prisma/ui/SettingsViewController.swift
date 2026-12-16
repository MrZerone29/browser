import UIKit

/// Privacy, DNS, search, performance and userscript settings.
final class SettingsViewController: UITableViewController {
    private let configStore: ConfigStoring
    private let scriptStore: UserScriptStore
    private let gmStore: GMValueStore
    private var config: AppConfig
    private let proxyManager = DNSProxyManager.shared
    private var proxyState: DNSProxyManager.State = .unknown

    private enum Section: Int, CaseIterable {
        case dns, blocking, search, performance, scripts, privacy, about
    }

    private let dnsPresets = [
        ("Cloudflare 1.1.1.1", DNSConfig.cloudflare),
        ("Google 8.8.8.8", DNSConfig.google),
        ("Quad9 9.9.9.9", DNSConfig.quad9),
        ("AdGuard", DNSConfig.adGuard)
    ]

    init(configStore: ConfigStoring, scriptStore: UserScriptStore, gmStore: GMValueStore) {
        self.configStore = configStore
        self.scriptStore = scriptStore
        self.gmStore = gmStore
        self.config = configStore.load()
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Settings"
        view.backgroundColor = Theme.background
        tableView.backgroundColor = Theme.background
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done,
                                                            target: self, action: #selector(done))
        proxyManager.onChange = { [weak self] state in
            self?.proxyState = state
            self?.tableView.reloadSections(IndexSet(integer: Section.dns.rawValue), with: .none)
        }
        proxyManager.load()
    }

    @objc private func done() { dismiss(animated: true) }

    private func save() {
        configStore.save(config)
        DNSProxySettings.save(enabled: config.dns.mode == .custom,
                              servers: config.dns.activeServers,
                              blocking: config.dns.isAdBlockingEnabled)
        NotificationCenter.default.post(name: .prismaSettingsChanged, object: nil)
        tableView.reloadData()
    }

    // MARK: - Table

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .dns: return config.dns.mode == .custom ? 4 : 2
        case .blocking: return 3
        case .search: return SearchEngine.all.count
        case .performance: return 5
        case .scripts: return scriptStore.scripts.count + 1
        case .privacy: return 4
        case .about: return 2
        default: return 0
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .dns: return "DNS"
        case .blocking: return "Ad and tracker blocking"
        case .search: return "Search engine"
        case .performance: return "Appearance and performance"
        case .scripts: return "Userscripts"
        case .privacy: return "Privacy"
        case .about: return "About"
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .dns:
            return "Queries are sent encrypted (DNS over HTTPS). The system-wide DNS proxy needs the Prisma DNS extension to be built and signed with your provisioning profile."
        case .blocking:
            return "Blocking uses WebKit content rules in the browser and the DNS blocklist when the DNS proxy is on. Lists are never updated from the network behind your back."
        case .privacy:
            return "Browsing history is never stored: each tab keeps its own back/forward list in memory only, and it is gone when the tab closes. Cookies and logins persist so sites keep you signed in."
        default:
            return nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        cell.textLabel?.textColor = Theme.text
        cell.accessoryView = nil
        cell.accessoryType = .none
        cell.textLabel?.text = nil

        switch Section(rawValue: indexPath.section) {
        case .dns:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Use custom DNS"
                cell.accessoryView = switchControl(isOn: config.dns.mode == .custom, action: #selector(toggleCustomDNS))
            } else if indexPath.row == 1 {
                cell.textLabel?.text = "DNS proxy: \(proxyState.label)"
                cell.accessoryType = .disclosureIndicator
            } else if indexPath.row == 2 {
                cell.textLabel?.text = "Primary: \(shortHost(config.dns.primaryServer))"
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.textLabel?.text = "Secondary: \(shortHost(config.dns.secondaryServer))"
                cell.accessoryType = .disclosureIndicator
            }
        case .blocking:
            let titles = ["Block ads", "Block trackers", "Block malware domains"]
            let values = [config.dns.blockAds, config.dns.blockTrackers, config.dns.blockMalware]
            cell.textLabel?.text = titles[indexPath.row]
            cell.accessoryView = switchControl(isOn: values[indexPath.row], action: #selector(toggleBlocking(_:)))
            (cell.accessoryView as? UISwitch)?.tag = indexPath.row
        case .search:
            let engine = SearchEngine.all[indexPath.row]
            cell.textLabel?.text = engine.name
            cell.accessoryType = engine.name == config.searchEngineName ? .checkmark : .none
        case .performance:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Cache \(config.maxCachedTabs) tabs"
            } else if indexPath.row == 1 {
                cell.textLabel?.text = "History per tab: \(config.maxTabHistory)"
            } else if indexPath.row == 2 {
                cell.textLabel?.text = "Desktop site by default"
                cell.accessoryView = switchControl(isOn: config.desktopSiteByDefault, action: #selector(toggleDesktop))
            } else if indexPath.row == 3 {
                cell.textLabel?.text = "Toolbar at top"
                cell.accessoryView = switchControl(isOn: config.toolbarAtTop, action: #selector(toggleToolbarPosition))
            } else {
                cell.textLabel?.text = "Hide toolbar while scrolling"
                cell.accessoryView = switchControl(isOn: config.hideChromeWhileScrolling, action: #selector(toggleHideChrome))
            }
        case .scripts:
            if indexPath.row < scriptStore.scripts.count {
                let script = scriptStore.scripts[indexPath.row]
                cell.textLabel?.text = script.name
                cell.accessoryView = switchControl(isOn: script.enabled, action: #selector(toggleScript(_:)))
                (cell.accessoryView as? UISwitch)?.tag = indexPath.row
            } else {
                cell.textLabel?.text = "Add userscript…"
                cell.textLabel?.textColor = Theme.accent
            }
        case .privacy:
            let titles = ["Clear cache", "Clear cookies and site data", "JavaScript enabled", "UserScripts enabled"]
            cell.textLabel?.text = titles[indexPath.row]
            if indexPath.row == 2 {
                cell.accessoryView = switchControl(isOn: config.javaScriptEnabled, action: #selector(toggleJavaScript))
            } else if indexPath.row == 3 {
                cell.accessoryView = switchControl(isOn: config.userScriptsEnabled, action: #selector(toggleUserScripts))
            } else {
                cell.textLabel?.textColor = indexPath.row == 1 ? Theme.danger : Theme.text
            }
        case .about:
            cell.textLabel?.text = indexPath.row == 0 ? "Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")" : "Deployment target: iOS 15+"
            cell.selectionStyle = .none
        default:
            break
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .dns:
            if indexPath.row == 1 { toggleProxy() }
            if indexPath.row == 2 { editServer(primary: true) }
            if indexPath.row == 3 { editServer(primary: false) }
        case .search:
            config.searchEngineName = SearchEngine.all[indexPath.row].name
            save()
        case .performance:
            if indexPath.row == 0 { adjustCachedTabs() }
            if indexPath.row == 1 { adjustHistoryLimit() }
            if indexPath.row == 3 { toggleToolbarPosition() }
        case .scripts:
            if indexPath.row >= scriptStore.scripts.count { addScript() }
        case .privacy:
            if indexPath.row == 0 { BrowserEngine.shared.clearCaches() }
            if indexPath.row == 1 { confirmClearCookies() }
        default:
            break
        }
    }

    // MARK: - Helpers

    private func switchControl(isOn: Bool, action: Selector) -> UISwitch {
        let control = UISwitch()
        control.isOn = isOn
        control.onTintColor = Theme.accent
        control.addTarget(self, action: action, for: .valueChanged)
        return control
    }

    private func shortHost(_ server: String) -> String {
        URL(string: server)?.host ?? server
    }

    @objc private func toggleCustomDNS(_ sender: UISwitch) {
        config.dns.mode = sender.isOn ? .custom : .automatic
        save()
    }

    @objc private func toggleBlocking(_ sender: UISwitch) {
        switch sender.tag {
        case 0: config.dns.blockAds = sender.isOn
        case 1: config.dns.blockTrackers = sender.isOn
        default: config.dns.blockMalware = sender.isOn
        }
        save()
    }

    @objc private func toggleDesktop(_ sender: UISwitch) {
        config.desktopSiteByDefault = sender.isOn
        save()
    }

    @objc private func toggleToolbarPosition() {
        config.toolbarAtTop.toggle()
        save()
    }

    @objc private func toggleHideChrome(_ sender: UISwitch) {
        config.hideChromeWhileScrolling = sender.isOn
        save()
    }

    @objc private func toggleJavaScript(_ sender: UISwitch) {
        config.javaScriptEnabled = sender.isOn
        save()
    }

    @objc private func toggleUserScripts(_ sender: UISwitch) {
        config.userScriptsEnabled = sender.isOn
        save()
    }

    @objc private func toggleScript(_ sender: UISwitch) {
        guard scriptStore.scripts.indices.contains(sender.tag) else { return }
        scriptStore.toggle(id: scriptStore.scripts[sender.tag].id)
        NotificationCenter.default.post(name: .prismaSettingsChanged, object: nil)
        tableView.reloadData()
    }

    private func toggleProxy() {
        let enable = proxyState != .enabled
        proxyManager.setEnabled(enable) { [weak self] state in
            self?.proxyState = state
            self?.tableView.reloadSections(IndexSet(integer: Section.dns.rawValue), with: .none)
        }
    }

    private func editServer(primary: Bool) {
        let sheet = UIAlertController(title: primary ? "Primary DNS" : "Secondary DNS",
                                      message: "Choose a preset or enter a DNS over HTTPS URL.",
                                      preferredStyle: .actionSheet)
        for preset in dnsPresets {
            sheet.addAction(UIAlertAction(title: preset.0, style: .default) { _ in
                if primary { self.config.dns.primaryServer = preset.1 } else { self.config.dns.secondaryServer = preset.1 }
                self.save()
            })
        }
        sheet.addAction(UIAlertAction(title: "Custom URL…", style: .default) { _ in
            self.editCustomServer(primary: primary)
        })
        sheet.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        sheet.popoverPresentationController?.sourceView = tableView
        present(sheet, animated: true)
    }

    private func editCustomServer(primary: Bool) {
        let alert = UIAlertController(title: primary ? "Primary DNS" : "Secondary DNS",
                                      message: "DNS over HTTPS endpoint URL", preferredStyle: .alert)
        alert.addTextField { field in
            field.text = primary ? self.config.dns.primaryServer : self.config.dns.secondaryServer
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { _ in
            let text = alert.textFields?.first?.text ?? ""
            guard DNSConfig.isValidServerURL(text) else {
                self.showAlert("Invalid URL", "Enter an https:// address such as https://cloudflare-dns.com/dns-query")
                return
            }
            if primary { self.config.dns.primaryServer = text } else { self.config.dns.secondaryServer = text }
            self.save()
        })
        present(alert, animated: true)
    }

    private func adjustHistoryLimit() {
        let alert = UIAlertController(title: "History per tab", message: nil, preferredStyle: .alert)
        let range = AppConfig.maxTabHistoryRange
        alert.message = "Between \(range.lowerBound) and \(range.upperBound) entries."
        alert.addTextField { field in
            field.text = String(self.config.maxTabHistory)
            field.keyboardType = .numberPad
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { _ in
            if let value = Int(alert.textFields?.first?.text ?? ""), range.contains(value) {
                self.config.maxTabHistory = value
                self.save()
            }
        })
        present(alert, animated: true)
    }

    private func adjustCachedTabs() {
        let range = AppConfig.maxCachedTabsRange
        config.maxCachedTabs = config.maxCachedTabs >= range.upperBound ? range.lowerBound : config.maxCachedTabs + 1
        save()
    }

    private func addScript() {
        let alert = UIAlertController(title: "Add userscript", message: "Paste a user script (with its // ==UserScript== header).", preferredStyle: .alert)
        alert.addTextField { field in field.placeholder = "Name" }
        alert.addTextField { field in
            field.placeholder = "Script source"
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Add", style: .default) { _ in
            let name = alert.textFields?[0].text ?? "Userscript"
            let source = alert.textFields?[1].text ?? ""
            guard !source.isEmpty else { return }
            self.scriptStore.add(UserScriptParser.script(named: name, source: source))
            NotificationCenter.default.post(name: .prismaSettingsChanged, object: nil)
            self.tableView.reloadData()
        })
        present(alert, animated: true)
    }

    private func confirmClearCookies() {
        let alert = UIAlertController(title: "Clear cookies and site data?",
                                      message: "You will be signed out of every website.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear", style: .destructive) { _ in
            BrowserEngine.shared.clearCookiesAndSiteData()
            self.gmStore.clear()
        })
        present(alert, animated: true)
    }

    private func showAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
