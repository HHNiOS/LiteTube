import UIKit
import WebKit

final class ShortsViewController: UIViewController {
    private let layout = UICollectionViewFlowLayout()
    private var collectionView: UICollectionView!
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private let emptyLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    // Single persistent warm WKWebView reused across every Short swipe (no cold JS boot per swipe).
    private var sharedWebView: WKWebView!
    private var isPlayerBooted = false
    private var loadedVideoId: String?
    private var activeCell: ShortCell?
    private var readyTimer: Timer?
    private var debounceWork: DispatchWorkItem?

    private var shorts: [VideoSummary] = []
    private var activeIndex: Int = 0
    private var activePage = 1
    private var isLoading = false
    private var isTabVisible = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        setupSharedWebView()
        setupCollectionView()
        setupStatusViews()
        loadShorts(page: 1)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        isTabVisible = true
        navigationController?.setNavigationBarHidden(true, animated: animated)
        if !shorts.isEmpty {
            scheduleActivate(index: activeIndex)
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isTabVisible = false
        debounceWork?.cancel()
        readyTimer?.invalidate()
        readyTimer = nil
        navigationController?.setNavigationBarHidden(false, animated: animated)
        pauseSharedPlayer()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = collectionView.bounds.size
        if size.width > 0 && size.height > 0 && layout.itemSize != size {
            layout.itemSize = size
            layout.invalidateLayout()
        }
    }

    private func setupSharedWebView() {
        let controller = WKUserContentController()
        let shortsCSS = """
        (function() {
            var style = document.createElement('style');
            style.textContent = [
                'html, body, #player, .html5-video-player, .html5-video-container { width:100vw !important; height:100vh !important; margin:0 !important; padding:0 !important; background:#000 !important; overflow:hidden !important; }',
                'video { width:100vw !important; height:100vh !important; left:0 !important; top:0 !important; object-fit:cover !important; }',
                '.ytp-chrome-top, .ytp-chrome-bottom, .ytp-youtube-button, .ytp-watermark, .ytp-pause-overlay, .ytp-pause-overlay-container, .ytp-ce-element, .ytp-paid-content-overlay, .ytp-show-cards-title, .ytp-large-play-button, .ytp-gradient-top, .ytp-gradient-bottom, .ytp-spinner { display:none !important; opacity:0 !important; pointer-events:none !important; }'
            ].join('\\n');
            if (document.head) { document.head.appendChild(style); }
            function keepClean() {
                var v = document.querySelector('video');
                if (v) {
                    v.style.setProperty('width', '100vw', 'important');
                    v.style.setProperty('height', '100vh', 'important');
                    v.style.setProperty('left', '0', 'important');
                    v.style.setProperty('top', '0', 'important');
                    v.style.setProperty('object-fit', 'cover', 'important');
                }
            }
            setInterval(keepClean, 350);
        })();
        """
        controller.addUserScript(WKUserScript(source: shortsCSS, injectionTime: .atDocumentEnd, forMainFrameOnly: false))

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.translatesAutoresizingMaskIntoConstraints = false
        wv.backgroundColor = .clear
        wv.isOpaque = false
        wv.alpha = 0
        wv.scrollView.isScrollEnabled = false
        wv.isUserInteractionEnabled = false
        wv.navigationDelegate = self
        sharedWebView = wv
    }

