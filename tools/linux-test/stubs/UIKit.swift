// Minimal UIKit surface used by Prisma, so the iOS UI code can be
// type-checked on Linux. Declarations mirror the real UIKit API for the
// members the app touches; this file is never shipped to iOS.
#if !canImport(UIKit)
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public typealias CGFloat = Double
public typealias Selector = String

open class NSObject {
    public init() {}
    public func addObserver(_ observer: Any, forKeyPath keyPath: String, options: NSKeyValueObservingOptions, context: UnsafeMutableRawPointer?) {}
    public func removeObserver(_ observer: Any, forKeyPath keyPath: String) {}
    open func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {}
}
public extension IndexPath {
    var row: Int { self[1] }
    var section: Int { self[0] }
    var item: Int { self[1] }
}
public extension NSAttributedString.Key {
    static let foregroundColor = NSAttributedString.Key("foregroundColor")
    static let font = NSAttributedString.Key("font")
}
public final class NotificationCenter {
    public static let `default` = NotificationCenter()
    public func addObserver(_ observer: Any, selector: Selector, name: Notification.Name?, object: Any?) {}
    public func removeObserver(_ observer: Any) {}
    public func post(name: Notification.Name, object: Any?) {}
    public func post(name: Notification.Name, object: Any?, userInfo: [AnyHashable: Any]?) {}
}
public struct NSKeyValueObservingOptions: OptionSet {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let new = NSKeyValueObservingOptions(rawValue: 1)
    public static let old = NSKeyValueObservingOptions(rawValue: 2)
    public static let initial = NSKeyValueObservingOptions(rawValue: 4)
    public static let prior = NSKeyValueObservingOptions(rawValue: 8)
}
public enum NSKeyValueChangeKey { case newValue, oldValue, kind, indexes, notificationIsPrior }
open class UIResponder: NSObject {}

