import UIKit

final class HomeViewController: UIViewController {
    private enum FeedCategory: CaseIterable {
        case overview
        case recommended
        case music
        case gaming
        case entertainment
        case movies
        case news
        case tech

        var title: String {
            switch self {
            case .overview: return "Tổng quan"
            case .recommended: return "Đề xuất"
            case .music: return "Âm nhạc"
            case .gaming: return "Gaming"
            case .entertainment: return "Giải trí"
            case .movies: return "Phim"
            case .news: return "Tin tức"
            case .tech: return "Công nghệ"
            }
        }

        var searchQuery: String? {
            switch self {
            case .overview, .recommended, .gaming: return nil
            case .music: return "nhạc trẻ mới nhất việt nam MV"
            case .entertainment: return "giải trí hài việt nam mới nhất"
            case .movies: return "review phim hay mới nhất"
            case .news: return "tin tức việt nam mới nhất hôm nay"
            case .tech: return "review công nghệ iphone mới nhất"
            }
        }
    }

    private let categories = FeedCategory.allCases
    private var selectedCategory: FeedCategory = .overview
    private let chipScrollView = UIScrollView()
    private let chipStack = UIStackView()
    private var chipButtons: [UIButton] = []

    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshControl = UIRefreshControl()
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private let emptyStack = UIStackView()
    private let messageLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    private var videos: [VideoSummary] = []
    private var activeRequestID: Int = 0
    private var isLoading = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Khám phá"
        view.backgroundColor = Theme.background
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always

        let prefIcon = Theme.icon(systemName: "slider.horizontal.3", size: 17, weight: .semibold)
        if let icon = prefIcon {
            navigationItem.rightBarButtonItem = UIBarButtonItem(image: icon, style: .plain, target: self, action: #selector(openTopicPicker))
        } else {
            navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Sở thích", style: .plain, target: self, action: #selector(openTopicPicker))
        }

        setupChipBar()
        setupTableView()
        setupEmptyState()
        updateChipSelection()
        loadCategory(selectedCategory, fromPullRefresh: false)
    }

    @objc private func openTopicPicker() {
        Theme.lightHaptic()
        let picker = TopicPickerViewController()
        picker.onSaved = { [weak self] in
            guard let self = self else { return }
            self.loadCategory(self.selectedCategory, fromPullRefresh: false)
        }
        let nav = UINavigationController(rootViewController: picker)
        Theme.configureNavigationBar(nav)
        present(nav, animated: true)
    }

    private func setupChipBar() {
        chipScrollView.translatesAutoresizingMaskIntoConstraints = false
        chipScrollView.showsHorizontalScrollIndicator = false
        chipScrollView.backgroundColor = Theme.background
        chipScrollView.alwaysBounceHorizontal = true
        chipScrollView.contentInset = UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)

        chipStack.translatesAutoresizingMaskIntoConstraints = false
        chipStack.axis = .horizontal
        chipStack.spacing = 8
        chipStack.alignment = .center

        for (idx, category) in categories.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.setTitle(category.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: Theme.isCompactWidth ? 12.5 : 13.5, weight: .semibold)
            btn.contentEdgeInsets = Theme.isCompactWidth
                ? UIEdgeInsets(top: 5, left: 11, bottom: 5, right: 11)
                : UIEdgeInsets(top: 7, left: 14, bottom: 7, right: 14)
            btn.layer.cornerRadius = Theme.isCompactWidth ? 15 : 17
            btn.clipsToBounds = true
            btn.addTarget(self, action: #selector(chipTapped(_:)), for: .touchUpInside)
            chipButtons.append(btn)
            chipStack.addArrangedSubview(btn)
        }

        let bottomLine = UIView()
        bottomLine.translatesAutoresizingMaskIntoConstraints = false
        bottomLine.backgroundColor = Theme.separator.withAlphaComponent(0.6)

        chipScrollView.addSubview(chipStack)
        view.addSubview(chipScrollView)
        view.addSubview(bottomLine)

