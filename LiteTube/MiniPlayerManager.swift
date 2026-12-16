import UIKit

final class MiniPlayerManager {
    static let shared = MiniPlayerManager()

    private weak var tabBarController: UITabBarController?
    private(set) var currentPlayer: PlayerViewController?
    private var isExpanded = false
    private var isVisible = false

    private let miniBar = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
    private let miniThumb = UIImageView()
    private let miniTitleLabel = UILabel()
    private let miniAuthorLabel = UILabel()
    private let miniPlayButton = UIButton(type: .system)
    private let miniCloseButton = UIButton(type: .system)
    private var isPlayingState = true

    private var playerTopConstraint: NSLayoutConstraint?
    private var playerHeightConstraint: NSLayoutConstraint?
    private var miniBarBottomConstraint: NSLayoutConstraint?
    private var miniBarTask: URLSessionDataTask?

    private let miniBarHeight: CGFloat = Theme.isCompactWidth ? 54 : 60

    private init() {
        setupMiniBar()
    }

    func attach(to tabBar: UITabBarController) {
        self.tabBarController = tabBar

        miniBar.translatesAutoresizingMaskIntoConstraints = false
        miniBar.layer.cornerRadius = 14
        miniBar.clipsToBounds = true
        miniBar.layer.borderWidth = 0.75
        miniBar.layer.borderColor = Theme.hairlineWhite.cgColor
        miniBar.alpha = 0
        miniBar.isHidden = true

        tabBar.view.insertSubview(miniBar, belowSubview: tabBar.tabBar)

        let bottom = miniBar.bottomAnchor.constraint(equalTo: tabBar.tabBar.topAnchor, constant: -6)
        miniBarBottomConstraint = bottom

        NSLayoutConstraint.activate([
            miniBar.leadingAnchor.constraint(equalTo: tabBar.view.leadingAnchor, constant: 8),
            miniBar.trailingAnchor.constraint(equalTo: tabBar.view.trailingAnchor, constant: -8),
            miniBar.heightAnchor.constraint(equalToConstant: miniBarHeight),
            bottom
        ])
    }

