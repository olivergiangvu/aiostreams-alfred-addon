import Foundation

 // Non-secret optional Alfred settings. Blank values preserve the existing
 // Keychain session and allow private endpoint paths to stay in Keychain.
struct PreviewConnectionConfiguration {
    let server: String
    let username: String

    init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        server = (environment["aio_server"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        username = (environment["aio_username"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func normalizedServer(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var url = URLComponents(string: value), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil,
              value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        url.scheme = "https"
        url.host = host.lowercased()
        if url.port == 443 { url.port = nil }
        while url.percentEncodedPath.hasSuffix("/") { url.percentEncodedPath.removeLast() }
        return url.url?.absoluteString
    }

    func matches(server stored: String, username storedUser: String?) -> Bool {
        if !server.isEmpty {
            guard let target = Self.normalizedServer(server),
                  target == Self.normalizedServer(stored) else { return false }
        }
        if !username.isEmpty {
            guard let storedUser, username == storedUser else { return false }
        }
        return true
    }
}

// Local UI preferences, deliberately separate from account credentials.
struct PreviewPreferences: Codable, Equatable {
    var browseBackdrop = true
    var detailBackdrop = true
    var prefetch = true
    // Optional for backwards-compatible decoding of earlier preference files.
    var combineSearch: Bool? = nil
    var homeView: String? = nil
    var continueWatchingLimit: Int? = nil
    static let continueLimits = [12, 24, 36, 48]
    static let defaultContinueLimit = 48
    static func validContinueLimit(_ value: Int?) -> Int {
        guard let value, continueLimits.contains(value) else { return defaultContinueLimit }
        return value
    }
    var resolvedContinueLimit: Int { Self.validContinueLimit(continueWatchingLimit) }
    var showTimings: Bool? = nil
    var favoritesFirst: Bool? = nil
    // Single source of truth: persisted opt-in in-app setting.
    var assumeIMDbEpisodes: Bool? = nil
    var episodeIMDbEnabled: Bool { assumeIMDbEpisodes ?? false }
    var timingVisible: Bool { showTimings ?? true }
    var pinFirst: Bool { favoritesFirst ?? true }

    var resolvedHomeView: String { Self.validHome(homeView) }
    static func validHome(_ value: String?) -> String {
        let allowed = ["resume", "catalogs", "watchlist", "favorites"]
        return allowed.contains(value ?? "") ? (value ?? "resume") : "resume"
    }
    var homeLabel: String {
        ["resume": "Continue Watching", "catalogs": "Catalogs", "watchlist": "Favorites", "favorites": "Pinned Catalogs"][resolvedHomeView] ?? "Continue Watching"
    }

    static var location: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("local.alfred.aiostreams-addon.preview", isDirectory: true)
            .appendingPathComponent("preferences-v1.json")
    }

    static func load(from url: URL = location) -> Self {
        guard let data = try? Data(contentsOf: url), let prefs = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return prefs
    }

    func save(to url: URL = location) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }

    mutating func toggle(_ key: String) -> Bool {
        switch key {
        case "browse": browseBackdrop.toggle()
        case "detail": detailBackdrop.toggle()
        case "prefetch": prefetch.toggle()
        case "search": combineSearch = !(combineSearch ?? false)
        case "timings": showTimings = !timingVisible
        case "pin-order": favoritesFirst = !pinFirst
        case "episode-imdb": assumeIMDbEpisodes = !episodeIMDbEnabled
        case "cw-limit":
            let options = Self.continueLimits
            continueWatchingLimit = options[((options.firstIndex(of: resolvedContinueLimit) ?? 0) + 1) % options.count]
        case "home":
            let options = ["resume", "catalogs", "watchlist", "favorites"]
            homeView = options[((options.firstIndex(of: resolvedHomeView) ?? 0) + 1) % options.count]
        default: return false
        }
        return true
    }
}


// Display-only cache: exact episode identity, no item DTO or watch state.
struct PreviewEpisodeRatingCache: Codable, Equatable {
    struct Entry: Codable, Equatable {
        let score: Double
        let observedAt: Date
    }
    struct Display: Equatable {
        let value: String
        let cached: Bool
    }
    static let ttl: TimeInterval = 86400
    static let limit = 4096
    static let maxBytes = 1024 * 1024
    var entries: [String: Entry] = [:]

    static func valid(_ score: Double?) -> Bool {
        guard let score else { return false }
        return score.isFinite && score > 0 && score <= 10
    }
    static func key(seriesID: String, seasonID: String, item: JellyfinItem) -> String? {
        guard let series = try? AIOStreamsLink.normalizedID(seriesID),
              let season = try? AIOStreamsLink.normalizedID(seasonID),
              let episode = try? AIOStreamsLink.normalizedID(item.Id) else { return nil }
        return series + "-" + season + "-" + episode
    }
    mutating func prune(now: Date) {
        entries = entries.filter { _, entry in
            Self.valid(entry.score) && (0...Self.ttl).contains(now.timeIntervalSince(entry.observedAt))
        }
        if entries.count > Self.limit {
            entries = Dictionary(uniqueKeysWithValues: entries.sorted { $0.value.observedAt > $1.value.observedAt }
                .prefix(Self.limit).map { ($0.key, $0.value) })
        }
    }
    mutating func resolve(_ item: JellyfinItem, key: String?, enabled: Bool, unaired: Bool,
                          fresh: Bool, now: Date) -> Display? {
        guard enabled, item.Type == "Episode" else { return nil }
        if unaired || item.aiostreams?.ratings?.isEmpty == false {
            if fresh, let key { entries.removeValue(forKey: key) }
            return nil
        }
        if let value = PreviewPresentation.assumedIMDbEpisodeValue(item, enabled: true),
           let score = item.CommunityRating {
            if fresh, let key { entries[key] = Entry(score: score, observedAt: now) }
            return Display(value: value, cached: false)
        }
        guard item.CommunityRating == nil || item.CommunityRating == 0,
              let key, let entry = entries[key], Self.valid(entry.score),
              (0...Self.ttl).contains(now.timeIntervalSince(entry.observedAt)) else { return nil }
        return Display(value: String(format: "%.1f", entry.score), cached: true)
    }
    static func load(from url: URL) -> Self {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= maxBytes, let data = try? Data(contentsOf: url),
              let cache = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return cache
    }
    func save(to url: URL) throws {
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.maxBytes else { return }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

// Bounded samples contain only durations, coarse action categories and counts.
enum PreviewPerformance {
    static let limit = 64
    enum Kind: String, Codable, CaseIterable {
        case search, catalogs, browse, detail, sources, filter
    }
    struct Sample: Codable {
        let kind: Kind
        let seconds: Double
        let sourceSeconds: Double?
        let cacheHit: Bool?
        let readyPosters: Int?
        let totalPosters: Int?
    }
    static func validTime(_ value: Double?) -> Bool {
        guard let value else { return false }
        return value.isFinite && value >= 0 && value <= 3600
    }
    static func bounded(_ samples: [Sample]) -> [Sample] {
        Array(samples.filter { validTime($0.seconds) }.suffix(limit))
    }
    static func timing(_ values: [Double]) -> String {
        let sorted = values.filter { validTime($0) }.sorted()
        guard !sorted.isEmpty else { return "Not measured" }
        let mean = sorted.reduce(0, +) / Double(sorted.count)
        let rank = max(0, Int(ceil(Double(sorted.count) * 0.95)) - 1)
        return "\(sorted.count) samples · avg \(PreviewPresentation.latencyLabel(mean)) · p95 \(PreviewPresentation.latencyLabel(sorted[rank]))"
    }
    static func cacheSummary(_ values: [Sample]) -> String {
        let outcomes = values.compactMap(\.cacheHit)
        guard !outcomes.isEmpty else { return "Not measured" }
        let hits = outcomes.filter { $0 }.count
        let percent = Int((100 * Double(hits) / Double(outcomes.count)).rounded())
        return "\(hits)/\(outcomes.count) hits (\(percent)%)"
    }
    static func posterSummary(_ values: [Sample]) -> String {
        let pairs = values.compactMap { sample -> (Int, Int)? in
            guard let ready = sample.readyPosters, let total = sample.totalPosters,
                  total > 0, total <= 1000, ready >= 0, ready <= total else { return nil }
            return (ready, total)
        }
        let total = pairs.reduce(0) { $0 + $1.1 }
        guard total > 0 else { return "Not measured" }
        let ready = pairs.reduce(0) { $0 + $1.0 }
        return "\(ready)/\(total) ready at initial render"
    }
    static func report(_ input: [Sample]) -> String {
        let samples = bounded(input)
        var lines = ["Session performance (last \(limit) completed samples)",
                     "Navigation handler: " + timing(samples.filter { $0.kind != .filter }.map(\.seconds)),
                     "PlaybackInfo: " + timing(samples.compactMap(\.sourceSeconds)),
                     "Local source filter: " + timing(samples.filter { $0.kind == .filter }.map(\.seconds)),
                     "Search window cache: " + cacheSummary(samples.filter { $0.kind == .search }),
                     "Catalog definitions cache: " + cacheSummary(samples.filter { $0.kind == .catalogs }),
                     "Poster readiness: " + posterSummary(samples)]
        for kind in [Kind.search, .catalogs, .browse, .detail, .sources] {
            lines.append(kind.rawValue.capitalized + " handler: " + timing(samples.filter { $0.kind == kind }.map(\.seconds)))
        }
        return lines.joined(separator: "\n")
    }
}

// Support reports are composed from typed values only. No arbitrary error
// descriptions, filenames, server addresses, identifiers or query strings.
enum PreviewDiagnostics {
    static let version = "2.2.3-beta.1"
    enum Connection: String {
        case notConnected = "Not connected", keychain = "Keychain unavailable"
        case reachable = "Connected", unauthorized = "Authentication rejected"
        case unavailable = "Connection failed"
    }
    struct Cache {
        var files = 0
        var bytes: Int64 = 0
        var limited = false
        var description: String {
            "\(files) files · " + ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
                + (limited ? " (partial)" : "")
        }
    }
    static func cacheStats(_ roots: [URL], maxEntries: Int = 20000) -> Cache {
        var result = Cache()
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]
        var visited = 0
        for root in roots {
            guard let rootValues = try? root.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey]),
                  rootValues.isDirectory == true, rootValues.isSymbolicLink != true,
                  let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                  options: [.skipsHiddenFiles], errorHandler: { _, _ in true }) else { continue }
            for case let file as URL in walker {
                visited += 1
                if visited > maxEntries { result.limited = true; return result }
                guard let values = try? file.resourceValues(forKeys: keys) else { continue }
                if values.isSymbolicLink == true { walker.skipDescendants(); continue }
                guard values.isRegularFile == true else { continue }
                result.files += 1
                result.bytes += Int64(max(0, values.fileSize ?? 0))
            }
        }
        return result
    }
    static func safeTiming(_ raw: String) -> String {
        guard let seconds = Double(raw), seconds.isFinite, seconds >= 0, seconds <= 3600 else { return "Not measured" }
        return PreviewPresentation.latencyLabel(seconds)
    }
    static func report(connection: Connection, elapsed: Double?, catalogs: Int?,
                       metadata: Cache, artwork: Cache?, lastHandler: String, lastSource: String,
                       prefs: PreviewPreferences) -> String {
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let connectionTime = elapsed.map { safeTiming(String($0)) } ?? "Not measured"
        let catalogCount = catalogs.map { String(max(0, $0)) } ?? "Unavailable"
        return [
            "AIOStreams Add-on support report", "Build: " + version,
            "macOS version: \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)",
            "Connection: " + connection.rawValue,
            "UserViews check: " + connectionTime, "Catalog count: " + catalogCount,
            "Last navigation handler: " + safeTiming(lastHandler),
            "Last PlaybackInfo: " + safeTiming(lastSource),
            "Local metadata/display state: " + metadata.description,
            "Account artwork cache: " + (artwork?.description ?? "Unavailable"),
            "Browse backdrop: " + (prefs.browseBackdrop ? "On" : "Off"),
            "Detail backdrop: " + (prefs.detailBackdrop ? "On" : "Off"),
            "Metadata prefetch: " + (prefs.prefetch ? "On" : "Off"),
            "Search grouping: " + (prefs.combineSearch == true ? "Combined" : "Separate movies and shows"),
            "Default home: " + prefs.homeLabel,
            "Timing display: " + (prefs.timingVisible ? "On" : "Off"),
            "Catalog order: " + (prefs.pinFirst ? "Pinned first" : "Provider order")
        ].joined(separator: "\n")
    }
}

/// Captions deliberately live outside the supplied artwork. AIOMetadata may
/// already have drawn ratings and other badges into the poster image.
enum PreviewPresentation {
    // Match Desktop's fixed 48-result search window. In separated mode,
    // preserve each backend list's ordering, movies before shows.
    static let desktopSearchLimit = 48
    static func searchResults(_ pages: [JellyfinPage]) -> JellyfinPage {
        var seen = Set<String>()
        let items = pages.flatMap { $0.Items.prefix(desktopSearchLimit) }.filter { item in
            guard ["Movie", "Series"].contains(item.Type ?? ""),
                  let id = try? AIOStreamsLink.normalizedID(item.Id) else { return false }
            return seen.insert(id).inserted
        }
        return JellyfinPage(Items: items, TotalRecordCount: items.count)
    }

    static func searchSlice(_ page: JellyfinPage, offset: Int, size: Int = 12) -> JellyfinPage {
        let start = min(max(0, offset), page.Items.count)
        let count = min(max(0, size), page.Items.count - start)
        return JellyfinPage(Items: Array(page.Items[start..<(start + count)]), TotalRecordCount: page.Items.count)
    }

    // A page is always 12 items; the lookahead is exactly two following pages.
    static func continueWindow(total: Int, offset: Int) -> (start: Int, end: Int, preloadEnd: Int) {
        let count = max(0, total)
        let start = min((max(0, offset) / 12) * 12, (max(0, count - 1) / 12) * 12)
        let end = start + min(12, count - start)
        let preloadEnd = end + min(24, count - end)
        return (start, end, preloadEnd)
    }

    // An empty failed snapshot is not a successful empty library. Recover
    // with the small first page, not the expensive deep index.
    static func continueNeedsRecovery(itemCount: Int, resumeUnavailable: Bool, nextUnavailable: Bool) -> Bool {
        itemCount == 0 && (resumeUnavailable || nextUnavailable)
    }

    // Fetch both full-size shelves concurrently, and retry each failed
    // endpoint independently rather than waiting for the other one.
    typealias ContinueResponse = (JellyfinPage?, String?)
    struct ContinueAttempt {
        let timeout: TimeInterval
        let elapsed: TimeInterval
        let outcome: String
        let items: Int
    }
    struct ContinueEndpointResult {
        let response: ContinueResponse
        let attempts: [ContinueAttempt]
    }
    struct ContinueFullResult {
        let resumeResult: ContinueEndpointResult
        let nextResult: ContinueEndpointResult
        var resume: ContinueResponse { resumeResult.response }
        var next: ContinueResponse { nextResult.response }
        var resumeAttempts: Int { resumeResult.attempts.count }
        var nextAttempts: Int { nextResult.attempts.count }
    }
    // Fixed categories only. Never persist arbitrary transport error strings.
    static func continueOutcome(_ response: ContinueResponse) -> String {
        if response.0 != nil { return "ok" }
        switch response.1 {
        case "timeout": return "timeout"
        case "network error": return "network"
        case "response decoding failed": return "decode"
        case "cancelled": return "cancelled"
        case "Jellyfin authentication required.": return "auth"
        default:
            if let error = response.1, error.hasPrefix("Jellyfin HTTP "), error.hasSuffix("."),
               let status = Int(error.dropFirst("Jellyfin HTTP ".count).dropLast()), (100...599).contains(status) {
                return "http-\(status)"
            }
            return "failed"
        }
    }
    static func continueEndpoint(
        limit: Int, initialTimeout: TimeInterval, retryTimeout: TimeInterval,
        fetch: (Int, TimeInterval) async -> ContinueResponse,
        current: () -> Bool
    ) async -> ContinueEndpointResult {
        func attempt(_ timeout: TimeInterval) async -> (ContinueResponse, ContinueAttempt) {
            let started = ProcessInfo.processInfo.systemUptime
            let response = await fetch(limit, timeout)
            return (response, .init(timeout: timeout, elapsed: ProcessInfo.processInfo.systemUptime - started,
                                    outcome: continueOutcome(response), items: response.0?.Items.count ?? 0))
        }
        let first = await attempt(initialTimeout)
        guard first.0.0 == nil, current(), !Task.isCancelled,
              !["cancelled", "auth", "http-401", "http-403"].contains(first.1.outcome) else {
            return .init(response: first.0, attempts: [first.1])
        }
        let retry = await attempt(retryTimeout)
        return .init(response: retry.0, attempts: [first.1, retry.1])
    }
    static func continueFullFetch(
        fetchResume: (Int, TimeInterval) async -> ContinueResponse,
        fetchNext: (Int, TimeInterval) async -> ContinueResponse,
        current: () -> Bool,
        limit: Int = PreviewPreferences.defaultContinueLimit,
        initialTimeout: TimeInterval = 30,
        retryTimeout: TimeInterval = 15
    ) async -> ContinueFullResult {
        let cap = PreviewPreferences.validContinueLimit(limit)
        async let r = continueEndpoint(limit: cap, initialTimeout: initialTimeout, retryTimeout: retryTimeout,
                                       fetch: fetchResume, current: current)
        async let n = continueEndpoint(limit: cap, initialTimeout: initialTimeout, retryTimeout: retryTimeout,
                                       fetch: fetchNext, current: current)
        let pair = await (r, n)
        return .init(resumeResult: pair.0, nextResult: pair.1)
    }

