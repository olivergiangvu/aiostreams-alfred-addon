import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct JellyfinUser: Codable { let Id: String; let Name: String? }
struct JellyfinLogin: Codable { let User: JellyfinUser; let AccessToken: String }
struct JellyfinUserData: Codable, Sendable {
    let Played: Bool?
    let PlaybackPositionTicks: Int64?
    let PlayedPercentage: Double?
    let LastPlayedDate: String?
    let UnplayedItemCount: Int?
    let IsFavorite: Bool?
    var resumeMilliseconds: Int64 { max(0, (PlaybackPositionTicks ?? 0) / 10_000) }
}
struct JellyfinNamed: Codable, Sendable { let Name: String? }
struct JellyfinPerson: Codable, Sendable { let Name: String?; let Role: String?; let `Type`: String?; let Id: String?; let PrimaryImageTag: String? }
struct JellyfinExternalURL: Codable, Sendable { let Name: String?; let Url: String? }
struct JellyfinScore: Codable, Sendable { let source: String?; let value: Double?; let scale: Double? }
struct AIOItemMetadata: Codable, Sendable { let ratings: [JellyfinScore]?; let showWatchedAt: String? }
struct JellyfinItem: Codable, Sendable {
    let Id: String
    let Name: String
    let `Type`: String?
    let ProductionYear: Int?
    let SeriesId: String?
    let ParentIndexNumber: Int?
    let IndexNumber: Int?
    let ProviderIds: [String: String]?
    let UserData: JellyfinUserData?
    let Overview: String?
    let RunTimeTicks: Int64?
    let ImageTags: [String: String]?
    let BackdropImageTags: [String]?
    let ParentBackdropItemId: String?
    let ParentBackdropImageTags: [String]?
    let ParentLogoItemId: String?
    let ParentLogoImageTag: String?
    let SeriesPrimaryImageTag: String?
    let CollectionType: String?
    let ChildCount: Int?
    let CommunityRating: Double?
    let PremiereDate: String?
    let LocationType: String?
    let SeriesName: String?
    let IsFolder: Bool?
    let OfficialRating: String?
    let CriticRating: Double?
    let Status: String?
    let EndDate: String?
    let Genres: [String]?
    let Taglines: [String]?
    let Studios: [JellyfinNamed]?
    let ProductionLocations: [String]?
    let People: [JellyfinPerson]?
    let AirDays: [String]?
    let AirTime: String?
    let ExternalUrls: [JellyfinExternalURL]?
    let aiostreams: AIOItemMetadata?
}
struct JellyfinPage: Codable { let Items: [JellyfinItem]; let TotalRecordCount: Int? }
struct JellyfinMediaStream: Decodable {
    let `Type`: String?
    let Codec: String?
    let Width: Int?
    let Height: Int?
    let Channels: Int?
    let Language: String?
}
struct AIOSourceMetadata: Decodable {
    let id: String?
    let name: String?
    let filename: String?
    let description: String?
    let type: String?
    let addon: String?
    let service: String?
    let resolution: String?
    let quality: String?
    let encode: String?
    let visualTags: [String]?
    let audioTags: [String]?
    let audioChannels: [String]?
    let languages: [String]?
    let cached: Bool?
    let size: Double?
}
struct JellyfinMediaSource: Decodable {
    let `Type`: String?
    let aiostreams: AIOSourceMetadata?
    let Id: String?
    let Name: String?
    let MediaStreams: [JellyfinMediaStream]?
    let Bitrate: Int?
    let Container: String?
    let SupportsDirectPlay: Bool?
    let SupportsDirectStream: Bool?
    // Only decoded in memory; never included in the source display snapshot.
    let Path: String?
    let RequiredHttpHeaders: [String: String]?
    // Match Desktop's isNotice() and conservatively handle older server labels.
    var isNotice: Bool {
        if Type?.lowercased() == "placeholder" { return true }
        if ["error", "statistic", "info", "external"].contains(aiostreams?.type?.lowercased() ?? "") { return true }
        let label = (Name ?? "").lowercased()
        return label.contains("scrape summary") || label.contains("429 - too many requests")
            || label.contains("rate limit") || label.hasPrefix("[❌]")
            || ["no streams found", "load versions", "streams resolve on play"].contains(label.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    // The first listed source may be an item alias. Desktop prefers aiostreams.id.
    func explicitVersionID(itemID: String) -> String? {
        guard !isNotice, let ownID = aiostreams?.id ?? Id,
              let normalized = try? AIOStreamsLink.normalizedID(ownID),
              let item = try? AIOStreamsLink.normalizedID(itemID), normalized != item else { return nil }
        return normalized
    }
}
struct JellyfinPlaybackInfo: Decodable {
    let MediaSources: [JellyfinMediaSource]?
    let ErrorCode: String?
    var availableSources: [JellyfinMediaSource] {
        guard ErrorCode == nil else { return [] }
        return MediaSources ?? []
    }
}

enum AIOClientError: Error, CustomStringConvertible {
    case invalidServer, invalidID, invalidResponse, http(Int), unauthenticated
    var description: String {
        switch self {
        case .invalidServer: return "Invalid HTTP(S) server URL (no query, fragment or user info)."
        case .invalidID: return "Expected a 32-character Jellyfin ID."
        case .invalidResponse: return "Invalid response from Jellyfin."
        case .http(let status): return "Jellyfin HTTP \(status)."
        case .unauthenticated: return "Jellyfin authentication required."
        }
    }
}

// Explicitly scoped navigation cache. Only decoded metadata DTOs are stored;
// authentication, raw responses and PlaybackInfo never enter this cache.
struct JellyfinNavigationCache {
    let directory: URL
    let allowRead: Bool
    let canWrite: () -> Bool
    static let ttl: TimeInterval = 30
    static let maxEntries = 24
    static let maxBytes = 2 * 1024 * 1024

    private func file(_ key: String) -> URL? {
        guard !key.isEmpty, key.count <= 160,
              key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }) else { return nil }
        return directory.appendingPathComponent(key + ".json")
    }

