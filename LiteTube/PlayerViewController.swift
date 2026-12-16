import UIKit
import WebKit
import AVFoundation
import MediaPlayer

final class PlayerViewController: UIViewController {
    private let initialVideo: VideoSummary
    var currentVideoId: String { return initialVideo.videoId }

    var onMinimize: (() -> Void)?
    var onClose: (() -> Void)?
    var onOpenChannel: ((SavedChannel) -> Void)?
    var onMetadataUpdated: ((_ title: String, _ author: String, _ thumbURL: URL?) -> Void)?
    var onPlaybackStateChanged: ((_ isPlaying: Bool) -> Void)?

    private var detail: VideoDetail?
    private var sponsorSegments: [SponsorSegment] = []
    private var skippedUUIDs: Set<String> = []
    private var relatedVideos: [VideoSummary] = []

    private let topBar = UIView()
    private var topBarTopConstraint: NSLayoutConstraint?
    private let minimizeButton = UIButton(type: .system)
    private let grabberView = UIView()
    private let closeButton = UIButton(type: .system)

    private let playerContainer = UIView()
    private var webView: WKWebView!
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)

    private let tableView = UITableView(frame: .zero, style: .plain)
    private let headerStack = UIStackView()
    private let titleLabel = UILabel()
    private let metaLabel = UILabel()
    private let channelCard = UIControl()
    private let channelAvatar = AvatarView(diameter: 36)
    private let channelNameLabel = UILabel()
    private let channelActionPill = PaddingLabel()
    private let reloadButton = UIButton(type: .system)
    private let favoriteButton = UIButton(type: .system)
    private let speedButton = UIButton(type: .system)
    private let sleepButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private let descCard = UIView()
    private let descLabel = UILabel()
    private let relatedHeaderLabel = UILabel()

    private var sponsorTimer: Timer?
    private var sleepTimer: Timer?
    private var sleepMinutes: Int = 0
    private var currentPlaybackRate: Double = 1.0
    private var shouldResumeInBackground = false

    init(video: VideoSummary) {
        self.initialVideo = video
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        sponsorTimer?.invalidate()
        sponsorTimer = nil
        sleepTimer?.invalidate()
        sleepTimer = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background

        setupTopBar()
        setupPlayerArea()
        setupTableAndHeader()
        setupRemoteCommands()
        setupBackgroundObservers()

        LibraryStore.shared.addToHistory(initialVideo)
        loadEmbedPlayer()
        loadVideoDetail()
        startMonitoringTimer()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let windowTop: CGFloat
        if let win = UIApplication.shared.keyWindow {
            windowTop = win.safeAreaInsets.top
        } else {
            windowTop = view.safeAreaInsets.top
        }
        let resolvedTop = max(view.safeAreaInsets.top, windowTop, UIApplication.shared.statusBarFrame.height)
        if let constraint = topBarTopConstraint, abs(constraint.constant - resolvedTop) > 0.5 {
            constraint.constant = resolvedTop
        }
        resizeTableHeaderIfNeeded()
    }

    // MARK: - Public Controls (used by MiniPlayerManager)

    func togglePlayPause() {
        webView?.evaluateJavaScript(
            "var v=document.querySelector('video');if(!v){false;}else if(v.paused){v.play().catch(function(){});true;}else{v.pause();false;}"
        ) { [weak self] val, _ in
            if let playing = val as? Bool {
                self?.shouldResumeInBackground = playing
                self?.onPlaybackStateChanged?(playing)
            }
        }
    }

    func stopAndUnload() {
        sponsorTimer?.invalidate()
        sponsorTimer = nil
        sleepTimer?.invalidate()
        sleepTimer = nil
        shouldResumeInBackground = false
        webView?.stopLoading()
        webView?.evaluateJavaScript("var v=document.querySelector('video');if(v){v.pause();}", completionHandler: nil)
        webView?.loadHTMLString("", baseURL: nil)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    // MARK: - Lifecycle & Remote

    private func setupBackgroundObservers() {
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(appWillResignActive), name: UIApplication.willResignActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(appDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
    }

    @objc private func appWillResignActive() {
        webView?.evaluateJavaScript("var v=document.querySelector('video');v?!v.paused:false;") { [weak self] val, _ in
            self?.shouldResumeInBackground = (val as? Bool) ?? false
        }
    }

    @objc private func appDidEnterBackground() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self, self.shouldResumeInBackground else { return }
            self.webView?.evaluateJavaScript("var v=document.querySelector('video');if(v&&v.paused){v.play().catch(function(){});}", completionHandler: nil)
        }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            self?.shouldResumeInBackground = true
            self?.onPlaybackStateChanged?(true)
            self?.webView?.evaluateJavaScript("var v=document.querySelector('video');if(v){v.play().catch(function(){});}", completionHandler: nil)
            return .success
        }
        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            self?.shouldResumeInBackground = false
            self?.onPlaybackStateChanged?(false)
            self?.webView?.evaluateJavaScript("var v=document.querySelector('video');if(v){v.pause();}", completionHandler: nil)
            return .success
        }
    }

    // MARK: - UI Setup

    private func setupTopBar() {
        topBar.translatesAutoresizingMaskIntoConstraints = false
        topBar.backgroundColor = Theme.background

        minimizeButton.translatesAutoresizingMaskIntoConstraints = false
        minimizeButton.tintColor = Theme.textPrimary
        minimizeButton.setTitleColor(Theme.textPrimary, for: .normal)
        if let icon = Theme.icon(systemName: "chevron.down", size: 17, weight: .bold) {
            minimizeButton.setImage(icon, for: .normal)
        } else {
            minimizeButton.setTitle("⌄", for: .normal)
            minimizeButton.titleLabel?.font = .systemFont(ofSize: 22, weight: .bold)
        }
        minimizeButton.addTarget(self, action: #selector(minimizeTapped), for: .touchUpInside)

        grabberView.translatesAutoresizingMaskIntoConstraints = false
        grabberView.backgroundColor = Theme.textTertiary.withAlphaComponent(0.7)
        grabberView.layer.cornerRadius = 2.5

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.tintColor = Theme.textSecondary
        closeButton.setTitleColor(Theme.textSecondary, for: .normal)
        if let icon = Theme.icon(systemName: "xmark", size: 15, weight: .semibold) {
            closeButton.setImage(icon, for: .normal)
        } else {
            closeButton.setTitle("×", for: .normal)
            closeButton.titleLabel?.font = .systemFont(ofSize: 22, weight: .medium)
        }
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        topBar.addSubview(minimizeButton)
        topBar.addSubview(grabberView)
        topBar.addSubview(closeButton)
        view.addSubview(topBar)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleTopBarPan(_:)))
        topBar.addGestureRecognizer(pan)

        let topConstraint = topBar.topAnchor.constraint(equalTo: view.topAnchor, constant: max(UIApplication.shared.statusBarFrame.height, 20))
        topBarTopConstraint = topConstraint

        NSLayoutConstraint.activate([
            topConstraint,
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 44),

            minimizeButton.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 6),
            minimizeButton.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            minimizeButton.widthAnchor.constraint(equalToConstant: 44),
            minimizeButton.heightAnchor.constraint(equalToConstant: 40),

            grabberView.centerXAnchor.constraint(equalTo: topBar.centerXAnchor),
            grabberView.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            grabberView.widthAnchor.constraint(equalToConstant: 40),
            grabberView.heightAnchor.constraint(equalToConstant: 5),

            closeButton.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -6),
            closeButton.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    private func setupPlayerArea() {
        playerContainer.translatesAutoresizingMaskIntoConstraints = false
        playerContainer.backgroundColor = .black
        view.addSubview(playerContainer)

        let contentController = WKUserContentController()
        let keepVisibleJS = """
        (function() {
            try {
                Object.defineProperty(document, 'hidden', { get: function() { return false; }, configurable: true });
                Object.defineProperty(document, 'webkitHidden', { get: function() { return false; }, configurable: true });
                Object.defineProperty(document, 'visibilityState', { get: function() { return 'visible'; }, configurable: true });
                Object.defineProperty(document, 'webkitVisibilityState', { get: function() { return 'visible'; }, configurable: true });
            } catch (e) {}
            var blocked = ['visibilitychange', 'webkitvisibilitychange', 'pagehide', 'blur'];
            for (var i = 0; i < blocked.length; i++) {
                document.addEventListener(blocked[i], function(e) { e.stopImmediatePropagation(); }, true);
                window.addEventListener(blocked[i], function(e) { e.stopImmediatePropagation(); }, true);
            }
        })();
        """
        contentController.addUserScript(WKUserScript(source: keepVisibleJS, injectionTime: .atDocumentStart, forMainFrameOnly: false))

        let adCleanJS = """
        (function() {
            var style = document.createElement('style');
            style.textContent = '.ytp-youtube-button, .ytp-watermark, .ytp-ad-overlay-container, .ytp-ad-image-overlay, .ytp-ce-element, .ytp-pause-overlay, .ytp-pause-overlay-container, .ytp-paid-content-overlay, .ytp-chrome-top { display: none !important; opacity: 0 !important; pointer-events: none !important; }';
            if (document.head) { document.head.appendChild(style); }
            function clean() {
                var skip = document.querySelector('.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button');
                if (skip) { skip.click(); }
                var overlays = document.querySelectorAll('.ytp-ad-overlay-container, .ytp-ad-image-overlay, .ytp-ce-element, .ytp-pause-overlay, .ytp-pause-overlay-container, .ytp-watermark, .ytp-youtube-button, .ytp-chrome-top');
                for (var i = 0; i < overlays.length; i++) {
                    overlays[i].style.display = 'none';
                }
                var player = document.querySelector('.html5-video-player');
                var video = document.querySelector('video');
                if (player && video && player.classList.contains('ad-showing')) {
                    if (isFinite(video.duration) && video.duration > 0) {
                        video.currentTime = video.duration;
                    }
                    video.muted = true;
                }
            }
            setInterval(clean, 500);
        })();
        """
        contentController.addUserScript(WKUserScript(source: adCleanJS, injectionTime: .atDocumentEnd, forMainFrameOnly: false))

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.backgroundColor = .black
        webView.isOpaque = false
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.navigationDelegate = self
        playerContainer.addSubview(webView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = Theme.accent
        playerContainer.addSubview(spinner)

        NSLayoutConstraint.activate([
            playerContainer.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            playerContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            playerContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            playerContainer.heightAnchor.constraint(equalTo: playerContainer.widthAnchor, multiplier: 9.0 / 16.0),

            webView.topAnchor.constraint(equalTo: playerContainer.topAnchor),
            webView.bottomAnchor.constraint(equalTo: playerContainer.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: playerContainer.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: playerContainer.trailingAnchor),

            spinner.centerXAnchor.constraint(equalTo: playerContainer.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: playerContainer.centerYAnchor)
        ])
    }

    private func loadEmbedPlayer() {
        spinner.startAnimating()
        let vid = initialVideo.videoId
        let embedURLString = "https://www.youtube-nocookie.com/embed/\(vid)?playsinline=1&autoplay=1&rel=0&modestbranding=1&iv_load_policy=3"
        guard let url = URL(string: embedURLString) else { return }
        var request = URLRequest(url: url)
        request.setValue("https://www.youtube-nocookie.com/", forHTTPHeaderField: "Referer")
        webView.load(request)
    }

    private func setupTableAndHeader() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 108
        tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 24))
        tableView.register(VideoCell.self, forCellReuseIdentifier: VideoCell.reuseId)
        tableView.dataSource = self
        tableView.delegate = self

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: playerContainer.bottomAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        titleLabel.font = .systemFont(ofSize: Theme.isCompactWidth ? 15.5 : 18, weight: .bold)
        titleLabel.textColor = Theme.textPrimary
        titleLabel.numberOfLines = 0
        titleLabel.text = initialVideo.title

        metaLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        metaLabel.textColor = Theme.textSecondary
        metaLabel.numberOfLines = 0
        metaLabel.text = initialVideo.subtitleText

        channelCard.translatesAutoresizingMaskIntoConstraints = false
        channelCard.addTarget(self, action: #selector(openChannel), for: .touchUpInside)
        channelAvatar.configure(name: initialVideo.author, imageURL: initialVideo.bestAuthorAvatarURL)

        channelNameLabel.translatesAutoresizingMaskIntoConstraints = false
        channelNameLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        channelNameLabel.textColor = Theme.textPrimary
        channelNameLabel.text = initialVideo.author ?? "Kênh"

        channelActionPill.translatesAutoresizingMaskIntoConstraints = false
        channelActionPill.text = "Xem kênh"
        channelActionPill.font = .systemFont(ofSize: 12, weight: .semibold)
        channelActionPill.textColor = .white
        channelActionPill.backgroundColor = Theme.surfaceElevated
        channelActionPill.insets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        channelActionPill.layer.cornerRadius = 14
        channelActionPill.clipsToBounds = true

        channelCard.addSubview(channelAvatar)
        channelCard.addSubview(channelNameLabel)
        channelCard.addSubview(channelActionPill)

        NSLayoutConstraint.activate([
            channelCard.heightAnchor.constraint(equalToConstant: 44),
            channelAvatar.leadingAnchor.constraint(equalTo: channelCard.leadingAnchor),
            channelAvatar.centerYAnchor.constraint(equalTo: channelCard.centerYAnchor),
            channelNameLabel.leadingAnchor.constraint(equalTo: channelAvatar.trailingAnchor, constant: 10),
            channelNameLabel.centerYAnchor.constraint(equalTo: channelCard.centerYAnchor),
            channelNameLabel.trailingAnchor.constraint(lessThanOrEqualTo: channelActionPill.leadingAnchor, constant: -8),
            channelActionPill.trailingAnchor.constraint(equalTo: channelCard.trailingAnchor),
            channelActionPill.centerYAnchor.constraint(equalTo: channelCard.centerYAnchor)
        ])

        configurePillButton(favoriteButton, title: "", iconName: "bookmark", action: #selector(toggleFavorite))
        updateFavoriteButton()
        configurePillButton(speedButton, title: "1x", iconName: "gauge", action: #selector(pickSpeed))
        configurePillButton(sleepButton, title: "Hẹn giờ", iconName: "moon.zzz", action: #selector(pickSleepTimer))
        configurePillButton(reloadButton, title: "Tải lại", iconName: "arrow.clockwise", action: #selector(reloadPlayer))
        configurePillButton(shareButton, title: "Chia sẻ", iconName: "square.and.arrow.up", action: #selector(shareVideo))

        let buttonScroll = UIScrollView()
        buttonScroll.translatesAutoresizingMaskIntoConstraints = false
        buttonScroll.showsHorizontalScrollIndicator = false
        buttonScroll.alwaysBounceHorizontal = true

        let buttonRow = UIStackView(arrangedSubviews: [favoriteButton, speedButton, sleepButton, reloadButton, shareButton])
        buttonRow.translatesAutoresizingMaskIntoConstraints = false
        buttonRow.axis = .horizontal
        buttonRow.spacing = 8
        buttonScroll.addSubview(buttonRow)

        NSLayoutConstraint.activate([
            buttonRow.topAnchor.constraint(equalTo: buttonScroll.topAnchor),
            buttonRow.bottomAnchor.constraint(equalTo: buttonScroll.bottomAnchor),
            buttonRow.leadingAnchor.constraint(equalTo: buttonScroll.leadingAnchor),
            buttonRow.trailingAnchor.constraint(equalTo: buttonScroll.trailingAnchor),
            buttonRow.heightAnchor.constraint(equalTo: buttonScroll.heightAnchor)
        ])

        descCard.translatesAutoresizingMaskIntoConstraints = false
        descCard.backgroundColor = Theme.surface
        descCard.layer.cornerRadius = 12
        descCard.layer.borderWidth = 0.75
        descCard.layer.borderColor = Theme.hairlineWhite.cgColor
        descCard.isUserInteractionEnabled = true
        descCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(toggleDescription)))

        descLabel.translatesAutoresizingMaskIntoConstraints = false
        descLabel.font = .systemFont(ofSize: 13)
        descLabel.textColor = Theme.textSecondary
        descLabel.numberOfLines = 3
        descLabel.text = "Đang tải mô tả..."
        descCard.addSubview(descLabel)

        NSLayoutConstraint.activate([
            descLabel.topAnchor.constraint(equalTo: descCard.topAnchor, constant: 10),
            descLabel.bottomAnchor.constraint(equalTo: descCard.bottomAnchor, constant: -10),
            descLabel.leadingAnchor.constraint(equalTo: descCard.leadingAnchor, constant: 12),
            descLabel.trailingAnchor.constraint(equalTo: descCard.trailingAnchor, constant: -12)
        ])

        relatedHeaderLabel.font = .systemFont(ofSize: 16.5, weight: .bold)
        relatedHeaderLabel.textColor = Theme.textPrimary
        relatedHeaderLabel.text = "Video liên quan"

        headerStack.axis = .vertical
        headerStack.spacing = 12
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        headerStack.addArrangedSubview(titleLabel)
        headerStack.addArrangedSubview(metaLabel)
        headerStack.addArrangedSubview(channelCard)
        headerStack.addArrangedSubview(buttonScroll)
        headerStack.addArrangedSubview(descCard)
        headerStack.addArrangedSubview(relatedHeaderLabel)

        let headerView = UIView()
        headerView.backgroundColor = Theme.background
        headerView.addSubview(headerStack)

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 14),
            headerStack.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -8),
            headerStack.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 14),
            headerStack.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -14),
            buttonScroll.heightAnchor.constraint(equalToConstant: Theme.isCompactWidth ? 34 : 38)
        ])

        tableView.tableHeaderView = headerView
    }

    private func configurePillButton(_ button: UIButton, title: String, iconName: String, action: Selector) {
        let compact = Theme.isCompactWidth
        button.setTitle(title, for: .normal)
        button.setTitleColor(Theme.textPrimary, for: .normal)
        button.tintColor = Theme.textPrimary
        button.titleLabel?.font = .systemFont(ofSize: compact ? 12 : 13.5, weight: .semibold)
        button.contentEdgeInsets = UIEdgeInsets(top: 0, left: compact ? 12 : 14, bottom: 0, right: compact ? 12 : 14)
        button.backgroundColor = Theme.surfaceElevated
        button.layer.cornerRadius = compact ? 17 : 19
        button.clipsToBounds = true
        if let icon = Theme.icon(systemName: iconName, size: compact ? 12 : 13.5, weight: .semibold) {
            button.setImage(icon, for: .normal)
            button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -3, bottom: 0, right: 3)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func updateFavoriteButton() {
        let saved = LibraryStore.shared.isFavorite(initialVideo.videoId)
        favoriteButton.setTitle(saved ? "Đã lưu" : "Lưu", for: .normal)
        favoriteButton.backgroundColor = saved ? Theme.accentSoft : Theme.surfaceElevated
        favoriteButton.setTitleColor(saved ? Theme.accent : Theme.textPrimary, for: .normal)
        favoriteButton.tintColor = saved ? Theme.accent : Theme.textPrimary
        if let icon = Theme.icon(systemName: saved ? "bookmark.fill" : "bookmark", size: 13.5, weight: .semibold) {
            favoriteButton.setImage(icon, for: .normal)
        }
    }

    private func resizeTableHeaderIfNeeded() {
        guard let header = tableView.tableHeaderView else { return }
        let targetWidth = tableView.bounds.width
        guard targetWidth > 0 else { return }
        header.frame.size.width = targetWidth
        header.setNeedsLayout()
        header.layoutIfNeeded()
        let size = header.systemLayoutSizeFitting(
            CGSize(width: targetWidth, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        if abs(header.frame.size.height - size.height) > 1 {
            header.frame.size.height = size.height
            tableView.tableHeaderView = header
        }
    }

    private func loadVideoDetail() {
        YouTubeClient.shared.fetchVideo(id: initialVideo.videoId) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let detail):
                self.detail = detail
                self.titleLabel.text = detail.title
                self.metaLabel.text = detail.toSummary().subtitleText
                self.channelAvatar.configure(name: detail.author, imageURL: detail.bestAuthorAvatarURL)
                self.channelNameLabel.text = detail.author ?? self.initialVideo.author ?? "Kênh"
                self.descLabel.text = (detail.description?.isEmpty == false) ? detail.description : "Không có mô tả."
                self.relatedVideos = detail.recommendedVideos ?? []
                self.tableView.reloadData()
                self.resizeTableHeaderIfNeeded()
                self.updateNowPlaying()
                self.onMetadataUpdated?(detail.title, detail.author ?? "LiteTube", detail.bestThumbnailURL)
            case .failure:
                self.descLabel.text = "Không tải được mô tả."
                self.resizeTableHeaderIfNeeded()
            }
        }

        YouTubeClient.shared.fetchSponsorSegments(videoId: initialVideo.videoId) { [weak self] segments in
            self?.sponsorSegments = segments
        }
    }

    private func startMonitoringTimer() {
        sponsorTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }

            // Sync play/pause state with mini-player bar.
            self.webView.evaluateJavaScript("var v=document.querySelector('video');v?!v.paused:false;") { [weak self] val, _ in
                if let playing = val as? Bool {
                    self?.onPlaybackStateChanged?(playing)
                }
            }

            guard LibraryStore.shared.settings.sponsorBlockEnabled,
                  !self.sponsorSegments.isEmpty else { return }

            self.webView.evaluateJavaScript("var v=document.querySelector('video');v?v.currentTime:-1;") { [weak self] val, _ in
                guard let self = self, let seconds = val as? Double, seconds >= 0 else { return }
                for seg in self.sponsorSegments {
                    let key = seg.UUID ?? "\(seg.start)-\(seg.end)"
                    if !self.skippedUUIDs.contains(key), seconds >= seg.start && seconds < seg.end - 0.5 {
                        self.skippedUUIDs.insert(key)
                        self.webView.evaluateJavaScript("var v=document.querySelector('video');if(v){v.currentTime=\(seg.end);}", completionHandler: nil)
                        break
                    }
                }
            }
        }
    }

    private func updateNowPlaying() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: detail?.title ?? initialVideo.title,
            MPMediaItemPropertyArtist: detail?.author ?? initialVideo.author ?? "LiteTube",
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
        if let duration = detail?.lengthSeconds ?? initialVideo.lengthSeconds, duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = TimeInterval(duration)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Actions

    @objc private func minimizeTapped() {
        Theme.lightHaptic()
        onMinimize?()
    }

    @objc private func closeTapped() {
        onClose?()
    }

    @objc private func handleTopBarPan(_ gesture: UIPanGestureRecognizer) {
        if gesture.state == .ended {
            let translation = gesture.translation(in: view)
            let velocity = gesture.velocity(in: view)
            if translation.y > 50 || velocity.y > 400 {
                onMinimize?()
            }
        }
    }

    @objc private func reloadPlayer() {
        Theme.lightHaptic()
        loadEmbedPlayer()
    }

    @objc private func pickSpeed() {
        Theme.lightHaptic()
        let rates: [(Double, String)] = [(0.75, "0.75x"), (1.0, "1x (Bình thường)"), (1.25, "1.25x"), (1.5, "1.5x"), (2.0, "2x")]
        let sheet = UIAlertController(title: "Tốc độ phát", message: nil, preferredStyle: .actionSheet)
        for (rate, label) in rates {
            let prefix = abs(rate - currentPlaybackRate) < 0.05 ? "✓ " : ""
            sheet.addAction(UIAlertAction(title: prefix + label, style: .default) { [weak self] _ in
                guard let self = self else { return }
                self.currentPlaybackRate = rate
                self.speedButton.setTitle(rate == 1.0 ? "1x" : "\(rate)x", for: .normal)
                self.speedButton.backgroundColor = rate == 1.0 ? Theme.surfaceElevated : Theme.accentSoft
                self.speedButton.setTitleColor(rate == 1.0 ? Theme.textPrimary : Theme.accent, for: .normal)
                self.speedButton.tintColor = rate == 1.0 ? Theme.textPrimary : Theme.accent
                self.webView?.evaluateJavaScript("var v=document.querySelector('video');if(v){v.playbackRate=\(rate);}", completionHandler: nil)
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = speedButton
            pop.sourceRect = speedButton.bounds
        }
        present(sheet, animated: true)
    }

    @objc private func pickSleepTimer() {
        Theme.lightHaptic()
        let options: [(Int, String)] = [(15, "15 phút"), (30, "30 phút"), (45, "45 phút"), (60, "60 phút"), (0, "Tắt hẹn giờ")]
        let sheet = UIAlertController(title: "Hẹn giờ tắt", message: nil, preferredStyle: .actionSheet)
        for (mins, label) in options {
            let prefix = (mins > 0 && mins == sleepMinutes) ? "✓ " : ""
            sheet.addAction(UIAlertAction(title: prefix + label, style: mins == 0 ? .destructive : .default) { [weak self] _ in
                self?.setSleepTimer(minutes: mins)
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = sleepButton
            pop.sourceRect = sleepButton.bounds
        }
        present(sheet, animated: true)
    }

    private func setSleepTimer(minutes: Int) {
        sleepTimer?.invalidate()
        sleepTimer = nil
        sleepMinutes = minutes

        if minutes <= 0 {
            sleepButton.setTitle("Hẹn giờ", for: .normal)
            sleepButton.backgroundColor = Theme.surfaceElevated
            sleepButton.setTitleColor(Theme.textPrimary, for: .normal)
            sleepButton.tintColor = Theme.textPrimary
            return
        }

        sleepButton.setTitle("\(minutes)p", for: .normal)
        sleepButton.backgroundColor = Theme.accentSoft
        sleepButton.setTitleColor(Theme.accent, for: .normal)
        sleepButton.tintColor = Theme.accent

        sleepTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(minutes * 60), repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.shouldResumeInBackground = false
            self.onPlaybackStateChanged?(false)
            self.webView?.evaluateJavaScript("var v=document.querySelector('video');if(v){v.pause();}", completionHandler: nil)
            self.setSleepTimer(minutes: 0)
        }
    }

    @objc private func toggleDescription() {
        Theme.selectionHaptic()
        descLabel.numberOfLines = descLabel.numberOfLines == 0 ? 3 : 0
        UIView.animate(withDuration: 0.2) {
            self.resizeTableHeaderIfNeeded()
        }
    }

    @objc private func toggleFavorite() {
        Theme.lightHaptic()
        let summary = detail?.toSummary() ?? initialVideo
        _ = LibraryStore.shared.toggleFavorite(summary)
        UIView.animate(withDuration: 0.18) {
            self.updateFavoriteButton()
        }
    }

    @objc private func shareVideo() {
        Theme.lightHaptic()
        guard let url = URL(string: "https://youtu.be/\(initialVideo.videoId)") else { return }
        let activity = UIActivityViewController(activityItems: [detail?.title ?? initialVideo.title, url], applicationActivities: nil)
        if let pop = activity.popoverPresentationController {
            pop.sourceView = shareButton
            pop.sourceRect = shareButton.bounds
        }
        present(activity, animated: true)
    }

    @objc private func openChannel() {
        Theme.lightHaptic()
        let authorId = detail?.authorId ?? initialVideo.authorId
        let author = detail?.author ?? initialVideo.author ?? "Kênh"
        guard let id = authorId, !id.isEmpty else { return }
        let channel = SavedChannel(authorId: id, author: author)
        onOpenChannel?(channel)
    }
}

extension PlayerViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        spinner.stopAnimating()
        if abs(currentPlaybackRate - 1.0) > 0.05 {
            webView.evaluateJavaScript("var v=document.querySelector('video');if(v){v.playbackRate=\(currentPlaybackRate);}", completionHandler: nil)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        spinner.stopAnimating()
    }
}

extension PlayerViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return relatedVideos.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: VideoCell.reuseId, for: indexPath) as! VideoCell
        cell.configure(with: relatedVideos[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        Theme.lightHaptic()
        MiniPlayerManager.shared.present(video: relatedVideos[indexPath.row])
    }
}
