import UIKit

final class SettingsViewController: UITableViewController {
    private enum Section: Int, CaseIterable {
        case author
        case server
        case playback
        case data
    }

    init() {
        if #available(iOS 13.0, *) {
            super.init(style: .insetGrouped)
        } else {
            super.init(style: .grouped)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Cài đặt"
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always

        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56

        let footer = UILabel(frame: CGRect(x: 0, y: 0, width: view.bounds.width, height: 56))
        footer.text = "LiteTube v1.1.0 • WeansHHN • iOS 12.2+"
        footer.textAlignment = .center
        footer.font = .systemFont(ofSize: 12.5)
        footer.textColor = Theme.textTertiary
        tableView.tableFooterView = footer
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        guard let sec = Section(rawValue: section) else { return 0 }
        switch sec {
        case .author: return 1
        case .server: return 3
        case .playback: return 4
        case .data: return 3
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        guard let sec = Section(rawValue: section) else { return nil }
        switch sec {
        case .author: return nil
        case .server: return "KẾT NỐI & SERVER"
        case .playback: return "PHÁT VIDEO"
        case .data: return "DỮ LIỆU & BỘ NHỚ"
        }
    }

    override func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let header = view as? UITableViewHeaderFooterView {
            header.textLabel?.textColor = Theme.textSecondary
            header.textLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        }
    }

    private func badgeImage(systemName: String, color: UIColor) -> UIImage? {
        let size = CGSize(width: 28, height: 28)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let rect = CGRect(origin: .zero, size: size)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 7)
            color.setFill()
            path.fill()

