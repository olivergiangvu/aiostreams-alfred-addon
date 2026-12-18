import Foundation
import CryptoKit
import ImageIO
import CoreGraphics

// Redirects never carry private headers, even when redirected to the same host.
final class ArtworkRedirects: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        guard let url = request.url, url.scheme?.lowercased() == "https",
              url.user == nil, url.password == nil else { completionHandler(nil); return }
        var clean = URLRequest(url: url)
        clean.timeoutInterval = 5
        clean.setValue("image/*", forHTTPHeaderField: "Accept")
        completionHandler(clean)
    }
}

struct PreviewArtwork {
    let client: JellyfinClient
    let directory: URL
    let session: URLSession

    static func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func cacheDirectory(account: PreviewAccount) -> URL {
        let key = Self.digest(account.server + "|" + account.login.User.Id)
        let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("local.alfred.aiostreams-addon.preview/artwork/" + key, isDirectory: true)
    }

    // Source headers reuse hashed artwork filenames, never URLs or raw metadata.
    // The index is account-scoped, bounded and lives alongside the artwork cache.
    private static func sourceDirectory(_ account: PreviewAccount) -> URL {
        cacheDirectory(account: account).appendingPathComponent("source-context-v2", isDirectory: true)
    }

    private static func sourceFile(_ account: PreviewAccount, itemID: String) -> URL? {
        guard let id = try? AIOStreamsLink.normalizedID(itemID) else { return nil }
        return sourceDirectory(account).appendingPathComponent(digest(id) + ".json")
    }

    static func rememberSourceContext(_ item: JellyfinItem, for itemID: String? = nil, account: PreviewAccount, metadataResolved: Bool = false) {
        guard let file = sourceFile(account, itemID: itemID ?? item.Id) else { return }
        var names: [String: String] = [:]
        if let key = backdropCacheKey(for: item) { names["backdrop"] = key + ".jpg" }
        if let tag = item.ImageTags?["Logo"], !tag.isEmpty {
            names["logo"] = digest(item.Id + "|" + tag + "|Logo|v1") + ".png"
        } else if let id = item.ParentLogoItemId, let tag = item.ParentLogoImageTag, !tag.isEmpty {
            names["logo"] = digest(id + "|" + tag + "|Logo|v1") + ".png"
        }
        // Decode the existing local index once rather than reading twice per episode.
        let existing: [String: String]? = {
            guard let data = try? Data(contentsOf: file), data.count <= 512 else { return nil }
            return try? JSONDecoder().decode([String: String].self, from: data)
        }()
        // Avoid repeated metadata probes for an item known to have no logo/backdrop.
        if metadataResolved { names["resolved"] = "1" }
        else if let old = existing, old["resolved"] == "1" {
            // Browse snapshots may omit inherited artwork fields; keep the richer
            // previously resolved mapping unless a supplied tag has changed.
            if names.allSatisfy({ old[$0.key] == $0.value }) { names = old }
        }
        if existing == names { return }
        do {
            let dir = sourceDirectory(account)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            try JSONEncoder().encode(names).write(to: file, options: .atomic)
            let entries = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            if entries.count > 320 {
                let ordered = entries.sorted {
                    let l = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                    let r = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                    return l > r
                }
                for old in ordered.dropFirst(256) { try? FileManager.default.removeItem(at: old) }
            }
        } catch { /* Optional artwork context. */ }
    }