    func load(_ key: String, now: Date = Date(), maxAge: TimeInterval = JellyfinNavigationCache.ttl) -> JellyfinPage? {
        guard allowRead, let url = file(key),
              let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
              let modified = values.contentModificationDate, let size = values.fileSize,
              size <= Self.maxBytes, maxAge >= 0, (0...min(Self.ttl, maxAge)).contains(now.timeIntervalSince(modified)),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(JellyfinPage.self, from: data)
    }

    // External URLs are optional metadata, but potentially sensitive. Only
    // persist pages with ordinary query-free links to known metadata sites.
    static func safeToPersist(_ page: JellyfinPage) -> Bool {
        page.Items.allSatisfy { item in
            (item.ExternalUrls ?? []).allSatisfy { link in
                guard let value = link.Url else { return true }
                guard let url = URLComponents(string: value), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                      url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
                      let host = url.host?.lowercased() else { return false }
                return ["imdb.com", "themoviedb.org", "thetvdb.com", "trakt.tv", "tvmaze.com", "myanimelist.net", "anilist.co"].contains {
                    host == $0 || host.hasSuffix("." + $0)
                }
            }
        }
    }

    func save(_ page: JellyfinPage, key: String, now: Date = Date()) {
        guard canWrite(), !page.Items.isEmpty, Self.safeToPersist(page), let url = file(key),
              let data = try? JSONEncoder().encode(page), data.count <= Self.maxBytes else { return }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            guard canWrite() else { return }
            try data.write(to: url, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600, .modificationDate: now], ofItemAtPath: url.path)
            let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            let ranked = files.filter { $0.pathExtension == "json" }.compactMap { entry -> (URL, Date)? in
                guard let date = (try? entry.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
                return (entry, date)
            }.sorted { $0.1 > $1.1 }
            for (i, entry) in ranked.enumerated() where i >= Self.maxEntries || now.timeIntervalSince(entry.1) > Self.ttl {
                try? fm.removeItem(at: entry.0)
            }
        } catch { /* optional cache, never fail a live request */ }
    }
}

// Prefetch is restricted to a stable, valid movie/series selection.
enum JellyfinPrefetchPolicy {
    static let maxAge: TimeInterval = 8
    static let timeout: TimeInterval = 2
    static func candidate(id: String, kind: String) -> String? {
        guard ["Movie", "Series"].contains(kind) else { return nil }
        return try? AIOStreamsLink.normalizedID(id)
    }
    static func stableCandidate(id: String, kind: String, sampledID: String, sampledKind: String) -> String? {
        guard kind == sampledKind, let current = candidate(id: id, kind: kind),
              current == candidate(id: sampledID, kind: sampledKind) else { return nil }
        return current
    }
}

