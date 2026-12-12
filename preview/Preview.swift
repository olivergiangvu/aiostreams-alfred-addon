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
        var watchedCount = 0
        let rows: [UI] = media.compactMap { item in
            guard let id = try? AIOStreamsLink.normalizedID(item.Id), seen.insert(id).inserted else { return nil }
            let type = item.Type ?? "Unknown"
            let folder = item.IsFolder == true || ["CollectionFolder", "Folder", "UserView", "BoxSet"].contains(type)
            let kind = type == "Series" ? "Series" : (folder ? "Folder" : type)
            let playable = ["Movie", "Episode"].contains(type)
            let state = !playable && type != "Series" ? "" :
                (item.UserData?.Played.map { $0 ? "✓ Watched" : "Unwatched" } ?? "Watch state unknown")
            let ep = PreviewPresentation.episodeCode(item) ?? ""
            if PreviewPresentation.isWatched(item) { watchedCount += 1 }
            let name = item.Name.replacingOccurrences(of: "\n", with: " ")
            let heading = type == "Episode" ? [item.SeriesName, ep, name].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") : name
            let resume = PreviewPresentation.resumeMS(item)
            var detail = [item.CollectionType ?? type, item.ProductionYear.map(String.init) ?? "", state]
            if resume > 0 { detail.append("Resume \(resume / 60_000)m \(resume / 1000 % 60)s") }
            let subtitle = detail.filter { !$0.isEmpty }.joined(separator: " · ")
            var row: UI = ["uid": id, "itemID": id, "kind": kind, "resume": String(resume), "version": "",
                           "rowTitle.text": heading, "rowSubtitle.text": subtitle,
                           "posterTitle.text": type == "Episode" ? (item.SeriesName ?? name) : name,
                           "posterSubtitle.text": PreviewPresentation.posterSubtitle(item),
                           "posterImage.hidden": artwork[item.Id] == nil]
            if let path = artwork[item.Id] { row["posterImage.image"] = ["type": "file", "src": path] }
            else { row["posterImage.image"] = NSNull() }
            return row
        }
        let total = page.TotalRecordCount.map { " / \($0)" } ?? ""
        let notice = diagnostics > 0 ? " · \(diagnostics) provider notice(s) hidden" : ""
        let watchedSummary = watchedCount > 0 ? " · \(watchedCount) watched" : ""
        let more = pageSize > 0 && page.Items.count >= pageSize &&
            (page.TotalRecordCount.map { offset + page.Items.count < $0 } ?? true)
        let data: UI = ["data": ["type": "basic", "src": rows], "placeholder": "No items"]
        return ["variables": ["activeView": grid ? "grid" : "list", "browseMode": mode, "browseKey": key,
                              "browseOffset": String(offset), "browsePageSize": String(pageSize)],
                "update": ["relayout": true, "ids": [
                    "hero": ["hidden": true], "details": ["enabled": true], "desktop": ["enabled": true], "sources": ["enabled": true], "heading": ["text": title], "status": ["text": "\(rows.count)\(total) items\(watchedSummary)\(notice) · Return to open"],
                    "resultsZone": ["hidden": grid], "postersZone": ["hidden": !grid],
                    "results": grid ? ["hidden": true] : data.merging(["hidden": false, "focus": !rows.isEmpty]) { _, n in n },
                    "posters": grid ? data.merging(["hidden": false, "focus": !rows.isEmpty]) { _, n in n } : ["hidden": true],
                    "previousPage": ["enabled": offset > 0], "nextPage": ["enabled": more]
                ]]]

    }


    static func hero(_ item: JellyfinItem, account: PreviewAccount, client: JellyfinClient) async throws -> UI {
        let id = try AIOStreamsLink.normalizedID(item.Id)
        let type = item.Type ?? ""
        let series = type == "Series"
        let playable = type == "Movie" || type == "Episode"
        let images = await PreviewArtwork(client: client, account: account).paths(for: [item])
        let image: UI = images[item.Id].map { ["image": ["type": "file", "src": $0], "hidden": false] } ?? ["hidden": true]
        var ids: UI = [
            "hero": ["hidden": false], "resultsZone": ["hidden": true], "postersZone": ["hidden": true],
            "results": ["hidden": true], "posters": ["hidden": true],
            "details": ["enabled": false], "desktop": ["enabled": false], "sources": ["enabled": false],
            "heading": ["text": series ? "Series details" : "Title details"],
            "heroTitle": ["text": item.Name],
            "heroFacts": ["text": PreviewPresentation.heroFacts(item)],
            "heroScores": ["text": PreviewPresentation.scores(item).joined(separator: " · ")],
            "heroGenres": ["text": (item.Genres ?? []).joined(separator: " · ")],
            "heroMore": ["hidden": false],
            "heroOverview": ["text": item.Overview.flatMap { $0.isEmpty ? nil : $0 } ?? "No synopsis available."],
            "heroImage": image, "heroPlay": ["hidden": !playable], "heroSources": ["hidden": !playable],
            "heroRows": ["hidden": !series, "data": ["type": "basic", "src": []]],
            "heroSection": ["hidden": !series, "text": "Seasons"],
            "heroSeasonBack": ["hidden": true], "heroEpisodeSources": ["hidden": true],
            "heroPrevious": ["hidden": true], "heroNext": ["hidden": true],
            "previousPage": ["enabled": false], "nextPage": ["enabled": false],
            "status": ["text": "Details from Jellyfin · Back to browse"]
        ]
        var variables: UI = ["activeView": "hero", "heroID": id, "heroKind": type,
                             "heroResume": String(PreviewPresentation.resumeMS(item)),
                             "heroSeasonID": "", "heroOffset": "0"]
        if series {
            let page = try? await client.seasons(seriesID: id)
            let seasons: [UI] = (page?.Items ?? []).compactMap { season in
                guard let sid = try? AIOStreamsLink.normalizedID(season.Id), season.Type == "Season" else { return nil }
                return ["uid": sid, "itemID": sid, "kind": "Season", "resume": "0",
                        "heroRowTitle.text": season.Name, "heroRowSubtitle.text": PreviewPresentation.seasonFacts(season),
                        "heroRowImage.hidden": true]
            }
            if !seasons.isEmpty {
                ids["heroRows"] = ["hidden": false, "focus": true, "data": ["type": "basic", "src": seasons]]
                ids["status"] = ["text": "\(seasons.count) seasons · Return to browse episodes"]
            } else {
                // Some providers do not expose explicit seasons. Preserve the working
                // all-episodes route instead of making those series inaccessible.
                let fallback = try await heroEpisodes(seriesID: id, seasonID: "", offset: 0, account: account, client: client)
                if let changes = (fallback["update"] as? UI)?["ids"] as? UI { ids.merge(changes) { _, new in new } }
                if let vars = fallback["variables"] as? UI { variables.merge(vars) { _, new in new } }
            }
        }
        return ["variables": variables, "update": ["relayout": true, "ids": ids]]
    }

    static func heroEpisodes(seriesID: String, seasonID: String, offset: Int,
                             account: PreviewAccount, client: JellyfinClient) async throws -> UI {
        let page = try await client.episodes(seriesID: seriesID, seasonID: seasonID.isEmpty ? nil : seasonID, start: offset, limit: 12)
        let items = page.Items.filter { $0.Type == "Episode" }
        let artwork = await PreviewArtwork(client: client, account: account).paths(for: items, preferSeriesPoster: false)
        let rows: [UI] = items.compactMap { item in
            guard let id = try? AIOStreamsLink.normalizedID(item.Id) else { return nil }
            let title = [PreviewPresentation.episodeCode(item), item.Name].compactMap { $0 }.joined(separator: " · ")
            var row: UI = ["uid": id, "itemID": id, "kind": "Episode",
                           "resume": String(PreviewPresentation.resumeMS(item)),
                           "heroRowTitle.text": title, "heroRowSubtitle.text": PreviewPresentation.heroFacts(item),
                           "heroRowImage.hidden": artwork[item.Id] == nil]
            if let path = artwork[item.Id] { row["heroRowImage.image"] = ["type": "file", "src": path] }
            return row
        }
        let more = page.Items.count >= 12 && (page.TotalRecordCount.map { offset + page.Items.count < $0 } ?? true)
        let watched = items.filter(PreviewPresentation.isWatched).count
        let range = rows.isEmpty ? "No episodes" : "\(offset + 1)–\(offset + page.Items.count) / \(page.TotalRecordCount.map(String.init) ?? "?")"
        return ["variables": ["activeView": "hero", "heroSeasonID": seasonID, "heroOffset": String(offset)],
                "update": ["relayout": true, "ids": [
                    "heroSection": ["hidden": false, "text": "Episodes · \(watched)/\(items.count) on this page watched"],
                    "heroRows": ["hidden": false, "focus": !rows.isEmpty, "data": ["type": "basic", "src": rows]],
                    "heroSeasonBack": ["hidden": seasonID.isEmpty], "heroEpisodeSources": ["hidden": rows.isEmpty],
                    "heroPrevious": ["hidden": false, "enabled": offset > 0],
                    "heroNext": ["hidden": false, "enabled": more],
                    "status": ["text": "\(range) · Return to play · Sources to choose version"]
                ]]]
    }

    static func handle(_ args: [String]) async throws -> UI {
        var command = args.first ?? ""
        var a = Array(args.dropFirst())
        if command == "dispatch" {
            guard a.count == 10, ["grid", "list"].contains(a[1]) else { return [:] }
            command = a[0]
            a = a[1] == "grid" ? Array(a[6...9]) : Array(a[2...5])
        }
        var offset = 0
        if command == "back" {
            guard a.count == 3, ["search", "catalog", "catalogs", "resume", "next"].contains(a[0]) else {
                return try await handle(["search", ""])
            }
            command = a[0]
            offset = max(0, min(100_000, Int(a[2]) ?? 0))
            a = [a[1]]
        }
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
            if term.isEmpty { return await render(try await client.resume(), title: "Continue Watching", account: account, client: client, grid: true, mode: "resume") }
            return await render(try await client.search(term, start: offset, limit: 12), title: "Search results", account: account, client: client, grid: true, mode: "search", key: term, offset: offset, pageSize: 12)
        case "resume": return await render(try await client.resume(limit: 12), title: "Continue Watching", account: account, client: client, grid: true, mode: "resume")
        case "next": return await render(try await client.nextUp(limit: 12), title: "Next Up", account: account, client: client, grid: true, mode: "next")
        case "catalog":
            guard let id = a.first else { return [:] }
            return await render(try await client.catalog(viewID: id, start: offset, limit: 12), title: "Catalog", account: account, client: client, grid: true, mode: "catalog", key: id, offset: offset, pageSize: 12)
        case "catalogs":
            let all = try await client.views()
            let term = (a.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let items = all.Items.filter { term.isEmpty || $0.Name.localizedStandardContains(term) }
            return await render(JellyfinPage(Items: items, TotalRecordCount: items.count), title: "Catalogs", account: account, client: client, mode: "catalogs", key: term)
        case "hero":
            guard a.count >= 2, ["Movie", "Series", "Episode"].contains(a[1]) else {
                return update(["status": ["text": "Choose a movie, series or episode first."]])
            }
            let item = try await client.item(itemID: a[0])
            return try await hero(item, account: account, client: client)
        case "focus-content":
            let target = a.first == "grid" ? "posters" : (a.first == "hero" ? "heroRows" : "results")
            return update([target: ["focus": true]])
        case "hero-info":
            guard let id = a.first else { return [:] }
            let item = try await client.item(itemID: id)
            let rows: [UI] = PreviewPresentation.detailRows(item).enumerated().map { index, row in
                ["uid": "info-\(index)", "itemID": "", "kind": "Info", "resume": "0",
                 "heroRowTitle.text": row.0, "heroRowSubtitle.text": row.1, "heroRowImage.hidden": true]
            }
            return ["variables": ["activeView": "hero"], "update": ["relayout": true, "ids": [
                "heroSection": ["hidden": false, "text": "Details · Cast & Crew"],
                "heroRows": ["hidden": false, "focus": !rows.isEmpty, "data": ["type": "basic", "src": rows]],
                "heroSeasonBack": ["hidden": false], "heroEpisodeSources": ["hidden": true],
                "heroPrevious": ["hidden": true], "heroNext": ["hidden": true],
                "status": ["text": "Metadata from AIOStreams · Title / seasons to return"]
            ]]]
        case "hero-season":
            guard a.count >= 2 else { return [:] }
            return try await heroEpisodes(seriesID: a[0], seasonID: a[1], offset: 0, account: account, client: client)
        case "hero-episode-page":
            guard a.count == 4, let old = Int(a[2]), old >= 0, old < 100_000 else { return [:] }
            let next = max(0, old + (a[3] == "next" ? 12 : -12))
            return try await heroEpisodes(seriesID: a[0], seasonID: a[1], offset: next, account: account, client: client)
        case "hero-seasons":
            guard let id = a.first else { return [:] }
            let item = try await client.item(itemID: id)
            return try await hero(item, account: account, client: client)
        case "hero-row":
            guard a.count >= 4 else { return [:] }
            if a[2] == "Season" {
                return try await heroEpisodes(seriesID: a[0], seasonID: a[1], offset: 0, account: account, client: client)
            }
            if a[2] == "Episode" { return try await handle(["open", a[1], "Episode", a[3], ""]) }
            return [:]
        case "open", "details", "sources":
            guard a.count >= 2, let id = try? AIOStreamsLink.normalizedID(a[0]) else { return [:] }
            let kind = a[1]
            if command == "open" && kind == "Folder" {
                return await render(try await client.catalog(viewID: id, limit: 12), title: "Catalog", account: account, client: client, grid: true, mode: "catalog", key: id, pageSize: 12)
            }
            if command == "open" && kind == "Series" {
                let item = try await client.item(itemID: id)
                return try await hero(item, account: account, client: client)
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
                return ["variables": ["activeView": "source"],
                        "update": ["relayout": true, "ids": [
                            "hero": ["hidden": true], "details": ["enabled": false], "desktop": ["enabled": false], "sources": ["enabled": false], "heading": ["text": "Select source"], "status": ["text": "\(rows.count - 1) explicit versions · Return to play · IDs may expire"],
                            "postersZone": ["hidden": true], "resultsZone": ["hidden": false],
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
