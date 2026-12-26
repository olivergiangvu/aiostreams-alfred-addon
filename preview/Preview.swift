import Foundation
import AppKit
import CryptoKit
import Darwin

typealias UI = [String: Any]

// One active browser request. The marker contains only a random UUID,
// never credentials, query strings or media metadata.
enum PreviewRequest {
    static func marker() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("local.alfred.aiostreams-addon.preview", isDirectory: true)
            .appendingPathComponent("request-id")
    }
    // Local bounded QA trace. No query, request UUID, titles, account or URL.
    static func launchTrace(_ event: String) {
        let folder = marker().deletingLastPathComponent()
        let file = folder.appendingPathComponent("launch-qa.log")
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            if !fm.fileExists(atPath: file.path) ||
                ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 32_000 {
                try Data().write(to: file, options: .atomic)
                try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            }
            let handle = try FileHandle(forWritingTo: file)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(("\(Date().timeIntervalSince1970) pid=\(ProcessInfo.processInfo.processIdentifier) " + event + "\n").utf8))
        } catch { /* Optional diagnostics only. */ }
    }

    static func begin() throws -> String {
        let file = marker()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let id = UUID().uuidString
        try Data(id.utf8).write(to: file, options: .atomic)
        let args = Array(CommandLine.arguments.dropFirst())
        let stage = args.first ?? ""
        let stages: Set<String> = ["launch-load", "begin", "focused-prepare", "menu-prepare", "menu-cell-prepare",
                                   "search-action", "search-action-similar", "page-key", "season-rail-open", "focused-click",
                                   "connect-dialog", "configure", "disconnect"]
        let routes: Set<String> = ["launch", "resume", "refresh-context", "navigate-back", "catalogs", "search", "screen-refresh"]
        let route = stage == "begin" && args.count > 1 && routes.contains(args[1]) ? " " + args[1] : ""
        launchTrace("marker " + (stages.contains(stage) ? stage : "other") + route)
        for path in (try? FileManager.default.contentsOfDirectory(at: file.deletingLastPathComponent(), includingPropertiesForKeys: nil)) ?? []
            where path.lastPathComponent.hasPrefix("artwork-") && path.pathExtension == "json" {
            try? FileManager.default.removeItem(at: path)
        }
        return id
    }
    static func artworkJob(_ id: String) -> URL? {
        guard UUID(uuidString: id) != nil else { return nil }
        return marker().deletingLastPathComponent().appendingPathComponent("artwork-" + id + ".json")
    }
    static func current(_ id: String) -> Bool {
        guard UUID(uuidString: id) != nil else { return false }
        return (try? String(contentsOf: marker(), encoding: .utf8)) == id
    }
}

// Local, account-scoped playback choice history. Store only hashed item keys,
// normalized version IDs and dates, never stream URLs or authentication.
// A record means Desktop accepted an explicit handoff, not that playback succeeded.
enum PreviewRememberedSource {
    struct Entry: Codable {
        let version: String
        let date: Date
    }
    static let lifetime: TimeInterval = 30 * 24 * 60 * 60
    static func file(_ account: PreviewAccount) -> URL {
        let accountKey = PreviewArtwork.digest(account.server + "|" + account.login.User.Id + "|" + account.deviceID)
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("local.alfred.aiostreams-addon.preview/source-memory-v1", isDirectory: true)
            .appendingPathComponent(accountKey + ".json")
    }
    static func read(_ account: PreviewAccount) -> [String: Entry] {
        let url = file(account)
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 128_000,
              let bytes = try? Data(contentsOf: url), let entries = try? JSONDecoder().decode([String: Entry].self, from: bytes) else { return [:] }
        return entries.filter { (0...lifetime).contains(Date().timeIntervalSince($0.value.date)) }
    }
    static func version(_ account: PreviewAccount, itemID: String) -> String? {
        guard let id = try? AIOStreamsLink.normalizedID(itemID) else { return nil }
        return read(account)[PreviewArtwork.digest(id)]?.version
    }
    static func remember(_ account: PreviewAccount, itemID: String, version: String) {
        guard let id = try? AIOStreamsLink.normalizedID(itemID),
              let v = try? AIOStreamsLink.normalizedID(version), id != v else { return }
        var entries = read(account)
        entries[PreviewArtwork.digest(id)] = Entry(version: v, date: Date())
        let ranked = entries.sorted { $0.value.date > $1.value.date }.prefix(500)
        let bounded = Dictionary(uniqueKeysWithValues: ranked.map { ($0.key, $0.value) })
        let url = file(account)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            try JSONEncoder().encode(bounded).write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch { /* Optional preference, never block playback. */ }
    }
}