public class UIColor {
    public static let clear = UIColor()
    public static let white = UIColor()
    public static let black = UIColor()
    public static let secondaryLabel = UIColor()
    public static let systemRed = UIColor()
    public init() {}
    public convenience init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { self.init() }
    public convenience init(white: CGFloat, alpha: CGFloat) { self.init() }
    public convenience init(dynamicProvider: @escaping (UITraitCollection) -> UIColor) { self.init() }
    public var cgColor: CGColor { CGColor() }
    public func withAlphaComponent(_ alpha: CGFloat) -> UIColor { self }
    public static func dynamicProvider(_ provider: @escaping (UITraitCollection) -> UIColor) -> UIColor { UIColor() }
}
public class UITraitCollection {
    public enum UserInterfaceStyle { case unspecified, light, dark }
    public var userInterfaceStyle: UserInterfaceStyle { .light }
}
public class UIImage {
    public init() {}
    public convenience init?(systemName: String) { self.init() }
}
open class UIViewController: UIResponder {
    public var view: UIView!
    public var title: String?
    public var navigationItem: UINavigationItem!
    public var navigationController: UINavigationController?
    public var presentedViewController: UIViewController?
    public var modalPresentationStyle: UIModalPresentationStyle = .automatic
    public var preferredContentSize = CGSize()
    public var popoverPresentationController: UIPopoverPresentationController?
    public var additionalSafeAreaInsets = UIEdgeInsets()
    public var safeAreaInsets: UIEdgeInsets { UIEdgeInsets() }
    public var isModalInPresentation = false
    public var parent: UIViewController?
    public init(nibName: String?, bundle: Bundle?) {
        super.init()
        self.view = UIView()
        self.navigationItem = UINavigationItem()
    }
    public required init?(coder: NSCoder) { fatalError() }
    public override init() {
        super.init()
        self.view = UIView()
        self.navigationItem = UINavigationItem()
    }
    open func viewDidLoad() {}
    open func viewWillAppear(_ animated: Bool) {}
    open func viewDidAppear(_ animated: Bool) {}
    open func viewWillDisappear(_ animated: Bool) {}
    open func viewDidLayoutSubviews() {}
    public func loadViewIfNeeded() {}
    public func present(_ viewControllerToPresent: UIViewController, animated flag: Bool, completion: (() -> Void)? = nil) {}
    public func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {}
    public func addChild(_ child: UIViewController) {}
    public func didMove(toParent parent: UIViewController?) {}
}
public enum UIModalPresentationStyle { case automatic, fullScreen, pageSheet, formSheet, popover, overFullScreen, currentContext }
public class UINavigationController: UIViewController {
    public var viewControllers: [UIViewController] = []
    public init(rootViewController: UIViewController) {
        super.init()
        self.viewControllers = [rootViewController]
    }
    public required init?(coder: NSCoder) { fatalError() }
    public func setNavigationBarHidden(_ hidden: Bool, animated: Bool) {}
    public var isNavigationBarHidden: Bool { false }
}
public class UINavigationItem {
    public var title: String?
    public var leftBarButtonItem: UIBarButtonItem?
    public var rightBarButtonItem: UIBarButtonItem?
    public var rightBarButtonItems: [UIBarButtonItem]?
    public var leftBarButtonItems: [UIBarButtonItem]?
    public var searchController: UISearchController?
}
public class UIBarButtonItem {
    public enum SystemItem { case done, add, cancel, close, edit, save, search, refresh, compose }
    public enum Style { case plain, bordered, done }
    public init(barButtonSystemItem: SystemItem, target: Any?, action: Selector?) {}
    public init(title: String?, style: Style, target: Any?, action: Selector?) {}
    public init(image: UIImage?, style: Style, target: Any?, action: Selector?) {}
}
public class UISearchController: UIViewController {
    public var searchResultsUpdater: AnyObject?
    public init(searchResultsController: UIViewController?) { super.init() }
    public required init?(coder: NSCoder) { fatalError() }
}
public class UIView: UIResponder {
    public private(set) var superview: UIView?
    public var frame = CGRect()
    public var bounds = CGRect()
    public var center = CGPoint()
    public var backgroundColor: UIColor?
    public var tintColor: UIColor?
    public var alpha: CGFloat = 1
    public var isHidden = false
    public var clipsToBounds = false
    public var layer: CALayer = CALayer()
    public var safeAreaInsets = UIEdgeInsets()
    public var safeAreaLayoutGuide = UILayoutGuide()
    public var layoutMargins = UIEdgeInsets()
    public var translatesAutoresizingMaskIntoConstraints = true
    public var accessibilityLabel: String?
    public var accessibilityHint: String?
    public var accessibilityIdentifier: String?
    public var isUserInteractionEnabled = true
    public var tag = 0
    public var gestureRecognizers: [UIGestureRecognizer]? = []
    public var window: UIWindow?
    // Mirrors UIKit: -[UIView init] is a convenience initializer, so there is
    // no init() to override. A default argument keeps super.init() working.
    public init(frame: CGRect = CGRect()) { super.init(); self.frame = frame }
    public required init?(coder: NSCoder) { super.init() }
    public func addSubview(_ view: UIView) { view.superview = self }
    public func insertSubview(_ view: UIView, belowSubview siblingSubview: UIView) {}
    public func insertSubview(_ view: UIView, aboveSubview siblingSubview: UIView) {}
    public func insertSubview(_ view: UIView, at index: Int) {}
    public func removeFromSuperview() {}
    public func layoutIfNeeded() {}
    public func setNeedsLayout() {}
    public func sizeThatFits(_ size: CGSize) -> CGSize { size }
    public func systemLayoutSizeFitting(_ targetSize: CGSize) -> CGSize { targetSize }
    public func convert(_ rect: CGRect, from view: UIView?) -> CGRect { rect }
    public func convert(_ rect: CGRect, to view: UIView?) -> CGRect { rect }
    public func addGestureRecognizer(_ recognizer: UIGestureRecognizer) {}
    public func bringSubviewToFront(_ view: UIView) {}
    public func setContentHuggingPriority(_ priority: UILayoutPriority, for axis: NSLayoutConstraint.Axis) {}
    public func setContentCompressionResistancePriority(_ priority: UILayoutPriority, for axis: NSLayoutConstraint.Axis) {}
    public class func animate(withDuration duration: TimeInterval, animations: @escaping () -> Void, completion: ((Bool) -> Void)? = nil) {}
    public class func animate(withDuration duration: TimeInterval, animations: @escaping () -> Void) {}
}
public class UIWindow: UIView {
    public var rootViewController: UIViewController?
    public var isKeyWindow = true
    public var windowScene: UIWindowScene?
    public init(windowScene: UIWindowScene) { super.init(frame: CGRect()) }
    public required init?(coder: NSCoder) { super.init(frame: CGRect()) }
    public func makeKeyAndVisible() {}
    public func makeKey() {}
}
open class UIWindowScene: NSObject {
    public var windows: [UIWindow] = []
    public var interfaceOrientation: UIInterfaceOrientation { .portrait }
    public var activationState: UIScene.ActivationState { .foregroundActive }
    public var session: UISceneSession { UISceneSession() }
    public override init() { super.init() }
}
public enum UIInterfaceOrientation { case unknown, portrait, landscapeLeft, portraitUpsideDown, landscapeRight }
open class UIScene: NSObject, Hashable {
    public static func == (lhs: UIScene, rhs: UIScene) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    public enum ActivationState { case unattached, foregroundInactive, foregroundActive, background }
    public struct ConnectionOptions {
        public var urlContexts: Set<UIOpenURLContext> = []
        public init() {}
    }
    public var delegate: UISceneDelegate?
    public var activationState: ActivationState { .foregroundActive }
}
public final class UISceneSession: NSObject {
    public var role: String = ""
    public var scene: UIScene?
}
public final class UISceneConfiguration {
    public var name: String?
    public var sceneClass: AnyClass?
    public var delegateClass: AnyClass?
    public var sessionRole: String?
    public init(name: String?, sessionRole: String) {
        self.name = name
        self.sessionRole = sessionRole
    }
}
public protocol UISceneDelegate: AnyObject {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions)
}
public extension UISceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {}
}
public struct UIOpenURLContext: Hashable {
    public var url: URL = URL(string: "about:blank")!
    public init() {}
}
public protocol UIWindowSceneDelegate: UISceneDelegate {
    var window: UIWindow? { get set }
}
public class UILayoutGuide: NSObject {
    public var layoutFrame = CGRect()
    public var topAnchor: NSLayoutYAxisAnchor { NSLayoutYAxisAnchor() }
    public var bottomAnchor: NSLayoutYAxisAnchor { NSLayoutYAxisAnchor() }
    public var leadingAnchor: NSLayoutXAxisAnchor { NSLayoutXAxisAnchor() }
    public var trailingAnchor: NSLayoutXAxisAnchor { NSLayoutXAxisAnchor() }
    public var centerXAnchor: NSLayoutXAxisAnchor { NSLayoutXAxisAnchor() }
    public var centerYAnchor: NSLayoutYAxisAnchor { NSLayoutYAxisAnchor() }
    public var heightAnchor: NSLayoutDimension { NSLayoutDimension() }
    public var widthAnchor: NSLayoutDimension { NSLayoutDimension() }
}
public struct NSLayoutConstraint {
    public enum Axis { case horizontal, vertical }
    public enum Priority: Float { case required = 1000, defaultHigh = 750, defaultLow = 250 }
    public var priority: Priority = .required
    public var isActive = false
    public static func activate(_ constraints: [NSLayoutConstraint]) {}
    public static func deactivate(_ constraints: [NSLayoutConstraint]) {}
}
public typealias UILayoutPriority = NSLayoutConstraint.Priority
public class NSLayoutAnchor: NSObject {
    public override init() { super.init() }
}
public class NSLayoutXAxisAnchor: NSLayoutAnchor {
    public func constraint(equalTo anchor: NSLayoutXAxisAnchor, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(greaterThanOrEqualTo anchor: NSLayoutXAxisAnchor, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(lessThanOrEqualTo anchor: NSLayoutXAxisAnchor, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
}
public class NSLayoutYAxisAnchor: NSLayoutAnchor {
    public func constraint(equalTo anchor: NSLayoutYAxisAnchor, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(greaterThanOrEqualTo anchor: NSLayoutYAxisAnchor, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(lessThanOrEqualTo anchor: NSLayoutYAxisAnchor, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
}
public class NSLayoutDimension: NSLayoutAnchor {
    public func constraint(equalToConstant c: CGFloat) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(greaterThanOrEqualToConstant c: CGFloat) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(lessThanOrEqualToConstant c: CGFloat) -> NSLayoutConstraint { NSLayoutConstraint() }
    public func constraint(equalTo anchor: NSLayoutDimension, multiplier m: CGFloat = 1, constant c: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() }
}
public extension UIView {
    var topAnchor: NSLayoutYAxisAnchor { safeAreaLayoutGuide.topAnchor }
    var bottomAnchor: NSLayoutYAxisAnchor { safeAreaLayoutGuide.bottomAnchor }
    var leadingAnchor: NSLayoutXAxisAnchor { safeAreaLayoutGuide.leadingAnchor }
    var trailingAnchor: NSLayoutXAxisAnchor { safeAreaLayoutGuide.trailingAnchor }
    var centerXAnchor: NSLayoutXAxisAnchor { safeAreaLayoutGuide.centerXAnchor }
    var centerYAnchor: NSLayoutYAxisAnchor { safeAreaLayoutGuide.centerYAnchor }
    var heightAnchor: NSLayoutDimension { safeAreaLayoutGuide.heightAnchor }
    var widthAnchor: NSLayoutDimension { safeAreaLayoutGuide.widthAnchor }
}
public struct UIEdgeInsets {
    public var top: CGFloat = 0
    public var left: CGFloat = 0
    public var bottom: CGFloat = 0
    public var right: CGFloat = 0
    public init() {}
    public init(top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }
}
public class UILabel: UIView {
    public var text: String?
    public var attributedText: NSAttributedString?
    public var font: UIFont!
    public var textColor: UIColor!
    public var textAlignment: NSTextAlignment = .natural
    public var numberOfLines = 1
    public var lineBreakMode: NSLineBreakMode = .byTruncatingTail
    public var adjustsFontSizeToFitWidth = false
    public var adjustsFontForContentSizeCategory = false
    public var minimumScaleFactor: CGFloat = 1
}
public enum NSTextAlignment { case left, center, right, justified, natural }
public enum NSLineBreakMode { case byWordWrapping, byCharWrapping, byClipping, byTruncatingTail, byTruncatingMiddle }
public class UIFont {
    public struct Weight {
        public static let regular = Weight()
        public static let medium = Weight()
        public static let semibold = Weight()
        public static let bold = Weight()
    }
    public class func systemFont(ofSize size: CGFloat) -> UIFont { UIFont() }
    public class func systemFont(ofSize size: CGFloat, weight: Weight) -> UIFont { UIFont() }
    public class func boldSystemFont(ofSize size: CGFloat) -> UIFont { UIFont() }
    public class func monospacedSystemFont(ofSize size: CGFloat, weight: Weight) -> UIFont { UIFont() }
}
public final class UIFontMetrics: NSObject {
    public enum TextStyle { case largeTitle, title1, title2, title3, headline, subheadline, body, callout, footnote, caption1, caption2 }
    public init(forTextStyle textStyle: TextStyle) {}
    public func scaledFont(for font: UIFont) -> UIFont { font }
}
public enum UIControl {}
public extension UIControl {
    struct Event: OptionSet {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let touchUpInside = Event(rawValue: 1 << 0)
        public static let valueChanged = Event(rawValue: 1 << 1)
        public static let touchDown = Event(rawValue: 1 << 2)
        public static let touchesBegan = Event(rawValue: 1 << 3)
    }
    struct State: OptionSet {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }
        public static let normal = State(rawValue: 1 << 0)
        public static let highlighted = State(rawValue: 1 << 1)
        public static let disabled = State(rawValue: 1 << 2)
        public static let selected = State(rawValue: 1 << 3)
    }
}
public class UIButton: UIView {
    public enum ButtonType { case system, custom, close, infoLight }
    public var titleLabel: UILabel?
    public var isEnabled = true
    public var isSelected = false
    public override init(frame: CGRect) { super.init(frame: frame) }
    public convenience init(type: ButtonType) { self.init(frame: CGRect()) }
    public required init?(coder: NSCoder) { super.init(frame: CGRect()) }
    public func setTitle(_ title: String?, for state: UIControl.State) {}
    public func setImage(_ image: UIImage?, for state: UIControl.State) {}
    public func addTarget(_ target: Any?, action: Selector?, for controlEvents: UIControl.Event) {}
}
public class UISwitch: UIView {
    public var isOn = false
    public var onTintColor: UIColor?
    public override init(frame: CGRect = CGRect()) { super.init(frame: frame) }
    public required init?(coder: NSCoder) { super.init(frame: CGRect()) }
    public func addTarget(_ target: Any?, action: Selector?, for controlEvents: UIControl.Event) {}
}
public class UIImageView: UIView {
    public var image: UIImage?
    public var contentMode: UIView.ContentMode = .scaleAspectFit
    public var animationImages: [UIImage]?
    public func startAnimating() {}
}
public extension UIView {
    enum ContentMode { case scaleToFill, scaleAspectFit, scaleAspectFill, center, redraw }
}
public final class UITextField: UIView {
    public enum BorderStyle { case none, line, bezel, roundedRect }
    public enum KeyboardType { case `default`, URL, asciiCapable, emailAddress, numberPad, decimalPad, webSearch }
    public enum ReturnKeyType { case `default`, go, done, search, send, next }
    public enum AutocapitalizationType { case none, sentences, words, allCharacters }
    public enum AutocorrectionType { case `default`, no, yes }
    public enum ViewMode { case never, always, whileEditing, unlessEditing }
    public var text: String?
    public var attributedText: NSAttributedString?
    public var attributedPlaceholder: NSAttributedString?
    public var placeholder: String?
    public var font: UIFont!
    public var textColor: UIColor!
    public var borderStyle: BorderStyle = .none
    public var keyboardType: KeyboardType = .default
    public var returnKeyType: ReturnKeyType = .default
    public var autocapitalizationType: AutocapitalizationType = .sentences
    public var autocorrectionType: AutocorrectionType = .default
    public var clearButtonMode: ViewMode = .never
    public var leftView: UIView?
    public var leftViewMode: ViewMode = .never
    public var rightView: UIView?
    public var rightViewMode: ViewMode = .never
    public var delegate: UITextFieldDelegate?
    public var isSecureTextEntry = false
    public var adjustsFontForContentSizeCategory = false
    public override init(frame: CGRect = CGRect()) { super.init(frame: frame) }
    public required init?(coder: NSCoder) { super.init(frame: CGRect()) }
    public func becomeFirstResponder() -> Bool { true }
    public func resignFirstResponder() -> Bool { true }
    public var isFirstResponder: Bool { false }
    public func selectAll(_ sender: Any?) {}
    public func addTarget(_ target: Any?, action: Selector?, for controlEvents: UIControl.Event) {}
}
public protocol UITextFieldDelegate: AnyObject {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool
    func textFieldDidBeginEditing(_ textField: UITextField)
    func textFieldDidEndEditing(_ textField: UITextField)
    func textFieldShouldClear(_ textField: UITextField) -> Bool
}
public extension UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool { false }
    func textFieldDidBeginEditing(_ textField: UITextField) {}
    func textFieldDidEndEditing(_ textField: UITextField) {}
    func textFieldShouldClear(_ textField: UITextField) -> Bool { false }
}
public class UIProgressView: UIView {
    public enum Style { case bar, `default` }
    public var progress: Float = 0
    public var progressTintColor: UIColor?
    public var trackTintColor: UIColor?
    public var progressViewStyle: Style
    public init(progressViewStyle style: Style) { self.progressViewStyle = style; super.init() }
    public required init?(coder: NSCoder) { self.progressViewStyle = .bar; super.init() }
    public func setProgress(_ progress: Float, animated: Bool) {}
}
public class UIActivityViewController: UIViewController {
    public init(activityItems: [Any], applicationActivities: [Any]?) { super.init() }
    public required init?(coder: NSCoder) { fatalError() }
}
public class UIPopoverPresentationController: NSObject {
    public var sourceView: UIView?
    public var sourceRect: CGRect = CGRect()
    public var barButtonItem: UIBarButtonItem?
}
public final class UIAlertController: UIViewController {
    public enum Style { case actionSheet, alert }
    public var preferredStyle: Style
    public var actions: [UIAlertAction] = []
    public var textFields: [UITextField]?
    public var message: String?
    public init(title: String?, message: String?, preferredStyle: Style) {
        self.preferredStyle = preferredStyle
        super.init()
    }
    public required init?(coder: NSCoder) { fatalError() }
    public func addAction(_ action: UIAlertAction) {}
    public func addTextField(configurationHandler: ((UITextField) -> Void)? = nil) {}
}
public final class UIAlertAction: NSObject {
    public enum Style { case `default`, cancel, destructive }
    public var style: Style = .default
    public convenience init(title: String?, style: Style, handler: ((UIAlertAction) -> Void)? = nil) { self.init() }
}
public enum UITableViewCellAccessoryType { case none, disclosureIndicator, detailDisclosureButton, checkmark, detailButton }
public enum UITableViewCellStyle { case `default`, subtitle, value1, value2 }
public enum UITableViewCellSelectionStyle { case none, blue, gray, `default` }
public enum UITableViewRowAnimation { case fade, right, left, top, bottom, none, automatic }
public class UITableViewCell: UIView {
    public enum EditingStyle { case none, delete, insert }
    public var textLabel: UILabel?
    public var detailTextLabel: UILabel?
    public var imageView: UIImageView?
    public var accessoryView: UIView?
    public var accessoryType: UITableViewCellAccessoryType = .none
    public var selectionStyle: UITableViewCellSelectionStyle = .blue
    public var reuseIdentifier: String?
    public init(style: UITableViewCellStyle, reuseIdentifier: String?) {
        self.reuseIdentifier = reuseIdentifier
        super.init()
    }
    public required init?(coder: NSCoder) { super.init() }
    public func setSelected(_ selected: Bool, animated: Bool) {}
}
public class UITableView: UIView {
    public enum Style { case plain, grouped, insetGrouped }
    public enum SeparatorStyle { case none, singleLine }
    public var dataSource: UITableViewDataSource?
    public var delegate: UITableViewDelegate?
    public var rowHeight: CGFloat = 44
    public var separatorStyle: SeparatorStyle = .singleLine
    public init(frame: CGRect, style: Style) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    public func register(_ cellClass: AnyClass?, forCellReuseIdentifier identifier: String) {}
    public func dequeueReusableCell(withIdentifier identifier: String, for indexPath: IndexPath) -> UITableViewCell {
        UITableViewCell(style: .default, reuseIdentifier: identifier)
    }
    public func reloadData() {}
    public func reloadSections(_ sections: IndexSet, with animation: UITableViewRowAnimation) {}
    public func deselectRow(at indexPath: IndexPath, animated: Bool) {}
}
public protocol UITableViewDataSource: AnyObject {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell
}
public extension UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int { 1 }
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { nil }
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? { nil }
}
public protocol UITableViewDelegate: AnyObject {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath)
}
public extension UITableViewDelegate {
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {}
    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat { 44 }
}
open class UITableViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    public var tableView: UITableView!
    public init(style: UITableView.Style) {
        super.init()
        tableView = UITableView(frame: CGRect(), style: style)
        tableView.dataSource = self
        tableView.delegate = self
    }
    public required init?(coder: NSCoder) { fatalError() }
    open func numberOfSections(in tableView: UITableView) -> Int { 1 }
    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 0 }
    open func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { nil }
    open func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? { nil }
    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        UITableViewCell(style: .default, reuseIdentifier: nil)
    }
    open func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {}
}
public class UICollectionView: UIView {
    public var dataSource: UICollectionViewDataSource?
    public var delegate: UICollectionViewDelegate?
    public init(frame: CGRect, collectionViewLayout layout: UICollectionViewLayout) { super.init() }
    public required init?(coder: NSCoder) { super.init() }
    public func register(_ cellClass: AnyClass?, forCellWithReuseIdentifier identifier: String) {}
    public func dequeueReusableCell(withReuseIdentifier identifier: String, for indexPath: IndexPath) -> UICollectionViewCell {
        UICollectionViewCell()
    }
    public func reloadData() {}
    public var collectionViewLayout: UICollectionViewLayout { UICollectionViewLayout() }
}
public class UICollectionViewLayout: NSObject {}
public class UICollectionViewFlowLayout: UICollectionViewLayout {
    public enum ScrollDirection { case vertical, horizontal }
    public var minimumLineSpacing: CGFloat = 0
    public var minimumInteritemSpacing: CGFloat = 0
    public var sectionInset = UIEdgeInsets()
    public var itemSize = CGSize()
    public var scrollDirection: ScrollDirection = .vertical
}
public class UICollectionViewCell: UIView {
    public var contentView: UIView = UIView()
    public var isSelected: Bool = false
}
public protocol UICollectionViewDataSource: AnyObject {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int
    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell
}
public protocol UICollectionViewDelegate: AnyObject {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath)
}
public extension UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {}
}
public protocol UICollectionViewDelegateFlowLayout: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize
}
public extension UICollectionViewDelegateFlowLayout {
    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                        sizeForItemAt indexPath: IndexPath) -> CGSize { CGSize() }
}
public class UIStackView: UIView {
    public enum Axis { case horizontal, vertical }
    public enum Distribution { case fill, fillEqually, fillProportionally, equalSpacing, equalCentering }
    public enum Alignment { case fill, leading, trailing, center, top, bottom, firstBaseline, lastBaseline }
    public var axis: Axis = .horizontal
    public var distribution: Distribution = .fill
    public var alignment: Alignment = .fill
    public var spacing: CGFloat = 0
    public var arrangedSubviews: [UIView] = []
    public init(arrangedSubviews views: [UIView]) {
        arrangedSubviews = views
        super.init()
    }
    public required init?(coder: NSCoder) { super.init() }
    public func addArrangedSubview(_ view: UIView) {}
    public func removeArrangedSubview(_ view: UIView) {}
    public func setCustomSpacing(_ spacing: CGFloat, after view: UIView) {}
}
public class CALayer: NSObject {
    public enum CornerCurve { case circular, continuous }
    public var cornerRadius: CGFloat = 0
    public var cornerCurve: CornerCurve = .circular
    public var borderWidth: CGFloat = 0
    public var borderColor: CGColor?
    public var backgroundColor: CGColor?
    public var masksToBounds = false
    public var shadowColor: CGColor?
    public var shadowOpacity: Float = 0
    public var shadowOffset = CGSize()
    public var shadowRadius: CGFloat = 0
    public var bounds = CGRect()
    public var frame = CGRect()
    public var opacity: Float = 1
    public func render(in ctx: CGContext) {}
    public func addSublayer(_ layer: CALayer) {}
}
public class CGColor: NSObject {}
public class CGContext: NSObject {}
public struct CGRect {
    public var origin = CGPoint()
    public var size = CGSize()
    public init() {}
    public init(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        origin = CGPoint(x: x, y: y)
        size = CGSize(width: width, height: height)
    }
    public static let zero = CGRect()
    public var minY: CGFloat { origin.y }
    public var maxY: CGFloat { origin.y + size.height }
    public var minX: CGFloat { origin.x }
    public var maxX: CGFloat { origin.x + size.width }
    public var midX: CGFloat { origin.x + size.width / 2 }
    public var midY: CGFloat { origin.y + size.height / 2 }
    public var width: CGFloat { size.width }
    public var height: CGFloat { size.height }
    public var isEmpty: Bool { size.width <= 0 || size.height <= 0 }
    public func insetBy(dx: CGFloat, dy: CGFloat) -> CGRect { self }
    public func contains(_ point: CGPoint) -> Bool { false }
    public func intersection(_ other: CGRect) -> CGRect { self }
    public func offsetBy(dx: CGFloat, dy: CGFloat) -> CGRect { self }
}
public struct CGPoint {
    public var x: CGFloat = 0
    public var y: CGFloat = 0
    public init() {}
    public init(x: CGFloat, y: CGFloat) { self.x = x; self.y = y }
    public static let zero = CGPoint()
}
public struct CGSize {
    public var width: CGFloat = 0
    public var height: CGFloat = 0
    public init() {}
    public init(width: CGFloat, height: CGFloat) { self.width = width; self.height = height }
    public static let zero = CGSize()
}
public class UIGestureRecognizer: NSObject {
    public enum State { case possible, began, changed, ended, cancelled, failed }
    public var state: State = .possible
    public var cancelsTouchesInView = true
    public var delaysTouchesBegan = false
}
public final class UITapGestureRecognizer: UIGestureRecognizer {
    public convenience init(target: Any?, action: Selector?) { self.init() }
    public var numberOfTapsRequired = 1
}
public final class UIPanGestureRecognizer: UIGestureRecognizer {
    public convenience init(target: Any?, action: Selector?) { self.init() }
    public func translation(in view: UIView?) -> CGPoint { CGPoint() }
    public func velocity(in view: UIView?) -> CGPoint { CGPoint() }
    public func setTranslation(_ translation: CGPoint, in view: UIView?) {}
}
public final class UILongPressGestureRecognizer: UIGestureRecognizer {
    public convenience init(target: Any?, action: Selector?) { self.init() }
    public var minimumPressDuration: TimeInterval = 0.5
}
public final class UIPinchGestureRecognizer: UIGestureRecognizer {
    public convenience init(target: Any?, action: Selector?) { self.init() }
    public var scale: CGFloat = 1
}
public final class UIScreenEdgePanGestureRecognizer: UIGestureRecognizer {
    public enum Edges: UInt { case none = 0, left = 1, right = 2, top = 4, bottom = 8 }
    public convenience init(target: Any?, action: Selector?) { self.init() }
    public var edges: Edges = .none
}
public final class UIRefreshControl: UIView {
    public init() { super.init(frame: CGRect()) }
    public required init?(coder: NSCoder) { super.init(frame: CGRect()) }
    public func addTarget(_ target: Any?, action: Selector?, for controlEvents: UIControl.Event) {}
    public func beginRefreshing() {}
    public func endRefreshing() {}
    public var isRefreshing: Bool { false }
}
public final class UIGraphicsImageRenderer: NSObject {
    public struct Format {
        public var scale: CGFloat = 2
        public init() {}
    }
    public let format: Format
    public init(size: CGSize, format: Format = Format()) { self.format = format }
    public func image(actions: (UIGraphicsImageRendererContext) -> Void) -> UIImage { UIImage() }
}
public final class UIGraphicsImageRendererContext: NSObject {
    public var cgContext: CGContext { CGContext() }
}
public final class UIImpactFeedbackGenerator: NSObject {
    public enum Style { case light, medium, heavy, soft, rigid }
    public init(style: Style) {}
    public func prepare() {}
    public func impactOccurred() {}
}
public final class UINotificationFeedbackGenerator: NSObject {
    public enum FeedbackType { case success, warning, error }
    public func notificationOccurred(_ type: FeedbackType) {}
}
public protocol UIApplicationDelegate: AnyObject {}
public extension UIApplicationDelegate {
    static func main() {}
}
public final class UIApplication: NSObject {
    public struct LaunchOptionsKey: Hashable, RawRepresentable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let url = LaunchOptionsKey(rawValue: "url")
    }
    public typealias LaunchOptions = [LaunchOptionsKey: Any]
    public struct OpenExternalURLOptionsKey: Hashable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let universalLinksOnly = OpenExternalURLOptionsKey(rawValue: "universalLinksOnly")
    }
    public enum State { case active, inactive, background }
    public static let shared = UIApplication()
    public var connectedScenes: Set<UIScene> { [] }
    public var applicationState: State { .active }
    public func open(_ url: URL, options: [OpenExternalURLOptionsKey: Any] = [:], completionHandler: ((Bool) -> Void)? = nil) {}
    public var supportsMultipleScenes: Bool { false }
    public func beginBackgroundTask(expirationHandler handler: (() -> Void)? = nil) -> Int { 0 }
    public func endBackgroundTask(_ identifier: Int) {}
}
public extension UIResponder {
    static let keyboardWillShowNotification = Notification.Name("UIKeyboardWillShow")
    static let keyboardWillHideNotification = Notification.Name("UIKeyboardWillHide")
    static let keyboardFrameEndUserInfoKey = "UIKeyboardFrameEndUserInfoKey"
    static let keyboardAnimationDurationUserInfoKey = "UIKeyboardAnimationDurationUserInfoKey"
}
#endif
