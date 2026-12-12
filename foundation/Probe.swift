import Foundation

@main struct Probe {
    static func main() async {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            guard (3...5).contains(args.count),
                  args.count != 5 || args[3] == "--sources" else {
                print("Usage: probe SERVER USER SEARCH [SERIES_ID | --home | --sources ITEM_ID]; password on stdin")
                exit(2)
            }
            // Validate identifiers before authenticating, including interactive input.
            if args.count == 5 {
                _ = try AIOStreamsLink.normalizedID(args[4])
            } else if args.count == 4 && args[3] != "--home" {
                _ = try AIOStreamsLink.normalizedID(args[3])
            }
            guard let pw = readLine(strippingNewline: true) else { exit(2) }
            var client = try JellyfinClient(server: args[0], deviceID: "alfred-probe-\(UUID().uuidString)")
            try await client.authenticate(username: args[1], password: pw)
            if args.count == 4 && args[3] == "--home" {
                let sections: [(String, () async throws -> JellyfinPage)] = [
                    ("Catalog views", { try await client.views() }),
                    ("Continue Watching", { try await client.resume() }),
                    ("Next Up", { try await client.nextUp() })
                ]
                var failures = 0
                for (name, load) in sections {
                    do {
                        let page = try await load()
                        print("\(name): \(page.Items.count) returned")
                        for item in page.Items {
                            let title = item.Name.replacingOccurrences(of: "\n", with: " ")
                            let episode = item.IndexNumber.map { " S\(item.ParentIndexNumber ?? 0)E\($0)" } ?? ""
                            let state = item.UserData?.Played.map { $0 ? "watched" : "unwatched" } ?? "unknown"
                            print("  \(item.Id) | \(item.Type ?? "?") | \(title)\(episode) | \(state)")
                        }
                    } catch {
                        failures += 1
                        if let safe = error as? AIOClientError { print("\(name): \(safe.description)") }
                        else { print("\(name): network or decoding failure") }
                    }
                }
                if failures > 0 { exit(1) }
                return
            }
            if args.count == 5 {
                let itemID = try AIOStreamsLink.normalizedID(args[4])
                let info = try await client.playbackInfo(itemID: itemID)
                guard info.ErrorCode == nil else {
                    print("Server reported no compatible source or a playback error; no handoff links generated.")
                    exit(1)
                }
                print("Returned \(info.availableSources.count) sources (listing only; no playback started).")
                for (index, source) in info.availableSources.enumerated() {
                    let version = source.explicitVersionID(itemID: itemID)
                    let alias = source.Id.flatMap { try? AIOStreamsLink.normalizedID($0) } == itemID
                    let id = version ?? (alias ? "item alias" : "unknown")
                    print("  #\(index + 1) | version=\(id) | directPlay=\(source.SupportsDirectPlay.map(String.init) ?? "unknown") | directStream=\(source.SupportsDirectStream.map(String.init) ?? "unknown")")
                    if version != nil || alias {
                        let link = try AIOStreamsLink.play(itemID, sourceID: version)
                        print("  \(link.absoluteString)")
                    }
                }
                print("Use the same signed-in server/profile in Desktop. Version IDs may expire; test promptly.")
                return
            }
            let page = try await (args.count == 4 ? client.episodes(seriesID: args[3]) : client.search(args[2]))
            print("Returned \(page.Items.count) items; total \(page.TotalRecordCount.map(String.init) ?? "unknown")")
            for item in page.Items {
                let watched = item.UserData?.Played.map { $0 ? "watched" : "unwatched" } ?? "unknown"
                let resume = item.UserData?.resumeMilliseconds ?? 0
                let ep = item.IndexNumber.map { " S\(item.ParentIndexNumber ?? 0)E\($0)" } ?? ""
                print("\(item.Id) | \(item.Type ?? "?") | \(item.Name)\(ep) | \(item.ProductionYear.map(String.init) ?? "?") | \(watched) | resume=\(resume)ms")
                if let link = try? AIOStreamsLink.item(item.Id) { print("  \(link.absoluteString)") }
                if ["Movie", "Episode"].contains(item.Type ?? ""), let link = try? AIOStreamsLink.play(item.Id, startMS: resume) { print("  \(link.absoluteString)") }
            }
        } catch {
            // Never print URLSession errors containing the configured server path.
            if let error = error as? AIOClientError { print(error.description) }
            else { print("Probe failed (network or response decoding).") }
            exit(1)
        }
    }
}