// Ephemeral source display state, not a PlaybackInfo cache. Each UI
// action runs in a new process; retain only the sanitized rendered fields.
enum PreviewSourceSnapshot {
    struct Value: Codable {
        let itemID: String
        let rows: [[String: String]]
        let suffix: String
    }
    static let lifetime: TimeInterval = 7200
    static let maxBytes = 8 * 1024 * 1024
    static func directory() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("source-display-v1", isDirectory: true)
    }
    static func file(_ id: String) -> URL? {
        guard UUID(uuidString: id) != nil else { return nil }
        return directory().appendingPathComponent(id + ".json")
    }
    static func clear() { try? FileManager.default.removeItem(at: directory()) }
    static func save(_ value: Value, requestID: String) -> String {
        guard PreviewRequest.current(requestID), let target = file(requestID),
              let data = try? JSONEncoder().encode(value), data.count <= maxBytes else { return "" }
        do {
            let fm = FileManager.default
            try fm.createDirectory(at: directory(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            guard PreviewRequest.current(requestID) else { return "" }
            try data.write(to: target, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: target.path)
            let files = (try? fm.contentsOfDirectory(at: directory(), includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            let ranked = files.filter { $0.pathExtension == "json" && $0 != target }.compactMap { url -> (URL, Date)? in
                guard let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
                return (url, date)
            }.sorted { $0.1 > $1.1 }
            for (index, entry) in ranked.enumerated() where index >= 2 || Date().timeIntervalSince(entry.1) > lifetime {
                guard PreviewRequest.current(requestID) else { return "" }
                try? fm.removeItem(at: entry.0)
            }
            return PreviewRequest.current(requestID) ? requestID : ""
        } catch { return "" }
    }
    static func load(_ id: String, itemID: String) -> Value? {
        guard let target = file(id),
              let attributes = try? target.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
              let date = attributes.contentModificationDate, let size = attributes.fileSize,
              (0...lifetime).contains(Date().timeIntervalSince(date)), size <= maxBytes,
              let data = try? Data(contentsOf: target), let value = try? JSONDecoder().decode(Value.self, from: data),
              value.itemID == itemID else { return nil }
        return value
    }
}

// Short-lived, account-scoped render snapshots for Back only. Never store
// raw API responses, credentials, signed streams or playback information.
// A short-lived, account-scoped snapshot shared by separate Alfred helper invocations.
// Only browse fields are stored; no external URLs, credentials or source links.
enum PreviewContinueSnapshot {
    static let ttl = PreviewPresentation.continueFreshTTL
    struct Value: Codable {
        var items: [JellyfinItem]
        var nextIDs: Set<String>
        let resumeUnavailable: Bool
        let nextUnavailable: Bool
        var expanded: Bool? = nil
        var lastAttempt: Date? = nil
        var fetchedAt: Date? = nil
        var lastError: String? = nil
        var requestedLimit: Int? = nil
        // beta.1 full snapshots remain readable (missing expanded means old full fetch).
        var isComplete: Bool { (expanded ?? true) && !resumeUnavailable && !nextUnavailable }
        var isStale: Bool {
            guard let fetchedAt else { return false }
            return Date().timeIntervalSince(fetchedAt) > PreviewContinueSnapshot.ttl
        }
    }
    static func directory() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("continue-snapshot-v1", isDirectory: true)
    }
    static func file(_ account: PreviewAccount) -> URL {
        let parts = [account.server, account.deviceID, account.login.User.Id]
        let data = (try? JSONSerialization.data(withJSONObject: parts)) ?? Data()
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return directory().appendingPathComponent(hash + ".json")
    }
    static func clear() { PreviewContinueWorker.invalidate(hard: true) }
    static func load(_ account: PreviewAccount) -> Value? {
        let url = file(account)
        guard let info = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
              let modified = info.contentModificationDate, let size = info.fileSize, size <= 2_000_000,
              let bytes = try? Data(contentsOf: url),
              var value = try? JSONDecoder().decode(Value.self, from: bytes), value.items.count <= 150 else { return nil }
        let fetched = value.fetchedAt ?? modified
        let now = Date()
        let state = PreviewPresentation.continueCacheState(complete: value.isComplete,
            fetchedAge: now.timeIntervalSince(fetched), modifiedAge: now.timeIntervalSince(modified))
        guard state != .miss else { return nil }
        // Inconsistent timestamps must not make a shelf look fresher than it is.
        value.fetchedAt = min(fetched, modified)
        // Older or differently capped snapshots remain provisional. Never show
        // more than the currently selected limit, even before live refresh.
        let cap = PreviewPreferences.load().resolvedContinueLimit
        if value.requestedLimit != cap {
            let old = value.items
            let ranked = PreviewPresentation.boundedContinue(
                resume: old.filter { !value.nextIDs.contains($0.Id) },
                next: old.filter { value.nextIDs.contains($0.Id) }, limit: cap)
            value.items = ranked.items
            value.nextIDs = ranked.nextIDs
        } else {
            value.items = Array(value.items.prefix(cap))
            value.nextIDs.formIntersection(Set(value.items.map(\.Id)))
        }
        return value
    }
    // Worker holds the coordinator lock across generation check and commit.
    static func sanitized(_ value: Value) throws -> Value {
        // Explicit allowlist: sufficient for browse labels, selection and poster caching.
        let keys: Set<String> = ["Id", "Name", "Type", "ProductionYear", "SeriesId", "ParentIndexNumber", "IndexNumber",
            "UserData", "RunTimeTicks", "ImageTags", "BackdropImageTags", "ParentBackdropItemId", "ParentBackdropImageTags",
            "SeriesPrimaryImageTag", "ParentLogoItemId", "ParentLogoImageTag", "CollectionType", "ChildCount", "SeriesName", "IsFolder", "aiostreams"]
        let items = try value.items.map { item -> JellyfinItem in
                let encoded = try JSONEncoder().encode(item)
                guard let fields = try JSONSerialization.jsonObject(with: encoded) as? UI else { throw AIOClientError.invalidResponse }
                let filtered = fields.filter { keys.contains($0.key) }
                return try JSONDecoder().decode(JellyfinItem.self, from: JSONSerialization.data(withJSONObject: filtered))
            }
        return Value(items: items, nextIDs: value.nextIDs, resumeUnavailable: value.resumeUnavailable,
                     nextUnavailable: value.nextUnavailable, expanded: value.expanded, lastAttempt: value.lastAttempt, fetchedAt: value.fetchedAt, lastError: value.lastError, requestedLimit: value.requestedLimit)
    }
    static func saveVerified(_ value: Value, account: PreviewAccount) throws {
        let bytes = try JSONEncoder().encode(sanitized(value))
        guard value.isComplete, value.requestedLimit == PreviewPreferences.load().resolvedContinueLimit,
              value.items.count <= (value.requestedLimit ?? 0), bytes.count <= 2_000_000 else { throw AIOClientError.invalidResponse }
        try FileManager.default.createDirectory(at: directory(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let url = file(account)
        try bytes.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

// The native process is short-lived; a detached copy owns each bounded refresh.
// A cross-process lock serializes generation changes, job reservation and cache
// commits. The UI request marker is used only for screen updates, never for
// worker completion. No credentials/URLs in arguments or job records.
enum PreviewContinueWorker {
    struct Job: Codable {
        let id: String
        let generation: String
        let started: Date
        var completed: Date? = nil
        var success = false
        var limit: Int? = nil
    }
    struct LaneValue: Codable {
        let items: [JellyfinItem]
        let started: Date
        let fetched: Date
        let limit: Int
        let pending: [String: Date]
    }
    struct Shelf {
        let snapshot: PreviewContinueSnapshot.Value?
        let active: Bool
        let verified: Bool
        let revision: String
        var live: Bool = false
    }
    enum Failure: Error { case lock, invalid }
    // POSIX record locks are process-scoped, so serialize sibling Swift tasks
    // as well as other native processes.
    private static let processLock = NSLock()
    static func directory() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("continue-worker-v1", isDirectory: true)
    }
    static func key(_ account: PreviewAccount) -> String {
        PreviewContinueSnapshot.file(account).deletingPathExtension().lastPathComponent
    }
    static func validKey(_ key: String) -> Bool {
        key.count == 65 && ["r", "n"].contains(String(key.suffix(1)))
            && key.dropLast().allSatisfy { "0123456789abcdef".contains($0) }
    }
    static func laneKey(_ account: PreviewAccount, resume: Bool) -> String {
        key(account) + (resume ? "r" : "n")
    }
    static func laneFile(_ key: String) -> URL { directory().appendingPathComponent(key + "-state.json") }
    static func lane(_ key: String) -> LaneValue? {
        guard validKey(key), let data = try? Data(contentsOf: laneFile(key)), data.count <= 2_000_000,
              let value = try? JSONDecoder().decode(LaneValue.self, from: data),
              value.limit == PreviewPreferences.load().resolvedContinueLimit,
              value.items.count <= value.limit, (0...86400).contains(Date().timeIntervalSince(value.fetched)) else { return nil }
        return value
    }
    static func jobFile(_ key: String) -> URL { directory().appendingPathComponent(key + ".json") }
    static func generationFile() -> URL { directory().appendingPathComponent("generation") }
    static func locked<T>(_ work: () throws -> T) throws -> T {
        processLock.lock()
        defer { processLock.unlock() }
        try FileManager.default.createDirectory(at: directory(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let fd = Darwin.open(directory().appendingPathComponent("lock").path, O_CREAT | O_RDWR, mode_t(0o600))
        guard fd >= 0 else { throw Failure.lock }
        defer { Darwin.close(fd) }
        guard Darwin.lockf(fd, F_LOCK, 0) == 0 else { throw Failure.lock }
        defer { _ = Darwin.lockf(fd, F_ULOCK, 0) }
        return try work()
    }
    static func write(_ data: Data, to file: URL) throws {
        try data.write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
    static func generation() throws -> String {
        if let value = try? String(contentsOf: generationFile(), encoding: .utf8), UUID(uuidString: value) != nil {
            return value
        }
        let value = UUID().uuidString
        try write(Data(value.utf8), to: generationFile())
        return value
    }
    static func read(_ key: String) -> Job? {
        guard validKey(key), let info = try? jobFile(key).resourceValues(forKeys: [.fileSizeKey]),
              let size = info.fileSize, size <= 2_100_000,
              let data = try? Data(contentsOf: jobFile(key)),
              let job = try? JSONDecoder().decode(Job.self, from: data),
              job.generation == (try? generation()),
              job.limit == PreviewPreferences.load().resolvedContinueLimit else { return nil }
        return job
    }
    static func store(_ job: Job, key: String) throws {
        let data = try JSONEncoder().encode(job)
        guard data.count <= 2_100_000 else { throw Failure.invalid }
        try write(data, to: jobFile(key))
    }
    static func invalidate(hard: Bool) {
        do {
            try locked {
                try write(Data(UUID().uuidString.utf8), to: generationFile())
                if hard {
                    try? FileManager.default.removeItem(at: PreviewContinueSnapshot.directory())
                    for file in (try? FileManager.default.contentsOfDirectory(at: directory(), includingPropertiesForKeys: nil)) ?? []
                        where file.pathExtension == "json" { try? FileManager.default.removeItem(at: file) }
                }
            }
            PreviewRequest.launchTrace(hard ? "cw invalidate hard" : "cw invalidate dirty")
        } catch { PreviewRequest.launchTrace("cw invalidate failed") }
    }
    static func current(_ key: String, _ id: String) -> Bool {
        (try? locked {
            guard let job = read(key) else { return false }
            return job.id == id && job.completed == nil
        }) ?? false
    }
    static func state(_ key: String) -> Job? {
        (try? locked { read(key) }) ?? nil
    }
    static func view(_ account: PreviewAccount) -> Shelf {
        (try? locked {
            let rk = laneKey(account, resume: true), nk = laneKey(account, resume: false)
            let r = lane(rk), n = lane(nk), rj = read(rk), nj = read(nk)
            let old = PreviewContinueSnapshot.load(account)
            let oldNextIDs = old?.nextIDs ?? []
            let oldItems = old?.items ?? []
            let resume: [JellyfinItem] = r?.items ?? oldItems.filter { !oldNextIDs.contains($0.Id) }
            let next: [JellyfinItem] = n?.items ?? oldItems.filter { oldNextIDs.contains($0.Id) }
            let pending = r?.pending ?? [:]
            let visibleNext = PreviewPresentation.continueVisibleNext(next, pending: pending, nextStarted: n?.started)
            let cap = PreviewPreferences.load().resolvedContinueLimit
            let live = PreviewContinueSocket.liveLocked(key(account))
            let projection = PreviewContinueSocket.projectLocked(account, resume: resume, next: visibleNext,
                                                                  nextStarted: n?.started, resumeStarted: r?.started)
            let merged = PreviewPresentation.boundedContinue(resume: projection.resume, next: projection.next, limit: cap)
            let active = [rj, nj].contains { job in job.map { $0.completed == nil } ?? false }
            let now = Date()
            let resumeFresh = r.map { now.timeIntervalSince($0.fetched) <= (live ? 90 : 15) } ?? false
            let nextFresh = n.map { now.timeIntervalSince($0.fetched) <= (live ? 150 : 90) } ?? false
            let verified = resumeFresh && nextFresh && (rj.map { $0.completed == nil || $0.success } ?? false)
                && (nj.map { $0.completed == nil || $0.success } ?? false)
                && !pending.values.contains { date in n.map { $0.started < date } ?? true }
            let dates = [r?.fetched, n?.fetched].compactMap { $0 }
            let snapshot: PreviewContinueSnapshot.Value? = r == nil && n == nil && old == nil && merged.items.isEmpty ? nil :
                .init(items: merged.items, nextIDs: merged.nextIDs,
                      resumeUnavailable: r == nil, nextUnavailable: n == nil,
                      expanded: r != nil && n != nil, fetchedAt: dates.min() ?? old?.fetchedAt,
                      requestedLimit: cap)
            // Compare content, not polling timestamps: unchanged scrobbles never redraw the grid.
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let data = (try? encoder.encode(merged.items)) ?? Data()
            let signature = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            let revision = PreviewArtwork.digest(signature + "|" + merged.nextIDs.sorted().joined(separator: ",")
                + "|" + String(verified) + "|" + String(snapshot == nil) + "|" + String(snapshot == nil && active) + "|" + String(live))
            return Shelf(snapshot: snapshot, active: active, verified: verified, revision: revision, live: live)
        }) ?? Shelf(snapshot: nil, active: false, verified: false, revision: "")
    }
    static func ensure(_ account: PreviewAccount, resume: Bool, force: Bool = false) {
        let key = laneKey(account, resume: resume)
        let reservation: Job?
        do {
            reservation = try locked {
                let now = Date()
                if let old = read(key), old.completed == nil, now.timeIntervalSince(old.started) <= 120 { return nil }
                let existing = lane(key)
                let previousJob = read(key)
                let pending = lane(laneKey(account, resume: true))?.pending ?? [:]
                let live = PreviewContinueSocket.liveLocked(Self.key(account))
                let resumeLane = lane(laneKey(account, resume: true))
                let currentResume = resumeLane?.items ?? []
                let projection = !resume ? PreviewContinueSocket.projectLocked(account, resume: currentResume,
                    next: existing?.items ?? [], nextStarted: existing?.started, resumeStarted: resumeLane?.started) : nil
                let transition = !resume && (pending.values.contains { date in existing.map { $0.started < date } ?? true }
                    || projection?.transition == true)
                let interval: TimeInterval = resume ? (live ? 60 : 4) : (live ? 120 : 60)
                let connectedAt = live ? PreviewContinueSocket.leaseLocked(Self.key(account))?.connectedAt : nil
                let reconnectDue = connectedAt.map { date in existing.map { $0.fetched < date } ?? true } ?? false
                // Back off failures, including pending transitions; manual refresh bypasses only completed jobs.
                if !force, let job = previousJob, let completed = job.completed,
                   !job.success, now.timeIntervalSince(completed) < 15 { return nil }
                if !force, !transition, !reconnectDue, let existing, let job = previousJob, job.success,
                   now.timeIntervalSince(existing.fetched) < interval { return nil }
                let job = Job(id: UUID().uuidString, generation: try generation(), started: now,
                              limit: PreviewPreferences.load().resolvedContinueLimit)
                try store(job, key: key)
                return job
            }
        } catch { return }
        guard let reservation else { return }
        let worker = Process()
        worker.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        worker.arguments = ["cw-worker", key, reservation.id]
        worker.standardInput = FileHandle.nullDevice
        worker.standardOutput = FileHandle.nullDevice
        worker.standardError = FileHandle.nullDevice
        do {
            try worker.run()
            PreviewRequest.launchTrace(resume ? "cw resume dispatched" : "cw next dispatched")
        } catch {
            finish(key, reservation.id, account: account, page: nil)
        }
    }
    static func finish(_ key: String, _ id: String, account: PreviewAccount, page: JellyfinPage?) {
        do {
            try locked {
                guard var job = read(key), job.id == id, job.completed == nil, let cap = job.limit else { return }
                if let page {
                    do {
                        let resume = key.hasSuffix("r")
                        let old = lane(key)
                        let fallback = PreviewContinueSnapshot.load(account)
                        let fallbackNextIDs = fallback?.nextIDs ?? []
                        let previous: [JellyfinItem] = old?.items ?? (fallback?.items ?? []).filter { !fallbackNextIDs.contains($0.Id) }
                        let items = Array(page.Items.prefix(cap)).filter {
                            (try? AIOStreamsLink.normalizedID($0.Id)) != nil && ["Movie", "Episode"].contains($0.Type ?? "")
                        }
                        let raw = PreviewContinueSnapshot.Value(items: items, nextIDs: [], resumeUnavailable: false, nextUnavailable: false)
                        let safe = try PreviewContinueSnapshot.sanitized(raw).items
                        let observed = Date()
                        let pending = resume ? PreviewPresentation.continuePendingTransitions(
                            previous: previous, current: safe, pending: old?.pending ?? [:],
                            observed: observed, nextStarted: lane(laneKey(account, resume: false))?.started) : [:]
                        let value = LaneValue(items: safe, started: job.started, fetched: observed, limit: cap, pending: pending)
                        let bytes = try JSONEncoder().encode(value)
                        guard bytes.count <= 2_000_000 else { throw Failure.invalid }
                        try write(bytes, to: laneFile(key))
                        job.success = true
                        // Reconcile under the existing lock, only on successful
                        // lane commits; no additional network requests.
                        PreviewContinueSocket.reconcileLocked(account)
                    } catch { job.success = false }
                }
                job.completed = Date()
                try store(job, key: key)
                PreviewRequest.launchTrace("cw lane " + (key.hasSuffix("r") ? "resume" : "next") + (job.success ? " committed" : " failed"))
            }
        } catch { PreviewRequest.launchTrace("cw lane commit failed") }
    }
}

// A leased, read-only socket worker. The visible CW pulse renews its lease.
final class PreviewSocketRedirectGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}
enum PreviewContinueSocket {
    typealias Event = PreviewPresentation.ContinueEvent
    struct Lease: Codable {
        let id: String
        let generation: String
        var request: String
        var touched: Date
        var heartbeat: Date?
        var connectedAt: Date?
        var workerTick: Date?
        var retryAfter: Date?
    }
    typealias Delta = PreviewPresentation.ContinueDelta
    struct Journal: Codable {
        let generation: String
        var entries: [String: Delta]
    }
    static func file(_ key: String, _ kind: String) -> URL {
        PreviewContinueWorker.directory().appendingPathComponent(key + "-socket-" + kind + ".json")
    }
    static func read<T: Decodable>(_ type: T.Type, _ url: URL) -> T? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 2_000_000,
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    static func write<T: Encodable>(_ value: T, _ url: URL) throws {
        let data = try JSONEncoder().encode(value)
        guard data.count <= 2_000_000 else { throw PreviewContinueWorker.Failure.invalid }
        try PreviewContinueWorker.write(data, to: url)
    }
    // All *Locked helpers require the existing cross-process CW lock.
    static func leaseLocked(_ key: String) -> Lease? {
        guard let lease = read(Lease.self, file(key, "lease")),
              lease.generation == (try? PreviewContinueWorker.generation()) else { return nil }
        return lease
    }
    static func alive(_ lease: Lease) -> Bool {
        (0...20).contains(Date().timeIntervalSince(lease.touched)) && PreviewRequest.current(lease.request)
    }
    static func journalLocked(_ key: String) throws -> Journal {
        let gen = try PreviewContinueWorker.generation()
        var journal = read(Journal.self, file(key, "events-v2")) ?? Journal(generation: gen, entries: [:])
        if journal.generation != gen { journal = Journal(generation: gen, entries: [:]) }
        let order = PreviewPresentation.continueOrderedEvents(journal.entries, now: Date())
        journal.entries = Dictionary(uniqueKeysWithValues: order.prefix(96).compactMap { id in
            journal.entries[id].map { (id, $0) }
        })
        return journal
    }
    static func storeJournalLocked(_ journal: Journal, _ key: String) throws {
        // Prefer unacknowledged entries. Bound encoded bytes as well as count;
        // never discard the entire journal on a large hydrated item.
        let order = Array(PreviewPresentation.continueOrderedEvents(journal.entries, now: Date()).prefix(96))
        var count = order.count
        while true {
            let entries = Dictionary(uniqueKeysWithValues: order.prefix(count).compactMap { id in
                journal.entries[id].map { (id, $0) }
            })
            let value = Journal(generation: journal.generation, entries: entries)
            let data = try JSONEncoder().encode(value)
            if data.count <= 2_000_000 {
                try PreviewContinueWorker.write(data, to: file(key, "events-v2"))
                if count < journal.entries.count {
                    PreviewRequest.launchTrace("cw journal bounded dropped=\(journal.entries.count - count)")
                }
                return
            }
            count = max(0, count - max(1, count / 4))
        }
    }
    // Run after publishing the Resume page, never on the UI path. Reserve
    // at most two checks and release the cross-process lock before HTTP.
    static func verifyOmissions(_ account: PreviewAccount, client: JellyfinClient,
                                laneKey: String, jobID: String) async {
        let key = PreviewContinueWorker.key(account)
        do {
            let probes: [(String, Delta)] = try PreviewContinueWorker.locked {
                guard let job = PreviewContinueWorker.read(laneKey), job.id == jobID, job.success,
                      let lane = PreviewContinueWorker.lane(laneKey), lane.started == job.started else { return [] }
                let ids = Set(lane.items.compactMap { try? AIOStreamsLink.normalizedID($0.Id) })
                var journal = try journalLocked(key)
                let candidates = journal.entries.filter {
                    PreviewPresentation.continueNeedsVerification($0.key, delta: $0.value,
                        resumeIDs: ids, started: lane.started)
                }.sorted { a, b in
                    let lhs = a.value.lastVerification ?? .distantPast
                    let rhs = b.value.lastVerification ?? .distantPast
                    return lhs == rhs ? a.value.received > b.value.received : lhs < rhs
                }
                let selected = candidates.prefix(2).map { ($0.key, $0.value) }
                for (id, _) in selected { journal.entries[id]?.lastVerification = Date() }
                if !selected.isEmpty { try storeJournalLocked(journal, key) }
                return selected
            }
            for (id, pending) in probes {
                guard !Task.isCancelled, let item = try? await client.item(itemID: id, timeout: 5) else { continue }
                try PreviewContinueWorker.locked {
                    guard let job = PreviewContinueWorker.read(laneKey), job.id == jobID, job.success else { return }
                    var journal = try journalLocked(key)
                    guard let current = journal.entries[id],
                          PreviewPresentation.continueVerifiedCompletion(id, pending: pending,
                              current: current, item: item) else { return }
                    journal.entries.removeValue(forKey: id)
                    try storeJournalLocked(journal, key)
                    PreviewRequest.launchTrace("cw verified completed item removed from event journal")
                }
            }
        } catch { PreviewRequest.launchTrace("cw omission verification deferred") }
    }
    static func reconcileLocked(_ account: PreviewAccount) {
        do {
            let key = PreviewContinueWorker.key(account)
            var journal = try journalLocked(key)
            guard !journal.entries.isEmpty else { return }
            let r = PreviewContinueWorker.lane(PreviewContinueWorker.laneKey(account, resume: true))
            let n = PreviewContinueWorker.lane(PreviewContinueWorker.laneKey(account, resume: false))
            let before = journal.entries
            let after = PreviewPresentation.continueReconcileEvents(before, resume: r?.items ?? [],
                resumeStarted: r?.started, next: n?.items ?? [], nextStarted: n?.started, now: Date())
            let changed = before.count != after.count || after.contains { entry in
                before[entry.key]?.acknowledged != entry.value.acknowledged
                    || (before[entry.key]?.item == nil && entry.value.item != nil)
            }
            guard changed else { return }
            journal.entries = after
            try storeJournalLocked(journal, key)
            PreviewRequest.launchTrace("cw journal reconciled pending=\(after.values.filter { $0.acknowledged == nil }.count) total=\(after.count)")
        } catch { PreviewRequest.launchTrace("cw journal reconciliation failed") }
    }
    static func touch(_ account: PreviewAccount, request: String?) {
        guard let request, PreviewRequest.current(request) else { return }
        let key = PreviewContinueWorker.key(account)
        let spawn = try? PreviewContinueWorker.locked { () -> String? in
            let now = Date()
            if var lease = leaseLocked(key) {
                if let retry = lease.retryAfter, retry > now { return nil }
                if lease.retryAfter == nil, now.timeIntervalSince(lease.touched) <= 20,
                   let tick = lease.workerTick, now.timeIntervalSince(tick) <= 5 {
                    lease.request = request
                    lease.touched = now
                    try write(lease, file(key, "lease"))
                    return nil
                }
            }
            let id = UUID().uuidString
            try write(Lease(id: id, generation: try PreviewContinueWorker.generation(),
                            request: request, touched: now, workerTick: now), file(key, "lease"))
            return id
        }
        guard let id = spawn else { return }
        let worker = Process()
        worker.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
        worker.arguments = ["cw-socket", key, id]
        worker.standardInput = FileHandle.nullDevice
        worker.standardOutput = FileHandle.nullDevice
        worker.standardError = FileHandle.nullDevice
        do { try worker.run(); PreviewRequest.launchTrace("cw socket dispatched") }
        catch { ended(key, id) }
    }
    static func liveLocked(_ key: String) -> Bool {
        guard let lease = leaseLocked(key), alive(lease), let heartbeat = lease.heartbeat else { return false }
        return (0...75).contains(Date().timeIntervalSince(heartbeat))
            && (lease.workerTick.map { (0...5).contains(Date().timeIntervalSince($0)) } ?? false)
    }
    static func current(_ key: String, _ id: String) -> Bool {
        (try? PreviewContinueWorker.locked {
            guard let lease = leaseLocked(key), lease.id == id, alive(lease) else { return false }
            if let heartbeat = lease.heartbeat, Date().timeIntervalSince(heartbeat) > 75 { return false }
            return true
        }) ?? false
    }
    static func tick(_ key: String, _ id: String) -> Bool {
        (try? PreviewContinueWorker.locked {
            guard var lease = leaseLocked(key), lease.id == id, alive(lease) else { return false }
            lease.workerTick = Date()
            try write(lease, file(key, "lease"))
            return true
        }) ?? false
    }
    static func beat(_ key: String, _ id: String) {
        try? PreviewContinueWorker.locked {
            guard var lease = leaseLocked(key), lease.id == id, alive(lease) else { return }
            if lease.heartbeat == nil { lease.connectedAt = Date(); PreviewRequest.launchTrace("cw socket connected") }
            lease.heartbeat = Date()
            try write(lease, file(key, "lease"))
        }
    }
    static func ended(_ key: String, _ id: String) {
        try? PreviewContinueWorker.locked {
            guard var lease = leaseLocked(key), lease.id == id else { return }
            lease.heartbeat = nil
            lease.retryAfter = Date().addingTimeInterval(10)
            try write(lease, file(key, "lease"))
        }
        PreviewRequest.launchTrace("cw socket closed")
    }
    static func knownLocked(_ account: PreviewAccount) -> [JellyfinItem] {
        let r = PreviewContinueWorker.lane(PreviewContinueWorker.laneKey(account, resume: true))?.items ?? []
        let n = PreviewContinueWorker.lane(PreviewContinueWorker.laneKey(account, resume: false))?.items ?? []
        return r + n + (PreviewContinueSnapshot.load(account)?.items ?? [])
    }
    static func ingest(_ account: PreviewAccount, _ key: String, _ id: String, events: [Event]) {
        try? PreviewContinueWorker.locked {
            guard let lease = leaseLocked(key), lease.id == id, alive(lease) else { return }
            var journal = try journalLocked(key)
            let known = knownLocked(account)
            var accepted = 0
            for event in events.prefix(256) {
                guard let itemID = try? AIOStreamsLink.normalizedID(event.ItemId),
                      let ticks = event.PlaybackPositionTicks, ticks >= 0, event.Played != nil,
                      PreviewPresentation.continueEventDate(event.LastPlayedDate) != nil else { continue }
                let old = journal.entries[itemID]
                if let old, PreviewPresentation.continueSameEvent(old.event, event) { continue }
                let item = known.first { (try? AIOStreamsLink.normalizedID($0.Id)) == itemID } ?? old?.item
                if let item, PreviewPresentation.continueEventIsOlder(event, than: item) { continue }
                if let oldDate = PreviewPresentation.continueEventDate(old?.event.LastPlayedDate),
                   let newDate = PreviewPresentation.continueEventDate(event.LastPlayedDate), newDate < oldDate { continue }
                if ticks == 0 && item == nil && old == nil { continue }
                let wasResume = (old?.event.PlaybackPositionTicks ?? 0) > 0 || old?.wasResume == true
                    || (item?.UserData?.PlaybackPositionTicks ?? 0) > 0
                journal.entries[itemID] = Delta(event: event, received: Date(), item: item, attempted: old?.attempted, wasResume: wasResume)
                accepted += 1
            }
            guard accepted > 0 else { return }
            try storeJournalLocked(journal, key)
            PreviewRequest.launchTrace("cw socket delta count=\(accepted)")
        }
    }
    static func reserveUnknown(_ account: PreviewAccount, _ key: String, _ id: String) -> String? {
        try? PreviewContinueWorker.locked {
            guard let lease = leaseLocked(key), lease.id == id, alive(lease) else { return nil }
            var journal = try journalLocked(key)
            let known = knownLocked(account)
            guard let candidate = journal.entries.filter({ entry in
                entry.value.item == nil && (entry.value.event.PlaybackPositionTicks ?? 0) > 0
                    && !known.contains { (try? AIOStreamsLink.normalizedID($0.Id)) == entry.key }
                    && (entry.value.attempted.map { Date().timeIntervalSince($0) >= 15 } ?? true)
            }).max(by: { $0.value.received < $1.value.received }) else { return nil }
            journal.entries[candidate.key]?.attempted = Date()
            try storeJournalLocked(journal, key)
            return candidate.key
        }
    }
    static func hydrated(_ account: PreviewAccount, _ key: String, _ id: String, item: JellyfinItem) {
        try? PreviewContinueWorker.locked {
            guard let lease = leaseLocked(key), lease.id == id, alive(lease),
                  let itemID = try? AIOStreamsLink.normalizedID(item.Id) else { return }
            var journal = try journalLocked(key)
            guard journal.entries[itemID] != nil, ["Movie", "Episode"].contains(item.Type ?? "") else { return }
            let raw = PreviewContinueSnapshot.Value(items: [item], nextIDs: [], resumeUnavailable: false, nextUnavailable: false)
            journal.entries[itemID]?.item = try PreviewContinueSnapshot.sanitized(raw).items.first
            try storeJournalLocked(journal, key)
            PreviewRequest.launchTrace("cw socket item hydrated")
        }
    }
    // Separate overlay protects a newer event from a slow REST response.
    static func projectLocked(_ account: PreviewAccount, resume: [JellyfinItem], next: [JellyfinItem],
                              nextStarted: Date?, resumeStarted: Date? = nil)
        -> (resume: [JellyfinItem], next: [JellyfinItem], transition: Bool) {
        let key = PreviewContinueWorker.key(account)
        guard let journal = try? journalLocked(key) else { return (resume, next, false) }
        return PreviewPresentation.continueEventProjection(resume: resume, next: next,
            events: journal.entries, nextStarted: nextStarted, resumeStarted: resumeStarted)
    }
    static func run(account: PreviewAccount, key: String, id: String) async {
        guard current(key, id), let client = try? account.client(),
              let endpoint = try? client.endpoint("socket", query: [.init(name: "deviceId", value: account.deviceID)]),
              var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "https" else { ended(key, id); return }
        components.scheme = "wss"
        guard let url = components.url else { ended(key, id); return }
        var request = URLRequest(url: url)
        request.setValue(account.login.AccessToken, forHTTPHeaderField: "X-Emby-Token")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 86400
        let session = URLSession(configuration: config, delegate: PreviewSocketRedirectGuard(), delegateQueue: nil)
        let socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = 512_000
        socket.resume()
        defer { socket.cancel(with: .normalClosure, reason: nil); session.invalidateAndCancel(); ended(key, id) }
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                while !Task.isCancelled && current(key, id) {
                    do {
                        let frame = try await socket.receive()
                        let bytes: Data
                        switch frame {
                        case .string(let text): bytes = Data(text.utf8)
                        case .data(let data): bytes = data
                        @unknown default: continue
                        }
                        guard bytes.count <= 512_000,
                              let object = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any],
                              let type = object["MessageType"] as? String else { continue }
                        if type == "ForceKeepAlive" {
                            beat(key, id)
                            try await socket.send(.string("{\"MessageType\":\"KeepAlive\"}"))
                        } else if type == "KeepAlive" {
                            beat(key, id)
                        } else if type == "UserDataChanged",
                                  let frame = try? JSONDecoder().decode(PreviewPresentation.ContinueEventFrame.self, from: bytes),
                                  let payload = frame.Data, payload.UserId == account.login.User.Id {
                            beat(key, id)
                            ingest(account, key, id, events: payload.UserDataList)
                        }
                    } catch {
                        let code = (error as NSError).code
                        PreviewRequest.launchTrace("cw socket receive failed code=" + String(code))
                        break
                    }
                }
            }
            group.addTask {
                let started = Date()
                while !Task.isCancelled && current(key, id) {
                    guard tick(key, id) else { break }
                    let connected = (try? PreviewContinueWorker.locked { liveLocked(key) }) ?? false
                    if !connected && Date().timeIntervalSince(started) > 15 { break }
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
            group.addTask {
                while !Task.isCancelled && current(key, id) {
                    if let target = reserveUnknown(account, key, id),
                       let item = try? await client.item(itemID: target, timeout: 8),
                       (try? AIOStreamsLink.normalizedID(item.Id)) == target {
                        hydrated(account, key, id, item: item)
                    }
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
            _ = await group.next()
            socket.cancel(with: .normalClosure, reason: nil)
            group.cancelAll()
        }
    }
}

// Account-scoped, ephemeral recommendation snapshots. Only browse-safe metadata is retained.
enum PreviewSimilarSnapshot {
    static func directory() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("similar-snapshot-v1", isDirectory: true)
    }
    static func file(_ account: PreviewAccount, _ snapshot: String) -> URL {
        let key = PreviewArtwork.digest(account.server + "|" + account.login.User.Id + "|" + account.deviceID + "|" + snapshot)
        return directory().appendingPathComponent(key + ".json")
    }
    static func clear() { try? FileManager.default.removeItem(at: directory()) }
    static func load(_ account: PreviewAccount, _ snapshot: String) -> [JellyfinItem]? {
        let url = file(account, snapshot)
        guard let info = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]),
              let date = info.contentModificationDate, (0...1800).contains(Date().timeIntervalSince(date)),
              let size = info.fileSize, size <= 1_000_000,
              let bytes = try? Data(contentsOf: url), let items = try? JSONDecoder().decode([JellyfinItem].self, from: bytes),
              items.count <= 50 else { return nil }
        return items
    }
    static func save(_ items: [JellyfinItem], account: PreviewAccount, snapshot: String, requestID: String?) throws {
        guard let requestID, PreviewRequest.current(requestID) else { return }
        let keys: Set<String> = ["Id", "Name", "Type", "ProductionYear", "UserData", "RunTimeTicks",
            "ImageTags", "BackdropImageTags", "ParentBackdropItemId", "ParentBackdropImageTags",
            "ParentLogoItemId", "ParentLogoImageTag", "ChildCount", "IsFolder", "CommunityRating",
            "CriticRating", "aiostreams", "SeriesPrimaryImageTag", "SeriesId", "CollectionType"]
        let safe = try items.prefix(50).map { item -> UI in
            guard let fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? UI else { throw AIOClientError.invalidResponse }
            return fields.filter { keys.contains($0.key) }
        }
        let bytes = try JSONSerialization.data(withJSONObject: safe)
        guard bytes.count <= 1_000_000 else { throw AIOClientError.invalidResponse }
        let folder = directory()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let entries = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .compactMap { url -> (URL, Date)? in
                guard url.pathExtension == "json", let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
                return (url, date)
            }.sorted { $0.1 > $1.1 }
        for (index, entry) in entries.enumerated() where index >= 19 || Date().timeIntervalSince(entry.1) > 1800 {
            try? FileManager.default.removeItem(at: entry.0)
        }
        guard PreviewRequest.current(requestID) else { return }
        let url = file(account, snapshot)
        try bytes.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

// Short-lived parent-series flags, scoped by server, user and device.
// A timeout never invents a state or converts an episode flag to a series flag.
enum PreviewParentFavorites {
    struct Entry: Codable {
        let flag: Bool
        let checked: Date
    }
    static func directory() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("parent-favorites-v1", isDirectory: true)
    }
    static func file(_ account: PreviewAccount) -> URL {
        directory().appendingPathComponent(PreviewContinueSnapshot.file(account).lastPathComponent)
    }
    static func clear() { try? FileManager.default.removeItem(at: directory()) }
    static func entries(_ account: PreviewAccount) -> [String: Entry] {
        guard let data = try? Data(contentsOf: file(account)), data.count <= 128_000,
              let entries = try? JSONDecoder().decode([String: Entry].self, from: data) else { return [:] }
        return entries.filter { (0...60).contains(Date().timeIntervalSince($0.value.checked)) }
    }
    static func lookup(_ ids: [String], account: PreviewAccount, client: JellyfinClient,
                       fresh: Bool, requestID: String?, cacheOnly: Bool = false) async -> [String: Bool] {
        let ids = Array(Set(ids)).sorted()
        guard !ids.isEmpty else { return [:] }
        var entries = entries(account)
        if cacheOnly { return entries.filter { ids.contains($0.key) }.mapValues { $0.flag } }
        let wanted = fresh ? ids : ids.filter { entries[$0] == nil }
        if !wanted.isEmpty {
            let live = (try? await client.favoriteStates(itemIDs: wanted)) ?? [:]
            // A fresh read that fails is unknown, not a confidently stale label.
            for id in wanted { entries.removeValue(forKey: id) }
            for (id, flag) in live { entries[id] = Entry(flag: flag, checked: Date()) }
            if let requestID, PreviewRequest.current(requestID) {
                let bounded = Dictionary(uniqueKeysWithValues: entries.sorted { $0.value.checked > $1.value.checked }
                    .prefix(512).map { ($0.key, $0.value) })
                if let data = try? JSONEncoder().encode(bounded) {
                    try? FileManager.default.createDirectory(at: directory(), withIntermediateDirectories: true,
                        attributes: [.posixPermissions: 0o700])
                    if PreviewRequest.current(requestID) {
                        try? data.write(to: file(account), options: .atomic)
                        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file(account).path)
                    }
                }
            }
        }
        return entries.filter { ids.contains($0.key) }.mapValues { $0.flag }
    }
}

enum PreviewBrowseCache {
    static let ttl: TimeInterval = 45
    static func directory() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("browse-cache-v15", isDirectory: true)
    }
    static func file(account: PreviewAccount, mode: String, key: String, offset: Int) -> URL {
        let parts = [account.server, account.deviceID, account.login.User.Id, mode, key, String(offset)]
        let bytes = (try? JSONSerialization.data(withJSONObject: parts)) ?? Data()
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        return directory().appendingPathComponent(hash + ".json")
    }
    static func clear(includeContinue: Bool = true, preserveContinue: Bool = false) {
        try? FileManager.default.removeItem(at: directory())
        if includeContinue {
            if preserveContinue { PreviewContinueWorker.invalidate(hard: false) }
            else { PreviewContinueSnapshot.clear() }
            PreviewParentFavorites.clear()
        }
    }
    static func save(_ result: UI, jobs: [UI], account: PreviewAccount, mode: String, key: String, offset: Int) {
        guard ["search", "catalog", "watchlist"].contains(mode) else { return }
        do {
            let dir = directory()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let target = file(account: account, mode: mode, key: key, offset: offset)
            let data = try JSONSerialization.data(withJSONObject: ["render": result, "jobs": jobs])
            try data.write(to: target, options: .atomic)
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            let ranked = files.compactMap { url -> (URL, Date)? in
                guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
                      let date = values.contentModificationDate else { return nil }
                return (url, date)
            }.sorted { $0.1 > $1.1 }
            for (index, entry) in ranked.enumerated() where index >= 16 || Date().timeIntervalSince(entry.1) > ttl {
                try? FileManager.default.removeItem(at: entry.0)
            }
        } catch { /* Cache is optional. */ }
    }
    static func restore(account: PreviewAccount, mode: String, key: String, offset: Int, requestID: String?) async -> UI? {
        guard ["search", "catalog", "watchlist"].contains(mode), let requestID, PreviewRequest.current(requestID) else { return nil }
        let url = file(account: account, mode: mode, key: key, offset: offset)
        guard let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
              Date().timeIntervalSince(modified) >= 0, Date().timeIntervalSince(modified) <= ttl,
              let bytes = try? Data(contentsOf: url),
              let snapshot = (try? JSONSerialization.jsonObject(with: bytes)) as? UI,
              var result = snapshot["render"] as? UI,
              var jobs = snapshot["jobs"] as? [UI],
              var update = result["update"] as? UI, var ids = update["ids"] as? UI,
              var posters = ids["posters"] as? UI, var data = posters["data"] as? UI,
              var rows = data["src"] as? [UI] else { return nil }
        // Cached art may have been evicted; fall back to a normal fetch.
        for row in rows {
            if let image = row["posterImage.image"] as? UI, let path = image["src"] as? String,
               !FileManager.default.fileExists(atPath: path) { return nil }
        }
        // A detail visit may have populated the backdrop cache since this
        // snapshot was saved. Resolve the hashed keys again, not the old paths.
        let directory = PreviewArtwork.cacheDirectory(account: account)
        func refreshed(_ row: UI) -> UI {
            var updated = row
            let key = row["browseBackdropKey"] as? String
            updated["browseBackdropPath"] = PreviewArtwork.cachedBackdropPath(key: key, directory: directory)
                ?? Preview.neutralBrowseBackdrop()
            return updated
        }
        rows = rows.map(refreshed)
        jobs = jobs.map { job in
            var updated = job
            if let row = job["row"] as? UI { updated["row"] = refreshed(row) }
            return updated
        }
        // The saved snapshot may predate artwork pulses. Resolve disk hits
        // before the first restored frame; never request network art here.
        if !jobs.isEmpty, let client = try? account.client() {
            let items: [JellyfinItem] = jobs.compactMap { job in
                guard job["row"] != nil, let descriptor = job["item"],
                      let bytes = try? JSONSerialization.data(withJSONObject: descriptor) else { return nil }
                return try? JSONDecoder().decode(JellyfinItem.self, from: bytes)
            }
            var summaries: [String: PreviewPresentation.EpisodeWatchSummary] = [:]
            for item in items where PreviewPresentation.needsSeriesWatchSummary(item) {
                summaries[item.Id] = PreviewArtwork.cachedWatchSummary(item, directory: directory)
            }
            let paths = await PreviewArtwork(client: client, account: account).paths(for: items, cacheOnly: true, watchSummaries: summaries)
            guard PreviewRequest.current(requestID) else { return nil }
            var replacements: [String: UI] = [:]
            jobs = jobs.compactMap { job in
                guard var row = job["row"] as? UI, let uid = row["uid"] as? String,
                      let descriptor = job["item"] as? UI, let id = descriptor["Id"] as? String,
                      let item = items.first(where: { $0.Id == id }) else { return job }
                let summary = summaries[id]
                if let path = paths[id] {
                    row["posterImage.hidden"] = false
                    row["posterImage.image"] = ["type": "file", "src": path]
                }
                if item.Type == "Series" {
                    row.merge(Preview.watchBadgeProperties("posterCount", item: item, summary: summary)) { _, new in new }
                    row["posterSubtitle.text"] = PreviewPresentation.verifiedSeriesPosterSubtitle(item, summary: summary, hasArtwork: row["posterImage.hidden"] as? Bool == false) + PreviewPresentation.watchlistBadge(item)
                }
                replacements[uid] = row
                let needsImage = row["posterImage.hidden"] as? Bool != false
                let needsSummary = PreviewPresentation.needsSeriesWatchSummary(item) && summary == nil
                if !needsImage && !needsSummary { return nil }
                var updated = job
                updated["row"] = row
                updated["metadataOnly"] = !needsImage
                return updated
            }
            rows = rows.map { row in
                guard let uid = row["uid"] as? String else { return row }
                return replacements[uid] ?? row
            }
        }
        data["src"] = rows
        posters["data"] = data
        ids["posters"] = posters
        ids["browseBackdrop"] = Preview.browseBackdropUpdate(rows.first?["browseBackdropPath"] as? String)
        update["ids"] = ids
        result["update"] = update
        result["pulse"] = PreviewPrefetch.samplePulse()
        if !jobs.isEmpty {
            guard let jobFile = PreviewRequest.artworkJob(requestID),
                  let encoded = try? JSONSerialization.data(withJSONObject: jobs),
                  PreviewRequest.current(requestID),
                  (try? encoded.write(to: jobFile, options: .atomic)) != nil else { return nil }
            result["pulse"] = ["src": "run", "args": ["poster-artwork", "{var:requestID}", "1"],
                               "interval": 0.1, "intervalmode": "delay"]
        }
        return PreviewRequest.current(requestID) ? result : nil
    }
}

// Session-only profile: no account identifiers, titles, URLs or queries.
enum PreviewProfileStore {
    static var file: URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("performance-v1.json")
    }
    static func clear() { try? FileManager.default.removeItem(at: file) }
    static func load() -> [PreviewPerformance.Sample] {
        guard let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize,
              size <= 65536, let data = try? Data(contentsOf: file),
              let samples = try? JSONDecoder().decode([PreviewPerformance.Sample].self, from: data) else { return [] }
        return PreviewPerformance.bounded(samples)
    }
    static func append(_ sample: PreviewPerformance.Sample, requestID: String) {
        guard PreviewRequest.current(requestID), PreviewPerformance.validTime(sample.seconds) else { return }
        let samples = PreviewPerformance.bounded(load() + [sample])
        guard let data = try? JSONEncoder().encode(samples), PreviewRequest.current(requestID) else { return }
        // Existing request directory is private. Profiling must never block navigation on failure.
        do {
            try data.write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        } catch { }
    }
}

// Durable, account-scoped user choices, independent of temporary metadata.
enum PreviewFavorites {
    static func file(_ account: PreviewAccount) -> URL {
        let server = PreviewConnectionConfiguration.normalizedServer(account.server) ?? account.server
        let parts = [server, account.login.User.Id]
        let data = (try? JSONSerialization.data(withJSONObject: parts)) ?? Data()
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return PreviewPreferences.location.deletingLastPathComponent()
            .appendingPathComponent("favorites-v1", isDirectory: true)
            .appendingPathComponent(hash + ".json")
    }
    static func load(_ account: PreviewAccount) -> [String] {
        let url = file(account)
        guard let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize,
              size <= 32768, let data = try? Data(contentsOf: url),
              let ids = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return PreviewPresentation.favoriteIDs(ids)
    }
    static func save(_ ids: [String], account: PreviewAccount) throws {
        let url = file(account)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(PreviewPresentation.favoriteIDs(ids)).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

enum PreviewDetailCache {
    static func root() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("detail-cache-v7", isDirectory: true)
    }
    static func directory(_ account: PreviewAccount) -> URL {
        let parts = [account.server, account.deviceID, account.login.User.Id]
        let data = (try? JSONSerialization.data(withJSONObject: parts)) ?? Data()
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return root().appendingPathComponent(hash, isDirectory: true)
    }
    static func clear() {
        try? FileManager.default.removeItem(at: root())
        PreviewPrefetch.clear()
    }
    static func session(account: PreviewAccount, command: String, arguments: [String], requestID: String?) -> JellyfinNavigationCache? {
        guard let requestID, PreviewRequest.current(requestID) else { return nil }
        let fresh = command == "hero" || (command == "open" && arguments.count >= 2 && arguments[1] == "Series")
        let internalNavigation = ["hero-info", "hero-season", "hero-season-page", "hero-episode-page", "hero-seasons", "hero-row", "navigate-back"].contains(command)
        guard fresh || internalNavigation else { return nil }
        let dir = directory(account)
        if fresh { try? FileManager.default.removeItem(at: dir) }
        return JellyfinNavigationCache(directory: dir, allowRead: internalNavigation, canWrite: {
            PreviewRequest.current(requestID)
        })
    }
}

// A bounded, one-shot speculative request per browse page. Pulse receives
// session variables, not UI value placeholders (Alfred Pulse restriction).
enum PreviewPrefetch {
    static func root() -> URL {
        PreviewRequest.marker().deletingLastPathComponent().appendingPathComponent("prefetch-cache-v1", isDirectory: true)
    }
    static func clear() { try? FileManager.default.removeItem(at: root()) }
    static func cache(account: PreviewAccount, requestID: String, writable: Bool) -> JellyfinNavigationCache {
        let dir = root().appendingPathComponent(PreviewDetailCache.directory(account).lastPathComponent, isDirectory: true)
        return JellyfinNavigationCache(directory: dir, allowRead: true, canWrite: {
            writable && PreviewRequest.current(requestID)
        })
    }
    static func samplePulse() -> UI {
        guard PreviewPreferences.load().prefetch else { return ["interval": 0] }
        return ["src": "run", "args": ["prefetch-sample", "{var:requestID}", "{var:prefetchID}", "{var:prefetchKind}"],
         "interval": 0.2, "intervalmode": "delay"]
    }
    static func sample(id: String, kind: String) -> UI {
        let stop: UI = ["pulse": ["interval": 0]]
        guard PreviewPreferences.load().prefetch,
              let candidate = JellyfinPrefetchPolicy.candidate(id: id, kind: kind) else { return stop }
        let variables: UI = ["prefetchSampleID": candidate, "prefetchSampleKind": kind]
        let pulse: UI = ["src": "run", "args": ["prefetch-run", "{var:requestID}", "{var:prefetchID}", "{var:prefetchKind}",
                                                "{var:prefetchSampleID}", "{var:prefetchSampleKind}"],
                         "interval": 0.7, "intervalmode": "delay"]
        return ["variables": variables, "pulse": pulse]
    }
    static func run(requestID: String, id: String, kind: String, sampledID: String, sampledKind: String) async -> UI {
        let stop: UI = ["pulse": ["interval": 0]]
        guard PreviewPreferences.load().prefetch, PreviewRequest.current(requestID),
              let candidate = JellyfinPrefetchPolicy.stableCandidate(id: id, kind: kind, sampledID: sampledID, sampledKind: sampledKind),
              let account = try? PreviewKeychain.active(),
              var client = try? account.client() else { return stop }
        let store = cache(account: account, requestID: requestID, writable: true)
        let key = "item-" + candidate
        if store.load(key, maxAge: JellyfinPrefetchPolicy.maxAge) == nil {
            // No navigation-cache reads here: an old entry must not suppress
            // a fresh speculative fetch. Persist only under the current request.
            client.navigationCache = JellyfinNavigationCache(directory: store.directory, allowRead: false, canWrite: store.canWrite)
            _ = try? await client.item(itemID: candidate, timeout: JellyfinPrefetchPolicy.timeout)
        }
        return PreviewRequest.current(requestID) ? stop : [:]
    }
}

@main struct Preview {
    private enum ConnectionChoice {
        case connect(String, String, String), disconnect, cancel
    }

    @MainActor private static func connectionPrompt(configuration: PreviewConnectionConfiguration,
                                                     existing: PreviewAccount?) -> ConnectionChoice {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Connect AIOStreams"
        alert.informativeText = "Use the same Jellyfin server and profile as AIOStreams Desktop. Your password is used for sign-in only; the session stays in macOS Keychain."
        alert.addButton(withTitle: "Connect")
        alert.addButton(withTitle: "Cancel")
        if existing != nil { alert.addButton(withTitle: "Disconnect") }
        let server = NSTextField(string: configuration.server.isEmpty ? (existing?.server ?? "") : configuration.server)
        server.placeholderString = "https://your-server.example/jellyfin"
        server.isEditable = configuration.server.isEmpty
        let user = NSTextField(string: configuration.username.isEmpty ?
            (existing?.configuredUsername ?? existing?.login.User.Name ?? "") : configuration.username)
        user.placeholderString = "Username / profile"
        user.isEditable = configuration.username.isEmpty
        let password = NSSecureTextField(frame: .zero)
        password.placeholderString = "Password"
        let stack = NSStackView(views: [NSTextField(labelWithString: "Server URL"), server,
                                        NSTextField(labelWithString: "Username / profile"), user,
                                        NSTextField(labelWithString: "Password"), password])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.frame = NSRect(x: 0, y: 0, width: 400, height: 150)
        for field in [server, user, password] {
            field.widthAnchor.constraint(equalToConstant: 400).isActive = true
        }
        alert.accessoryView = stack
        alert.window.initialFirstResponder = server.stringValue.isEmpty ? server :
            (user.stringValue.isEmpty ? user : password)
        let response = alert.runModal()
        defer { password.stringValue = "" }
        if response == .alertFirstButtonReturn {
            return .connect(server.stringValue, user.stringValue, password.stringValue)
        }
        if response == .alertThirdButtonReturn, existing != nil {
            let confirm = NSAlert()
            confirm.messageText = "Disconnect this account?"
            confirm.informativeText = "Removes the local session and display caches. Server watch history is not changed."
            confirm.addButton(withTitle: "Disconnect")
            confirm.addButton(withTitle: "Cancel")
            if confirm.runModal() == .alertFirstButtonReturn { return .disconnect }
        }
        return .cancel
    }

    @MainActor private static func connectionNotice(_ title: String, _ message: String) {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private static func clearConnectionCaches() {
        try? FileManager.default.removeItem(at: PreviewPreferences.location.deletingLastPathComponent()
            .appendingPathComponent("episode-rating-cache-v1", isDirectory: true))
        PreviewBrowseCache.clear()
        PreviewDetailCache.clear()
        PreviewPrefetch.clear()
        PreviewSourceSnapshot.clear()
        PreviewProfileStore.clear()
        PreviewSimilarSnapshot.clear()
    }

    private static func connectDialog() async {
        let configuration = PreviewConnectionConfiguration()
        do {
            let existing = try PreviewKeychain.load()
            let choice = await connectionPrompt(configuration: configuration, existing: existing)
            switch choice {
            case .cancel: return
            case .disconnect:
                _ = try PreviewRequest.begin()
                try PreviewKeychain.clear()
                clearConnectionCaches()
                await connectionNotice("Disconnected", "Your local session was removed. Use aiop-connect to sign in again.")
            case .connect(let raw, let rawUser, let password):
                guard let server = PreviewConnectionConfiguration.normalizedServer(raw) else {
                    await connectionNotice("Invalid server", "Enter a valid HTTPS Jellyfin endpoint without URL user info, query or fragment. Edit Workflow Configuration if the field is locked.")
                    return
                }
                let username = rawUser.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !username.isEmpty else {
                    await connectionNotice("Username required", "Enter your AIOStreams username/profile and try aiop-connect again.")
                    return
                }
                let deviceID = "alfred-aio-\(UUID().uuidString)"
                var client = try JellyfinClient(server: server, deviceID: deviceID)
                try await client.authenticate(username: username, password: password)
                guard let login = client.login else { throw AIOClientError.unauthenticated }
                // Validate the authenticated endpoint before replacing an existing session.
                _ = try await client.views()
                _ = try PreviewRequest.begin()
                try PreviewKeychain.save(PreviewAccount(server: server, deviceID: deviceID,
                                                         login: login, configuredUsername: username))
                clearConnectionCaches()
                await connectionNotice("Connected", "Session saved in macOS Keychain. Open aiop or your Alfred hotkey to browse. Keep Desktop on the same server/profile.")
            }
        } catch {
            let message: String
            if let error = error as? AIOClientError {
                message = error.description
            } else if error is PreviewKeychain.Failure {
                message = "Keychain access failed. Allow the workflow executable to access your session."
            } else {
                message = "Connection failed. Check the server, network and credentials."
            }
            await connectionNotice("Connection not changed", message)
        }
    }

    // Temporary local QA trace: fixed event names only, never raw arguments, IDs,
    // credentials, query strings, server addresses, title names or response bodies.
    static func similarTrace(_ event: String) {
        let folder = PreviewRequest.marker().deletingLastPathComponent()
        let file = folder.appendingPathComponent("similar-qa.log")
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            if !fm.fileExists(atPath: file.path) ||
                ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 32_000 {
                try Data().write(to: file, options: .atomic)
                try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            }
            let handle = try FileHandle(forWritingTo: file)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(("\(Date().timeIntervalSince1970) " + event + "\n").utf8))
        } catch { /* Diagnostics must not affect navigation. */ }
    }
    static func main() async {
        var args = Array(CommandLine.arguments.dropFirst())
        // Normalize the shared Refresh shortcut before the existing begin/load lifecycle.
        if let stage = args.first, ["begin", "load"].contains(stage) {
            let index = stage == "begin" ? 1 : 2
            if args.indices.contains(index), args[index] == "refresh-context" {
                guard let route = PreviewPresentation.contextualRefreshCommand(Array(args.dropFirst(index + 1))) else {
                    similarTrace("context refresh rejected"); emit([:]); return
                }
                args = Array(args.prefix(index)) + route
            }
        }
        // Distinguish an actual Refresh dispatch from a competing poster/search action.
        let routes: Set<String> = ["similar-refresh", "similar-open", "similar-focus", "search-down", "browse-open", "search", "navigate-back", "open", "context-key"]
        if let stage = args.first, ["begin", "load", "ui", "focused-prepare", "focused-load"].contains(stage) {
            let index = stage == "load" ? 2 : (stage == "focused-load" ? 3 : (stage == "focused-prepare" ? 5 : 1))
            if args.indices.contains(index), routes.contains(args[index]) {
                similarTrace(stage + " " + args[index])
            }
        }
        do {
            switch args.first {
            case "cw-socket":
                guard args.count == 3, args[1].count == 64, args[1].allSatisfy({ "0123456789abcdef".contains($0) }),
                      UUID(uuidString: args[2]) != nil, let account = try? PreviewKeychain.active(),
                      PreviewContinueWorker.key(account) == args[1] else { return }
                _ = Darwin.setsid()
                await PreviewContinueSocket.run(account: account, key: args[1], id: args[2])
            case "cw-worker":
                guard args.count == 3, PreviewContinueWorker.validKey(args[1]),
                      UUID(uuidString: args[2]) != nil else { return }
                // Best effort separation from Alfred's launching process group.
                _ = Darwin.setsid()
                await runContinueWorker(key: args[1], id: args[2])
            case "connect-dialog":
                await connectDialog()
            case "configure":
                guard args.count == 3, let password = readLine(strippingNewline: true) else { exit(2) }
                let server = args[1].trimmingCharacters(in: .whitespacesAndNewlines)
                let username = args[2].trimmingCharacters(in: .whitespacesAndNewlines)
                guard URLComponents(string: server)?.scheme?.lowercased() == "https" else {
                    print("Preview requires HTTPS.")
                    exit(2)
                }
                let deviceID = "alfred-aio-\(UUID().uuidString)"
                var client = try JellyfinClient(server: server, deviceID: deviceID)
                try await client.authenticate(username: username, password: password)
                guard let login = client.login else { throw AIOClientError.unauthenticated }
                _ = try await client.views()
                _ = try PreviewRequest.begin()
                try PreviewKeychain.save(PreviewAccount(server: server, deviceID: deviceID, login: login, configuredUsername: username))
                clearConnectionCaches()
                print("Connected. Session stored in macOS Keychain.")
            case "disconnect":
                _ = try PreviewRequest.begin()
                try PreviewKeychain.clear()
                clearConnectionCaches()
                print("Local session removed.")
            case "begin", "focused-prepare", "menu-prepare", "menu-cell-prepare":
                let cellMenu = args.first == "menu-cell-prepare"
                let menu = args.first == "menu-prepare" || cellMenu
                let focused = args.first == "focused-prepare" || menu
                if cellMenu {
                    guard args.count >= 9, PreviewRequest.current(args[1]),
                          PreviewPresentation.acceptsCellMenu(view: args[2], expectedView: args[5],
                              loading: args[3], help: args[4], uid: args[6], expectedUID: args[7]) else {
                        emit(["variables": ["focusedReady": ""]]); return
                    }
                } else if menu {
                    guard args.count >= 3, PreviewRequest.current(args[1]) else {
                        emit(["variables": ["focusedReady": ""]]); return
                    }
                } else if focused {
                    guard args.count >= 6, PreviewRequest.current(args[1]),
                          PreviewPresentation.acceptsClick(previous: args[2], target: args[3], uid: args[4]) else {
                        emit(["variables": ["focusedReady": ""]]); return
                    }
                }
                let command = Array(args.dropFirst(cellMenu ? 8 : (menu ? 2 : (focused ? 5 : 1))))
                if command.first == "diagnostic-run",
                   (command.count != 5 || command[1] != "settings" || command[2] == "1") { emit([:]); return }
                if command.first == "catalog-favorite",
                   (![7, 8].contains(command.count) || command[1] != "catalogPicker" || command[2].isEmpty ||
                    command[5] == "1" || command[6] == "1") { emit([:]); return }
                if command.first == "watch-toggle",
                   (![13, 14].contains(command.count) || command[11] == "1" || command[12] == "1" ||
                    PreviewPresentation.watchlistTarget(view: command[1], poster: Array(command[2...3]),
                        list: Array(command[4...5]), detail: Array(command[6...7])) == nil) {
                    emit(["update": ["ids": ["status": ["text": "Choose a movie or series to add or remove."]]]]); return
                }
                if command.first == "similar-open",
                   (command.count != 13 || !["season", "movie"].contains(command[1]) ||
                    !["Movie", "Series"].contains(command[3]) || command[10] == "1" || command[11] == "1") { emit([:]); return }
                if command.first == "similar-refresh",
                   PreviewPresentation.similarRefreshCommand(Array(command.dropFirst())) == nil {
                    similarTrace("refresh begin rejected")
                    emit([:]); return
                }
                let id = try PreviewRequest.begin()
                let title = PreviewPresentation.sourceLoadingTitle(command)
                let loading = title != nil
                let refresh = PreviewPresentation.refreshIndicatorText(command)
                // Preserve the flag through begin so the following load action can
                // distinguish cancellation from ordinary Back. Invalidate the old
                // request immediately; its network transfer may finish but cannot render.
                let cancel = PreviewPresentation.isSourceLoadingBack(command)
                var ids: UI = [
                    "searchIndicator": ["hidden": true],
                    "heading": ["hidden": false],
                    "shortcutOverlay": ["hidden": true],
                    "status": ["text": loading ? "Finding available sources…" : (cancel ? "Source search cancelled." :
                        (["similar-open", "similar-refresh"].contains(command.first ?? "") ? "Finding recommendations…" : (command.first == "screen-refresh" ? "Refreshing from server…" : "Loading…")))]
                ]
                if let refresh {
                    ids["status"] = ["text": refresh]
                    if !loading {
                        ids["heading"] = ["hidden": true]
                        ids["searchIndicator"] = ["hidden": false]
                        ids["searchIndicatorText"] = ["text": refresh]
                    }
                }
                for (identifier, properties) in PreviewPresentation.sourceLoadingVisibility(active: loading || cancel) {
                    ids[identifier] = properties
                }
                var pulse: UI = ["interval": 0]
                if loading {
                    ids["sourceLoadingCaption"] = ["text": refresh ?? "Finding available sources…"]
                    ids["sourceCancel"] = ["focus": true]
                    var paths: [String: String] = [:]
                    if let itemID = PreviewPresentation.sourceLoadingItemID(command),
                       let account = try? PreviewKeychain.active() {
                        let art = PreviewArtwork.sourceContext(account: account, itemID: itemID,
                                                              includeBackdrop: PreviewPreferences.load().detailBackdrop)
                        paths = art.paths
                        if art.needsArtwork {
                            pulse = ["src": "run", "args": ["source-loading-artwork", id, itemID, title ?? "Selected title"],
                                     "interval": 0, "now": true]
                        }
                    }
                    ids.merge(sourceArtUpdates(paths, context: title ?? "Selected title", loading: true)) { _, new in new }
                }
                var variables: UI = ["requestID": id, "clickArm": "", "clickBefore": "",
                                     "sourceLoadingActive": (loading || cancel) ? "1" : "0", "helpOpen": "0"]
                variables["focusedReady"] = focused ? id : ""
                if command.first == "diagnostic-run" {
                    ids["diagnosticSummary"] = ["text": "Checking connection and local caches…"]
                    ids["diagnosticTiming"] = ["text": ""]
                    ids["diagnosticProfile"] = ["text": "Collecting session statistics…"]
                    ids["diagnosticCopy"] = ["enabled": false]
                    variables["diagnosticReport"] = ""
                }
                emit(["variables": variables, "pulse": pulse,
                      "update": ["relayout": loading || cancel, "ids": ids]])
            case "search-action", "search-action-similar":
                let searchTarget = args.first == "search-action-similar" ? "similarSearch" : "search"
                let arguments = Array(args.dropFirst())
                guard let command = PreviewPresentation.searchActionCommand(arguments) else {
                    let message = arguments.first == "return"
                        ? "No previous search. Type a title and press Return."
                        : "Enter at least two characters to search."
                    emit(searchIndicatorFinished(["variables": ["focusZone": searchTarget], "update": ["relayout": false,
                          "ids": [searchTarget: ["focus": true], "status": ["text": message]]]]))
                    return
                }
                let id = try PreviewRequest.begin()
                let started = ProcessInfo.processInfo.systemUptime
                do {
                    var result = try await handle(command, requestID: id)
                    guard PreviewRequest.current(id) else { emit([:]); return }
                    var vars = result["variables"] as? UI ?? [:]
                    vars["requestID"] = id
                    vars["clickArm"] = ""
                    vars["clickBefore"] = ""
                    result["variables"] = vars
                    if result["pulse"] == nil { result["pulse"] = ["interval": 0] }
                    emit(completed(timed(result, elapsed: ProcessInfo.processInfo.systemUptime - started, requestID: id)))
                } catch {
                    guard PreviewRequest.current(id) else { emit([:]); return }
                    let message: String
                    if let network = error as? URLError, network.code == .timedOut {
                        message = "Search API timed out. Try again."
                    } else if error is PreviewKeychain.Failure {
                        message = "Keychain unavailable. Use aiop-connect."
                    } else {
                        message = (error as? AIOClientError)?.description ?? "Search unavailable. Try again."
                    }
                    emit(completed(["variables": ["requestID": id, "clickArm": "", "clickBefore": "",
                                                   "focusZone": searchTarget],
                                    "pulse": ["interval": 0], "update": ["relayout": false,
                                    "ids": [searchTarget: ["focus": true], "status": ["text": message]]]]))
                }
            case "page-key":
                guard [11, 12].contains(args.count), PreviewRequest.current(args[1]),
                      let command = PreviewPresentation.pageCommand(direction: args[2], view: args[3], allowed: args[4],
                          mode: args[5], key: args[6], offset: args[7], size: args[8], series: args[9],
                          season: args[10].components(separatedBy: "|").first ?? "",
                          episodeOffset: args[10].components(separatedBy: "|").last ?? "", origin: args.count == 12 ? args[11] : "") else { emit([:]); return }
                let id = try PreviewRequest.begin()
                let started = ProcessInfo.processInfo.systemUptime
                do {
                    var result = try await handle(command, requestID: id)
                    guard PreviewRequest.current(id) else { emit([:]); return }
                    var vars = result["variables"] as? UI ?? [:]
                    vars["requestID"] = id
                    if vars["clickArm"] == nil { vars["clickArm"] = "" }
                    vars["clickBefore"] = ""
                    result["variables"] = vars
                    if result["pulse"] == nil { result["pulse"] = ["interval": 0] }
                    emit(completed(timed(result, elapsed: ProcessInfo.processInfo.systemUptime - started, requestID: id)))
                } catch {
                    guard PreviewRequest.current(id) else { emit([:]); return }
                    emit(completed(["variables": ["requestID": id, "clickArm": "", "clickBefore": ""],
                                    "pulse": ["interval": 0], "update": ["ids": ["status": ["text": "Page unavailable. Try again."]]]]))
                }
            case "season-rail-open":
                guard args.count == 10, args[3] == "season", args[8] != "1", args[9] != "1",
                      PreviewRequest.current(args[2]),
                      let event = PreviewPresentation.seasonRailEvent(args[1], token: args[4], ids: args[5]),
                      event.kind == "open", let series = try? AIOStreamsLink.normalizedID(args[6]) else { emit([:]); return }
                let id = try PreviewRequest.begin()
                let started = ProcessInfo.processInfo.systemUptime
                do {
                    var result = try await handle(["hero-season", series, event.id, args[7]], requestID: id)
                    guard PreviewRequest.current(id) else { emit([:]); return }
                    var vars = result["variables"] as? UI ?? [:]
                    vars["requestID"] = id
                    vars["clickBefore"] = ""
                    result["variables"] = vars
                    if result["pulse"] == nil { result["pulse"] = ["interval": 0] }
                    emit(completed(timed(result, elapsed: ProcessInfo.processInfo.systemUptime - started, requestID: id)))
                } catch {
                    emit(PreviewRequest.current(id) ? ["variables": ["requestID": id], "pulse": ["interval": 0],
                        "update": ["ids": ["status": ["text": "Season unavailable. Refresh to try again."]]]] : [:])
                }
            case "focused-click":
                // Selection-only click does not begin a request or access Keychain.
                guard args.count >= 6, PreviewRequest.current(args[1]),
                      PreviewPresentation.acceptsClick(previous: args[2], target: args[3], uid: args[4]) else { emit([:]); return }
                let id = try PreviewRequest.begin()
                let started = ProcessInfo.processInfo.systemUptime
                do {
                    var result = try await handle(Array(args.dropFirst(5)), requestID: id)
                    guard PreviewRequest.current(id) else { emit([:]); return }
                    var variables = result["variables"] as? UI ?? [:]
                    variables["requestID"] = id
                    // Detail renderers seed the initial focused UID. Preserve
                    // it when the screen was opened through the mouse route.
                    if variables["clickArm"] == nil { variables["clickArm"] = "" }
                    variables["clickBefore"] = ""
                    result["variables"] = variables
                    if result["pulse"] == nil { result["pulse"] = ["interval": 0] }
                    emit(timed(result, elapsed: ProcessInfo.processInfo.systemUptime - started, requestID: id))
                } catch {
                    emit(PreviewRequest.current(id) ? ["variables": ["requestID": id, "clickArm": "", "clickBefore": ""],
                        "pulse": ["interval": 0],
                        "update": ["ids": ["status": ["text": "Request failed. Try again."]]]] : [:])
                }
            case "detail-artwork", "episode-artwork", "episode-artwork-refresh":
                guard args.count == 2, PreviewRequest.current(args[1]) else { emit([:]); return }
                let result = await completeDetailArtwork(requestID: args[1], mode: args[0])
                emit(PreviewRequest.current(args[1]) ? result : [:])
            case "prefetch-sample":
                guard args.count == 4, PreviewRequest.current(args[1]) else { emit([:]); return }
                emit(PreviewPrefetch.sample(id: args[2], kind: args[3]))
            case "prefetch-run":
                guard args.count == 6, PreviewRequest.current(args[1]) else { emit([:]); return }
                let result = await PreviewPrefetch.run(requestID: args[1], id: args[2], kind: args[3],
                                                       sampledID: args[4], sampledKind: args[5])
                emit(PreviewRequest.current(args[1]) ? result : [:])
            case "source-artwork", "source-loading-artwork":
                guard args.count == 4, PreviewRequest.current(args[1]) else { emit([:]); return }
                let result = await completeSourceArtwork(requestID: args[1], itemID: args[2], context: args[3], loading: args[0] == "source-loading-artwork")
                emit(PreviewRequest.current(args[1]) ? result : [:])
            case "continue-expand":
                // A shelf can be empty or have no selected row when the pulse fires.
                guard (3...5).contains(args.count), PreviewRequest.current(args[1]),
                      args.count < 5 || args[4].count <= 64 else { emit([:]); return }
                let result = await expandContinue(requestID: args[1], offset: max(0, Int(args[2]) ?? 0),
                                                  selected: args.count >= 4 ? args[3] : "",
                                                  revision: args.count == 5 ? args[4] : "")
                emit(PreviewRequest.current(args[1]) ? result : [:])
            case "poster-artwork":
                guard (2...4).contains(args.count), PreviewRequest.current(args[1]), args.count < 4 || args[3].count <= 64 else { emit([:]); return }
                let result = await completePosterArtwork(requestID: args[1], prefetch: args.count >= 3 && args[2] == "1",
                                                         expandContinue: args.count >= 3 && args[2] == "continue-expand", revision: args.count == 4 ? args[3] : "")
                emit(PreviewRequest.current(args[1]) ? result : [:])
            case "launch-load":
                // One async UI action owns startup from request creation to
                // publication. Do not pass a requestID through a second event.
                guard args.count <= 2 else { emit([:]); return }
                let id = try PreviewRequest.begin()
                let started = ProcessInfo.processInfo.systemUptime
                PreviewRequest.launchTrace("launch start")
                do {
                    var result = try await handle(["launch", args.count == 2 ? args[1] : ""], requestID: id)
                    guard PreviewRequest.current(id) else {
                        PreviewRequest.launchTrace("launch superseded")
                        emit([:]); return
                    }
                    var vars = result["variables"] as? UI ?? [:]
                    vars["requestID"] = id
                    vars["clickArm"] = ""
                    vars["clickBefore"] = ""
                    vars["focusedReady"] = ""
                    result["variables"] = vars
                    let elapsed = ProcessInfo.processInfo.systemUptime - started
                    let output = completed(timed(result, elapsed: elapsed, requestID: id))
                    guard PreviewRequest.current(id) else {
                        PreviewRequest.launchTrace("launch superseded before emit")
                        emit([:]); return
                    }
                    PreviewRequest.launchTrace("launch emit ms=" + String(Int(elapsed * 1000)))
                    emit(output)
                } catch {
                    guard PreviewRequest.current(id) else {
                        PreviewRequest.launchTrace("launch superseded after error")
                        emit([:]); return
                    }
                    PreviewRequest.launchTrace("launch failed")
                    emit(completed(["variables": ["requestID": id, "clickArm": "", "clickBefore": "", "focusedReady": ""],
                                    "pulse": ["interval": 0],
                                    "update": ["ids": ["status": ["text": "Launch unavailable. Try Continue Watching (⌘2)."]]]]))
                }
            case "load", "focused-load":
                let focused = args.first == "focused-load"
                guard args.count >= (focused ? 4 : 3), PreviewRequest.current(args[1]),
                      !focused || args[2] == args[1] else {
                    if args.contains("similar-refresh") { similarTrace("refresh load rejected: request mismatch") }
                    emit([:]); return
                }
                let requestID = args[1]
                let started = ProcessInfo.processInfo.systemUptime
                let command = Array(args.dropFirst(focused ? 3 : 2))
                var result = try await handle(command, requestID: requestID)
                let elapsed = ProcessInfo.processInfo.systemUptime - started
                if PreviewPresentation.refreshIndicatorText(command) != nil,
                   var changes = result["update"] as? UI, var ids = changes["ids"] as? UI,
                   var status = ids["status"] as? UI, let label = status["text"] as? String {
                    status["text"] = label + " · Refresh finished"
                    ids["status"] = status
                    changes["ids"] = ids
                    result["update"] = changes
                }
                if args.contains("similar-refresh") {
                    similarTrace(PreviewRequest.current(requestID) ? "refresh load completed" : "refresh result superseded")
                }
                emit(PreviewRequest.current(requestID) ? completed(timed(result, elapsed: elapsed, requestID: requestID)) : [:])
            case "ui":
                let result = try await handle(Array(args.dropFirst()))
                emit(result)
            default:
                print("Open the Alfred workflow or use aiop-connect to configure your account.")
                exit(2)
            }
        } catch {
            let message: String
            if let safe = error as? AIOClientError { message = safe.description }
            else if error is PreviewKeychain.Failure { message = "Keychain access failed. Check the macOS prompt or use aiop-connect." }
            else { message = "Request failed (network, decoding or local error)." }
            if args.first == "begin" || args.first == "focused-prepare" {
                emit(completed(["variables": ["requestID": "", "focusedReady": ""], "update": ["relayout": true, "ids": ["status": ["text": message]]]]))
            } else if args.first == "load" || args.first == "focused-load" {
                let command = Array(args.dropFirst(args.first == "focused-load" ? 3 : 2))
                let feedback = PreviewPresentation.refreshIndicatorText(command) != nil ? "Refresh failed · " + message : message
                emit(args.count > 1 && PreviewRequest.current(args[1]) ? completed(update(["status": ["text": feedback]])) : [:])
            } else if ["search-action", "search-action-similar"].contains(args.first ?? "") {
                emit(searchIndicatorFinished(update(["status": ["text": message]])))
            } else if args.first == "launch-load" {
                emit(completed(["pulse": ["interval": 0], "update": ["ids": ["status": ["text": message]]]]))
            } else if args.first == "ui" { emit(update(["status": ["text": message]])) }
            else { print(message); exit(1) }
        }
    }

    // Only display coarse handler latency. Never record URLs, query terms,
    // filenames, credentials, item IDs or per-user telemetry.
    static func timed(_ result: UI, elapsed: TimeInterval, requestID: String) -> UI {
        var output = result
        let cache = output.removeValue(forKey: "_profileCache") as? Bool
        let ready = output.removeValue(forKey: "_profileReadyPosters") as? Int
        let total = output.removeValue(forKey: "_profileTotalPosters") as? Int
        guard var changes = output["update"] as? UI, var ids = changes["ids"] as? UI,
              var status = ids["status"] as? UI, let label = status["text"] as? String,
              var vars = output["variables"] as? UI, let view = vars["activeView"] as? String else { return output }
        if PreviewPreferences.load().timingVisible {
            status["text"] = label + " · Handler " + PreviewPresentation.latencyLabel(elapsed)
        }
        if view != "settings" {
            vars["lastHandlerSeconds"] = String(elapsed)
            let kind: PreviewPerformance.Kind
            switch view {
            case "source": kind = .sources
            case "catalogPicker": kind = .catalogs
            case "grid", "list": kind = vars["browseMode"] as? String == "search" ? .search : .browse
            default: kind = .detail
            }
            let source = (vars["lastSourceSeconds"] as? String).flatMap(Double.init)
            PreviewProfileStore.append(.init(kind: kind, seconds: elapsed,
                sourceSeconds: PreviewPerformance.validTime(source) ? source : nil,
                cacheHit: cache, readyPosters: ready, totalPosters: total), requestID: requestID)
        }
        output["variables"] = vars
        ids["status"] = status
        changes["ids"] = ids
        output["update"] = changes
        return output
    }

    // Hide only the transient indicator; preserve a new heading's text.
    static func searchIndicatorFinished(_ result: UI) -> UI {
        var output = result
        var changes = output["update"] as? UI ?? [:]
        var ids = changes["ids"] as? UI ?? [:]
        var heading = ids["heading"] as? UI ?? [:]
        heading["hidden"] = false
        ids["heading"] = heading
        ids["searchIndicator"] = ["hidden": true]
        changes["ids"] = ids
        output["update"] = changes
        return output
    }

    static func completed(_ result: UI) -> UI {
        if result["finish"] != nil { return result }
        var output = searchIndicatorFinished(result)
        var changes = output["update"] as? UI ?? [:]
        var ids = changes["ids"] as? UI ?? [:]
        for (identifier, properties) in PreviewPresentation.sourceLoadingVisibility(active: false) {
            ids[identifier] = properties
        }
        ids["shortcutOverlay"] = ["hidden": true]
        changes["ids"] = ids
        output["update"] = changes
        var variables = output["variables"] as? UI ?? [:]
        variables["sourceLoadingActive"] = "0"
        variables["helpOpen"] = "0"
        output["variables"] = variables
        return output
    }

    static func emit(_ value: UI) {
        var output = value
        for key in ["_profileCache", "_profileReadyPosters", "_profileTotalPosters"] { output.removeValue(forKey: key) }
        // Browse background is independent of the detail/episode background.
        // A selection update can never replace the cinematic detail artwork.
        if let variables = output["variables"] as? UI,
           let view = variables["activeView"] as? String,
           var changes = output["update"] as? UI, var ids = changes["ids"] as? UI {
            let prefs = PreviewPreferences.load()
            if view != "grid" || !prefs.browseBackdrop { ids["browseBackdropLayer"] = ["hidden": true] }
            if !prefs.detailBackdrop {
                ids["windowBackdrop"] = ["hidden": true]
                ids["windowBackdropWash"] = ["hidden": true]
            }
            if view != "source" { ids["sourcePanel"] = ["hidden": true] }
            if view != "settings" { ids["settingsPanel"] = ["hidden": true] }
            let searchVisible = view == "grid" && variables["browseMode"] as? String == "search"
            let filmographyVisible = view == "grid" && variables["browseMode"] as? String == "filmography"
            let similarVisible = view == "grid" && variables["browseMode"] as? String == "similar"
            // Swap preconstructed native scopes by visibility only. Never mutate
            // shortcuts on an existing responder or hide its individual child.
            ids["similarRefreshZone"] = ["hidden": !similarVisible]
            ids["similarSearchGroup"] = ["hidden": !similarVisible]
            ids["searchGroup"] = ["hidden": similarVisible]
            let profileVisible = view == "person-profile"
            ids["searchScopes"] = ["hidden": !(searchVisible || filmographyVisible)]
            ids["personProfile"] = ["hidden": !filmographyVisible, "text": "Profile"]
            for identifier in ["searchAll", "searchMovies", "searchShows"] {
                ids[identifier] = ["hidden": profileVisible]
            }
            if filmographyVisible, let key = variables["browseKey"] as? String,
               let context = PreviewPresentation.FilmographyContext.decode(key) {
                for (identifier, group, title) in [("searchAll", "all", "All"), ("searchMovies", "movies", "Movies"), ("searchShows", "series", "Shows")] {
                    ids[identifier] = ["hidden": false, "text": (context.filter == group ? "✓ " : "") + title]
                }
            }
            if searchVisible {
                let key = variables["browseKey"] as? String ?? ""
                let parsed = key.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
                let scope = parsed.count == 2 ? String(parsed[0]) : "all"
                for (identifier, group, title) in [("searchAll", "all", "All"), ("searchMovies", "movies", "Movies"), ("searchShows", "series", "Shows")] {
                    ids[identifier] = ["text": (scope == group ? "✓ " : "") + title]
                }
            }
            ids["shortcutOverlay"] = ["hidden": true]
            let legend: String
            switch view {
            case "grid", "list":
                legend = similarVisible ? "↵ Details · ⌘P Play · ⌘R Refresh · ⌘←/→ Page · ⌘[ Back" : filmographyVisible ? "↵ Details · ⌥1 All · ⌥2 Shows · ⌥3 Movies · ⌥4 Profile · ⌘←/→ Page · ⌘[ Back" : (searchVisible ? "⌥1 All · ⌥2 Shows · ⌥3 Movies · ↵ Open · ⌘S Sources · ⌘←/→ Page" : "⌘1 Search results · ⌘2 Continue Watching · ⌘3 Catalogs · ⌘4 Favorites · ⌘5 Pinned · ↵ Open")
            case "catalogPicker":
                legend = "↵ Open · ⌘⇧P Pin / Unpin · ⌥1–6 Category · ⌘⇧A Actions · ⌘F Filter"
            case "season":
                legend = "↑↓ Sections · ←→ Select · ↵ Episodes / Action · ⌘P Play / Resume · ⌘⇧M Similar · ⌘[ Back"
            case "hero":
                legend = "↑↓ Episodes · → Play / Synopsis · ⌘P Play / Resume · ⌘↑ Seasons · ⌘⇧A Actions"
            case "movie":
                legend = "⌘P Play / Resume · ⌘S Sources · ⌘I Info · ⌘⇧M Similar · ⌘[ Back"
            case "source":
                legend = "↵ Play · ⌘F Filter · ⌘⇧F Clear · ⌘R Refresh · ⌘C Copy Link · ⌘[ Back"
            case "info":
                legend = "↑↓ Sections / Fields · ←→ Select / Read · ↵ Open / Copy · ⌘L Search · ⌘[ Back"
            case "person-profile":
                legend = "↑↓ Sections / Fields · ←→ Read / Fields · ↵ Open / Copy · ⌥4 Filmography · ⌘[ Back"
            case "settings":
                legend = "⌘⌥7 Home · ⌘⌥8 Timing · ⌘⌥9 Catalog order · ⌘⌥W CW limit · ⌘⌥D Checks · ⌘[ Done"
            default:
                legend = "⌘[ Back · ⌘L Search"
            }
            ids["keyboardLegend"] = ["text": legend + (legend.contains("⌘R") ? "" : " · ⌘R Refresh") + " · ⌘K Shortcuts"]
            var vars = variables
            if searchVisible {
                let key = variables["browseKey"] as? String ?? ""
                let parsed = key.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
                let term = parsed.count == 2 ? String(parsed[1]) : key
                vars["searchTerm"] = term
                vars["lastSearchKey"] = key
                vars["lastSearchOffset"] = vars["browseOffset"] as? String ?? "0"
                var searchField = ids["search"] as? UI ?? [:]
                searchField["text"] = term
                ids["search"] = searchField
                ids["similarSearch"] = ["text": term]
            }
            vars["helpOpen"] = "0"
            let primary = PreviewPresentation.contentFocusTarget(view: view)
            let emptyFallback = ["grid": "search", "list": "search", "hero": "search",
                                 "catalogPicker": "catalogFilter", "source": "sourceNative", "info": "search",
                                 "movie": "heroMore", "season": "heroMore"]
            var target = primary
            if (ids[primary] as? UI)?["focus"] as? Bool == false {
                target = view == "source" && (ids["sourceFilter"] as? UI)?["focus"] as? Bool == true
                    ? "sourceFilter" : (emptyFallback[view] ?? primary)
                var control = ids[target] as? UI ?? [:]
                control["focus"] = true
                ids[target] = control
            }
            if similarVisible, (ids["posters"] as? UI)?["focus"] as? Bool == false {
                target = "similarRefresh"
                var searchControl = ids["search"] as? UI ?? [:]
                searchControl.removeValue(forKey: "focus")
                ids["search"] = searchControl
                ids["similarRefresh"] = ["focus": true]
            }
            if ["info", "person-profile"].contains(view) {
                let zones = PreviewPresentation.infoZones(view: view, cast: vars["infoCastFirst"] as? String ?? "",
                    crew: vars["infoCrewFirst"] as? String ?? "", field: vars["infoFieldFirst"] as? String ?? "")
                let preferred = vars["focusZone"] as? String ?? ""
                target = zones.contains(preferred) ? preferred : (zones.dropFirst().first ?? "search")
                for zone in ["castRows", "crewRows", "infoRows", "infoReader", "search", "profilePortrait"] {
                    var control = ids[zone] as? UI ?? [:]
                    control.removeValue(forKey: "focus")
                    if zone == target { control["focus"] = true }
                    ids[zone] = control
                }
            }
            if ["season", "movie"].contains(view), vars["focusZone"] as? String == "heroSimilar" {
                target = "heroSimilar"
                for key in ["seasonGrid", "heroPlay", "heroSimilar"] {
                    var control = ids[key] as? UI ?? [:]
                    control["focus"] = key == target
                    ids[key] = control
                }
            }
            if view == "settings" {
                target = PreviewPresentation.contentFocusTarget(view: view, preferred: vars["focusZone"] as? String ?? "")
                var control = ids[target] as? UI ?? [:]
                control["focus"] = true
                ids[target] = control
            }
            vars["contentFocus"] = target
            vars["focusZone"] = target
            vars["navFooterReturn"] = ""
            let browse = view == "grid" || view == "list"
            var watchControl = ids["watchToggle"] as? UI ?? [:]
            watchControl["hidden"] = true
            if browse { watchControl["image"] = ["type": "symbol", "src": "plusminus.circle", "size": ["width": 16]] as UI }
            ids["watchToggle"] = watchControl
            for pager in ["previousPage", "nextPage"] {
                var control = ids[pager] as? UI ?? [:]
                control["hidden"] = !browse
                ids[pager] = control
            }
            let previous = view == "hero" ? "heroPrevious" : "previousPage"
            let next = view == "hero" ? "heroNext" : "nextPage"
            vars["canPrevious"] = (browse || view == "hero" || view == "season") && ((ids[previous] as? UI)?["enabled"] as? Bool == true) ? "1" : "0"
            vars["canNext"] = (browse || view == "hero" || view == "season") && ((ids[next] as? UI)?["enabled"] as? Bool == true) ? "1" : "0"
            output["variables"] = vars
            changes["ids"] = ids
            output["update"] = changes
        }
        // Full row replacements (cached renders and local filters included)
        // update the boundary. Artwork modify-only updates leave it intact.
        if let changes = output["update"] as? UI, let ids = changes["ids"] as? UI {
            var variables = output["variables"] as? UI ?? [:]
            var updated = false
            for collection in PreviewPresentation.collectionColumns.keys {
                guard let control = ids[collection] as? UI, let data = control["data"] as? UI,
                      let rows = data["src"] as? [UI] else { continue }
                let available = rows.compactMap { $0["uid"] as? String }
                variables["navTop_" + collection] = PreviewPresentation.collectionTopUIDs(collection, available: available)
                variables["navBottom_" + collection] = PreviewPresentation.collectionBottomUIDs(collection, available: available)
                updated = true
            }
            var revisedIDs = ids
            // Compatibility controls remain in the UI schema for their existing
            // action contracts; they must never become visible or focusable.
            for id in PreviewPresentation.migratedSecondaryControls.union(PreviewPresentation.migratedDetailControls) {
                if ids[id] != nil || variables["activeView"] != nil {
                    var props = ids[id] as? UI ?? [:]
                    props["hidden"] = true
                    props["focus"] = false
                    props["enabled"] = false
                    revisedIDs[id] = props
                    if PreviewPresentation.migratedDetailControls.contains(id) {
                        revisedIDs[id + "ArrowZone"] = ["hidden": true]
                    }
                    updated = true
                }
            }
            for id in PreviewPresentation.secondaryDynamicControls {
                guard let props = revisedIDs[id] as? UI else { continue }
                if let hidden = props["hidden"] as? Bool {
                    variables["navHidden_" + id] = hidden ? "1" : "0"
                    // All dynamic buttons except the source textfield have a
                    // statically declared secondary scope; collapse together.
                    if id != "sourceFilter" {
                        revisedIDs[id + "SecondaryZone"] = ["hidden": hidden]
                    }
                    updated = true
                }
                if let enabled = props["enabled"] as? Bool {
                    variables["navDisabled_" + id] = enabled ? "0" : "1"
                    updated = true
                }
            }
            if updated {
                output["variables"] = variables
                var revisedChanges = changes
                revisedChanges["ids"] = revisedIDs
                output["update"] = revisedChanges
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: output),
              let text = String(data: data, encoding: .utf8) else { print("{}"); return }
        print(text)
    }

    // Deselect inactive dataviews as well as changing the native responder.
    // This prevents a stale Cast highlight competing with metadata selection.
    static func infoFocusUpdate(target: String, cast: String, crew: String, field: String) -> UI {
        var ids: UI = [:]
        for zone in ["castRows", "crewRows", "infoRows", "profilePortrait"] {
            let uid = zone == "castRows" ? cast : zone == "crewRows" ? crew : zone == "profilePortrait" ? "profile" : field
            ids[zone] = ["select": zone == target ? uid : ""]
        }
        var focused = ids[target] as? UI ?? [:]
        focused["focus"] = true
        ids[target] = focused
        return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": ids]]
    }

    static func creditRows(_ people: [JellyfinPerson], portraits: [String: String], prefix: String) -> [UI] {
        people.enumerated().map { index, person in
            let personID = person.Id.flatMap { try? AIOStreamsLink.normalizedID($0) } ?? ""
            let path = person.Id.flatMap { portraits[$0] }
            let role = prefix == "crew" ? (person.Role?.isEmpty == false ? person.Role! : person.Type ?? "Crew") : person.Role ?? ""
            var row: UI = ["uid": personID.isEmpty ? "\(prefix)-\(index)" : personID,
                "personID": personID, "personName": person.Name ?? "",
                prefix + "Name.text": person.Name ?? "", prefix + "Role.text": role,
                prefix + "Photo.hidden": path == nil, prefix + "Placeholder.hidden": path != nil]
            if let path { row[prefix + "Photo.image"] = ["type": "file", "src": path] }
            return row
        }
    }

    static func infoReaderState(_ fields: [(String, String)], cast: [UI], crew: [UI], view: String) -> (UI, UI) {
        let rows = PreviewPresentation.infoCopyRows(fields)
        let first = rows.first?["uid"] ?? ""
        let castFirst = cast.first?["uid"] as? String ?? ""
        let crewFirst = crew.first?["uid"] as? String ?? ""
        let target = PreviewPresentation.infoZones(view: view, cast: castFirst, crew: crewFirst, field: first).dropFirst().first ?? "search"
        let label = rows.first?["copyLabel"] ?? "Details"
        let value = rows.first?["copyValue"] ?? "No additional metadata available."
        var vars: UI = ["activeView": view, "focusZone": target, "infoCastFirst": castFirst, "infoCrewFirst": crewFirst,
            "infoFieldFirst": first, "infoFieldLast": rows.last?["uid"] ?? "", "infoFieldSelected": first,
            "infoReadLabel": label, "infoReadValue": rows.first?["copyValue"] ?? ""]
        vars["contentFocus"] = target
        var ids = (infoFocusUpdate(target: target, cast: castFirst, crew: crewFirst, field: first)["update"] as? UI)?["ids"] as? UI ?? [:]
        for (zone, data) in [("castRows", cast), ("crewRows", crew), ("infoRows", rows.map { $0 as UI })] {
            var control = ids[zone] as? UI ?? [:]
            control["data"] = ["type": "basic", "src": data]
            ids[zone] = control
        }
        var reader = ids["infoReader"] as? UI ?? [:]
        reader["text"] = value
        ids["infoReader"] = reader
        ids["infoReaderHeading"] = ["text": label]
        return (vars, ids)
    }

    static func update(_ ids: UI) -> UI {
        ["update": ["ids": ids, "relayout": true]]
    }

    static func diagnostic(_ item: JellyfinItem) -> Bool {
        item.ProductionYear == nil && item.Name.localizedCaseInsensitiveContains("rate limit")
            && (item.Name.contains("⏱") || item.Name.localizedCaseInsensitiveContains("yastream"))
    }

    static func neutralBrowseBackdrop() -> String {
        URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
            .appendingPathComponent("AIOStreams.alfredui/assets/browse-neutral.svg").path
    }

    static func browseBackdropUpdate(_ path: String?) -> UI {
        let neutral = neutralBrowseBackdrop()
        let resolved = path.flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil } ?? neutral
        let image: UI = ["type": "file", "src": resolved]
        return ["image": image]
    }

    static func sourceArtUpdates(_ paths: [String: String], context: String, loading: Bool) -> UI {
        let prefix = loading ? "sourceLoading" : "sourceHeader"
        let backdropID = loading ? "sourceLoadingBackdrop" : "windowBackdrop"
        let washID = loading ? "sourceLoadingWash" : "windowBackdropWash"
        func available(_ key: String) -> String? {
            guard let path = paths[key], FileManager.default.fileExists(atPath: path) else { return nil }
            return path
        }
        let logo = available("logo")
        let backdrop = PreviewPreferences.load().detailBackdrop ? available("backdrop") : nil
        let subtitle = PreviewPresentation.sourceLogoSubtitle(context)
        return [
            prefix + "Logo": logo.map { ["hidden": false, "image": ["type": "file", "src": $0]] as UI } ?? ["hidden": true],
            prefix + "Title": ["text": context, "hidden": logo != nil],
            prefix + "Context": ["text": subtitle, "hidden": logo == nil || subtitle.isEmpty],
            backdropID: backdrop.map { ["hidden": false, "image": ["type": "file", "src": $0]] as UI } ?? ["hidden": true],
            washID: ["hidden": backdrop == nil]
        ]
    }

    // Artwork missing on the first visit is fetched after the source list is
    // already interactive. Never call PlaybackInfo or change list focus here.
    static func completeSourceArtwork(requestID: String, itemID: String, context: String, loading: Bool = false) async -> UI {
        // A late loading-only result must never change the source list or its pulse.
        let stop: UI = loading ? [:] : ["pulse": ["interval": 0]]
        guard PreviewRequest.current(requestID),
              let account = try? PreviewKeychain.active(), let client = try? account.client(),
              let item = try? await client.item(itemID: itemID, timeout: 3),
              PreviewRequest.current(requestID) else { return stop }
        let includeBackdrop = PreviewPreferences.load().detailBackdrop
        var artItem = item
        // Some episode responses omit inherited logo/backdrop tags. Prefer
        // the parent series if it supplies missing cinematic artwork.
        if item.Type == "Episode", let seriesID = item.SeriesId,
           (item.ImageTags?["Logo"] == nil && item.ParentLogoImageTag == nil ||
             includeBackdrop && PreviewArtwork.backdropCacheKey(for: item) == nil),
           let series = try? await client.item(itemID: seriesID, timeout: 3),
           PreviewRequest.current(requestID) {
            let hasLogo = series.ImageTags?["Logo"] != nil || series.ParentLogoImageTag != nil
            let hasBackdrop = PreviewArtwork.backdropCacheKey(for: series) != nil
            if hasLogo || (includeBackdrop && hasBackdrop) { artItem = series }
        }
        guard PreviewRequest.current(requestID) else { return [:] }
        await PreviewArtwork(client: client, account: account).sourceAssets(for: artItem, includeBackdrop: includeBackdrop)
        guard PreviewRequest.current(requestID) else { return [:] }
        PreviewArtwork.rememberSourceContext(artItem, for: itemID, account: account, metadataResolved: true)
        let art = PreviewArtwork.sourceContext(account: account, itemID: itemID, includeBackdrop: includeBackdrop)
        var result = stop
        result["update"] = ["relayout": true, "ids": sourceArtUpdates(art.paths, context: context, loading: loading)]
        return result
    }

    // Generate per-row menu entries from the same planner as the toolbar.
    // Alfred native cell property updates require owner QA; root fallback is safe.
    static func nativeCellMenu(target: String, row: UI, mode: String = "", key: String = "",
                               offset: Int = 0, seriesID: String = "", heroTargetID: String = "",
                               catalogGroup: String = "", catalogTerm: String = "", seasonID: String = "") -> [UI] {
        guard let view = PreviewPresentation.cellMenuView(target),
              let uid = row["uid"] as? String else { return [] }
        func field(_ key: String) -> String { row[key] as? String ?? "" }
        var a = Array(repeating: "", count: 43)
        a[2] = view; a[5] = mode; a[6] = key; a[7] = String(offset)
        a[22] = seriesID; a[23] = "Series"; a[24] = String(offset); a[25] = heroTargetID; a[34] = seasonID
        a[31] = catalogGroup; a[32] = catalogTerm
        switch target {
        case "posters", "results":
            let start = target == "posters" ? 8 : 13
            for (i, key) in ["itemID", "kind", "resume", "version", "sourceContext"].enumerated() { a[start + i] = field(key) }
        case "heroRows":
            for (i, key) in ["itemID", "kind", "resume", "sourceContext"].enumerated() { a[18 + i] = field(key) }
        case "seasonGrid": a[33] = field("itemID")
        case "catalogRows": a[29] = uid; a[30] = field("catalogName")
        default: return []
        }
        switch target {
        case "posters": a[35] = field("menuWatched"); a[36] = field("menuFavorite")
        case "results": a[37] = field("menuWatched"); a[38] = field("menuFavorite")
        case "heroRows": a[39] = field("menuWatched")
        case "catalogRows": a[41] = field("menuPinned")
        default: break
        }
        let selection = "{value:" + target + ".selected.uid}"
        return PreviewPresentation.cellMenuEntries(a, target: target, uid: uid, selection: selection).map { entry in
            let prepare: UI = ["type": "script", "src": "run", "async": false,
                "args": ["menu-cell-prepare", "{var:requestID}", "{var:activeView}", "{var:sourceLoadingActive}",
                         "{var:helpOpen}", view, "{data:uid}", uid] + entry.route]
            let load: UI = ["type": "script", "src": "run", "async": true,
                "args": ["focused-load", "{var:requestID}", "{var:focusedReady}"] + entry.route]
            return ["text": entry.title, "action": [prepare, load]]
        }
    }

    static func render(_ page: JellyfinPage, title: String, account: PreviewAccount,
                       client: JellyfinClient, grid: Bool = false, mode: String = "", key: String = "",
                       offset: Int = 0, pageSize: Int = 0, nextIDs: Set<String> = [], requestID: String? = nil,
                       preloadItems: [JellyfinItem] = [], expandContinue: Bool = false, freshFavorites: Bool = false,
                       staleContinue: Bool = false) async -> UI {
        let diagnostics = page.Items.filter(diagnostic).count
        let media = page.Items.filter { !diagnostic($0) }
        let parentIDs = media.filter { $0.Type == "Episode" }.compactMap { $0.SeriesId }.compactMap { try? AIOStreamsLink.normalizedID($0) }
        // Parent state lookup overlaps local artwork work instead of serializing it.
        async let parentLookup = PreviewParentFavorites.lookup(parentIDs, account: account, client: client,
            fresh: freshFavorites, requestID: requestID, cacheOnly: expandContinue || staleContinue)
        if requestID.map(PreviewRequest.current) == true {
            for item in media.prefix(12) { PreviewArtwork.rememberSourceContext(item, account: account) }
        }
        let progressive = PreviewPresentation.progressivePosterArtwork(grid: grid,
            currentRequest: requestID.map(PreviewRequest.current) == true, mode: mode)
        let artworkStore = PreviewArtwork(client: client, account: account)
        var watchSummaries: [String: PreviewPresentation.EpisodeWatchSummary] = [:]
        for item in media where PreviewPresentation.needsSeriesWatchSummary(item) {
            watchSummaries[item.Id] = PreviewArtwork.cachedWatchSummary(item, directory: artworkStore.directory)
        }
        let cw = ["resume", "next"].contains(mode)
        var cwCompletion: [String: Bool] = [:]
        if cw {
            for item in media where PreviewPresentation.needsContinueSeriesCompletion(item) {
                cwCompletion[item.Id] = PreviewArtwork.cachedCWSeriesCompletion(item, directory: artworkStore.directory)
            }
        }
        let artwork = grid ? await artworkStore.paths(for: media, cacheOnly: progressive, watchSummaries: watchSummaries,
            cwSeriesCompletion: cw ? cwCompletion : nil) : [:]
        if !grid { artworkStore.session.finishTasksAndInvalidate() }
        let parentFavorites = await parentLookup
        let neutralBackdrop = neutralBrowseBackdrop()
        var jobs: [UI] = []
        var seen = Set<String>()
        var watchedCount = 0
        let rows: [UI] = media.compactMap { item in
            guard let id = try? AIOStreamsLink.normalizedID(item.Id), seen.insert(id).inserted else { return nil }
            let type = item.Type ?? "Unknown"
            let folder = item.IsFolder == true || ["CollectionFolder", "Folder", "UserView", "BoxSet"].contains(type)
            let kind = type == "Series" ? "Series" : (folder ? "Folder" : type)
            let playable = ["Movie", "Episode"].contains(type)
            let summary = watchSummaries[item.Id]
            let state = type == "Series" ?
                (PreviewPresentation.verifiedSeriesWatchLabel(item, summary: summary) ?? (summary == nil ? "" : "Unwatched")) :
                (!playable ? "" : (item.UserData?.Played.map { _ in PreviewPresentation.isWatched(item) ? "✓ Watched" : "Unwatched" } ?? "Watch state unknown"))
            let ep = PreviewPresentation.episodeCode(item) ?? ""
            if !cw || type != "Episode" {
                if type == "Series" ? PreviewPresentation.seriesArtworkComplete(item, summary: summary) : PreviewPresentation.isWatched(item) { watchedCount += 1 }
            }
            let name = item.Name.replacingOccurrences(of: "\n", with: " ")
            let heading = type == "Episode" ? [item.SeriesName, ep, name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") : name
            let resume = PreviewPresentation.resumeMS(item)
            var detail = [item.CollectionType ?? type, item.ProductionYear.map(String.init) ?? "", state]
            if resume > 0 { detail.append("Resume \(resume / 60_000)m \(resume / 1000 % 60)s") }
            let subtitle = detail.filter { !$0.isEmpty }.joined(separator: " · ") + PreviewPresentation.watchlistBadge(item)
            let backdropKey = grid ? PreviewArtwork.backdropCacheKey(for: item) : nil
            let backdropPath = PreviewArtwork.cachedBackdropPath(key: backdropKey, directory: artworkStore.directory)
                ?? neutralBackdrop
            var row: UI = ["uid": id, "itemID": id, "kind": kind,
                           "resume": cw && playable ? PreviewPresentation.continuePlaybackArgument(next: nextIDs.contains(item.Id)) : String(resume), "version": "",
                           "rowTitle.text": heading, "rowSubtitle.text": subtitle, "sourceContext": PreviewPresentation.sourceContext(item),
                           "posterTitle.text": type == "Episode" ? (item.SeriesName ?? name) : name,
                           "posterSubtitle.text": PreviewPresentation.compactPosterSubtitle(item, hasArtwork: artwork[item.Id] != nil) + PreviewPresentation.watchlistBadge(item) + (nextIDs.contains(item.Id) && resume == 0 && !PreviewPresentation.isWatched(item) ? " · Next" : ""),
                           "browseBackdropKey": backdropKey ?? "",
                           "browseBackdropPath": backdropPath,
                           "posterImage.hidden": artwork[item.Id] == nil]
            if cw && type == "Episode" {
                row["posterSubtitle.text"] = PreviewPresentation.continueEpisodeSubtitle(item, next: nextIDs.contains(item.Id))
            }
            row["menuWatched"] = staleContinue && cw ? "" : (item.UserData?.Played.map { $0 ? "1" : "0" } ?? "")
            let favorite = type == "Episode" ? item.SeriesId.flatMap { try? AIOStreamsLink.normalizedID($0) }.flatMap { parentFavorites[$0] } : item.UserData?.IsFavorite
            row["menuFavorite"] = staleContinue && cw ? "" : (favorite.map { $0 ? "1" : "0" } ?? "")
            row[grid ? "posterRow.menu" : "resultRow.menu"] = nativeCellMenu(target: grid ? "posters" : "results", row: row, mode: mode, key: key, offset: offset)
            row.merge(watchBadgeProperties("posterCount", item: item, summary: summary)) { _, new in new }
            if type == "Series" {
                row["posterSubtitle.text"] = PreviewPresentation.verifiedSeriesPosterSubtitle(item, summary: summary, hasArtwork: artwork[item.Id] != nil) + PreviewPresentation.watchlistBadge(item)
            }
            if let path = artwork[item.Id] { row["posterImage.image"] = ["type": "file", "src": path] }
            else { row["posterImage.image"] = NSNull() }
            // Warm images still need metadata enrichment; cold images use the
            // same existing four-row artwork pulse. Never block initial render.
            let needsCWCompletion = cw && PreviewPresentation.needsContinueSeriesCompletion(item) && cwCompletion[item.Id] == nil
            if progressive && (artwork[item.Id] == nil || (PreviewPresentation.needsSeriesWatchSummary(item) && summary == nil) || needsCWCompletion) {
                var updated = row
                if type == "Series" {
                    updated["posterSubtitle.text"] = PreviewPresentation.verifiedSeriesPosterSubtitle(item, summary: summary, hasArtwork: artwork[item.Id] != nil) + PreviewPresentation.watchlistBadge(item)
                } else if !(cw && type == "Episode") {
                    updated["posterSubtitle.text"] = PreviewPresentation.compactPosterSubtitle(item, hasArtwork: true) + PreviewPresentation.watchlistBadge(item) + (nextIDs.contains(item.Id) && resume == 0 && !PreviewPresentation.isWatched(item) ? " · Next" : "")
                }
                jobs.append(["item": posterArtworkDescriptor(item), "row": updated, "metadataOnly": artwork[item.Id] != nil, "cw": cw])
            }
            return row
        }
        // Visible rows are queued first. Lookahead jobs warm only disk artwork;
        // without a row payload they can never replace a visible UI row.
        if progressive, ["resume", "filmography", "similar"].contains(mode) {
            jobs += preloadItems.prefix(24).map { ["item": posterArtworkDescriptor($0), "cw": cw] as UI }
        }
        let prefetch = PreviewPreferences.load().prefetch && progressive && ["search", "catalog"].contains(mode) && !rows.isEmpty
        let total = page.TotalRecordCount.map { "/\($0)" } ?? ""
        let countLabel = ["resume", "search", "watchlist", "filmography", "similar"].contains(mode) && !rows.isEmpty ? "\(offset + 1)–\(offset + rows.count)\(total)" : "\(rows.count)\(total)"
        let notice = diagnostics > 0 ? " · \(diagnostics) notice(s) hidden" : ""
        let watchedSummary = !cw && watchedCount > 0 ? " · \(watchedCount) watched" : ""
        let more = mode == "filmography"
            ? PreviewPresentation.filmographyHasNext(offset: offset, total: page.TotalRecordCount, returned: page.Items.count, limit: pageSize)
            : (pageSize > 0 && page.Items.count >= pageSize &&
               (page.TotalRecordCount.map { offset + page.Items.count < $0 } ?? true))
        let data: UI = ["data": ["type": "basic", "src": rows], "placeholder": mode == "similar" ? "No similar titles returned." : "No items"]
        var result: UI = ["variables": ["activeView": grid ? "grid" : "list", "browseMode": mode, "browseKey": key,
                              "browseOffset": String(offset), "browsePageSize": String(pageSize),
                              "prefetchID": rows.first?["itemID"] as? String ?? "",
                              "prefetchKind": rows.first?["kind"] as? String ?? ""],
                "update": ["relayout": true, "ids": [
                    "windowBackdrop": ["hidden": true], "windowBackdropWash": ["hidden": true],
                    "browseBackdropLayer": ["hidden": !grid || rows.isEmpty],
                    "browseBackdrop": browseBackdropUpdate(rows.first?["browseBackdropPath"] as? String),
                    "hero": ["hidden": true], "episodePanel": ["hidden": true], "infoPanel": ["hidden": true], "catalogPanel": ["hidden": true], "details": ["hidden": false, "enabled": true], "desktop": ["hidden": false, "enabled": true], "sources": ["hidden": false, "enabled": true], "heading": ["text": title], "status": ["text": "\(countLabel)\(watchedSummary)\(notice)"],
                    "resultsZone": ["hidden": grid], "postersZone": ["hidden": !grid],
                    "results": grid ? ["hidden": true] : data.merging(["hidden": false, "focus": !rows.isEmpty]) { _, n in n },
                    "posters": grid ? data.merging(["hidden": false, "focus": !rows.isEmpty]) { _, n in n } : ["hidden": true],
                    "previousPage": ["enabled": offset > 0], "nextPage": ["enabled": more]
                ]]]
        if let requestID, progressive, PreviewRequest.current(requestID), !rows.isEmpty {
            PreviewBrowseCache.save(result, jobs: jobs, account: account, mode: mode, key: key, offset: offset)
        }
        if prefetch { result["pulse"] = PreviewPrefetch.samplePulse() }
        if progressive, expandContinue { result["pulse"] = continueExpansionPulse() }
        // The CW data pulse takes priority; the final render queues artwork.
        if let requestID, progressive, !expandContinue, !jobs.isEmpty,
           let file = PreviewRequest.artworkJob(requestID),
           let encoded = try? JSONSerialization.data(withJSONObject: jobs),
           PreviewRequest.current(requestID),
           (try? encoded.write(to: file, options: .atomic)) != nil {
            result["pulse"] = ["src": "run", "args": ["poster-artwork", "{var:requestID}", expandContinue ? "continue-expand" : (prefetch ? "1" : "0")],
                               "interval": 0.1, "intervalmode": "delay"]
        }
        if progressive {
            result["_profileReadyPosters"] = rows.filter { $0["posterImage.hidden"] as? Bool == false }.count
            result["_profileTotalPosters"] = rows.count
        }
        return result
    }


    // Render a local recommendation page with optional next-page artwork warming.
    // No metadata or playback requests are made for adjacent pages.
    static func renderSimilar(_ items: [JellyfinItem], key: String, offset: Int,
                              account: PreviewAccount, client: JellyfinClient, requestID: String?,
                              preferred: String = "", message: String? = nil) async -> UI {
        let page = PreviewPresentation.similarPage(items, offset: offset)
        let lookahead = PreviewPreferences.load().prefetch
            ? PreviewPresentation.similarPage(items, offset: offset + 12).Items : []
        let heading = PreviewPresentation.SimilarContext.decode(key)?.heading ?? "More Like This"
        // Restore 4.12 cache-first rendering and bounded next-page warming.
        // Keep explicit initial selection; artwork replacements do not select rows.
        var result = await render(page, title: heading, account: account, client: client,
            grid: true, mode: "similar", key: key, offset: offset, pageSize: 12,
            requestID: requestID, preloadItems: lookahead)
        result = restoreBrowseSelection(result, preferred: preferred)
        var similarVars = result["variables"] as? UI ?? [:]
        similarVars["similarHasRows"] = page.Items.isEmpty ? "0" : "1"
        // Use the actual rendered row order, including filtering and paging.
        // Artwork replacement retains UIDs, so this boundary stays stable.
        let gridIDs = (result["update"] as? UI)?["ids"] as? UI
        let gridData = (gridIDs?["posters"] as? UI)?["data"] as? UI
        let gridRows = gridData?["src"] as? [UI] ?? []
        let available = gridRows.compactMap { $0["uid"] as? String }
        similarVars["similarHasRows"] = available.isEmpty ? "0" : "1"
        similarVars["similarTopUIDs"] = available.prefix(6).joined(separator: "|")
        result["variables"] = similarVars
        if var changes = result["update"] as? UI, var ids = changes["ids"] as? UI {
            if var posters = ids["posters"] as? UI {
                if let selected = PreviewPresentation.similarInitialSelection(preferred: preferred, available: available) {
                    posters["select"] = selected
                    posters["focus"] = true
                } else {
                    posters["focus"] = false
                }
                ids["posters"] = posters
            }
            if let message {
                ids["status"] = ["text": message]
                if page.Items.isEmpty {
                    var posters = ids["posters"] as? UI ?? [:]
                    posters["placeholder"] = message
                    ids["posters"] = posters
                }
            } else if page.Items.isEmpty {
                ids["status"] = ["text": "No similar titles returned · Refresh or Back"]
            }
            if page.Items.isEmpty {
                for control in ["details", "desktop", "sources", "watchToggle"] {
                    var props = ids[control] as? UI ?? [:]
                    props["enabled"] = false
                    ids[control] = props
                }
            }
            changes["ids"] = ids
            result["update"] = changes
        }
        return result
    }

    // Persist only the fields required to retrieve/decorate an image.
    // No server address, credentials, URLs or full metadata are stored.
    static func posterArtworkDescriptor(_ item: JellyfinItem) -> UI {
        var data: UI = ["Id": item.Id, "Name": item.Name]
        if let v = item.Type { data["Type"] = v }
        if let v = item.Status { data["Status"] = v }
        if let v = item.ProductionYear { data["ProductionYear"] = v }
        if let v = item.SeriesId { data["SeriesId"] = v }
        if let v = item.SeriesPrimaryImageTag { data["SeriesPrimaryImageTag"] = v }
        if let v = item.ImageTags { data["ImageTags"] = v }
        if let v = item.BackdropImageTags { data["BackdropImageTags"] = v }
        if let v = item.ParentBackdropItemId { data["ParentBackdropItemId"] = v }
        if let v = item.ParentBackdropImageTags { data["ParentBackdropImageTags"] = v }
        if let v = item.ParentLogoItemId { data["ParentLogoItemId"] = v }
        if let v = item.ParentLogoImageTag { data["ParentLogoImageTag"] = v }
        if let v = item.ChildCount { data["ChildCount"] = v }
        if let v = item.RunTimeTicks { data["RunTimeTicks"] = v }
        if let state = item.UserData {
            var user: UI = [:]
            if let v = state.Played { user["Played"] = v }
            if let v = state.PlaybackPositionTicks { user["PlaybackPositionTicks"] = v }
            if let v = state.PlayedPercentage, v.isFinite { user["PlayedPercentage"] = v }
            if let v = state.UnplayedItemCount { user["UnplayedItemCount"] = v }
            if let v = state.IsFavorite { user["IsFavorite"] = v }
            data["UserData"] = user
        }
        return data
    }

    static func watchBadgeProperties(_ prefix: String, item: JellyfinItem, summary: PreviewPresentation.EpisodeWatchSummary?) -> UI {
        let badge = PreviewPresentation.watchBadge(item, summary: summary)
        return [prefix + ".hidden": badge.text == nil && !badge.clock,
                prefix + "Text.text": badge.text ?? "",
                prefix + "Text.hidden": badge.clock,
                prefix + "Clock.hidden": !badge.clock]
    }

    static func completePosterArtwork(requestID: String, prefetch: Bool = false, expandContinue: Bool = false, revision: String = "") async -> UI {
        if expandContinue, let account = try? PreviewKeychain.active() { PreviewContinueSocket.touch(account, request: requestID) }
        let stop: UI = expandContinue ? ["pulse": continueExpansionPulse(revision: revision)] : ["pulse": ["interval": 0]]
        guard PreviewRequest.current(requestID), let file = PreviewRequest.artworkJob(requestID),
              let bytes = try? Data(contentsOf: file),
              let jobs = (try? JSONSerialization.jsonObject(with: bytes)) as? [UI], !jobs.isEmpty else { return stop }
        func priority(_ job: UI) -> Int {
            PreviewPresentation.posterJobPriority(visible: job["row"] != nil, metadataOnly: job["metadataOnly"] as? Bool == true)
        }
        let ordered = [0, 1, 2].flatMap { phase in jobs.filter { priority($0) == phase } }
        let phase = priority(ordered[0])
        let batch = Array(ordered.prefix(while: { priority($0) == phase }).prefix(PreviewPresentation.posterBatchLimit(phase: phase)))
        var rest = Array(ordered.dropFirst(batch.count))
        guard let account = try? PreviewKeychain.active(), let client = try? account.client() else {
            try? FileManager.default.removeItem(at: file)
            return stop
        }
        let items: [JellyfinItem] = batch.compactMap { job in
            guard let item = job["item"], let bytes = try? JSONSerialization.data(withJSONObject: item) else { return nil }
            return try? JSONDecoder().decode(JellyfinItem.self, from: bytes)
        }
        let directory = PreviewArtwork.cacheDirectory(account: account)
        let visibleIDs = Set(batch.compactMap { job -> String? in
            guard job["row"] != nil else { return nil }
            return (job["item"] as? UI)?["Id"] as? String
        })
        // Six visible images per pulse; at most four count queries, none for lookahead.
        // Specials can contaminate any provider series aggregate; verify
        // visible series with watch data, never speculative lookahead rows.
        var watchSummaries: [String: PreviewPresentation.EpisodeWatchSummary] = [:]
        if phase != 1 {
            for item in items where PreviewPresentation.needsSeriesWatchSummary(item) {
                watchSummaries[item.Id] = PreviewArtwork.cachedWatchSummary(item, directory: directory)
            }
        } else {
        watchSummaries = await withTaskGroup(of: (String, PreviewPresentation.EpisodeWatchSummary?).self) { group in
            for item in items where visibleIDs.contains(item.Id) && PreviewPresentation.needsSeriesWatchSummary(item) {
                group.addTask {
                    if let cached = PreviewArtwork.cachedWatchSummary(item, directory: directory) { return (item.Id, cached) }
                    guard !Task.isCancelled, PreviewRequest.current(requestID),
                          let page = try? await client.seasonProgressEpisodes(seriesID: item.Id),
                          page.TotalRecordCount == page.Items.count,
                          let summary = PreviewPresentation.seriesWatchSummary(page.Items),
                          PreviewRequest.current(requestID) else { return (item.Id, nil) }
                    PreviewArtwork.saveWatchSummary(summary, item: item, directory: directory)
                    return (item.Id, summary)
                }
            }
            var values: [String: PreviewPresentation.EpisodeWatchSummary] = [:]
            for await (id, summary) in group { values[id] = summary }
            return values
        }
        }
        guard PreviewRequest.current(requestID) else { return [:] }
        // Resolve only visible watched episode candidates in the existing
        // metadata phase; never add parent/count queries to initial CW rendering.
        let cw = batch.contains { $0["cw"] as? Bool == true }
        var cwCompletion: [String: Bool] = [:]
        if cw {
            for item in items where PreviewPresentation.needsContinueSeriesCompletion(item) {
                cwCompletion[item.Id] = PreviewArtwork.cachedCWSeriesCompletion(item, directory: directory)
            }
            if phase == 1 {
                let candidates = items.filter { visibleIDs.contains($0.Id) && PreviewPresentation.needsContinueSeriesCompletion($0) && cwCompletion[$0.Id] == nil }
                let verified = await withTaskGroup(of: (String, Bool?).self) { group in
                    for episode in candidates {
                        group.addTask {
                            guard !Task.isCancelled, PreviewRequest.current(requestID),
                                  let parentID = episode.SeriesId,
                                  let parent = try? await client.item(itemID: parentID, timeout: 3),
                                  parent.Type == "Series",
                                  (try? AIOStreamsLink.normalizedID(parent.Id)) == (try? AIOStreamsLink.normalizedID(parentID)) else { return (episode.Id, nil) }
                            let status = parent.Status?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
                            let complete: Bool
                            if ["ended", "canceled", "cancelled"].contains(status) {
                                guard let page = try? await client.seasonProgressEpisodes(seriesID: parent.Id),
                                      page.TotalRecordCount == page.Items.count,
                                      let summary = PreviewPresentation.seriesWatchSummary(page.Items) else { return (episode.Id, nil) }
                                complete = PreviewPresentation.seriesArtworkComplete(parent, summary: summary)
                            } else {
                                complete = false
                            }
                            guard PreviewRequest.current(requestID) else { return (episode.Id, nil) }
                            PreviewArtwork.saveCWSeriesCompletion(complete, seriesID: parent.Id, directory: directory)
                            return (episode.Id, complete)
                        }
                    }
                    var values: [String: Bool] = [:]
                    for await (id, complete) in group { values[id] = complete }
                    return values
                }
                cwCompletion.merge(verified) { _, new in new }
            }
        }
        guard PreviewRequest.current(requestID) else { return [:] }
        // Metadata-only pulses decorate cached originals without network artwork.
        let imageStarted = ProcessInfo.processInfo.systemUptime
        let images = await PreviewArtwork(client: client, account: account, connections: phase == 0 ? 6 : 4)
            .paths(for: items, cacheOnly: phase == 1, watchSummaries: watchSummaries,
                   cwSeriesCompletion: cw ? cwCompletion : nil, pruneCache: !rest.contains(where: { priority($0) == phase }))
        similarTrace("poster phase \(phase) ready \(images.count)/\(items.count) image-ms \(Int((ProcessInfo.processInfo.systemUptime - imageStarted) * 1000))")
        guard PreviewRequest.current(requestID) else { return [:] }
        var replacements: UI = [:]
        for job in batch {
            guard let descriptor = job["item"] as? UI, let id = descriptor["Id"] as? String,
                  var row = job["row"] as? UI, let uid = row["uid"] as? String else { continue }
            if let path = images[id] {
                row["posterImage.hidden"] = false
                row["posterImage.image"] = ["type": "file", "src": path]
            }
            if let item = items.first(where: { $0.Id == id }), let summary = watchSummaries[id] {
                row.merge(watchBadgeProperties("posterCount", item: item, summary: summary)) { _, new in new }
                row["posterSubtitle.text"] = PreviewPresentation.verifiedSeriesPosterSubtitle(item, summary: summary, hasArtwork: row["posterImage.hidden"] as? Bool == false) + PreviewPresentation.watchlistBadge(item)
            }
            replacements[uid] = row
            if phase == 0, let item = items.first(where: { $0.Id == id }),
               (PreviewPresentation.needsSeriesWatchSummary(item) && watchSummaries[id] == nil)
                || (cw && PreviewPresentation.needsContinueSeriesCompletion(item) && cwCompletion[id] == nil) {
                rest.append(["item": descriptor, "row": row, "metadataOnly": true, "cw": cw])
            }
        }
        guard PreviewRequest.current(requestID) else { return [:] }
        if rest.isEmpty { try? FileManager.default.removeItem(at: file) }
        else {
            guard let bytes = try? JSONSerialization.data(withJSONObject: rest),
                  (try? bytes.write(to: file, options: .atomic)) != nil else { return stop }
        }
        var result: UI = rest.isEmpty ? stop : [:]
        if rest.isEmpty && prefetch { result["pulse"] = PreviewPrefetch.samplePulse() }
        if !replacements.isEmpty {
            result["update"] = ["relayout": false, "ids": ["posters": [
                "data": ["type": "basic", "modify": ["replace": ["autoselect": false, "srcmap": replacements]]]
            ]]]
        }
        return result
    }

    static func artworkPulse(_ mode: String) -> UI {
        ["src": "run", "args": [mode, "{var:requestID}"], "interval": 0.2, "intervalmode": "delay"]
    }

    static func scheduleDetailArtwork(_ jobs: [UI], mode: String, requestID: String?, result: UI) -> UI {
        guard !jobs.isEmpty, let requestID, PreviewRequest.current(requestID),
              let file = PreviewRequest.artworkJob(requestID),
              let bytes = try? JSONSerialization.data(withJSONObject: jobs),
              (try? bytes.write(to: file, options: .atomic)) != nil else { return result }
        var output = result
        output["pulse"] = artworkPulse(mode)
        return output
    }

    static func completeDetailArtwork(requestID: String, mode: String) async -> UI {
        let stop: UI = ["pulse": ["interval": 0]]
        guard PreviewRequest.current(requestID), let file = PreviewRequest.artworkJob(requestID) else { return [:] }
        if mode == "episode-artwork-refresh" {
            // Resolve the current selection on Alfred's event thread, AFTER
            // the previous pulse has replaced the rows. Never use the UID
            // selected before an asynchronous image request.
            let variables: UI = ["artworkCurrentImage": "{value:heroRows.selected.previewImage}"]
            let image: UI = ["type": "file", "src": "{var:artworkCurrentImage}"]
            let episodeImage: UI = ["image": image]
            let ids: UI = ["episodeImage": episodeImage]
            let changes: UI = ["relayout": false, "ids": ids]
            let pulse: UI = FileManager.default.fileExists(atPath: file.path)
                ? artworkPulse("episode-artwork") : ["interval": 0]
            return ["variables": variables, "update": changes, "pulse": pulse]
        }
        guard let bytes = try? Data(contentsOf: file),
              let jobs = (try? JSONSerialization.jsonObject(with: bytes)) as? [UI], !jobs.isEmpty,
              let account = try? PreviewKeychain.active(), let client = try? account.client() else { return stop }
        // Header art first; then at most four visible season/episode images.
        let count = jobs.first?["role"] as? String == "header" ? 1 : min(4, jobs.count)
        let batch = Array(jobs.prefix(count))
        let rest = Array(jobs.dropFirst(count))
        guard PreviewRequest.current(requestID) else { return [:] }
        if rest.isEmpty { try? FileManager.default.removeItem(at: file) }
        else {
            guard let remaining = try? JSONSerialization.data(withJSONObject: rest),
                  (try? remaining.write(to: file, options: .atomic)) != nil else { return stop }
        }
        let items = batch.compactMap { job -> JellyfinItem? in
            guard let descriptor = job["item"], let data = try? JSONSerialization.data(withJSONObject: descriptor) else { return nil }
            return try? JSONDecoder().decode(JellyfinItem.self, from: data)
        }
        var ids: UI = [:]
        var replacements: UI = [:]
        if mode == "detail-artwork", batch.first?["role"] as? String == "header", let item = items.first {
            let images = await PreviewArtwork(client: client, account: account).heroAssets(for: item, seasons: [], includeBackdrop: PreviewPreferences.load().detailBackdrop, headerWatchedOverride: batch.first?["headerWatched"] as? Bool, headerProgress: batch.first?["headerProgress"] as? Int)
            if let path = images[item.Id] { ids["heroImage"] = ["hidden": false, "image": ["type": "file", "src": path]] }
            if let path = images["hero-logo"] {
                ids["heroLogo"] = ["hidden": false, "image": ["type": "file", "src": path]]
                ids["heroTitle"] = ["hidden": true]
            }
            if batch.first?["railBackdropLocked"] as? Bool != true, let path = images["hero-backdrop"] {
                ids["windowBackdrop"] = ["hidden": false, "image": ["type": "file", "src": path]]
                ids["windowBackdropWash"] = ["hidden": false]
                ids["heroHeader"] = ["background": "#10101866"]
            }
        } else if mode == "detail-artwork" {
            var progress: [String: Int] = [:]
            for job in batch {
                if let item = job["item"] as? UI, let id = item["Id"] as? String, let percent = job["percent"] as? Int {
                    progress[id] = percent
                }
            }
            // The dedicated season batch avoids downloading the header again.
            let images = await PreviewArtwork(client: client, account: account).seasonPaths(for: items, progress: progress)
            for job in batch {
                guard let item = job["item"] as? UI, let id = item["Id"] as? String,
                      let path = images[id], var row = job["row"] as? UI, let uid = row["uid"] as? String else { continue }
                row["seasonImage.hidden"] = false
                row["seasonPlaceholder.hidden"] = true
                row["seasonImage.image"] = ["type": "file", "src": path]
                replacements[uid] = row
            }
            if !replacements.isEmpty {
                // Legacy season jobs never replace the continuous rail HTML.
            }
        } else {
            // The immutable job carries the season-wide inherited art plan,
            // so a later four-row batch does not lose shared parent tags.
            var plans: [String: [PreviewPresentation.EpisodeArtworkCandidate]] = [:]
            for job in batch {
                guard let item = job["item"] as? UI, let id = item["Id"] as? String,
                      let plan = job["episodeArtworkPlan"], let bytes = try? JSONSerialization.data(withJSONObject: plan),
                      let candidates = try? JSONDecoder().decode([PreviewPresentation.EpisodeArtworkCandidate].self, from: bytes) else { continue }
                plans[id] = candidates
            }
            let images = await PreviewArtwork(client: client, account: account).episodePreviewPaths(plans, cacheOnly: false).paths
            for job in batch {
                guard let item = job["item"] as? UI, let id = item["Id"] as? String,
                      let path = images[id], var row = job["row"] as? UI, let uid = row["uid"] as? String else { continue }
                row["previewImage"] = path
                replacements[uid] = row
            }
            if !replacements.isEmpty {
                ids["heroRows"] = ["data": ["type": "basic", "modify": ["replace": ["autoselect": false, "srcmap": replacements]]]]
            }
        }
        guard PreviewRequest.current(requestID) else { return [:] }
        var result: UI = rest.isEmpty ? stop : ["pulse": artworkPulse(mode)]
        if mode == "episode-artwork", !replacements.isEmpty {
            result["pulse"] = artworkPulse("episode-artwork-refresh")
        }
        if !ids.isEmpty { result["update"] = ["relayout": false, "ids": ids] }
        return result
    }

    static func restoreBrowseSelection(_ result: UI, preferred: String, targets: [String] = ["posters", "results"]) -> UI {
        guard !preferred.isEmpty, var changes = result["update"] as? UI,
              var ids = changes["ids"] as? UI else { return result }
        var restored = result
        for target in targets {
            guard var component = ids[target] as? UI,
                  let data = component["data"] as? UI, let rows = data["src"] as? [UI],
                  let uid = PreviewPresentation.restoredSelection(preferred: preferred,
                      available: rows.compactMap({ $0["uid"] as? String })) else { continue }
            component["select"] = uid
            ids[target] = component
            if target == "posters" {
                let row = rows.first { $0["uid"] as? String == uid }
                ids["browseBackdrop"] = browseBackdropUpdate(row?["browseBackdropPath"] as? String)
            }
            changes["ids"] = ids
            restored["update"] = changes
            if ["posters", "results"].contains(target), let row = rows.first(where: { $0["uid"] as? String == uid }) {
                var variables = restored["variables"] as? UI ?? [:]
                variables["prefetchID"] = row["itemID"] as? String ?? ""
                variables["prefetchKind"] = row["kind"] as? String ?? ""
                restored["variables"] = variables
            }
            return restored
        }
        return result
    }

    static func detail(_ id: String, account: PreviewAccount, client: JellyfinClient, preferredSeasonID: String = "", seasonOffset: Int? = nil, requestID: String? = nil) async throws -> UI {
        let detailStarted = ProcessInfo.processInfo.systemUptime
        let selected = try await client.item(itemID: id)
        let canonical = PreviewPresentation.detailID(selected)
        if selected.Type == "Episode", canonical != selected.Id,
           let parent = try? await client.item(itemID: canonical), parent.Type == "Series" {
            return try await hero(parent, account: account, client: client, episode: selected, preferredSeasonID: preferredSeasonID, seasonOffset: seasonOffset, requestID: requestID, detailLookupSeconds: ProcessInfo.processInfo.systemUptime - detailStarted)
        }
        // Preserve access to the selected episode if parent is unavailable.
        return try await hero(selected, account: account, client: client, preferredSeasonID: preferredSeasonID, seasonOffset: seasonOffset, requestID: requestID, detailLookupSeconds: ProcessInfo.processInfo.systemUptime - detailStarted)
    }

    static func titleFavoriteControl(_ flag: Bool?) -> UI {
        let label = flag == nil ? "Check Favorites" : (flag == true ? "Remove from Favorites" : "Add to Favorites")
        return ["image": ["type": "symbol", "src": flag == true ? "heart.fill" : "heart", "size": ["width": 16]],
                "tooltip": label + " · ⌘⇧B", "accessibility": ["label": label]]
    }

    static func titleWatchedControl(_ flag: Bool?) -> UI {
        let label = flag == nil ? "Check Watch State" : (flag == true ? "Mark Unwatched" : "Mark Watched")
        return ["image": ["type": "symbol", "src": flag == true ? "checkmark.circle.fill" : "checkmark.circle", "size": ["width": 16]],
                "tooltip": label + " · ⌘⇧W", "accessibility": ["label": label]]
    }

    static func hero(_ item: JellyfinItem, account: PreviewAccount, client: JellyfinClient,
                     episode: JellyfinItem? = nil, preferredSeasonID: String = "", seasonOffset: Int? = nil, requestID: String? = nil, detailLookupSeconds: TimeInterval = 0) async throws -> UI {
        let heroStarted = ProcessInfo.processInfo.systemUptime
        let id = try AIOStreamsLink.normalizedID(item.Id)
        let type = item.Type ?? ""
        let series = type == "Series"
        // Run scoped Next Up alongside season lookup. Preserve the exact
        // selected episode for Continue Watching; never replace its context.
        async let seasonLookup: JellyfinPage? = series ? (try? await client.seasons(seriesID: id)) : nil
        async let nextLookup: JellyfinPage? = series && episode == nil
            ? (try? await client.nextUp(limit: 1, seriesID: id, includeResumable: true)) : nil
        // Reuse the complete count batch as a bounded fallback for a fresh
        // series not present in Next Up, without a second metadata request.
        async let earlyCounts: JellyfinPage? = series
            ? (try? await client.seasonProgressEpisodes(seriesID: id)) : nil
        let (seasonPage, nextPage, earlyCountPage) = await (seasonLookup, nextLookup, earlyCounts)
        let resolvedEpisode = episode ?? PreviewPresentation.seriesPlaybackTarget(seriesID: id, candidates: nextPage?.Items ?? [])
            ?? (nextPage != nil ? PreviewPresentation.seriesFallbackTarget(seriesID: id, page: earlyCountPage) : nil)
        let target = resolvedEpisode ?? item
        let targetID = try AIOStreamsLink.normalizedID(target.Id)
        if requestID.map(PreviewRequest.current) == true {
            PreviewArtwork.rememberSourceContext(item, for: targetID, account: account)
        }
        let originID = try AIOStreamsLink.normalizedID(episode?.Id ?? item.Id)
        let targetType = target.Type ?? type
        let playable = targetType == "Movie" || (targetType == "Episode" && !PreviewPresentation.isUnaired(target))
        let targetResume = PreviewPresentation.resumeMS(target)
        let playLabel: String
        if targetType == "Episode" {
            playLabel = PreviewPresentation.episodeActionLabel(target)
        } else if targetType == "Movie" {
            playLabel = PreviewPresentation.movieDetailPlaybackLabel(resume: targetResume, watched: PreviewPresentation.isWatched(target))
        } else { playLabel = targetResume > 0 ? "Resume" : "Play" }
        let allSeasonItems = (seasonPage?.Items ?? []).filter { $0.Type == "Season" && (try? AIOStreamsLink.normalizedID($0.Id)) != nil }
        let preferredIndex = PreviewPresentation.preferredSeasonIndex(allSeasonItems, explicitID: preferredSeasonID,
            episode: resolvedEpisode, manualPage: false)
        let preferredID = preferredIndex.flatMap { index in try? AIOStreamsLink.normalizedID(allSeasonItems[index].Id) } ?? ""
        let seasonItems = allSeasonItems
        // A plausible aggregate can still contradict the actual episode list.
        // Always consult the existing bounded, navigation-cached series batch.
        // No request per season.
        let watchDirectory = PreviewArtwork.cacheDirectory(account: account)
        let cachedHeaderSummary = series ? PreviewArtwork.cachedWatchSummary(item, directory: watchDirectory) : nil
        let countPage = earlyCountPage
        let metadataFinished = ProcessInfo.processInfo.systemUptime
        let countEpisodes: [JellyfinItem]? = countPage.flatMap { page in
            guard let total = page.TotalRecordCount, total == page.Items.count else { return nil }
            return page.Items
        }
        // Reuse the existing bounded episode-count response; no extra lookup.
        var reconciledEpisodes = countEpisodes
        if var members = reconciledEpisodes {
            for season in seasonItems {
                guard let sid = try? AIOStreamsLink.normalizedID(season.Id),
                      let number = season.IndexNumber,
                      let scoped = client.navigationCache?.load("verified-season-" + sid),
                      scoped.TotalRecordCount == scoped.Items.count,
                      PreviewPresentation.seasonWatchSummary(season, episodes: scoped.Items) != nil,
                      scoped.Items.allSatisfy({ $0.ParentIndexNumber == number }),
                      Set(members.filter { $0.ParentIndexNumber == number }.map(\.Id)) == Set(scoped.Items.map(\.Id)) else { continue }
                members.removeAll { $0.ParentIndexNumber == number }
                members.append(contentsOf: scoped.Items)
            }
            reconciledEpisodes = members
        }
        let liveSummary = reconciledEpisodes.flatMap(PreviewPresentation.seriesWatchSummary)
        if series, let liveSummary { PreviewArtwork.saveWatchSummary(liveSummary, item: item, directory: watchDirectory) }
        let headerSummary = liveSummary ?? cachedHeaderSummary
        let hasUnaired = (headerSummary?.unaired ?? 0) > 0
        let headerWatched: Bool? = series ? PreviewPresentation.seriesArtworkComplete(item, summary: headerSummary) : nil
        if series, liveSummary != nil, let headerWatched, requestID.map(PreviewRequest.current) == true {
            PreviewArtwork.saveCWSeriesCompletion(headerWatched, seriesID: item.Id, directory: watchDirectory)
        }
        let headerProgress: Int? = series
            ? (headerWatched == false ? headerSummary.flatMap { $0.percent > 0 ? $0.percent : nil } : nil)
            : PreviewPresentation.artworkProgress(item)
        // The exact season list just viewed is stronger evidence than the
        // separate aggregate/batch snapshot. Reuse it on Back for 30 seconds.
        func seasonEvidence(_ season: JellyfinItem) -> [JellyfinItem]? {
            if let sid = try? AIOStreamsLink.normalizedID(season.Id),
               let scoped = client.navigationCache?.load("verified-season-" + sid),
               scoped.TotalRecordCount == scoped.Items.count {
                return scoped.Items
            }
            return countEpisodes
        }
        var seasonProgress: [String: Int] = [:]
        for season in seasonItems {
            let evidence = seasonEvidence(season)
            let percent = PreviewPresentation.seasonTotalProgress(season, episodes: evidence)
            // An aggregate alone must not decorate a season as completed.
            seasonProgress[season.Id] = evidence == nil && percent == 100 ? nil : percent
        }
        // No-season fallback keeps header handling synchronous; the episode
        // renderer owns the only pulse for that screen.
        let progressive = requestID.map(PreviewRequest.current) == true && (!series || !seasonItems.isEmpty)
        let detailPrefs = PreviewPreferences.load()
        let showBackdrop = detailPrefs.detailBackdrop
        let artworkStarted = ProcessInfo.processInfo.systemUptime
        // Rail HTML is rendered once; share a cold backdrop request with the
        // existing bounded season-art batch to keep native and WebKit planes aligned.
        var images = await PreviewArtwork(client: client, account: account).heroAssets(for: item, seasons: seasonItems, seasonProgress: seasonProgress, cacheOnly: progressive, includeBackdrop: showBackdrop, headerWatchedOverride: headerWatched, headerProgress: headerProgress)
        let missingSeasonArt = seasonItems.filter { images[$0.Id] == nil }
        let hasRail = series && !seasonItems.isEmpty
        let wantsColdBackdrop = hasRail && showBackdrop && images["hero-backdrop"] == nil &&
            (item.BackdropImageTags?.first != nil || item.ParentBackdropImageTags?.first != nil)
        if progressive && (!missingSeasonArt.isEmpty || wantsColdBackdrop), requestID.map(PreviewRequest.current) == true {
            let loaded: [String: String]
            if wantsColdBackdrop {
                loaded = await PreviewArtwork(client: client, account: account, connections: 4).heroAssets(for: item, seasons: missingSeasonArt, seasonProgress: seasonProgress, includeBackdrop: true, headerWatchedOverride: headerWatched, headerProgress: headerProgress)
            } else {
                loaded = await PreviewArtwork(client: client, account: account, connections: 4).seasonPaths(for: missingSeasonArt, progress: seasonProgress)
            }
            images.merge(loaded) { _, new in new }
        }
        let railBackdrop = hasRail && showBackdrop ? PreviewPresentation.seasonRailBackdropBytes(path: images["hero-backdrop"]) : nil
        // If a bounded cold load did not yield usable rail artwork, do not
        // show a mismatched native backdrop now or in a later header pulse.
        // The late fetch may warm the cache for the next detail navigation.
        let lockRailBackdrop = hasRail && showBackdrop && railBackdrop == nil
        if lockRailBackdrop { images.removeValue(forKey: "hero-backdrop") }
        let artworkFinished = ProcessInfo.processInfo.systemUptime
        var jobs: [UI] = []
        if progressive && (images[item.Id] == nil ||
            (images["hero-logo"] == nil && (item.ImageTags?["Logo"] != nil || item.ParentLogoImageTag != nil)) ||
            (showBackdrop && images["hero-backdrop"] == nil && (item.BackdropImageTags?.first != nil || item.ParentBackdropImageTags?.first != nil))) {
            var job: UI = ["role": "header", "item": posterArtworkDescriptor(item), "railBackdropLocked": lockRailBackdrop]
            if let headerWatched { job["headerWatched"] = headerWatched }
            if let headerProgress { job["headerProgress"] = headerProgress }
            jobs.append(job)
        }
        let image: UI = images[item.Id].map { ["image": ["type": "file", "src": $0], "hidden": false] } ?? ["hidden": true]
        var ids: UI = [
            "hero": ["hidden": false], "episodePanel": ["hidden": true], "infoPanel": ["hidden": true], "catalogPanel": ["hidden": true], "resultsZone": ["hidden": true], "postersZone": ["hidden": true],
            "results": ["hidden": true], "posters": ["hidden": true],
            "details": ["hidden": true, "enabled": false], "desktop": ["hidden": true, "enabled": false], "sources": ["hidden": true, "enabled": false],
            "heading": ["text": series ? "Series details" : "Title details"],
            "heroTitle": ["text": item.Name, "hidden": images["hero-logo"] != nil],
            "heroLogo": images["hero-logo"].map { ["hidden": false, "image": ["type": "file", "src": $0]] } ?? ["hidden": true],
            "windowBackdrop": images["hero-backdrop"].map { ["hidden": false, "image": ["type": "file", "src": $0]] } ?? ["hidden": true],
            "windowBackdropWash": ["hidden": images["hero-backdrop"] == nil],
            "heroHeader": ["background": images["hero-backdrop"] == nil ? "#24242B" : "#10101866"],
            "heroBackdrop": ["hidden": true], "heroBackdropWash": ["hidden": true],
            "movieSummary": ["hidden": series],
            "movieCreditsHeading": ["hidden": PreviewPresentation.cast(item).isEmpty],
            "movieStudioHeading": ["hidden": (item.Studios ?? []).compactMap(\.Name).isEmpty],
            "movieTagline": ["text": (item.Taglines ?? []).first ?? "", "hidden": (item.Taglines ?? []).first?.isEmpty != false],
            "movieCredits": ["text": PreviewPresentation.cast(item).compactMap(\.Name).joined(separator: " · "),
                             "hidden": PreviewPresentation.cast(item).isEmpty],
            "movieStudio": ["text": (item.Studios ?? []).compactMap(\.Name).joined(separator: " · "),
                            "hidden": (item.Studios ?? []).compactMap(\.Name).isEmpty],
            "movieRelease": ["text": [item.PremiereDate.map { String($0.prefix(10)) }, item.ProductionLocations?.joined(separator: ", ")].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")],
            "heroFacts": ["text": PreviewPresentation.heroFacts(item, hasUnaired: hasUnaired, verifiedSummary: headerSummary, verifiedSeriesOnly: true)],
            "watchToggle": ["image": ["type": "symbol", "src": item.UserData?.IsFavorite == true ? "minus.circle" : "plus.circle", "size": ["width": 16]]],
            
            "heroGenres": ["text": (item.Genres ?? []).joined(separator: " · ")],
            "heroFavorite": titleFavoriteControl(item.UserData?.IsFavorite),
            "heroWatched": titleWatchedControl(item.UserData?.Played),
            "heroMore": ["hidden": false], "heroSimilar": ["hidden": !["Movie", "Series"].contains(type)],
            "heroOverview": ["text": item.Overview.flatMap { $0.isEmpty ? nil : $0 } ?? "No synopsis available."],
            "heroImage": image, "heroPlay": ["hidden": !playable, "focus": playable && !series, "text": playLabel], "heroSources": ["hidden": !playable],
            "seasonGrid": ["hidden": true, "text": ""],
            "seasonZone": ["hidden": true],
            "heroSection": ["hidden": !series, "text": "Seasons"],
            "previousPage": ["enabled": false], "nextPage": ["enabled": false],
            "status": ["text": "⌘[ Back · ⌘L Search"]
        ]
        let ratings = PreviewPresentation.ratingBadges(item)
        let assetRoot = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
            .appendingPathComponent("AIOStreams.alfredui/assets/ratings")
        let assets: [URL?] = ratings.map { rating in
            guard let icon = rating.icon else { return nil }
            let url = assetRoot.appendingPathComponent(icon + ".svg")
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
        let font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let hint = "More in Info"
        let hintFont = NSFont.systemFont(ofSize: 11)
        let widths = ratings.enumerated().map { index, rating -> Double in
            let hasLogo = assets[index] != nil
            let text = hasLogo ? rating.value : rating.fullText
            return Double(ceil((text as NSString).size(withAttributes: [.font: font]).width))
                + (hasLogo ? 28 : 0) + 3
        }
        // 900pt window less foreground padding, hero insets and poster column.
        // Leave a small safety margin for native label metrics.
        let visible = PreviewPresentation.heroRatingCount(widths: widths, budget: 690,
            hintWidth: Double(ceil((hint as NSString).size(withAttributes: [.font: hintFont]).width)) + 4)
        for index in 0..<PreviewPresentation.heroRatingSlots {
            let key = "rating\(index)"
            guard index < visible else {
                ids[key] = ["hidden": true]
                continue
            }
            let rating = ratings[index]
            let asset = assets[index]
            ids[key] = ["hidden": false]
            ids[key + "Value"] = ["text": asset == nil ? rating.fullText : rating.value, "tooltip": rating.fullText]
            ids[key + "Icon"] = asset.map { ["hidden": false, "image": ["type": "file", "src": $0.path]] as UI } ?? ["hidden": true]
        }
        ids["ratingOverflow"] = ["hidden": visible == ratings.count, "text": hint,
                                 "tooltip": ratings.map(\.fullText).joined(separator: " · ")]
        ids["heroScores"] = ["hidden": ratings.isEmpty]
        var variables: UI = ["activeView": series ? "hero" : "movie", "heroID": id, "heroKind": type,
                             "heroResume": String(targetResume), "heroTargetID": targetID, "heroTargetKind": targetType,
                             "heroOriginID": originID, "heroSourceTitle": PreviewPresentation.sourceContext(target),
                             "heroName": PreviewPresentation.sourceText(item.Name) ?? "",
                             "heroMenuFavorite": item.UserData?.IsFavorite.map { $0 ? "1" : "0" } ?? "",
                             "heroMenuWatched": item.UserData?.Played.map { $0 ? "1" : "0" } ?? "",
                             "heroTargetWatched": target.UserData?.Played.map { $0 ? "1" : "0" } ?? "",
                             "heroSeasonID": "", "heroOffset": "0"]
        if series {
            let railStarted = ProcessInfo.processInfo.systemUptime
            var remainingImageBytes = 10_000_000
            let seasons: [PreviewPresentation.SeasonRailCard] = seasonItems.compactMap { season in
                guard let sid = try? AIOStreamsLink.normalizedID(season.Id) else { return nil }
                let evidence = seasonEvidence(season)
                let summary = PreviewPresentation.seasonWatchSummary(season, episodes: evidence)
                let facts = PreviewPresentation.seasonFacts(season, episodes: evidence).components(separatedBy: " · ")
                let badge = evidence != nil && summary == nil ? (text: nil as String?, clock: false)
                    : PreviewPresentation.watchBadge(season, summary: summary)
                var image = ""
                if let path = images[season.Id], let size = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.fileSizeKey]).fileSize,
                   size > 0, size <= 512_000, size <= remainingImageBytes,
                   let bytes = try? Data(contentsOf: URL(fileURLWithPath: path)), bytes.count == size {
                    remainingImageBytes -= size
                    image = "data:image/jpeg;base64," + bytes.base64EncodedString()
                }
                return .init(id: sid, name: season.Name, progress: facts.first ?? "",
                             extra: facts.dropFirst().joined(separator: " · "), badge: badge.clock ? "◷" : (badge.text ?? ""), image: image)
            }
            let availableSeasonIDs = seasons.map(\.id)
            if let selectedID = PreviewPresentation.restoredSelection(preferred: preferredID, available: availableSeasonIDs) ?? availableSeasonIDs.first {
                let token = UUID().uuidString
                variables["activeView"] = "season"
                variables["seasonRailSelected"] = selectedID
                variables["seasonRailToken"] = token
                variables["seasonRailIDs"] = availableSeasonIDs.joined(separator: "|")
                ids["seasonZone"] = ["hidden": false]
                let railHTML = PreviewPresentation.seasonRailHTML(seasons, selected: selectedID, token: token, backdrop: railBackdrop)
                ids["seasonGrid"] = ["hidden": false, "focus": true, "text": railHTML]
                let context = resolvedEpisode.map { " · " + PreviewPresentation.episodeActionLabel($0) }
                    ?? (episode == nil && nextPage == nil ? " · Next Up unavailable" : "")
                let total = seasons.count
                ids["heroSection"] = ["hidden": false, "text": "Seasons · \(total)"]
                ids["previousPage"] = ["enabled": false]
                ids["nextPage"] = ["enabled": false]
                let railTime = ProcessInfo.processInfo.systemUptime - railStarted
                let baseStatus = "\(total) \(total == 1 ? "season" : "seasons") · ←→ Select · ↵ Episodes" + context
                let itemTime = PreviewPresentation.latencyLabel(detailLookupSeconds)
                let metaTime = PreviewPresentation.latencyLabel(metadataFinished - heroStarted)
                let artTime = PreviewPresentation.latencyLabel(artworkFinished - artworkStarted)
                let railLabel = PreviewPresentation.latencyLabel(railTime)
                let stageText = "Item " + itemTime + " · Meta " + metaTime + " · Art " + artTime
                let backdropState = !showBackdrop ? "Off" : (railBackdrop == nil ? "Fallback" : "Cached")
                ids["status"] = ["text": baseStatus + (detailPrefs.timingVisible ? " · " + stageText : ""),
                    "tooltip": detailPrefs.timingVisible ? stageText + " · Rail " + railLabel + " · HTML " + String(railHTML.utf8.count / 1024) + " KiB · Backdrop " + backdropState : baseStatus]
            } else {
                // Some providers do not expose explicit seasons. Preserve the working
                // all-episodes route instead of making those series inaccessible.
                let fallback = try await heroEpisodes(seriesID: id, seasonID: "", offset: 0, account: account, client: client, preferredID: targetID, requestID: requestID)
                if let changes = (fallback["update"] as? UI)?["ids"] as? UI { ids.merge(changes) { _, new in new } }
                if let vars = fallback["variables"] as? UI { variables.merge(vars) { _, new in new } }
                var result: UI = ["variables": variables, "update": ["relayout": true, "ids": ids]]
                if let pulse = fallback["pulse"] { result["pulse"] = pulse }
                return result
            }
        }
        return scheduleDetailArtwork(jobs, mode: "detail-artwork", requestID: requestID,
                                     result: ["variables": variables, "update": ["relayout": true, "ids": ids]])
    }

    static func heroEpisodes(seriesID: String, seasonID: String, offset: Int,
                             account: PreviewAccount, client: JellyfinClient, preferredID: String = "", requestID: String? = nil) async throws -> UI {
        let started = ProcessInfo.processInfo.systemUptime
        let fetched = try await client.allEpisodesWithOrigins(seriesID: seriesID, seasonID: seasonID.isEmpty ? nil : seasonID)
        let page = fetched.page
        let apiFinished = ProcessInfo.processInfo.systemUptime
        let items = page.Items.filter { $0.Type == "Episode" }
        if let sid = try? AIOStreamsLink.normalizedID(seasonID),
           page.TotalRecordCount == items.count, page.Items.count == items.count,
           !items.isEmpty, requestID.map(PreviewRequest.current) == true {
            client.navigationCache?.save(page, key: "verified-season-" + sid)
        }
        if requestID.map(PreviewRequest.current) == true {
            for item in items { PreviewArtwork.rememberSourceContext(item, account: account) }
        }
        let contextFinished = ProcessInfo.processInfo.systemUptime
        let progressive = requestID.map(PreviewRequest.current) == true
        let artworkPlans = PreviewPresentation.episodeArtworkPlans(items, seriesID: seriesID)
        let previewArt = await PreviewArtwork(client: client, account: account).episodePreviewPaths(artworkPlans, cacheOnly: progressive)
        let artwork = previewArt.paths
        let artworkFinished = ProcessInfo.processInfo.systemUptime
        var jobs: [UI] = []
        let placeholder = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
            .appendingPathComponent("AIOStreams.alfredui/assets/episode-placeholder.svg").path
        let imdbLogo = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
            .appendingPathComponent("AIOStreams.alfredui/assets/ratings/imdb-episode.svg").path
        let prefs = PreviewPreferences.load()
        let imdbEnabled = prefs.episodeIMDbEnabled
        let showAssumedIMDb = imdbEnabled && FileManager.default.fileExists(atPath: imdbLogo)
        let ratingFile = PreviewPreferences.location.deletingLastPathComponent()
            .appendingPathComponent("episode-rating-cache-v1", isDirectory: true)
            .appendingPathComponent(PreviewDetailCache.directory(account).lastPathComponent + ".json")
        let ratingActive = showAssumedIMDb && requestID.map(PreviewRequest.current) == true
        let ratingNow = Date()
        let ratingFresh = !fetched.origins.isEmpty && fetched.origins.allSatisfy { $0 == "http-client" }
        let originalRatings = ratingActive ? PreviewEpisodeRatingCache.load(from: ratingFile) : PreviewEpisodeRatingCache()
        var ratingCache = originalRatings
        ratingCache.prune(now: ratingNow)
        let rows: [UI] = items.compactMap { item in
            guard let id = try? AIOStreamsLink.normalizedID(item.Id) else { return nil }
            let code = PreviewPresentation.episodeCode(item) ?? "Episode"
            let title = item.Name.replacingOccurrences(of: "\n", with: " ")
            let state = PreviewPresentation.episodeState(item)
            let facts = [code, PreviewPresentation.episodePreviewFacts(item), state].joined(separator: " · ")
            let unaired = PreviewPresentation.isUnaired(item)
            let complete = !unaired && PreviewPresentation.artworkComplete(item)
            let progress = unaired ? nil : PreviewPresentation.episodeRowProgress(item)
            let path = artwork[item.Id] ?? placeholder
            let rating = ratingCache.resolve(item,
                key: ratingActive ? PreviewEpisodeRatingCache.key(seriesID: seriesID, seasonID: seasonID, item: item) : nil,
                enabled: showAssumedIMDb, unaired: unaired, fresh: ratingActive && ratingFresh, now: ratingNow)
            let imdbValue = rating?.value
            let cachedRating = rating?.cached == true
            var row: UI = ["uid": id, "itemID": id, "kind": unaired ? "Unaired" : "Episode",
                    "resume": String(PreviewPresentation.resumeMS(item)),
                    "heroRowTitle.text": title,
                    "heroRowSubtitle.text": code + (complete
                        ? (PreviewPresentation.resumeMS(item) > 0 ? " · ▶ " + PreviewPresentation.durationLabel(PreviewPresentation.resumeMS(item)) : "")
                        : " · " + state),
                    "heroRowTick.text": complete ? "✓" : "",
                    "heroRowRating.text": imdbValue == nil ? PreviewPresentation.episodeRating(item) : "",
                    "heroRowRating.tooltip": imdbValue == nil ? PreviewPresentation.episodeRating(item) : "",
                    "heroRowRating.hidden": imdbValue != nil,
                    "heroRowIMDbValue.text": imdbValue ?? "",
                    "heroRowIMDbValue.tooltip": imdbValue.map { "IMDb (assumed) " + $0 + (cachedRating ? " · Last known score (up to 24h old)" : "") } ?? "",
                    "ratingCached": cachedRating,
                    "heroRowIMDbGroup.hidden": imdbValue == nil,
                    "heroRowRatingIcon.hidden": imdbValue == nil,
                    "heroRowProgress.progress": progress ?? 0.0,
                    "heroRowProgress.hidden": progress == nil,
                    "previewTitle": title, "sourceContext": PreviewPresentation.sourceContext(item), "previewFacts": facts,
                    "previewOverview": PreviewPresentation.episodeOverview(item),
                    "previewImage": path,
                    "previewPlay": PreviewPresentation.episodeActionLabel(item)]
            if imdbValue != nil {
                row["heroRowRatingIcon.image"] = ["type": "file", "src": imdbLogo]
            } else {
                row["heroRowRatingIcon.image"] = NSNull()
            }
            row["menuWatched"] = item.UserData?.Played.map { $0 ? "1" : "0" } ?? ""
            row["heroRow.menu"] = nativeCellMenu(target: "heroRows", row: row, offset: 0, seriesID: seriesID, seasonID: seasonID)
            if progressive && previewArt.pending.contains(item.Id),
               let plan = artworkPlans[item.Id], let bytes = try? JSONEncoder().encode(plan),
               let encoded = try? JSONSerialization.jsonObject(with: bytes) {
                jobs.append(["role": "episode", "item": posterArtworkDescriptor(item), "row": row, "episodeArtworkPlan": encoded])
            }
            return row
        }
        let preferred = (try? AIOStreamsLink.normalizedID(preferredID)) ?? ""
        let selected = rows.first(where: { ($0["uid"] as? String) == preferred }) ?? rows.first
        let selectedID = selected?["uid"] as? String ?? ""
        let aired = items.filter { !PreviewPresentation.isUnaired($0) }
        let watched = aired.filter(PreviewPresentation.isWatched).count
        let future = items.count - aired.count
        let episodeSummary = "\(watched)/\(aired.count) watched" + (future > 0 ? " · \(future) unaired" : "")
        let range = rows.isEmpty ? "No episodes" : "\(rows.count) episodes"
        let badgeCount = rows.filter { ($0["heroRowRatingIcon.hidden"] as? Bool) == false }.count
        let cachedRatingCount = rows.filter { $0["ratingCached"] as? Bool == true }.count
        ratingCache.prune(now: ratingNow)
        if ratingActive, ratingCache != originalRatings, let requestID, PreviewRequest.current(requestID) {
            try? ratingCache.save(to: ratingFile)
        }
        let rowsFinished = ProcessInfo.processInfo.systemUptime
        if prefs.timingVisible && imdbEnabled, let requestID, PreviewRequest.current(requestID) {
            recordEpisodeRatingObservation(account: account, seriesID: seriesID, seasonID: seasonID,
                page: page, origins: fetched.origins, rows: rows, badgeCount: badgeCount, logoAvailable: showAssumedIMDb,
                seconds: apiFinished - started, requestID: requestID)
        }
        let apiTime = PreviewPresentation.latencyLabel(apiFinished - started)
        let contextTime = PreviewPresentation.latencyLabel(contextFinished - apiFinished)
        let artworkTime = PreviewPresentation.latencyLabel(artworkFinished - contextFinished)
        let rowTime = PreviewPresentation.latencyLabel(rowsFinished - artworkFinished)
        let localTime = PreviewPresentation.latencyLabel(rowsFinished - apiFinished)
        let timing = prefs.timingVisible ? " · API " + apiTime + " · Local " + localTime : ""
        let detail = prefs.timingVisible
            ? range + " · API " + apiTime + " · Context " + contextTime + " · Artwork " + artworkTime + " · Rows " + rowTime
                + " · IMDb " + (imdbEnabled ? String(badgeCount) : "Off")
                + (cachedRatingCount > 0 ? " · Cached " + String(cachedRatingCount) : "")
            : range
        var ids: UI = [
            "hero": ["hidden": true], "episodePanel": ["hidden": false],
            "resultsZone": ["hidden": true], "postersZone": ["hidden": true], "infoPanel": ["hidden": true], "catalogPanel": ["hidden": true],
            "results": ["hidden": true], "posters": ["hidden": true],
            "heading": ["text": items.first?.SeriesName.map { $0 + " · Episodes" } ?? "Episodes"],
            "episodeListHeading": ["text": episodeSummary + " · " + range],
            "heroRows": ["hidden": false, "focus": !rows.isEmpty, "select": selectedID,
                         "data": ["type": "basic", "src": rows]],
            "episodeTitle": ["text": selected?["previewTitle"] as? String ?? "No episodes available"],
            "episodeFacts": ["text": selected?["previewFacts"] as? String ?? ""],
            "episodeOverview": ["text": selected?["previewOverview"] as? String ?? ""],
            "episodeImage": ["image": ["type": "file", "src": selected?["previewImage"] as? String ?? placeholder]],
            "episodePlay": ["text": selected?["previewPlay"] as? String ?? "Play", "enabled": !rows.isEmpty],
            "episodeDesktop": ["enabled": !rows.isEmpty],
            "heroEpisodeSources": ["enabled": !rows.isEmpty],
            "heroSeasonBack": ["enabled": !seasonID.isEmpty],
            "heroPrevious": ["enabled": false, "hidden": true],
            "heroNext": ["enabled": false, "hidden": true],
            "previousPage": ["enabled": false], "nextPage": ["enabled": false],
            "status": ["text": range + (imdbEnabled && prefs.timingVisible ? " · IMDb " + String(badgeCount) : "")
                       + (cachedRatingCount > 0 ? " · Cached " + String(cachedRatingCount) : "") + timing,
                       "tooltip": detail]
        ]
        // Navigation into the split panel never exposes stale grid actions.
        for key in ["details", "desktop", "sources"] { ids[key] = ["hidden": true, "enabled": false] }
        // Fetch the initially selected episode first without changing selection.
        let ordered = jobs.filter { ($0["row"] as? UI)?["uid"] as? String == selectedID }
                    + jobs.filter { ($0["row"] as? UI)?["uid"] as? String != selectedID }
        return scheduleDetailArtwork(ordered, mode: "episode-artwork", requestID: requestID,
            result: ["variables": ["activeView": "hero", "heroSeasonID": seasonID, "heroOffset": "0",
                              "clickArm": PreviewPresentation.initialClickArm(target: "heroRows", uid: selectedID)],
                "update": ["relayout": true, "ids": ids]])
    }

    // Local diagnostic only, independent of the short-lived navigation cache.
    // Store at most 12 observations per account; no names, URLs, credentials or watch state.
    static func recordEpisodeRatingObservation(account: PreviewAccount, seriesID: String, seasonID: String,
        page: JellyfinPage, origins: [String], rows: [UI], badgeCount: Int, logoAvailable: Bool,
        seconds: TimeInterval, requestID: String) {
        guard PreviewRequest.current(requestID),
              let sid = try? AIOStreamsLink.normalizedID(seriesID),
              let season = try? AIOStreamsLink.normalizedID(seasonID), page.Items.count <= 2000 else { return }
        let directory = PreviewRequest.marker().deletingLastPathComponent()
            .appendingPathComponent("rating-observations-v1", isDirectory: true)
        let file = directory.appendingPathComponent(PreviewDetailCache.directory(account).lastPathComponent + ".json")
        let rowByID = Dictionary(rows.compactMap { row -> (String, UI)? in
            guard let uid = row["uid"] as? String else { return nil }
            return (uid, row)
        }, uniquingKeysWith: { first, _ in first })
        let samples: [UI] = page.Items.map { item in
            let uid = (try? AIOStreamsLink.normalizedID(item.Id)) ?? ""
            let row = rowByID[uid]
            let score = item.CommunityRating
            let good = score.map { $0.isFinite && $0 > 0 && $0 <= 10 } ?? false
            let value: Any = score.map { $0.isFinite ? $0 as Any : NSNull() as Any } ?? NSNull()
            return ["episode": item.IndexNumber ?? 0, "score": value, "valid": good,
                    "episodeType": item.Type == "Episode", "unaired": row?["kind"] as? String == "Unaired",
                    "explicitRatings": item.aiostreams?.ratings?.isEmpty == false,
                    "badge": (row?["heroRowRatingIcon.hidden"] as? Bool) == false,
                    "cached": row?["ratingCached"] as? Bool == true]
        }
        let now = Date().timeIntervalSince1970
        let event: UI = ["at": now, "series": sid, "season": season, "version": PreviewDiagnostics.version,
            "origins": origins, "total": page.Items.count, "rows": rows.count, "badges": badgeCount,
            "valid": samples.filter { $0["valid"] as? Bool == true }.count,
            "logoAvailable": logoAvailable, "apiMs": Int(seconds * 1000), "samples": samples,
            "cachedBadges": samples.filter { $0["cached"] as? Bool == true }.count]
        var history: [UI] = []
        if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4 * 1024 * 1024,
           let data = try? Data(contentsOf: file),
           let old = try? JSONSerialization.jsonObject(with: data) as? [UI] {
            history = old.filter { event in
                guard let at = event["at"] as? Double else { return false }
                return at <= now && now - at <= 86400
            }
        }
        history.append(event)
        guard let data = try? JSONSerialization.data(withJSONObject: Array(history.suffix(12))),
              data.count <= 4 * 1024 * 1024, PreviewRequest.current(requestID) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try? data.write(to: file, options: .atomic)
    }

    // Return only safe failure categories; never log URLs, credentials or response bodies.
    static func continueFetch(_ work: () async throws -> JellyfinPage) async -> (JellyfinPage?, String?) {
        do { return (try await work(), nil) }
        catch let e as URLError {
            PreviewRequest.launchTrace("cw transport url-error=\(e.code.rawValue)")
            return (nil, e.code == .timedOut ? "timeout" : (e.code == .cancelled ? "cancelled" : "network error"))
        } catch let e as AIOClientError {
            return (nil, e.description)
        } catch is DecodingError { return (nil, "response decoding failed") }
        catch { return (nil, "request failed") }
    }

    static func continueSnapshot(resume: JellyfinPage?, next: JellyfinPage?, limit: Int,
                                 attempted: Date? = nil) -> PreviewContinueSnapshot.Value {
        func valid(_ item: JellyfinItem) -> Bool {
            !diagnostic(item) && (try? AIOStreamsLink.normalizedID(item.Id)) != nil
        }
        let cap = PreviewPreferences.validContinueLimit(limit)
        let merged = PreviewPresentation.boundedContinue(
            resume: Array((resume?.Items ?? []).prefix(cap)).filter(valid),
            next: Array((next?.Items ?? []).prefix(cap)).filter(valid), limit: cap)
        return .init(items: merged.items, nextIDs: merged.nextIDs,
                     resumeUnavailable: resume == nil, nextUnavailable: next == nil,
                     expanded: resume != nil && next != nil, lastAttempt: attempted, fetchedAt: Date(), requestedLimit: cap)
    }

    static func continueExpansionPulse(revision: String = "", active: Bool = true) -> UI {
        ["src": "run", "args": ["continue-expand", "{var:requestID}", "{var:browseOffset}", "{value:posters.selected.uid}", revision],
         "interval": active ? 0.6 : 1.0, "intervalmode": "delay"]
    }

    static func renderContinue(_ snapshot: PreviewContinueSnapshot.Value, offset: Int, account: PreviewAccount,
                               client: JellyfinClient, requestID: String?, expand: Bool, notice: String? = nil, freshFavorites: Bool = false,
                               provisional: Bool = false) async -> UI {
        let window = PreviewPresentation.continueWindow(total: snapshot.items.count, offset: offset)
        let page = Array(snapshot.items[window.start..<window.end])
        let lookahead = expand ? [] : Array(snapshot.items[window.end..<window.preloadEnd])
        let stale = provisional || (snapshot.isComplete && (snapshot.isStale || snapshot.lastError != nil))
        var result = await render(JellyfinPage(Items: page, TotalRecordCount: snapshot.items.count), title: "Continue Watching",
                                  account: account, client: client, grid: true, mode: "resume", offset: window.start, pageSize: 12,
                                  nextIDs: snapshot.nextIDs, requestID: requestID, preloadItems: lookahead, expandContinue: expand,
                                  freshFavorites: freshFavorites, staleContinue: stale)
        var notices: [String] = []
        if stale {
            let minutes = Int(max(0, Date().timeIntervalSince(snapshot.fetchedAt ?? Date())) / 60)
            let age = minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m old" : "\(minutes)m old"
            notices.append("Cached · " + age)
        }
        let needsRecovery = PreviewPresentation.continueNeedsRecovery(itemCount: snapshot.items.count,
            resumeUnavailable: snapshot.resumeUnavailable, nextUnavailable: snapshot.nextUnavailable)
        if expand {
            if snapshot.resumeUnavailable && snapshot.nextUnavailable { notices.append("Recovering Resume / Next Up…") }
            else if snapshot.resumeUnavailable { notices.append("Recovering Resume…") }
            else if snapshot.nextUnavailable { notices.append("Recovering Next Up…") }
            else { notices.append(snapshot.isComplete ? "Refreshing watch state…" : "Loading full index…") }
        }
        else if needsRecovery { notices.append("Continue Watching unavailable · ⌘2 retry") }
        else if !snapshot.isComplete { notices.append("Partial list · ⌘2 retry") }
        else if stale { notices.append("⌘R refresh") }
        if let notice = notice ?? snapshot.lastError { notices.append(notice) }
        else if !expand {
            if snapshot.resumeUnavailable { notices.append("Resume unavailable") }
            if snapshot.nextUnavailable { notices.append("Next Up unavailable") }
        }
        if !notices.isEmpty,
           var changes = result["update"] as? UI, var ids = changes["ids"] as? UI,
           var status = ids["status"] as? UI, let caption = status["text"] as? String {
            status["text"] = caption + " · " + notices.joined(separator: " · ")
            ids["status"] = status
            changes["ids"] = ids
            result["update"] = changes
        }
        return result
    }

    static func continuePage(offset: Int, account: PreviewAccount, client: JellyfinClient, requestID: String? = nil,
                             reuseSnapshot: Bool = false, opening: Bool = false, forceNext: Bool = false) async throws -> UI {
        PreviewContinueSocket.touch(account, request: requestID)
        PreviewContinueWorker.ensure(account, resume: true, force: opening || !reuseSnapshot)
        PreviewContinueWorker.ensure(account, resume: false, force: forceNext)
        return await renderContinueJob(PreviewContinueWorker.view(account), offset: offset, account: account,
                                       client: client, requestID: requestID)
    }

    static func renderContinueJob(_ shelf: PreviewContinueWorker.Shelf, offset: Int, account: PreviewAccount,
                                  client: JellyfinClient, requestID: String?) async -> UI {
        let cap = PreviewPreferences.load().resolvedContinueLimit
        let snapshot = shelf.snapshot ?? continueSnapshot(resume: nil, next: nil, limit: cap)
        let loading = shelf.active && shelf.snapshot == nil
        let notice = shelf.live ? "Live events" + " · Limit " + String(cap) : shelf.verified ? "Limit \(cap)" : (shelf.active ? "Updating watch state · Limit \(cap)" : "Watch state revalidation pending · Limit \(cap)")
        var result = await renderContinue(snapshot, offset: offset, account: account, client: client,
            requestID: requestID, expand: loading, notice: notice, provisional: !shelf.verified)
        if loading, var changes = result["update"] as? UI, var ids = changes["ids"] as? UI {
            var posters = ids["posters"] as? UI ?? [:]
            posters["placeholder"] = "Loading Continue Watching…"
            ids["posters"] = posters
            changes["ids"] = ids
            result["update"] = changes
        }
        // Preserve artwork processing; its final pulse returns to the live shelf.
        if let pulse = result["pulse"] as? UI, let args = pulse["args"] as? [String], args.first == "poster-artwork" {
            var chained = pulse
            chained["args"] = ["poster-artwork", "{var:requestID}", "continue-expand", shelf.revision]
            result["pulse"] = chained
        } else {
            result["pulse"] = continueExpansionPulse(revision: shelf.revision, active: shelf.active)
        }
        return result
    }

    static func verifiedContinuePosition(account: PreviewAccount, id: String, kind: String,
                                         argument: String, requestID: String?) async -> Int64? {
        guard let client = try? account.client(),
              let item = try? await client.item(itemID: id, timeout: 8),
              (try? AIOStreamsLink.normalizedID(item.Id)) == id,
              let type = item.Type, ["Movie", "Episode"].contains(type), kind == "Source" || kind == type,
              item.UserData?.PlaybackPositionTicks != nil, let played = item.UserData?.Played,
              !PreviewPresentation.isUnaired(item) else { return nil }
        if let requestID, !PreviewRequest.current(requestID) { return nil }
        var position = PreviewPresentation.resumeMS(item)
        var scopedMatch = true
        if type == "Episode" {
            guard let series = item.SeriesId else { return nil }
            // A played episode can carry independent active rewatch progress.
            // Upstream scoped NextUp ignores a resume at/before the last played
            // episode. Do not reject a valid rewatch solely on that basis.
            let page = try? await client.nextUp(limit: 1, seriesID: series, includeResumable: true, timeout: 8)
            scopedMatch = page?.Items.contains { (try? AIOStreamsLink.normalizedID($0.Id)) == id } == true
            if let requestID, !PreviewRequest.current(requestID) { return nil }
            if position > 0 && (played || !scopedMatch) {
                guard let short = try? await client.resume(limit: 12, timeout: 8) else { return nil }
                var member = PreviewPresentation.continueResumeMember(short.Items, seriesID: series)
                if member == nil {
                    if let requestID, !PreviewRequest.current(requestID) { return nil }
                    guard let full = try? await client.resume(limit: 100, timeout: 30) else { return nil }
                    member = PreviewPresentation.continueResumeMember(full.Items, seriesID: series)
                }
                guard let member, (try? AIOStreamsLink.normalizedID(member.Id)) == id,
                      member.UserData?.PlaybackPositionTicks != nil,
                      PreviewPresentation.resumeMS(member) > 0 else { return nil }
                scopedMatch = true
                position = PreviewPresentation.resumeMS(member)
            }
        }
        if let requestID, !PreviewRequest.current(requestID) { return nil }
        return PreviewPresentation.continuePlaybackPositionAllowed(next: argument == "-2", resume: position,
            played: played, episode: type == "Episode", scopedMatch: scopedMatch) ? position : nil
    }

    static func runContinueWorker(key: String, id: String) async {
        let resume = key.hasSuffix("r")
        guard PreviewContinueWorker.current(key, id),
              let account = try? PreviewKeychain.active(), PreviewContinueWorker.laneKey(account, resume: resume) == key else { return }
        guard let client = try? account.client() else {
            PreviewContinueWorker.finish(key, id, account: account, page: nil); return
        }
        guard let job = PreviewContinueWorker.state(key), job.id == id, let cap = job.limit else { return }
        let fetched = await PreviewPresentation.continueEndpoint(limit: cap, initialTimeout: resume ? 8 : 30,
            retryTimeout: 15, fetch: { limit, timeout in
                if resume { return await continueFetch { try await client.resume(limit: limit, timeout: timeout) } }
                return await continueFetch { try await client.nextUp(limit: limit, timeout: timeout) }
            }, current: { PreviewContinueWorker.current(key, id) })
        for attempt in fetched.attempts {
            PreviewRequest.launchTrace("cw lane \(resume ? "R" : "N") ms=\(Int(attempt.elapsed * 1000)) result=\(attempt.outcome) items=\(attempt.items)")
        }
        guard PreviewContinueWorker.current(key, id) else { return }
        PreviewContinueWorker.finish(key, id, account: account, page: fetched.response.0)
        if resume, fetched.response.0 != nil {
            await PreviewContinueSocket.verifyOmissions(account, client: client, laneKey: key, jobID: id)
        }
    }

    static func expandContinue(requestID: String, offset: Int, selected: String, revision: String = "") async -> UI {
        let stop: UI = ["pulse": ["interval": 0]]
        guard PreviewRequest.current(requestID), let account = try? PreviewKeychain.active(),
              let client = try? account.client() else { return stop }
        PreviewContinueSocket.touch(account, request: requestID)
        PreviewContinueWorker.ensure(account, resume: true)
        PreviewContinueWorker.ensure(account, resume: false)
        let shelf = PreviewContinueWorker.view(account)
        // Unchanged data needs no grid render, including after poster artwork.
        if revision == shelf.revision {
            return ["pulse": continueExpansionPulse(revision: shelf.revision, active: shelf.active)]
        }
        var result = await renderContinueJob(shelf, offset: offset, account: account, client: client, requestID: requestID)
        guard PreviewRequest.current(requestID) else { return [:] }
        if var changes = result["update"] as? UI, var ids = changes["ids"] as? UI, var posters = ids["posters"] as? UI {
            posters.removeValue(forKey: "focus")
            ids["posters"] = posters
            changes["ids"] = ids
            result["update"] = changes
        }
        return restoreBrowseSelection(result, preferred: selected)
    }

    static func catalogPicker(group: String, term: String, account: PreviewAccount, client: JellyfinClient,
                              requestID: String? = nil, fresh: Bool = false, toggleID: String? = nil, desiredPin: Bool? = nil) async throws -> UI {
        // Catalog definitions are not playback/watch-state snapshots. Reuse only
        // a short-lived, account-scoped decoded UserViews page while filtering.
        // Explicit Catalogs navigation always fetches live data.
        let directory = PreviewDetailCache.root().appendingPathComponent("catalogs", isDirectory: true)
            .appendingPathComponent(PreviewDetailCache.directory(account).lastPathComponent, isDirectory: true)
        let store = JellyfinNavigationCache(directory: directory, allowRead: !fresh, canWrite: {
            guard let requestID else { return false }
            return PreviewRequest.current(requestID)
        })
        let all: JellyfinPage
        let cacheHit: Bool
        if let requestID, PreviewRequest.current(requestID), let cached = store.load("views") {
            all = cached
            cacheHit = true
        } else {
            all = try await client.views()
            cacheHit = false
            store.save(all, key: "views")
        }
        if let requestID, !PreviewRequest.current(requestID) { return [:] }
        let category = ["all", "series", "movies", "collections", "other", "favorites"].contains(group) ? group : "all"
        var saved = PreviewFavorites.load(account)
        var feedback = ""
        if let toggleID {
            if let id = try? AIOStreamsLink.normalizedID(toggleID),
               all.Items.contains(where: { (try? AIOStreamsLink.normalizedID($0.Id)) == id }),
               let next = PreviewPresentation.toggleFavorite(id, in: saved) {
                let wasPinned = saved.contains(id)
                do {
                    if let requestID, !PreviewRequest.current(requestID) { return [:] }
                    if desiredPin == nil || desiredPin != wasPinned {
                        try PreviewFavorites.save(next, account: account)
                        saved = next
                    }
                    feedback = saved.contains(id) ? "Catalog pinned" : "Catalog unpinned"
                } catch { feedback = "Could not save favorites" }
            } else { feedback = "Choose a valid catalog (maximum 256 favorites)" }
        }
        let favorites = Set(saved)
        let filtered = PreviewPresentation.filteredCatalogs(all.Items, group: category, term: term, favorites: favorites)
        let items = PreviewPreferences.load().pinFirst
            ? PreviewPresentation.favoriteFirst(filtered, favorites: favorites) : filtered
        let availableFavorites = PreviewPresentation.filteredCatalogs(all.Items, group: "favorites", term: "", favorites: favorites).count
        var rows: [UI] = []
        for item in items {
            guard let id = try? AIOStreamsLink.normalizedID(item.Id) else { continue }
            let kind = PreviewPresentation.catalogGroup(item)
            let symbol = ["series": "tv", "movies": "film", "collections": "square.stack", "other": "folder"][kind] ?? "folder"
            var row: UI = ["uid": id, "itemID": id, "catalogName": item.Name,
                         "catalogRowTitle.text": item.Name,
                         "catalogRowType.text": PreviewPresentation.catalogGroupLabel(kind),
                         "catalogRowIcon.image": ["type": "symbol", "src": favorites.contains(id) ? "pin.fill" : symbol]]
            row["menuPinned"] = favorites.contains(id) ? "1" : "0"
            row["catalogCard.menu"] = nativeCellMenu(target: "catalogRows", row: row, catalogGroup: category, catalogTerm: term)
            rows.append(row)
        }
        var ids: UI = [
            "windowBackdrop": ["hidden": true], "windowBackdropWash": ["hidden": true],
            "catalogPanel": ["hidden": false], "hero": ["hidden": true], "episodePanel": ["hidden": true], "infoPanel": ["hidden": true],
            "postersZone": ["hidden": true], "resultsZone": ["hidden": true],
            "posters": ["hidden": true], "results": ["hidden": true],
            "details": ["hidden": true, "enabled": false], "desktop": ["hidden": true, "enabled": false],
            "sources": ["hidden": true, "enabled": false],
            "heading": ["text": category == "favorites" ? "Pinned Catalogs" : "Catalogs"], "catalogFilter": ["text": term],
            "catalogSummary": ["text": "\(rows.count) catalogs"],
            "catalogFavorite": ["enabled": !rows.isEmpty],
            "catalogRows": ["focus": !rows.isEmpty, "data": ["type": "basic", "src": rows],
                            "placeholder": category == "favorites" && availableFavorites == 0 ? "No pinned catalogs. Open All and pin a catalog." : "No matching catalogs"],
            "previousPage": ["enabled": false], "nextPage": ["enabled": false],
            "status": ["text": (feedback.isEmpty ? "\(rows.count) catalogs · \(availableFavorites) pinned" : feedback) + (cacheHit ? " · Cache hit" : " · Live")]
        ]
        for key in ["all", "series", "movies", "collections", "other", "favorites"] {
            let count = key == "favorites" ? availableFavorites : all.Items.filter { key == "all" || PreviewPresentation.catalogGroup($0) == key }.count
            let name = key == "all" ? "All" : (key == "favorites" ? "Pinned" : PreviewPresentation.catalogGroupLabel(key))
            ids["cat-" + key] = ["text": (key == category ? "✓ " : "") + name + "  ·  \(count)"]
        }
        return ["_profileCache": cacheHit, "variables": ["activeView": "catalogPicker", "browseMode": "catalogs",
                              "browseKey": term, "browseOffset": "0", "browsePageSize": "0",
                              "catalogGroup": category, "catalogTerm": term],
                "update": ["relayout": true, "ids": ids]]
    }

    static func settingsScreen(_ prefs: PreviewPreferences, message: String) -> UI {
        var ids: UI = [:]
        for key in ["hero", "episodePanel", "infoPanel", "catalogPanel", "postersZone", "resultsZone",
                    "sourcePanel", "windowBackdrop", "windowBackdropWash", "browseBackdropLayer",
                    "details", "desktop", "sources"] { ids[key] = ["hidden": true] }
        ids["settingsPanel"] = ["hidden": false]
        ids["heading"] = ["text": "Settings"]
        ids["settingBrowse"] = ["text": prefs.browseBackdrop ? "On" : "Off"]
        ids["settingDetail"] = ["text": prefs.detailBackdrop ? "On" : "Off"]
        ids["settingPrefetch"] = ["text": prefs.prefetch ? "On" : "Off"]
        ids["settingSearch"] = ["text": prefs.combineSearch == true ? "On" : "Off"]
        ids["settingHome"] = ["text": prefs.homeLabel]
        ids["settingTimings"] = ["text": prefs.timingVisible ? "On" : "Off"]
        ids["settingPinOrder"] = ["text": prefs.pinFirst ? "On" : "Off"]
        ids["settingCWLimit"] = ["text": String(prefs.resolvedContinueLimit)]
        ids["settingEpisodeIMDb"] = ["text": prefs.episodeIMDbEnabled ? "On" : "Off"]
        ids["settingsMessage"] = ["text": message + " · Account: aiop-connect"]
        ids["diagnosticSummary"] = ["text": "Run checks to inspect connection and local caches."]
        ids["diagnosticTiming"] = ["text": ""]
        ids["diagnosticProfile"] = ["text": "Session profile: run checks for statistics."]
        ids["diagnosticCopy"] = ["enabled": false]
        ids["previousPage"] = ["enabled": false]
        ids["nextPage"] = ["enabled": false]
        ids["status"] = ["text": "Preferences stored locally"]
        return ["variables": ["activeView": "settings", "diagnosticReport": ""], "update": ["relayout": true, "ids": ids]]
    }

    static func handle(_ args: [String], requestID: String? = nil) async throws -> UI {
        if let requestID, !PreviewRequest.current(requestID) { return [:] }
        var command = args.first ?? ""
        let restoringBack = command == "back"
        let pagingSearch = command == "page"
        var a = Array(args.dropFirst())
        if command == "season-rail-event" {
            guard a.count == 9, a[2] == "season", a[7] != "1", a[8] != "1", PreviewRequest.current(a[1]),
                  let event = PreviewPresentation.seasonRailEvent(a[0], token: a[3], ids: a[4]),
                  let series = try? AIOStreamsLink.normalizedID(a[5]) else { return [:] }
            if event.kind == "context" {
                let route = ["hero-season", series, event.id, a[6]]
                let prepare: UI = ["type": "script", "src": "run", "async": false, "args": ["menu-prepare", a[1]] + route]
                let load: UI = ["type": "script", "src": "run", "async": true, "args": ["focused-load", "{var:requestID}", "{var:focusedReady}"] + route]
                return ["popupmenu": ["src": "moreActions", "menu": [["text": "Open Season", "action": [prepare, load]]]]]
            }
            return ["variables": ["seasonRailSelected": event.id, "focusZone": "seasonGrid", "contentFocus": "seasonGrid"]]
        }
        if command == "title-state" {
            guard a.count == 9, ["movie", "season"].contains(a[0]), ["Movie", "Series"].contains(a[2]),
                  a[7] != "1", a[8] != "1",
                  let id = try? AIOStreamsLink.normalizedID(a[1]),
                  let operation = PreviewPresentation.titleStateOperation(kind: a[3], flag: a[4]) else { return [:] }
            return try await handle(["media-state", operation, a[0], id, a[2], "", "", "0", id, a[5], a[6], id], requestID: requestID)
        }
        if command == "launch" {
            PreviewProfileStore.clear()
            let launch = PreviewPresentation.launchCommand(query: a.first ?? "", home: PreviewPreferences.load().homeView)
            return try await handle(launch == ["resume"] ? ["resume-cached"] : launch, requestID: requestID)
        }
        if command == "diagnostic-run" {
            guard a.count == 4, a[0] == "settings", a[1] != "1" else { return [:] }
            var connection = PreviewDiagnostics.Connection.notConnected
            var elapsed: Double?
            var catalogs: Int?
            var artwork: PreviewDiagnostics.Cache?
            let metadata = PreviewDiagnostics.cacheStats([PreviewBrowseCache.directory(), PreviewDetailCache.root(),
                                                          PreviewPrefetch.root(), PreviewSourceSnapshot.directory(), PreviewContinueSnapshot.directory()])
            do {
                if let account = try PreviewKeychain.active() {
                    artwork = PreviewDiagnostics.cacheStats([PreviewArtwork.cacheDirectory(account: account)])
                    let started = ProcessInfo.processInfo.systemUptime
                    do {
                        let client = try account.client()
                        let views = try await client.views()
                        catalogs = views.Items.count
                        connection = .reachable
                    } catch let error as AIOClientError {
                        switch error {
                        case .http(let status) where status == 401 || status == 403: connection = .unauthorized
                        case .unauthenticated: connection = .unauthorized
                        default: connection = .unavailable
                        }
                    } catch { connection = .unavailable }
                    elapsed = ProcessInfo.processInfo.systemUptime - started
                }
            } catch { connection = .keychain }
            if let requestID, !PreviewRequest.current(requestID) { return [:] }
            let samples = PreviewProfileStore.load()
            let report = PreviewDiagnostics.report(connection: connection, elapsed: elapsed, catalogs: catalogs,
                metadata: metadata, artwork: artwork, lastHandler: a[2], lastSource: a[3], prefs: PreviewPreferences.load())
                + "\n\n" + PreviewPerformance.report(samples)
            let profile = "Session · " + PreviewPerformance.timing(samples.filter { $0.kind != .filter }.map(\.seconds))
                + " · Search cache " + PreviewPerformance.cacheSummary(samples.filter { $0.kind == .search })
                + "\nCatalog cache " + PreviewPerformance.cacheSummary(samples.filter { $0.kind == .catalogs })
                + " · Posters " + PreviewPerformance.posterSummary(samples)
            let summary = connection.rawValue + " · Metadata: " + metadata.description
                + " · Artwork: " + (artwork?.description ?? "Unavailable")
            let timing = "Connection: " + (elapsed.map { PreviewDiagnostics.safeTiming(String($0)) } ?? "Not measured")
                + " · Last handler: " + PreviewDiagnostics.safeTiming(a[2])
                + " · Last source API: " + PreviewDiagnostics.safeTiming(a[3])
            return ["variables": ["diagnosticReport": report, "focusZone": "diagnosticCopy"],
                    "update": ["relayout": false, "ids": [
                        "diagnosticSummary": ["text": summary, "tooltip": summary],
                        "diagnosticTiming": ["text": timing, "tooltip": timing],
                        "diagnosticProfile": ["text": profile, "tooltip": profile],
                        "diagnosticCopy": ["enabled": true, "focus": true],
                        "status": ["text": "Diagnostics complete · Local report ready"]
                    ]]]
        }
        if command == "diagnostic-copy" {
            guard a.count == 3, a[0] == "settings", a[1] != "1",
                  a[2].hasPrefix("AIOStreams Add-on support report\n"), a[2].count <= 4096 else { return [:] }
            let report = a[2]
            let copied = await MainActor.run {
                NSPasteboard.general.clearContents()
                return NSPasteboard.general.setString(report, forType: .string)
            }
            return update(["status": ["text": copied ? "Support report copied." : "Could not copy report."]])
        }
        if command == "screen-refresh", a.count == 31, a[0] == "settings" {
            return settingsScreen(PreviewPreferences.load(), message: "Settings refreshed.")
        }
        if ["settings", "setting-toggle", "setting-clear"].contains(command) {
            var prefs = PreviewPreferences.load()
            var message = "Changes apply when you return to browsing."
            if command == "settings" {
                guard a.count == 7, a[0] != "settings" else { return [:] }
            } else {
                guard a.count == 2, a[0] == "settings" else { return [:] }
                if command == "setting-toggle", prefs.toggle(a[1]) {
                    do {
                        try prefs.save()
                        if a[1] == "cw-limit" {
                            PreviewContinueWorker.invalidate(hard: false)
                        } else if a[1] != "episode-imdb" {
                            PreviewBrowseCache.clear()
                            if !prefs.prefetch { PreviewPrefetch.clear() }
                        }
                        message = "Saved locally."
                    } catch { prefs = PreviewPreferences.load(); message = "Could not save preferences." }
                } else if command == "setting-clear" {
                    if a[1] == "metadata" {
                        PreviewBrowseCache.clear()
                        PreviewDetailCache.clear()
                        PreviewPrefetch.clear()
                        PreviewSourceSnapshot.clear()
                        PreviewSimilarSnapshot.clear()
                        message = "Metadata cache clear requested. Account and artwork kept."
                    } else if a[1] == "artwork" {
                        if let account = try? PreviewKeychain.active() {
                            let directory = PreviewArtwork.cacheDirectory(account: account)
                            do {
                                if FileManager.default.fileExists(atPath: directory.path) {
                                    try FileManager.default.removeItem(at: directory)
                                }
                                PreviewBrowseCache.clear()
                                message = "Artwork cache cleared for this account. Account kept."
                            } catch { message = "Could not clear artwork cache." }
                        } else { message = "Connect an account before clearing artwork." }
                    }
                }
            }
            var result = settingsScreen(prefs, message: message)
            if command != "settings" {
                var vars = result["variables"] as? UI ?? [:]
                let controls = ["browse": "settingBrowse", "detail": "settingDetail", "prefetch": "settingPrefetch", "search": "settingSearch", "home": "settingHome",
                                "timings": "settingTimings", "pin-order": "settingPinOrder", "episode-imdb": "settingEpisodeIMDb", "cw-limit": "settingCWLimit"]
                vars["focusZone"] = command == "setting-toggle" ? (controls[a[1]] ?? "settingBrowse") :
                    (a[1] == "artwork" ? "clearArtwork" : "clearMetadata")
                result["variables"] = vars
            }
            if command == "settings" {
                var vars = result["variables"] as? UI ?? [:]
                vars["settingsOriginView"] = a[0]
                let selection = ["grid": a[1], "list": a[2], "hero": a[3], "season": a[4],
                                 "catalogPicker": a[5], "source": a[6]]
                vars["settingsOriginUID"] = selection[a[0]] ?? ""
                result["variables"] = vars
            }
            return result
        }
        if command == "source-refresh" {
            guard [6, 7, 8].contains(a.count), a[0] == "source" else { return [:] }
            let result = try await handle(["sources", a[1], a[2], a[3], "", a[4], a[5], a.count > 7 ? a[7] : ""], requestID: requestID)
            return restoreBrowseSelection(result, preferred: a.count > 6 ? a[6] : "", targets: ["sourceRows"])
        }
        if command == "source-native" {
            guard a.count == 3, a[0] == "source" else { return [:] }
            return try await handle(["open", a[1], "Source", a[2], ""], requestID: requestID)
        }
        if command == "category-key" {
            guard [5, 7, 11].contains(a.count) else { return [:] }
            if a.count == 11, a[0] == "person-profile", a[2] == "collections",
               PreviewPresentation.FilmographyContext.decode(a[8]) != nil {
                let result = try await handle(["back", "filmography", a[8], a[9]], requestID: requestID)
                return restoreBrowseSelection(result, preferred: a[10])
            }
            if a.count >= 7, a[0] == "grid", a[1] == "filmography",
               var context = PreviewPresentation.FilmographyContext.decode(a[5]) {
                if a[2] == "collections" {
                    return try await handle(["person-profile", a[5], a[6], a.count == 11 ? a[7] : "0"], requestID: requestID)
                }
                guard ["all", "movies", "series"].contains(a[2]) else { return [:] }
                context.filter = a[2]
                guard let key = context.encoded() else { return [:] }
                return try await handle(["filmography", key], requestID: requestID)
            }
            if a[0] == "catalogPicker" {
                return try await handle(["catalog-filter", a[2], a[3]], requestID: requestID)
            }
            if ["grid", "list"].contains(a[0]), a[1] == "search", ["all", "movies", "series"].contains(a[2]) {
                return try await handle(["search", a[4], a[2], "reuse"], requestID: requestID)
            }
            return [:]
        }
        if command == "menu-open" || command == "menu-cell-open" {
            let cell = command == "menu-cell-open"
            guard (cell ? a.count == 45 : [43, 44].contains(a.count)), PreviewRequest.current(a[0]), a[3] != "1", a[4] != "1" else { return [:] }
            let entries = cell
                ? PreviewPresentation.cellMenuEntries(Array(a.prefix(43)), target: a[1], uid: a[43], selection: a[44])
                : PreviewPresentation.contextMenuEntries(a)
            guard !entries.isEmpty else {
                return ["update": ["relayout": false, "ids": ["status": ["text": "Choose a media item or catalog first."]]]]
            }
            let menu: [UI] = entries.map { entry in
                let prepare: UI = ["type": "script", "src": "run", "async": false, "args": ["menu-prepare", a[0]] + entry.route]
                let load: UI = ["type": "script", "src": "run", "async": true,
                    "args": ["focused-load", "{var:requestID}", "{var:focusedReady}"] + entry.route]
                return ["text": entry.title, "action": [prepare, load]]
            }
            return ["popupmenu": ["src": "moreActions", "menu": menu]]
        }
        if command == "context-key" {
            // Same commands as visible buttons, with explicit screen guards.
            guard [28, 29].contains(a.count) else { return [:] }
            let key = a[0], view = a[1]
            let grid = view == "grid", browse = grid || view == "list"
            let selected = grid ? Array(a[7...10]) : Array(a[2...5])
            let selectedTitle = grid ? a[11] : a[6]
            let episode = Array(a[12...14])
            let target = Array(a[17...19])
            var route: [String]? = nil
            switch key {
            case "info":
                if browse { route = ["hero"] + selected }
                else if ["season", "movie"].contains(view) { route = ["hero-info", a[21]] }
            case "desktop":
                if browse { route = ["details"] + selected }
                else if view == "hero" { route = ["details"] + episode + [""] }
                else if ["season", "movie"].contains(view) { route = ["details", a[21], a[22], "0", ""] }
            case "sources":
                if browse { route = ["sources"] + selected + [view, selectedTitle] }
                else if view == "hero" { route = ["sources"] + episode + ["", "episode", a[16]] }
                else if ["season", "movie"].contains(view) { route = ["sources"] + target + ["", view, a[20]] }
            case "play":
                if browse {
                    route = PreviewPresentation.explicitPlaybackRoute(itemID: selected[0], kind: selected[1], resume: selected[2], view: view, context: selectedTitle)
                }
                else if view == "hero" { route = ["hero-row", a[21]] + episode + [a[16]] }
                else if ["season", "movie"].contains(view), ["Movie", "Episode"].contains(target[1]) { route = ["smart-resume"] + target + ["", view, a[20]] }
                else if view == "source" { route = ["open"] + Array(a[23...25]) + [a[15]] }
            case "seasons":
                if view == "hero", !a[21].isEmpty { route = ["hero-seasons", a[26].isEmpty ? a[21] : a[26], a[27]] }
            default: break
            }
            guard let route else { return update(["status": ["text": "Shortcut is not available in this view."]]) }
            return try await handle(route, requestID: requestID)
        }
        if command == "dispatch" {
            guard a.count == 12, ["grid", "list"].contains(a[1]) else { return [:] }
            command = a[0]
            let view = a[1]
            let title = view == "grid" ? a[11] : a[10]
            a = view == "grid" ? Array(a[6...9]) : Array(a[2...5])
            if command == "sources" { a += [view, title] }
        }
        if command == "browse-open" {
            guard [5, 6, 7].contains(a.count) else { return [:] }
            command = PreviewPresentation.browseActivation(kind: a[1], mode: a[4])
            let title = a.count >= 6 ? a[5] : ""
            let view = a.count == 7 && a[6] == "list" ? "list" : "grid"
            a = Array(a.prefix(4))
            if command == "smart-resume" { a += [view, title] }
        }
        var offset = 0
        if command == "back" {
            guard a.count == 3, ["search", "catalog", "catalogs", "resume", "next", "watchlist", "filmography", "similar"].contains(a[0]) else {
                return try await handle(["search", ""], requestID: requestID)
            }
            command = a[0]
            offset = max(0, min(100_000, Int(a[2]) ?? 0))
            a = [a[1]]
        }
        if command == "page" {
            guard a.count == 4, let old = Int(a[2]), let size = Int(a[3]), size > 0, old >= 0, old < 100_000 else { return [:] }
            let direction = a[0]
            let modeAndKey = a[1].split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            guard modeAndKey.count == 2, ["search", "catalog", "resume", "watchlist", "filmography", "similar"].contains(String(modeAndKey[0])) else { return [:] }
            command = String(modeAndKey[0])
            a = [String(modeAndKey[1])]
            offset = max(0, old + (direction == "next" ? size : -size))
        }
        if command == "init" {
            let status: String
            do {
                status = try PreviewKeychain.active() == nil
                    ? "Connect first: run aiop-connect in Alfred."
                    : "Search or choose a library."
            } catch { status = "Keychain unavailable. Use aiop-connect." }
            return update(["search": ["text": a.first ?? ""], "status": ["text": status]])
        }
        if command == "source-filter" {
            guard a.count == 8, a[0] == "source", a[1] != "1", a[2] != "1",
                  PreviewRequest.current(a[3]) else { return [:] }
            let started = ProcessInfo.processInfo.systemUptime
            guard let snapshot = PreviewSourceSnapshot.load(a[4], itemID: a[5]) else {
                return update(["status": ["text": "Source filter state unavailable. Refresh sources first."]])
            }
            let query = String(a[6].prefix(256)).trimmingCharacters(in: .whitespacesAndNewlines)
            let matches = PreviewPresentation.filteredSources(snapshot.rows, query: query)
            let selected = PreviewPresentation.restoredSelection(preferred: a[7], available: matches.compactMap { $0["uid"] }) ?? matches.first?["uid"]
            let focus = matches.isEmpty ? "sourceFilter" : "sourceRows"
            var rowUpdate: UI = ["focus": !matches.isEmpty, "data": ["type": "basic", "src": matches] as UI,
                                 "placeholder": snapshot.rows.isEmpty ? "No playable versions." : "No matching sources. Clear or change the filter."]
            if let selected { rowUpdate["select"] = selected }
            let count = query.isEmpty ? "\(snapshot.rows.count) playable versions" : "\(matches.count) of \(snapshot.rows.count) versions"
            let summary = count + snapshot.suffix
            let seconds = ProcessInfo.processInfo.systemUptime - started
            let elapsed = PreviewPresentation.latencyLabel(seconds)
            let ids: UI = ["sourceRows": rowUpdate,
                           "sourceFilter": ["text": query, "focus": matches.isEmpty],
                           "sourceSummary": ["text": summary, "tooltip": summary],
                           "status": ["text": PreviewPreferences.load().timingVisible ? "Local filter · " + elapsed : "Local filter"]]
            guard PreviewRequest.current(a[3]) else { return [:] }
            PreviewProfileStore.append(.init(kind: .filter, seconds: seconds, sourceSeconds: nil,
                cacheHit: nil, readyPosters: nil, totalPosters: nil), requestID: a[3])
            return ["variables": ["sourceFilterTerm": query, "focusZone": focus, "contentFocus": focus,
                                  "clickArm": "", "clickBefore": ""],
                    "update": ["relayout": false, "ids": ids]]
        }
        if command == "copy-info" {
            guard a.count == 5, ["info", "person-profile"].contains(a[0]), a[1] != "1", a[2] != "1" else { return [:] }
            let label = a[3]
            let value = a[4]
            guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return update(["status": ["text": "Select a metadata field first."]])
            }
            let copied = await MainActor.run {
                NSPasteboard.general.clearContents()
                return NSPasteboard.general.setString(value, forType: .string)
            }
            return update(["status": ["text": copied ? "Copied \(label) to clipboard." : "Could not copy metadata."]])
        }
        if command == "copy-source-link" {
            guard a.first == "source", a.count >= 4,
                  a[1] != "1", a[2] != "1",
                  PreviewRequest.current(a[3]) else { return [:] }
            let requestID = a[3]
            guard a.count == 7 else {
                return update(["status": ["text": "Copy Link: incomplete action. Refresh sources."]])
            }
            guard let id = try? AIOStreamsLink.normalizedID(a[5]),
                  let version = try? AIOStreamsLink.normalizedID(a[6]) else {
                return update(["status": ["text": "Copy Link: no valid source selected."]])
            }
            guard let snapshot = PreviewSourceSnapshot.load(a[4], itemID: id),
                  snapshot.rows.contains(where: { $0["version"] == version && $0["itemID"] == id }) else {
                return update(["status": ["text": "Copy Link: source list expired. Refresh sources."]])
            }
            guard let account = try? PreviewKeychain.active(), let client = try? account.client() else {
                return update(["status": ["text": "Connect your account before copying a link."]])
            }
            do {
                let link = try await client.resolveCopyStreamLink(itemID: id, versionID: version)
                guard PreviewRequest.current(requestID) else { return [:] }
                let copied = await MainActor.run {
                    guard PreviewRequest.current(requestID) else { return false }
                    let item = NSPasteboardItem()
                    guard item.setString(link.absoluteString, forType: .string) else { return false }
                    _ = item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
                    NSPasteboard.general.clearContents()
                    return NSPasteboard.general.writeObjects([item])
                }
                guard PreviewRequest.current(requestID) else { return [:] }
                return update(["status": ["text": copied
                    ? "Stream link copied · Keep private."
                    : "Copy Link: clipboard write failed."]])
            } catch {
                guard PreviewRequest.current(requestID) else { return [:] }
                let reason: String
                if let safe = error as? AIOClientError { reason = safe.description }
                else if let network = error as? URLError, network.code == .timedOut { reason = "Request timed out." }
                else { reason = "Network or response error." }
                return update(["status": ["text": "Copy Link: \(reason) Refresh or retry."]])
            }
        }
        if command == "copy-source-filename" {
            guard (4...5).contains(a.count), a[0] == "source", a[1] != "1", a[2] != "1" else { return [:] }
            guard let filename = PreviewPresentation.safeSourceFilename(a[3]) else {
                return update(["status": ["text": "Filename not reported by provider."]])
            }
            let copied = await MainActor.run {
                NSPasteboard.general.clearContents()
                return NSPasteboard.general.setString(filename, forType: .string)
            }
            return update(["status": ["text": copied ? "Original filename copied." : "Could not copy filename."]])
        }
        if command == "info-selection" {
            guard a.count == 4, ["info", "person-profile"].contains(a[0]),
                  a[1].hasPrefix("info-"), !a[2].isEmpty else { return [:] }
            return ["variables": ["infoFieldSelected": a[1], "infoReadLabel": a[2], "infoReadValue": a[3], "focusZone": "infoRows"],
                    "update": ["relayout": false, "ids": ["infoReaderHeading": ["text": a[2]], "infoReader": ["text": a[3]],
                        "castRows": ["select": ""], "crewRows": ["select": ""], "profilePortrait": ["select": ""]]]]
        }
        if command == "info-focus" {
            if a.count == 1 { a = a[0].components(separatedBy: "|") }
            guard a.count == 9, ["info", "person-profile"].contains(a[0]) else { return [:] }
            let zones = PreviewPresentation.infoZones(view: a[0], cast: a[3], crew: a[4], field: a[5])
            let origin = a[1], direction = a[2]
            let field = a[8].hasPrefix("info-") ? a[8] : a[5]
            if origin == "infoRows", ["up", "down"].contains(direction),
               let index = Int(a[6].dropFirst(5)), a[6].hasPrefix("info-"),
               let last = Int(a[7].dropFirst(5)), a[7].hasPrefix("info-") {
                if direction == "down" && index < last || direction == "up" && index > 0 {
                    return ["update": ["relayout": false, "ids": ["infoRows": ["select": "info-\(index + (direction == "up" ? -1 : 1))"]]]]
                }
                if direction == "down" {
                    return ["variables": ["focusZone": "back", "navFooterReturn": "infoRows"],
                            "update": ["relayout": false, "ids": ["back": ["focus": true]]]]
                }
            }
            let target: String
            if direction == "cycle" {
                target = PreviewPresentation.infoTabCycle(zones, from: origin)
            } else if direction == "home" {
                target = "search"
            } else {
                target = PreviewPresentation.infoNextZone(zones, from: origin,
                    backwards: ["up", "previous"].contains(direction), wrap: direction == "previous")
            }
            if direction == "down", target == origin {
                return ["variables": ["focusZone": "back", "navFooterReturn": origin],
                        "update": ["relayout": false, "ids": ["back": ["focus": true]]]]
            }
            return infoFocusUpdate(target: target, cast: a[3], crew: a[4], field: field)
        }
        if command == "detail-arrow" {
            guard a.count == 4, let target = PreviewPresentation.detailActionNeighbor(view: a[0], current: a[1],
                direction: a[2], playable: ["Movie", "Episode"].contains(a[3])) else { return [:] }
            var variables: UI = ["focusZone": target]
            if target == "back" { variables["navFooterReturn"] = a[1] }
            return ["variables": variables, "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "window-tab" {
            guard a.count == 1 else { return [:] }
            let parts = a[0].components(separatedBy: "|")
            guard parts.count == 9 else { return [:] }
            let field = parts[8].hasPrefix("info-") ? parts[8] : parts[7]
            let target = PreviewPresentation.windowTabTarget(view: parts[0], current: parts[1], content: parts[2],
                loading: parts[3] == "1", help: parts[4] == "1", cast: parts[5], crew: parts[6], field: parts[7])
            if ["info", "person-profile"].contains(parts[0]), parts[3] != "1", parts[4] != "1" {
                return infoFocusUpdate(target: target, cast: parts[5], crew: parts[6], field: field)
            }
            return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "similar-focus" {
            guard a.count == 6, let target = PreviewPresentation.similarFocus(view: a[0], mode: a[1],
                direction: a[2], hasRows: a[3] == "1", loading: a[4] == "1", help: a[5] == "1") else {
                similarTrace("refresh arrow rejected"); return [:]
            }
            similarTrace(target == "search" ? "refresh arrow to search" : (target == "posters" ? "refresh arrow to posters" : "refresh arrow stays"))
            return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "collection-up" {
            guard a.count == 7, let target = PreviewPresentation.collectionUpTarget(view: a[0], mode: a[1],
                collection: a[2], selected: a[3], topUIDs: a[4], loading: a[5] == "1", help: a[6] == "1") else { return [:] }
            let variables: UI = ["focusZone": target, "clickArm": "", "clickBefore": ""]
            if target != a[2] {
                // Preserve selection when leaving the collection.
                return ["variables": variables, "update": ["relayout": false, "ids": [target: ["focus": true]]]]
            }
            return ["variables": variables, "functions": ["ids": [target: "selectup"]]]
        }
        if command == "collection-bottom" {
            guard a.count == 9, let target = PreviewPresentation.collectionBottomTarget(view: a[0],
                collection: a[1], selected: a[2], bottomUIDs: a[3], loading: a[4] == "1", help: a[5] == "1",
                seasonsEnabled: a[6] != "1", previous: a[7] == "1", next: a[8] == "1") else { return [:] }
            var variables: UI = ["focusZone": target, "clickArm": "", "clickBefore": ""]
            if target == a[1] { return ["variables": variables, "functions": ["ids": [target: "selectdown"]]] }
            if target == "back" { variables["navFooterReturn"] = a[1] }
            return ["variables": variables, "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "secondary-nav" {
            guard a.count == 11, let blocked = PreviewPresentation.secondaryBlocked(a[7]),
                  let target = PreviewPresentation.secondaryTarget(view: a[0], mode: a[1], origin: a[2],
                    direction: a[3], content: a[4], blocked: blocked, previous: a[8] == "1", next: a[9] == "1",
                    loading: a[5] == "1", help: a[6] == "1", footerReturn: a[10]) else { return [:] }
            var variables: UI = ["focusZone": target, "clickArm": "", "clickBefore": ""]
            if target == "back", a[3] == "down", !["back", "previousPage", "nextPage", "shortcutHelp"].contains(a[2]) {
                variables["navFooterReturn"] = a[2]
            } else if a[2] == "footer" { variables["navFooterReturn"] = "" }
            return ["variables": variables, "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "collection-down" {
            guard a.count == 7, let target = PreviewPresentation.collectionDownTarget(view: a[0],
                collection: a[1], hasRows: !a[2].isEmpty, loading: a[3] == "1", help: a[4] == "1", mode: a[6]) else { return [:] }
            var variables: UI = ["focusZone": target, "clickArm": "", "clickBefore": ""]
            if target == "back" { variables["navFooterReturn"] = a[5] }
            return ["variables": variables, "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "search-focus" {
            guard a.count == 4 else { return [:] }
            let target = PreviewPresentation.searchFocusTarget(view: a[0], mode: a[1], loading: a[2] == "1", help: a[3] == "1")
            return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "search-down" {
            guard [2, 3].contains(a.count) else { similarTrace("search arrow rejected: argument count"); return [:] }
            let parts = a[1].components(separatedBy: "|")
            if parts.count == 8, a.count == 3,
               let target = PreviewPresentation.similarSearchDown(view: parts[0], mode: a[2], loading: parts[2] == "1", help: parts[3] == "1") {
                similarTrace("search arrow to refresh")
                return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
            }
            if parts.count == 8, parts[2] != "1", parts[3] != "1",
               let target = PreviewPresentation.detailActionNeighbor(view: parts[0], current: "search",
                   direction: "down", playable: ["Movie", "Episode"].contains(a[0])) {
                similarTrace("search arrow to title action")
                return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
            }
            if parts.count == 8, parts[2] != "1", parts[3] != "1",
               let target = PreviewPresentation.collectionHeaderFromSearch(view: parts[0]) {
                return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
            }
            if parts.count == 8, ["grid", "list"].contains(parts[0]), parts[1] == "search",
               parts[2] != "1", parts[3] != "1" {
                return ["variables": ["focusZone": "back", "navFooterReturn": "search"],
                        "update": ["relayout": false, "ids": ["back": ["focus": true]]]]
            }
            return try await handle(["focus-zone", a[1]], requestID: requestID)
        }
        if command == "focus-zone" {
            if a.count == 1 { a = a[0].components(separatedBy: "|") }
            guard [4, 8].contains(a.count) else { return [:] }
            let target = a[2] == "1" ? "sourceCancel" : (a[3] == "1" ? "shortcutDone" : PreviewPresentation.contentFocusTarget(view: a[0], preferred: a[1]))
            if a.count == 8, ["info", "person-profile"].contains(a[0]), a[2] != "1", a[3] != "1" {
                let zones = PreviewPresentation.infoZones(view: a[0], cast: a[4], crew: a[5], field: a[6])
                return infoFocusUpdate(target: PreviewPresentation.infoTabCycle(zones, from: "search"), cast: a[4], crew: a[5],
                                       field: a[7].hasPrefix("info-") ? a[7] : a[6])
            }
            return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        if command == "help-toggle" {
            guard a.count == 11, a[6] != "1", let blocked = PreviewPresentation.secondaryBlocked(a[8]) else { return [:] }
            let show = a[0] == "toggle" && a[2] != "1"
            if !show && a[2] != "1" { return [:] }
            let target = show ? "shortcutDone" : PreviewPresentation.secondaryRestoration(view: a[1], mode: a[7],
                previousFocus: a[4], content: a[5], blocked: blocked, previous: a[9] == "1", next: a[10] == "1")
            let variables: UI = ["helpOpen": show ? "1" : "0", "focusZone": target,
                                 "helpOriginFocus": show ? a[3] : ""]
            let ids: UI = ["shortcutOverlay": ["hidden": !show], target: ["focus": true]]
            return ["variables": variables, "update": ["relayout": true, "ids": ids]]
        }
        if command == "focus-filter" {
            guard a.count == 1 || ([3, 4].contains(a.count) && a[1] != "1" && a[2] != "1") else { return [:] }
            let target = a.first == "catalogPicker" ? "catalogFilter" : (a.first == "source" ? "sourceFilter" :
                PreviewPresentation.searchFocusTarget(view: a.first ?? "", mode: a.count == 4 ? a[3] : ""))
            return ["variables": ["focusZone": target, "helpOpen": "0"], "update": ["relayout": false, "ids": [
                "shortcutOverlay": ["hidden": true], target: ["focus": true]
            ]]]
        }
        if PreviewPresentation.isSourceLoadingBack(args) {
            // The hidden normal scene retains its selection and artwork.
            let result = try await handle(["focus-content", a[0], a.count >= 19 ? a[17] : ""], requestID: requestID)
            var changes = result["update"] as? UI ?? [:]
            var ids = changes["ids"] as? UI ?? [:]
            ids["status"] = ["text": "Source search cancelled."]
            changes["relayout"] = true
            changes["ids"] = ids
            return ["update": changes]
        }
        if command == "focus-content" {
            let target = PreviewPresentation.contentFocusTarget(view: a.first ?? "", preferred: a.count > 1 ? a[1] : "")
            return ["variables": ["focusZone": target], "update": ["relayout": false, "ids": [target: ["focus": true]]]]
        }
        guard let account = try PreviewKeychain.active() else {
            return update(["status": ["text": "No matching session. Configure Workflow, then run aiop-connect in Alfred."]])
        }
        if restoringBack, !["watchlist", "filmography", "similar", "resume", "next", "resume-cached"].contains(command), let key = a.first,
           let cached = await PreviewBrowseCache.restore(account: account, mode: command, key: key, offset: offset, requestID: requestID) {
            return cached
        }
        var client = try account.client(navigationCache: PreviewDetailCache.session(account: account, command: command, arguments: a, requestID: requestID))
        // Only a matching newly opened detail may consume the speculative item.
        // Continue Watching, playback, Sources and scoped Next Up remain live.
        if PreviewPreferences.load().prefetch, let requestID, a.count >= 2,
           command == "hero" || (command == "open" && a[1] == "Series"),
           let id = JellyfinPrefetchPolicy.candidate(id: a[0], kind: a[1]) {
            client.prefetchedItemCache = PreviewPrefetch.cache(account: account, requestID: requestID, writable: false)
            client.prefetchedItemKey = "item-" + id
        }
        switch command {
        case "screen-refresh":
            guard a.count == 31, PreviewPresentation.contextualRefreshCommand(a)?.first == "screen-refresh" else { return [:] }
            // Explicit refresh invalidates decoded metadata, never artwork,
            // account credentials, favorites, or settings. New request ID
            // prevents previous artwork/metadata pulses from updating the view.
            PreviewBrowseCache.clear(includeContinue: false)
            PreviewDetailCache.clear()
            PreviewArtwork.clearWatchSummaries(account: account)
            let page = max(0, min(100_000, Int(a[3]) ?? 0))
            let detailOffset = max(0, min(100_000, Int(a[18]) ?? 0))
            let origin = a[16].isEmpty ? a[15] : a[16]
            switch a[0] {
            case "grid", "list":
                let selected = a[0] == "grid" ? a[4] : a[14]
                if ["resume", "next"].contains(a[1]), let requestID {
                    let result = try await continuePage(offset: page, account: account, client: client,
                        requestID: requestID, reuseSnapshot: false, forceNext: true)
                    return restoreBrowseSelection(result, preferred: selected)
                }
                let result = try await handle(["back", a[1], a[2], String(page)], requestID: requestID)
                return restoreBrowseSelection(result, preferred: selected)
            case "catalogPicker":
                let result = try await catalogPicker(group: a[21], term: a[22], account: account, client: client, requestID: requestID, fresh: true)
                return restoreBrowseSelection(result, preferred: a[23], targets: ["catalogRows"])
            case "season", "movie":
                return try await detail(origin, account: account, client: client, preferredSeasonID: a[19], seasonOffset: a[0] == "season" ? detailOffset : nil, requestID: requestID)
            case "hero":
                return try await heroEpisodes(seriesID: a[15], seasonID: a[17], offset: detailOffset,
                                              account: account, client: client, preferredID: a[20], requestID: requestID)
            case "info", "person-profile":
                let route = a[0] == "info" ? ["hero-info", a[15]] : ["person-profile", a[24], a[26], a[25]]
                var result = try await handle(route, requestID: requestID)
                let zone = a[27]
                let selected = zone == "castRows" ? a[29] : (zone == "crewRows" ? a[30] : a[28])
                let target = ["castRows", "crewRows"].contains(zone) ? zone : "infoRows"
                result = restoreBrowseSelection(result, preferred: selected, targets: [target])
                if var changes = result["update"] as? UI, var ids = changes["ids"] as? UI,
                   let control = ids[target] as? UI, control["select"] as? String == selected,
                   !selected.isEmpty {
                    var vars = result["variables"] as? UI ?? [:]
                    if target == "infoRows",
                       let rows = (control["data"] as? UI)?["src"] as? [UI],
                       let row = rows.first(where: { $0["uid"] as? String == selected }) {
                        let label = row["copyLabel"] as? String ?? "Details"
                        let value = row["copyValue"] as? String ?? ""
                        vars["infoFieldSelected"] = selected
                        vars["infoReadLabel"] = label
                        vars["infoReadValue"] = value
                        var reader = ids["infoReader"] as? UI ?? [:]
                        reader["text"] = value
                        ids["infoReader"] = reader
                        ids["infoReaderHeading"] = ["text": label]
                    }
                    for key in ["castRows", "crewRows", "infoRows", "infoReader", "profilePortrait", "search"] {
                        var control = ids[key] as? UI ?? [:]
                        control["focus"] = key == target
                        ids[key] = control
                    }
                    vars["focusZone"] = target
                    vars["contentFocus"] = target
                    result["variables"] = vars
                    changes["ids"] = ids
                    result["update"] = changes
                }
                return result
            default: return [:]
            }
        case "search":
            var rawTerm = a.first ?? ""
            var scope = a.count > 1 && ["all", "movies", "series"].contains(a[1]) ? a[1] : "all"
            if restoringBack || pagingSearch {
                let parts = rawTerm.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
                if parts.count == 2, ["all", "movies", "series"].contains(String(parts[0])) {
                    scope = String(parts[0])
                    rawTerm = String(parts[1])
                }
            }
            let term = rawTerm.trimmingCharacters(in: .whitespacesAndNewlines)
            let scopeSwitch = a.count > 2 && a[2] == "reuse"
            if term.isEmpty { return try await continuePage(offset: 0, account: account, client: client, requestID: requestID) }
            guard term.count >= 2 else { return update(["status": ["text": "Enter at least two characters to search."]]) }
            let combined = PreviewPreferences.load().combineSearch == true
            let parts = [combined ? "combined" : "separate", term]
            let hash = SHA256.hash(data: (try? JSONSerialization.data(withJSONObject: parts)) ?? Data())
                .map { String(format: "%02x", $0) }.joined()
            let directory = PreviewDetailCache.root().appendingPathComponent("search-v1", isDirectory: true)
                .appendingPathComponent(PreviewDetailCache.directory(account).lastPathComponent, isDirectory: true)
            let store = JellyfinNavigationCache(directory: directory, allowRead: restoringBack || pagingSearch || scopeSwitch, canWrite: {
                guard let requestID else { return false }
                return PreviewRequest.current(requestID)
            })
            let apiStarted = ProcessInfo.processInfo.systemUptime
            let full: JellyfinPage
            var partial = false
            var cacheHit = false
            if let requestID, PreviewRequest.current(requestID), let saved = store.load(hash) {
                full = saved
                cacheHit = true
            } else if combined {
                let found = try await client.search(term, limit: PreviewPresentation.desktopSearchLimit)
                full = PreviewPresentation.searchResults([found])
                store.save(full, key: hash)
            } else {
                // Same independent search requests as Desktop's default mode.
                let searchClient = client
                async let movies = try? searchClient.search(term, limit: PreviewPresentation.desktopSearchLimit, types: "Movie")
                async let shows = try? searchClient.search(term, limit: PreviewPresentation.desktopSearchLimit, types: "Series")
                let (moviePage, showPage) = await (movies, shows)
                guard moviePage != nil || showPage != nil else {
                    let elapsed = ProcessInfo.processInfo.systemUptime - apiStarted
                    let timing = PreviewPreferences.load().timingVisible ? " · API " + PreviewPresentation.latencyLabel(elapsed) : ""
                    return update(["status": ["text": "Search API unavailable. Try again." + timing], "search": ["focus": true]])
                }
                partial = moviePage == nil || showPage == nil
                full = PreviewPresentation.searchResults([moviePage, showPage].compactMap { $0 })
                if !partial { store.save(full, key: hash) }
            }
            if let requestID, !PreviewRequest.current(requestID) { return [:] }
            let apiElapsed = ProcessInfo.processInfo.systemUptime - apiStarted
            let moviesOnly = full.Items.filter { $0.Type == "Movie" }
            let showsOnly = full.Items.filter { $0.Type == "Series" }
            let scoped = scope == "movies" ? moviesOnly : (scope == "series" ? showsOnly : full.Items)
            let scopedPage = JellyfinPage(Items: scoped, TotalRecordCount: scoped.count)
            let maxOffset = max(0, ((scoped.count - 1) / 12) * 12)
            let pageOffset = min(offset, maxOffset)
            let page = PreviewPresentation.searchSlice(scopedPage, offset: pageOffset)
            let movieCount = moviesOnly.count
            let showCount = showsOnly.count
            let heading = "Search · \(movieCount) movies · \(showCount) shows" + (partial ? " · Partial results" : "")
            var result = await render(page, title: heading, account: account, client: client, grid: true, mode: "search",
                                key: scope + "|" + term, offset: pageOffset, pageSize: 12, requestID: requestID)
            if !partial { result["_profileCache"] = cacheHit }
            if var changes = result["update"] as? UI, var ids = changes["ids"] as? UI,
               var status = ids["status"] as? UI, let label = status["text"] as? String {
                let stage = cacheHit ? "Search cache hit" : "Search API"
                let timing = !cacheHit && PreviewPreferences.load().timingVisible
                    ? " " + PreviewPresentation.latencyLabel(apiElapsed) : ""
                status["text"] = label + " · " + stage + timing
                ids["status"] = status
                changes["ids"] = ids
                result["update"] = changes
            }
            return result
        case "watchlist":
            if offset > 0, let cached = await PreviewBrowseCache.restore(account: account, mode: "watchlist", key: "", offset: offset, requestID: requestID) { return cached }
            var pageOffset = offset
            var page = try await client.favoritesDisplayPage(start: pageOffset)
            if let total = page.TotalRecordCount, pageOffset > 0, pageOffset >= total {
                pageOffset = max(0, ((total - 1) / 12) * 12)
                page = try await client.favoritesDisplayPage(start: pageOffset)
            }
            return await render(page, title: "Favorites", account: account, client: client,
                                grid: true, mode: "watchlist", key: "", offset: pageOffset, pageSize: 12, requestID: requestID)
        case "media-state":
            guard a.count == 11, let requestID, PreviewRequest.current(requestID),
                  ["grid", "list", "hero", "movie", "season"].contains(a[1]),
                  let clicked = try? AIOStreamsLink.normalizedID(a[2]) else { return [:] }
            let operation = a[0], view = a[1], kind = a[3]
            let browse = ["grid", "list"].contains(view)
            let mode = a[4], key = a[5], page = a[6], selection = a[10]
            guard ["watched", "unwatched", "dismiss", "favorite-add", "favorite-remove", "favorite-check", "watched-up-to", "watch-check", "series-watched-confirmed", "series-unwatched-confirmed"].contains(operation) else { return [:] }
            // Resolve actual item only after an explicit action. Opening the menu never calls the server.
            let item = try await client.item(itemID: clicked)
            guard item.Type == kind, (try? AIOStreamsLink.normalizedID(item.Id)) == clicked,
                  PreviewRequest.current(requestID) else {
                return update(["status": ["text": "Item changed. Refresh and try again."]])
            }
            func parentSeries() async throws -> String? {
                if kind == "Series" { return clicked }
                guard kind == "Episode", let raw = item.SeriesId,
                      let id = try? AIOStreamsLink.normalizedID(raw), id != clicked else { return nil }
                let series = try await client.item(itemID: id)
                return series.Type == "Series" && (try? AIOStreamsLink.normalizedID(series.Id)) == id ? id : nil
            }
            func statePopup(_ title: String, operation next: String) -> UI {
                var route = ["media-state"] + a
                route[1] = next
                let prepare: UI = ["type": "script", "src": "run", "async": false, "args": ["menu-prepare", requestID] + route]
                let load: UI = ["type": "script", "src": "run", "async": true,
                    "args": ["focused-load", "{var:requestID}", "{var:focusedReady}"] + route]
                return ["popupmenu": ["src": "moreActions", "menu": [["text": title, "action": [prepare, load]]]],
                        "update": ["ids": ["status": ["text": "Choose the explicit watch-state action"]]]]
            }
            var message = ""
            do {
                switch operation {
                case "favorite-add", "favorite-remove", "favorite-check":
                    let target: String
                    if kind == "Episode" {
                        guard let parent = try await parentSeries() else {
                            return update(["status": ["text": "Parent series unavailable. No favorite changed."]])
                        }
                        target = parent
                    } else {
                        guard ["Movie", "Series"].contains(kind) else { return [:] }
                        target = clicked
                    }
                    let current = try await client.favoriteState(itemID: target)
                    guard PreviewRequest.current(requestID) else { return [:] }
                    if operation == "favorite-check" {
                        // Read-only first step; no blind toggle. The explicit
                        // action carries the original clicked UID and selection.
                        var route = ["media-state"] + a
                        route[1] = current ? "favorite-remove" : "favorite-add"
                        let prepare: UI = ["type": "script", "src": "run", "async": false,
                            "args": ["menu-prepare", requestID] + route]
                        let load: UI = ["type": "script", "src": "run", "async": true,
                            "args": ["focused-load", "{var:requestID}", "{var:focusedReady}"] + route]
                        return ["popupmenu": ["src": "moreActions", "menu": [
                            ["text": current ? "Remove from Favorites" : "Add to Favorites", "action": [prepare, load]]]],
                            "update": ["ids": ["status": ["text": "Favorite state verified · Choose an action"]]]]
                    }
                    let desired = operation == "favorite-add"
                    if current != desired { _ = try await client.setFavorite(itemID: target, favorite: desired) }
                    message = desired ? "Added to Favorites" : "Removed from Favorites"
                case "watched-up-to":
                    guard view == "hero", kind == "Episode", !PreviewPresentation.isUnaired(item),
                          let parent = try? AIOStreamsLink.normalizedID(item.SeriesId ?? ""),
                          parent == (try? AIOStreamsLink.normalizedID(a[7])),
                          PreviewRequest.current(requestID) else { return [:] }
                    try await client.markWatchedUpTo(itemID: clicked)
                    message = "Marked watched until here"
                case "watch-check":
                    guard ["Movie", "Series"].contains(kind),
                          let played = item.UserData?.Played, PreviewRequest.current(requestID) else {
                        return update(["status": ["text": "Watch state unavailable. Refresh to try again."]])
                    }
                    if kind == "Series" {
                        guard PreviewPresentation.allowsSeriesWatchMutation(view: view, kind: kind) else { return [:] }
                        return statePopup(played ? "Confirm: mark all series episodes unwatched" : "Confirm: mark all series episodes watched (including specials / unaired)",
                                          operation: played ? "series-unwatched-confirmed" : "series-watched-confirmed")
                    }
                    return statePopup(played ? "Mark Unwatched" : "Mark Watched", operation: played ? "unwatched" : "watched")
                case "watched", "unwatched":
                    if kind == "Series" {
                        guard PreviewPresentation.allowsSeriesWatchMutation(view: view, kind: kind) else { return [:] }
                        return statePopup(operation == "watched" ? "Confirm: mark all series episodes watched (including specials / unaired)" : "Confirm: mark all series episodes unwatched",
                                          operation: operation == "watched" ? "series-watched-confirmed" : "series-unwatched-confirmed")
                    }
                    guard ["Movie", "Episode"].contains(kind), !PreviewPresentation.isUnaired(item),
                          PreviewRequest.current(requestID) else { return [:] }
                    _ = try await client.setPlayed(itemID: clicked, played: operation == "watched")
                    message = operation == "watched" ? "Marked watched" : "Marked unwatched"
                case "series-watched-confirmed", "series-unwatched-confirmed":
                    // A bulk action must carry an actual Series ID from a title context.
                    // Old Episode-derived routes are rejected even if a menu was cached.
                    guard PreviewPresentation.allowsSeriesWatchMutation(view: view, kind: kind),
                          PreviewRequest.current(requestID) else { return [:] }
                    let desired = operation == "series-watched-confirmed"
                    _ = try await client.setPlayed(itemID: clicked, played: desired)
                    message = desired ? "Series marked watched" : "Series marked unwatched"
                case "dismiss":
                    guard browse, ["resume", "next"].contains(mode), ["Movie", "Episode", "Series"].contains(kind),
                          PreviewRequest.current(requestID) else { return [:] }
                    if kind == "Movie" {
                        let cleared = try await client.clearResume(itemID: clicked)
                        // Do not rewrite watched history to simulate removal.
                        if item.UserData?.Played == true && cleared.Played != true {
                            message = "Resume cleared · Watched state not confirmed"
                        } else {
                            message = "Resume cleared · Continue Watching refreshed"
                        }
                    } else {
                        // Preflight support and resolve the exact parent before changing anything.
                        guard let parent = try await parentSeries(), try await client.supportsSeriesDrop(),
                              PreviewRequest.current(requestID) else {
                            return update(["status": ["text": "Series removal unavailable on this server. No change made."]])
                        }
                        var cleared = false
                        if kind == "Episode" {
                            // Clear only this episode's actual resume point. Never mark unwatched.
                            guard let position = item.UserData?.PlaybackPositionTicks else {
                                return update(["status": ["text": "Resume state unavailable. No change made."]])
                            }
                            if position > 0 {
                                _ = try await client.clearResume(itemID: clicked)
                                cleared = true
                            }
                        }
                        // Drop after clearing: a resume write could otherwise supersede the drop.
                        guard PreviewRequest.current(requestID) else {
                            PreviewBrowseCache.clear(preserveContinue: true)
                            PreviewDetailCache.clear()
                            PreviewPrefetch.clear()
                            return [:]
                        }
                        do {
                            try await client.dropSeries(itemID: parent)
                            message = "Series removal accepted · Continue Watching refreshed"
                        } catch {
                            PreviewBrowseCache.clear(preserveContinue: true)
                            PreviewDetailCache.clear()
                            PreviewPrefetch.clear()
                            PreviewArtwork.clearWatchSummaries(account: account)
                            return update(["status": ["text": cleared
                                ? "Resume cleared; series removal not confirmed. Refresh to check."
                                : "Series removal not confirmed. Refresh to check."]])
                        }
                    }
                default: return [:]
                }
            } catch {
                PreviewBrowseCache.clear(preserveContinue: true)
                PreviewDetailCache.clear()
                PreviewPrefetch.clear()
                PreviewArtwork.clearWatchSummaries(account: account)
                return update(["status": ["text": "Watch-state update not confirmed. Refresh to check."]])
            }
            PreviewBrowseCache.clear(preserveContinue: true)
            PreviewDetailCache.clear()
            PreviewPrefetch.clear()
            // Favorite changes cannot change episode watch counts. Retain the
            // verified summary cache; actual watch mutations still invalidate it.
            if !["favorite-add", "favorite-remove"].contains(operation) {
                PreviewArtwork.clearWatchSummaries(account: account)
            }
            guard PreviewRequest.current(requestID) else { return [:] }
            do {
                var refreshed: UI
                if browse {
                    refreshed = try await handle(["back", mode, key, page], requestID: requestID)
                    refreshed = restoreBrowseSelection(refreshed, preferred: selection)
                } else if view == "hero" {
                    guard let series = try? AIOStreamsLink.normalizedID(a[7]) else { return update(["status": ["text": message]]) }
                    refreshed = try await heroEpisodes(seriesID: series, seasonID: a[8],
                        offset: max(0, Int(a[9]) ?? 0), account: account, client: client, preferredID: selection, requestID: requestID)
                } else {
                    refreshed = try await detail(clicked, account: account, client: client, preferredSeasonID: view == "season" ? a[8] : "", seasonOffset: view == "season" ? Int(a[9]) : nil, requestID: requestID)
                }
                guard PreviewRequest.current(requestID) else { return [:] }
                var changes = refreshed["update"] as? UI ?? [:]
                var ids = changes["ids"] as? UI ?? [:]
                ids["status"] = ["text": message]
                changes["ids"] = ids
                refreshed["update"] = changes
                return refreshed
            } catch { return update(["status": ["text": message + " · Reopen to refresh display."]]) }
        case "watch-toggle":
            guard [12, 13].contains(a.count), a[10] != "1", a[11] != "1",
                  let id = PreviewPresentation.watchlistTarget(view: a[0], poster: Array(a[1...2]),
                      list: Array(a[3...4]), detail: Array(a[5...6])),
                  let requestID, PreviewRequest.current(requestID) else { return [:] }
            // Read the current server flag, not a cached poster. Only one
            // explicit mutation, with no retry if the response is ambiguous.
            let current = try await client.favoriteState(itemID: id)
            guard PreviewRequest.current(requestID) else { return [:] }
            do {
                _ = try await client.setFavorite(itemID: id, favorite: !current)
            } catch {
                PreviewBrowseCache.clear(preserveContinue: true)
                PreviewDetailCache.clear()
                PreviewPrefetch.clear()
                return update(["status": ["text": "Favorite update not confirmed. Reopen Favorites to check."]])
            }
            PreviewBrowseCache.clear(preserveContinue: true)
            PreviewDetailCache.clear()
            PreviewPrefetch.clear()
            guard PreviewRequest.current(requestID) else { return [:] }
            let message = current ? "Removed from Favorites" : "Added to Favorites"
            if ["grid", "list"].contains(a[0]) {
                do {
                    var refreshed = try await handle(["back", a[7], a[8], a[9]], requestID: requestID)
                    refreshed = restoreBrowseSelection(refreshed, preferred: a.count == 13 ? a[12] : id)
                    var changes = refreshed["update"] as? UI ?? [:]
                    var ids = changes["ids"] as? UI ?? [:]
                    ids["status"] = ["text": message]
                    changes["ids"] = ids
                    refreshed["update"] = changes
                    return refreshed
                } catch { return update(["status": ["text": message + " · Reopen to refresh display."]]) }
            }
            return ["variables": ["heroMenuFavorite": current ? "0" : "1"], "update": ["ids": ["status": ["text": message], "heroFavorite": titleFavoriteControl(!current)]]]
        case "resume", "next", "resume-cached":
            return try await continuePage(offset: offset, account: account, client: client, requestID: requestID,
                                          reuseSnapshot: pagingSearch || restoringBack || command == "resume-cached",
                                          opening: !pagingSearch && (command == "resume-cached" || restoringBack))
        case "catalog":
            guard let key = a.first else { return [:] }
            let parts = key.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            guard let first = parts.first else { return [:] }
            let id = String(first)
            let name = parts.count == 2 ? String(parts[1]) : (a.count > 1 ? a[1] : "Catalog")
            return await render(try await client.catalog(viewID: id, start: offset, limit: 12), title: name, account: account, client: client, grid: true, mode: "catalog", key: id + "|" + name, offset: offset, pageSize: 12, requestID: requestID)
        case "catalogs":
            return try await catalogPicker(group: a.count > 1 ? a[1] : "all", term: a.first ?? "", account: account, client: client, requestID: requestID, fresh: true)
        case "catalog-filter":
            return try await catalogPicker(group: a.first ?? "all", term: a.count > 1 ? a[1] : "", account: account, client: client, requestID: requestID)
        case "catalog-state":
            guard a.count == 6, a[0] == "catalogPicker", ["0", "1"].contains(a[4]),
                  let requestID, PreviewRequest.current(requestID) else { return [:] }
            let result = try await catalogPicker(group: a[2], term: a[3], account: account, client: client, requestID: requestID, toggleID: a[1], desiredPin: a[4] == "1")
            return restoreBrowseSelection(result, preferred: a[5], targets: ["catalogRows"])
        case "catalog-favorite":
            guard [6, 7].contains(a.count), a[0] == "catalogPicker", !a[1].isEmpty, a[4] != "1", a[5] != "1" else { return [:] }
            let result = try await catalogPicker(group: a[2], term: a[3], account: account, client: client, requestID: requestID, toggleID: a[1])
            return restoreBrowseSelection(result, preferred: a.count == 7 ? a[6] : a[1], targets: ["catalogRows"])
        case "hero":
            guard a.count >= 2, ["Movie", "Series", "Episode"].contains(a[1]) else {
                return update(["status": ["text": "Choose a movie, series or episode first."]])
            }
            return try await detail(a[0], account: account, client: client, requestID: requestID)
        case "person-open":
            guard a.count == 8, a[0] == "info",
                  let person = try? AIOStreamsLink.normalizedID(a[1]),
                  let title = try? AIOStreamsLink.normalizedID(a[3]) else {
                return update(["status": ["text": "Filmography unavailable for this cast credit."]])
            }
            let origin = (try? AIOStreamsLink.normalizedID(a[4])) ?? title
            let depth = PreviewPresentation.discoveryDepth(mode: a[5], key: a[6]) + 1
            guard depth <= 6 else { return update(["status": ["text": "Discovery depth limit reached. Use Back."]]) }
            let context = PreviewPresentation.FilmographyContext(personID: person, name: String(a[2].prefix(256)),
                originTitle: title, originItem: origin, parentMode: a[5], parentKey: a[6],
                parentOffset: max(0, min(100_000, Int(a[7]) ?? 0)), filter: "all", depth: depth)
            guard let key = context.encoded(), PreviewPresentation.FilmographyContext.decode(key) != nil else {
                return update(["status": ["text": "Filmography navigation unavailable."]])
            }
            return try await handle(["person-profile", key, "", "0"], requestID: requestID)

        case "similar-open":
            guard a.count == 12, ["season", "movie"].contains(a[0]), ["Movie", "Series"].contains(a[2]),
                  a[9] != "1", a[10] != "1", let title = try? AIOStreamsLink.normalizedID(a[1]) else { return [:] }
            let origin = (try? AIOStreamsLink.normalizedID(a[3])) ?? title
            let depth = PreviewPresentation.discoveryDepth(mode: a[6], key: a[7]) + 1
            guard depth <= 6 else { return update(["status": ["text": "Discovery depth limit reached. Use Back."]]) }
            let context = PreviewPresentation.SimilarContext(snapshot: UUID().uuidString, originTitle: title, originItem: origin,
                season: a[0] == "season" ? ((try? AIOStreamsLink.normalizedID(a[4])) ?? "") : "",
                seasonOffset: max(0, min(100_000, Int(a[5]) ?? 0)),
                parentMode: a[6], parentKey: a[7], parentOffset: max(0, min(100_000, Int(a[8]) ?? 0)), depth: depth,
                originName: PreviewPresentation.sourceText(a[11]))
            guard let key = context.encoded(), PreviewPresentation.SimilarContext.decode(key) != nil else {
                return update(["status": ["text": "Recommendation navigation unavailable."]])
            }
            do {
                let page = try await client.similarTitles(itemID: title)
                guard requestID.map(PreviewRequest.current) ?? false else { return [:] }
                try PreviewSimilarSnapshot.save(page.Items, account: account, snapshot: context.snapshot, requestID: requestID)
                return await renderSimilar(page.Items, key: key, offset: 0, account: account, client: client, requestID: requestID)
            } catch {
                guard requestID.map(PreviewRequest.current) ?? false else { return [:] }
                return await renderSimilar([], key: key, offset: 0, account: account, client: client, requestID: requestID,
                    message: "Recommendations unavailable · Refresh to retry")
            }

        case "similar-refresh":
            guard a.count == 7, a[0] == "grid", a[1] == "similar", a[5] != "1", a[6] != "1",
                  let context = PreviewPresentation.SimilarContext.decode(a[2]) else {
                similarTrace("refresh handler rejected")
                return update(["status": ["text": "Refresh unavailable · Reopen More Like This"]])
            }
            similarTrace("refresh handler entered")
            PreviewArtwork.clearWatchSummaries(account: account)
            let key = a[2], previous = max(0, min(48, Int(a[3]) ?? 0)), selected = a[4]
            let existing = PreviewSimilarSnapshot.load(account, context.snapshot)
            do {
                similarTrace("refresh API start")
                let page = try await client.similarTitles(itemID: context.originTitle)
                similarTrace("refresh API returned")
                guard requestID.map(PreviewRequest.current) ?? false else { similarTrace("refresh API superseded"); return [:] }
                try PreviewSimilarSnapshot.save(page.Items, account: account, snapshot: context.snapshot, requestID: requestID)
                let start = PreviewPresentation.similarRefreshOffset(page.Items, previousOffset: previous, selected: selected)
                similarTrace("refresh render start")
                let result = await renderSimilar(page.Items, key: key, offset: start, account: account, client: client,
                    requestID: requestID, preferred: selected)
                similarTrace("refresh render returned")
                return result
            } catch {
                similarTrace("refresh failed")
                guard requestID.map(PreviewRequest.current) ?? false else { return [:] }
                let retained = existing ?? []
                let start = PreviewPresentation.similarRefreshOffset(retained, previousOffset: previous, selected: selected)
                return await renderSimilar(retained, key: key, offset: start, account: account, client: client,
                    requestID: requestID, preferred: selected, message: existing == nil
                        ? "Recommendations unavailable · Refresh to retry"
                        : "Refresh failed · Previous recommendations retained")
            }

        case "similar":
            guard let key = a.first, let context = PreviewPresentation.SimilarContext.decode(key) else { return [:] }
            guard let items = PreviewSimilarSnapshot.load(account, context.snapshot) else {
                return await renderSimilar([], key: key, offset: 0, account: account, client: client, requestID: requestID,
                    message: "Recommendations expired · Refresh to reload")
            }
            return await renderSimilar(items, key: key, offset: offset, account: account, client: client, requestID: requestID)

        case "filmography":
            guard let key = a.first, let context = PreviewPresentation.FilmographyContext.decode(key) else { return [:] }
            let page = try await client.filmography(personID: context.personID, types: context.types, start: offset)
            guard requestID.map(PreviewRequest.current) ?? true else { return [:] }
            let visible = JellyfinPage(Items: page.Items.filter { ["Movie", "Series"].contains($0.Type ?? "") },
                                       TotalRecordCount: page.TotalRecordCount)
            var result = await render(visible, title: context.name + " · Filmography", account: account,
                client: client, grid: true, mode: "filmography", key: key, offset: offset, pageSize: 12, requestID: requestID)
            if var changes = result["update"] as? UI, var ids = changes["ids"] as? UI {
                let total = page.TotalRecordCount.map { " of \($0) credits" } ?? ""
                ids["status"] = ["text": "\(visible.Items.count) resolved · Credit offset \(offset)\(total)"]
                if visible.Items.isEmpty {
                    var posters = ids["posters"] as? UI ?? [:]
                    posters["placeholder"] = "No resolved titles on this page. Try another page or filter."
                    ids["posters"] = posters
                }
                changes["ids"] = ids
                result["update"] = changes
            }
            return result

        case "profile-filmography":
            guard a.count >= 3, a[0] == "person-profile", PreviewPresentation.FilmographyContext.decode(a[1]) != nil else { return [:] }
            let result = try await handle(["back", "filmography", a[1], a[2]], requestID: requestID)
            return restoreBrowseSelection(result, preferred: a.count > 3 ? a[3] : "")
        case "person-profile":
            guard [2, 3].contains(a.count), let context = PreviewPresentation.FilmographyContext.decode(a[0]) else { return [:] }
            // Missing person metadata must not block discovery. Keep the profile
            // entry screen and its Filmography button available.
            let item = try? await client.person(itemID: context.personID)
            guard requestID.map(PreviewRequest.current) ?? true else { return [:] }
            let name = item?.Name ?? context.name
            let fields = item.map(PreviewPresentation.personFields) ?? []
            let portrait = JellyfinPerson(Name: name, Role: nil, Type: "Actor", Id: context.personID, PrimaryImageTag: item?.ImageTags?["Primary"])
            let images = await PreviewArtwork(client: client, account: account).portraits(for: [portrait])
            var (vars, ids) = infoReaderState(fields, cast: [], crew: [], view: "person-profile")
            vars["personProfileReturn"] = a[0]
            vars["personProfileSelection"] = a[1]
            vars["personProfileOffset"] = a.count == 3 ? a[2] : "0"
            vars["infoCopyAll"] = PreviewPresentation.infoCopyText(title: name, fields: fields)
            let path = images[context.personID]
            var portraitRow: UI = ["uid": "profile", "profilePhoto.hidden": path == nil, "profilePlaceholder.hidden": path != nil]
            if let path { portraitRow["profilePhoto.image"] = ["type": "file", "src": path] }
            let facts = fields.filter { ["Born", "Died", "Birthplace"].contains($0.0) }.map { "\($0.0): \($0.1)" }.joined(separator: " · ")
            portraitRow["profileName.text"] = name
            portraitRow["profileFacts.text"] = facts.isEmpty ? "Person profile" : facts
            ids["profilePortrait"] = ["data": ["type": "basic", "src": [portraitRow]], "select": "profile", "focus": true]
            ids.merge([
                "heading": ["text": name + " · Profile"], "postersZone": ["hidden": true],
                "resultsZone": ["hidden": true], "hero": ["hidden": true], "episodePanel": ["hidden": true],
                "catalogPanel": ["hidden": true], "infoPanel": ["hidden": false],
                "windowBackdrop": ["hidden": true], "windowBackdropWash": ["hidden": true],
                "infoCreditHeader": ["hidden": true], "castSection": ["hidden": true], "crewSection": ["hidden": true], "profileHeader": ["hidden": false],
                "infoPeopleHeader": ["hidden": false, "constraints": ["region": "top", "size": ["height": 74], "insets": ["bottom": 5]]],
                "details": ["hidden": true], "desktop": ["hidden": true], "sources": ["hidden": true],
                "status": ["text": item == nil ? "Profile metadata unavailable · ⌥4 Filmography" : "Profile metadata from AIOStreams · ⌥4 Filmography"]
            ]) { _, new in new }
            return ["variables": vars, "update": ["relayout": true, "ids": ids]]

        case "navigate-back":
            if a.count >= 5, ["grid", "list"].contains(a[0]), a[2] == "similar",
               let context = PreviewPresentation.SimilarContext.decode(a[3]) {
                var result = try await detail(context.originItem, account: account, client: client,
                    preferredSeasonID: context.season, seasonOffset: context.seasonOffset, requestID: requestID)
                var vars = result["variables"] as? UI ?? [:]
                vars["browseMode"] = context.parentMode
                vars["browseKey"] = context.parentKey
                vars["browseOffset"] = String(context.parentOffset)
                vars["focusZone"] = "heroSimilar"
                result["variables"] = vars
                return result
            }
            if a.count >= 5, ["grid", "list"].contains(a[0]), a[2] == "filmography",
               PreviewPresentation.FilmographyContext.decode(a[3]) != nil {
                return try await handle(["person-profile", a[3], "", a[4]], requestID: requestID)
            }
            if a.count >= 20, a[0] == "person-profile",
               let context = PreviewPresentation.FilmographyContext.decode(a[19]) {
                var result = try await handle(["hero-info", context.originTitle], requestID: requestID)
                var vars = result["variables"] as? UI ?? [:]
                vars["browseMode"] = context.parentMode
                vars["browseKey"] = context.parentKey
                vars["browseOffset"] = String(context.parentOffset)
                vars["heroID"] = context.originTitle
                vars["heroOriginID"] = context.originItem
                vars["focusZone"] = "castRows"
                result["variables"] = vars
                if var changes = result["update"] as? UI, var ids = changes["ids"] as? UI {
                    let creditZone = ["castRows", "crewRows"].first { zone in
                        let rows = ((ids[zone] as? UI)?["data"] as? UI)?["src"] as? [UI] ?? []
                        return rows.contains { $0["uid"] as? String == context.personID }
                    }
                    if let creditZone {
                        for zone in ["castRows", "crewRows", "infoRows", "infoReader", "search"] {
                            var control = ids[zone] as? UI ?? [:]
                            control["focus"] = zone == creditZone
                            if ["castRows", "crewRows", "infoRows"].contains(zone) {
                                control["select"] = zone == creditZone ? context.personID : ""
                            }
                            ids[zone] = control
                        }
                        vars["focusZone"] = creditZone
                    } else { vars["focusZone"] = vars["infoFieldFirst"] as? String == "" ? "search" : "infoRows" }
                    result["variables"] = vars
                    changes["ids"] = ids
                    result["update"] = changes
                }
                return result
            }
            if a.count >= 17, a[0] == "settings" {
                let originView = a[12], selected = a[13]
                switch originView {
                case "catalogPicker":
                    let result = try await catalogPicker(group: a[6], term: a[7], account: account, client: client, requestID: requestID)
                    return restoreBrowseSelection(result, preferred: selected, targets: ["catalogRows"])
                case "season", "movie":
                    return try await detail(a[5].isEmpty ? a[1] : a[5], account: account, client: client,
                                            preferredSeasonID: selected, requestID: requestID)
                case "hero":
                    return try await heroEpisodes(seriesID: a[1], seasonID: a[8], offset: max(0, min(100_000, Int(a[9]) ?? 0)),
                                                  account: account, client: client, preferredID: selected, requestID: requestID)
                case "info":
                    return try await handle(["hero-info", a[1]], requestID: requestID)
                case "source":
                    let result = try await handle(["sources", a[11], a[14], a[15], "", a[10], a[16]], requestID: requestID)
                    return restoreBrowseSelection(result, preferred: selected, targets: ["sourceRows"])
                default:
                    let result = try await handle(["back", a[2], a[3], a[4]], requestID: requestID)
                    return restoreBrowseSelection(result, preferred: selected)
                }
            }
            if a.count >= 12, a[0] == "source", ["season", "movie"].contains(a[10]) {
                return try await detail(a[5].isEmpty ? a[1] : a[5], account: account, client: client, requestID: requestID)
            }
            if a.count >= 12, a[0] == "source", a[10] == "episode" {
                return try await heroEpisodes(seriesID: a[1], seasonID: a[8], offset: max(0, min(100_000, Int(a[9]) ?? 0)),
                                              account: account, client: client, preferredID: a[11], requestID: requestID)
            }
            // A provider with no season objects falls directly into the episode
            // browser; Back must leave it rather than reopen the same fallback.
            if a.count >= 10, a[0] == "hero", !a[8].isEmpty {
                return try await detail(a[5].isEmpty ? a[1] : a[5], account: account, client: client, preferredSeasonID: a[8], requestID: requestID)
            }
            if a.count >= 8, a[0] == "info" {
                return try await detail(a[5].isEmpty ? a[1] : a[5], account: account, client: client, requestID: requestID)
            }
            if a.count >= 8, a[0] == "catalogPicker" {
                return try await continuePage(offset: 0, account: account, client: client, requestID: requestID)
            }
            if a.count >= 8, a[2] == "catalog", ["grid", "list"].contains(a[0]) {
                let result = try await catalogPicker(group: a[6], term: a[7], account: account, client: client, requestID: requestID)
                let catalogID = a[3].components(separatedBy: "|").first ?? ""
                return restoreBrowseSelection(result, preferred: catalogID, targets: ["catalogRows"])
            }
            if a.count >= 5 {
                let result = try await handle(["back", a[2], a[3], a[4]], requestID: requestID)
                // Restore only if the exact original UID remains on the page.
                // A series playback target is not the browse item's identity.
                let sourceSeries = a.count >= 12 ? a[10].components(separatedBy: "|series:") : []
                let origin = a[0] == "source" && a.count >= 12
                    ? (sourceSeries.count == 2 ? sourceSeries[1] : a[11])
                    : (["hero", "season", "movie", "info"].contains(a[0]) && a.count >= 6 ? a[5] : "")
                return restoreBrowseSelection(result, preferred: origin)
            }
            return [:]

        case "hero-info":
            guard let id = a.first else { return [:] }
            let item = try await client.item(itemID: id)
            let people = PreviewPresentation.cast(item)
            let crew = PreviewPresentation.crew(item)
            let portraits = await PreviewArtwork(client: client, account: account).portraits(for: people + crew)
            let castRows = creditRows(people, portraits: portraits, prefix: "cast")
            let crewRows = creditRows(crew, portraits: portraits, prefix: "crew")
            // Synopsis first, so the reader shows useful text immediately.
            let originalFields = PreviewPresentation.extraInfo(item)
            let fields = originalFields.filter { $0.0 == "Synopsis" } + originalFields.filter { $0.0 != "Synopsis" }
            var (vars, ids) = infoReaderState(fields, cast: castRows, crew: crewRows, view: "info")
            let railCount = (people.isEmpty ? 0 : 1) + (crew.isEmpty ? 0 : 1)
            let height = railCount * 110
            let allCast = PreviewPresentation.credits(item, actors: true)
            let allCrew = PreviewPresentation.credits(item, actors: false)
            func heading(_ name: String, visible: Int, total: Int) -> String {
                name + (total > visible ? " · \(visible)/\(total)" : "") + " · ↵ Profile"
            }
            ids.merge([
                "hero": ["hidden": true], "episodePanel": ["hidden": true], "infoPanel": ["hidden": false],
                "catalogPanel": ["hidden": true], "heading": ["text": item.Name + " · Info"],
                "infoPeopleHeader": ["hidden": railCount == 0, "constraints": ["region": "top", "size": ["height": height], "insets": ["bottom": 5]]],
                "infoCreditHeader": ["hidden": railCount == 0],
                "castSection": ["hidden": people.isEmpty, "constraints": ["region": "top", "size": ["height": people.isEmpty ? 0 : 110]]],
                "crewSection": ["hidden": crew.isEmpty], "profileHeader": ["hidden": true],
                "castHeading": ["text": heading("Cast", visible: people.count, total: allCast.count)],
                "crewHeading": ["text": heading("Crew", visible: crew.count, total: allCrew.count)],
                "postersZone": ["hidden": true], "resultsZone": ["hidden": true],
                "details": ["hidden": true], "desktop": ["hidden": true], "sources": ["hidden": true],
                "status": ["text": "Metadata from AIOStreams · ⌘[ Back"]
            ]) { _, new in new }
            let backdrop = PreviewArtwork.cachedBackdropPath(key: PreviewArtwork.backdropCacheKey(for: item),
                directory: PreviewArtwork.cacheDirectory(account: account))
            ids["windowBackdrop"] = backdrop.map { ["hidden": false, "image": ["type": "file", "src": $0]] as UI } ?? ["hidden": true]
            ids["windowBackdropWash"] = ["hidden": backdrop == nil]
            func creditText(_ credits: [JellyfinPerson]) -> String {
                credits.compactMap { person -> String? in
                    guard let name = person.Name else { return nil }
                    return [name, person.Role ?? person.Type].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " — ")
                }.joined(separator: "\n")
            }
            let allFields = fields + (allCast.isEmpty ? [] : [("Cast", creditText(allCast))])
                                   + (allCrew.isEmpty ? [] : [("Crew", creditText(allCrew))])
            vars["heroID"] = item.Id
            vars["heroKind"] = item.Type ?? ""
            vars["infoCopyAll"] = PreviewPresentation.infoCopyText(title: item.Name, fields: allFields)
            return ["variables": vars, "update": ["relayout": true, "ids": ids]]
        case "hero-season":
            guard a.count >= 2, !a[1].isEmpty else { return [:] }
            return try await heroEpisodes(seriesID: a[0], seasonID: a[1], offset: 0, account: account, client: client, preferredID: a.count > 2 ? a[2] : "", requestID: requestID)
        case "hero-season-page":
            return [:] // Continuous season rail; legacy page routes are inert.
        case "hero-episode-page":
            guard a.count == 4, let old = Int(a[2]), old >= 0, old < 100_000 else { return [:] }
            return [:] // Episode lists are continuous; legacy page events do nothing.
        case "hero-seasons":
            guard let id = a.first else { return [:] }
            return try await detail(id, account: account, client: client, preferredSeasonID: a.count > 1 ? a[1] : "", requestID: requestID)
        case "hero-row":
            guard a.count >= 4 else { return [:] }
            if a[2] == "Season" {
                return try await heroEpisodes(seriesID: a[0], seasonID: a[1], offset: 0, account: account, client: client, requestID: requestID)
            }
            if a[2] == "Unaired" { return update(["status": ["text": "This episode has not aired yet."]]) }
            if let route = PreviewPresentation.episodePlaybackRoute(itemID: a[1], kind: a[2], resume: a[3],
                context: a.count > 4 ? a[4] : "") {
                return try await handle(route, requestID: requestID)
            }
            return [:]
        case "open", "details", "sources", "smart-resume":
            guard a.count >= 2, let id = try? AIOStreamsLink.normalizedID(a[0]) else { return [:] }
            let kind = a[1]
            if kind == "Unaired" {
                if command == "details" {
                    let link = try AIOStreamsLink.item(id)
                    let opened = await MainActor.run {
                        if let requestID, !PreviewRequest.current(requestID) { return false }
                        return NSWorkspace.shared.open(link)
                    }
                    if opened { PreviewDetailCache.clear(); PreviewBrowseCache.clear(preserveContinue: true) }
            return opened ? ["finish": [:] as UI] : update(["status": ["text": "Could not open AIOStreams Desktop."]])
                }
                return update(["status": ["text": "This episode has not aired yet."]])
            }
            if command == "open" && kind == "Folder" {
                return await render(try await client.catalog(viewID: id, limit: 12), title: "Catalog", account: account, client: client, grid: true, mode: "catalog", key: id, pageSize: 12, requestID: requestID)
            }
            if command == "open" && kind == "Series" {
                return try await detail(id, account: account, client: client, requestID: requestID)
            }
            if kind == "Series", ["sources", "smart-resume"].contains(command) {
                // Scoped next-up first, complete metadata fallback only on a
                // successful response. Resolve before any playbackInfo call.
                let page = try await client.nextUp(limit: 1, seriesID: id, includeResumable: true)
                var episode = PreviewPresentation.seriesPlaybackTarget(seriesID: id, candidates: page.Items)
                if episode == nil {
                    let full = try? await client.seasonProgressEpisodes(seriesID: id)
                    episode = PreviewPresentation.seriesFallbackTarget(seriesID: id, page: full)
                }
                if let requestID, !PreviewRequest.current(requestID) { return [:] }
                guard let episode else {
                    return update(["status": ["text": "No verified next episode. Open the series and choose an aired episode."]])
                }
                let view = a.count > 4 ? a[4] : ""
                let origin = ["grid", "list"].contains(view) ? view + "|series:" + id : view
                return try await handle([command, episode.Id, "Episode", String(PreviewPresentation.resumeMS(episode)), "", origin,
                                         PreviewPresentation.sourceContext(episode)], requestID: requestID)
            }
            let resumeArgument = a.count > 2 ? a[2] : ""
            let verifyCW = PreviewPresentation.continueRequiresLiveResume(resumeArgument)
            var resume = max(0, Int64(resumeArgument) ?? 0)
            if verifyCW, ["open", "sources", "smart-resume"].contains(command), ["Movie", "Episode", "Source"].contains(kind) {
                guard let verified = await verifiedContinuePosition(account: account, id: id, kind: kind,
                    argument: resumeArgument, requestID: requestID) else {
                    if let requestID, !PreviewRequest.current(requestID) { return [:] }
                    return update(["status": ["text": "Watch state changed or unavailable. Refresh Continue Watching (⌘R)."]])
                }
                resume = verified
            }
            if ["sources", "smart-resume"].contains(command) && ["Movie", "Episode"].contains(kind) {
                let hint = a.count > 5 ? a[5].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                let context: String
                if !hint.isEmpty { context = hint }
                else if let item = try? await client.item(itemID: id) { context = PreviewPresentation.sourceContext(item) }
                else { context = kind == "Episode" ? "Selected episode" : "Selected movie" }
                if let requestID, !PreviewRequest.current(requestID) { return [:] }
                var availableSources: [JellyfinMediaSource] = []
                var sourceFailed = false
                let sourceStarted = ProcessInfo.processInfo.systemUptime
                do {
                    let info = try await client.playbackInfo(itemID: id)
                    if info.ErrorCode == nil { availableSources = info.availableSources }
                    else { sourceFailed = true }
                } catch { sourceFailed = true }
                let sourceElapsed = ProcessInfo.processInfo.systemUptime - sourceStarted
                if let requestID, !PreviewRequest.current(requestID) { return [:] }
                // One source query serves both the validation and picker.
                // A missing/stale remembered version never silently falls back to another stream.
                if command == "smart-resume", !sourceFailed,
                   let version = PreviewPresentation.rememberedPlayableVersion(
                       PreviewRememberedSource.version(account, itemID: id), itemID: id, sources: availableSources) {
                    // Source resolution can take time; verify again immediately before handoff.
                    if verifyCW {
                        guard let verified = await verifiedContinuePosition(account: account, id: id, kind: kind,
                            argument: resumeArgument, requestID: requestID) else {
                            if let requestID, !PreviewRequest.current(requestID) { return [:] }
                            return update(["status": ["text": "Watch state changed. Refresh Continue Watching (⌘R)."]])
                        }
                        resume = verified
                    }
                    let link = try AIOStreamsLink.play(id, sourceID: version, startMS: resume)
                    let opened = await MainActor.run {
                        if let requestID, !PreviewRequest.current(requestID) { return false }
                        return NSWorkspace.shared.open(link)
                    }
                    if opened {
                        PreviewRememberedSource.remember(account, itemID: id, version: version)
                        PreviewDetailCache.clear()
                        PreviewBrowseCache.clear(preserveContinue: true)
                        return ["finish": [:] as UI]
                    }
                }
                if let requestID, !PreviewRequest.current(requestID) { return [:] }
                var rows: [[String: String]] = []
                var seenVersions = Set<String>()
                var noticeCount = 0
                for (index, source) in availableSources.enumerated() {
                    if source.isNotice { noticeCount += 1; continue }
                    guard let version = source.explicitVersionID(itemID: id), seenVersions.insert(version).inserted else { continue }
                    let columns = PreviewPresentation.sourceColumns(source)
                    let filename = PreviewPresentation.sourceFilename(source)
                    var row: [String: String] = ["uid": version, "itemID": id, "kind": "Source",
                                   "sourceCached": source.aiostreams?.cached == true ? "1" : "0",
                                   "resume": verifyCW ? resumeArgument : String(resume), "version": version, "filename": filename,
                                   "sourceName.text": PreviewPresentation.sourceTitle(source, index: index),
                                   "sourceFilename.text": filename, "sourceFilename.tooltip": filename,
                                   "sourceProvider.text": columns[4], "sourceProvider.tooltip": columns[4]]
                    for (position, field) in ["sourceVideo", "sourceAudio", "sourceLanguages", "sourceSubtitles"].enumerated() {
                        row[field + ".text"] = PreviewPresentation.compactSourceField(columns[position])
                        row[field + ".tooltip"] = columns[position]
                    }
                    rows.append(row)
                }
                let count = "\(rows.count) playable " + (rows.count == 1 ? "version" : "versions")
                let notices = noticeCount > 0 ? " · \(noticeCount) provider notices hidden" : ""
                let resumeText = resume > 0 ? " · Resume from " + PreviewPresentation.durationLabel(resume) : ""
                let snapshot = PreviewSourceSnapshot.Value(itemID: id, rows: rows, suffix: notices + resumeText)
                let snapshotID = sourceFailed ? "" : (requestID.map { PreviewSourceSnapshot.save(snapshot, requestID: $0) } ?? "")
                let query = sourceFailed || snapshotID.isEmpty ? "" :
                    String((a.count > 6 ? a[6] : "").prefix(256)).trimmingCharacters(in: .whitespacesAndNewlines)
                let visible = PreviewPresentation.filteredSources(rows, query: query)
                let filteredCount = query.isEmpty ? count : "\(visible.count) of \(rows.count) versions"
                let status = sourceFailed ? "Could not retrieve sources. Retry or use Desktop selector." : filteredCount + notices + resumeText
                let variables: UI = [
                    "activeView": "source", "sourceReturn": a.count > 4 ? a[4] : "",
                    "sourceOriginID": id, "sourceKind": kind, "sourceResume": verifyCW ? resumeArgument : String(resume), "sourceTitle": context,
                    "sourceSnapshot": snapshotID, "sourceFilterTerm": query,
                    "lastSourceSeconds": String(sourceElapsed)
                ]
                var sourceRowsUpdate: UI = [
                    "focus": !visible.isEmpty, "data": ["type": "basic", "src": visible] as UI,
                    "placeholder": sourceFailed ? "Sources unavailable. Try Refresh or Desktop selector." :
                        (rows.isEmpty ? "No playable versions. Try Refresh or Desktop selector." : "No matching sources. Clear or change the filter.")
                ]
                if let first = visible.first?["uid"] { sourceRowsUpdate["select"] = first }
                let sourceArt = PreviewArtwork.sourceContext(account: account, itemID: id,
                                                            includeBackdrop: PreviewPreferences.load().detailBackdrop)
                var ids: UI = [
                    "sourceMediaHeader": ["hidden": false],
                    "hero": ["hidden": true], "episodePanel": ["hidden": true], "infoPanel": ["hidden": true], "catalogPanel": ["hidden": true],
                    "windowBackdrop": ["hidden": true], "windowBackdropWash": ["hidden": true],
                    "details": ["hidden": true, "enabled": false], "desktop": ["hidden": true, "enabled": false], "sources": ["hidden": true, "enabled": false],
                    "heading": ["text": "Select Source"],
                    "sourceFilter": ["text": query, "enabled": !snapshotID.isEmpty, "focus": !rows.isEmpty && visible.isEmpty],
                    "sourceFilterClear": ["enabled": !snapshotID.isEmpty],
                    "sourceSummary": ["text": status, "tooltip": status], "status": ["text": (sourceFailed ? "Source request failed" : "Choose a version") + (PreviewPreferences.load().timingVisible ? " · API " + PreviewPresentation.latencyLabel(sourceElapsed) : "")],
                    "postersZone": ["hidden": true], "resultsZone": ["hidden": true],
                    "posters": ["hidden": true], "results": ["hidden": true],
                    "sourcePanel": ["hidden": false], "sourceRows": sourceRowsUpdate,
                    "sourceNative": ["focus": rows.isEmpty],
                    "previousPage": ["enabled": false], "nextPage": ["enabled": false]
                ]
                ids.merge(sourceArtUpdates(sourceArt.paths, context: context, loading: false)) { _, new in new }
                let update: UI = ["relayout": true, "ids": ids]
                var result: UI = ["variables": variables, "update": update]
                if requestID != nil && sourceArt.needsArtwork {
                    result["pulse"] = ["src": "run", "args": ["source-artwork", "{var:requestID}", id, context],
                                       "interval": 0.2, "intervalmode": "delay"]
                }
                return result
            }
            if kind == "Notice" {
                return update(["status": ["text": "Provider notice — not a playable source."]])
            }
            if command == "open" && kind == "Source" {
                let version = a.count > 3 && !a[3].isEmpty ? a[3] : nil
                let link = try AIOStreamsLink.play(id, sourceID: version, startMS: resume)
                let opened = await MainActor.run {
                    if let requestID, !PreviewRequest.current(requestID) { return false }
                    return NSWorkspace.shared.open(link)
                }
                if opened {
                    if let version { PreviewRememberedSource.remember(account, itemID: id, version: version) }
                    PreviewDetailCache.clear()
                    PreviewBrowseCache.clear(preserveContinue: true)
                }
                return opened ? ["finish": [:] as UI] : update(["status": ["text": "Could not open AIOStreams Desktop."]])
            }
            guard ["Movie", "Episode", "Series"].contains(kind), !["sources", "smart-resume"].contains(command) else {
                return update(["status": ["text": "This item is not a supported movie or episode."]])
            }
            let url: URL
            if command == "details" || kind == "Series" { url = try AIOStreamsLink.item(id) }
            else { url = try AIOStreamsLink.play(id, startMS: resume) }
            let opened = await MainActor.run {
                if let requestID, !PreviewRequest.current(requestID) { return false }
                return NSWorkspace.shared.open(url)
            }
            if opened { PreviewDetailCache.clear(); PreviewBrowseCache.clear(preserveContinue: true) }
            return opened ? ["finish": [:] as UI] : update(["status": ["text": "Could not open AIOStreams Desktop."]])
        default: return [:]
        }
    }
}
