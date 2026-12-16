import UIKit

final class TopicPickerViewController: UIViewController {
    var onSaved: (() -> Void)?

    private var selected: Set<String> = []
    private var topicButtons: [UIButton] = []
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Sở thích cá nhân"
        view.backgroundColor = Theme.background
        selected = Set(LibraryStore.shared.settings.favoriteTopics)

        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "Đóng", style: .plain, target: self, action: #selector(closeTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Lưu", style: .done, target: self, action: #selector(saveTapped))

        setupLayout()
        updateButtonStyles()
    }

    private func setupLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        stackView.spacing = 12
        scrollView.addSubview(stackView)

        let subtitle = UILabel()
        subtitle.text = "Chọn các chủ đề bạn thích. Tab Khám phá và Shorts sẽ tự động ưu tiên nội dung phù hợp với bạn."
        subtitle.font = .systemFont(ofSize: 14)
        subtitle.textColor = Theme.textSecondary
        subtitle.numberOfLines = 0
        stackView.addArrangedSubview(subtitle)

        // Two-column grid of rounded topic pills (clean and works on iOS 12+ without CompositionalLayout).
        let topics = AppSettings.allTopics
        var i = 0
        while i < topics.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 10
            row.distribution = .fillEqually

            let first = makeTopicButton(title: topics[i], index: i)
            row.addArrangedSubview(first)

            if i + 1 < topics.count {
                let second = makeTopicButton(title: topics[i + 1], index: i + 1)
                row.addArrangedSubview(second)
            } else {
                row.addArrangedSubview(UIView())
            }

            stackView.addArrangedSubview(row)
            row.heightAnchor.constraint(equalToConstant: 48).isActive = true
            i += 2
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 18),
            stackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            stackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -16),
            stackView.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -32)
        ])
    }

    private func makeTopicButton(title: String, index: Int) -> UIButton {
        let btn = UIButton(type: .system)
        btn.tag = index
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        btn.layer.cornerRadius = 14
        btn.layer.borderWidth = 1
        btn.clipsToBounds = true
        btn.addTarget(self, action: #selector(topicTapped(_:)), for: .touchUpInside)
        topicButtons.append(btn)
        return btn
    }

    private func updateButtonStyles() {
        let topics = AppSettings.allTopics
        for (idx, btn) in topicButtons.enumerated() {
            let active = selected.contains(topics[idx])
            btn.backgroundColor = active ? Theme.accentSoft : Theme.surface
            btn.setTitleColor(active ? Theme.accent : Theme.textPrimary, for: .normal)
            btn.layer.borderColor = (active ? Theme.accent : Theme.hairlineWhite).cgColor
        }
    }

    @objc private func topicTapped(_ sender: UIButton) {
        Theme.selectionHaptic()
        let topic = AppSettings.allTopics[sender.tag]
        if selected.contains(topic) {
            if selected.count > 1 {
                selected.remove(topic)
            }
        } else {
            selected.insert(topic)
        }
        UIView.animate(withDuration: 0.16) {
            self.updateButtonStyles()
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    @objc private func saveTapped() {
        Theme.lightHaptic()
        var s = LibraryStore.shared.settings
        s.favoriteTopics = AppSettings.allTopics.filter { selected.contains($0) }
        LibraryStore.shared.settings = s
        dismiss(animated: true) { [weak self] in
            self?.onSaved?()
        }
    }
}