    private func setupCollectionView() {
        layout.scrollDirection = .vertical
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .black
        collectionView.isPagingEnabled = true
        collectionView.showsVerticalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.register(ShortCell.self, forCellWithReuseIdentifier: ShortCell.reuseId)
        collectionView.dataSource = self
        collectionView.delegate = self

        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupStatusViews() {
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = Theme.accent

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.textColor = Theme.textSecondary
        emptyLabel.font = .systemFont(ofSize: 14.5)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.isHidden = true

        retryButton.translatesAutoresizingMaskIntoConstraints = false
        retryButton.setTitle("Thử lại", for: .normal)
        retryButton.setTitleColor(.white, for: .normal)
        retryButton.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        retryButton.backgroundColor = Theme.accent
        retryButton.layer.cornerRadius = 20
        retryButton.contentEdgeInsets = UIEdgeInsets(top: 9, left: 24, bottom: 9, right: 24)
        retryButton.isHidden = true
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)

        view.addSubview(spinner)
        view.addSubview(emptyLabel)
        view.addSubview(retryButton)

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),

            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -16),

            retryButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            retryButton.topAnchor.constraint(equalTo: emptyLabel.bottomAnchor, constant: 14)
        ])
    }

    @objc private func retryTapped() {
        Theme.lightHaptic()
        loadShorts(page: 1)
    }

    private func loadShorts(page: Int) {
        guard !isLoading else { return }
        isLoading = true
        // Show cached Shorts immediately on first open while refreshing in background.
        if page == 1 && shorts.isEmpty,
           let cached = FeedCache.shared.load(key: "shorts_feed"),
           !cached.isEmpty {
            shorts = cached
            collectionView.reloadData()
        }
        if shorts.isEmpty {
            spinner.startAnimating()
        }
        emptyLabel.isHidden = true
        retryButton.isHidden = true

        let seeds = LibraryStore.shared.personalizedSeedQueries().shuffled().prefix(2)
        let queries = seeds.map { "\($0) #shorts" }

        let group = DispatchGroup()
        var collected: [VideoSummary] = []
        var lastError: Error?

        for q in queries {
            group.enter()
            YouTubeClient.shared.search(query: q, page: page, sortBy: "relevance") { result in
                switch result {
                case .success(let items):
                    collected.append(contentsOf: items)
                case .failure(let err):
                    lastError = err
                }
                group.leave()
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            self.isLoading = false

            let strict = collected.filter { item in
                let len = item.lengthSeconds ?? 0
                return !item.videoId.isEmpty && (item.type ?? "video") == "video" && len > 0 && len <= 70
            }
            let fallback = collected.filter { item in
                let len = item.lengthSeconds ?? 0
                return !item.videoId.isEmpty && (item.type ?? "video") == "video" && len > 0 && len <= 120
            }
            let pool = strict.isEmpty ? fallback : strict

            var seen = Set(self.shorts.map { $0.videoId })
            var fresh: [VideoSummary] = []
            for item in pool.shuffled() {
                if !seen.contains(item.videoId) {
                    seen.insert(item.videoId)
                    fresh.append(item)
                }
            }

            if page == 1 && !fresh.isEmpty {
                self.shorts = fresh
                FeedCache.shared.save(fresh, key: "shorts_feed")
                self.collectionView.reloadData()
                self.activeIndex = 0
                DispatchQueue.main.async {
                    self.scheduleActivate(index: 0)
                }
            } else if !fresh.isEmpty {
                let start = self.shorts.count
                self.shorts.append(contentsOf: fresh)
                let paths = (start..<self.shorts.count).map { IndexPath(item: $0, section: 0) }
                self.collectionView.insertItems(at: paths)
            } else if self.shorts.isEmpty {
                self.emptyLabel.isHidden = false
                self.retryButton.isHidden = false
                self.emptyLabel.text = lastError?.localizedDescription ?? "Chưa tải được Shorts."
            }

            self.prefetchThumbnails(from: self.activeIndex)
        }
    }

    private func prefetchThumbnails(from index: Int) {
        let upper = min(shorts.count, index + 8)
        guard index < upper else { return }
        for i in index..<upper {
            if let url = shorts[i].bestThumbnailURL {
                ImageLoader.shared.load(url) { _ in }
            }
        }
    }

    // Small debounce handles rapid continuous swiping smoothly without stacking loads.
    private func scheduleActivate(index: Int) {
        debounceWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.activate(index: index)
        }
        debounceWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: work)
    }

    private func activate(index: Int) {
        guard isTabVisible, index >= 0 && index < shorts.count else { return }
        let path = IndexPath(item: index, section: 0)
        guard let cell = collectionView.cellForItem(at: path) as? ShortCell else { return }

        let video = shorts[index]
        activeCell?.setLoading(false)
        activeCell?.setPausedIcon(false)
        activeCell = cell
        cell.attachWebView(sharedWebView)
        cell.setLoading(true)
        LibraryStore.shared.addToHistory(video)
        prefetchThumbnails(from: index + 1)

        // Reuse the warm player when possible via movie_player.loadVideoById for instant switching.
        if isPlayerBooted && loadedVideoId != video.videoId {
            sharedWebView.alpha = 0
            let safeId = video.videoId.replacingOccurrences(of: "'", with: "")
            let swapJS = """
            (function(){
                var p = document.getElementById('movie_player');
                if (p && typeof p.loadVideoById === 'function') {
                    p.loadVideoById('\(safeId)', 0);
                    return 'ok';
                }
                return 'fallback';
            })();
            """
            sharedWebView.evaluateJavaScript(swapJS) { [weak self] result, _ in
                guard let self = self, self.activeIndex == index else { return }
                if (result as? String) == "ok" {
                    self.loadedVideoId = video.videoId
                    self.startReadyWatcher(expectedVideoId: video.videoId)
                } else {
                    self.loadFreshEmbed(videoId: video.videoId)
                }
            }
        } else if loadedVideoId == video.videoId && isPlayerBooted {
            sharedWebView.evaluateJavaScript("var p=document.getElementById('movie_player');if(p&&p.playVideo){p.playVideo();}else{var v=document.querySelector('video');if(v){v.play().catch(function(){});}}", completionHandler: nil)
            cell.setLoading(false)
            UIView.animate(withDuration: 0.15) {
                self.sharedWebView.alpha = 1
            }
        } else {
            loadFreshEmbed(videoId: video.videoId)
        }
    }

    private func loadFreshEmbed(videoId: String) {
        loadedVideoId = videoId
        isPlayerBooted = false
        sharedWebView.alpha = 0
        sharedWebView.stopLoading()
        let urlStr = "https://www.youtube-nocookie.com/embed/\(videoId)?enablejsapi=1&playsinline=1&autoplay=1&controls=0&loop=1&playlist=\(videoId)&rel=0&modestbranding=1&iv_load_policy=3"
        if let url = URL(string: urlStr) {
            var req = URLRequest(url: url)
            req.setValue("https://www.youtube-nocookie.com/", forHTTPHeaderField: "Referer")
            sharedWebView.load(req)
        }
        startReadyWatcher(expectedVideoId: videoId)
    }

    private func startReadyWatcher(expectedVideoId: String) {
        readyTimer?.invalidate()
        readyTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] timer in
            guard let self = self, self.isTabVisible, self.loadedVideoId == expectedVideoId else {
                timer.invalidate()
                return
            }
            self.sharedWebView.evaluateJavaScript(
                "var v=document.querySelector('video');(v&&v.readyState>=2&&!v.paused)?1:0;"
            ) { [weak self] val, _ in
                guard let self = self, self.loadedVideoId == expectedVideoId else { return }
                if (val as? Int) == 1 {
                    timer.invalidate()
                    self.isPlayerBooted = true
                    self.activeCell?.setLoading(false)
                    UIView.animate(withDuration: 0.18) {
                        self.sharedWebView.alpha = 1
                    }
                }
            }
        }
    }

    private func pauseSharedPlayer() {
        sharedWebView.evaluateJavaScript(
            "var p=document.getElementById('movie_player');if(p&&p.pauseVideo){p.pauseVideo();}else{var v=document.querySelector('video');if(v){v.pause();}}",
            completionHandler: nil
        )
    }

    private func toggleSharedPlayback() {
        sharedWebView.evaluateJavaScript(
            "var v=document.querySelector('video');if(!v){true;}else if(v.paused){v.play().catch(function(){});false;}else{v.pause();true;}"
        ) { [weak self] val, _ in
            if let paused = val as? Bool {
                self?.activeCell?.setPausedIcon(paused)
            }
        }
    }
}