// Inspect the server's stream redirect without opening the media or forwarding credentials.
private final class CopyLinkRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct JellyfinClient {
    let base: URL
    let deviceID: String
    private let session: URLSession
    private(set) var login: JellyfinLogin?
    var navigationCache: JellyfinNavigationCache?
    var prefetchedItemCache: JellyfinNavigationCache?
    var prefetchedItemKey: String?

    init(server: String, deviceID: String, session: URLSession? = nil) throws {
        guard let c = URLComponents(string: server), let scheme = c.scheme?.lowercased(),
              ["http", "https"].contains(scheme), c.host != nil,
              c.user == nil, c.password == nil, c.query == nil, c.fragment == nil,
              let url = c.url else { throw AIOClientError.invalidServer }
        self.base = url
        self.deviceID = deviceID
        if let session { self.session = session } else {
            let cfg = URLSessionConfiguration.ephemeral
            cfg.timeoutIntervalForRequest = 20
            cfg.timeoutIntervalForResource = 45
            self.session = URLSession(configuration: cfg)
        }
    }

    func endpoint(_ path: String, query: [URLQueryItem] = []) throws -> URL {
        let url = path.split(separator: "/").reduce(base) { $0.appendingPathComponent(String($1)) }
        guard var c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw AIOClientError.invalidServer }
        if !query.isEmpty { c.queryItems = query; c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B") }
        guard let result = c.url else { throw AIOClientError.invalidServer }
        return result
    }

    // Artwork redirects can point to external CDNs. Never carry a session token
    // or client authorization on redirected requests.
    func primaryImageRequest(itemID: String, tag: String?) throws -> URLRequest {
        return try artworkRequest(itemID: itemID, kind: "Primary", tag: tag, maxWidth: 342)
    }

    func artworkRequest(itemID: String, kind: String, tag: String?, maxWidth: Int) throws -> URLRequest {
        guard let login else { throw AIOClientError.unauthenticated }
        var req = URLRequest(url: try artworkURL(itemID: itemID, kind: kind, maxWidth: maxWidth, tag: tag))
        req.timeoutInterval = 5
        req.setValue(login.AccessToken, forHTTPHeaderField: "X-Emby-Token")
        req.setValue("image/*", forHTTPHeaderField: "Accept")
        return req
    }

    private struct EmptyResponse: Decodable {}

