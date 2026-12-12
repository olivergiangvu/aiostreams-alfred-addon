import Foundation

@main struct Probe {
    static func main() async {
        do {
            let args = Array(CommandLine.arguments.dropFirst())
            guard args.count == 3 || args.count == 4 else {
                print("Usage: probe SERVER USER SEARCH [SERIES_ID]; password on stdin")
                exit(2)
            }
            guard let pw = readLine(strippingNewline: true) else { exit(2) }
            var client = try JellyfinClient(server: args[0], deviceID: "alfred-probe-\(UUID().uuidString)")
            try await client.authenticate(username: args[1], password: pw)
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