            if let icon = Theme.icon(systemName: systemName, size: 14, weight: .semibold) {
                let tinted = icon.withRenderingMode(.alwaysOriginal)
                let iconSize = CGSize(width: 15, height: 15)
                let origin = CGPoint(x: (size.width - iconSize.width) / 2, y: (size.height - iconSize.height) / 2)
                if #available(iOS 13.0, *) {
                    tinted.withTintColor(.white, renderingMode: .alwaysOriginal).draw(in: CGRect(origin: origin, size: iconSize))
                } else {
                    tinted.draw(in: CGRect(origin: origin, size: iconSize))
                }
            }
        }.withRenderingMode(.alwaysOriginal)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let sec = Section(rawValue: indexPath.section) else {
            return UITableViewCell()
        }

        if sec == .author {
            return AuthorHeroCell(title: "WeansHHN", subtitle: "Tác giả • Telegram • Liên hệ", showDisclosure: true)
        }

        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.backgroundColor = Theme.surface
        let sel = UIView()
        sel.backgroundColor = Theme.surfaceElevated
        cell.selectedBackgroundView = sel
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.font = .systemFont(ofSize: 15.5, weight: .regular)
        cell.detailTextLabel?.textColor = Theme.textSecondary
        cell.detailTextLabel?.font = .systemFont(ofSize: 14)

        let settings = LibraryStore.shared.settings

        switch sec {
        case .author:
            break

        case .server:
            if indexPath.row == 0 {
                cell.imageView?.image = badgeImage(systemName: "iphone", color: Theme.badgeGreen)
                cell.textLabel?.text = "Tự chạy trên iPhone (InnerTube)"
                cell.selectionStyle = .none
                let toggle = UISwitch()
                toggle.onTintColor = Theme.accent
                toggle.isOn = settings.useDirectInnerTube
                toggle.addTarget(self, action: #selector(toggleDirectMode(_:)), for: .valueChanged)
                cell.accessoryView = toggle
            } else if indexPath.row == 1 {
                cell.imageView?.image = badgeImage(systemName: "server.rack", color: Theme.badgeBlue)
                cell.textLabel?.text = "Instance dự phòng"
                cell.detailTextLabel?.text = settings.instanceURL.replacingOccurrences(of: "https://", with: "")
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.imageView?.image = badgeImage(systemName: "plus", color: Theme.badgeViolet)
                cell.textLabel?.text = "Nhập server riêng"
                cell.accessoryType = .disclosureIndicator
            }

        case .playback:
            if indexPath.row == 0 {
                cell.imageView?.image = badgeImage(systemName: "sparkles", color: Theme.badgeAmber)
                cell.textLabel?.text = "Chất lượng mặc định"
                cell.detailTextLabel?.text = settings.preferredQuality.displayName
                cell.accessoryType = .disclosureIndicator
            } else if indexPath.row == 1 {
                cell.imageView?.image = badgeImage(systemName: "forward.fill", color: Theme.badgeGreen)
                cell.textLabel?.text = "Tự bỏ qua tài trợ"
                cell.selectionStyle = .none
                let toggle = UISwitch()
                toggle.onTintColor = Theme.accent
                toggle.isOn = settings.sponsorBlockEnabled
                toggle.addTarget(self, action: #selector(toggleSponsorBlock(_:)), for: .valueChanged)
                cell.accessoryView = toggle
            } else if indexPath.row == 2 {
                cell.imageView?.image = badgeImage(systemName: "globe", color: Theme.badgeBlue)
                cell.textLabel?.text = "Khu vực nội dung"
                cell.detailTextLabel?.text = settings.region
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.imageView?.image = badgeImage(systemName: "slider.horizontal.3", color: Theme.badgeViolet)
                cell.textLabel?.text = "Sở thích cá nhân"
                cell.detailTextLabel?.text = "\(settings.favoriteTopics.count) chủ đề"
                cell.accessoryType = .disclosureIndicator
            }

        case .data:
            if indexPath.row == 0 {
                cell.imageView?.image = badgeImage(systemName: "clock", color: Theme.accent)
                cell.textLabel?.text = "Xóa lịch sử xem"
                cell.textLabel?.textColor = Theme.accent
            } else if indexPath.row == 1 {
                cell.imageView?.image = badgeImage(systemName: "trash", color: Theme.accent)
                cell.textLabel?.text = "Xóa bộ nhớ đệm ảnh"
                cell.textLabel?.textColor = Theme.accent
            } else {
                cell.imageView?.image = badgeImage(systemName: "tray.and.arrow.down", color: Theme.badgeBlue)
                cell.textLabel?.text = "Import kênh (subscriptions.csv)"
                cell.accessoryType = .disclosureIndicator
            }
        }

        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        Theme.lightHaptic()
        guard let sec = Section(rawValue: indexPath.section) else { return }

        switch sec {
        case .author:
            navigationController?.pushViewController(AuthorDetailViewController(), animated: true)

        case .server:
            if indexPath.row == 1 {
                pickInstance()
            } else if indexPath.row == 2 {
                enterCustomInstance()
            }

        case .playback:
            if indexPath.row == 0 {
                pickQuality()
            } else if indexPath.row == 2 {
                pickRegion()
            } else if indexPath.row == 3 {
                let picker = TopicPickerViewController()
                picker.onSaved = { [weak self] in
                    self?.tableView.reloadData()
                }
                let nav = UINavigationController(rootViewController: picker)
                Theme.configureNavigationBar(nav)
                present(nav, animated: true)
            }

        case .data:
            if indexPath.row == 0 {
                LibraryStore.shared.clearHistory()
                showToast("Đã xóa lịch sử xem.")
            } else if indexPath.row == 1 {
                ImageLoader.shared.clear()
                FeedCache.shared.clear()
                showToast("Đã xóa cache ảnh & feed.")
            } else {
                let picker = UIDocumentPickerViewController(
                    documentTypes: ["public.comma-separated-values-text", "public.plain-text", "public.text"],
                    in: .import
                )
                picker.delegate = self
                present(picker, animated: true)
            }
        }
    }

    @objc private func toggleDirectMode(_ sender: UISwitch) {
        Theme.selectionHaptic()
        var s = LibraryStore.shared.settings
        s.useDirectInnerTube = sender.isOn
        LibraryStore.shared.settings = s
    }

    @objc private func toggleSponsorBlock(_ sender: UISwitch) {
        Theme.selectionHaptic()
        var s = LibraryStore.shared.settings
        s.sponsorBlockEnabled = sender.isOn
        LibraryStore.shared.settings = s
    }

    private func pickInstance() {
        let sheet = UIAlertController(title: "Chọn Invidious instance", message: nil, preferredStyle: .actionSheet)
        for url in AppSettings.defaultInstances {
            let prefix = url == LibraryStore.shared.settings.instanceURL ? "✓ " : ""
            sheet.addAction(UIAlertAction(title: prefix + url, style: .default) { [weak self] _ in
                var s = LibraryStore.shared.settings
                s.instanceURL = url
                LibraryStore.shared.settings = s
                self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = tableView
            pop.sourceRect = CGRect(x: tableView.bounds.midX, y: 120, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func enterCustomInstance() {
        let alert = UIAlertController(title: "Nhập server Invidious", message: "Ví dụ: https://yt.chocolatemoo53.com", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.text = LibraryStore.shared.settings.instanceURL
            tf.keyboardType = .URL
            tf.autocapitalizationType = .none
            tf.autocorrectionType = .no
        }
        alert.addAction(UIAlertAction(title: "Lưu", style: .default) { [weak self] _ in
            guard let text = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else { return }
            var s = LibraryStore.shared.settings
            s.instanceURL = text
            LibraryStore.shared.settings = s
            self?.tableView.reloadData()
        })
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        present(alert, animated: true)
    }

    private func pickQuality() {
        let sheet = UIAlertController(title: "Chất lượng mặc định", message: nil, preferredStyle: .actionSheet)
        for q in PreferredQuality.allCases {
            let prefix = q == LibraryStore.shared.settings.preferredQuality ? "✓ " : ""
            sheet.addAction(UIAlertAction(title: prefix + q.displayName, style: .default) { [weak self] _ in
                var s = LibraryStore.shared.settings
                s.preferredQuality = q
                LibraryStore.shared.settings = s
                self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = tableView
            pop.sourceRect = CGRect(x: tableView.bounds.midX, y: 200, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func pickRegion() {
        let regions = [("VN", "Việt Nam"), ("US", "Hoa Kỳ"), ("JP", "Nhật Bản"), ("KR", "Hàn Quốc"), ("GB", "Anh")]
        let sheet = UIAlertController(title: "Khu vực nội dung", message: nil, preferredStyle: .actionSheet)
        for (code, name) in regions {
            let prefix = code == LibraryStore.shared.settings.region ? "✓ " : ""
            sheet.addAction(UIAlertAction(title: "\(prefix)\(name) (\(code))", style: .default) { [weak self] _ in
                var s = LibraryStore.shared.settings
                s.region = code
                LibraryStore.shared.settings = s
                self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = tableView
            pop.sourceRect = CGRect(x: tableView.bounds.midX, y: 260, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func showToast(_ message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            alert.dismiss(animated: true)
        }
    }
}

extension SettingsViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            showToast("Không đọc được file CSV.")
            return
        }
        let added = LibraryStore.shared.importSubscriptionsCSV(text)
        showToast("Đã nhập \(added) kênh mới.")
    }
}

// MARK: - WeansHHN Author Hero Card & Detail Page

private final class AuthorHeroCell: UITableViewCell {
    init(title: String, subtitle: String, showDisclosure: Bool) {
        super.init(style: .default, reuseIdentifier: nil)
        backgroundColor = Theme.surface
        let sel = UIView()
        sel.backgroundColor = Theme.surfaceElevated
        selectedBackgroundView = sel
        accessoryType = showDisclosure ? .disclosureIndicator : .none

        let avatarImageView = UIImageView()
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 28
        avatarImageView.layer.borderWidth = 0.75
        avatarImageView.layer.borderColor = Theme.separator.cgColor
        if let img = UIImage(named: "author") {
            avatarImageView.image = img
        } else {
            avatarImageView.backgroundColor = Theme.accent
            avatarImageView.image = Theme.icon(systemName: "person.crop.circle.fill", size: 32, weight: .regular)
            avatarImageView.tintColor = .white
        }

        let titleLabel = UILabel()
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel.textColor = Theme.textPrimary
        titleLabel.text = title

        let subtitleLabel = UILabel()
        subtitleLabel.font = .systemFont(ofSize: 12.5, weight: .regular)
        subtitleLabel.textColor = Theme.textSecondary
        subtitleLabel.text = subtitle

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 3

        contentView.addSubview(avatarImageView)
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            avatarImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            avatarImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            avatarImageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            avatarImageView.widthAnchor.constraint(equalToConstant: 56),
            avatarImageView.heightAnchor.constraint(equalToConstant: 56),

            stack.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: avatarImageView.centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class AuthorDetailViewController: UITableViewController {
    init() {
        if #available(iOS 13.0, *) {
            super.init(style: .insetGrouped)
        } else {
            super.init(style: .grouped)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Tác giả"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 4
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.row == 0 {
            return AuthorHeroCell(title: "WeansHHN", subtitle: "Tác giả & nhà phát triển • Website", showDisclosure: true)
        }

        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Theme.surface
        let sel = UIView()
        sel.backgroundColor = Theme.surfaceElevated
        cell.selectedBackgroundView = sel
        cell.textLabel?.font = .systemFont(ofSize: 15.5, weight: .semibold)
        cell.textLabel?.textColor = Theme.textPrimary
        cell.detailTextLabel?.font = .systemFont(ofSize: 12.5)
        cell.detailTextLabel?.textColor = Theme.textSecondary

        if indexPath.row == 1 {
            cell.imageView?.image = Theme.icon(systemName: "paperplane.fill", size: 18, weight: .semibold)
            cell.imageView?.tintColor = Theme.badgeBlue
            cell.textLabel?.text = "Kênh Telegram"
            cell.detailTextLabel?.text = "t.me/hhn_ios"
            cell.accessoryType = .disclosureIndicator
        } else if indexPath.row == 2 {
            cell.imageView?.image = Theme.icon(systemName: "message.fill", size: 18, weight: .semibold)
            cell.imageView?.tintColor = Theme.badgeGreen
            cell.textLabel?.text = "Nhắn tin trên Telegram"
            cell.detailTextLabel?.text = "Liên hệ trực tiếp"
            cell.accessoryType = .disclosureIndicator
        } else {
            cell.imageView?.image = Theme.icon(systemName: "bolt.shield.fill", size: 18, weight: .semibold)
            cell.imageView?.tintColor = Theme.badgeGreen
            cell.textLabel?.text = "Kiến trúc"
            cell.detailTextLabel?.text = "Swift UIKit • Direct InnerTube • SponsorBlock"
            cell.selectionStyle = .none
        }

        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        Theme.lightHaptic()
        let urlString: String?
        switch indexPath.row {
        case 0: urlString = "https://hhnios.io.vn"
        case 1: urlString = "https://t.me/hhn_ios"
        case 2: urlString = "https://t.me/vaicaunoicokhiennguoithay_doi"
        default: urlString = nil
        }
        if let raw = urlString, let url = URL(string: raw) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}
