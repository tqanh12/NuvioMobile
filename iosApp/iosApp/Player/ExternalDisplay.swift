import UIKit

// MARK: - External display (USB-C/HDMI, Lightning adapter)
//
// Without this, iOS just mirrors the phone screen to the TV. With it, while a video player is
// open and a TV is connected, the app puts its own window on the external screen and the player
// moves its video surface there (full screen, at the TV's resolution) while the phone keeps the
// controls — like VLC / Outplayer / Stremio.
//
// We drive this from UIScreen connect/disconnect notifications rather than a UIWindowSceneDelegate:
// overriding the app delegate's scene configuration conflicts with SwiftUI's own scene management
// and causes an infinite recursion crash at launch. The UIScreen API is deprecated but still works.

extension Notification.Name {
    static let nuvioExternalDisplayChanged = Notification.Name("NuvioExternalDisplayChanged")
}

/// Owns the window shown on the external screen (if one is connected) while a player is active.
final class ExternalDisplayHub {
    static let shared = ExternalDisplayHub()

    private(set) var window: UIWindow?
    private var observing = false

    /// The view the player's video surface should live in while a TV is connected.
    var hostView: UIView? { window?.rootViewController?.view }
    var isActive: Bool { window != nil }

    private init() {}

    /// Begin watching for an external screen. Call when a player opens. Safe to call repeatedly.
    func start() {
        if !observing {
            observing = true
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(screenDidConnect(_:)),
                               name: UIScreen.didConnectNotification, object: nil)
            center.addObserver(self, selector: #selector(screenDidDisconnect(_:)),
                               name: UIScreen.didDisconnectNotification, object: nil)
        }
        // A screen may already be plugged in when playback starts.
        if window == nil, let screen = UIScreen.screens.first(where: { $0 !== UIScreen.main }) {
            attach(to: screen)
        }
    }

    /// Stop watching and tear down the external window. Call when the player is destroyed.
    func stop() {
        if observing {
            NotificationCenter.default.removeObserver(self, name: UIScreen.didConnectNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: UIScreen.didDisconnectNotification, object: nil)
            observing = false
        }
        detach()
    }

    @objc private func screenDidConnect(_ note: Notification) {
        guard let screen = note.object as? UIScreen else { return }
        attach(to: screen)
    }

    @objc private func screenDidDisconnect(_ note: Notification) {
        detach()
    }

    private func attach(to screen: UIScreen) {
        guard window == nil else { return }
        let window = UIWindow(frame: screen.bounds)
        window.screen = screen
        window.rootViewController = ExternalDisplayViewController()
        window.backgroundColor = .black
        window.isHidden = false
        self.window = window
        print("[ExternalDisplay] connected: \(screen.bounds.size) @\(screen.nativeScale)x")
        NotificationCenter.default.post(name: .nuvioExternalDisplayChanged, object: nil)
    }

    private func detach() {
        guard window != nil else { return }
        window?.isHidden = true
        window = nil
        print("[ExternalDisplay] disconnected")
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