extension ShortsViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isPlayerBooted = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self, self.isTabVisible else { return }
            self.activeCell?.setLoading(false)
            UIView.animate(withDuration: 0.18) {
                self.sharedWebView.alpha = 1
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        activeCell?.setLoading(false)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        activeCell?.setLoading(false)
    }
}

extension ShortsViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return shorts.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ShortCell.reuseId, for: indexPath) as! ShortCell
        let video = shorts[indexPath.item]
        cell.configure(with: video)
        cell.onTapToggle = { [weak self] in
            self?.toggleSharedPlayback()
        }
        cell.onOpenChannel = { [weak self] in
            guard let authorId = video.authorId, !authorId.isEmpty else { return }
            let channel = SavedChannel(authorId: authorId, author: video.author ?? "Kênh")
            self?.navigationController?.pushViewController(ChannelViewController(channel: channel), animated: true)
        }
        cell.onOpenFull = { [weak self] in
            self?.pauseSharedPlayer()
            MiniPlayerManager.shared.present(video: video)
        }
        cell.onShare = { [weak self] in
            guard let url = URL(string: "https://youtube.com/shorts/\(video.videoId)") else { return }
            let av = UIActivityViewController(activityItems: [video.title, url], applicationActivities: nil)
            self?.present(av, animated: true)
        }
        return cell
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        updateActivePage(scrollView)
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            updateActivePage(scrollView)
        }
    }

    private func updateActivePage(_ scrollView: UIScrollView) {
        let h = scrollView.bounds.height
        guard h > 0 else { return }
        let idx = max(0, min(shorts.count - 1, Int(round(scrollView.contentOffset.y / h))))
        if idx != activeIndex {
            activeIndex = idx
            Theme.selectionHaptic()
            scheduleActivate(index: idx)
        }
        if idx >= shorts.count - 3 && !isLoading {
            activePage += 1
            loadShorts(page: activePage)
        }
    }
}

