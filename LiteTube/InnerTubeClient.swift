import Foundation

/// Direct YouTube InnerTube client running straight from the user's iPhone (no external proxy server required).
final class InnerTubeClient {
    static let shared = InnerTubeClient()

    private let session: URLSession
    private let clientVersion = "2.20241120.01.00"
    private let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36"

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 18
        config.httpAdditionalHeaders = [
            "User-Agent": userAgent,
            "Content-Type": "application/json",
            "Origin": "https://www.youtube.com",
            "Referer": "https://www.youtube.com/"
        ]
        session = URLSession(configuration: config)
    }

    private func contextDict(region: String) -> [String: Any] {
        return [
            "client": [
                "clientName": "WEB",
                "clientVersion": clientVersion,
                "hl": "vi",
                "gl": region.isEmpty ? "VN" : region
            ]
        ]
    }

    private func post(endpoint: String, body: [String: Any], completion: @escaping (Result<[String: Any], Error>) -> Void) {
        guard let url = URL(string: "https://www.youtube.com/youtubei/v1/\(endpoint)?prettyPrint=false") else {
            completion(.failure(YouTubeClientError.invalidURL))
            return
        }
        guard let data = try? JSONSerialization.data(withJSONObject: body) else {
            completion(.failure(YouTubeClientError.decodingFailed))
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = data

        session.dataTask(with: req) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                completion(.failure(YouTubeClientError.allInstancesFailed("InnerTube HTTP \(http.statusCode)")))
                return
            }
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                completion(.failure(YouTubeClientError.decodingFailed))
                return
            }
            completion(.success(json))
        }.resume()
    }

    // MARK: - Public Endpoints

    func search(query: String, region: String, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        let body: [String: Any] = [
            "context": contextDict(region: region),
            "query": query,
            "params": "EgIQAQ%3D%3D"
        ]
        post(endpoint: "search", body: body) { result in
            switch result {
            case .success(let json):
                var items: [VideoSummary] = []
                for dict in self.findAll(in: json, key: "videoRenderer") {
                    if let video = self.parseVideoRenderer(dict) {
                        items.append(video)
                    }
                }
                if items.isEmpty {
                    for dict in self.findAll(in: json, key: "lockupViewModel") {
                        if let video = self.parseLockup(dict, fallbackAuthor: nil, fallbackAuthorId: nil) {
                            items.append(video)
                        }
                    }
                }
                DispatchQueue.main.async {
                    if items.isEmpty {
                        completion(.failure(YouTubeClientError.decodingFailed))
                    } else {
                        completion(.success(items))
                    }
                }
            case .failure(let error):
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func fetchTrendingGaming(region: String, completion: @escaping (Result<[VideoSummary], Error>) -> Void) {
        let body: [String: Any] = [
            "context": contextDict(region: region),
            "browseId": "FEtrending",
            "params": "4gIcGhpnYW1pbmdfY29ycHVzX21vc3RfcG9wdWxhcg"
        ]
        post(endpoint: "browse", body: body) { result in
            switch result {
            case .success(let json):
                var items: [VideoSummary] = []
                for dict in self.findAll(in: json, key: "videoRenderer") {
                    if let video = self.parseVideoRenderer(dict) {
                        items.append(video)
                    }
                }
                DispatchQueue.main.async {
                    if items.isEmpty {
                        completion(.failure(YouTubeClientError.decodingFailed))
                    } else {
                        completion(.success(items))
                    }
                }
            case .failure(let error):
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func fetchVideoDetail(id: String, region: String, completion: @escaping (Result<VideoDetail, Error>) -> Void) {
        let body: [String: Any] = [
            "context": contextDict(region: region),
            "videoId": id
        ]
        post(endpoint: "next", body: body) { result in
            switch result {
            case .success(let json):
                let primary = self.findAll(in: json, key: "videoPrimaryInfoRenderer").first
                let secondary = self.findAll(in: json, key: "videoSecondaryInfoRenderer").first

                let title = self.extractText(primary?["title"]) ?? ""
                let viewText = self.extractText((primary?["viewCount"] as? [String: Any])?["videoViewCountRenderer"] as? [String: Any], subkey: "viewCount")
                let dateText = self.extractText(primary?["dateText"])

                let owner = (secondary?["owner"] as? [String: Any])?["videoOwnerRenderer"] as? [String: Any]
                let author = self.extractText(owner?["title"])
                let authorId = (((owner?["navigationEndpoint"] as? [String: Any])?["browseEndpoint"] as? [String: Any])?["browseId"] as? String)
                let authorThumbs = self.parseAuthorThumbnails((owner?["thumbnail"] as? [String: Any])?["thumbnails"])
                let desc = ((secondary?["attributedDescription"] as? [String: Any])?["content"] as? String)
                    ?? self.extractText(secondary?["description"])

                var related: [VideoSummary] = []
                for dict in self.findAll(in: json, key: "lockupViewModel") {
                    if let v = self.parseLockup(dict, fallbackAuthor: nil, fallbackAuthorId: nil) {
                        related.append(v)
                    }
                }
                if related.isEmpty {
                    for dict in self.findAll(in: json, key: "compactVideoRenderer") {
                        if let v = self.parseVideoRenderer(dict) {
                            related.append(v)
                        }
                    }
                }

                let detail = VideoDetail(
                    videoId: id,
                    title: title,
                    author: author,
                    authorId: authorId,
                    authorThumbnails: authorThumbs,
                    viewCount: self.parseViewNumber(viewText),
                    publishedText: dateText,
                    lengthSeconds: nil,
                    description: desc,
                    hlsUrl: nil,
                    liveNow: nil,
                    formatStreams: nil,
                    adaptiveFormats: nil,
                    recommendedVideos: related,
                    videoThumbnails: nil
                )
                DispatchQueue.main.async {
                    if title.isEmpty && related.isEmpty {
                        completion(.failure(YouTubeClientError.decodingFailed))
                    } else {
                        completion(.success(detail))
                    }
                }
            case .failure(let error):
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    func fetchChannel(authorId: String, region: String, completion: @escaping (Result<ChannelDetail, Error>) -> Void) {
        let body: [String: Any] = [
            "context": contextDict(region: region),
            "browseId": authorId,
            "params": "EgZ2aWRlb3PyBgQKAjoA"
        ]
        post(endpoint: "browse", body: body) { result in
            switch result {
            case .success(let json):
                let pageHeader = self.findAll(in: json, key: "pageHeaderRenderer").first
                let title = (pageHeader?["pageTitle"] as? String)
                    ?? self.extractText(self.findAll(in: json, key: "c4TabbedHeaderRenderer").first?["title"])

                var avatarThumbs: [AuthorThumbnail] = []
                if let header = pageHeader,
                   let av = self.findAll(in: header, key: "avatarViewModel").first,
                   let sources = (av["image"] as? [String: Any])?["sources"] as? [[String: Any]] {
                    avatarThumbs = self.parseAuthorThumbnails(sources) ?? []
                }

                var subText: String?
                if let header = pageHeader {
                    for row in self.findAll(in: header, key: "metadataRows") {
                        // handled below via direct string scan
                        _ = row
                    }
                    if let meta = self.findAll(in: header, key: "contentMetadataViewModel").first,
                       let rows = meta["metadataRows"] as? [[String: Any]] {
                        for r in rows {
                            if let parts = r["metadataParts"] as? [[String: Any]] {
                                for p in parts {
                                    if let txt = (p["text"] as? [String: Any])?["content"] as? String,
                                       txt.lowercased().contains("đăng ký") || txt.lowercased().contains("subscriber") {
                                        subText = txt
                                    }
                                }
                            }
                        }
                    }
                }

                var videos: [VideoSummary] = []
                for dict in self.findAll(in: json, key: "lockupViewModel") {
                    if let v = self.parseLockup(dict, fallbackAuthor: title, fallbackAuthorId: authorId) {
                        videos.append(v)
                    }
                }
                if videos.isEmpty {
                    for dict in self.findAll(in: json, key: "videoRenderer") {
                        if let v = self.parseVideoRenderer(dict, fallbackAuthor: title, fallbackAuthorId: authorId) {
                            videos.append(v)
                        }
                    }
                }

                let detail = ChannelDetail(
                    author: title,
                    authorId: authorId,
                    authorThumbnails: avatarThumbs,
                    subCount: self.parseSubNumber(subText),
                    authorVerified: nil,
                    description: nil,
                    latestVideos: videos
                )
                DispatchQueue.main.async {
                    if videos.isEmpty && title == nil {
                        completion(.failure(YouTubeClientError.decodingFailed))
                    } else {
                        completion(.success(detail))
                    }
                }
            case .failure(let error):
                DispatchQueue.main.async { completion(.failure(error)) }
            }
        }
    }

    // MARK: - JSON Traversal & Parsers

    private func findAll(in node: Any, key: String) -> [[String: Any]] {
        var results: [[String: Any]] = []
        if let dict = node as? [String: Any] {
            if let match = dict[key] as? [String: Any] {
                results.append(match)
            }
            for value in dict.values {
                results.append(contentsOf: findAll(in: value, key: key))
            }
        } else if let arr = node as? [Any] {
            for value in arr {
                results.append(contentsOf: findAll(in: value, key: key))
            }
        }
        return results
    }

    private func parseVideoRenderer(_ dict: [String: Any], fallbackAuthor: String? = nil, fallbackAuthorId: String? = nil) -> VideoSummary? {
        guard let vid = dict["videoId"] as? String, !vid.isEmpty else { return nil }
        let title = extractText(dict["title"]) ?? ""
        guard !title.isEmpty else { return nil }

        let ownerDict = dict["ownerText"] ?? dict["shortBylineText"] ?? dict["longBylineText"]
        let author = extractText(ownerDict) ?? fallbackAuthor
        var authorId = fallbackAuthorId
        if let runs = (ownerDict as? [String: Any])?["runs"] as? [[String: Any]],
           let id = ((runs.first?["navigationEndpoint"] as? [String: Any])?["browseEndpoint"] as? [String: Any])?["browseId"] as? String {
            authorId = id
        }

        let thumbs = parseVideoThumbnails((dict["thumbnail"] as? [String: Any])?["thumbnails"])
        var authorThumbs: [AuthorThumbnail]?
        if let chanThumb = ((dict["channelThumbnailSupportedRenderers"] as? [String: Any])?["channelThumbnailWithLinkRenderer"] as? [String: Any])?["thumbnail"] as? [String: Any] {
            authorThumbs = parseAuthorThumbnails(chanThumb["thumbnails"])
        } else if let sources = ((((dict["avatar"] as? [String: Any])?["decoratedAvatarViewModel"] as? [String: Any])?["avatar"] as? [String: Any])?["avatarViewModel"] as? [String: Any])?["image"] as? [String: Any] {
            authorThumbs = parseAuthorThumbnails(sources["sources"])
        }

        let lenText = extractText(dict["lengthText"])
        let lengthSec = parseDurationSeconds(lenText)
        let viewText = extractText(dict["shortViewCountText"]) ?? extractText(dict["viewCountText"])
        let pubText = extractText(dict["publishedTimeText"])

        return VideoSummary(
            type: "video",
            videoId: vid,
            title: title,
            author: author,
            authorId: authorId,
            authorThumbnails: authorThumbs,
            viewCount: nil,
            viewCountText: viewText,
            publishedText: pubText,
            lengthSeconds: lengthSec,
            videoThumbnails: thumbs
        )
    }

    private func parseLockup(_ dict: [String: Any], fallbackAuthor: String?, fallbackAuthorId: String?) -> VideoSummary? {
        if let ctype = dict["contentType"] as? String, ctype != "LOCKUP_CONTENT_TYPE_VIDEO" {
            return nil
        }
        guard let vid = dict["contentId"] as? String, !vid.isEmpty else { return nil }
        let metaRoot = (dict["metadata"] as? [String: Any])?["lockupMetadataViewModel"] as? [String: Any]
        guard let title = (metaRoot?["title"] as? [String: Any])?["content"] as? String, !title.isEmpty else {
            return nil
        }

        let imgView = (dict["contentImage"] as? [String: Any])?["thumbnailViewModel"] as? [String: Any]
        let thumbs = parseVideoThumbnails((imgView?["image"] as? [String: Any])?["sources"])

        var durationText: String?
        if let overlays = imgView?["overlays"] as? [[String: Any]] {
            for ov in overlays {
                if let badges = (ov["thumbnailBottomOverlayViewModel"] as? [String: Any])?["badges"] as? [[String: Any]] {
                    for b in badges {
                        if let t = (b["thumbnailBadgeViewModel"] as? [String: Any])?["text"] as? String, t.contains(":") {
                            durationText = t
                            break
                        }
                    }
                }
            }
        }

        var authorThumbs: [AuthorThumbnail]?
        if let sources = ((((metaRoot?["image"] as? [String: Any])?["decoratedAvatarViewModel"] as? [String: Any])?["avatar"] as? [String: Any])?["avatarViewModel"] as? [String: Any])?["image"] as? [String: Any] {
            authorThumbs = parseAuthorThumbnails(sources["sources"])
        }

        var partsList: [String] = []
        if let rows = ((metaRoot?["metadata"] as? [String: Any])?["contentMetadataViewModel"] as? [String: Any])?["metadataRows"] as? [[String: Any]] {
            for r in rows {
                if let parts = r["metadataParts"] as? [[String: Any]] {
                    for p in parts {
                        if let txt = (p["text"] as? [String: Any])?["content"] as? String, !txt.isEmpty {
                            partsList.append(txt)
                        }
                    }
                }
            }
        }

        var author = fallbackAuthor
        var viewText: String?
        var pubText: String?
        if fallbackAuthor == nil && partsList.count >= 1 {
            author = partsList[0]
            if partsList.count >= 2 { viewText = partsList[1] }
            if partsList.count >= 3 { pubText = partsList[2] }
        } else {
            if partsList.count >= 1 { viewText = partsList[0] }
            if partsList.count >= 2 { pubText = partsList[1] }
        }

        return VideoSummary(
            type: "video",
            videoId: vid,
            title: title,
            author: author,
            authorId: fallbackAuthorId,
            authorThumbnails: authorThumbs,
            viewCount: nil,
            viewCountText: viewText,
            publishedText: pubText,
            lengthSeconds: parseDurationSeconds(durationText),
            videoThumbnails: thumbs
        )
    }

    private func extractText(_ obj: Any?, subkey: String? = nil) -> String? {
        var target = obj
        if let subkey = subkey, let dict = obj as? [String: Any] {
            target = dict[subkey]
        }
        guard let dict = target as? [String: Any] else { return nil }
        if let simple = dict["simpleText"] as? String {
            return simple
        }
        if let runs = dict["runs"] as? [[String: Any]] {
            return runs.compactMap { $0["text"] as? String }.joined()
        }
        return nil
    }

    private func parseVideoThumbnails(_ raw: Any?) -> [VideoThumbnail]? {
        guard let arr = raw as? [[String: Any]] else { return nil }
        return arr.compactMap { item in
            guard let url = item["url"] as? String else { return nil }
            let w = item["width"] as? Int
            let h = item["height"] as? Int
            let q: String? = (w ?? 0) >= 480 ? "high" : "medium"
            return VideoThumbnail(quality: q, url: url, width: w, height: h)
        }
    }

    private func parseAuthorThumbnails(_ raw: Any?) -> [AuthorThumbnail]? {
        guard let arr = raw as? [[String: Any]] else { return nil }
        return arr.compactMap { item in
            guard let url = item["url"] as? String else { return nil }
            return AuthorThumbnail(url: url, width: item["width"] as? Int, height: item["height"] as? Int)
        }
    }

    private func parseDurationSeconds(_ text: String?) -> Int {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return 0 }
        let parts = text.split(separator: ":").compactMap { Int($0) }
        if parts.count == 2 {
            return parts[0] * 60 + parts[1]
        } else if parts.count == 3 {
            return parts[0] * 3600 + parts[1] * 60 + parts[2]
        }
        return 0
    }

    private func parseViewNumber(_ text: String?) -> Int64? {
        guard let text = text else { return nil }
        let digits = text.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        return Int64(digits)
    }

    private func parseSubNumber(_ text: String?) -> Int64? {
        guard let text = text?.lowercased() else { return nil }
        let cleaned = text.replacingOccurrences(of: ",", with: ".")
        var numStr = ""
        for ch in cleaned {
            if ch.isNumber || ch == "." {
                numStr.append(ch)
            } else if !numStr.isEmpty {
                break
            }
        }
        guard let base = Double(numStr) else { return nil }
        if cleaned.contains("tr") || cleaned.contains("m") {
            return Int64(base * 1_000_000)
        } else if cleaned.contains("n") || cleaned.contains("k") {
            return Int64(base * 1_000)
        }
        return Int64(base)
    }
}