    private func setupMiniBar() {
        let content = miniBar.contentView
        content.backgroundColor = Theme.surface.withAlphaComponent(0.72)

        miniThumb.translatesAutoresizingMaskIntoConstraints = false
        miniThumb.contentMode = .scaleAspectFill
        miniThumb.clipsToBounds = true
        miniThumb.backgroundColor = Theme.surfaceElevated
        miniThumb.layer.cornerRadius = 8

        miniTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        miniTitleLabel.font = .systemFont(ofSize: 13.5, weight: .semibold)
        miniTitleLabel.textColor = Theme.textPrimary
        miniTitleLabel.lineBreakMode = .byTruncatingTail

        miniAuthorLabel.translatesAutoresizingMaskIntoConstraints = false
        miniAuthorLabel.font = .systemFont(ofSize: 11.5, weight: .medium)
        miniAuthorLabel.textColor = Theme.textSecondary
        miniAuthorLabel.lineBreakMode = .byTruncatingTail

        let textStack = UIStackView(arrangedSubviews: [miniTitleLabel, miniAuthorLabel])
        textStack.translatesAutoresizingMaskIntoConstraints = false
        textStack.axis = .vertical
        textStack.spacing = 2

        miniPlayButton.translatesAutoresizingMaskIntoConstraints = false
        miniPlayButton.tintColor = Theme.textPrimary
        miniPlayButton.setTitleColor(Theme.textPrimary, for: .normal)
        miniPlayButton.addTarget(self, action: #selector(playPauseTapped), for: .touchUpInside)

        miniCloseButton.translatesAutoresizingMaskIntoConstraints = false
        miniCloseButton.tintColor = Theme.textSecondary
        miniCloseButton.setTitleColor(Theme.textSecondary, for: .normal)
        if let icon = Theme.icon(systemName: "xmark", size: 15, weight: .semibold) {
            miniCloseButton.setImage(icon, for: .normal)
        } else {
            miniCloseButton.setTitle("×", for: .normal)
            miniCloseButton.titleLabel?.font = .systemFont(ofSize: 22, weight: .medium)
        }
        miniCloseButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        content.addSubview(miniThumb)
        content.addSubview(textStack)
        content.addSubview(miniPlayButton)
        content.addSubview(miniCloseButton)

        NSLayoutConstraint.activate([
            miniThumb.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            miniThumb.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            miniThumb.widthAnchor.constraint(equalToConstant: Theme.isCompactWidth ? 68 : 80),
            miniThumb.heightAnchor.constraint(equalToConstant: Theme.isCompactWidth ? 38 : 45),

            textStack.leadingAnchor.constraint(equalTo: miniThumb.trailingAnchor, constant: 10),
            textStack.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: miniPlayButton.leadingAnchor, constant: -6),

            miniPlayButton.trailingAnchor.constraint(equalTo: miniCloseButton.leadingAnchor, constant: -2),
            miniPlayButton.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            miniPlayButton.widthAnchor.constraint(equalToConstant: 40),
            miniPlayButton.heightAnchor.constraint(equalToConstant: 40),

            miniCloseButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -6),
            miniCloseButton.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            miniCloseButton.widthAnchor.constraint(equalToConstant: 36),
            miniCloseButton.heightAnchor.constraint(equalToConstant: 36)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(miniBarTapped))
        tap.cancelsTouchesInView = false
        content.addGestureRecognizer(tap)

        let swipeUp = UISwipeGestureRecognizer(target: self, action: #selector(miniBarTapped))
        swipeUp.direction = .up
        content.addGestureRecognizer(swipeUp)

        let swipeDown = UISwipeGestureRecognizer(target: self, action: #selector(closeTapped))
        swipeDown.direction = .down
        content.addGestureRecognizer(swipeDown)

        updatePlayIcon(isPlaying: true)
    }

    private func updatePlayIcon(isPlaying: Bool) {
        isPlayingState = isPlaying
        let symbol = isPlaying ? "pause.fill" : "play.fill"
        if let icon = Theme.icon(systemName: symbol, size: 17, weight: .bold) {
            miniPlayButton.setImage(icon, for: .normal)
            miniPlayButton.setTitle(nil, for: .normal)
        } else {
            miniPlayButton.setTitle(isPlaying ? "❚❚" : "▸", for: .normal)
            miniPlayButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        }
    }

    // MARK: - Public API

    func present(video: VideoSummary) {
        guard let tabBar = tabBarController else { return }

        // If the exact same video is already active in the mini-player, just expand it!
        if let existing = currentPlayer, existing.currentVideoId == video.videoId {
            expand()
            return
        }

        // Tear down any previous player cleanly so only 1 WKWebView lives in memory.
        removeCurrentPlayer()

        let player = PlayerViewController(video: video)
        player.onMinimize = { [weak self] in
            self?.minimize()
        }
        player.onClose = { [weak self] in
            self?.dismiss()
        }
        player.onOpenChannel = { [weak self] channel in
            self?.minimize()
            if let nav = self?.tabBarController?.selectedViewController as? UINavigationController {
                nav.pushViewController(ChannelViewController(channel: channel), animated: true)
            }
        }
        player.onMetadataUpdated = { [weak self] title, author, thumbURL in
            self?.miniTitleLabel.text = title
            self?.miniAuthorLabel.text = author
            self?.loadMiniThumbnail(thumbURL)
        }
        player.onPlaybackStateChanged = { [weak self] playing in
            self?.updatePlayIcon(isPlaying: playing)
        }

        currentPlayer = player
        miniTitleLabel.text = video.title
        miniAuthorLabel.text = video.author ?? "LiteTube"
        loadMiniThumbnail(video.bestThumbnailURL)
        updatePlayIcon(isPlaying: true)

        tabBar.addChild(player)
        player.view.translatesAutoresizingMaskIntoConstraints = false
        tabBar.view.addSubview(player.view)

        let top = player.view.topAnchor.constraint(equalTo: tabBar.view.topAnchor, constant: tabBar.view.bounds.height)
        let height = player.view.heightAnchor.constraint(equalTo: tabBar.view.heightAnchor)
        playerTopConstraint = top
        playerHeightConstraint = height

        NSLayoutConstraint.activate([
            player.view.leadingAnchor.constraint(equalTo: tabBar.view.leadingAnchor),
            player.view.trailingAnchor.constraint(equalTo: tabBar.view.trailingAnchor),
            top,
            height
        ])
        player.didMove(toParent: tabBar)
        tabBar.view.layoutIfNeeded()

        isVisible = true
        expand()
    }

    func expand() {
        guard let tabBar = tabBarController, let player = currentPlayer else { return }
        isExpanded = true
        player.view.isHidden = false
        player.view.alpha = 1
        playerTopConstraint?.constant = 0
        setTabsBottomInset(0)

        UIView.animate(
            withDuration: 0.32,
            delay: 0,
            usingSpringWithDamping: 0.9,
            initialSpringVelocity: 0.2,
            options: [.curveEaseOut, .beginFromCurrentState]
        ) {
            self.miniBar.alpha = 0
            tabBar.view.layoutIfNeeded()
        } completion: { _ in
            if self.isExpanded {
                self.miniBar.isHidden = true
            }
        }
    }

    func minimize() {
        guard let tabBar = tabBarController, let player = currentPlayer else { return }
        isExpanded = false
        miniBar.isHidden = false
        playerTopConstraint?.constant = tabBar.view.bounds.height
        setTabsBottomInset(miniBarHeight + 12)

        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.92,
            initialSpringVelocity: 0.2,
            options: [.curveEaseInOut, .beginFromCurrentState]
        ) {
            self.miniBar.alpha = 1
            tabBar.view.layoutIfNeeded()
        } completion: { _ in
            if !self.isExpanded {
                // Hide the off-screen container while keeping the WKWebView alive and playing audio!
                player.view.alpha = 0
            }
        }
    }

    func dismiss() {
        guard let tabBar = tabBarController else { return }
        Theme.lightHaptic()
        isVisible = false
        isExpanded = false
        setTabsBottomInset(0)

        UIView.animate(withDuration: 0.22, animations: {
            self.miniBar.alpha = 0
            self.playerTopConstraint?.constant = tabBar.view.bounds.height
            tabBar.view.layoutIfNeeded()
        }, completion: { _ in
            self.miniBar.isHidden = true
            self.removeCurrentPlayer()
        })
    }

    private func removeCurrentPlayer() {
        guard let player = currentPlayer else { return }
        player.stopAndUnload()
        player.willMove(toParent: nil)
        player.view.removeFromSuperview()
        player.removeFromParent()
        currentPlayer = nil
        playerTopConstraint = nil
        playerHeightConstraint = nil
    }

    private func setTabsBottomInset(_ inset: CGFloat) {
        guard let vcs = tabBarController?.viewControllers else { return }
        for vc in vcs {
            vc.additionalSafeAreaInsets.bottom = inset
        }
    }

    private func loadMiniThumbnail(_ url: URL?) {
        miniBarTask?.cancel()
        miniBarTask = nil
        miniThumb.image = nil
        guard let url = url else { return }
        miniBarTask = ImageLoader.shared.load(url) { [weak self] img in
            self?.miniThumb.image = img
        }
    }

    // MARK: - Actions

    @objc private func miniBarTapped() {
        Theme.lightHaptic()
        expand()
    }

    @objc private func playPauseTapped() {
        Theme.lightHaptic()
        currentPlayer?.togglePlayPause()
    }

    @objc private func closeTapped() {
        dismiss()
    }
}
