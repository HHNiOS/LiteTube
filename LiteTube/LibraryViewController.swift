import UIKit

final class LibraryViewController: UIViewController {
    private let segments = ["Yêu thích", "Lịch sử", "Kênh"]
    private var selectedSegment = 0
    private var segmentButtons: [UIButton] = []

    private let segmentContainer = UIView()
    private let segmentStack = UIStackView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let emptyStack = UIStackView()
    private let emptyTitleLabel = UILabel()
    private let emptySubtitleLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Thư viện"
        view.backgroundColor = Theme.background
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Import CSV", style: .plain, target: self, action: #selector(importCSVTapped))

        setupSegmentBar()
        setupTableView()
        setupEmptyState()
        updateSegmentStyles()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadData()
    }

    private func setupSegmentBar() {
        segmentContainer.translatesAutoresizingMaskIntoConstraints = false
        segmentContainer.backgroundColor = Theme.background

        segmentStack.translatesAutoresizingMaskIntoConstraints = false
        segmentStack.axis = .horizontal
        segmentStack.spacing = 8
        segmentStack.distribution = .fillEqually

        for (idx, title) in segments.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.layer.cornerRadius = 17
            btn.clipsToBounds = true
            btn.addTarget(self, action: #selector(segmentTapped(_:)), for: .touchUpInside)
            segmentButtons.append(btn)
            segmentStack.addArrangedSubview(btn)
        }

        segmentContainer.addSubview(segmentStack)
        view.addSubview(segmentContainer)

        NSLayoutConstraint.activate([
            segmentContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            segmentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            segmentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            segmentContainer.heightAnchor.constraint(equalToConstant: 50),

            segmentStack.topAnchor.constraint(equalTo: segmentContainer.topAnchor, constant: 8),
            segmentStack.bottomAnchor.constraint(equalTo: segmentContainer.bottomAnchor, constant: -8),
            segmentStack.leadingAnchor.constraint(equalTo: segmentContainer.leadingAnchor, constant: 14),
            segmentStack.trailingAnchor.constraint(equalTo: segmentContainer.trailingAnchor, constant: -14)
        ])
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 104
        tableView.tableFooterView = UIView()
        tableView.register(VideoCell.self, forCellReuseIdentifier: VideoCell.reuseId)
        tableView.register(ChannelListCell.self, forCellReuseIdentifier: ChannelListCell.reuseId)
        tableView.dataSource = self
        tableView.delegate = self

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: segmentContainer.bottomAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setupEmptyState() {
        emptyTitleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        emptyTitleLabel.textColor = Theme.textPrimary
        emptyTitleLabel.textAlignment = .center

        emptySubtitleLabel.font = .systemFont(ofSize: 13.5)
        emptySubtitleLabel.textColor = Theme.textSecondary
        emptySubtitleLabel.textAlignment = .center
        emptySubtitleLabel.numberOfLines = 0

        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStack.axis = .vertical
        emptyStack.spacing = 6
        emptyStack.alignment = .center
        emptyStack.addArrangedSubview(emptyTitleLabel)
        emptyStack.addArrangedSubview(emptySubtitleLabel)
        emptyStack.isHidden = true

        view.addSubview(emptyStack)
        NSLayoutConstraint.activate([
            emptyStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            emptyStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            emptyStack.centerYAnchor.constraint(equalTo: tableView.centerYAnchor)
        ])
    }

    @objc private func segmentTapped(_ sender: UIButton) {
        guard sender.tag != selectedSegment else { return }
        Theme.selectionHaptic()
        selectedSegment = sender.tag
        updateSegmentStyles()
        reloadData()
    }

    private func updateSegmentStyles() {
        for (idx, btn) in segmentButtons.enumerated() {
            let active = idx == selectedSegment
            UIView.animate(withDuration: 0.18) {
                btn.backgroundColor = active ? Theme.accent : Theme.surfaceElevated
                btn.setTitleColor(active ? .white : Theme.textPrimary, for: .normal)
            }
        }
    }

    private func reloadData() {
        tableView.reloadData()
        let count: Int
        switch selectedSegment {
        case 0:
            count = LibraryStore.shared.favorites.count
            emptyTitleLabel.text = "Chưa có video yêu thích"
            emptySubtitleLabel.text = "Nhấn nút Lưu khi xem video để thêm vào đây."
        case 1:
            count = LibraryStore.shared.history.count
            emptyTitleLabel.text = "Lịch sử trống"
            emptySubtitleLabel.text = "Các video bạn đã mở sẽ tự động xuất hiện ở đây."
        default:
            count = LibraryStore.shared.channels.count
            emptyTitleLabel.text = "Chưa theo dõi kênh nào"
            emptySubtitleLabel.text = "Mở một kênh từ video để Theo dõi, hoặc bấm Import CSV để nhập danh sách kênh từ Google Takeout."
        }
        emptyStack.isHidden = count > 0
    }

    @objc private func importCSVTapped() {
        Theme.lightHaptic()
        let picker = UIDocumentPickerViewController(
            documentTypes: ["public.comma-separated-values-text", "public.plain-text", "public.text"],
            in: .import
        )
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }
}

