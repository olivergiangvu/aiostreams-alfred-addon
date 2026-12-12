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
        let id = seriesPoster ? (item.SeriesId ?? item.Id) : item.Id
        let tag = seriesPoster ? item.SeriesPrimaryImageTag : item.ImageTags?["Primary"]
        let file = directory.appendingPathComponent(Self.digest(id + "|" + (tag ?? "")) + ".jpg")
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
            let output = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(output as CFMutableData, "public.jpeg" as CFString, 1, nil) else { return nil }
            CGImageDestinationAddImage(dest, thumbnail, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { return nil }
            try (output as Data).write(to: file, options: .atomic)
            return file.path
        } catch { return nil }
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
