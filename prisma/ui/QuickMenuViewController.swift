import UIKit

/// One row in the floating menu.
struct MenuEntry {
    let title: String
    let checked: Bool
    let enabled: Bool
    let action: () -> Void

    init(title: String, checked: Bool = false, enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.checked = checked
        self.enabled = enabled
        self.action = action
    }
}

/// Compact popover menu opened from the floating button: quick switches for
/// the browser, tools and the most used settings.
final class QuickMenuViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let sections: [[MenuEntry]]
    private let sectionTitles: [String]
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    init(sections: [[MenuEntry]], titles: [String]) {
        self.sections = sections
        self.sectionTitles = titles
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .popover
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        tableView.backgroundColor = Theme.background
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        let rows = sections.reduce(0) { $0 + $1.count }
        preferredContentSize = CGSize(width: 280, height: min(CGFloat(rows) * 44 + CGFloat(sections.count) * 46 + 40, 520))
    }

    func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sectionTitles.indices.contains(section) ? sectionTitles[section] : nil
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let entry = sections[indexPath.section][indexPath.row]
        cell.textLabel?.text = entry.title
        cell.textLabel?.textColor = entry.enabled ? Theme.text : Theme.secondaryText
        cell.accessoryType = entry.checked ? .checkmark : .none
        cell.selectionStyle = entry.enabled ? .default : .none
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let entry = sections[indexPath.section][indexPath.row]
        guard entry.enabled else { return }
        dismiss(animated: true) { entry.action() }
    }
}