extension LibraryViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            let err = UIAlertController(title: "Không đọc được file", message: "Hãy chọn file subscriptions.csv xuất từ Google Takeout.", preferredStyle: .alert)
            err.addAction(UIAlertAction(title: "Đóng", style: .default))
            present(err, animated: true)
            return
        }
        let added = LibraryStore.shared.importSubscriptionsCSV(text)
        selectedSegment = 2
        updateSegmentStyles()
        reloadData()

        let msg = added > 0
            ? "Đã thêm \(added) kênh mới (tổng \(LibraryStore.shared.channels.count) kênh)."
            : "Không có kênh mới nào được thêm."
        let alert = UIAlertController(title: "Import kênh hoàn tất", message: msg, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

extension LibraryViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch selectedSegment {
        case 0: return LibraryStore.shared.favorites.count
        case 1: return LibraryStore.shared.history.count
        default: return LibraryStore.shared.channels.count
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if selectedSegment == 2 {
            let cell = tableView.dequeueReusableCell(withIdentifier: ChannelListCell.reuseId, for: indexPath) as! ChannelListCell
            cell.configure(with: LibraryStore.shared.channels[indexPath.row])
            return cell
        }

        let cell = tableView.dequeueReusableCell(withIdentifier: VideoCell.reuseId, for: indexPath) as! VideoCell
        let list = selectedSegment == 0 ? LibraryStore.shared.favorites : LibraryStore.shared.history
        cell.configure(with: list[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        Theme.lightHaptic()
        if selectedSegment == 2 {
            let channel = LibraryStore.shared.channels[indexPath.row]
            navigationController?.pushViewController(ChannelViewController(channel: channel), animated: true)
            return
        }

        let list = selectedSegment == 0 ? LibraryStore.shared.favorites : LibraryStore.shared.history
        MiniPlayerManager.shared.present(video: list[indexPath.row])
    }

    func tableView(_ tableView: UITableView, titleForDeleteConfirmationButtonForRowAt indexPath: IndexPath) -> String? {
        return "Xóa"
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        switch selectedSegment {
        case 0: LibraryStore.shared.removeFavorite(at: indexPath.row)
        case 1: LibraryStore.shared.removeHistory(at: indexPath.row)
        default: LibraryStore.shared.removeChannel(at: indexPath.row)
        }
        reloadData()
    }
}

private final class ChannelListCell: UITableViewCell {
    static let reuseId = "ChannelListCell"
    private let card = UIView()
    private let avatar = AvatarView(diameter: 42)
    private let nameLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Theme.background
        selectionStyle = .none

        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = Theme.surface
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 0.75
        card.layer.borderColor = Theme.hairlineWhite.cgColor

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 15.5, weight: .semibold)
        nameLabel.textColor = Theme.textPrimary

        let chevron = UIImageView(image: Theme.icon(systemName: "chevron.right", size: 13, weight: .semibold))
        chevron.translatesAutoresizingMaskIntoConstraints = false
        chevron.tintColor = Theme.textTertiary

        contentView.addSubview(card)
        card.addSubview(avatar)
        card.addSubview(nameLabel)
        card.addSubview(chevron)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 5),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -5),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),

            avatar.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            avatar.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            avatar.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),

            nameLabel.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 12),
            nameLabel.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -8),

            chevron.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            chevron.centerYAnchor.constraint(equalTo: card.centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with channel: SavedChannel) {
        avatar.configure(name: channel.author)
        nameLabel.text = channel.author
    }
}
