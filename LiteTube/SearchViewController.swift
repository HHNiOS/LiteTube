import UIKit

final class SearchViewController: UIViewController {
    private let searchController = UISearchController(searchResultsController: nil)
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private let footerSpinner = UIActivityIndicatorView(style: .white)
    private let messageLabel = UILabel()

    private var results: [VideoSummary] = []
    private var recentSearches: [String] = []
    private var showingResults = false
    private var currentQuery = ""
    private var currentPage = 1
    private var isLoadingMore = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Tìm kiếm"
        view.backgroundColor = Theme.background
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always

        setupSearchController()
        setupTableView()
        setupStatusViews()
        recentSearches = LibraryStore.shared.recentSearches
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        recentSearches = LibraryStore.shared.recentSearches
        if !showingResults {
            tableView.reloadData()
        }
    }

    private func setupSearchController() {
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.hidesNavigationBarDuringPresentation = false
        searchController.searchBar.placeholder = "Tìm video, nhạc, kênh..."
        searchController.searchBar.barStyle = .black
        searchController.searchBar.tintColor = Theme.accent
        searchController.searchBar.delegate = self

        if #available(iOS 13.0, *) {
            searchController.searchBar.searchTextField.textColor = Theme.textPrimary
            searchController.searchBar.searchTextField.backgroundColor = Theme.surfaceElevated
        } else if let textField = searchController.searchBar.value(forKey: "searchField") as? UITextField {
            textField.textColor = Theme.textPrimary
            textField.backgroundColor = Theme.surfaceElevated
        }

        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    private func setupTableView() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.keyboardDismissMode = .onDrag
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 108
        tableView.tableFooterView = UIView()
        tableView.register(VideoCell.self, forCellReuseIdentifier: VideoCell.reuseId)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "RecentCell")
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

    private func setupStatusViews() {
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        spinner.color = Theme.accent

        footerSpinner.color = Theme.accent
        footerSpinner.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 52)
        footerSpinner.hidesWhenStopped = true

        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.textColor = Theme.textSecondary
        messageLabel.font = .systemFont(ofSize: 14.5)
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.isHidden = true

        view.addSubview(spinner)
        view.addSubview(messageLabel)

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            messageLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func runSearch(query: String, page: Int) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if page == 1 {
            currentQuery = trimmed
            currentPage = 1
            results = []
            showingResults = true
            tableView.separatorStyle = .none
            tableView.reloadData()
            spinner.startAnimating()
            messageLabel.isHidden = true
            LibraryStore.shared.addRecentSearch(trimmed)
            recentSearches = LibraryStore.shared.recentSearches
        } else {
            isLoadingMore = true
            tableView.tableFooterView = footerSpinner
            footerSpinner.startAnimating()
        }

        YouTubeClient.shared.search(query: trimmed, page: page) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            self.footerSpinner.stopAnimating()
            self.tableView.tableFooterView = UIView()
            self.isLoadingMore = false

            switch result {
            case .success(let items):
                let filtered = items.filter { ($0.type ?? "video") == "video" && !$0.videoId.isEmpty }
                if page == 1 {
                    self.results = filtered
                } else {
                    let existing = Set(self.results.map { $0.videoId })
                    self.results.append(contentsOf: filtered.filter { !existing.contains($0.videoId) })
                }
                self.tableView.reloadData()
                self.messageLabel.isHidden = !self.results.isEmpty
                self.messageLabel.text = "Không tìm thấy kết quả cho \"\(trimmed)\"."
            case .failure(let error):
                if page == 1 {
                    self.messageLabel.isHidden = false
                    self.messageLabel.text = error.localizedDescription
                }
            }
        }
    }
}

extension SearchViewController: UISearchBarDelegate {
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        runSearch(query: searchBar.text ?? "", page: 1)
    }

    func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
        showingResults = false
        tableView.separatorStyle = .singleLine
        messageLabel.isHidden = true
        results = []
        tableView.reloadData()
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        if searchText.isEmpty {
            showingResults = false
            tableView.separatorStyle = .singleLine
            messageLabel.isHidden = true
            results = []
            tableView.reloadData()
        }
    }
}

extension SearchViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if !showingResults && !recentSearches.isEmpty {
            return "Tìm kiếm gần đây"
        }
        return nil
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let header = view as? UITableViewHeaderFooterView {
            header.contentView.backgroundColor = Theme.background
            header.textLabel?.textColor = Theme.textSecondary
            header.textLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return showingResults ? results.count : recentSearches.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if showingResults {
            let cell = tableView.dequeueReusableCell(withIdentifier: VideoCell.reuseId, for: indexPath) as! VideoCell
            cell.configure(with: results[indexPath.row])
            return cell
        } else {
            let cell = tableView.dequeueReusableCell(withIdentifier: "RecentCell", for: indexPath)
            cell.backgroundColor = Theme.background
            let sel = UIView()
            sel.backgroundColor = Theme.surface
            cell.selectedBackgroundView = sel
            cell.imageView?.image = Theme.icon(systemName: "clock", size: 15, weight: .regular)
            cell.imageView?.tintColor = Theme.textSecondary
            cell.textLabel?.textColor = Theme.textPrimary
            cell.textLabel?.font = .systemFont(ofSize: 15.5)
            cell.textLabel?.text = recentSearches[indexPath.row]
            cell.accessoryType = .disclosureIndicator
            return cell
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        Theme.lightHaptic()
        if showingResults {
            MiniPlayerManager.shared.present(video: results[indexPath.row])
        } else {
            let query = recentSearches[indexPath.row]
            searchController.searchBar.text = query
            searchController.searchBar.resignFirstResponder()
            runSearch(query: query, page: 1)
        }
    }

    func tableView(_ tableView: UITableView, titleForDeleteConfirmationButtonForRowAt indexPath: IndexPath) -> String? {
        return "Xóa"
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if !showingResults && editingStyle == .delete {
            LibraryStore.shared.removeRecentSearch(at: indexPath.row)
            recentSearches = LibraryStore.shared.recentSearches
            tableView.deleteRows(at: [indexPath], with: .automatic)
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard showingResults, !isLoadingMore, !results.isEmpty else { return }
        let offsetY = scrollView.contentOffset.y
        let contentHeight = scrollView.contentSize.height
        if offsetY > contentHeight - scrollView.frame.height * 1.4 {
            currentPage += 1
            runSearch(query: currentQuery, page: currentPage)
        }
    }
}