        NSLayoutConstraint.activate([
            chipScrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            chipScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chipScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chipScrollView.heightAnchor.constraint(equalToConstant: 48),

            chipStack.topAnchor.constraint(equalTo: chipScrollView.topAnchor),
            chipStack.bottomAnchor.constraint(equalTo: chipScrollView.bottomAnchor),
            chipStack.leadingAnchor.constraint(equalTo: chipScrollView.leadingAnchor),
            chipStack.trailingAnchor.constraint(equalTo: chipScrollView.trailingAnchor),
            chipStack.heightAnchor.constraint(equalTo: chipScrollView.heightAnchor),

            bottomLine.topAnchor.constraint(equalTo: chipScrollView.bottomAnchor),
            bottomLine.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomLine.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomLine.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    private func updateChipSelection() {
        for (idx, btn) in chipButtons.enumerated() {
            let selected = categories[idx] == selectedCategory
            UIView.animate(withDuration: 0.18) {
                btn.backgroundColor = selected ? Theme.accent : Theme.surfaceElevated
                btn.setTitleColor(selected ? .white : Theme.textPrimary, for: .normal)
            }
        }
    }

    @objc private func chipTapped(_ sender: UIButton) {
        let cat = categories[sender.tag]
        guard cat != selectedCategory else { return }
        Theme.selectionHaptic()
        selectedCategory = cat
        updateChipSelection()

        // Ensure refreshControl is always dismissed before switching categories so two spinners never overlap.
        if refreshControl.isRefreshing {
            refreshControl.endRefreshing()
        }
        videos = []
        tableView.setContentOffset(.zero, animated: false)
        tableView.reloadData()
        loadCategory(cat, fromPullRefresh: false)
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 300
        tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 16))
        tableView.register(FeedVideoCell.self, forCellReuseIdentifier: FeedVideoCell.reuseId)
        tableView.dataSource = self
        tableView.delegate = self

        refreshControl.tintColor = Theme.accent
        refreshControl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        tableView.refreshControl = refreshControl

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: chipScrollView.bottomAnchor, constant: 1),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupEmptyState() {
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = Theme.accent

        messageLabel.textColor = Theme.textSecondary
        messageLabel.font = .systemFont(ofSize: 14.5, weight: .regular)
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center

        retryButton.setTitle("Thử lại", for: .normal)
        retryButton.setTitleColor(.white, for: .normal)
        retryButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        retryButton.backgroundColor = Theme.accent
        retryButton.layer.cornerRadius = 22
        retryButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 26, bottom: 10, right: 26)
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)

        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStack.axis = .vertical
        emptyStack.alignment = .center
        emptyStack.spacing = 14
        emptyStack.isHidden = true
        emptyStack.addArrangedSubview(messageLabel)
        emptyStack.addArrangedSubview(retryButton)

        view.addSubview(spinner)
        view.addSubview(emptyStack)

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),

            emptyStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            emptyStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            emptyStack.centerYAnchor.constraint(equalTo: tableView.centerYAnchor)
        ])
    }

    @objc private func retryTapped() {
        Theme.lightHaptic()
        loadCategory(selectedCategory, fromPullRefresh: false)
    }

    @objc private func handleRefresh() {
        // Never show the center spinner simultaneously with pull-to-refresh.
        spinner.stopAnimating()
        loadCategory(selectedCategory, fromPullRefresh: true)
    }

    private func filterPlayableNonLive(_ items: [VideoSummary]) -> [VideoSummary] {
        var seen = Set<String>()
        return items.filter { item in
            guard !item.videoId.isEmpty,
                  (item.type ?? "video") == "video",
                  (item.lengthSeconds ?? 0) > 0,
                  !seen.contains(item.videoId) else {
                return false
            }
            seen.insert(item.videoId)
            return true
        }
    }

    private func stopAllSpinners() {
        spinner.stopAnimating()
        if refreshControl.isRefreshing {
            refreshControl.endRefreshing()
        }
        isLoading = false
    }

    private func finishLoading(requestID: Int, items: [VideoSummary], error: Error? = nil) {
        // Drop stale callbacks from previous tabs/swipes so UI never freezes or flashes wrong data.
        guard requestID == activeRequestID else { return }
        stopAllSpinners()

        let filtered = filterPlayableNonLive(items)
        if !filtered.isEmpty {
            videos = filtered
            FeedCache.shared.save(filtered, key: "home_\(selectedCategory.title)")
            tableView.reloadData()
            emptyStack.isHidden = true
        } else if videos.isEmpty {
            emptyStack.isHidden = false
            messageLabel.text = error?.localizedDescription ?? "Không tìm thấy video phù hợp."
        }
    }

    private func loadCategory(_ category: FeedCategory, fromPullRefresh: Bool) {
        activeRequestID += 1
        let reqID = activeRequestID
        isLoading = true
        emptyStack.isHidden = true

        // Instant 0ms stale-while-revalidate render from disk cache before network responds.
        if !fromPullRefresh && videos.isEmpty,
           let cached = FeedCache.shared.load(key: "home_\(category.title)"),
           !cached.isEmpty {
            videos = cached
            tableView.reloadData()
        }

        if fromPullRefresh {
            spinner.stopAnimating()
        } else {
            if refreshControl.isRefreshing {
                refreshControl.endRefreshing()
            }
            if videos.isEmpty {
                spinner.startAnimating()
            }
        }

        // Safety watchdog: never leave spinners stuck indefinitely on stalled network calls.
        DispatchQueue.main.asyncAfter(deadline: .now() + 18) { [weak self] in
            guard let self = self, reqID == self.activeRequestID, self.isLoading else { return }
            self.finishLoading(requestID: reqID, items: [], error: YouTubeClientError.allInstancesFailed("Hết thời gian chờ"))
        }

        switch category {
        case .overview:
            loadPersonalizedOverview(requestID: reqID)
        case .recommended:
            loadRecommendedFeed(requestID: reqID)
        case .gaming:
            let region = LibraryStore.shared.settings.region
            YouTubeClient.shared.fetchTrending(region: region, type: "Gaming") { [weak self] result in
                guard let self = self, reqID == self.activeRequestID else { return }
                switch result {
                case .success(let items):
                    let nonLive = self.filterPlayableNonLive(items)
                    if !nonLive.isEmpty {
                        self.finishLoading(requestID: reqID, items: nonLive)
                    } else {
                        self.loadSearch(requestID: reqID, query: "game việt nam mới nhất")
                    }
                case .failure(let error):
                    self.finishLoading(requestID: reqID, items: [], error: error)
                }
            }
        default:
            if let q = category.searchQuery {
                loadSearch(requestID: reqID, query: q)
            }
        }
    }

    private func loadSearch(requestID: Int, query: String) {
        YouTubeClient.shared.search(query: query, page: 1, sortBy: "relevance") { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let items):
                self.finishLoading(requestID: requestID, items: items)
            case .failure(let error):
                self.finishLoading(requestID: requestID, items: [], error: error)
            }
        }
    }

    private func loadPersonalizedOverview(requestID: Int) {
        let seeds = LibraryStore.shared.personalizedSeedQueries().shuffled().prefix(2)
        let group = DispatchGroup()
        var collected: [VideoSummary] = []
        var lastError: Error?

        for q in seeds {
            group.enter()
            YouTubeClient.shared.search(query: q, page: 1, sortBy: "relevance") { result in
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
            self.finishLoading(requestID: requestID, items: collected.shuffled(), error: lastError)
        }
    }

    private func loadRecommendedFeed(requestID: Int) {
        var seeds: [VideoSummary] = []
        seeds.append(contentsOf: LibraryStore.shared.history.prefix(2))
        if seeds.isEmpty {
            seeds.append(contentsOf: LibraryStore.shared.favorites.prefix(2))
        }

        guard !seeds.isEmpty else {
            loadPersonalizedOverview(requestID: requestID)
            return
        }

        let group = DispatchGroup()
        var collected: [VideoSummary] = []
        var watchedIds = Set(LibraryStore.shared.history.map { $0.videoId })

        for seed in seeds {
            watchedIds.insert(seed.videoId)
            group.enter()
            YouTubeClient.shared.fetchVideo(id: seed.videoId) { result in
                if case .success(let detail) = result {
                    collected.append(contentsOf: detail.recommendedVideos ?? [])
                }
                group.leave()
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self = self, requestID == self.activeRequestID else { return }
            let fresh = collected.filter { !watchedIds.contains($0.videoId) }.shuffled()
            if !fresh.isEmpty {
                self.finishLoading(requestID: requestID, items: fresh)
            } else {
                self.loadPersonalizedOverview(requestID: requestID)
            }
        }
    }
}

extension HomeViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return videos.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: FeedVideoCell.reuseId, for: indexPath) as! FeedVideoCell
        cell.configure(with: videos[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        Theme.lightHaptic()
        MiniPlayerManager.shared.present(video: videos[indexPath.row])
    }
}