    private func request<T: Decodable>(_ path: String, query: [URLQueryItem] = [], body: Data? = nil, authenticated: Bool = true, timeout: TimeInterval? = nil, method: String? = nil) async throws -> T {
        var req = URLRequest(url: try endpoint(path, query: query))
        if let timeout { req.timeoutInterval = timeout }
        req.httpMethod = method ?? (body == nil ? "GET" : "POST")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let safeID = deviceID.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
        req.setValue("MediaBrowser Client=\"AIOStreams Add-on\", Device=\"Alfred\", DeviceId=\"\(safeID)\", Version=\"0.1.0\"", forHTTPHeaderField: "Authorization")
        if authenticated {
            guard let login else { throw AIOClientError.unauthenticated }
            req.setValue(login.AccessToken, forHTTPHeaderField: "X-Emby-Token")
        }
        if let body { req.httpBody = body; req.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw AIOClientError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw AIOClientError.http(http.statusCode) }
        if data.isEmpty, let empty = EmptyResponse() as? T { return empty }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func metadataPage(_ path: String, query: [URLQueryItem], key: String, timeout: TimeInterval? = nil) async throws -> JellyfinPage {
        return (try await metadataPageWithOrigin(path, query: query, key: key, timeout: timeout)).page
    }

    private func metadataPageWithOrigin(_ path: String, query: [URLQueryItem], key: String, timeout: TimeInterval? = nil) async throws -> (page: JellyfinPage, origin: String) {
        if let cached = navigationCache?.load(key) { return (cached, "navigation-cache") }
        if key == prefetchedItemKey,
           let cached = prefetchedItemCache?.load(key, maxAge: JellyfinPrefetchPolicy.maxAge) {
            // Do not refresh the timestamp of speculative watch state.
            return (cached, "prefetch-cache")
        }
        let page: JellyfinPage = try await request(path, query: query, timeout: timeout)
        navigationCache?.save(page, key: key)
        return (page, "http-client")
    }

    mutating func authenticate(username: String, password: String) async throws {
        login = nil
        let body = try JSONEncoder().encode(["Username": username, "Pw": password])
        login = try await request("Users/AuthenticateByName", body: body, authenticated: false)
    }

    mutating func restoreSession(_ value: JellyfinLogin) throws {
        guard !value.User.Id.isEmpty, !value.AccessToken.isEmpty else {
            throw AIOClientError.unauthenticated
        }
        login = value
    }

    private var browseFields: String { "ProviderIds,Overview,ChildCount" }

    private func userQuery() throws -> [URLQueryItem] {
        guard let login else { throw AIOClientError.unauthenticated }
        return [
            .init(name: "UserId", value: login.User.Id),
            .init(name: "EnableUserData", value: "true"),
            .init(name: "Fields", value: browseFields)
        ]
    }

    func views() async throws -> JellyfinPage {
        try await request("UserViews", query: userQuery())
    }

    func catalog(viewID: String, start: Int = 0, limit: Int = 30) async throws -> JellyfinPage {
        let id = try AIOStreamsLink.normalizedID(viewID)
        return try await request("Items", query: userQuery() + [
            .init(name: "ParentId", value: id),
            .init(name: "Recursive", value: "false"),
            .init(name: "StartIndex", value: String(max(0, start))),
            .init(name: "Limit", value: String(min(100, max(1, limit))))
        ])
    }

    func resume(limit: Int = 12, timeout: TimeInterval = 8) async throws -> JellyfinPage {
        try await request("UserItems/Resume", query: userQuery() + [
            .init(name: "MediaTypes", value: "Video"),
            .init(name: "Limit", value: String(min(100, max(1, limit))))
        ], timeout: timeout)
    }

    func nextUp(limit: Int = 12, seriesID: String? = nil, includeResumable: Bool = false, timeout: TimeInterval = 8) async throws -> JellyfinPage {
        var query = try userQuery() + [
            URLQueryItem(name: "EnableResumable", value: includeResumable ? "true" : "false"),
            URLQueryItem(name: "Limit", value: String(min(50, max(1, limit))))
        ]
        if let seriesID {
            query.append(.init(name: "SeriesId", value: try AIOStreamsLink.normalizedID(seriesID)))
        }
        if let seriesID, let id = try? AIOStreamsLink.normalizedID(seriesID) {
            return try await metadataPage("Shows/NextUp", query: query, key: "next-\(id)-\(includeResumable)-\(limit)", timeout: 8)
        }
        return try await request("Shows/NextUp", query: query, timeout: timeout)
    }

    func item(itemID: String, timeout: TimeInterval? = nil) async throws -> JellyfinItem {
        let id = try AIOStreamsLink.normalizedID(itemID)
        // Match the Desktop item-page query. Do not use /Items/{id}, which
        // may resolve streams even when the user only wants metadata.
        guard let login else { throw AIOClientError.unauthenticated }
        let page = try await metadataPage("Items", query: [
            .init(name: "UserId", value: login.User.Id),
            .init(name: "Ids", value: id),
            .init(name: "EnableUserData", value: "true"),
            .init(name: "Fields", value: "AirTime,Chapters,ExternalUrls,Genres,Overview,People,PrimaryImageAspectRatio,ProductionLocations,ProviderIds,RemoteTrailers,Studios,Taglines,Trickplay")
        ], key: "item-" + id, timeout: timeout)
        guard let item = page.Items.first(where: { (try? AIOStreamsLink.normalizedID($0.Id)) == id }) else {
            throw AIOClientError.invalidResponse
        }
        return item
    }

    func seasons(seriesID: String) async throws -> JellyfinPage {
        let id = try AIOStreamsLink.normalizedID(seriesID)
        return try await metadataPage("Shows/\(id)/Seasons", query: userQuery(), key: "seasons-" + id)
    }

    // Authenticated artwork fetching is a separate UI-layer task.
    // Never append credentials to image URLs.
    func primaryImageURL(itemID: String, maxWidth: Int = 400, tag: String? = nil) throws -> URL {
        return try artworkURL(itemID: itemID, kind: "Primary", maxWidth: maxWidth, tag: tag)
    }

    func artworkURL(itemID: String, kind: String, maxWidth: Int, tag: String?) throws -> URL {
        let id = try AIOStreamsLink.normalizedID(itemID)
        guard ["Primary", "Logo", "Backdrop"].contains(kind) else { throw AIOClientError.invalidID }
        var query: [URLQueryItem] = [.init(name: "maxWidth", value: String(min(1200, max(1, maxWidth))))]
        if let tag, !tag.isEmpty { query.append(.init(name: "tag", value: tag)) }
        let suffix = kind == "Backdrop" ? "Backdrop/0" : kind
        return try endpoint("Items/\(id)/Images/\(suffix)", query: query)
    }

    func search(_ term: String, start: Int = 0, limit: Int = 48, types: String = "Movie,Series") async throws -> JellyfinPage {
        guard let login else { throw AIOClientError.unauthenticated }
        guard ["Movie", "Series", "Movie,Series"].contains(types) else { throw AIOClientError.invalidResponse }
        return try await request("Items", query: [
            .init(name: "UserId", value: login.User.Id), .init(name: "SearchTerm", value: term),
            .init(name: "IncludeItemTypes", value: types), .init(name: "Recursive", value: "true"),
            .init(name: "EnableUserData", value: "true"), .init(name: "Fields", value: browseFields),
            .init(name: "StartIndex", value: String(max(0, start))), .init(name: "Limit", value: String(min(100, max(1, limit))))
        ])
    }

    // Person descriptors use the same encoded IDs as the Desktop Jellyfin API.
    func person(itemID: String) async throws -> JellyfinItem {
        let id = try AIOStreamsLink.normalizedID(itemID)
        let item: JellyfinItem = try await request("Items/\(id)", query: userQuery())
        guard (try? AIOStreamsLink.normalizedID(item.Id)) == id, item.Type == "Person" else {
            throw AIOClientError.invalidResponse
        }
        return item
    }

    func filmography(personID: String, types: String = "Movie,Series", start: Int = 0, limit: Int = 12) async throws -> JellyfinPage {
        let id = try AIOStreamsLink.normalizedID(personID)
        guard let login else { throw AIOClientError.unauthenticated }
        guard ["Movie", "Series", "Movie,Series"].contains(types) else { throw AIOClientError.invalidResponse }
        return try await request("Items", query: [
            .init(name: "UserId", value: login.User.Id), .init(name: "PersonIds", value: id),
            .init(name: "IncludeItemTypes", value: types), .init(name: "Recursive", value: "true"),
            .init(name: "EnableUserData", value: "true"), .init(name: "Fields", value: browseFields),
            .init(name: "SortBy", value: "PremiereDate,ProductionYear,SortName"), .init(name: "SortOrder", value: "Descending"),
            .init(name: "StartIndex", value: String(max(0, start))), .init(name: "Limit", value: String(min(100, max(1, limit))))
        ])
    }

    // AIOStreams Similar returns a bounded ordered list, not an offset page.
    // The caller owns a navigation snapshot and slices it locally.
    func similarTitles(itemID: String, limit: Int = 50) async throws -> JellyfinPage {
        let id = try AIOStreamsLink.normalizedID(itemID)
        let cap = min(50, max(1, limit))
        let response: JellyfinPage = try await request("Items/\(id)/Similar", query: userQuery() + [
            .init(name: "Limit", value: String(cap))
        ], timeout: 15)
        var seen = Set([id])
        let titles = response.Items.filter { item in
            guard ["Movie", "Series"].contains(item.Type ?? ""),
                  let candidate = try? AIOStreamsLink.normalizedID(item.Id) else { return false }
            return seen.insert(candidate).inserted
        }
        let bounded = Array(titles.prefix(cap))
        return JellyfinPage(Items: bounded, TotalRecordCount: bounded.count)
    }

    func favorites(start: Int = 0, limit: Int = 12) async throws -> JellyfinPage {
        guard let login else { throw AIOClientError.unauthenticated }
        return try await request("Items", query: [
            .init(name: "UserId", value: login.User.Id),
            .init(name: "IsFavorite", value: "true"),
            .init(name: "IncludeItemTypes", value: "Movie,Series"),
            .init(name: "Recursive", value: "true"),
            .init(name: "EnableUserData", value: "true"),
            .init(name: "Fields", value: browseFields),
            .init(name: "StartIndex", value: String(max(0, start))),
            .init(name: "Limit", value: String(min(100, max(1, limit))))
        ])
    }

    // Favorites may be filtered after the server selects its raw watch-state
    // prefix. Read a growing prefix and slice the visible titles locally so
    // an unresolvable row cannot shift the next page past a valid favorite.
    func favoritesDisplayPage(start: Int = 0, limit: Int = 12) async throws -> JellyfinPage {
        let offset = max(0, start)
        let size = min(100, max(1, limit))
        let cap = 100
        guard offset <= cap - size - 1 else {
            return try await favorites(start: offset, limit: size)
        }
        let target = offset + size + 1
        var requested = target
        while true {
            let raw = try await favorites(start: 0, limit: requested)
            let exhausted = raw.TotalRecordCount.map { $0 <= requested } ?? (raw.Items.count < requested)
            if exhausted || raw.Items.count >= target || requested == cap {
                let visible = Array(raw.Items.dropFirst(offset).prefix(size))
                let total = exhausted ? raw.Items.count : max(raw.Items.count, raw.TotalRecordCount ?? 0)
                return JellyfinPage(Items: visible, TotalRecordCount: total)
            }
            requested = min(cap, max(requested + 1, requested * 2))
        }
    }

    func favoriteState(itemID: String) async throws -> Bool {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(itemID)
        let state: JellyfinUserData = try await request("UserItems/\(id)/UserData", query: [.init(name: "UserId", value: login.User.Id)])
        guard let favorite = state.IsFavorite else { throw AIOClientError.invalidResponse }
        return favorite
    }

    func setFavorite(itemID: String, favorite: Bool) async throws -> JellyfinUserData {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(itemID)
        let result: JellyfinUserData = try await request("UserFavoriteItems/\(id)",
            query: [.init(name: "UserId", value: login.User.Id)], method: favorite ? "POST" : "DELETE")
        guard result.IsFavorite == favorite else { throw AIOClientError.invalidResponse }
        return result
    }

    func setPlayed(itemID: String, played: Bool) async throws -> JellyfinUserData {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(itemID)
        let result: JellyfinUserData = try await request("UserPlayedItems/\(id)",
            query: [.init(name: "UserId", value: login.User.Id)], method: played ? "POST" : "DELETE")
        guard result.Played == played else { throw AIOClientError.invalidResponse }
        return result
    }

    func clearResume(itemID: String) async throws -> JellyfinUserData {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(itemID)
        let result: JellyfinUserData = try await request("UserItems/\(id)/UserData",
            query: [.init(name: "UserId", value: login.User.Id)],
            body: try JSONEncoder().encode(["PlaybackPositionTicks": 0]))
        guard result.PlaybackPositionTicks == 0 else { throw AIOClientError.invalidResponse }
        return result
    }

    private struct PublicFeatures: Decodable {
        struct Extensions: Decodable { let features: [String: Int]? }
        let aiostreams: Extensions?
    }

    func favoriteStates(itemIDs: [String]) async throws -> [String: Bool] {
        guard let login else { throw AIOClientError.unauthenticated }
        let ids = Array(Set(try itemIDs.map(AIOStreamsLink.normalizedID))).sorted()
        guard !ids.isEmpty, ids.count <= 100 else { return [:] }
        let page: JellyfinPage = try await request("Items", query: [
            .init(name: "UserId", value: login.User.Id), .init(name: "Ids", value: ids.joined(separator: ",")),
            .init(name: "EnableUserData", value: "true"), .init(name: "Limit", value: String(ids.count))
        ], timeout: 1.2)
        var result: [String: Bool] = [:]
        for item in page.Items where item.Type == "Series" {
            if let id = try? AIOStreamsLink.normalizedID(item.Id), ids.contains(id), let flag = item.UserData?.IsFavorite {
                result[id] = flag
            }
        }
        return result
    }

    func markWatchedUpTo(itemID: String) async throws {
        let info: PublicFeatures = try await request("System/Info/Public", timeout: 5)
        guard (info.aiostreams?.features?["playedUpTo"] ?? 0) > 0 else { throw AIOClientError.invalidResponse }
        let id = try AIOStreamsLink.normalizedID(itemID)
        let _: EmptyResponse = try await request("AIOStreams/PlayedUpTo/\(id)", method: "POST")
    }

    func supportsSeriesDrop() async throws -> Bool {
        let info: PublicFeatures = try await request("System/Info/Public", timeout: 5)
        return (info.aiostreams?.features?["dropped"] ?? 0) > 0
    }

    func dropSeries(itemID: String) async throws {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(itemID)
        // Only call after capability and actual Series type validation.
        let _: JellyfinUserData = try await request("UserItems/\(id)/Rating",
            query: [.init(name: "UserId", value: login.User.Id), .init(name: "Likes", value: "false")], method: "POST")
    }

    // AIOStreams direct URL parity: preserve the original HTTP(S) address,
    // especially HLS relative segments. Fall back to the authenticated stream
    // route for a version with no usable direct address. Never use an item alias.
    func copyStreamLink(itemID: String, source: JellyfinMediaSource) throws -> URL {
        let id = try AIOStreamsLink.normalizedID(itemID)
        guard let version = source.explicitVersionID(itemID: id) else { throw AIOClientError.invalidID }
        if let raw = source.Path, raw.rangeOfCharacter(from: .controlCharacters) == nil,
           let parts = URLComponents(string: raw), let scheme = parts.scheme?.lowercased(),
           ["https", "http"].contains(scheme), let host = parts.host, !host.isEmpty,
           let url = URL(string: raw) {
            return url
        }
        guard let login else { throw AIOClientError.unauthenticated }
        return try endpoint("Videos/\(id)/stream", query: [
            .init(name: "static", value: "true"),
            .init(name: "MediaSourceId", value: version),
            .init(name: "ApiKey", value: login.AccessToken)
        ])
    }

    // The stream endpoint resolves the exact msid from the current playback memo.
    // HEAD only; never follow redirects or issue a request to the final provider.
    func resolveCopyStreamLink(itemID: String, versionID: String) async throws -> URL {
        let id = try AIOStreamsLink.normalizedID(itemID)
        let version = try AIOStreamsLink.normalizedID(versionID)
        guard id != version else { throw AIOClientError.invalidID }
        guard let login else { throw AIOClientError.unauthenticated }
        let query: [URLQueryItem] = [.init(name: "static", value: "true"), .init(name: "MediaSourceId", value: version)]
        let route = try endpoint("Videos/\(id)/stream", query: query)
        var req = URLRequest(url: route)
        req.httpMethod = "HEAD"
        req.timeoutInterval = 12
        req.setValue(login.AccessToken, forHTTPHeaderField: "X-Emby-Token")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 15
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        let probe = URLSession(configuration: config, delegate: CopyLinkRedirects(), delegateQueue: nil)
        defer { probe.finishTasksAndInvalidate() }
        let (_, response) = try await probe.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw AIOClientError.invalidResponse }
        if (300..<400).contains(http.statusCode) {
            guard let location = http.value(forHTTPHeaderField: "Location"),
                  let direct = Self.safeCopyRedirect(location, relativeTo: route) else { throw AIOClientError.invalidResponse }
            return direct
        }
        if (200..<300).contains(http.statusCode) {
            return try endpoint("Videos/\(id)/stream", query: query + [.init(name: "ApiKey", value: login.AccessToken)])
        }
        if [405, 501].contains(http.statusCode) {
            let info = try await playbackInfo(itemID: id)
            guard let source = info.availableSources.first(where: { $0.explicitVersionID(itemID: id) == version }) else {
                throw AIOClientError.http(404)
            }
            return try copyStreamLink(itemID: id, source: source)
        }
        throw AIOClientError.http(http.statusCode)
    }