    // Freshness is measured from the original successful fetch, never from
    // a failed refresh writing lastAttempt or touching the file.
    static let continueFreshTTL: TimeInterval = 15 * 60
    static let continueStaleTTL: TimeInterval = 24 * 60 * 60
    enum ContinueCacheState: String { case fresh, stale, miss }
    static func continueCacheState(complete: Bool, fetchedAge: TimeInterval,
                                   modifiedAge: TimeInterval) -> ContinueCacheState {
        guard fetchedAge.isFinite, modifiedAge.isFinite, fetchedAge >= 0, modifiedAge >= 0 else { return .miss }
        let age = max(fetchedAge, modifiedAge)
        if age <= continueFreshTTL { return .fresh }
        return complete && age <= continueStaleTTL ? .stale : .miss
    }
    // Presentation freshness is not watch-state validity. Reopen/return
    // checks live even if a recent complete snapshot is available.
    static func continueNeedsLiveJob(opening: Bool, explicit: Bool, hasCache: Bool, stale: Bool) -> Bool {
        opening || explicit || !hasCache || stale
    }
    static func continueResumeArgument(_ resume: Int64, stale: Bool) -> String {
        stale ? "-1" : String(resume)
    }
    static func continueRequiresLiveResume(_ argument: String) -> Bool { ["-1", "-2"].contains(argument) }
    static func continuePlaybackArgument(next: Bool) -> String { next ? "-2" : "-1" }
    static func continueJobReusable(age: TimeInterval, completedAge: TimeInterval?,
                                    successful: Bool, refresh: Bool) -> Bool {
        guard age.isFinite, age >= 0 else { return false }
        if let completedAge {
            guard completedAge.isFinite, completedAge >= 0 else { return false }
            return !refresh || (successful && completedAge <= 5)
        }
        return age <= 120
    }
    // Resume and Next Up rows represent a specific episode, never a license
    // to silently retarget playback to another episode.
    static func continuePlaybackPositionAllowed(next: Bool, resume: Int64, played: Bool,
                                                episode: Bool, scopedMatch: Bool) -> Bool {
        if episode && !scopedMatch { return false }
        if resume > 0 { return true }
        return next && episode && !played
    }

    // Scoped Next Up excludes some active rewatches of already played episodes.
    // Match the first Resume entry in server order for the series, mirroring
    // mergedContinue's Resume-first series deduplication.
    static func continueResumeMember(_ items: [JellyfinItem], seriesID: String) -> JellyfinItem? {
        guard let series = try? AIOStreamsLink.normalizedID(seriesID) else { return nil }
        return items.first { item in
            guard item.Type == "Episode", let parent = item.SeriesId,
                  (try? AIOStreamsLink.normalizedID(item.Id)) != nil else { return false }
            return (try? AIOStreamsLink.normalizedID(parent)) == series
        }
    }

    // Keep the cooldown for paging/back, but a new launch gets one bounded
    // recovery chain rather than inheriting a failed launch's cooldown.
    static func continueShouldExpand(complete: Bool, refresh: Bool, lastAttempt: Date?,
                                     opening: Bool = false, now: Date = Date()) -> Bool {
        if refresh { return true } // Explicit ⌘2 retry bypasses the automatic cooldown.
        guard !complete else { return false }
        if opening { return true }
        guard let lastAttempt else { return true }
        let age = now.timeIntervalSince(lastAttempt)
        return age < 0 || age >= 30
    }

    // Rank by actual server watch activity, never release date. Next Up uses
    // the series anchor; Resume uses the playable item's own activity.
    // Rank before series dedupe: newer episode identity wins; Resume wins ties.
    static func boundedContinue(resume: [JellyfinItem], next: [JellyfinItem],
                                limit: Int = PreviewPreferences.defaultContinueLimit) -> (items: [JellyfinItem], nextIDs: Set<String>) {
        func date(_ value: String?) -> TimeInterval {
            guard let value else { return 0 }
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = f.date(from: value) { return d.timeIntervalSince1970 }
            f.formatOptions = [.withInternetDateTime]
            if let d = f.date(from: value) { return d.timeIntervalSince1970 }
            if value.count == 10, let d = f.date(from: value + "T00:00:00Z") { return d.timeIntervalSince1970 }
            return 0
        }
        let cap = PreviewPreferences.validContinueLimit(limit)
        let candidates = Array(resume.prefix(cap)).map { (item: $0, next: false) }
            + Array(next.prefix(cap)).map { (item: $0, next: true) }
        var ranked: [(item: JellyfinItem, next: Bool, order: Int, time: TimeInterval)] = []
        for (index, candidate) in candidates.enumerated() {
            let item = candidate.item
            let isNext = candidate.next
            let primary = date(isNext ? item.aiostreams?.showWatchedAt : item.UserData?.LastPlayedDate)
            let fallback = date(isNext ? item.UserData?.LastPlayedDate : item.aiostreams?.showWatchedAt)
            ranked.append((item, isNext, index, primary == 0 ? fallback : primary))
        }
        ranked.sort { lhs, rhs in
            lhs.time == rhs.time ? lhs.order < rhs.order : lhs.time > rhs.time
        }
        var seen = Set<String>()
        var items: [JellyfinItem] = []
        var nextIDs = Set<String>()
        for row in ranked {
            let keys = [row.item.Id, row.item.SeriesId ?? ""].filter { !$0.isEmpty }
                .map { $0.replacingOccurrences(of: "-", with: "").lowercased() }
            guard !keys.isEmpty, !keys.contains(where: { seen.contains($0) }) else { continue }
            seen.formUnion(keys)
            items.append(row.item)
            if row.next { nextIDs.insert(row.item.Id) }
            if items.count == cap { break }
        }
        return (items, nextIDs)
    }

    // A disappearing bounded Resume entry is not evidence of completion.
    // Suppress the old Next Up candidate until a later server query resolves it.
    static func continueSeriesKey(_ item: JellyfinItem) -> String? {
        guard let id = item.SeriesId, !id.isEmpty else { return nil }
        return id.replacingOccurrences(of: "-", with: "").lowercased()
    }
    static func continuePendingTransitions(previous: [JellyfinItem], current: [JellyfinItem],
                                           pending: [String: Date], observed: Date, nextStarted: Date?) -> [String: Date] {
        let active = Set(current.compactMap(continueSeriesKey))
        var result = pending.filter { key, date in
            !active.contains(key) && (nextStarted.map { $0 < date } ?? true)
        }
        for key in Set(previous.compactMap(continueSeriesKey)).subtracting(active) {
            result[key] = observed
        }
        return result
    }
    static func continueVisibleNext(_ next: [JellyfinItem], pending: [String: Date],
                                    nextStarted: Date?) -> [JellyfinItem] {
        next.filter { item in
            guard let key = continueSeriesKey(item), let changed = pending[key] else { return true }
            return nextStarted.map { $0 >= changed } ?? false
        }
    }

