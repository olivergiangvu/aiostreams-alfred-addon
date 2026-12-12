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

    init(client: JellyfinClient, account: PreviewAccount) {
        self.client = client
        let key = Self.digest(account.server + "|" + account.login.User.Id)
        let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = root.appendingPathComponent("local.alfred.aiostreams-addon.preview/artwork/" + key, isDirectory: true)
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 5
        cfg.timeoutIntervalForResource = 8
        cfg.httpMaximumConnectionsPerHost = 4
        cfg.httpShouldSetCookies = false
        cfg.httpCookieStorage = nil
        cfg.urlCredentialStorage = nil
        session = URLSession(configuration: cfg, delegate: ArtworkRedirects(), delegateQueue: nil)
    }

    func paths(for items: [JellyfinItem], preferSeriesPoster: Bool = true) async -> [String: String] {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                  attributes: [.posixPermissions: 0o700])
        var result: [String: String] = [:]
        // Only visible page, at most four in flight.
        for start in stride(from: 0, to: items.count, by: 4) {
            let chunk = Array(items[start..<min(start + 4, items.count)])
            let fetched = await withTaskGroup(of: (String, String?).self) { group in
                for item in chunk { group.addTask { (item.Id, await path(for: item, preferSeriesPoster: preferSeriesPoster)) } }
                var values: [(String, String?)] = []
                for await value in group { values.append(value) }
                return values
            }
            for (id, path) in fetched { if let path { result[id] = path } }
        }
        prune()
        return result
    }

    private func path(for item: JellyfinItem, preferSeriesPoster: Bool) async -> String? {
        let seriesPoster = preferSeriesPoster && item.Type == "Episode" && item.SeriesId != nil && item.SeriesPrimaryImageTag != nil
        let ownTag = item.ImageTags?["Primary"]
        let seasonFallback = item.Type == "Season" && item.SeriesId != nil &&
            item.SeriesPrimaryImageTag != nil && (ownTag == nil || ownTag == item.SeriesPrimaryImageTag)
        let useSeries = seriesPoster || seasonFallback
        let id = useSeries ? (item.SeriesId ?? item.Id) : item.Id
        let tag = useSeries ? item.SeriesPrimaryImageTag : ownTag
        if let path = await fetch(id: id, tag: tag, watched: PreviewPresentation.isWatched(item)) { return path }
        if item.Type == "Season", !useSeries, let sid = item.SeriesId, let stag = item.SeriesPrimaryImageTag {
            return await fetch(id: sid, tag: stag, watched: PreviewPresentation.isWatched(item))
        }
        return nil
    }

    func portraits(for people: [JellyfinPerson]) async -> [String: String] {
        defer { session.finishTasksAndInvalidate() }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                  attributes: [.posixPermissions: 0o700])
        var result: [String: String] = [:]
        let jobs = Array(people.prefix(5))
        for start in stride(from: 0, to: jobs.count, by: 4) {
            let chunk = Array(jobs[start..<min(start + 4, jobs.count)])
            await withTaskGroup(of: (String, String?).self) { group in
                for person in chunk {
                    guard let id = person.Id, let tag = person.PrimaryImageTag, !tag.isEmpty else { continue }
                    group.addTask { (id, await fetch(id: id, tag: tag, watched: false)) }
                }
                for await (id, path) in group { if let path { result[id] = path } }
            }
        }
        prune()
        return result
    }

    private func fetch(id: String, tag: String?, watched: Bool) async -> String? {
        let file = directory.appendingPathComponent(Self.digest(id + "|" + (tag ?? "") + (watched ? "|watched-v1" : "")) + ".jpg")
        let fm = FileManager.default
        if let attrs = try? fm.attributesOfItem(atPath: file.path),
           let date = attrs[.modificationDate] as? Date, Date().timeIntervalSince(date) < 7 * 86400 {
            return file.path
        }
        do {
            let request = try client.primaryImageRequest(itemID: id, tag: tag)
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  data.count <= 12 * 1024 * 1024,
                  http.mimeType?.hasPrefix("image/") == true,
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 500
                  ] as CFDictionary) else { return nil }
            let display = watched ? Self.watchedImage(thumbnail) : thumbnail
            let output = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(output as CFMutableData, "public.jpeg" as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(dest, display, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { return nil }
            try (output as Data).write(to: file, options: .atomic)
            return file.path
        } catch { return nil }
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

    private func prune() {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else { return }
        let sorted = files.filter { $0.pathExtension == "jpg" }.sorted {
            let a = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let b = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return a > b
        }
        for file in sorted.dropFirst(300) { try? fm.removeItem(at: file) }
    }
}
