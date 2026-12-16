import Foundation

struct VideoThumbnail: Codable {
    let quality: String?
    let url: String?
    let width: Int?
    let height: Int?
}

struct AuthorThumbnail: Codable {
    let url: String?
    let width: Int?
    let height: Int?

    var resolvedURL: URL? {
        guard let raw = url, !raw.isEmpty else { return nil }
        return URL(string: raw.hasPrefix("//") ? "https:" + raw : raw)
    }
}

struct ChannelDetail: Codable {
    let author: String?
    let authorId: String?
    let authorThumbnails: [AuthorThumbnail]?
    let subCount: Int64?
    let authorVerified: Bool?
    let description: String?
    let latestVideos: [VideoSummary]?

    var bestAvatarURL: URL? {
        guard let thumbs = authorThumbnails, !thumbs.isEmpty else { return nil }
        let good = thumbs.filter { ($0.width ?? 0) >= 88 }.sorted { ($0.width ?? 0) < ($1.width ?? 0) }
        return (good.first ?? thumbs.last)?.resolvedURL
    }
}

struct VideoSummary: Codable, Equatable {
    let type: String?
    let videoId: String
    let title: String
    let author: String?
    let authorId: String?
    let authorThumbnails: [AuthorThumbnail]?
    let viewCount: Int64?
    let viewCountText: String?
    let publishedText: String?
    let lengthSeconds: Int?
    let videoThumbnails: [VideoThumbnail]?

    var bestAuthorAvatarURL: URL? {
        guard let thumbs = authorThumbnails, !thumbs.isEmpty else { return nil }
        let good = thumbs.filter { ($0.width ?? 0) >= 88 }.sorted { ($0.width ?? 0) < ($1.width ?? 0) }
        return (good.first ?? thumbs.last)?.resolvedURL
    }

    var bestThumbnailURL: URL? {
        if let thumbs = videoThumbnails {
            let preferred = ["high", "sddefault", "medium", "mqdefault", "default"]
            for key in preferred {
                if let match = thumbs.first(where: { $0.quality == key }),
                   let raw = match.url,
                   let url = URL(string: raw.hasPrefix("//") ? "https:" + raw : raw) {
                    return url
                }
            }
            if let first = thumbs.first?.url,
               let url = URL(string: first.hasPrefix("//") ? "https:" + first : first) {
                return url
            }
        }
        return URL(string: "https://i.ytimg.com/vi/\(videoId)/mqdefault.jpg")
    }

    var subtitleText: String {
        var parts: [String] = []
        if let author = author, !author.isEmpty {
            parts.append(author)
        }
        if let vc = viewCount, vc > 0 {
            parts.append(Formatters.views(vc))
        } else if let text = viewCountText, !text.isEmpty {
            parts.append(text)
        }
        if let pub = publishedText, !pub.isEmpty {
            parts.append(pub)
        }
        return parts.joined(separator: " • ")
    }

    static func == (lhs: VideoSummary, rhs: VideoSummary) -> Bool {
        return lhs.videoId == rhs.videoId
    }
}

struct FormatStream: Codable {
    let url: String
    let itag: String?
    let type: String?
    let quality: String?
    let qualityLabel: String?
    let container: String?
}

struct AdaptiveFormat: Codable {
    let url: String?
    let type: String?
    let bitrate: String?
    let container: String?
    let qualityLabel: String?
    let audioQuality: String?
}

struct VideoDetail: Codable {
    let videoId: String
    let title: String
    let author: String?
    let authorId: String?
    let authorThumbnails: [AuthorThumbnail]?
    let viewCount: Int64?
    let publishedText: String?
    let lengthSeconds: Int?
    let description: String?
    let hlsUrl: String?
    let liveNow: Bool?
    let formatStreams: [FormatStream]?
    let adaptiveFormats: [AdaptiveFormat]?
    let recommendedVideos: [VideoSummary]?
    let videoThumbnails: [VideoThumbnail]?

    var bestAuthorAvatarURL: URL? {
        guard let thumbs = authorThumbnails, !thumbs.isEmpty else { return nil }
        let good = thumbs.filter { ($0.width ?? 0) >= 88 }.sorted { ($0.width ?? 0) < ($1.width ?? 0) }
        return (good.first ?? thumbs.last)?.resolvedURL
    }

    var bestThumbnailURL: URL? {
        if let thumbs = videoThumbnails {
            let preferred = ["high", "medium", "sddefault", "default"]
            for key in preferred {
                if let match = thumbs.first(where: { $0.quality == key }),
                   let raw = match.url,
                   let url = URL(string: raw.hasPrefix("//") ? "https:" + raw : raw) {
                    return url
                }
            }
        }
        return URL(string: "https://i.ytimg.com/vi/\(videoId)/hqdefault.jpg")
    }

    func toSummary() -> VideoSummary {
        return VideoSummary(
            type: "video",
            videoId: videoId,
            title: title,
            author: author,
            authorId: authorId,
            authorThumbnails: authorThumbnails,
            viewCount: viewCount,
            viewCountText: nil,
            publishedText: publishedText,
            lengthSeconds: lengthSeconds,
            videoThumbnails: videoThumbnails
        )
    }

    struct StreamOption {
        let label: String
        let url: URL
        let audioURL: URL?
        let isAudioOnly: Bool
    }