    // Server-committed watch state, without a full metadata lookup.
    struct ContinueEvent: Codable, Sendable {
        let ItemId: String
        let Played: Bool?
        let PlaybackPositionTicks: Int64?
        let PlayedPercentage: Double?
        let LastPlayedDate: String?
        let IsFavorite: Bool?
    }
    struct ContinueEventFrame: Decodable {
        struct Payload: Decodable {
            let UserId: String
            let UserDataList: [ContinueEvent]
        }
        let MessageType: String
        let Data: Payload?
    }
    static func continueEventDate(_ value: String?) -> Date? {
        guard let value else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = f.date(from: value) { return date }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: value)
    }
    static func continueEventIsOlder(_ event: ContinueEvent, than item: JellyfinItem) -> Bool {
        guard let incoming = continueEventDate(event.LastPlayedDate),
              let old = continueEventDate(item.UserData?.LastPlayedDate) else { return false }
        return incoming < old
    }
    static func continueEventItem(_ item: JellyfinItem, event: ContinueEvent) -> JellyfinItem? {
        guard !continueEventIsOlder(event, than: item),
              let ticks = event.PlaybackPositionTicks, ticks >= 0,
              let played = event.Played,
              ["Movie", "Episode"].contains(item.Type ?? ""),
              let id = try? AIOStreamsLink.normalizedID(item.Id),
              id == (try? AIOStreamsLink.normalizedID(event.ItemId)),
              let encoded = try? JSONEncoder().encode(item),
              var object = (try? JSONSerialization.jsonObject(with: encoded)) as? [String: Any] else { return nil }
        var user = object["UserData"] as? [String: Any] ?? [:]
        user["PlaybackPositionTicks"] = ticks
        user["Played"] = played
        if let date = event.LastPlayedDate { user["LastPlayedDate"] = date }
        if let favorite = event.IsFavorite { user["IsFavorite"] = favorite }
        user.removeValue(forKey: "PlayedPercentage")
        if let percentage = event.PlayedPercentage, percentage.isFinite, (0...100).contains(percentage) {
            user["PlayedPercentage"] = percentage
        } else if ticks > 0, let runtime = item.RunTimeTicks, runtime > 0 {
            user["PlayedPercentage"] = min(100, Double(ticks) / Double(runtime) * 100)
        }
        object["UserData"] = user
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(JellyfinItem.self, from: data)
    }

    struct ContinueDelta: Codable {
        let event: ContinueEvent
        let received: Date
        var item: JellyfinItem?
        var attempted: Date?
        var wasResume: Bool = false
        var acknowledged: Date? = nil
        var lastVerification: Date? = nil
    }

    // Pending deltas outlive the old five-minute TTL. Keep a bounded guard
    // after acknowledgement as well; a later bounded page may omit an item.
    static func continueOrderedEvents(_ events: [String: ContinueDelta], now: Date) -> [String] {
        events.filter { (0...86400).contains(now.timeIntervalSince($0.value.received)) }
            .sorted { a, b in
                if (a.value.acknowledged == nil) != (b.value.acknowledged == nil) {
                    return a.value.acknowledged == nil
                }
                if a.value.received == b.value.received { return a.key < b.key }
                return a.value.received > b.value.received
            }.map(\.key)
    }
    static func continueSameEvent(_ a: ContinueEvent, _ b: ContinueEvent) -> Bool {
        a.ItemId == b.ItemId && a.Played == b.Played
            && a.PlaybackPositionTicks == b.PlaybackPositionTicks
            && a.LastPlayedDate == b.LastPlayedDate
            && a.PlayedPercentage == b.PlayedPercentage && a.IsFavorite == b.IsFavorite
    }
    // A capped Resume page can omit a genuine rewatch. Its absence is only
    // a reason to ask for the exact item, never a reason to clear progress.
    static func continueNeedsVerification(_ id: String, delta: ContinueDelta,
                                          resumeIDs: Set<String>, started: Date) -> Bool {
        delta.acknowledged == nil && (delta.event.PlaybackPositionTicks ?? 0) > 0
            && started.timeIntervalSince(delta.received) >= 90
            && (delta.lastVerification.map { started.timeIntervalSince($0) >= 120 } ?? true)
            && !resumeIDs.contains(id)
            && (try? AIOStreamsLink.normalizedID(delta.event.ItemId)) == id
    }

    static func continueVerifiedCompletion(_ id: String, pending: ContinueDelta,
                                            current: ContinueDelta, item: JellyfinItem) -> Bool {
        guard pending.received == current.received, continueSameEvent(pending.event, current.event),
              current.acknowledged == nil, (current.event.PlaybackPositionTicks ?? 0) > 0,
              (try? AIOStreamsLink.normalizedID(item.Id)) == id,
              ["Episode", "Movie"].contains(item.Type ?? ""),
              item.UserData?.Played == true, item.UserData?.PlaybackPositionTicks == 0 else { return false }
        if let date = continueEventDate(item.UserData?.LastPlayedDate),
           let eventDate = continueEventDate(current.event.LastPlayedDate), date < eventDate { return false }
        return true
    }

    // Only raw, successful REST lanes whose requests began after the event
    // may acknowledge it. Absence from a capped page is never confirmation.
    // Strictly newer explicit item evidence supersedes an older delta.
    static func continueReconcileEvents(_ events: [String: ContinueDelta],
                                        resume: [JellyfinItem], resumeStarted: Date?,
                                        next: [JellyfinItem], nextStarted: Date?, now: Date)
        -> [String: ContinueDelta] {
        var result = events
        for (id, delta) in events {
            let rFresh = resumeStarted.map { $0 >= delta.received } ?? false
            let nFresh = nextStarted.map { $0 >= delta.received } ?? false
            let match: (JellyfinItem) -> Bool = { (try? AIOStreamsLink.normalizedID($0.Id)) == id }
            let r = rFresh ? resume.first(where: match) : nil
            let n = nFresh ? next.first(where: match) : nil
            let evidence = [r, n].compactMap { $0 }
            guard let date = continueEventDate(delta.event.LastPlayedDate) else { continue }
            if evidence.contains(where: { item in
                continueEventDate(item.UserData?.LastPlayedDate).map { $0 > date } ?? false
            }) {
                result.removeValue(forKey: id)
                continue
            }
            var updated = delta
            if updated.item == nil { updated.item = r ?? n }
            let series = updated.item.flatMap(continueSeriesKey)
            if (delta.event.PlaybackPositionTicks ?? 0) > 0, rFresh,
               let series, resume.contains(where: { other in
                   !match(other) && continueSeriesKey(other) == series
                    && (continueEventDate(other.UserData?.LastPlayedDate).map { $0 > date } ?? false)
               }) {
                result.removeValue(forKey: id)
                continue
            }
            let positive = (delta.event.PlaybackPositionTicks ?? 0) > 0
            let witness = positive ? r : n
            let nextConflict = next.contains { other in
                match(other) || (series.map { continueSeriesKey(other) == $0 } ?? false)
            }
            if updated.acknowledged == nil, rFresh, nFresh, let witness,
               continueEventDate(witness.UserData?.LastPlayedDate) == date,
               witness.UserData?.PlaybackPositionTicks == delta.event.PlaybackPositionTicks,
               witness.UserData?.Played == delta.event.Played,
               (!positive || !nextConflict), (positive || r == nil) {
                updated.acknowledged = now
            }
            result[id] = updated
        }
        return result
    }
    static func continueEventProjection(resume: [JellyfinItem], next: [JellyfinItem],
                                        events: [String: ContinueDelta], nextStarted: Date?, resumeStarted: Date? = nil)
        -> (resume: [JellyfinItem], next: [JellyfinItem], transition: Bool) {
        var r = resume, n = next
        var transition = false
        for (id, delta) in events.sorted(by: { $0.value.received < $1.value.received }) {
            let match: (JellyfinItem) -> Bool = { (try? AIOStreamsLink.normalizedID($0.Id)) == id }
            // Do not resurrect an acknowledged Resume item missing from a later
            // successful bounded page. Keep the guard for matching stale rows.
            if (delta.event.PlaybackPositionTicks ?? 0) > 0, let ack = delta.acknowledged,
               resumeStarted.map({ $0 > ack }) == true, !r.contains(where: match) { continue }
            guard let item = r.first(where: match) ?? n.first(where: match) ?? delta.item,
                  let updated = continueEventItem(item, event: delta.event) else { continue }
            let series = continueSeriesKey(item)
            let sameSeries: (JellyfinItem) -> Bool = { other in
                if match(other) { return true }
                guard let series else { return false }
                return continueSeriesKey(other) == series
            }
            if (delta.event.PlaybackPositionTicks ?? 0) > 0 {
                let newer = r.contains { other in sameSeries(other) && !match(other)
                    && continueEventIsOlder(delta.event, than: other) }
                if newer { continue }
                r.removeAll(where: sameSeries)
                r.insert(updated, at: 0)
                n.removeAll { other in
                    guard sameSeries(other) else { return false }
                    let oldQuery = nextStarted.map { $0 < delta.received } ?? true
                    let nextDate = continueEventDate(other.aiostreams?.showWatchedAt ?? other.UserData?.LastPlayedDate)
                    let eventDate = continueEventDate(delta.event.LastPlayedDate)
                    return oldQuery || match(other) || (nextDate.map { date in eventDate.map { $0 >= date } ?? true } ?? true)
                }
            } else {
                let wasResume = r.contains(where: match) || delta.wasResume
                r.removeAll(where: match)
                if delta.event.Played == true { n.removeAll(where: match) }
                if series != nil, wasResume || delta.event.Played == true,
                   nextStarted.map({ $0 < delta.received }) ?? true {
                    n.removeAll(where: sameSeries)
                    transition = true
                }
            }
        }
        r.sort {
            (continueEventDate($0.UserData?.LastPlayedDate) ?? .distantPast) >
            (continueEventDate($1.UserData?.LastPlayedDate) ?? .distantPast)
        }
        return (r, n, transition)
    }

    static func mergedContinue(resume: [JellyfinItem], next: [JellyfinItem]) -> [JellyfinItem] {
        boundedContinue(resume: resume, next: next).items
    }

    // A browse activation is not the same as an explicit Play action.
    // Movies outside Continue Watching must open the native add-on detail.
    static func browseActivation(kind: String, mode: String) -> String {
        if kind == "Episode" || (kind == "Movie" && ["resume", "next"].contains(mode)) { return "smart-resume" }
        if kind == "Movie" { return "hero" }
        return "open"
    }

    // All explicit Play and Sources actions share the same policy. Series
    // identity is resolved to a concrete episode in the request handler.
    static func explicitPlaybackRoute(itemID: String, kind: String, resume: String,
                                      view: String, context: String, selectSource: Bool = false) -> [String]? {
        guard ["Movie", "Episode", "Series"].contains(kind),
              (try? AIOStreamsLink.normalizedID(itemID)) != nil else { return nil }
        return [selectSource ? "sources" : "smart-resume", itemID, kind, resume, "", view, context]
    }

    // Fall back only to a complete series response, with verified membership
    // and actual user data. Never pick an unaired special or another series.
    static func seriesFallbackTarget(seriesID: String, page: JellyfinPage?) -> JellyfinItem? {
        guard let page, page.TotalRecordCount == page.Items.count else { return nil }
        let eligible = page.Items.filter { $0.UserData?.Played == false || resumeMS($0) > 0 }
        let ordered = eligible.sorted {
            let left = ($0.ParentIndexNumber ?? Int.max, $0.IndexNumber ?? Int.max)
            let right = ($1.ParentIndexNumber ?? Int.max, $1.IndexNumber ?? Int.max)
            return left < right
        }
        let resumable = ordered.filter { resumeMS($0) > 0 }.sorted {
            (continueEventDate($0.UserData?.LastPlayedDate) ?? .distantPast) >
            (continueEventDate($1.UserData?.LastPlayedDate) ?? .distantPast)
        }
        return seriesPlaybackTarget(seriesID: seriesID, candidates: resumable + ordered)
    }

    // Episode browser playback follows the same explicit-version policy as Continue Watching.
    // Keep the episode identity, resume offset and return route independent of the series.
    static func episodePlaybackRoute(itemID: String, kind: String, resume: String, context: String) -> [String]? {
        guard kind == "Episode", (try? AIOStreamsLink.normalizedID(itemID)) != nil else { return nil }
        return ["smart-resume", itemID, kind, resume, "", "episode", context]
    }

    // Resume position alone does not identify a previous stream. Never
    // substitute the first or a similarly named version for a missing one.
    static func rememberedPlayableVersion(_ remembered: String?, itemID: String, sources: [JellyfinMediaSource]) -> String? {
        guard let remembered, let version = try? AIOStreamsLink.normalizedID(remembered),
              sources.contains(where: { $0.explicitVersionID(itemID: itemID) == version }) else { return nil }
        return version
    }

    // Identity and playback targets are deliberately separate.
    // A scoped Next Up is authoritative for a series opened without an
    // explicit episode. Reject a wrong-series, completed or invalid result.
    static func seriesPlaybackTarget(seriesID: String, candidates: [JellyfinItem]) -> JellyfinItem? {
        guard let series = try? AIOStreamsLink.normalizedID(seriesID) else { return nil }
        return candidates.first { item in
            guard item.Type == "Episode", (!isWatched(item) || resumeMS(item) > 0), !isUnaired(item),
                  (item.ParentIndexNumber ?? 1) > 0,
                  (try? AIOStreamsLink.normalizedID(item.Id)) != nil,
                  let parent = item.SeriesId else { return false }
            return (try? AIOStreamsLink.normalizedID(parent)) == series
        }
    }

    static func restoredSelection(preferred: String, available: [String]) -> String? {
        available.contains(preferred) ? preferred : nil
    }

    static func detailID(_ item: JellyfinItem) -> String {
        if item.Type == "Episode", let series = item.SeriesId,
           let id = try? AIOStreamsLink.normalizedID(series) { return id }
        return item.Id
    }

    static func catalogGroup(_ item: JellyfinItem) -> String {
        switch item.CollectionType?.lowercased() {
        case "tvshows", "series": return "series"
        case "movies", "movie": return "movies"
        case "boxsets", "collections": return "collections"
        default: return "other"
        }
    }

    static func catalogGroupLabel(_ group: String) -> String {
        switch group {
        case "series": return "Series"
        case "movies": return "Movies"
        case "collections": return "Collections"
        default: return "Other"
        }
    }

    static func filteredCatalogs(_ items: [JellyfinItem], group: String, term: String, favorites: Set<String> = []) -> [JellyfinItem] {
        let words = term.split(whereSeparator: \.isWhitespace)
        var seen = Set<String>()
        return items.filter { item in
            let category = catalogGroup(item)
            guard group == "all" || group == category || (group == "favorites" && (try? AIOStreamsLink.normalizedID(item.Id)).map { favorites.contains($0) } == true) else { return false }
            let haystack = item.Name + " " + catalogGroupLabel(category) + " " + (item.CollectionType ?? "")
            guard words.allSatisfy({ haystack.localizedStandardContains(String($0)) }) else { return false }
            guard let id = try? AIOStreamsLink.normalizedID(item.Id) else { return false }
            return seen.insert(id).inserted
        }
    }

    // IDs only. No server URLs, credentials, catalog names or media metadata.
    // A separate stable hashed scope is supplied by the runtime.
    static func watchlistTarget(view: String, poster: [String], list: [String], detail: [String]) -> String? {
        let pair: [String]
        switch view {
        case "grid": pair = poster
        case "list": pair = list
        case "movie", "season", "hero", "info": pair = detail
        default: return nil
        }
        guard pair.count == 2, ["Movie", "Series"].contains(pair[1]) else { return nil }
        return try? AIOStreamsLink.normalizedID(pair[0])
    }

    static func favoriteIDs(_ raw: [String]) -> [String] {
        var seen = Set<String>()
        return Array(raw.compactMap { try? AIOStreamsLink.normalizedID($0) }
            .filter { seen.insert($0).inserted }.prefix(256))
    }

    static func toggleFavorite(_ id: String, in current: [String]) -> [String]? {
        guard let normalized = try? AIOStreamsLink.normalizedID(id) else { return nil }
        var ids = favoriteIDs(current)
        if let index = ids.firstIndex(of: normalized) { ids.remove(at: index) }
        else {
            guard ids.count < 256 else { return nil }
            ids.append(normalized)
        }
        return ids
    }

    static func favoriteFirst(_ items: [JellyfinItem], favorites: Set<String>) -> [JellyfinItem] {
        func pinned(_ item: JellyfinItem) -> Bool {
            (try? AIOStreamsLink.normalizedID(item.Id)).map { favorites.contains($0) } ?? false
        }
        return items.filter(pinned) + items.filter { !pinned($0) }
    }

    static func submittedSearch(_ raw: String) -> String? {
        let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.count >= 2 ? term : nil
    }

    static func searchReturnCommand(key: String, offset: String) -> [String]? {
        let parts = key.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, ["all", "movies", "series"].contains(String(parts[0])),
              submittedSearch(String(parts[1])) != nil,
              let start = Int(offset), (0...100_000).contains(start), start % 12 == 0 else { return nil }
        return ["back", "search", key, String(start)]
    }

    static func searchActionCommand(_ arguments: [String]) -> [String]? {
        if arguments.count == 2, arguments[0] == "submit",
           let term = submittedSearch(arguments[1]) { return ["search", term] }
        if arguments.count == 3, arguments[0] == "return" {
            return searchReturnCommand(key: arguments[1], offset: arguments[2])
        }
        return nil
    }

    static func launchCommand(query: String, home: String?) -> [String] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !term.isEmpty { return ["search", term] }
        switch PreviewPreferences.validHome(home) {
        case "catalogs": return ["catalogs", ""]
        case "watchlist": return ["watchlist"]
        case "favorites": return ["catalogs", "", "favorites"]
        default: return ["resume"]
        }
    }

    // Self-contained navigation context carried in the existing browse key.
    // Nested discoveries are bounded; no URLs, credentials or API payloads.
    struct FilmographyContext: Codable {
        let personID: String
        let name: String
        let originTitle: String
        let originItem: String
        let parentMode: String
        let parentKey: String
        let parentOffset: Int
        var filter: String
        let depth: Int

        var types: String { filter == "movies" ? "Movie" : filter == "series" ? "Series" : "Movie,Series" }
        func encoded() -> String? {
            guard let data = try? JSONEncoder().encode(self), data.count <= 24_000 else { return nil }
            return data.base64EncodedString()
        }
        static func decode(_ raw: String) -> Self? {
            guard raw.count <= 32_000, let bytes = Data(base64Encoded: raw),
                  let value = try? JSONDecoder().decode(Self.self, from: bytes),
                  ["all", "movies", "series"].contains(value.filter),
                  ["search", "catalog", "resume", "next", "watchlist", "filmography", "similar", ""].contains(value.parentMode),
                  (0...100_000).contains(value.parentOffset), (1...6).contains(value.depth),
                  (try? AIOStreamsLink.normalizedID(value.personID)) == value.personID,
                  (try? AIOStreamsLink.normalizedID(value.originTitle)) == value.originTitle,
                  (try? AIOStreamsLink.normalizedID(value.originItem)) == value.originItem else { return nil }
            return value
        }
    }

    // More Like This carries only bounded navigation identifiers, never media payloads.
    struct SimilarContext: Codable {
        let snapshot: String
        let originTitle: String
        let originItem: String
        let season: String
        let seasonOffset: Int
        let parentMode: String
        let parentKey: String
        let parentOffset: Int
        let depth: Int
        var originName: String? = nil

        var heading: String {
            guard let name = PreviewPresentation.sourceText(originName) else { return "More Like This" }
            return "More Like This · " + String(name.prefix(100))
        }

        func encoded() -> String? {
            guard let data = try? JSONEncoder().encode(self), data.count <= 24_000 else { return nil }
            return data.base64EncodedString()
        }
        static func decode(_ raw: String) -> Self? {
            guard raw.count <= 32_000, let bytes = Data(base64Encoded: raw),
                  let value = try? JSONDecoder().decode(Self.self, from: bytes),
                  UUID(uuidString: value.snapshot) != nil,
                  ["search", "catalog", "resume", "next", "watchlist", "filmography", "similar", ""].contains(value.parentMode),
                  (0...100_000).contains(value.parentOffset), (0...100_000).contains(value.seasonOffset),
                  (1...6).contains(value.depth),
                  (try? AIOStreamsLink.normalizedID(value.originTitle)) == value.originTitle,
                  (try? AIOStreamsLink.normalizedID(value.originItem)) == value.originItem,
                  value.season.isEmpty || (try? AIOStreamsLink.normalizedID(value.season)) == value.season else { return nil }
            return value
        }
    }
    // All poster grids use the accepted 4.12 cache-first progressive policy.
    // Never schedule progressive work for stale requests or list views.
    static func progressivePosterArtwork(grid: Bool, currentRequest: Bool, mode: String) -> Bool {
        grid && currentRequest
    }
    static func similarInitialSelection(preferred: String, available: [String]) -> String? {
        if !preferred.isEmpty && available.contains(preferred) { return preferred }
        return available.first
    }

    static func similarSearchDown(view: String, mode: String, loading: Bool, help: Bool) -> String? {
        view == "grid" && mode == "similar" && !loading && !help ? "similarRefresh" : nil
    }
    static func searchFocusTarget(view: String, mode: String, loading: Bool = false, help: Bool = false) -> String {
        if loading { return "sourceCancel" }
        if help { return "shortcutDone" }
        return view == "grid" && mode == "similar" ? "similarSearch" : "search"
    }
    // Columns mirror the static native DataView layouts in build.py.
    static let collectionColumns = ["posters": 6, "results": 1, "catalogRows": 2, "sourceRows": 1, "seasonGrid": 6, "heroRows": 1]
    static func collectionTopUIDs(_ collection: String, available: [String]) -> String {
        guard let columns = collectionColumns[collection] else { return "" }
        return available.prefix(columns).joined(separator: "|")
    }
    static func collectionBottomUIDs(_ collection: String, available: [String]) -> String {
        guard let columns = collectionColumns[collection], !available.isEmpty else { return "" }
        let count = (available.count - 1) % columns + 1
        return available.suffix(count).joined(separator: "|")
    }
    static func collectionBottomTarget(view: String, collection: String, selected: String,
                                       bottomUIDs: String, loading: Bool, help: Bool,
                                       seasonsEnabled: Bool = true, previous: Bool = false, next: Bool = false) -> String? {
        guard !loading, !help else { return nil }
        let expected = ["grid": "posters", "list": "results", "catalogPicker": "catalogRows", "source": "sourceRows",
                        "season": "seasonGrid", "hero": "heroRows"]
        guard expected[view] == collection else { return nil }
        let atBottom = bottomUIDs.isEmpty || (!selected.isEmpty && bottomUIDs.split(separator: "|").contains(where: { String($0) == selected }))
        guard atBottom else { return collection }
        if collection == "heroRows" {
            return seasonsEnabled ? "heroSeasonBack" : (previous ? "heroPrevious" : (next ? "heroNext" : "back"))
        }
        return "back"
    }
    // Fixed order shared with the generated shortcut arguments. Flags retain
    // native hidden/enabled state across partial updates (e.g. diagnostics).
    static let migratedSecondaryControls: Set<String> = ["details", "desktop", "sources", "watchToggle", "catalogFavorite"]
    static let migratedDetailControls: Set<String> = ["heroSources", "heroDesktop", "heroEpisodeSources", "episodeDesktop"]

    static let secondaryDynamicControls = ["details", "desktop", "sources", "watchToggle", "personProfile",
        "searchAll", "searchMovies", "searchShows", "catalogFavorite", "sourceFilter", "sourceFilterClear",
        "previousPage", "nextPage", "diagnosticCopy", "heroSeasonBack"]
    static func secondaryBlocked(_ packed: String) -> Set<String>? {
        let flags = packed.components(separatedBy: "|")
        guard flags.count == secondaryDynamicControls.count * 2,
              flags.allSatisfy({ $0 == "0" || $0 == "1" }) else { return nil }
        return Set(secondaryDynamicControls.enumerated().compactMap { index, id in
            flags[index * 2] == "1" || flags[index * 2 + 1] == "1" ? id : nil
        })
    }
    static func secondaryTarget(view: String, mode: String, origin: String, direction: String,
                                content: String, blocked: Set<String>, previous: Bool, next: Bool,
                                loading: Bool = false, help: Bool = false, footerReturn: String = "") -> String? {
        if loading { return "sourceCancel" }
        if help { return "shortcutDone" }
        let search = view == "grid" && mode == "similar" ? "similarSearch" : "search"
        let browse = ["grid", "list"].contains(view)
        let toolbar = ["resume", "catalogs", "watchlist", "pinnedCatalogs", "moreActions", "settingsButton"]
            .filter { !blocked.contains($0) }
        var categories: [String] = []
        if view == "grid" && ["search", "filmography"].contains(mode) {
            categories = ["searchAll", "searchMovies", "searchShows"]
            if mode == "filmography" { categories.append("personProfile") }
        } else if view == "catalogPicker" {
            categories = ["cat-all", "cat-series", "cat-movies", "cat-collections", "cat-other", "cat-favorites"]
        }
        categories = categories.filter { !blocked.contains($0) }
        var footer = ["back"]
        if browse || view == "season" {
            if previous && !blocked.contains("previousPage") { footer.append("previousPage") }
            if next && !blocked.contains("nextPage") { footer.append("nextPage") }
        }
        footer.append("shortcutHelp")
        let fallback = contentFocusTarget(view: view, preferred: content)
        let body = blocked.contains(fallback) ? search : fallback
        func horizontal(_ group: [String], from: String) -> String? {
            guard let index = group.firstIndex(of: from) else { return group.first }
            let i = index + (direction == "left" ? -1 : 1)
            return group.indices.contains(i) ? group[i] : from
        }
        if origin == "header" {
            if view == "source" { return "sourceRefresh" }
            if view == "settings" { return "settingBrowse" }
            if view == "hero" { return !blocked.contains("heroSeasonBack") ? "heroSeasonBack" : (previous ? "heroPrevious" : (next ? "heroNext" : body)) }
            if view == "grid" && mode == "similar" { return "similarRefresh" }
            return categories.first ?? toolbar.first
        }
        if origin == "footer" { return "back" }
        // Search and toolbar occupy the same physical top row.
        if origin == search && direction == "right" { return toolbar.first }
        if toolbar.contains(origin) {
            if direction == "up" { return origin }
            if direction == "down" {
                if view == "grid" && mode == "similar" { return "similarRefresh" }
                if view == "catalogPicker" { return "catalogFilter" }
                if view == "source" { return "sourceRefresh" }
                return categories.first ?? body
            }
            if direction == "left" && origin == toolbar.first { return search }
            return horizontal(toolbar, from: origin)
        }
        if view == "catalogPicker" {
            if origin == "catalogFilter", direction == "right" { return origin }
            if origin == "catalogFavorite" { return "catalogFilter" }
        }
        if categories.contains(origin) {
            if direction == "up" {
                if view == "catalogPicker" {
                    return "catalogFilter"
                }
                return search
            }
            if direction == "down" { return ["search", "similarSearch", "catalogFilter"].contains(body) ? "back" : body }
            return horizontal(categories, from: origin)
        }
        if footer.contains(origin) {
            if direction == "up" {
                return secondaryRestoration(view: view, mode: mode, previousFocus: footerReturn, content: body,
                    blocked: blocked, previous: previous, next: next)
            }
            if direction == "down" { return origin }
            return horizontal(footer, from: origin)
        }
        if view == "source" && ["sourceFilter", "sourceNative", "sourceFilterClear"].contains(origin) {
            if direction == "up" { return search }
            if direction == "down" { return body == "sourceRows" ? body : "back" }
            if origin == "sourceFilter", direction == "right" {
                return blocked.contains("sourceFilterClear") ? "sourceNative" : "sourceFilterClear"
            }
            if origin == "sourceNative" && direction == "left" {
                if !blocked.contains("sourceFilterClear") { return "sourceFilterClear" }
                return blocked.contains("sourceFilter") ? "sourceNative" : "sourceFilter"
            }
            if origin == "sourceFilterClear" { return direction == "left" && !blocked.contains("sourceFilter") ? "sourceFilter" : "sourceNative" }
        }
        if view == "hero" {
            let episodeFooter = (blocked.contains("heroSeasonBack") ? [] : ["heroSeasonBack"]) + (previous ? ["heroPrevious"] : []) + (next ? ["heroNext"] : [])
            if episodeFooter.contains(origin) {
                if direction == "up" { return "heroRows" }
                if direction == "down" { return "back" }
                return horizontal(episodeFooter, from: origin)
            }
        }
        if view == "settings" {
            let left = ["settingBrowse", "settingDetail", "settingHome", "settingPinOrder", "settingCWLimit"]
            let right = ["settingPrefetch", "settingSearch", "settingTimings", "settingEpisodeIMDb"]
            let cache = ["clearMetadata", "clearArtwork"]
            let diagnostic = ["diagnosticRun", "diagnosticCopy", "settingsDone"].filter { !blocked.contains($0) }
            for (column, other, cacheTarget, leftSide) in [(left, right, cache[0], true), (right, left, cache[1], false)] {
                if let i = column.firstIndex(of: origin) {
                    if direction == "up" { return i == 0 ? search : column[i - 1] }
                    if direction == "down" { return i + 1 == column.count ? cacheTarget : column[i + 1] }
                    if direction == (leftSide ? "right" : "left") { return other[min(i, other.count - 1)] }
                    return origin
                }
            }
            if let i = cache.firstIndex(of: origin) {
                if direction == "up" { return i == 0 ? left.last : right.last }
                if direction == "down" { return diagnostic[min(i, diagnostic.count - 1)] }
                return horizontal(cache, from: origin)
            }
            if let i = diagnostic.firstIndex(of: origin) {
                if direction == "up" { return cache[min(i, cache.count - 1)] }
                if direction == "down" { return "back" }
                return horizontal(diagnostic, from: origin)
            }
        }
        return nil
    }
    static func collectionUpTarget(view: String, mode: String, collection: String,
                                   selected: String, topUIDs: String, loading: Bool, help: Bool) -> String? {
        guard !loading, !help else { return nil }
        let expected = ["grid": "posters", "list": "results", "catalogPicker": "catalogRows", "source": "sourceRows"]
        guard expected[view] == collection else { return nil }
        let firstRow = selected.isEmpty || topUIDs.split(separator: "|").contains { String($0) == selected }
        if !firstRow { return collection }
        switch collection {
        case "posters": return mode == "similar" ? "similarRefresh" : "search"
        case "results": return "search"
        case "catalogRows": return "catalogFilter"
        case "sourceRows": return "sourceRefresh"
        default: return nil
        }
    }
    static func collectionDownTarget(view: String, collection: String, hasRows: Bool,
                                     loading: Bool, help: Bool, mode: String = "") -> String? {
        guard !loading, !help else { return nil }
        switch (view, collection) {
        case ("catalogPicker", "catalogRows"), ("source", "sourceRows"): return hasRows ? collection : "back"
        case ("grid", "posters") where mode == "similar": return hasRows ? collection : "back"
        default: return nil
        }
    }
    // Validate a previously focused secondary control against current screen
    // visibility and paging state before restoring it after Help or Footer.
    static func secondaryRestoration(view: String, mode: String, previousFocus: String,
                                     content: String, blocked: Set<String>, previous: Bool, next: Bool) -> String {
        let similar = view == "grid" && mode == "similar"
        let search = similar ? "similarSearch" : "search"
        let browse = ["grid", "list"].contains(view)
        var allowed: Set<String> = [search, "resume", "catalogs", "watchlist", "pinnedCatalogs", "moreActions", "settingsButton", "back", "shortcutHelp"]
        if browse || view == "season" {
            if previous { allowed.insert("previousPage") }
            if next { allowed.insert("nextPage") }
        }
        if view == "grid" && ["search", "filmography"].contains(mode) {
            allowed.formUnion(["searchAll", "searchMovies", "searchShows"])
            if mode == "filmography" { allowed.insert("personProfile") }
        }
        if view == "catalogPicker" {
            allowed.formUnion(["catalogFilter", "cat-all", "cat-series", "cat-movies", "cat-collections", "cat-other", "cat-favorites"])
        }
        if similar { allowed.insert("similarRefresh") }
        if view == "hero" {
            allowed.insert("heroSeasonBack")
            if previous { allowed.insert("heroPrevious") }
            if next { allowed.insert("heroNext") }
            if content == "heroRows" { allowed.insert("episodePlay") }
        }
        let restored = restoredFocus(view: view, previous: previousFocus, content: content)
        if restored == previousFocus && !["search", "similarSearch", "similarRefresh"].contains(previousFocus) {
            allowed.insert(restored)
        }
        if allowed.contains(previousFocus), !blocked.contains(previousFocus) { return previousFocus }
        if ["search", "similarSearch", "similarRefresh"].contains(content) {
            return similar && content == "similarRefresh" ? content : search
        }
        return blocked.contains(content) ? search : contentFocusTarget(view: view, preferred: content)
    }
    static func collectionHeaderFromSearch(view: String) -> String? {
        switch view {
        case "catalogPicker": return "catalogFilter"
        case "source": return "sourceRefresh"
        default: return nil
        }
    }
    static func similarFocus(view: String, mode: String, direction: String, hasRows: Bool, loading: Bool, help: Bool) -> String? {
        guard similarSearchDown(view: view, mode: mode, loading: loading, help: help) != nil else { return nil }
        switch direction {
        case "up": return "search"
        case "down": return hasRows ? "posters" : "similarRefresh"
        default: return nil
        }
    }
    static func similarRefreshCommand(_ arguments: [String]) -> [String]? {
        guard arguments.count == 7, arguments[0] == "grid", arguments[1] == "similar",
              SimilarContext.decode(arguments[2]) != nil, arguments[5] != "1", arguments[6] != "1" else { return nil }
        return ["similar-refresh"] + arguments
    }
    // Normalize both begin and load to the same existing route.
    // Pure menu planning: no network or mutation on open. Every route uses
    // the selected IDs captured at open time, not an Alfred live selection.
    struct ContextMenuEntry: Equatable {
        let title: String
        let route: [String]
    }
    static func menuProbeResult(cellID: String, selectedID: String) -> String {
        guard let cell = try? AIOStreamsLink.normalizedID(cellID) else { return "NO CELL DATA" }
        guard let selected = try? AIOStreamsLink.normalizedID(selectedID) else { return "NO SELECTION" }
        return cell == selected ? "MATCH" : "DIFFERENT"
    }

    static func cellMenuView(_ target: String) -> String? {
        ["posters": "grid", "results": "list", "heroRows": "hero",
         "seasonGrid": "season", "catalogRows": "catalogPicker"][target]
    }

    // Cell UID is mandatory. Never substitute the keyboard selection.
    static func cellMenuEntries(_ a: [String], target: String, uid: String, selection: String) -> [ContextMenuEntry] {
        guard [35, 43].contains(a.count), cellMenuView(target) == a[2], a[3] != "1", a[4] != "1",
              let clicked = try? AIOStreamsLink.normalizedID(uid) else { return [] }
        let indexes = ["posters": 8, "results": 13, "heroRows": 18, "seasonGrid": 33, "catalogRows": 29]
        guard let index = indexes[target], (try? AIOStreamsLink.normalizedID(a[index])) == clicked else { return [] }
        if target == "seasonGrid" {
            guard (try? AIOStreamsLink.normalizedID(a[22])) != nil else { return [] }
            return [.init(title: "Open Season", route: ["hero-season", a[22], clicked, a[25]])]
        }
        return contextMenuEntries(a).map { entry in
            if ["watch-toggle", "catalog-favorite"].contains(entry.route.first ?? "") {
                return .init(title: entry.title, route: entry.route + [selection])
            }
            if ["media-state", "catalog-state"].contains(entry.route.first ?? "") {
                return .init(title: entry.title, route: Array(entry.route.dropLast()) + [selection])
            }
            return entry
        }
    }

    static func acceptsCellMenu(view: String, expectedView: String, loading: String, help: String, uid: String, expectedUID: String) -> Bool {
        guard view == expectedView, loading != "1", help != "1",
              let clicked = try? AIOStreamsLink.normalizedID(uid),
              let expected = try? AIOStreamsLink.normalizedID(expectedUID) else { return false }
        return clicked == expected
    }

    static func allowsSeriesWatchMutation(view: String, kind: String) -> Bool {
        kind == "Series" && ["grid", "list", "season"].contains(view)
    }

    static func titleStateOperation(kind: String, flag: String) -> String? {
        switch kind {
        case "favorite": return flag == "1" ? "favorite-remove" : (flag == "0" ? "favorite-add" : "favorite-check")
        case "watched": return flag == "1" ? "unwatched" : (flag == "0" ? "watched" : "watch-check")
        default: return nil
        }
    }

    static func contextMenuEntries(_ a: [String]) -> [ContextMenuEntry] {
        guard [35, 43, 44].contains(a.count), a[3] != "1", a[4] != "1" else { return [] }
        let view = a[2], mode = a[5]
        let detail = [a[22], a[23]]
        let target = [a[25], a[26], a[27]]
        let episode = [a[18], a[19], a[20]]
        let selected = view == "grid" ? Array(a[8...11]) : Array(a[13...16])
        let title = view == "grid" ? a[12] : a[17]
        var result: [ContextMenuEntry] = []
        func add(_ title: String, _ route: [String]) { result.append(.init(title: title, route: route)) }
        func valid(_ id: String) -> Bool { (try? AIOStreamsLink.normalizedID(id)) != nil }
        let watched = a.count >= 43 ? a[view == "grid" ? 35 : (view == "list" ? 37 : (view == "hero" ? 39 : 42))] : ""
        let favoriteFlag = a.count >= 43 ? a[view == "grid" ? 36 : (view == "list" ? 38 : 40)] : ""
        let pinned = a.count >= 43 ? a[41] : ""
        func favorite(_ id: String, _ kind: String) {
            guard valid(id), ["Movie", "Series", "Episode"].contains(kind) else { return }
            guard ["0", "1"].contains(favoriteFlag) else {
                // Missing metadata must not remove the user's access to Favorites.
                // Read the actual state before presenting an explicit mutation.
                state("Favorites…", "favorite-check", id, kind)
                return
            }
            state(favoriteFlag == "1" ? "Remove from Favorites" : "Add to Favorites",
                  favoriteFlag == "1" ? "favorite-remove" : "favorite-add", id, kind)
        }
        // Explicit state changes target the clicked media, not the keyboard selection.
        func state(_ label: String, _ operation: String, _ id: String, _ kind: String) {
            guard valid(id) else { return }
            add(label, ["media-state", operation, view, id, kind, mode, a[6], a[7], a[22], view == "season" ? a[33] : a[34], a[24], id])
        }
        func playedActions(_ id: String, _ kind: String) {
            guard ["Movie", "Episode", "Series"].contains(kind) else { return }
            guard ["0", "1"].contains(watched) else {
                if kind == "Series" || kind == "Movie" { state("Watch State…", "watch-check", id, kind) }
                return
            }
            let label = kind == "Series" ? (watched == "1" ? "Mark Series Unwatched…" : "Mark Series Watched…") : (watched == "1" ? "Mark Unwatched" : "Mark Watched")
            state(label, watched == "1" ? "unwatched" : "watched", id, kind)
        }
        switch view {
        case "grid", "list":
            guard valid(selected[0]), ["Movie", "Episode", "Series"].contains(selected[1]) else { return [] }
            if let play = explicitPlaybackRoute(itemID: selected[0], kind: selected[1], resume: selected[2], view: view, context: title),
               let sources = explicitPlaybackRoute(itemID: selected[0], kind: selected[1], resume: selected[2], view: view, context: title, selectSource: true) {
                let label = selected[1] == "Series" ? "Play Next Episode" : moviePlaybackLabel(resume: Int64(selected[2]) ?? 0, watched: watched == "1")
                add(label, play)
                add("Select Source…", sources)
            }
            add(selected[1] == "Movie" ? "View Details" : "Open Series", ["hero"] + selected)
            add("Open in Desktop", ["details"] + selected)
            favorite(selected[0], selected[1])
            playedActions(selected[0], selected[1])
            // Shelf membership, not the visible resume offset, grants dismissal.
            if ["resume", "next"].contains(mode) {
                state("Remove from Continue Watching", "dismiss", selected[0], selected[1])
            }
        case "movie", "season":
            guard valid(detail[0]), ["Movie", "Series"].contains(detail[1]) else { return [] }
            if valid(target[0]), ["Movie", "Episode"].contains(target[1]) {
                let targetWatched = target[1] == "Movie" ? watched == "1" : (a.count == 44 && a[43] == "1")
                let label = moviePlaybackLabel(resume: Int64(target[2]) ?? 0, watched: targetWatched)
                add(label, ["smart-resume"] + target + ["", view, a[28]])
                add("Select Source…", ["sources"] + target + ["", view, a[28]])
            }
            if view == "season", valid(a[33]) {
                add("Open Selected Season", ["hero-season", detail[0], a[33], target[0]])
            }
            add("Info", ["hero-info", detail[0]])
            add("Open in Desktop", ["details", detail[0], detail[1], "0", ""])
            favorite(detail[0], detail[1])
            playedActions(detail[0], detail[1])
        case "hero":
            guard valid(episode[0]), valid(detail[0]), ["Episode", "Unaired"].contains(episode[1]) else { return [] }
            if episode[1] == "Episode" {
                add(moviePlaybackLabel(resume: Int64(episode[2]) ?? 0, watched: watched == "1") + " Episode", ["hero-row", detail[0]] + episode + [a[21]])
                add("Select Source…", ["sources"] + episode + ["", "episode", a[21]])
                add("Open in Desktop", ["details"] + episode + [""])
            }
            if episode[1] == "Episode" {
                playedActions(episode[0], episode[1])
                state("Mark Watched Until Here", "watched-up-to", episode[0], episode[1])
            }
        case "catalogPicker":
            guard valid(a[29]), !a[30].isEmpty else { return [] }
            add("Open Catalog", ["catalog", a[29], a[30]])
            if ["0", "1"].contains(pinned) {
                add(pinned == "1" ? "Unpin Catalog" : "Pin Catalog",
                    ["catalog-state", view, a[29], a[31], a[32], pinned == "1" ? "0" : "1", a[29]])
            }
        default: break
        }
        return result
    }

    static func contextualRefreshCommand(_ a: [String]) -> [String]? {
        guard [14, 31].contains(a.count), a[5] != "1", a[6] != "1" else { return nil }
        if a[0] == "source" {
            guard !a[7].isEmpty, ["Movie", "Episode"].contains(a[8]) else { return nil }
            return ["source-refresh", a[0]] + Array(a[7...13])
        }
        if a[0] == "grid", a[1] == "similar" {
            return similarRefreshCommand(Array(a.prefix(7)))
        }
        guard a.count == 31 else { return nil }
        switch a[0] {
        case "grid", "list":
            guard ["search", "catalog", "resume", "next", "watchlist", "filmography"].contains(a[1]) else { return nil }
            if a[1] == "filmography", FilmographyContext.decode(a[2]) == nil { return nil }
            if ["search", "catalog"].contains(a[1]), a[2].isEmpty { return nil }
        case "season", "movie":
            guard (try? AIOStreamsLink.normalizedID(a[16].isEmpty ? a[15] : a[16])) != nil else { return nil }
        case "hero", "info":
            guard (try? AIOStreamsLink.normalizedID(a[15])) != nil else { return nil }
        case "person-profile":
            guard FilmographyContext.decode(a[24]) != nil else { return nil }
        case "catalogPicker", "settings": break
        default: return nil
        }
        return ["screen-refresh"] + a
    }
    // Prioritize all visible images, then watch metadata, then lookahead.
    static func posterJobPriority(visible: Bool, metadataOnly: Bool) -> Int {
        visible ? (metadataOnly ? 1 : 0) : 2
    }

    static func posterBatchLimit(phase: Int) -> Int { phase == 0 ? 6 : 4 }

    static func refreshIndicatorText(_ command: [String]) -> String? {
        switch command.first {
        case "source-refresh": return "Refreshing sources…"
        case "similar-refresh": return "Refreshing recommendations…"
        case "screen-refresh":
            return command.count > 1 && command[1] == "settings" ? "Refreshing settings…" : "Refreshing…"
        default: return nil
        }
    }

    static func discoveryDepth(mode: String, key: String) -> Int {
        if mode == "similar" { return SimilarContext.decode(key)?.depth ?? 6 }
        if mode == "filmography" { return FilmographyContext.decode(key)?.depth ?? 6 }
        return 0
    }
    static func similarPage(_ items: [JellyfinItem], offset: Int) -> JellyfinPage {
        let bounded = Array(items.prefix(50))
        return JellyfinPage(Items: Array(bounded.dropFirst(max(0, offset)).prefix(12)), TotalRecordCount: bounded.count)
    }

    // On refresh, keep the selected identity even if its rank moved to another page.
    // If removed, stay on the nearest valid page; never select an unrelated UID explicitly.
    static func similarRefreshOffset(_ items: [JellyfinItem], previousOffset: Int, selected: String) -> Int {
        let bounded = Array(items.prefix(50))
        if !selected.isEmpty, let index = bounded.firstIndex(where: {
            (try? AIOStreamsLink.normalizedID($0.Id)) == selected
        }) { return index / 12 * 12 }
        let last = max(0, bounded.count - 1) / 12 * 12
        return min(last, max(0, previousOffset) / 12 * 12)
    }

    // Credit pages can contain fewer resolved titles than the requested limit.
    static func filmographyHasNext(offset: Int, total: Int?, returned: Int, limit: Int = 12) -> Bool {
        guard offset >= 0, limit > 0, offset <= 100_000 - limit else { return false }
        return total.map { offset + limit < $0 } ?? (returned >= limit)
    }

    static func personFields(_ item: JellyfinItem) -> [(String, String)] {
        var fields: [(String, String)] = []
        if let value = item.Overview, !value.isEmpty { fields.append(("Biography", value)) }
        if let value = item.PremiereDate, !value.isEmpty { fields.append(("Born", String(value.prefix(10)))) }
        if let value = item.EndDate, !value.isEmpty { fields.append(("Died", String(value.prefix(10)))) }
        if let value = item.ProductionLocations, !value.isEmpty { fields.append(("Birthplace", value.joined(separator: ", "))) }
        for external in item.ExternalUrls ?? [] {
            guard let label = external.Name, ["IMDb", "TMDB"].contains(label), let url = external.Url,
                  let parts = URLComponents(string: url), parts.scheme == "https",
                  ["www.imdb.com", "www.themoviedb.org", "themoviedb.org"].contains(parts.host ?? ""),
                  parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil else { continue }
            fields.append((label, url))
        }
        return fields
    }

    static let creditRailLimit = 8

    static func credits(_ item: JellyfinItem, actors: Bool) -> [JellyfinPerson] {
        var seen = Set<String>()
        return (item.People ?? []).filter { person in
            let type = person.Type?.lowercased() ?? ""
            let isActor = ["actor", "gueststar"].contains(type)
            guard isActor == actors, !type.isEmpty,
                  let name = person.Name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            let identity = person.Id ?? name.lowercased()
            return seen.insert(identity).inserted
        }
    }

    static func cast(_ item: JellyfinItem) -> [JellyfinPerson] {
        Array(credits(item, actors: true).prefix(creditRailLimit))
    }

    static func crew(_ item: JellyfinItem) -> [JellyfinPerson] {
        Array(credits(item, actors: false).prefix(creditRailLimit))
    }

    // A single ordered set of keyboard zones. Empty rails never receive focus.
    static func infoZones(view: String, cast: String, crew: String, field: String) -> [String] {
        var zones = ["search"]
        if view == "info" {
            if !cast.isEmpty { zones.append("castRows") }
            if !crew.isEmpty { zones.append("crewRows") }
        }
        if view == "person-profile" { zones.append("profilePortrait") }
        if !field.isEmpty { zones += ["infoRows", "infoReader"] }
        return zones
    }

    // Window-level fallback for native editors whose first responder may
    // sit outside the scoped view's shortcut routing.
    static func detailActionNeighbor(view: String, current: String, direction: String, playable: Bool) -> String? {
        let controls: [String]
        switch view {
        case "season", "movie":
            controls = playable ? ["heroPlay", "heroFavorite", "heroWatched", "heroMore", "heroSimilar"] : ["heroFavorite", "heroWatched", "heroMore", "heroSimilar"]
        case "hero":
            controls = ["episodePlay", "episodeOverview"]
        default: return nil
        }
        // Vertical transitions are explicit: do not use stale contentFocus.
        // Keep the selected season/episode unchanged when moving to actions.
        if ["season", "movie"].contains(view), current == "search", direction == "down" {
            return controls.first
        }
        if view == "season", current == "seasonGrid", direction == "up" {
            return controls.first
        }
        if direction == "down", controls.contains(current) && current != "episodeOverview" {
            if view == "season" { return "seasonGrid" }
            if view == "hero" || view == "movie" { return "back" }
            return nil
        }
        guard let index = controls.firstIndex(of: current), ["left", "right"].contains(direction) else { return nil }
        let next = index + (direction == "left" ? -1 : 1)
        return controls.indices.contains(next) ? controls[next] : nil
    }

    static func windowTabTarget(view: String, current: String, content: String,
                                loading: Bool, help: Bool, cast: String, crew: String, field: String) -> String {
        if loading { return "sourceCancel" }
        if help { return "shortcutDone" }
        if ["info", "person-profile"].contains(view) {
            let zones = infoZones(view: view, cast: cast, crew: crew, field: field)
            return infoTabCycle(zones, from: zones.contains(current) ? current : "search")
        }
        let next = ["posters": "search", "results": "search", "seasonGrid": "heroMore",
                    "heroRows": "episodePlay", "heroMore": "search", "heroPlay": "search", "heroFavorite": "search", "heroWatched": "search",
                    "episodePlay": "episodeOverview", "episodeOverview": "search", "catalogRows": "catalogFilter", "sourceRows": "sourceFilter"]
        if current != "search", let target = next[current] { return target }
        return contentFocusTarget(view: view, preferred: content)
    }

    static func infoTabCycle(_ zones: [String], from: String) -> String {
        infoNextZone(zones, from: from, backwards: false, wrap: true)
    }

    static func infoNextZone(_ zones: [String], from: String, backwards: Bool, wrap: Bool = false) -> String {
        guard let index = zones.firstIndex(of: from), !zones.isEmpty else { return zones.first ?? "search" }
        let next = index + (backwards ? -1 : 1)
        if zones.indices.contains(next) { return zones[next] }
        return wrap ? (backwards ? zones.last! : zones.first!) : from
    }

    static func extraInfo(_ item: JellyfinItem) -> [(String, String)] {
        // Hero already presents ratings, genres and title facts. Only the
        // full synopsis and additional metadata belong on the Info screen.
        let excluded = Set(["Ratings", "Genres"])
        var rows = detailRows(item).filter { !excluded.contains($0.0) }
        // Do not repeat individual actors; the five-credit rail owns cast.
        let personTypes = Set((item.People ?? []).map { $0.Type ?? "Cast & Crew" })
        rows.removeAll { personTypes.contains($0.0) }
        let directors = (item.People ?? []).filter { $0.Type == "Director" }.compactMap(\.Name)
        if !directors.isEmpty { rows.append(("Director", Array(directors.prefix(5)).joined(separator: ", "))) }
        // Keep the complete provider list copyable, even if a very long set
        // cannot fit in the single-line hero at its actual available width.
        let ratings = ratingBadges(item).map(\.fullText)
        if !ratings.isEmpty { rows.append(("All ratings", ratings.joined(separator: " · "))) }
        return rows
    }

    // Each logical field has one selection and one original value. The
    // scrollable native reader wraps text without splitting or truncation.
    static func infoCopyRows(_ fields: [(String, String)]) -> [[String: String]] {
        fields.filter { !$0.1.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .enumerated().map { index, field in
                ["uid": "info-\(index)", "infoLabel.text": field.0,
                 "copyLabel": field.0, "copyValue": field.1]
            }
    }

    static func infoCopyText(title: String, fields: [(String, String)]) -> String {
        ([title] + fields.map { "\($0.0): \($0.1)" }).joined(separator: "\n\n")
    }

    // AIOStreams aggregates Played/PlayedPercentage over aired episodes.
    // A continuing or unknown-status show can be caught up, not confirmed finished.
    static func seriesCaughtUp(_ item: JellyfinItem) -> Bool {
        guard item.Type == "Series", (item.UserData?.UnplayedItemCount ?? 0) == 0 else { return false }
        return item.UserData?.Played == true ||
            (item.UserData?.UnplayedItemCount == 0 && item.UserData?.PlayedPercentage == 100)
    }

    static func seriesCompleted(_ item: JellyfinItem, hasUnaired: Bool = false) -> Bool {
        guard seriesCaughtUp(item), !hasUnaired else { return false }
        let status = item.Status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return ["ended", "canceled", "cancelled"].contains(status)
    }

    static func seriesWatchLabel(_ item: JellyfinItem, hasUnaired: Bool = false) -> String? {
        guard seriesCaughtUp(item) else { return nil }
        return seriesCompleted(item, hasUnaired: hasUnaired) ? "✓ Watched" : "Caught up"
    }

    static func isWatched(_ item: JellyfinItem) -> Bool {
        if item.Type == "Series" { return seriesCompleted(item) }
        // An aired-only Season aggregate cannot prove full planned completion.
        // Season artwork uses verified seasonTotalProgress instead.
        if item.Type == "Season" { return false }
        return ["Movie", "Series", "Episode"].contains(item.Type ?? "") && item.UserData?.Played == true
    }

    // Desktop progressOf: aggregate series/season percentage is supplied
    // by AIOStreams; never divide episode counts by a season count.
    // Playback percentage uses the individual episode/movie, not its artwork owner.
    static func progressPercent(_ item: JellyfinItem) -> Int? {
        let kind = item.Type ?? ""
        guard ["Movie", "Episode", "Series", "Season"].contains(kind) else { return nil }
        if kind == "Season" { return seasonTotalProgress(item) }
        if isWatched(item) { return 100 }
        // Aired-only 100% does not establish planned episode progress.
        if kind == "Series" && seriesCaughtUp(item) { return nil }
        if let pct = item.UserData?.PlayedPercentage, pct.isFinite, pct > 0 {
            if kind == "Series" && pct >= 100 { return nil }
            return pct >= 100 ? 100 : min(99, max(1, Int(pct.rounded())))
        }
        guard ["Movie", "Episode"].contains(kind),
              let pos = item.UserData?.PlaybackPositionTicks, pos > 0,
              let runtime = item.RunTimeTicks, runtime > 0 else { return nil }
        let pct = min(100, Double(pos) / Double(runtime) * 100)
        return pos >= runtime ? 100 : min(99, max(1, Int(pct.rounded())))
    }

    // Presentation-only completion; never writes or changes Jellyfin watch state.
    static func artworkComplete(_ item: JellyfinItem) -> Bool {
        if item.Type == "Series" { return seriesCompleted(item) }
        return progressPercent(item) == 100
    }

    static func artworkProgress(_ item: JellyfinItem) -> Int? {
        // Watched history and an active movie/episode rewatch are independent.
        if ["Movie", "Episode"].contains(item.Type ?? ""), isWatched(item), resumeMS(item) > 0 {
            if let position = item.UserData?.PlaybackPositionTicks, let runtime = item.RunTimeTicks, runtime > 0, position < runtime {
                return min(99, max(1, Int((100 * Double(position) / Double(runtime)).rounded())))
            }
            if let percent = item.UserData?.PlayedPercentage, percent.isFinite, percent > 0, percent < 100 {
                return min(99, max(1, Int(percent.rounded())))
            }
            return nil
        }
        guard !artworkComplete(item), let percent = progressPercent(item), percent > 0, percent <= 100 else { return nil }
        return percent
    }

    // Only complete, unique episode metadata with known aired watch state
    // can establish a planned denominator. Future episodes never count as watched.
    struct EpisodeWatchSummary: Codable, Sendable, Equatable {
        let total: Int
        let watched: Int
        let unaired: Int
        var remaining: Int { total - unaired - watched }
        var waiting: Bool { unaired > 0 && remaining == 0 }
        var percent: Int {
            if watched == total { return 100 }
            if watched == 0 { return 0 }
            return min(99, max(1, Int((100 * Double(watched) / Double(total)).rounded())))
        }
    }

    static func episodeWatchSummary(_ episodes: [JellyfinItem]) -> EpisodeWatchSummary? {
        guard !episodes.isEmpty, episodes.allSatisfy({ $0.Type == "Episode" }),
              Set(episodes.map(\.Id)).count == episodes.count else { return nil }
        let aired = episodes.filter { !isUnaired($0) }
        guard aired.allSatisfy({ $0.UserData?.Played != nil }) else { return nil }
        return EpisodeWatchSummary(total: episodes.count, watched: aired.filter { $0.UserData?.Played == true }.count,
                                   unaired: episodes.count - aired.count)
    }

    // Season 0 is Specials, not main-story progress. Keep the unfiltered
    // helper for season cards, including the Specials season itself.
    static func seriesWatchSummary(_ episodes: [JellyfinItem]) -> EpisodeWatchSummary? {
        guard !episodes.isEmpty, episodes.allSatisfy({ $0.Type == "Episode" && $0.ParentIndexNumber != nil }),
              Set(episodes.map(\.Id)).count == episodes.count else { return nil }
        return episodeWatchSummary(episodes.filter { ($0.ParentIndexNumber ?? 0) > 0 })
    }

    static func needsSeriesWatchSummary(_ item: JellyfinItem) -> Bool {
        // Provider aggregates may contain specials even when partially watched.
        // Enrich visible series with watch data, not just caught-up series.
        item.Type == "Series" && item.UserData != nil
    }

    static func seriesArtworkComplete(_ item: JellyfinItem, summary: EpisodeWatchSummary?) -> Bool {
        guard item.Type == "Series", let summary, summary.total > 0, summary.watched == summary.total else { return false }
        let status = item.Status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        return ["ended", "canceled", "cancelled"].contains(status)
    }

    // Continue Watching represents the show visually, but its playback
    // identity remains the episode. Never promote the episode tick to a show tick.
    static func needsContinueSeriesCompletion(_ episode: JellyfinItem) -> Bool {
        episode.Type == "Episode" && (isWatched(episode) || episode.ParentIndexNumber == 0)
            && episode.SeriesId.flatMap { try? AIOStreamsLink.normalizedID($0) } != nil
    }

    static func continuePosterComplete(_ item: JellyfinItem, seriesComplete: Bool?) -> Bool {
        if item.Type == "Episode" { return needsContinueSeriesCompletion(item) && seriesComplete == true }
        return artworkComplete(item)
    }

    static func continuePosterProgress(_ item: JellyfinItem, seriesComplete: Bool?) -> Int? {
        if item.Type == "Episode", continuePosterComplete(item, seriesComplete: seriesComplete) { return nil }
        return artworkProgress(item)
    }

    static func continueEpisodeSubtitle(_ item: JellyfinItem, next: Bool) -> String {
        let resume = resumeMS(item)
        let state: String? = resume > 0 ? "▶ " + durationLabel(resume)
            : (isWatched(item) ? "Replay" : (next ? "Next" : nil))
        return [item.ProductionYear.map(String.init), episodeCode(item), state].compactMap { $0 }.joined(separator: " · ")
    }

    static func verifiedSeriesWatchLabel(_ item: JellyfinItem, summary: EpisodeWatchSummary?) -> String? {
        guard item.Type == "Series", let summary else { return nil }
        if seriesArtworkComplete(item, summary: summary) { return "✓ Watched" }
        if summary.watched > 0 && summary.remaining == 0 { return "Caught up" }
        if summary.unaired == summary.total { return "Unaired" }
        return nil
    }

    static func verifiedSeriesPosterSubtitle(_ item: JellyfinItem, summary: EpisodeWatchSummary?, hasArtwork: Bool) -> String {
        let year = item.ProductionYear.map(String.init)
        if let label = verifiedSeriesWatchLabel(item, summary: summary),
           !(hasArtwork && seriesArtworkComplete(item, summary: summary)) {
            return [label, year].compactMap { $0 }.joined(separator: " · ")
        }
        return [year, item.Type].compactMap { $0 }.joined(separator: " · ")
    }

    static func caughtUpArtworkProgress(_ item: JellyfinItem, episodes: [JellyfinItem]? = nil, hasUnaired: Bool = false) -> Int? {
        guard seriesCaughtUp(item), !seriesCompleted(item, hasUnaired: hasUnaired),
              let episodes, let summary = seriesWatchSummary(episodes), summary.percent > 0 else { return nil }
        return summary.percent
    }

    // Numeric badges take priority. The clock occupies the same badge slot;
    // never show it merely because a series is continuing.
    static func watchBadge(_ item: JellyfinItem, summary: EpisodeWatchSummary? = nil) -> (text: String?, clock: Bool) {
        if let summary {
            if summary.remaining > 0 { return (summary.remaining > 99 ? "99+" : String(summary.remaining), false) }
            return (nil, summary.waiting)
        }
        if item.Type == "Season", let total = item.ChildCount, total > 0,
           item.UserData?.UnplayedItemCount == 0, item.UserData?.PlayedPercentage == 0 { return (nil, true) }
        // A series aggregate is not a verified regular-episode count.
        if item.Type == "Series" { return (nil, false) }
        return (unwatchedBadge(item), false)
    }

    static func seasonWatchSummary(_ item: JellyfinItem, episodes: [JellyfinItem]?) -> EpisodeWatchSummary? {
        guard let episodes, let number = item.IndexNumber, let total = item.ChildCount, total > 0 else { return nil }
        let members = episodes.filter { $0.Type == "Episode" && $0.ParentIndexNumber == number }
        guard members.count == total else { return nil }
        return episodeWatchSummary(members)
    }

    static func resumeMS(_ item: JellyfinItem) -> Int64 {
        guard ["Movie", "Episode"].contains(item.Type ?? "") else { return 0 }
        // A watched playable item can have a separate active rewatch position.
        if item.Type == "Episode", isUnaired(item) { return 0 }
        if isWatched(item) {
            guard let ticks = item.UserData?.PlaybackPositionTicks, ticks > 0 else { return 0 }
            if let runtime = item.RunTimeTicks, runtime > 0, ticks >= runtime { return 0 }
        }
        return item.UserData?.resumeMilliseconds ?? 0
    }

    static func moviePlaybackLabel(resume: Int64, watched: Bool) -> String {
        resume == -1 || resume == -2 ? "Play (check watch state)" : (resume > 0 ? "Resume" : (watched ? "Replay" : "Play"))
    }

    static func movieDetailPlaybackLabel(resume: Int64, watched: Bool) -> String {
        let label = moviePlaybackLabel(resume: resume, watched: watched)
        return resume > 0 ? label + " · " + durationLabel(resume) : label
    }

    static func durationLabel(_ ms: Int64) -> String {
        let seconds = max(0, ms / 1000)
        if seconds == 0 { return "<1s" }
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m" }
        return "\(seconds / 3600)h\(String(format: "%02d", Int(seconds / 60 % 60)))m"
    }

    static func episodeCode(_ item: JellyfinItem) -> String? {
        guard item.Type == "Episode", let season = item.ParentIndexNumber,
              let episode = item.IndexNumber else { return nil }
        return String(format: "S%02dE%02d", season, episode)
    }

    struct RatingBadge {
        let source: String
        let icon: String?
        let value: String
        let fullText: String
    }

    static let heroRatingSlots = 12
    // Fit as many badges as the row actually accommodates. Reserve space for
    // the explicit Info hint only when not every rating can be displayed.
    static func heroRatingCount(widths: [Double], budget: Double, hintWidth: Double,
                                spacing: Double = 6) -> Int {
        let maximum = min(widths.count, heroRatingSlots)
        for count in (0...maximum).reversed() {
            let remaining = count < widths.count
            let used = widths.prefix(count).reduce(0, +)
                + Double(max(0, count - 1)) * spacing
                + (remaining ? hintWidth + (count > 0 ? spacing : 0) : 0)
            if used <= budget { return count }
        }
        return 0
    }

    static func ratingBadges(_ item: JellyfinItem) -> [RatingBadge] {
        let icons: Set<String> = ["imdb", "trakt", "tmdb", "tomatoes", "tomatoesAudience", "metacritic", "letterboxd", "mal"]
        let names = ["imdb": "IMDb", "trakt": "Trakt", "tmdb": "TMDB",
                     "tomatoes": "RT", "tomatoesAudience": "RT Audience",
                     "metacritic": "Metacritic", "letterboxd": "Letterboxd",
                     "mal": "MAL", "rogerebert": "Roger Ebert"]
        var badges: [RatingBadge] = []
        var seen = Set<String>()
        for score in item.aiostreams?.ratings ?? [] {
            guard let source = score.source, let value = score.value, let scale = score.scale,
                  value.isFinite, scale.isFinite, scale > 0, value >= 0, value <= scale,
                  seen.insert(source).inserted else { continue }
            let share = value / scale
            let label = names[source] ?? source
            let number: String
            switch source {
            case "imdb", "mal": number = String(format: "%.1f", share * 10)
            case "letterboxd": number = String(format: "%.1f", share * 5) + "/5"
            case "metacritic": number = String(Int((share * 100).rounded()))
            case "trakt", "tmdb", "tomatoes", "tomatoesAudience":
                number = "\(Int((share * 100).rounded()))%"
            default: number = "\(String(format: "%.1f", value))/\(String(format: "%g", scale))"
            }
            var icon: String? = icons.contains(source) ? source : nil
            if share < 0.6 && (source == "tomatoes" || source == "tomatoesAudience") { icon = source + "Rotten" }
            badges.append(RatingBadge(source: source, icon: icon, value: number, fullText: label + " " + number))
        }
        if badges.isEmpty {
            for score in scores(item) {
                badges.append(RatingBadge(source: "fallback", icon: nil, value: score, fullText: score))
            }
        }
        return badges
    }

    static func episodeRelease(_ item: JellyfinItem, now: Date = Date()) -> String {
        guard let raw = item.PremiereDate, raw.count >= 10 else { return "Release date unavailable" }
        let day = String(raw.prefix(10))
        let input = DateFormatter()
        input.locale = Locale(identifier: "en_US_POSIX")
        input.timeZone = TimeZone(secondsFromGMT: 0)
        input.dateFormat = "yyyy-MM-dd"
        guard let date = input.date(from: day), input.string(from: date) == day else { return "Release date unavailable" }
        let output = DateFormatter()
        output.locale = Locale(identifier: "en_US_POSIX")
        output.timeZone = TimeZone(secondsFromGMT: 0)
        output.dateFormat = "d MMM yyyy"
        return (day > input.string(from: now) ? "Airs " : "Aired ") + output.string(from: date)
    }

    static func episodeOverview(_ item: JellyfinItem) -> String {
        let summary = (item.Overview ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return summary.isEmpty ? "No episode synopsis available." : summary
    }

    static func episodePreviewFacts(_ item: JellyfinItem) -> String {
        var facts = [episodeRelease(item)]
        if let ticks = item.RunTimeTicks, ticks > 0 { facts.append(durationLabel(ticks / 10_000)) }
        if let cert = item.OfficialRating, !cert.isEmpty { facts.append(cert) }
        return facts.joined(separator: " · ")
    }

    // Only the detail rails explicitly preselect a row on entry. Keep
    // browse/home click semantics unchanged.
    static func initialClickArm(target: String, uid: String) -> String {
        guard ["seasonGrid", "heroRows"].contains(target),
              !uid.isEmpty, !["null", "(null)"].contains(uid.lowercased()) else { return "" }
        return target + "|" + uid
    }

    static func acceptsClick(previous: String, target: String, uid: String) -> Bool {
        guard ["results", "posters", "heroRows", "seasonGrid", "catalogRows"].contains(target),
              !uid.isEmpty, !["null", "(null)"].contains(uid.lowercased()) else { return false }
        return previous == target + "|" + uid
    }

    static func unwatchedBadge(_ item: JellyfinItem) -> String? {
        guard ["Series", "Season"].contains(item.Type ?? ""),
              !artworkComplete(item),
              let remaining = item.UserData?.UnplayedItemCount, remaining > 0 else { return nil }
        return remaining > 99 ? "99+" : String(remaining)
    }

    static func episodeRowProgress(_ item: JellyfinItem) -> Double? {
        artworkProgress(item).map { Double($0) / 100 }
    }

    static func episodeRating(_ item: JellyfinItem) -> String {
        guard let score = item.CommunityRating, score.isFinite, score > 0, score <= 10 else { return "" }
        return String(format: "★ %.1f", score)
    }

    // UI Studio temporary local display assumption, not provider provenance.
    // Default off for general Jellyfin servers. No new metadata requests.
    static func assumedIMDbEpisodeValue(_ item: JellyfinItem, enabled: Bool) -> String? {
        guard enabled, item.Type == "Episode", let score = item.CommunityRating,
              score.isFinite, score > 0, score <= 10 else { return nil }
        // Do not replace any explicitly supplied multi-provider metadata with an assumption.
        guard item.aiostreams?.ratings?.isEmpty != false else { return nil }
        return String(format: "%.1f", score)
    }

    static func isUnaired(_ item: JellyfinItem, now: Date = Date()) -> Bool {
        guard item.Type == "Episode" else { return false }
        if item.LocationType?.lowercased() == "virtual" { return true }
        guard let raw = item.PremiereDate else { return false }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = parser.date(from: raw) { return date > now }
        parser.formatOptions = [.withInternetDateTime]
        if let date = parser.date(from: raw) { return date > now }
        if raw.count == 10, let date = parser.date(from: raw + "T00:00:00Z") { return date > now }
        return false
    }

    static func episodeState(_ item: JellyfinItem) -> String {
        if isUnaired(item) { return "Unaired" }
        if resumeMS(item) > 0 {
            return (artworkComplete(item) ? "✓ Watched · " : "") + "▶ Resume " + durationLabel(resumeMS(item))
        }
        if artworkComplete(item) { return "✓ Watched" }
        return item.UserData?.Played == nil ? "Watch state unknown" : "Unwatched"
    }

    static func episodeActionLabel(_ item: JellyfinItem) -> String {
        if isUnaired(item) { return "Not aired yet" }
        let resume = resumeMS(item)
        let verb = moviePlaybackLabel(resume: resume, watched: isWatched(item))
        let label = episodeCode(item).map { verb + " " + $0 } ?? verb
        return resume > 0 ? label + " · " + durationLabel(resume) : label
    }

    // Episode previews have their own landscape-first artwork policy. The
    // series/season/poster grid policy remains unchanged.
    struct EpisodeArtworkCandidate: Codable, Hashable, Sendable {
        let id: String
        let kind: String
        let tag: String?
    }
    static func episodeArtworkPlans(_ items: [JellyfinItem], seriesID: String) -> [String: [EpisodeArtworkCandidate]] {
        let series = try? AIOStreamsLink.normalizedID(seriesID)
        func tag(_ value: String?) -> String? {
            guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return value
        }
        func candidate(_ id: String?, _ kind: String, _ rawTag: String?) -> EpisodeArtworkCandidate? {
            guard let id, (try? AIOStreamsLink.normalizedID(id)) != nil, let value = tag(rawTag) else { return nil }
            return .init(id: id, kind: kind, tag: value)
        }
        func sameSeries(_ item: JellyfinItem) -> Bool {
            guard let series else { return false }
            guard let parent = item.SeriesId else { return true }
            return (try? AIOStreamsLink.normalizedID(parent)) == series
        }
        let siblings = items.filter { $0.Type == "Episode" && sameSeries($0) }
        let sharedBackdrop = siblings.compactMap {
            candidate($0.ParentBackdropItemId, "Backdrop", $0.ParentBackdropImageTags?.first)
        }.first
        let sharedPoster = siblings.compactMap {
            candidate(series, "Primary", $0.SeriesPrimaryImageTag)
        }.first
        var plans: [String: [EpisodeArtworkCandidate]] = [:]
        for item in items where item.Type == "Episode" {
            guard (try? AIOStreamsLink.normalizedID(item.Id)) != nil else { continue }
            var candidates: [EpisodeArtworkCandidate] = []
            var seen = Set<EpisodeArtworkCandidate>()
            func add(_ value: EpisodeArtworkCandidate?) {
                if let value, seen.insert(value).inserted { candidates.append(value) }
            }
            // Keep the legacy untagged episode cache/request path for
            // providers that serve an image without advertising a tag.
            add(candidate(item.Id, "Primary", item.ImageTags?["Primary"])
                ?? .init(id: item.Id, kind: "Primary", tag: nil))
            add(candidate(item.Id, "Backdrop", item.BackdropImageTags?.first))
            if sameSeries(item) {
                add(candidate(item.ParentBackdropItemId, "Backdrop", item.ParentBackdropImageTags?.first))
                add(sharedBackdrop)
                add(candidate(series, "Primary", item.SeriesPrimaryImageTag))
                add(sharedPoster)
                // Some providers omit all inherited image tags. Try only the
                // verified series ID, not a different episode's artwork.
                if sharedBackdrop == nil && sharedPoster == nil, let series {
                    add(.init(id: series, kind: "Backdrop", tag: nil))
                    add(.init(id: series, kind: "Primary", tag: nil))
                }
            }
            plans[item.Id] = candidates
        }
        return plans
    }
    // A cached series fallback is ready to display, but must not suppress
    // hydration of known episode-specific artwork.
    static func episodeArtworkNeedsHydration(itemID: String, candidates: [EpisodeArtworkCandidate],
                                             cached: Set<EpisodeArtworkCandidate>) -> Bool {
        guard let best = candidates.first(where: { cached.contains($0) }) else { return !candidates.isEmpty }
        // A known episode image may replace a cached fallback. Do not
        // repeatedly probe an unadvertised image while shared art is ready.
        return candidates.prefix(while: { $0 != best }).contains { $0.id == itemID && $0.tag != nil }
    }
    static func episodeFacts(_ item: JellyfinItem, hasArtwork: Bool) -> String {
        var facts: [String] = []
        if let ticks = item.RunTimeTicks, ticks > 0 { facts.append("◷ " + durationLabel(ticks / 10_000)) }
        if let cert = item.OfficialRating, !cert.isEmpty { facts.append(cert) }
        if isWatched(item), !hasArtwork { facts.append("✓ Watched") }
        if resumeMS(item) > 0 { facts.append("▶ " + durationLabel(resumeMS(item))) }
        else if item.UserData?.Played == nil { facts.append("Watch state unknown") }
        return facts.joined(separator: " · ")
    }

    static func watchlistBadge(_ item: JellyfinItem) -> String {
        item.UserData?.IsFavorite == true && ["Movie", "Series"].contains(item.Type ?? "") ? " · ♥" : ""
    }

    static func compactPosterSubtitle(_ item: JellyfinItem, hasArtwork: Bool) -> String {
        guard hasArtwork, isWatched(item) else { return posterSubtitle(item) }
        let rewatch = ["Movie", "Episode"].contains(item.Type ?? "") && resumeMS(item) > 0 ? "▶ " + durationLabel(resumeMS(item)) : nil
        return [item.ProductionYear.map(String.init), item.Type == "Episode" ? episodeCode(item) : item.Type, rewatch]
            .compactMap { $0 }.joined(separator: " · ")
    }

    static func sourceText(_ value: String?) -> String? {
        guard let value else { return nil }
        let clean = value.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        guard !clean.isEmpty, !clean.contains("://"), !clean.lowercased().contains("token="),
              !clean.lowercased().contains("api_key=") else { return nil }
        return String(clean.prefix(300))
    }

    // Preserve provider ordering and spelling, but deduplicate known language
    // aliases (e.g. Russian / rus). Do not conflate Mandarin and Cantonese.
    static func sourceLanguages(_ raw: [String?]) -> String {
        let groups = [
            ["en", "eng", "english"], ["ru", "rus", "russian"],
            ["fr", "fra", "fre", "french"], ["cs", "ces", "cze", "czech"],
            ["vi", "vie", "vietnamese"], ["ja", "jpn", "japanese"],
            ["ko", "kor", "korean"], ["de", "deu", "ger", "german"],
            ["es", "spa", "spanish"], ["it", "ita", "italian"],
            ["pt", "por", "portuguese"], ["th", "tha", "thai"],
            ["yue", "cantonese"], ["cmn", "mandarin"], ["zh", "zho", "chi", "chinese"]
        ]
        var seen = Set<String>()
        return raw.compactMap(sourceText).filter { value in
            let key = value.lowercased()
            let canonical = groups.first(where: { $0.contains(key) })?.first ?? key
            return seen.insert(canonical).inserted
        }.joined(separator: " · ")
    }

    // Focus restoration is scoped to controls belonging to the active screen.
    // No server access or navigation occurs just to change keyboard focus.
    static func contentFocusTarget(view: String, preferred: String = "") -> String {
        let targets = [
            "grid": ["posters", "search", "similarRefresh", "similarSearch"], "list": ["results", "search"],
            "hero": ["heroRows", "episodePlay", "episodeOverview", "search"],
            "season": ["seasonGrid", "heroPlay", "heroFavorite", "heroWatched", "heroMore", "heroSimilar", "search"],
            "movie": ["heroPlay", "heroFavorite", "heroWatched", "heroMore", "heroSimilar", "search"],
            "catalogPicker": ["catalogRows", "catalogFilter"],
            "source": ["sourceRows", "sourceFilter", "sourceNative", "sourceRefresh", "sourceFilterClear"],
            "settings": ["settingBrowse", "settingDetail", "settingPrefetch", "clearMetadata", "clearArtwork", "settingSearch", "settingHome", "settingTimings", "settingPinOrder", "settingEpisodeIMDb", "settingCWLimit", "diagnosticRun", "diagnosticCopy", "settingsDone"],
            "info": ["castRows", "crewRows", "infoRows", "infoReader", "search"], "person-profile": ["profilePortrait", "infoRows", "infoReader", "search"]
        ]
        let choices = targets[view] ?? ["search"]
        return choices.contains(preferred) ? preferred : choices[0]
    }

    static func restoredFocus(view: String, previous: String, content: String) -> String {
        if previous == "search" { return "search" }
        let fallback = contentFocusTarget(view: view, preferred: content)
        if previous.isEmpty { return fallback }
        let validated = contentFocusTarget(view: view, preferred: previous)
        // If an unavailable list was replaced with an empty-state control,
        // never send focus back into that list.
        if ["posters", "results", "heroRows", "catalogRows", "sourceRows", "infoRows"].contains(validated),
           validated != fallback { return fallback }
        return validated == previous ? validated : fallback
    }

    // Use only fields returned by PlaybackInfo, never infer tracks from a filename.
    static func sourceColumns(_ source: JellyfinMediaSource) -> [String] {
        let ext = source.aiostreams
        let streams = source.MediaStreams ?? []
        let video = streams.first { $0.Type?.lowercased() == "video" }
        let audio = streams.filter { $0.Type?.lowercased() == "audio" }
        let subs = streams.filter { $0.Type?.lowercased() == "subtitle" }
        func joined(_ raw: [String?]) -> String {
            var seen = Set<String>()
            return raw.compactMap(sourceText).filter { seen.insert($0.lowercased()).inserted }.joined(separator: " · ")
        }
        var pictureFields: [String?] = [ext?.resolution ?? video?.Height.map { "\($0)p" },
                                       ext?.quality, ext?.encode ?? video?.Codec?.uppercased()]
        pictureFields += (ext?.visualTags ?? []).map { Optional($0) }
        let picture = joined(pictureFields)
        var soundFields: [String?] = (ext?.audioTags ?? []).map { Optional($0) }
        soundFields += (ext?.audioChannels ?? []).map { Optional($0) }
        if let channels = audio.first?.Channels { soundFields.append("\(channels) ch") }
        soundFields.append(audio.first?.Codec?.uppercased())
        let sound = joined(soundFields)
        var languageFields: [String?] = (ext?.languages ?? []).map { Optional($0) }
        languageFields += audio.map { $0.Language }
        let languages = sourceLanguages(languageFields)
        let subtitles = sourceLanguages(subs.map { $0.Language })
        let subText = subs.isEmpty ? "Not reported" : "\(subs.count) " + (subs.count == 1 ? "track" : "tracks") + (subtitles.isEmpty ? "" : " · " + subtitles)
        let bytes = (ext?.size).flatMap { $0.isFinite && $0 > 0 ? ByteCountFormatter.string(fromByteCount: Int64(min($0, 9e15)), countStyle: .file) : nil }
        let provider = joined([ext?.addon, ext?.service, bytes, ext?.cached == true ? "⚡ Cached" : nil])
        return [picture.isEmpty ? "Not reported" : picture,
                sound.isEmpty ? "Not reported" : sound,
                languages.isEmpty ? "Not reported" : languages, subText, provider]
    }

    // Swap whole artwork/content groups, retaining their child state for
    // cancellation, failure and Back. Late artwork updates only touch children.
    static func sourceLoadingVisibility(active: Bool) -> [String: [String: Bool]] {
        [
            "normalBackdropLayer": ["hidden": active],
            "normalContentLayer": ["hidden": active],
            "loadingBackdropLayer": ["hidden": !active],
            "sourceLoading": ["hidden": !active]
        ]
    }

    // nil means the action does not actually request playable sources.
    // Indexes match build.py's direct, dispatch and context-key action payloads.
    static func sourceLoadingTitle(_ command: [String]) -> String? {
        func title(_ id: String, _ kind: String, _ value: String) -> String? {
            guard !id.isEmpty, ["Movie", "Episode", "Series"].contains(kind) else { return nil }
            if kind == "Series", (try? AIOStreamsLink.normalizedID(id)) == nil { return nil }
            let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return clean.isEmpty ? (kind == "Episode" ? "Selected episode" : (kind == "Series" ? "Selected series" : "Selected movie")) : clean
        }
        switch command.first {
        case "browse-open":
            guard [7, 8].contains(command.count), browseActivation(kind: command[2], mode: command[5]) == "smart-resume" else { return nil }
            return title(command[1], command[2], command[6])
        case "hero-row":
            guard command.count == 6, episodePlaybackRoute(itemID: command[2], kind: command[3], resume: command[4], context: command[5]) != nil else { return nil }
            return title(command[2], command[3], command[5])
        case "sources", "smart-resume":
            guard command.count == 7 else { return nil }
            return title(command[1], command[2], command[6])
        case "source-refresh":
            guard [7, 8, 9].contains(command.count), command[1] == "source" else { return nil }
            return title(command[2], command[3], command[6])
        case "dispatch":
            guard command.count == 13, command[1] == "sources" else { return nil }
            if command[2] == "grid" { return title(command[7], command[8], command[12]) }
            if command[2] == "list" { return title(command[3], command[4], command[11]) }
            return nil
        case "context-key":
            guard [29, 30].contains(command.count) else { return nil }
            if command[1] == "play", command[2] == "hero" {
                guard episodePlaybackRoute(itemID: command[13], kind: command[14], resume: command[15], context: command[17]) != nil else { return nil }
                return title(command[13], command[14], command[17])
            }
            guard ["play", "sources"].contains(command[1]) else { return nil }
            switch command[2] {
            case "grid": return title(command[8], command[9], command[12])
            case "list": return title(command[3], command[4], command[7])
            case "hero": return title(command[13], command[14], command[17])
            case "season", "movie": return title(command[18], command[19], command[21])
            default: return nil
            }
        default: return nil
        }
    }

    // Match the same guarded command shapes used by sourceLoadingTitle.
    static func sourceLoadingItemID(_ command: [String]) -> String? {
        guard sourceLoadingTitle(command) != nil else { return nil }
        let raw: String
        switch command.first {
        case "sources", "smart-resume", "browse-open": raw = command[1]
        case "hero-row": raw = command[2]
        case "source-refresh": raw = command[2]
        case "dispatch": raw = command[2] == "grid" ? command[7] : command[3]
        case "context-key":
            switch command[2] {
            case "grid": raw = command[8]
            case "list": raw = command[3]
            case "hero": raw = command[13]
            case "season", "movie": raw = command[18]
            default: return nil
            }
        default: return nil
        }
        return try? AIOStreamsLink.normalizedID(raw)
    }

    static func isSourceLoadingBack(_ command: [String]) -> Bool {
        [19, 20, 21].contains(command.count) && command[0] == "navigate-back" && (command.count == 21 ? command[19] : command.last) == "1"
    }

    // The logo replaces the title, not the episode or release-year context.
    // Match an episode/year boundary rather than splitting a title containing " · ".
    static func sourceLogoSubtitle(_ context: String) -> String {
        if let range = context.range(of: #" · S[0-9]+E[0-9]+(?: · |$)"#, options: .regularExpression) {
            return String(context[range.lowerBound...].dropFirst(3))
        }
        if let range = context.range(of: #" · [0-9]{4}$"#, options: .regularExpression) {
            return String(context[range.lowerBound...].dropFirst(3))
        }
        return ""
    }

    static func sourceContext(_ item: JellyfinItem) -> String {
        if item.Type == "Episode" {
            return [item.SeriesName, episodeCode(item), item.Name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
        return [item.Name, item.ProductionYear.map(String.init)].compactMap { $0 }.joined(separator: " · ")
    }

    // Explicit Back selection wins; an initial visit follows the same
    // episode used by Play/Resume. Manual page navigation must not snap back.
    static func preferredSeasonIndex(_ seasons: [JellyfinItem], explicitID: String,
                                     episode: JellyfinItem?, manualPage: Bool) -> Int? {
        if !explicitID.isEmpty, let index = seasons.firstIndex(where: {
            (try? AIOStreamsLink.normalizedID($0.Id)) == explicitID
        }) { return index }
        guard !manualPage, let number = episode?.ParentIndexNumber else { return nil }
        return seasons.firstIndex { $0.IndexNumber == number }
    }


    struct SeasonRailCard {
        let id: String
        let name: String
        let progress: String
        let extra: String
        let badge: String
        let image: String
    }

    // Only a fragment from this render, with a known UID, may reach the native runtime.
    static func seasonRailEvent(_ url: String, token: String, ids: String) -> (kind: String, id: String)? {
        guard UUID(uuidString: token) != nil, let hash = url.lastIndex(of: "#") else { return nil }
        guard let fragment = String(url[url.index(after: hash)...]).removingPercentEncoding else { return nil }
        let parts = fragment.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == token,
              ["select", "open", "context"].contains(String(parts[1])),
              let id = try? AIOStreamsLink.normalizedID(String(parts[2])), id == String(parts[2]),
              ids.split(separator: "|").contains(where: { String($0) == id }),
              let seq = Int(parts[3]), seq > 0 else { return nil }
        return (String(parts[1]), id)
    }

    // Bounded cached JPEG only; never forward URLs, paths or arbitrary CSS into WebKit.
    static func seasonRailBackdropData(_ bytes: Data?) -> String? {
        guard let bytes, bytes.count >= 4, bytes.count <= 1_048_576,
              bytes.starts(with: [UInt8(0xff), 0xd8, 0xff]) else { return nil }
        return "data:image/jpeg;base64," + bytes.base64EncodedString()
    }

    static func seasonRailBackdropBytes(path: String?) -> Data? {
        guard let path else { return nil }
        let url = URL(fileURLWithPath: path)
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size >= 4, size <= 1_048_576,
              let bytes = try? Data(contentsOf: url), bytes.count == size,
              bytes.starts(with: [UInt8(0xff), 0xd8, 0xff]) else { return nil }
        return bytes
    }

    // The WebKit host is opaque. Reconstruct the window-sized, center-cropped
    // artwork plane inside the rail, clipped to its viewport. The offsets
    // derive from foreground padding, toolbar, heading, hero header and footer.
    // No frame getter exists; this is a layout-specific approximation.
    static func seasonRailHTML(_ cards: [SeasonRailCard], selected: String, token: String,
                               backdrop: Data? = nil) -> String {
        func esc(_ value: String) -> String {
            value.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\"", with: "&quot;").replacingOccurrences(of: "'", with: "&#39;")
        }
        let initial = cards.firstIndex { $0.id == selected } ?? 0
        let backdropURL = seasonRailBackdropData(backdrop)
        let backdropStyle = backdropURL.map {
            "background-image:linear-gradient(rgba(16,16,24,0.768627),rgba(16,16,24,0.768627)),url('" + $0 + "');"
        } ?? ""
        let rows = cards.enumerated().map { i, card -> String in
            let img = card.image.isEmpty ? "<span class='placeholder'>TV</span>" : "<img draggable='false' src='\(esc(card.image))' alt=''>"
            let badge = card.badge.isEmpty ? "" : "<span class='badge'>\(esc(card.badge))</span>"
            return "<button class='card' data-id='\(esc(card.id))' tabindex='\(i == initial ? 0 : -1)' aria-label='\(esc(card.name + " " + card.progress))'><span class='poster'>\(img)\(badge)</span><b>\(esc(card.name))</b><small>\(esc(card.progress))</small><small>\(esc(card.extra))</small></button>"
        }.joined()
        return """
        <!doctype html><html><head><meta charset="utf-8"><meta name="color-scheme" content="dark">
        <meta name="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
        <style>
        *{box-sizing:border-box}html,body{margin:0;height:100%;background:#24242b;color:#f4f4f6;font:12px -apple-system,BlinkMacSystemFont,sans-serif;overflow:hidden}
        html,body{overflow:hidden;overflow:clip;overscroll-behavior:none}
        body{position:relative}
        body::before{content:'';position:absolute;top:-326px;left:-16px;width:calc(100% + 32px);height:600px;pointer-events:none;background-size:cover;background-position:center;background-repeat:no-repeat;\(backdropStyle)}
        #rail{position:relative;display:flex;gap:5px;overflow-x:auto;overflow-y:hidden;height:100%;padding:3px 2px 8px;overscroll-behavior-x:contain;background:transparent}
        .card{flex:0 0 140px;min-width:0;height:174px;display:flex;flex-direction:column;align-items:center;gap:2px;color:inherit;background:none;border:0;padding:2px;outline:none;font:inherit}
        .poster{width:88px;height:128px;flex:none;position:relative;display:flex;align-items:center;justify-content:center;border:2px solid transparent;border-radius:7px;background:#7773;overflow:hidden}
        .poster img{width:100%;height:100%;object-fit:cover;border-radius:4px}.placeholder{font-size:22px;opacity:.5}.badge{position:absolute;top:3px;right:3px;border-radius:10px;background:#8062c7;color:white;padding:2px 6px;font-size:11px}
        .card.selected .poster{border-color:#f4f4f6}.card b,.card small{flex:none;max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;line-height:12px}.card b{font-weight:600;line-height:14px}.card small{font-size:10px;opacity:.75}
        </style></head><body><div id="rail" role="list" aria-label="Seasons">\(rows)</div>
        <script>
        const rail=document.getElementById('rail'),cards=[...document.querySelectorAll('.card')];let selected=\(initial),seq=0;
        const token='\(esc(token))';
        function emit(kind,i){if(cards[i])location.hash=token+'|'+kind+'|'+cards[i].dataset.id+'|'+(++seq)}
        function select(i,focus){if(!cards.length)return;selected=Math.max(0,Math.min(cards.length-1,i));cards.forEach((c,j)=>{c.classList.toggle('selected',j===selected);c.tabIndex=j===selected?0:-1;if(j===selected)c.setAttribute('aria-current','true');else c.removeAttribute('aria-current')});const c=cards[selected];if(focus)c.focus({preventScroll:true});const left=c.offsetLeft,right=left+c.offsetWidth;if(left<rail.scrollLeft)rail.scrollLeft=left;else if(right>rail.scrollLeft+rail.clientWidth)rail.scrollLeft=right-rail.clientWidth}
        cards.forEach((c,i)=>{c.addEventListener('click',e=>{e.preventDefault();const already=i===selected;select(i,true);emit(already?'open':'select',i)});c.addEventListener('contextmenu',e=>{e.preventDefault();emit('context',i)})});
        document.addEventListener('keydown',e=>{if(e.metaKey||e.ctrlKey||e.altKey)return;if(e.key==='ArrowLeft'||e.key==='ArrowRight'||e.key==='Home'||e.key==='End'){e.preventDefault();const old=selected;select(e.key==='Home'?0:e.key==='End'?cards.length-1:selected+(e.key==='ArrowRight'?1:-1),true);if(old!==selected)emit('select',selected)}else if(e.key==='Enter'){e.preventDefault();emit('open',selected)}});
        select(selected,false);
        </script></body></html>
        """
    }

    static let seasonPageSize = 6

    static func seasonPageStart(total: Int, requested: Int, preferredIndex: Int? = nil) -> Int {
        guard total > 0 else { return 0 }
        let index = min(total - 1, max(0, preferredIndex ?? requested))
        return index / seasonPageSize * seasonPageSize
    }

    static func pageCommand(direction: String, view: String, allowed: String, mode: String, key: String,
                            offset: String, size: String, series: String, season: String, episodeOffset: String, origin: String = "") -> [String]? {
        guard allowed == "1", ["previous", "next"].contains(direction) else { return nil }
        if view == "grid" || view == "list" {
            guard ["search", "catalog", "resume", "watchlist", "filmography", "similar"].contains(mode), let start = Int(offset), start >= 0,
                  let count = Int(size), count > 0, direction != "previous" || start > 0 else { return nil }
            return ["page", direction, mode + "|" + key, offset, size]
        }
        // Seasons and episodes are continuous; other collections retain paging.
        return nil
    }

    // Filename is provider-supplied release metadata, not the playback URL.
    // Preserve spelling and internal spaces. Do not expose path directories,
    // credentials, URLs, query strings or embedded control characters.
    static func latencyLabel(_ elapsed: TimeInterval) -> String {
        guard elapsed.isFinite, elapsed >= 0 else { return "Timing unavailable" }
        if elapsed < 1 { return "\(Int((elapsed * 1000).rounded())) ms" }
        return String(format: "%.2f s", locale: Locale(identifier: "en_US_POSIX"), elapsed)
    }

    static func safeSourceFilename(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.contains("://"), !value.contains("?"), !value.contains("#"),
              !value.lowercased().contains("token="), !value.lowercased().contains("api_key="),
              value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        let basename = value.replacingOccurrences(of: "\\", with: "/").components(separatedBy: "/").last ?? ""
        guard !basename.isEmpty, basename != ".", basename != "..", basename != "Filename not reported" else { return nil }
        return String(basename.prefix(512))
    }

    static func sourceFilename(_ source: JellyfinMediaSource) -> String {
        safeSourceFilename(source.aiostreams?.filename) ?? "Filename not reported"
    }

    // Filter only display metadata. Preserve provider order and version identity.
    // Split punctuation in release names and require every query token to match.
    static func sourceSearchTokens(_ value: String) -> [String] {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { $0.lowercased() }
    }

    static func filteredSources(_ rows: [[String: String]], query: String) -> [[String: String]] {
        let terms = sourceSearchTokens(String(query.prefix(256)))
        guard !terms.isEmpty else { return rows }
        let fields = ["sourceName.text", "filename", "sourceProvider.text", "sourceVideo.tooltip",
                      "sourceAudio.tooltip", "sourceLanguages.tooltip", "sourceSubtitles.tooltip"]
        return rows.filter { row in
            let values = fields.compactMap { row[$0] }.filter { $0 != "Not reported" && $0 != "Filename not reported" }
            let tokens = sourceSearchTokens(values.joined(separator: " "))
            return terms.allSatisfy { term in
                if term == "cached" { return row["sourceCached"] == "1" }
                if term == "4k" || term == "2160p" { return tokens.contains("4k") || tokens.contains("2160p") }
                return tokens.contains { $0.contains(term) }
            }
        }
    }

    static func compactSourceField(_ value: String) -> String {
        value == "Not reported" ? "—" : value
    }

    static func sourceTitle(_ source: JellyfinMediaSource, index: Int) -> String {
        sourceText(source.aiostreams?.name) ?? sourceText(source.Name) ?? "Version \(index + 1)"
    }

    static func sourceFacts(_ source: JellyfinMediaSource) -> String {
        let ext = source.aiostreams
        let video = source.MediaStreams?.first { $0.Type == "Video" }
        let audio = source.MediaStreams?.first { $0.Type == "Audio" }
        let resolution = ext?.resolution ?? video?.Height.map { "\($0)p" }
        var raw: [String?] = [ext?.addon, ext?.service, resolution, ext?.quality,
                              ext?.encode ?? video?.Codec?.uppercased()]
        raw += (ext?.visualTags ?? []).map { Optional($0) }
        raw += (ext?.audioTags ?? []).map { Optional($0) }
        raw += (ext?.audioChannels ?? []).map { Optional($0) }
        if ext?.audioTags?.isEmpty != false { raw.append(audio?.Codec?.uppercased()) }
        if let langs = ext?.languages, !langs.isEmpty { raw.append(langs.joined(separator: "/")) }
        if let bytes = ext?.size, bytes.isFinite, bytes > 0 {
            raw.append(ByteCountFormatter.string(fromByteCount: Int64(min(bytes, 9e15)), countStyle: .file))
        }
        if ext?.cached == true { raw.append("⚡ Cached") }
        var seen = Set<String>()
        return raw.compactMap(sourceText).filter { seen.insert($0.lowercased()).inserted }.joined(separator: " · ")
    }

    static func noticeTitle(_ source: JellyfinMediaSource) -> String {
        let raw = source.aiostreams?.name ?? source.Name ?? "Provider notice"
        let head = raw.components(separatedBy: .newlines).first ?? "Provider notice"
        let trimmed = head.components(separatedBy: "Scrape Summary").first ?? head
        return sourceText(trimmed) ?? "Provider notice"
    }

    static func noticeFacts(_ source: JellyfinMediaSource) -> String {
        let raw = (source.aiostreams?.description ?? "") + " " + (source.Name ?? "")
        if raw.contains("429") { return "429 · Rate limited" }
        let count = raw.range(of: #"(?i)Streams\s*:\s*[0-9]+"#, options: .regularExpression)
            .map { String(raw[$0]).filter(\.isNumber) }
        var facts: [String] = []
        if raw.localizedCaseInsensitiveContains("SUCCESS") { facts.append("Success") }
        else if source.aiostreams?.type == "error" || raw.localizedCaseInsensitiveContains("ERROR") { facts.append("Error") }
        else { facts.append("Notice") }
        if let count { facts.append(count + " streams") }
        facts.append("Not playable")
        return facts.joined(separator: " · ")
    }

    static func scores(_ item: JellyfinItem) -> [String] {
        let names = ["imdb": "IMDb", "trakt": "Trakt", "tmdb": "TMDB",
                     "tomatoes": "RT", "tomatoesAudience": "RT Audience",
                     "metacritic": "Metacritic", "letterboxd": "Letterboxd",
                     "mal": "MAL", "rogerebert": "Roger Ebert"]
        let rich = (item.aiostreams?.ratings ?? []).compactMap { score -> String? in
            guard let source = score.source, let value = score.value, let scale = score.scale,
                  value.isFinite, scale.isFinite, scale > 0, value >= 0, value <= scale else { return nil }
            let fraction = value / scale
            let label = names[source] ?? source
            switch source {
            case "imdb", "mal": return "\(label) \(String(format: "%.1f", fraction * 10))"
            case "letterboxd": return "\(label) \(String(format: "%.1f", fraction * 5))/5"
            case "trakt", "tmdb", "tomatoes", "tomatoesAudience", "metacritic":
                return "\(label) \(Int((fraction * 100).rounded()))%"
            default: return "\(label) \(String(format: "%.1f", value))/\(String(format: "%g", scale))"
            }
        }
        if !rich.isEmpty { return rich }
        var fallback: [String] = []
        if let value = item.CommunityRating, value.isFinite, value > 0 { fallback.append(String(format: "★ %.1f", value)) }
        if let value = item.CriticRating, value.isFinite, value >= 0, value <= 100 { fallback.append("Critic \(Int(value.rounded()))%") }
        return fallback
    }

    static func yearLabel(_ item: JellyfinItem) -> String? {
        guard let start = item.ProductionYear else { return nil }
        guard item.Type == "Series" else { return String(start) }
        if item.Status == "Continuing" { return "\(start)–" }
        if let end = item.EndDate.flatMap({ Int($0.prefix(4)) }), end > start { return "\(start)–\(end)" }
        return String(start)
    }

    static func detailRows(_ item: JellyfinItem) -> [(String, String)] {
        var rows: [(String, String)] = []
        func add(_ label: String, _ value: String?) {
            if let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { rows.append((label, value)) }
        }
        add("Ratings", scores(item).joined(separator: " · "))
        add("Genres", item.Genres?.joined(separator: ", "))
        add("Tagline", item.Taglines?.joined(separator: " · "))
        add("Synopsis", item.Overview)
        add("Studios", item.Studios?.compactMap(\.Name).joined(separator: ", "))
        add(item.Type == "Series" ? "First aired" : "Released", item.PremiereDate.map { String($0.prefix(10)) })
        if item.Type == "Series" && item.Status == "Continuing" {
            add("Airs", [item.AirDays?.joined(separator: ", "), item.AirTime].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
        }
        add("Country", item.ProductionLocations?.joined(separator: ", "))
        for person in item.People ?? [] {
            add(person.Type ?? "Cast & Crew", [person.Name, person.Role].compactMap { $0 }.joined(separator: " · "))
        }
        for link in item.ExternalUrls ?? [] { add(link.Name ?? "External link", link.Url) }
        return rows
    }

    static func heroFacts(_ item: JellyfinItem, hasUnaired: Bool = false,
                          verifiedSummary: EpisodeWatchSummary? = nil, verifiedSeriesOnly: Bool = false) -> String {
        var facts = [yearLabel(item), item.OfficialRating, item.Type, episodeCode(item)].compactMap { $0 }
        if let ticks = item.RunTimeTicks, ticks > 0, item.Type != "Series" {
            facts.append(durationLabel(ticks / 10_000))
        }
        if item.Type == "Series", let status = item.Status { facts.append(status) }
        if item.Type == "Series" && verifiedSeriesOnly {
            if let label = verifiedSeriesWatchLabel(item, summary: verifiedSummary) { facts.append(label) }
        } else if let label = seriesWatchLabel(item, hasUnaired: hasUnaired) { facts.append(label) }
        else if isWatched(item) { facts.append("✓ Watched") }
        else if resumeMS(item) > 0 { facts.append("Resume " + durationLabel(resumeMS(item))) }
        else if item.UserData?.Played == nil { facts.append("Watch state unknown") }
        return facts.joined(separator: " · ")
    }

    // ChildCount includes future episodes; percentage and remaining use
    // aired episodes only. Infer a count only when the ratio has a unique
    // integer solution. With 100% and zero remaining the count is unknown.
    static func airedSeasonCount(_ item: JellyfinItem) -> Int? {
        guard let total = item.ChildCount, total > 0, total <= 100_000,
              let remaining = item.UserData?.UnplayedItemCount, remaining > 0, remaining <= total,
              let pct = item.UserData?.PlayedPercentage, pct.isFinite, (0..<100).contains(pct) else { return nil }
        let estimate = Double(remaining) / (1 - pct / 100)
        guard estimate.isFinite, estimate <= Double(total) + 0.5 else { return nil }
        let aired = Int(estimate.rounded())
        guard aired >= remaining, aired <= total else { return nil }
        func matches(_ n: Int) -> Bool {
            n >= remaining && n <= total && abs(100 * Double(n - remaining) / Double(n) - pct) < 0.000001
        }
        guard matches(aired), !matches(aired - 1), !matches(aired + 1) else { return nil }
        return aired
    }

    // Season artwork measures completion of the entire planned season,
    // unlike the API's aired-only watch percentage.
    static func seasonTotalProgress(_ item: JellyfinItem, episodes: [JellyfinItem]? = nil) -> Int? {
        guard item.Type == "Season", let total = item.ChildCount, total > 0 else { return nil }
        // Prefer complete episode evidence, including contradictory aggregate state.
        if let summary = seasonWatchSummary(item, episodes: episodes) { return summary.percent }
        // A supplied but incomplete/unknown episode response must not certify a tick.
        if episodes != nil { return nil }
        let watched: Int
        if let aired = airedSeasonCount(item), let remaining = item.UserData?.UnplayedItemCount {
            watched = aired - remaining
        } else if item.UserData?.PlayedPercentage == 0 {
            watched = 0
        } else {
            return nil
        }
        if watched == total { return 100 }
        if watched == 0 { return 0 }
        return min(99, max(1, Int((100 * Double(watched) / Double(total)).rounded())))
    }

    static func seasonFacts(_ item: JellyfinItem, episodes: [JellyfinItem]? = nil) -> String {
        if let summary = seasonWatchSummary(item, episodes: episodes) {
            let aired = summary.total - summary.unaired
            if aired == 0 { return "\(summary.total) unaired" }
            return "\(summary.watched)/\(aired) watched" + (summary.unaired > 0 ? " · \(summary.unaired) unaired" : "")
        }
        if episodes != nil { return "Watch state unverified" }
        if let total = item.ChildCount, let remaining = item.UserData?.UnplayedItemCount,
           let aired = airedSeasonCount(item) {
            let future = total - aired
            return "\(aired - remaining)/\(aired) watched" + (future > 0 ? " · \(future) unaired" : "")
        }
        if item.UserData?.Played == true { return "All aired watched" }
        if let remaining = item.UserData?.UnplayedItemCount, remaining > 0 {
            return "\(remaining) unwatched" + (item.ChildCount.map { " · \($0) total" } ?? "")
        }
        if item.UserData?.UnplayedItemCount == 0, item.UserData?.PlayedPercentage == 0,
           let total = item.ChildCount, total > 0 { return "\(total) unaired" }
        if let count = item.ChildCount { return "\(count) episodes" }
        return "Open season"
    }

    static func posterSubtitle(_ item: JellyfinItem) -> String {
        let type = item.Type ?? ""
        let year = item.ProductionYear.map(String.init)
        let ep = episodeCode(item)
        let resume = resumeMS(item)
        var parts: [String?] = []
        if let label = seriesWatchLabel(item) {
            parts = [label, year]
        } else if isWatched(item) {
            parts = ["✓ Watched", ep ?? year, ["Movie", "Episode"].contains(type) && resume > 0 ? "▶ " + durationLabel(resume) : nil]
        } else if resume > 0 {
            // Position is not a completion flag. Keep short resumes visible.
            parts = [year, ep, "▶ " + durationLabel(resume)]
        } else if type == "Episode" {
            parts = [year, ep]
        } else if ["Movie", "Series"].contains(type) {
            parts = [year, type, item.UserData?.Played == nil ? "?" : nil]
        } else {
            parts = [item.CollectionType ?? item.Type]
        }
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}
