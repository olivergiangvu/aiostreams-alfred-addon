import Foundation
import AppKit

typealias UI = [String: Any]

@main struct Preview {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        do {
            switch args.first {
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
                try PreviewKeychain.save(PreviewAccount(server: server, deviceID: deviceID, login: login))
                print("Connected. Session stored in macOS Keychain.")
            case "disconnect":
                try PreviewKeychain.clear()
                print("Local session removed.")
            case "ui":
                let result = try await handle(Array(args.dropFirst()))
                emit(result)
            default:
                print("Use preview/setup.sh to configure, or open the Alfred workflow.")
                exit(2)
            }
        } catch {
            let message: String
            if let safe = error as? AIOClientError { message = safe.description }
            else if error is PreviewKeychain.Failure { message = "Keychain access failed. Check the macOS prompt or run setup again." }
            else { message = "Request failed (network, decoding or local error)." }
            if args.first == "ui" { emit(update(["status": ["text": message]])) }
            else { print(message); exit(1) }
        }
    }

    static func emit(_ value: UI) {
        guard let data = try? JSONSerialization.data(withJSONObject: value),
              let text = String(data: data, encoding: .utf8) else { print("{}"); return }
        print(text)
    }

    static func update(_ ids: UI) -> UI {
        ["update": ["ids": ids, "relayout": true]]
    }

    static func diagnostic(_ item: JellyfinItem) -> Bool {
        item.ProductionYear == nil && item.Name.localizedCaseInsensitiveContains("rate limit")
            && (item.Name.contains("⏱") || item.Name.localizedCaseInsensitiveContains("yastream"))
    }

    static func render(_ page: JellyfinPage, title: String, account: PreviewAccount,
                       client: JellyfinClient, grid: Bool = false, mode: String = "", key: String = "",
                       offset: Int = 0, pageSize: Int = 0) async -> UI {
        let diagnostics = page.Items.filter(diagnostic).count
        let media = page.Items.filter { !diagnostic($0) }
        let artwork = grid ? await PreviewArtwork(client: client, account: account).paths(for: media) : [:]
        var seen = Set<String>()
        let rows: [UI] = media.compactMap { item in
            guard let id = try? AIOStreamsLink.normalizedID(item.Id), seen.insert(id).inserted else { return nil }
            let type = item.Type ?? "Unknown"
            let folder = item.IsFolder == true || ["CollectionFolder", "Folder", "UserView", "BoxSet"].contains(type)
            let kind = type == "Series" ? "Series" : (folder ? "Folder" : type)
            let playable = ["Movie", "Episode"].contains(type)
            let state = !playable && type != "Series" ? "" :
                (item.UserData?.Played.map { $0 ? "✓ Watched" : "Unwatched" } ?? "Watch state unknown")
            let ep = item.IndexNumber.map { String(format: "S%02dE%02d", item.ParentIndexNumber ?? 0, $0) } ?? ""
            let name = item.Name.replacingOccurrences(of: "\n", with: " ")
            let heading = type == "Episode" ? [item.SeriesName, ep, name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") : name
            let resume = item.UserData?.Played == true ? 0 : (item.UserData?.resumeMilliseconds ?? 0)
            var detail = [item.CollectionType ?? type, item.ProductionYear.map(String.init) ?? "", state]
            if resume > 0 { detail.append("Resume \(resume / 60_000)m \(resume / 1000 % 60)s") }
            let subtitle = detail.filter { !$0.isEmpty }.joined(separator: " · ")
            var row: UI = ["uid": id, "itemID": id, "kind": kind, "resume": String(resume), "version": "",
                           "rowTitle.text": heading, "rowSubtitle.text": subtitle,
                           "posterTitle.text": type == "Episode" ? (item.SeriesName ?? name) : name,
                           "posterSubtitle.text": type == "Episode" ? ep : (item.ProductionYear.map(String.init) ?? type),
                           "posterBadge.hidden": item.UserData?.Played != true,
                           "posterProgress.text": resume > 0 ? "▶ \(resume / 60_000)m" : "",
                           "posterImage.hidden": artwork[item.Id] == nil]
            if let path = artwork[item.Id] { row["posterImage.image"] = ["type": "file", "src": path] }
            else { row["posterImage.image"] = NSNull() }
            return row
        }
        let total = page.TotalRecordCount.map { " / \($0)" } ?? ""
        let notice = diagnostics > 0 ? " · \(diagnostics) provider notice(s) hidden" : ""
        let more = pageSize > 0 && page.Items.count >= pageSize &&
            (page.TotalRecordCount.map { offset + page.Items.count < $0 } ?? true)
        let data: UI = ["data": ["type": "basic", "src": rows], "placeholder": "No items"]
        return ["variables": ["activeView": grid ? "grid" : "list", "browseMode": mode, "browseKey": key,
                              "browseOffset": String(offset), "browsePageSize": String(pageSize)],
                "update": ["relayout": true, "ids": [
                    "heading": ["text": title], "status": ["text": "\(rows.count)\(total) items\(notice) · Return to open"],
                    "results": grid ? ["hidden": true] : data.merging(["hidden": false, "focus": !rows.isEmpty]) { _, n in n },
                    "posters": grid ? data.merging(["hidden": false, "focus": !rows.isEmpty]) { _, n in n } : ["hidden": true],
                    "previousPage": ["enabled": offset > 0], "nextPage": ["enabled": more]
                ]]]

    }

    static func handle(_ args: [String]) async throws -> UI {
        var command = args.first ?? ""
        var a = Array(args.dropFirst())
        if command == "dispatch" {
            guard a.count == 10 else { return [:] }
            command = a[0]
            a = a[1] == "grid" ? Array(a[6...9]) : Array(a[2...5])
        }
        var offset = 0
        if command == "page" {
            guard a.count == 4, let old = Int(a[2]), let size = Int(a[3]), size > 0, old >= 0, old < 100_000 else { return [:] }
            let direction = a[0]
            let modeAndKey = a[1].split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
            guard modeAndKey.count == 2, ["search", "catalog"].contains(String(modeAndKey[0])) else { return [:] }
            command = String(modeAndKey[0])
            a = [String(modeAndKey[1])]
            offset = max(0, old + (direction == "next" ? size : -size))
        }
        if command == "init" {
            return update(["search": ["text": a.first ?? ""], "status": ["text": "Search or choose a library."]])
        }
        guard let account = try PreviewKeychain.load() else {
            return update(["status": ["text": "Not connected. Run bash preview/setup.sh on your Mac first."]])
        }
        let client = try account.client()
        switch command {
        case "search":
            let term = (a.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if term.isEmpty { return await render(try await client.resume(), title: "Continue Watching", account: account, client: client, grid: true) }
            return await render(try await client.search(term, start: offset, limit: 12), title: "Search results", account: account, client: client, grid: true, mode: "search", key: term, offset: offset, pageSize: 12)
        case "resume": return await render(try await client.resume(limit: 12), title: "Continue Watching", account: account, client: client, grid: true)
        case "next": return await render(try await client.nextUp(limit: 12), title: "Next Up", account: account, client: client, grid: true)
        case "catalog":
            guard let id = a.first else { return [:] }
            return await render(try await client.catalog(viewID: id, start: offset, limit: 12), title: "Catalog", account: account, client: client, grid: true, mode: "catalog", key: id, offset: offset, pageSize: 12)
        case "catalogs":
            let all = try await client.views()
            let term = (a.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let items = all.Items.filter { term.isEmpty || $0.Name.localizedStandardContains(term) }
            return await render(JellyfinPage(Items: items, TotalRecordCount: items.count), title: "Catalogs", account: account, client: client)
        case "open", "details", "sources":
            guard a.count >= 2, let id = try? AIOStreamsLink.normalizedID(a[0]) else { return [:] }
            let kind = a[1]
            if command == "open" && kind == "Folder" {
                return await render(try await client.catalog(viewID: id, limit: 12), title: "Catalog", account: account, client: client, grid: true, mode: "catalog", key: id, pageSize: 12)
            }
            if command == "open" && kind == "Series" {
                return await render(try await client.episodes(seriesID: id), title: "Episodes", account: account, client: client)
            }
            let resume = max(0, Int64(a.count > 2 ? a[2] : "") ?? 0)
            if command == "sources" && ["Movie", "Episode"].contains(kind) {
                let info = try await client.playbackInfo(itemID: id)
                var rows: [UI] = [["uid": id, "itemID": id, "kind": "Source", "resume": String(resume), "version": "",
                                  "rowTitle.text": "Choose in AIOStreams Desktop", "rowSubtitle.text": "Native selector · fallback"]]
                for (index, source) in info.availableSources.enumerated() {
                    guard let version = source.explicitVersionID(itemID: id) else { continue }
                    let raw = source.Name ?? ""
                    let name = raw.isEmpty || raw.contains("://") || raw.contains("token=") ? "Version \(index + 1)" : raw.replacingOccurrences(of: "\n", with: " · ")
                    let video = source.MediaStreams?.first { $0.Type == "Video" }
                    let height = video?.Height.map { "\($0)p" }
                    let facts = [height, video?.Codec, source.Container,
                                 source.SupportsDirectPlay == true ? "Direct Play" : nil].compactMap { $0 }
                    rows.append(["uid": version, "itemID": id, "kind": "Source", "resume": String(resume), "version": version,
                                 "rowTitle.text": name, "rowSubtitle.text": facts.joined(separator: " · ")])
                }
                return ["variables": ["activeView": "list", "browseMode": "", "browseKey": "", "browseOffset": "0", "browsePageSize": "0"],
                        "update": ["relayout": true, "ids": [
                            "heading": ["text": "Select source"], "status": ["text": "\(rows.count - 1) explicit versions · Return to play · IDs may expire"],
                            "posters": ["hidden": true], "results": ["hidden": false, "focus": true, "data": ["type": "basic", "src": rows]],
                            "previousPage": ["enabled": false], "nextPage": ["enabled": false]
                        ]]]
            }
            if command == "open" && kind == "Source" {
                let version = a.count > 3 && !a[3].isEmpty ? a[3] : nil
                let link = try AIOStreamsLink.play(id, sourceID: version, startMS: resume)
                let opened = await MainActor.run { NSWorkspace.shared.open(link) }
                return opened ? ["finish": [:] as UI] : update(["status": ["text": "Could not open AIOStreams Desktop."]])
            }
            guard ["Movie", "Episode", "Series"].contains(kind), command != "sources" else {
                return update(["status": ["text": "This item is not a supported movie or episode."]])
            }
            let url: URL
            if command == "details" || kind == "Series" { url = try AIOStreamsLink.item(id) }
            else { url = try AIOStreamsLink.play(id, startMS: max(0, Int64(a.count > 2 ? a[2] : "") ?? 0)) }
            let opened = await MainActor.run { NSWorkspace.shared.open(url) }
            return opened ? ["finish": [:] as UI] : update(["status": ["text": "Could not open AIOStreams Desktop."]])
        default: return [:]
        }
    }
}