private final class ShortCell: UICollectionViewCell {
    static let reuseId = "ShortCell"

    var onTapToggle: (() -> Void)?
    var onOpenChannel: (() -> Void)?
    var onOpenFull: (() -> Void)?
    var onShare: (() -> Void)?

    private var video: VideoSummary?
    private let thumbView = UIImageView()
    private let videoHost = UIView()
    private let cellSpinner = UIActivityIndicatorView(style: .white)
    private let tapOverlay = UIView()
    private let pauseIndicator = UIImageView()
    private let gradientLayer = CAGradientLayer()

    private let avatarView = AvatarView(diameter: Theme.isCompactWidth ? 32 : 38)
    private let authorLabel = UILabel()
    private let titleLabel = UILabel()
    private let saveButton = UIButton(type: .system)
    private let channelButton = UIButton(type: .system)
    private let fullButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private var thumbTask: URLSessionDataTask?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        thumbTask?.cancel()
        thumbTask = nil
        thumbView.image = nil
        cellSpinner.stopAnimating()
        pauseIndicator.alpha = 0
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = CGRect(x: 0, y: bounds.height * 0.56, width: bounds.width, height: bounds.height * 0.44)
    }

    private func setupUI() {
        contentView.backgroundColor = .black

        thumbView.translatesAutoresizingMaskIntoConstraints = false
        thumbView.contentMode = .scaleAspectFill
        thumbView.clipsToBounds = true
        contentView.addSubview(thumbView)

        videoHost.translatesAutoresizingMaskIntoConstraints = false
        videoHost.backgroundColor = .clear
        contentView.addSubview(videoHost)

        cellSpinner.translatesAutoresizingMaskIntoConstraints = false
        cellSpinner.hidesWhenStopped = true
        cellSpinner.color = .white
        contentView.addSubview(cellSpinner)

        tapOverlay.translatesAutoresizingMaskIntoConstraints = false
        tapOverlay.backgroundColor = .clear
        tapOverlay.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleVideoTap)))
        contentView.addSubview(tapOverlay)

        gradientLayer.colors = [
            UIColor.clear.cgColor,
            UIColor(white: 0.0, alpha: 0.84).cgColor
        ]
        contentView.layer.addSublayer(gradientLayer)

        pauseIndicator.translatesAutoresizingMaskIntoConstraints = false
        pauseIndicator.image = Theme.icon(systemName: "play.fill", size: 42, weight: .bold)
        pauseIndicator.tintColor = UIColor(white: 1.0, alpha: 0.9)
        pauseIndicator.alpha = 0
        pauseIndicator.isUserInteractionEnabled = false
        contentView.addSubview(pauseIndicator)

        let authorRow = UIStackView(arrangedSubviews: [avatarView, authorLabel])
        authorRow.translatesAutoresizingMaskIntoConstraints = false
        authorRow.axis = .horizontal
        authorRow.spacing = 8
        authorRow.alignment = .center

        authorLabel.font = .systemFont(ofSize: Theme.isCompactWidth ? 13.5 : 15, weight: .bold)
        authorLabel.textColor = .white
        authorLabel.layer.shadowColor = UIColor.black.cgColor
        authorLabel.layer.shadowOpacity = 0.7
        authorLabel.layer.shadowRadius = 4
        authorLabel.layer.shadowOffset = .zero

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: Theme.isCompactWidth ? 12.5 : 14, weight: .medium)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 2
        titleLabel.layer.shadowColor = UIColor.black.cgColor
        titleLabel.layer.shadowOpacity = 0.7
        titleLabel.layer.shadowRadius = 4
        titleLabel.layer.shadowOffset = .zero

        let infoStack = UIStackView(arrangedSubviews: [authorRow, titleLabel])
        infoStack.translatesAutoresizingMaskIntoConstraints = false
        infoStack.axis = .vertical
        infoStack.spacing = 6

        configureAction(saveButton, symbol: "bookmark", fallback: "Lưu", action: #selector(saveTapped))
        configureAction(channelButton, symbol: "person.crop.circle", fallback: "Kênh", action: #selector(channelTapped))
        configureAction(fullButton, symbol: "arrow.up.left.and.arrow.down.right", fallback: "⤢", action: #selector(fullTapped))
        configureAction(shareButton, symbol: "square.and.arrow.up", fallback: "↗", action: #selector(shareTapped))

        let rightStack = UIStackView(arrangedSubviews: [saveButton, channelButton, fullButton, shareButton])
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        rightStack.axis = .vertical
        rightStack.spacing = Theme.isCompactWidth ? 10 : 14
        rightStack.alignment = .center

        contentView.addSubview(infoStack)
        contentView.addSubview(rightStack)

        let bottomPad: CGFloat = Theme.isCompactWidth ? -14 : -22
        let sidePad: CGFloat = Theme.isCompactWidth ? 10 : 14

        NSLayoutConstraint.activate([
            thumbView.topAnchor.constraint(equalTo: contentView.topAnchor),
            thumbView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            thumbView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            thumbView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            videoHost.topAnchor.constraint(equalTo: contentView.topAnchor),
            videoHost.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            videoHost.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            videoHost.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            cellSpinner.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            cellSpinner.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            tapOverlay.topAnchor.constraint(equalTo: contentView.topAnchor),
            tapOverlay.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            tapOverlay.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            tapOverlay.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),

            pauseIndicator.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            pauseIndicator.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            infoStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: sidePad),
            infoStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: bottomPad),
            infoStack.trailingAnchor.constraint(equalTo: rightStack.leadingAnchor, constant: -12),

            rightStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -sidePad),
            rightStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: bottomPad)
        ])
    }

    private func configureAction(_ button: UIButton, symbol: String, fallback: String, action: Selector) {
        let btnSize: CGFloat = Theme.isCompactWidth ? 38 : 44
        button.tintColor = .white
        button.backgroundColor = UIColor(white: 0.0, alpha: 0.5)
        button.layer.cornerRadius = btnSize / 2
        button.clipsToBounds = true
        button.widthAnchor.constraint(equalToConstant: btnSize).isActive = true
        button.heightAnchor.constraint(equalToConstant: btnSize).isActive = true
        if let icon = Theme.icon(systemName: symbol, size: Theme.isCompactWidth ? 16 : 19, weight: .semibold) {
            button.setImage(icon, for: .normal)
        } else {
            button.setTitle(fallback, for: .normal)
            button.setTitleColor(.white, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 10.5, weight: .semibold)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func updateSaveIcon() {
        guard let vid = video?.videoId else { return }
        let saved = LibraryStore.shared.isFavorite(vid)
        saveButton.tintColor = saved ? Theme.accent : .white
        if let icon = Theme.icon(systemName: saved ? "bookmark.fill" : "bookmark", size: Theme.isCompactWidth ? 16 : 19, weight: .semibold) {
            saveButton.setImage(icon, for: .normal)
        }
    }

    func configure(with video: VideoSummary) {
        self.video = video
        authorLabel.text = video.author ?? "Shorts"
        titleLabel.text = video.title
        avatarView.configure(name: video.author, imageURL: video.bestAuthorAvatarURL)
        updateSaveIcon()

        if let url = video.bestThumbnailURL {
            thumbTask = ImageLoader.shared.load(url) { [weak self] img in
                self?.thumbView.image = img
            }
        }
    }

    func attachWebView(_ webView: WKWebView) {
        if webView.superview !== videoHost {
            webView.removeFromSuperview()
            videoHost.addSubview(webView)
            NSLayoutConstraint.activate([
                webView.topAnchor.constraint(equalTo: videoHost.topAnchor),
                webView.bottomAnchor.constraint(equalTo: videoHost.bottomAnchor),
                webView.leadingAnchor.constraint(equalTo: videoHost.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: videoHost.trailingAnchor)
            ])
        }
    }

    func setLoading(_ loading: Bool) {
        if loading {
            cellSpinner.startAnimating()
        } else {
            cellSpinner.stopAnimating()
        }
    }

    func setPausedIcon(_ paused: Bool) {
        UIView.animate(withDuration: 0.14) {
            self.pauseIndicator.alpha = paused ? 1 : 0
        }
    }

    @objc private func handleVideoTap() {
        Theme.lightHaptic()
        onTapToggle?()
    }

    @objc private func saveTapped() {
        guard let video = video else { return }
        Theme.lightHaptic()
        _ = LibraryStore.shared.toggleFavorite(video)
        updateSaveIcon()
    }

    @objc private func channelTapped() {
        Theme.lightHaptic()
        onOpenChannel?()
    }

    @objc private func fullTapped() {
        Theme.lightHaptic()
        onOpenFull?()
    }

    @objc private func shareTapped() {
        Theme.lightHaptic()
        onShare?()
    }
}