    static func sourceContext(account: PreviewAccount, itemID: String, includeBackdrop: Bool = true) -> (paths: [String: String], needsArtwork: Bool) {
        guard let file = sourceFile(account, itemID: itemID),
              let bytes = try? Data(contentsOf: file), bytes.count <= 512,
              let names = try? JSONDecoder().decode([String: String].self, from: bytes) else { return ([:], true) }
        var paths: [String: String] = [:]
        for (role, name) in names where role == "logo" || (role == "backdrop" && includeBackdrop) {
            guard name.range(of: "^[0-9a-f]{64}\\.(jpg|png)$", options: .regularExpression) != nil else { continue }
            let url = cacheDirectory(account: account).appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) { paths[role] = url.path }
        }
        let missingKnown = (names["logo"] != nil && paths["logo"] == nil) ||
            (includeBackdrop && names["backdrop"] != nil && paths["backdrop"] == nil)
        let incompleteMetadata = names["resolved"] != "1" &&
            (names["logo"] == nil || (includeBackdrop && names["backdrop"] == nil))
        return (paths, missingKnown || incompleteMetadata)
    }

    init(client: JellyfinClient, account: PreviewAccount, connections: Int = 4) {
        self.client = client
        directory = Self.cacheDirectory(account: account)
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 5
        cfg.timeoutIntervalForResource = 8
        cfg.httpMaximumConnectionsPerHost = min(6, max(1, connections))
        cfg.httpShouldSetCookies = false
        cfg.httpCookieStorage = nil
        cfg.urlCredentialStorage = nil
        session = URLSession(configuration: cfg, delegate: ArtworkRedirects(), delegateQueue: nil)
    }

    // Account-scoped short-lived aggregate cache. No raw episode metadata,
    // credentials or URLs are persisted. Watch-state changes change the key.
    private static func watchSummaryFile(_ item: JellyfinItem, directory: URL) -> URL {
        let state = [item.Id, String(describing: item.UserData?.Played),
                     String(describing: item.UserData?.UnplayedItemCount),
                     String(describing: item.UserData?.PlayedPercentage)].joined(separator: "|")
        return directory.appendingPathComponent("watch-summary-v2-regular", isDirectory: true)
            .appendingPathComponent(digest(state) + ".json")
    }

    static func clearWatchSummaries(account: PreviewAccount) {
        let dir = cacheDirectory(account: account)
        try? FileManager.default.removeItem(at: dir.appendingPathComponent("watch-summary-v2-regular", isDirectory: true))
        try? FileManager.default.removeItem(at: dir.appendingPathComponent("cw-series-completion-v1", isDirectory: true))
    }

    private static func cwCompletionFile(_ seriesID: String, directory: URL) -> URL? {
        guard let id = try? AIOStreamsLink.normalizedID(seriesID) else { return nil }
        return directory.appendingPathComponent("cw-series-completion-v1", isDirectory: true)
            .appendingPathComponent(digest(id) + ".json")
    }

    static func cachedCWSeriesCompletion(_ episode: JellyfinItem, directory: URL) -> Bool? {
        guard PreviewPresentation.needsContinueSeriesCompletion(episode), let parent = episode.SeriesId,
              let file = cwCompletionFile(parent, directory: directory),
              let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
              (0...60).contains(Date().timeIntervalSince(modified)),
              let bytes = try? Data(contentsOf: file), bytes.count <= 16 else { return nil }
        return try? JSONDecoder().decode(Bool.self, from: bytes)
    }

    static func saveCWSeriesCompletion(_ complete: Bool, seriesID: String, directory: URL) {
        guard let file = cwCompletionFile(seriesID, directory: directory),
              let bytes = try? JSONEncoder().encode(complete) else { return }
        let folder = file.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try bytes.write(to: file, options: .atomic)
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            let ranked = files.compactMap { url -> (URL, Date)? in
                guard let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
                return (url, date)
            }.sorted { $0.1 > $1.1 }
            for (index, entry) in ranked.enumerated() where index >= 256 || Date().timeIntervalSince(entry.1) > 120 {
                try? FileManager.default.removeItem(at: entry.0)
            }
        } catch { /* Optional cache. */ }
    }

    static func cachedWatchSummary(_ item: JellyfinItem, directory: URL) -> PreviewPresentation.EpisodeWatchSummary? {
        let file = watchSummaryFile(item, directory: directory)
        guard let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
              (0...120).contains(Date().timeIntervalSince(modified)),
              let data = try? Data(contentsOf: file),
              let summary = try? JSONDecoder().decode(PreviewPresentation.EpisodeWatchSummary.self, from: data),
              summary.total > 0, summary.watched >= 0, summary.unaired >= 0, summary.remaining >= 0 else { return nil }
        return summary
    }

    static func saveWatchSummary(_ summary: PreviewPresentation.EpisodeWatchSummary, item: JellyfinItem, directory: URL) {
        let file = watchSummaryFile(item, directory: directory)
        let folder = file.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try JSONEncoder().encode(summary).write(to: file, options: .atomic)
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            let ranked = files.compactMap { url -> (URL, Date)? in
                guard let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
                return (url, date)
            }.sorted { $0.1 > $1.1 }
            for (index, entry) in ranked.enumerated() where index >= 256 || Date().timeIntervalSince(entry.1) > 120 {
                try? FileManager.default.removeItem(at: entry.0)
            }
        } catch { /* Optional cache. */ }
    }

    func paths(for items: [JellyfinItem], preferSeriesPoster: Bool = true, decorated: Bool = true, cacheOnly: Bool = false, watchSummaries: [String: PreviewPresentation.EpisodeWatchSummary] = [:], cwSeriesCompletion: [String: Bool]? = nil, pruneCache: Bool = true) async -> [String: String] {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                  attributes: [.posixPermissions: 0o700])
        let result = await bounded(items) { item in
            let summary = watchSummaries[item.Id]
            if let cwSeriesCompletion, item.Type == "Episode" {
                let complete = PreviewPresentation.continuePosterComplete(item, seriesComplete: cwSeriesCompletion[item.Id])
                let original = await path(for: item, preferSeriesPoster: preferSeriesPoster, decorated: decorated, cacheOnly: cacheOnly, watchedOverride: complete)
                let progress = PreviewPresentation.continuePosterProgress(item, seriesComplete: cwSeriesCompletion[item.Id])
                return (item.Id, decorated ? progressPath(original, percent: progress) : original)
            }
            let complete: Bool? = item.Type == "Series" ? PreviewPresentation.seriesArtworkComplete(item, summary: summary) : nil
            let original = await path(for: item, preferSeriesPoster: preferSeriesPoster, decorated: decorated, cacheOnly: cacheOnly, watchedOverride: complete)
            if item.Type == "Series" {
                guard decorated, let summary, complete != true else { return (item.Id, original) }
                return (item.Id, progressPath(original, percent: summary.percent, allowFull: true))
            }
            return (item.Id, decorated ? progressPath(original, for: item) : original)
        }
        if !cacheOnly && pruneCache { prune() }
        return result
    }

    // Reuse the exact existing hero backdrop key. No file reads, image
    // decoding, URLSession work, or network on selection changes.
    static func backdropCacheKey(for item: JellyfinItem) -> String? {
        let id: String
        let tag: String
        if let own = item.BackdropImageTags?.first, !own.isEmpty {
            id = item.Id
            tag = own
        } else if let parent = item.ParentBackdropItemId,
                  let inherited = item.ParentBackdropImageTags?.first, !inherited.isEmpty {
            id = parent
            tag = inherited
        } else { return nil }
        return Self.digest(id + "|" + tag + "|Backdrop|v1")
    }

    static func cachedBackdropPath(key: String?, directory: URL) -> String? {
        guard let key, key.count == 64,
              key.allSatisfy({ "0123456789abcdef".contains($0) }) else { return nil }
        let file = directory.appendingPathComponent(key + ".jpg")
        return FileManager.default.fileExists(atPath: file.path) ? file.path : nil
    }

    private enum HeroJob: Sendable {
        case poster(JellyfinItem)
        case logo(String, String)
        case backdrop(String, String)
    }

    // All visible hero art, including season posters, shares the existing
    // two-second deadline and four-connection session. No request on keypress.
    func heroAssets(for item: JellyfinItem, seasons: [JellyfinItem], seasonProgress: [String: Int] = [:], cacheOnly: Bool = false, includeBackdrop: Bool = true, headerWatchedOverride: Bool? = nil, headerProgress: Int? = nil) async -> [String: String] {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                  attributes: [.posixPermissions: 0o700])
        var jobs: [HeroJob] = [.poster(item)]
        if let tag = item.ImageTags?["Logo"], !tag.isEmpty { jobs.append(.logo(item.Id, tag)) }
        else if let id = item.ParentLogoItemId, let tag = item.ParentLogoImageTag, !tag.isEmpty {
            jobs.append(.logo(id, tag))
        }
        if includeBackdrop {
            if let tag = item.BackdropImageTags?.first, !tag.isEmpty { jobs.append(.backdrop(item.Id, tag)) }
            else if let id = item.ParentBackdropItemId, let tag = item.ParentBackdropImageTags?.first, !tag.isEmpty {
                jobs.append(.backdrop(id, tag))
            }
        }
        jobs += seasons.map { HeroJob.poster($0) }
        let result = await bounded(jobs) { job in
            switch job {
            case .poster(let media):
                if media.Type == "Season" {
                    let percent = seasonProgress[media.Id]
                    let original = await path(for: media, preferSeriesPoster: true, cacheOnly: cacheOnly, watchedOverride: percent == 100)
                    return (media.Id, progressPath(original, percent: percent))
                }
                let original = await path(for: media, preferSeriesPoster: true, cacheOnly: cacheOnly, watchedOverride: headerWatchedOverride)
                return (media.Id, progressPath(original, percent: headerProgress, allowFull: media.Type == "Series" && headerWatchedOverride == false))
            case .logo(let id, let tag): return ("hero-logo", await fetch(id: id, tag: tag, watched: false, kind: "Logo", cacheOnly: cacheOnly))
            case .backdrop(let id, let tag): return ("hero-backdrop", await fetch(id: id, tag: tag, watched: false, kind: "Backdrop", cacheOnly: cacheOnly))
            }
        }
        if !cacheOnly { prune() }
        return result
    }

    // Source flow never downloads portrait posters. Use the same keys and
    // bounded artwork session as the detail screen.
    func sourceAssets(for item: JellyfinItem, includeBackdrop: Bool) async {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        var jobs: [HeroJob] = []
        if let tag = item.ImageTags?["Logo"], !tag.isEmpty { jobs.append(.logo(item.Id, tag)) }
        else if let id = item.ParentLogoItemId, let tag = item.ParentLogoImageTag, !tag.isEmpty {
            jobs.append(.logo(id, tag))
        }
        if includeBackdrop {
            if let tag = item.BackdropImageTags?.first, !tag.isEmpty { jobs.append(.backdrop(item.Id, tag)) }
            else if let id = item.ParentBackdropItemId, let tag = item.ParentBackdropImageTags?.first, !tag.isEmpty {
                jobs.append(.backdrop(id, tag))
            }
        }
        let _: [String: String] = await bounded(jobs) { job in
            switch job {
            case .logo(let id, let tag): return ("logo", await fetch(id: id, tag: tag, watched: false, kind: "Logo"))
            case .backdrop(let id, let tag): return ("backdrop", await fetch(id: id, tag: tag, watched: false, kind: "Backdrop"))
            case .poster: return ("unused", nil)
            }
        }
        prune()
    }

    // Deduplicate shared fallback requests across the current bounded batch.
    // Cache each image only under its actual owner/type/tag, never under the
    // episode's own Primary key. A newly advertised episode image can win.
    func episodePreviewPaths(_ plans: [String: [PreviewPresentation.EpisodeArtworkCandidate]],
                             cacheOnly: Bool) async -> (paths: [String: String], pending: Set<String>) {
        defer { session.finishTasksAndInvalidate() }
        typealias Candidate = PreviewPresentation.EpisodeArtworkCandidate
        var cached: [Candidate: String] = [:]
        let all = Set(plans.values.flatMap { $0 })
        for candidate in all {
            if let image = await fetch(id: candidate.id, tag: candidate.tag, watched: false,
                                       kind: candidate.kind, cacheOnly: true) { cached[candidate] = image }
        }
        let ready = Set(cached.keys)
        let pending = Set(plans.compactMap { id, candidates in
            PreviewPresentation.episodeArtworkNeedsHydration(itemID: id, candidates: candidates, cached: ready) ? id : nil
        })
        if !cacheOnly {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                      attributes: [.posixPermissions: 0o700])
            var wanted = Set<Candidate>()
            for id in pending {
                let candidates = plans[id] ?? []
                // Try missing higher-priority images in parallel, not a
                // serial timeout for each missing episode thumbnail.
                for candidate in candidates {
                    if cached[candidate] != nil { break }
                    wanted.insert(candidate)
                }
            }
            let jobs = Array(wanted)
            let downloaded = await bounded(Array(jobs.indices)) { index in
                let candidate = jobs[index]
                return (String(index), await fetch(id: candidate.id, tag: candidate.tag,
                    watched: false, kind: candidate.kind))
            }
            for (index, candidate) in jobs.enumerated() {
                if let image = downloaded[String(index)] { cached[candidate] = image }
            }
            prune()
        }
        var paths: [String: String] = [:]
        for (id, candidates) in plans {
            if let best = candidates.first(where: { cached[$0] != nil }) { paths[id] = cached[best] }
        }
        return (paths, pending)
    }

    func seasonPaths(for items: [JellyfinItem], progress: [String: Int]) async -> [String: String] {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                  attributes: [.posixPermissions: 0o700])
        let result = await bounded(items) { media in
            let percent = progress[media.Id]
            let original = await path(for: media, preferSeriesPoster: true, watchedOverride: percent == 100)
            return (media.Id, progressPath(original, percent: percent))
        }
        prune()
        return result
    }

    // A single deadline for the visible batch, rather than 3–4 serial
    // timeout waves. URLSession limits network concurrency to four.
    private func bounded<T: Sendable>(_ jobs: [T],
                                       work: @escaping @Sendable (T) async -> (String, String?)) async -> [String: String] {
        guard !jobs.isEmpty else { return [:] }
        return await withTaskGroup(of: (String, String?).self) { group in
            for job in jobs { group.addTask { await work(job) } }
            group.addTask {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                return ("", nil)
            }
            var result: [String: String] = [:]
            var finished = 0
            for await (id, path) in group {
                if id.isEmpty { group.cancelAll(); break }
                finished += 1
                if let path { result[id] = path }
                if finished == jobs.count { group.cancelAll(); break }
            }
            return result
        }
    }

    private func path(for item: JellyfinItem, preferSeriesPoster: Bool, decorated: Bool = true, cacheOnly: Bool = false, watchedOverride: Bool? = nil) async -> String? {
        let seriesPoster = preferSeriesPoster && item.Type == "Episode" && item.SeriesId != nil && item.SeriesPrimaryImageTag != nil
        let ownTag = item.ImageTags?["Primary"]
        // Tags can be identical across different item IDs. Always try the
        // season's own image endpoint, even when its tag is absent or shared.
        let id = seriesPoster ? (item.SeriesId ?? item.Id) : item.Id
        let tag = seriesPoster ? item.SeriesPrimaryImageTag : ownTag
        if let path = await fetch(id: id, tag: tag, watched: decorated && (watchedOverride ?? PreviewPresentation.artworkComplete(item)), cacheOnly: cacheOnly) { return path }
        // A cold own-image cache must queue hydration rather than masking
        // a real season poster with a cached series image.
        if item.Type == "Season", !cacheOnly, !Task.isCancelled, let sid = item.SeriesId, let stag = item.SeriesPrimaryImageTag {
            return await fetch(id: sid, tag: stag, watched: decorated && (watchedOverride ?? PreviewPresentation.artworkComplete(item)), cacheOnly: cacheOnly)
        }
        return nil
    }

    func portraits(for people: [JellyfinPerson]) async -> [String: String] {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                  attributes: [.posixPermissions: 0o700])
        let jobs = Array(people.prefix(16)).filter { $0.Id != nil && $0.PrimaryImageTag?.isEmpty == false }
        let result = await bounded(jobs) { person in
            let id = person.Id ?? ""
            return (id, await fetch(id: id, tag: person.PrimaryImageTag, watched: false))
        }
        prune()
        return result
    }

    private func fetch(id: String, tag: String?, watched: Bool, kind: String = "Primary", cacheOnly: Bool = false) async -> String? {
        // Keep old primary keys so the existing cache survives upgrade.
        let identity = id + "|" + (tag ?? "") + (watched ? "|watched-v1" : "")
        let key = kind == "Primary" ? identity : identity + "|" + kind + "|v1"
        let file = directory.appendingPathComponent(Self.digest(key) + (kind == "Logo" ? ".png" : ".jpg"))
        let fm = FileManager.default
        // The tag and watched state are already part of the key. Do not
        // re-download unchanged artwork just because seven days elapsed.
        if fm.fileExists(atPath: file.path) {
            touchIfNeeded(file)
            return file.path
        }
        guard !Task.isCancelled else { return nil }
        // Decorated variants are derived from the clean cached original.
        // A watch-state transition must not download the same artwork again.
        if watched && kind == "Primary" {
            guard let original = await fetch(id: id, tag: tag, watched: false, kind: kind, cacheOnly: cacheOnly),
                  !Task.isCancelled,
                  let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: original) as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            let output = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(output as CFMutableData, "public.jpeg" as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(dest, Self.watchedImage(image), [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
            guard CGImageDestinationFinalize(dest), !Task.isCancelled else { return nil }
            do {
                try (output as Data).write(to: file, options: .atomic)
                return file.path
            } catch { return nil }
        }
        guard !cacheOnly else { return nil }
        do {
            let maxWidth = kind == "Backdrop" ? 960 : (kind == "Logo" ? 480 : 342)
            let request = try client.artworkRequest(itemID: id, kind: kind, tag: tag, maxWidth: maxWidth)
            let (data, response) = try await session.data(for: request)
            guard !Task.isCancelled, let http = response as? HTTPURLResponse, http.statusCode == 200,
                  data.count <= 12 * 1024 * 1024,
                  http.mimeType?.hasPrefix("image/") == true,
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: kind == "Backdrop" ? 960 : 500
                  ] as CFDictionary) else { return nil }
            let display = watched ? Self.watchedImage(thumbnail) : thumbnail
            let output = NSMutableData()
            let format = (kind == "Logo" ? "public.png" : "public.jpeg") as CFString
            guard let dest = CGImageDestinationCreateWithData(output as CFMutableData, format, 1, nil) else { return nil }
            if kind == "Logo" {
                CGImageDestinationAddImage(dest, display, nil)
            } else {
                CGImageDestinationAddImage(dest, display, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
            }
            guard CGImageDestinationFinalize(dest) else { return nil }
            try (output as Data).write(to: file, options: .atomic)
            return file.path
        } catch { return nil }
    }

    // Progress is presentation-only. Reuse the cached base (with its watched
    // tick if applicable), then generate a small derivative locally.
    // Separate cache prevents playback changes evicting downloaded artwork.
    private func progressPath(_ original: String?, for item: JellyfinItem) -> String? {
        progressPath(original, percent: PreviewPresentation.artworkProgress(item),
                     allowFull: item.Type == "Series" && PreviewPresentation.seriesCaughtUp(item) && !PreviewPresentation.seriesCompleted(item))
    }

    private func progressPath(_ original: String?, percent: Int?, allowFull: Bool = false) -> String? {
        guard let original, let percent, percent > 0, percent < 100 || (allowFull && percent == 100),
              !Task.isCancelled else { return original }
        let folder = directory.appendingPathComponent("progress-v1", isDirectory: true)
        let identity = "v2|" + URL(fileURLWithPath: original).lastPathComponent + "|" + String(percent)
        let file = folder.appendingPathComponent(Self.digest(identity) + ".jpg")
        let fm = FileManager.default
        if fm.fileExists(atPath: file.path) {
            touchIfNeeded(file)
            return file.path
        }
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: original) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return original }
        let width = image.width, height = image.height
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return original }
        let w = CGFloat(width), h = CGFloat(height)
        // Thicker inset rounded track, roughly 5–7pt on the poster and
        // 4pt on a landscape thumbnail. Keep provider ratings intact by
        // reserving the bottom strip, rather than painting across them.
        let bar = max(4, min(w, h) * 0.055)
        let inset = max(2, min(w, h) * 0.012)
        let strip = bar + inset * 2
        guard h > strip, w > inset * 2 else { return original }
        // Fit original artwork into the remaining rectangle without distortion.
        let scale = (h - strip) / h
        let scaledW = w * scale
        ctx.setFillColor(CGColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(image, in: CGRect(x: (w - scaledW) / 2, y: strip, width: scaledW, height: h - strip))
        let track = CGRect(x: inset, y: inset, width: w - inset * 2, height: bar)
        ctx.setFillColor(CGColor(red: 0.28, green: 0.28, blue: 0.30, alpha: 1))
        ctx.addPath(CGPath(roundedRect: track, cornerWidth: bar / 2, cornerHeight: bar / 2, transform: nil))
        ctx.fillPath()
        let fillWidth = min(track.width, max(bar / 2, track.width * CGFloat(percent) / 100))
        let fill = CGRect(x: track.minX, y: track.minY, width: fillWidth, height: bar)
        ctx.setFillColor(CGColor(red: 0.58, green: 0.36, blue: 0.93, alpha: 1))
        ctx.addPath(CGPath(roundedRect: fill, cornerWidth: min(bar / 2, fillWidth / 2), cornerHeight: min(bar / 2, fillWidth / 2), transform: nil))
        ctx.fillPath()
        guard let rendered = ctx.makeImage(), !Task.isCancelled else { return original }
        let output = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(output as CFMutableData, "public.jpeg" as CFString, 1, nil) else { return original }
        CGImageDestinationAddImage(dest, rendered, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return original }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try (output as Data).write(to: file, options: .atomic)
            return file.path
        } catch { return original }
    }

    // Draw into a separate cache entry; never modify provider artwork. A
    // server state change switches cache keys immediately on the next render.
    private static func watchedImage(_ image: CGImage) -> CGImage {
        let width = image.width, height = image.height
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        let w = CGFloat(width), h = CGFloat(height)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let radius = max(9, min(w, h) * 0.085)
        let x = w - radius - 5, y = h - radius - 5
        ctx.setFillColor(CGColor(red: 0.39, green: 0.28, blue: 0.75, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.setLineWidth(max(2, radius * 0.19))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: x - radius * 0.48, y: y))
        ctx.addLine(to: CGPoint(x: x - radius * 0.12, y: y - radius * 0.34))
        ctx.addLine(to: CGPoint(x: x + radius * 0.52, y: y + radius * 0.38))
        ctx.strokePath()
        return ctx.makeImage() ?? image
    }

    // Treat the modification date as approximate last use, throttled to
    // one touch per hour. Frequently viewed assets survive cache pruning.
    private func touchIfNeeded(_ url: URL) {
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        if modified.map({ Date().timeIntervalSince($0) > 3600 }) ?? true {
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: url.path)
        }
    }

    private func prune() {
        pruneDirectory(directory, high: 360, low: 300)
        pruneDirectory(directory.appendingPathComponent("progress-v1", isDirectory: true), high: 360, low: 300)
    }

    private func pruneDirectory(_ folder: URL, high: Int, low: Int) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return }
        let images = files.filter { ["jpg", "png"].contains($0.pathExtension) }
        guard images.count > high else { return }
        let dated = images.map { url in
            (url, (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
        }
        let sorted = dated.sorted { $0.1 > $1.1 }
        for (file, _) in sorted.dropFirst(low) { try? fm.removeItem(at: file) }
    }
}