    static func safeCopyRedirect(_ location: String, relativeTo route: URL) -> URL? {
        guard location.rangeOfCharacter(from: .controlCharacters) == nil,
              let url = URL(string: location, relativeTo: route)?.absoluteURL,
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host?.isEmpty == false, url.user == nil, url.password == nil else { return nil }
        return url
    }

    func playbackInfo(itemID: String) async throws -> JellyfinPlaybackInfo {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(itemID)
        let body = try JSONSerialization.data(withJSONObject: [
            "UserId": login.User.Id,
            "IsPlayback": false,
            "AutoOpenLiveStream": false,
            "SkipSubtitles": true
        ])
        return try await request("Items/\(id)/PlaybackInfo", query: [
            .init(name: "UserId", value: login.User.Id)
        ], body: body)
    }

    // Bounded metadata-only batch for ambiguous completed season aggregates.
    func seasonProgressEpisodes(seriesID: String) async throws -> JellyfinPage {
        let id = try AIOStreamsLink.normalizedID(seriesID)
        return try await metadataPage("Shows/\(id)/Episodes", query: userQuery() + [
            .init(name: "EnableUserData", value: "true"),
            .init(name: "Fields", value: ""),
            .init(name: "StartIndex", value: "0"),
            .init(name: "Limit", value: "2000")
        ], key: "counts-" + id, timeout: 3)
    }

