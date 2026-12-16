import UIKit

/// Full-width 16:9 native card for the Home / Trending feed.
final class FeedVideoCell: UITableViewCell {
    static let reuseId = "FeedVideoCell"

    private let thumbnailView = UIImageView()
    private let durationBadge = PaddingLabel()
    private let avatarView = AvatarView(diameter: Theme.isCompactWidth ? 32 : 38)
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private var imageTask: URLSessionDataTask?
    private var currentVideoId: String?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        currentVideoId = nil
        thumbnailView.image = nil
        thumbnailView.alpha = 0
    }

    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        let scale: CGFloat = highlighted ? 0.985 : 1.0
        UIView.animate(withDuration: 0.16, delay: 0, options: [.allowUserInteraction, .curveEaseOut]) {
            self.contentView.transform = CGAffineTransform(scaleX: scale, y: scale)
        }
    }

    private func setupUI() {
        backgroundColor = Theme.background
        selectionStyle = .none

        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.clipsToBounds = true
        thumbnailView.backgroundColor = Theme.surface
        thumbnailView.layer.cornerRadius = 14
        thumbnailView.layer.borderWidth = 0.75
        thumbnailView.layer.borderColor = Theme.hairlineWhite.cgColor
        thumbnailView.alpha = 0

        let thumbContainer = UIView()
        thumbContainer.translatesAutoresizingMaskIntoConstraints = false
        thumbContainer.backgroundColor = Theme.surface
        thumbContainer.layer.cornerRadius = 14
        thumbContainer.clipsToBounds = true
        thumbContainer.addSubview(thumbnailView)

        durationBadge.translatesAutoresizingMaskIntoConstraints = false
        durationBadge.insets = UIEdgeInsets(top: 3, left: 7, bottom: 3, right: 7)
        durationBadge.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
        durationBadge.textColor = .white
        durationBadge.backgroundColor = UIColor(white: 0.0, alpha: 0.78)
        durationBadge.layer.cornerRadius = 6
        durationBadge.clipsToBounds = true

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 15.5, weight: .semibold)
        titleLabel.textColor = Theme.textPrimary
        titleLabel.numberOfLines = 2

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = .systemFont(ofSize: 12.5, weight: .regular)
        subtitleLabel.textColor = Theme.textSecondary
        subtitleLabel.numberOfLines = 1

        contentView.addSubview(thumbContainer)
        thumbContainer.addSubview(durationBadge)
        contentView.addSubview(avatarView)
        contentView.addSubview(titleLabel)
        contentView.addSubview(subtitleLabel)

        let aspect = thumbContainer.heightAnchor.constraint(equalTo: thumbContainer.widthAnchor, multiplier: 9.0 / 16.0)
        aspect.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            thumbContainer.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            thumbContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            thumbContainer.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            aspect,

            thumbnailView.topAnchor.constraint(equalTo: thumbContainer.topAnchor),
            thumbnailView.bottomAnchor.constraint(equalTo: thumbContainer.bottomAnchor),
            thumbnailView.leadingAnchor.constraint(equalTo: thumbContainer.leadingAnchor),
            thumbnailView.trailingAnchor.constraint(equalTo: thumbContainer.trailingAnchor),

            durationBadge.trailingAnchor.constraint(equalTo: thumbContainer.trailingAnchor, constant: -8),
            durationBadge.bottomAnchor.constraint(equalTo: thumbContainer.bottomAnchor, constant: -8),

            avatarView.topAnchor.constraint(equalTo: thumbContainer.bottomAnchor, constant: 11),
            avatarView.leadingAnchor.constraint(equalTo: thumbContainer.leadingAnchor),

            titleLabel.topAnchor.constraint(equalTo: thumbContainer.bottomAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 11),
            titleLabel.trailingAnchor.constraint(equalTo: thumbContainer.trailingAnchor),

            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 3),
            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14)
        ])
    }

    func configure(with video: VideoSummary) {
        currentVideoId = video.videoId
        titleLabel.text = video.title
        subtitleLabel.text = video.subtitleText
        avatarView.configure(name: video.author, imageURL: video.bestAuthorAvatarURL)

        let dur = Formatters.duration(video.lengthSeconds)
        durationBadge.text = dur
        durationBadge.backgroundColor = (dur == "LIVE") ? Theme.accent : UIColor(white: 0.0, alpha: 0.78)

        if let url = video.bestThumbnailURL {
            imageTask = ImageLoader.shared.load(url) { [weak self] image in
                guard let self = self, self.currentVideoId == video.videoId else { return }
                self.thumbnailView.image = image
                UIView.animate(withDuration: 0.22) {
                    self.thumbnailView.alpha = image == nil ? 0 : 1
                }
            }
        }
    }
}

