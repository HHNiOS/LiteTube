import Foundation

enum YouTubeClientError: LocalizedError {
    case invalidURL
    case allInstancesFailed(String)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Đường dẫn API không hợp lệ."
        case .allInstancesFailed(let detail):
            return "Không kết nối được server Invidious. Thử đổi instance trong Cài đặt. (\(detail))"
        case .decodingFailed:
            return "Dữ liệu trả về không đúng định dạng."
        }
    }
}

final class YouTubeClient {
    static let shared = YouTubeClient()

    private let session: URLSession
    private let decoder = JSONDecoder()
    private var discoveredInstances: [String] = []
    private var lastDiscoveryTime: Date?

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 20
        config.httpAdditionalHeaders = [
            "User-Agent": "LiteTube-iOS/1.0"
        ]
        session = URLSession(configuration: config)
    }

    private func candidateInstances() -> [String] {
        let primary = normalizedBaseURL(LibraryStore.shared.settings.instanceURL)
        var list = [primary]
        for fallback in AppSettings.defaultInstances + discoveredInstances {
            let norm = normalizedBaseURL(fallback)
            if !list.contains(norm) {
                list.append(norm)
            }
        }
        return list
    }

    private func normalizedBaseURL(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") {
            trimmed = "https://" + trimmed
        }
        return trimmed
    }

    private func discoverLiveInstances(completion: @escaping ([String]) -> Void) {
        if let last = lastDiscoveryTime, Date().timeIntervalSince(last) < 120, !discoveredInstances.isEmpty {
            completion(discoveredInstances)
            return
        }
        guard let url = URL(string: "https://api.invidious.io/instances.json?sort_by=health") else {
            completion([])
            return
        }
        session.dataTask(with: url) { [weak self] data, response, _ in
            guard let self = self,
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let data = data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else {
                completion([])
                return
            }

            var found: [String] = []
            for entry in root {
                guard entry.count >= 2,
                      let info = entry[1] as? [String: Any],
                      let type = info["type"] as? String, type == "https",
                      let api = info["api"] as? Bool, api == true,
                      let uri = info["uri"] as? String, !uri.isEmpty else {
                    continue
                }
                found.append(self.normalizedBaseURL(uri))
            }

            self.discoveredInstances = found
            self.lastDiscoveryTime = Date()
            completion(found)
        }.resume()
    }

    private func requestWithFailover<T: Decodable>(
        pathAndQuery: String,
        as type: T.Type,
        completion: @escaping (Result<T, Error>) -> Void
    ) {
        let instances = candidateInstances()
        tryNext(
            instances: instances,
            index: 0,
            didDiscover: false,
            pathAndQuery: pathAndQuery,
            as: type,
            lastError: "no response",
            completion: completion
        )
    }

    private func tryNext<T: Decodable>(
        instances: [String],
        index: Int,
        didDiscover: Bool,
        pathAndQuery: String,
        as type: T.Type,
        lastError: String,
        completion: @escaping (Result<T, Error>) -> Void
    ) {
        guard index < instances.count else {
            if !didDiscover {
                discoverLiveInstances { [weak self] live in
                    guard let self = self else { return }
                    let existing = Set(instances)
                    let extras = live.filter { !existing.contains($0) }
                    if extras.isEmpty {
                        DispatchQueue.main.async {
                            completion(.failure(YouTubeClientError.allInstancesFailed(lastError)))
                        }
                    } else {
                        self.tryNext(
                            instances: instances + extras,
                            index: instances.count,
                            didDiscover: true,
                            pathAndQuery: pathAndQuery,
                            as: type,
                            lastError: lastError,
                            completion: completion
                        )
                    }
                }
                return
            }
            DispatchQueue.main.async {
                completion(.failure(YouTubeClientError.allInstancesFailed(lastError)))
            }
            return
        }

        let base = instances[index]
        guard let url = URL(string: base + pathAndQuery) else {
            tryNext(instances: instances, index: index + 1, didDiscover: didDiscover, pathAndQuery: pathAndQuery, as: type, lastError: "invalid URL", completion: completion)
            return
        }

        session.dataTask(with: url) { [weak self] data, response, error in
            guard let self = self else { return }

            if let error = error {
                self.tryNext(instances: instances, index: index + 1, didDiscover: didDiscover, pathAndQuery: pathAndQuery, as: type, lastError: error.localizedDescription, completion: completion)
                return
            }

            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                self.tryNext(instances: instances, index: index + 1, didDiscover: didDiscover, pathAndQuery: pathAndQuery, as: type, lastError: "HTTP \(http.statusCode)", completion: completion)
                return
            }

            guard let data = data,
                  let decoded = try? self.decoder.decode(type, from: data) else {
                self.tryNext(instances: instances, index: index + 1, didDiscover: didDiscover, pathAndQuery: pathAndQuery, as: type, lastError: "decode error", completion: completion)
                return
            }

            // Persist working fallback instance if the primary one failed.
            if index > 0 {
                var updated = LibraryStore.shared.settings
                updated.instanceURL = base
                LibraryStore.shared.settings = updated
            }

            DispatchQueue.main.async {
                completion(.success(decoded))
            }
        }.resume()
    }

    // MARK: - Public API (Direct InnerTube on-device primary, Invidious automatic fallback)

    func fetchTrending(region: String, type: String? = nil, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        if LibraryStore.shared.settings.useDirectInnerTube && type == "Gaming" {
            InnerTubeClient.shared.fetchTrendingGaming(region: region) { [weak self] result in
                switch result {
                case .success(let items) where !items.isEmpty:
                    completion(.success(items))
                default:
                    self?.fetchTrendingInvidious(region: region, type: type, completion: completion)
                }
            }
            return
        }
        fetchTrendingInvidious(region: region, type: type, completion: completion)
    }

    private func fetchTrendingInvidious(region: String, type: String? = nil, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        let safeRegion = region.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "VN"
        var path = "/api/v1/trending?region=\(safeRegion)"
        if let type = type, !type.isEmpty,
           let safeType = type.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            path += "&type=\(safeType)"
        }
        requestWithFailover(pathAndQuery: path, as: [VideoSummary].self, completion: completion)
    }

    func search(query: String, page: Int = 1, sortBy: String? = nil, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        if LibraryStore.shared.settings.useDirectInnerTube && page == 1 {
            let region = LibraryStore.shared.settings.region
            InnerTubeClient.shared.search(query: query, region: region) { [weak self] result in
                switch result {
                case .success(let items) where !items.isEmpty:
                    completion(.success(items))
                default:
                    self?.searchInvidious(query: query, page: page, sortBy: sortBy, completion: completion)
                }
            }
            return
        }
        searchInvidious(query: query, page: page, sortBy: sortBy, completion: completion)
    }

    private func searchInvidious(query: String, page: Int = 1, sortBy: String? = nil, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            completion(.failure(YouTubeClientError.invalidURL))
            return
        }
        var path = "/api/v1/search?q=\(encoded)&type=video&page=\(page)"
        if let sortBy = sortBy, !sortBy.isEmpty {
            path += "&sort_by=\(sortBy)"
        }
        requestWithFailover(pathAndQuery: path, as: [VideoSummary].self, completion: completion)
    }

    func fetchChannel(authorId: String, completion: @escaping (Result<ChannelDetail, Error>) -> Void) {
        if LibraryStore.shared.settings.useDirectInnerTube {
            let region = LibraryStore.shared.settings.region
            InnerTubeClient.shared.fetchChannel(authorId: authorId, region: region) { [weak self] result in
                switch result {
                case .success(let detail):
                    completion(.success(detail))
                case .failure:
                    self?.fetchChannelInvidious(authorId: authorId, completion: completion)
                }
            }
            return
        }
        fetchChannelInvidious(authorId: authorId, completion: completion)
    }

    private func fetchChannelInvidious(authorId: String, completion: @escaping (Result<ChannelDetail, Error>) -> Void) {
        guard let encoded = authorId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            completion(.failure(YouTubeClientError.invalidURL))
            return
        }
        requestWithFailover(pathAndQuery: "/api/v1/channels/\(encoded)", as: ChannelDetail.self, completion: completion)
    }

    func fetchChannelVideos(authorId: String, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        if LibraryStore.shared.settings.useDirectInnerTube {
            let region = LibraryStore.shared.settings.region
            InnerTubeClient.shared.fetchChannel(authorId: authorId, region: region) { [weak self] result in
                switch result {
                case .success(let detail) where !(detail.latestVideos ?? []).isEmpty:
                    completion(.success(detail.latestVideos ?? []))
                default:
                    self?.fetchChannelVideosInvidious(authorId: authorId, completion: completion)
                }
            }
            return
        }
        fetchChannelVideosInvidious(authorId: authorId, completion: completion)
    }

    private func fetchChannelVideosInvidious(authorId: String, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        struct ChannelResponse: Codable {
            let videos: [VideoSummary]?
            let latestVideos: [VideoSummary]?
        }
        guard let encoded = authorId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            completion(.failure(YouTubeClientError.invalidURL))
            return
        }
        requestWithFailover(pathAndQuery: "/api/v1/channels/\(encoded)/videos", as: ChannelResponse.self) { result in
            switch result {
            case .success(let response):
                let items = response.videos ?? response.latestVideos ?? []
                completion(.success(items))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func fetchVideo(id: String, completion: @escaping (Result<VideoDetail, Error>) -> Void) {
        if LibraryStore.shared.settings.useDirectInnerTube {
            let region = LibraryStore.shared.settings.region
            InnerTubeClient.shared.fetchVideoDetail(id: id, region: region) { [weak self] result in
                switch result {
                case .success(let detail):
                    completion(.success(detail))
                case .failure:
                    self?.fetchVideoInvidious(id: id, completion: completion)
                }
            }
            return
        }
        fetchVideoInvidious(id: id, completion: completion)
    }

    private func fetchVideoInvidious(id: String, completion: @escaping (Result<VideoDetail, Error>) -> Void) {
        guard let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            completion(.failure(YouTubeClientError.invalidURL))
            return
        }
        requestWithFailover(pathAndQuery: "/api/v1/videos/\(encoded)?local=true", as: VideoDetail.self, completion: completion)
    }

    func fetchSponsorSegments(videoId: String, completion: @escaping ([SponsorSegment]) -> Void) {
        guard LibraryStore.shared.settings.sponsorBlockEnabled,
              let encoded = videoId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://sponsor.ajay.app/api/skipSegments?videoID=\(encoded)&categories=%5B%22sponsor%22,%22selfpromo%22,%22intro%22,%22outro%22%5D") else {
            completion([])
            return
        }

        session.dataTask(with: url) { [weak self] data, response, _ in
            guard let self = self,
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let data = data,
                  let segments = try? self.decoder.decode([SponsorSegment].self, from: data) else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            DispatchQueue.main.async { completion(segments) }
        }.resume()
    }
}