    // Fetch all server pages; the UI receives a single continuous list.
    func allEpisodes(seriesID: String, seasonID: String?) async throws -> JellyfinPage {
        return (try await allEpisodesWithOrigins(seriesID: seriesID, seasonID: seasonID)).page
    }

    func allEpisodesWithOrigins(seriesID: String, seasonID: String?) async throws -> (page: JellyfinPage, origins: [String]) {
        var origins: [String] = []
        var items: [JellyfinItem] = []
        var seen = Set<String>()
        var offset = 0
        var expected: Int?
        for _ in 0..<20 {
            let result = try await episodesWithOrigin(seriesID: seriesID, seasonID: seasonID, start: offset, limit: 100)
            let page = result.page
            origins.append(result.origin)
            if let total = page.TotalRecordCount {
                guard total >= 0, total <= 2000, expected == nil || expected == total else { throw AIOClientError.invalidResponse }
                expected = total
            }
            for item in page.Items {
                guard let id = try? AIOStreamsLink.normalizedID(item.Id), seen.insert(id).inserted else { throw AIOClientError.invalidResponse }
                items.append(item)
            }
            offset += page.Items.count
            if let expected, offset >= expected {
                guard offset == expected else { throw AIOClientError.invalidResponse }
                return (JellyfinPage(Items: items, TotalRecordCount: expected), origins)
            }
            if page.Items.isEmpty || (expected == nil && page.Items.count < 100) {
                guard expected == nil else { throw AIOClientError.invalidResponse }
                return (JellyfinPage(Items: items, TotalRecordCount: items.count), origins)
            }
        }
        throw AIOClientError.invalidResponse
    }

