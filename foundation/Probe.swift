import Foundation

@main struct Probe {
    static func main() async {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            guard (3...5).contains(args.count),
                  args.count != 5 || args[3] == "--sources" else {
                print("Usage: probe SERVER USER SEARCH [SERIES_ID | --sources ITEM_ID]; password on stdin")
                exit(2)
            }
            guard let pw = readLine(strippingNewline: true) else { exit(2) }
            var client = try JellyfinClient(server: args[0], deviceID: "alfred-probe-\(UUID().uuidString)")
            try await client.authenticate(username: args[1], password: pw)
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