    func availableStreams() -> [StreamOption] {
        var options: [StreamOption] = []

        // 1. Prefer muxed MP4 streams (single URL, audio+video together).
        if let formats = formatStreams {
            let sorted = formats.sorted { lhs, rhs in
                return qualityScore(lhs.qualityLabel ?? lhs.quality) > qualityScore(rhs.qualityLabel ?? rhs.quality)
            }
            for f in sorted {
                guard let url = URL(string: f.url) else { continue }
                let label = f.qualityLabel ?? f.quality ?? f.container ?? "MP4"
                if !options.contains(where: { $0.label == label }) {
                    options.append(StreamOption(label: label, url: url, audioURL: nil, isAudioOnly: false))
                }
            }
        }

        // 2. Pair proxied H.264 (avc1) adaptive video with best AAC (mp4a) audio.
        let bestAudioURL: URL? = {
            guard let adaptive = adaptiveFormats else { return nil }
            let audioOnly = adaptive.filter {
                let t = $0.type ?? ""
                return t.hasPrefix("audio/mp4") && $0.url != nil
            }
            let best = audioOnly.sorted {
                (Int($0.bitrate ?? "0") ?? 0) > (Int($1.bitrate ?? "0") ?? 0)
            }.first
            if let raw = best?.url {
                return URL(string: raw)
            }
            return nil
        }()

        if let adaptive = adaptiveFormats, let audioURL = bestAudioURL {
            let h264Videos = adaptive.filter {
                let t = $0.type ?? ""
                return t.hasPrefix("video/mp4") && t.contains("avc1") && $0.url != nil
            }
            let sorted = h264Videos.sorted {
                qualityScore($0.qualityLabel) > qualityScore($1.qualityLabel)
            }
            for v in sorted {
                guard let raw = v.url, let vURL = URL(string: raw) else { continue }
                let label = v.qualityLabel ?? "MP4"
                if !options.contains(where: { $0.label == label }) {
                    options.append(StreamOption(label: label, url: vURL, audioURL: audioURL, isAudioOnly: false))
                }
            }
        }

        // 3. Audio-only option (lightest bandwidth, perfect for background listening).
        if let audioURL = bestAudioURL {
            options.append(StreamOption(label: "Chỉ âm thanh (M4A)", url: audioURL, audioURL: nil, isAudioOnly: true))
        }

        // 4. HLS fallback (put first only for live broadcasts).
        if let hls = hlsUrl, let url = URL(string: hls) {
            let hlsOption = StreamOption(label: "HLS (Live)", url: url, audioURL: nil, isAudioOnly: false)
            if liveNow == true {
                options.insert(hlsOption, at: 0)
            } else {
                options.append(hlsOption)
            }
        }

        return options
    }

    private func qualityScore(_ text: String?) -> Int {
        guard let text = text else { return 0 }
        let digits = text.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        return Int(digits) ?? 0
    }
}

struct SponsorSegment: Codable {
    let segment: [Double]
    let category: String
    let UUID: String?

    var start: Double { segment.count > 0 ? segment[0] : 0 }
    var end: Double { segment.count > 1 ? segment[1] : 0 }
}

struct SavedChannel: Codable, Equatable {
    let authorId: String
    let author: String

    static func == (lhs: SavedChannel, rhs: SavedChannel) -> Bool {
        return lhs.authorId == rhs.authorId
    }
}

enum PreferredQuality: String, Codable, CaseIterable {
    case auto = "auto"
    case p720 = "720p"
    case p360 = "360p"
    case audio = "audio"

    var displayName: String {
        switch self {
        case .auto: return "Tự động (HLS)"
        case .p720: return "720p HD"
        case .p360: return "360p (tiết kiệm)"
        case .audio: return "Chỉ âm thanh"
        }
    }
}

struct AppSettings: Codable {
    var instanceURL: String
    var sponsorBlockEnabled: Bool
    var preferredQuality: PreferredQuality
    var region: String
    var favoriteTopics: [String]
    var useDirectInnerTube: Bool

    static let allTopics: [String] = [
        "Âm nhạc",
        "Gaming",
        "Giải trí",
        "Phim",
        "Tin tức",
        "Công nghệ",
        "Ẩm thực",
        "Thể thao",
        "Podcast",
        "Du lịch",
        "Vlog",
        "Học tập"
    ]

    static let defaultInstances: [String] = [
        "https://yt.chocolatemoo53.com",
        "https://yewtu.be"
    ]

    static let `default` = AppSettings(
        instanceURL: defaultInstances[0],
        sponsorBlockEnabled: true,
        preferredQuality: .auto,
        region: "VN",
        favoriteTopics: ["Âm nhạc", "Giải trí", "Gaming"],
        useDirectInnerTube: true
    )

    init(
        instanceURL: String,
        sponsorBlockEnabled: Bool,
        preferredQuality: PreferredQuality,
        region: String,
        favoriteTopics: [String] = ["Âm nhạc", "Giải trí", "Gaming"],
        useDirectInnerTube: Bool = true
    ) {
        self.instanceURL = instanceURL
        self.sponsorBlockEnabled = sponsorBlockEnabled
        self.preferredQuality = preferredQuality
        self.region = region
        self.favoriteTopics = favoriteTopics
        self.useDirectInnerTube = useDirectInnerTube
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        instanceURL = (try? c.decode(String.self, forKey: .instanceURL)) ?? AppSettings.defaultInstances[0]
        sponsorBlockEnabled = (try? c.decode(Bool.self, forKey: .sponsorBlockEnabled)) ?? true
        preferredQuality = (try? c.decode(PreferredQuality.self, forKey: .preferredQuality)) ?? .auto
        region = (try? c.decode(String.self, forKey: .region)) ?? "VN"
        favoriteTopics = (try? c.decode([String].self, forKey: .favoriteTopics)) ?? ["Âm nhạc", "Giải trí", "Gaming"]
        useDirectInnerTube = (try? c.decode(Bool.self, forKey: .useDirectInnerTube)) ?? true
    }
}
