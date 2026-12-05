import UIKit

// MARK: - External display (USB-C/HDMI, Lightning adapter)
//
// Without this, iOS just mirrors the phone screen to the TV. With it, the app gets its own
// scene on the external screen: the player moves its video surface there (full screen, at the
// TV's resolution) while the phone keeps the controls, like VLC / Outplayer / Stremio.

extension Notification.Name {
    static let nuvioExternalDisplayChanged = Notification.Name("NuvioExternalDisplayChanged")
}

/// Holds the window shown on the external screen (if one is connected).
final class ExternalDisplayHub {
    static let shared = ExternalDisplayHub()

    private(set) var window: UIWindow?

    /// The view the video surface should live in while a TV is connected.
    var hostView: UIView? { window?.rootViewController?.view }
    var isActive: Bool { window != nil }

    func attach(_ window: UIWindow) {
        self.window = window
        NotificationCenter.default.post(name: .nuvioExternalDisplayChanged, object: nil)
    }

    func detach(_ window: UIWindow) {
        guard self.window === window else { return }
        self.window = nil
        NotificationCenter.default.post(name: .nuvioExternalDisplayChanged, object: nil)
    }

    func layoutChanged() {
        NotificationCenter.default.post(name: .nuvioExternalDisplayChanged, object: nil)
    }
}

/// Black full-screen view on the TV. The player inserts its Metal layer here.
final class ExternalDisplayViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        ExternalDisplayHub.shared.layoutChanged()
    }
}

/// Scene delegate for the external screen role (UIWindowSceneSessionRoleExternalDisplayNonInteractive).
final class ExternalDisplaySceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = ExternalDisplayViewController()
        window.backgroundColor = .black
        window.isHidden = false
        self.window = window
        print("[ExternalDisplay] connected: \(windowScene.screen.bounds.size) @\(windowScene.screen.nativeScale)x")
        ExternalDisplayHub.shared.attach(window)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        print("[ExternalDisplay] disconnected")
        if let window { ExternalDisplayHub.shared.detach(window) }
        window = nil
    }
}

/// Phone-side placeholder shown behind the player controls while video plays on the TV.
final class ExternalDisplayPlaceholderView: UIView {
    private let icon = UIImageView(image: UIImage(systemName: "tv"))
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        isUserInteractionEnabled = false
        icon.tintColor = UIColor(white: 1, alpha: 0.45)
        icon.contentMode = .scaleAspectFit
        label.text = "Đang phát trên màn hình ngoài"
        label.textColor = UIColor(white: 1, alpha: 0.55)
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.textAlignment = .center
        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .vertical
        stack.spacing = 10
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 56),
            icon.heightAnchor.constraint(equalToConstant: 44),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
