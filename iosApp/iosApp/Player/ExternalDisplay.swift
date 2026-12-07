import UIKit

// MARK: - External display (USB-C/HDMI, Lightning adapter)
//
// Modern iOS delivers a wired external display as a *scene* (role
// UIWindowSceneSessionRoleExternalDisplayNonInteractive), not via the old UIScreen notifications,
// and it only gives the app a separate (non-mirrored) screen when the app declares that scene.
// We declare it in Info.plist (UIApplicationSceneManifest) pointing at ExternalDisplaySceneDelegate,
// WITHOUT declaring the application-role scene, so SwiftUI keeps managing the main window. (Declaring
// the scene in code via the app delegate's configurationForConnecting recurses with SwiftUI and crashes.)
//
// When a TV connects, the delegate builds a window on it; the player moves its MPV Metal layer there
// and shows a placeholder on the phone, like VLC / Outplayer / Stremio.

extension Notification.Name {
    static let nuvioExternalDisplayChanged = Notification.Name("NuvioExternalDisplayChanged")
}

/// Holds the window shown on the external screen (if one is connected).
final class ExternalDisplayHub {
    static let shared = ExternalDisplayHub()

    private(set) var window: UIWindow?

    /// The view the player's video surface should live in while a TV is connected.
    var hostView: UIView? { window?.rootViewController?.view }
    var isActive: Bool { window != nil }

    private init() {}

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

/// Scene delegate for the external-display role. Referenced from Info.plist's scene manifest.
final class ExternalDisplaySceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = ExternalDisplayViewController()
        window.backgroundColor = .black
        window.isHidden = false
        self.window = window
        print("[ExternalDisplay] connected: \(windowScene.screen.bounds.size)")
        ExternalDisplayHub.shared.attach(window)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        print("[ExternalDisplay] disconnected")
        if let window { ExternalDisplayHub.shared.detach(window) }
        window = nil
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

/// Phone-side placeholder shown behind the player controls while video plays on the TV.
final class ExternalDisplayPlaceholderView: UIView {
    private let icon = UIImageView(image: UIImage(systemName: "tv"))
    private let label = UILabel()

    /// Phone-side status text, shown in the app's language (falls back to English).
    static var playingOnExternalDisplayText: String {
        let lang = (Locale.preferredLanguages.first ?? "en").prefix(2).lowercased()
        switch lang {
        case "vi": return "Đang phát trên màn hình ngoài"
        case "de": return "Wiedergabe auf externem Bildschirm"
        case "fr": return "Lecture sur l'écran externe"
        case "es": return "Reproduciendo en la pantalla externa"
        case "it": return "In riproduzione sullo schermo esterno"
        case "pt": return "A reproduzir no ecrã externo"
        case "nl": return "Afspelen op extern scherm"
        case "pl": return "Odtwarzanie na ekranie zewnętrznym"
        case "ru": return "Воспроизведение на внешнем экране"
        case "uk": return "Відтворення на зовнішньому екрані"
        case "tr": return "Harici ekranda oynatılıyor"
        case "id": return "Memutar di layar eksternal"
        case "ja": return "外部ディスプレイで再生中"
        case "ko": return "외부 디스플레이에서 재생 중"
        case "zh": return "正在外接显示器上播放"
        case "ar": return "التشغيل على شاشة خارجية"
        default: return "Playing on external display"
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        isUserInteractionEnabled = false
        icon.tintColor = UIColor(white: 1, alpha: 0.45)
        icon.contentMode = .scaleAspectFit
        label.text = Self.playingOnExternalDisplayText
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