    func episodes(seriesID: String, seasonID: String? = nil, start: Int = 0, limit: Int = 100) async throws -> JellyfinPage {
        return (try await episodesWithOrigin(seriesID: seriesID, seasonID: seasonID, start: start, limit: limit)).page
    }

    private func episodesWithOrigin(seriesID: String, seasonID: String?, start: Int, limit: Int) async throws -> (page: JellyfinPage, origin: String) {
        guard let login else { throw AIOClientError.unauthenticated }
        let id = try AIOStreamsLink.normalizedID(seriesID)
        var query: [URLQueryItem] = [
            .init(name: "UserId", value: login.User.Id), .init(name: "EnableUserData", value: "true"),
            .init(name: "Fields", value: browseFields), .init(name: "StartIndex", value: String(max(0, start))),
            .init(name: "Limit", value: String(min(100, max(1, limit))))
        ]
        if let seasonID { query.append(.init(name: "SeasonId", value: try AIOStreamsLink.normalizedID(seasonID))) }
        let seasonKey = try seasonID.map(AIOStreamsLink.normalizedID) ?? "all"
        return try await metadataPageWithOrigin("Shows/\(id)/Episodes", query: query,
                                      key: "episodes-\(id)-\(seasonKey)-\(max(0, start))-\(min(100, max(1, limit)))")
    }
}

// The desktop app must be signed into the same server and profile.
// Do not pass a credential-bearing server URL into Launch Services.
enum AIOStreamsLink {
    static func normalizedID(_ id: String) throws -> String {
        let plain = id.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "").lowercased()
        guard plain.range(of: "^[0-9a-f]{32}$", options: .regularExpression) != nil else { throw AIOClientError.invalidID }
        return plain
    }
    static func item(_ id: String) throws -> URL {
        URL(string: "aiostreams://item/\(try normalizedID(id))")!
    }
    static func play(_ id: String, sourceID: String? = nil, startMS: Int64 = 0) throws -> URL {
        var c = URLComponents(); c.scheme = "aiostreams"; c.host = "play"; c.path = "/\(try normalizedID(id))"
        var q: [URLQueryItem] = []
        if let sourceID { q.append(.init(name: "version", value: try normalizedID(sourceID))) }
        if startMS > 0 { q.append(.init(name: "start", value: String(startMS))) }
        if !q.isEmpty { c.queryItems = q }
        guard let url = c.url else { throw AIOClientError.invalidID }
        return url
    }
}
