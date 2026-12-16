import UIKit

final class ChannelViewController: UIViewController {
    private let channel: SavedChannel
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private let messageLabel = UILabel()
    private let avatarView = AvatarView(diameter: 52)
    private let nameLabel = UILabel()
    private let subCountLabel = UILabel()
    private let subscribeButton = UIButton(type: .system)
    private var videos: [VideoSummary] = []

    init(channel: SavedChannel) {
        self.channel = channel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = channel.author
        view.backgroundColor = Theme.background
        navigationItem.largeTitleDisplayMode = .never

        setupTableView()
        setupHeader()
        setupStatusViews()
        loadChannelData()
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 108
        tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 20))
        tableView.register(VideoCell.self, forCellReuseIdentifier: VideoCell.reuseId)
        tableView.dataSource = self
        tableView.delegate = self

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupHeader() {
        let header = UIView(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 92))
        header.backgroundColor = Theme.background

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = Theme.surface
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 0.75
        card.layer.borderColor = Theme.hairlineWhite.cgColor

        avatarView.configure(name: channel.author)

        nameLabel.font = .systemFont(ofSize: 16.5, weight: .bold)
        nameLabel.textColor = Theme.textPrimary
        nameLabel.text = channel.author
        nameLabel.numberOfLines = 1

        subCountLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        subCountLabel.textColor = Theme.textSecondary
        subCountLabel.text = "Đang tải thông tin kênh..."

        let infoStack = UIStackView(arrangedSubviews: [nameLabel, subCountLabel])
        infoStack.translatesAutoresizingMaskIntoConstraints = false
        infoStack.axis = .vertical
        infoStack.spacing = 3

        subscribeButton.translatesAutoresizingMaskIntoConstraints = false
        subscribeButton.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        subscribeButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 16, bottom: 8, right: 16)
        subscribeButton.layer.cornerRadius = 17
        subscribeButton.setContentHuggingPriority(.required, for: .horizontal)
        subscribeButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        subscribeButton.addTarget(self, action: #selector(toggleSubscribe), for: .touchUpInside)
        updateSubscribeButton()

        header.addSubview(card)
        card.addSubview(avatarView)
        card.addSubview(infoStack)
        card.addSubview(subscribeButton)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            card.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -6),
            card.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),

            avatarView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            avatarView.centerYAnchor.constraint(equalTo: card.centerYAnchor),

            infoStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
            infoStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            infoStack.trailingAnchor.constraint(lessThanOrEqualTo: subscribeButton.leadingAnchor, constant: -10),

            subscribeButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            subscribeButton.centerYAnchor.constraint(equalTo: card.centerYAnchor)
        ])

        tableView.tableHeaderView = header
    }

    private func setupStatusViews() {
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = Theme.accent

        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.textColor = Theme.textSecondary
        messageLabel.font = .systemFont(ofSize: 14)
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.isHidden = true

        view.addSubview(spinner)
        view.addSubview(messageLabel)

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            messageLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func formatSubs(_ count: Int64?) -> String {
        guard let count = count, count > 0 else { return "" }
        if count >= 1_000_000 {
            return String(format: "%.1fM người đăng ký", Double(count) / 1_000_000.0)
        } else if count >= 1_000 {
            return String(format: "%.1fK người đăng ký", Double(count) / 1_000.0)
        }
        return "\(count) người đăng ký"
    }

    private func updateSubscribeButton() {
        let saved = LibraryStore.shared.isChannelSaved(channel.authorId)
        subscribeButton.setTitle(saved ? "Đã lưu" : "Theo dõi", for: .normal)
        subscribeButton.backgroundColor = saved ? Theme.surfaceElevated : Theme.accent
        subscribeButton.setTitleColor(saved ? Theme.textPrimary : .white, for: .normal)
    }

    @objc private func toggleSubscribe() {
        Theme.lightHaptic()
        _ = LibraryStore.shared.toggleChannel(authorId: channel.authorId, author: channel.author)
        updateSubscribeButton()
    }

    private func loadChannelData() {
        spinner.startAnimating()

        YouTubeClient.shared.fetchChannel(authorId: channel.authorId) { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let info):
                let verified = (info.authorVerified == true) ? " ✓" : ""
                self.nameLabel.text = (info.author ?? self.channel.author) + verified
                self.avatarView.configure(name: info.author ?? self.channel.author, imageURL: info.bestAvatarURL)
                let subs = self.formatSubs(info.subCount)
                self.subCountLabel.text = subs.isEmpty ? "Kênh YouTube" : subs

                // Use latestVideos immediately if /videos has not responded yet.
                if self.videos.isEmpty, let latest = info.latestVideos, !latest.isEmpty {
                    self.videos = latest.filter { !$0.videoId.isEmpty }
                    self.spinner.stopAnimating()
                    self.messageLabel.isHidden = true
                    self.tableView.reloadData()
                }
            case .failure:
                self.subCountLabel.text = "Kênh YouTube"
            }
        }

        YouTubeClient.shared.fetchChannelVideos(authorId: channel.authorId) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let items):
                let filtered = items.filter { !$0.videoId.isEmpty }
                if !filtered.isEmpty {
                    self.videos = filtered
                    self.tableView.reloadData()
                    self.messageLabel.isHidden = true
                } else if self.videos.isEmpty {
                    self.messageLabel.isHidden = false
                    self.messageLabel.text = "Kênh chưa có video."
                }
            case .failure(let error):
                if self.videos.isEmpty {
                    self.messageLabel.isHidden = false
                    self.messageLabel.text = error.localizedDescription
                }
            }
        }
    }
}

extension ChannelViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return videos.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: VideoCell.reuseId, for: indexPath) as! VideoCell
        cell.configure(with: videos[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        Theme.lightHaptic()
        MiniPlayerManager.shared.present(video: videos[indexPath.row])
    }
}