/// Compact horizontal row for Search, Related Videos, History, Favorites, and Channels.
final class VideoCell: UITableViewCell {
    static let reuseId = "VideoCell"

    private let thumbContainer = UIView()
    private let thumbnailView = UIImageView()
    private let durationBadge = PaddingLabel()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private var imageTask: URLSessionDataTask?
    private var currentVideoId: String?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        imageTask = nil
        currentVideoId = nil
        thumbnailView.image = nil
        thumbnailView.alpha = 0
    }

    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        UIView.animate(withDuration: 0.14) {
            self.contentView.backgroundColor = highlighted ? Theme.surface : .clear
        }
    }

    private func setupUI() {
        backgroundColor = Theme.background
        selectionStyle = .none

        thumbContainer.translatesAutoresizingMaskIntoConstraints = false
        thumbContainer.backgroundColor = Theme.surface
        thumbContainer.layer.cornerRadius = 10
        thumbContainer.layer.borderWidth = 0.75
        thumbContainer.layer.borderColor = Theme.hairlineWhite.cgColor
        thumbContainer.clipsToBounds = true

        thumbnailView.translatesAutoresizingMaskIntoConstraints = false
        thumbnailView.contentMode = .scaleAspectFill
        thumbnailView.clipsToBounds = true
        thumbnailView.alpha = 0

        durationBadge.translatesAutoresizingMaskIntoConstraints = false
        durationBadge.insets = UIEdgeInsets(top: 2, left: 5, bottom: 2, right: 5)
        durationBadge.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
        durationBadge.textColor = .white
        durationBadge.backgroundColor = UIColor(white: 0.0, alpha: 0.8)
        durationBadge.layer.cornerRadius = 5
        durationBadge.clipsToBounds = true

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: Theme.isCompactWidth ? 13.5 : 14.5, weight: .semibold)
        titleLabel.textColor = Theme.textPrimary
        titleLabel.numberOfLines = 2

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.font = .systemFont(ofSize: Theme.isCompactWidth ? 11 : 12, weight: .regular)
        subtitleLabel.textColor = Theme.textSecondary
        subtitleLabel.numberOfLines = 2

        contentView.addSubview(thumbContainer)
        thumbContainer.addSubview(thumbnailView)
        thumbContainer.addSubview(durationBadge)
        contentView.addSubview(titleLabel)
        contentView.addSubview(subtitleLabel)

        let thumbW: CGFloat = Theme.isCompactWidth ? 120 : 152
        let thumbH: CGFloat = Theme.isCompactWidth ? 68 : 86
        let sidePad: CGFloat = Theme.isCompactWidth ? 10 : 14

        NSLayoutConstraint.activate([
            thumbContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: sidePad),
            thumbContainer.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            thumbContainer.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8),
            thumbContainer.widthAnchor.constraint(equalToConstant: thumbW),
            thumbContainer.heightAnchor.constraint(equalToConstant: thumbH),

            thumbnailView.topAnchor.constraint(equalTo: thumbContainer.topAnchor),
            thumbnailView.bottomAnchor.constraint(equalTo: thumbContainer.bottomAnchor),
            thumbnailView.leadingAnchor.constraint(equalTo: thumbContainer.leadingAnchor),
            thumbnailView.trailingAnchor.constraint(equalTo: thumbContainer.trailingAnchor),

            durationBadge.trailingAnchor.constraint(equalTo: thumbContainer.trailingAnchor, constant: -5),
            durationBadge.bottomAnchor.constraint(equalTo: thumbContainer.bottomAnchor, constant: -5),

            titleLabel.leadingAnchor.constraint(equalTo: thumbContainer.trailingAnchor, constant: 10),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -sidePad),
            titleLabel.topAnchor.constraint(equalTo: thumbContainer.topAnchor, constant: 1),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -8)
        ])
    }

    func configure(with video: VideoSummary) {
        currentVideoId = video.videoId
        titleLabel.text = video.title
        subtitleLabel.text = video.subtitleText

        let dur = Formatters.duration(video.lengthSeconds)
        durationBadge.text = dur
        durationBadge.backgroundColor = (dur == "LIVE") ? Theme.accent : UIColor(white: 0.0, alpha: 0.8)

        if let url = video.bestThumbnailURL {
            imageTask = ImageLoader.shared.load(url) { [weak self] image in
                guard let self = self, self.currentVideoId == video.videoId else { return }
                self.thumbnailView.image = image
                UIView.animate(withDuration: 0.2) {
                    self.thumbnailView.alpha = image == nil ? 0 : 1
                }
            }
        }
    }
}
