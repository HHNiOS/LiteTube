import UIKit

enum Theme {
    // OLED-friendly native dark palette (explicit RGB so iOS 12 never touches iOS 13+ dynamic colors).
    static var isCompactWidth: Bool {
        return UIScreen.main.bounds.width <= 340
    }

    static let background = UIColor(red: 0.039, green: 0.039, blue: 0.047, alpha: 1.0)       // #0A0A0C
    static let surface = UIColor(red: 0.082, green: 0.082, blue: 0.094, alpha: 1.0)          // #151518
    static let surfaceElevated = UIColor(red: 0.118, green: 0.118, blue: 0.141, alpha: 1.0)  // #1E1E24
    static let separator = UIColor(red: 0.153, green: 0.153, blue: 0.180, alpha: 1.0)        // #27272E
    static let hairlineWhite = UIColor(white: 1.0, alpha: 0.07)

    static let textPrimary = UIColor(red: 0.961, green: 0.961, blue: 0.969, alpha: 1.0)      // #F5F5F7
    static let textSecondary = UIColor(red: 0.604, green: 0.604, blue: 0.651, alpha: 1.0)    // #9A9AA6
    static let textTertiary = UIColor(red: 0.420, green: 0.420, blue: 0.463, alpha: 1.0)     // #6B6B76

    static let accent = UIColor(red: 0.882, green: 0.114, blue: 0.282, alpha: 1.0)           // #E11D48
    static let accentSoft = UIColor(red: 0.882, green: 0.114, blue: 0.282, alpha: 0.18)
    static let badgeBlue = UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1.0)        // #2563EB
    static let badgeGreen = UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1.0)       // #10B981
    static let badgeAmber = UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0)       // #F59E0B
    static let badgeViolet = UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0)      // #8B5CF6

    private static let avatarPalette: [UIColor] = [
        UIColor(red: 0.882, green: 0.114, blue: 0.282, alpha: 1.0),
        UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1.0),
        UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1.0),
        UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1.0),
        UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1.0),
        UIColor(red: 0.055, green: 0.647, blue: 0.914, alpha: 1.0)
    ]

    static func avatarColor(for name: String) -> UIColor {
        var hash: Int = 5381
        for byte in name.utf8 {
            hash = ((hash << 5) &+ hash) &+ Int(byte)
        }
        let idx = abs(hash) % avatarPalette.count
        return avatarPalette[idx]
    }

    static func configureNavigationBar(_ nav: UINavigationController) {
        let bar = nav.navigationBar
        bar.barStyle = .black
        bar.isTranslucent = true
        bar.barTintColor = background
        bar.tintColor = accent
        bar.prefersLargeTitles = false
        bar.titleTextAttributes = [
            .foregroundColor: textPrimary,
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        bar.largeTitleTextAttributes = [
            .foregroundColor: textPrimary,
            .font: UIFont.systemFont(ofSize: 32, weight: .bold)
        ]

        if #available(iOS 13.0, *) {
            let standard = UINavigationBarAppearance()
            standard.configureWithDefaultBackground()
            standard.backgroundEffect = UIBlurEffect(style: .dark)
            standard.backgroundColor = background.withAlphaComponent(0.78)
            standard.titleTextAttributes = [
                .foregroundColor: textPrimary,
                .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
            ]
            standard.largeTitleTextAttributes = [
                .foregroundColor: textPrimary,
                .font: UIFont.systemFont(ofSize: 32, weight: .bold)
            ]
            standard.shadowColor = separator.withAlphaComponent(0.6)

            let scrollEdge = UINavigationBarAppearance()
            scrollEdge.configureWithOpaqueBackground()
            scrollEdge.backgroundColor = background
            scrollEdge.titleTextAttributes = standard.titleTextAttributes
            scrollEdge.largeTitleTextAttributes = standard.largeTitleTextAttributes
            scrollEdge.shadowColor = .clear

            bar.standardAppearance = standard
            bar.compactAppearance = standard
            bar.scrollEdgeAppearance = scrollEdge
        }
    }

    static func configureTabBar(_ tabBar: UITabBar) {
        tabBar.barStyle = .black
        tabBar.isTranslucent = true
        tabBar.barTintColor = background
        tabBar.tintColor = accent
        tabBar.unselectedItemTintColor = textSecondary

        if #available(iOS 13.0, *) {
            let appearance = UITabBarAppearance()
            appearance.configureWithDefaultBackground()
            appearance.backgroundEffect = UIBlurEffect(style: .dark)
            appearance.backgroundColor = background.withAlphaComponent(0.84)
            appearance.shadowColor = separator.withAlphaComponent(0.7)

            let normalAttrs: [NSAttributedString.Key: Any] = [.foregroundColor: textSecondary]
            let selectedAttrs: [NSAttributedString.Key: Any] = [.foregroundColor: accent]
            appearance.stackedLayoutAppearance.normal.titleTextAttributes = normalAttrs
            appearance.stackedLayoutAppearance.selected.titleTextAttributes = selectedAttrs
            appearance.stackedLayoutAppearance.normal.iconColor = textSecondary
            appearance.stackedLayoutAppearance.selected.iconColor = accent

            tabBar.standardAppearance = appearance
            if #available(iOS 15.0, *) {
                tabBar.scrollEdgeAppearance = appearance
            }
        }
    }

    static func icon(systemName: String, size: CGFloat = 18, weight: UIFont.Weight = .medium) -> UIImage? {
        if #available(iOS 13.0, *) {
            let symbolWeight: UIImage.SymbolWeight
            switch weight {
            case .bold: symbolWeight = .bold
            case .semibold: symbolWeight = .semibold
            case .regular: symbolWeight = .regular
            default: symbolWeight = .medium
            }
            let config = UIImage.SymbolConfiguration(pointSize: size, weight: symbolWeight)
            return UIImage(systemName: systemName, withConfiguration: config)
        }
        return nil
    }

    static func tabIcon(systemName: String, fallbackGlyph: String) -> UIImage? {
        if #available(iOS 13.0, *) {
            if let img = UIImage(systemName: systemName) {
                return img
            }
        }
        return renderTextIcon(fallbackGlyph, size: CGSize(width: 24, height: 24))
    }

    private static func renderTextIcon(_ text: String, size: CGSize) -> UIImage? {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18, weight: .semibold),
                .foregroundColor: UIColor.white
            ]
            let strSize = (text as NSString).size(withAttributes: attrs)
            let origin = CGPoint(x: (size.width - strSize.width) / 2, y: (size.height - strSize.height) / 2)
            (text as NSString).draw(at: origin, withAttributes: attrs)
        }.withRenderingMode(.alwaysTemplate)
    }

    static func lightHaptic() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.prepare()
        gen.impactOccurred()
    }

    static func selectionHaptic() {
        let gen = UISelectionFeedbackGenerator()
        gen.prepare()
        gen.selectionChanged()
    }
}

final class AvatarView: UIView {
    private let label = UILabel()
    private let imageView = UIImageView()
    private var imageTask: URLSessionDataTask?
    private var activeURL: URL?

    init(diameter: CGFloat = 36) {
        super.init(frame: CGRect(x: 0, y: 0, width: diameter, height: diameter))
        layer.cornerRadius = diameter / 2
        clipsToBounds = true
        translatesAutoresizingMaskIntoConstraints = false

        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: diameter * 0.44, weight: .bold)
        label.textColor = .white
        label.textAlignment = .center
        addSubview(label)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.alpha = 0
        addSubview(imageView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: diameter),
            heightAnchor.constraint(equalToConstant: diameter),
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(name: String?, imageURL: URL? = nil) {
        let clean = (name?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ? name!.trimmingCharacters(in: .whitespacesAndNewlines) : "L"
        label.text = String(clean.prefix(1)).uppercased()
        backgroundColor = Theme.avatarColor(for: clean)

        if activeURL == imageURL && imageURL != nil && imageView.image != nil {
            return
        }
        imageTask?.cancel()
        imageTask = nil
        activeURL = imageURL
        imageView.image = nil
        imageView.alpha = 0

        guard let url = imageURL else { return }
        imageTask = ImageLoader.shared.load(url) { [weak self] image in
            guard let self = self, self.activeURL == url, let image = image else { return }
            self.imageView.image = image
            UIView.animate(withDuration: 0.2) {
                self.imageView.alpha = 1
            }
        }
    }
}

enum Formatters {
    static func duration(_ seconds: Int?) -> String {
        guard let seconds = seconds, seconds > 0 else { return "LIVE" }
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    static func views(_ count: Int64?) -> String {
        guard let count = count, count >= 0 else { return "" }
        if count >= 1_000_000_000 {
            return String(format: "%.1fB lượt xem", Double(count) / 1_000_000_000.0)
        } else if count >= 1_000_000 {
            return String(format: "%.1fM lượt xem", Double(count) / 1_000_000.0)
        } else if count >= 1_000 {
            return String(format: "%.1fK lượt xem", Double(count) / 1_000.0)
        }
        return "\(count) lượt xem"
    }
}

final class ImageLoader {
    static let shared = ImageLoader()
    private let cache = NSCache<NSURL, UIImage>()
    private let session: URLSession

    private init() {
        cache.countLimit = 160
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.urlCache = URLCache(memoryCapacity: 32 * 1024 * 1024, diskCapacity: 96 * 1024 * 1024, diskPath: "litetube_img_cache")
        session = URLSession(configuration: config)
    }

    @discardableResult
    func load(_ url: URL, completion: @escaping (UIImage?) -> Void) -> URLSessionDataTask? {
        if let cached = cache.object(forKey: url as NSURL) {
            completion(cached)
            return nil
        }

        let task = session.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let image = UIImage(data: data) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            self?.cache.setObject(image, forKey: url as NSURL)
            DispatchQueue.main.async { completion(image) }
        }
        task.resume()
        return task
    }

    func clear() {
        cache.removeAllObjects()
        session.configuration.urlCache?.removeAllCachedResponses()
    }
}

final class PaddingLabel: UILabel {
    var insets = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}
