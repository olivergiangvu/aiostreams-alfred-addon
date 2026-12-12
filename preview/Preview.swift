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

    static func render(_ page: JellyfinPage, title: String) -> UI {
        var seen = Set<String>()
        let rows: [[String: String]] = page.Items.compactMap { item in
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
            return ["uid": id, "kind": kind, "resume": String(resume),
                    "rowTitle.text": heading, "rowSubtitle.text": detail.filter { !$0.isEmpty }.joined(separator: " · ")]
        }
        let total = page.TotalRecordCount.map { " / \($0)" } ?? ""
        return update(["heading": ["text": title], "status": ["text": "\(rows.count)\(total) items · Return to open · Details to view in Desktop"],
                       "results": ["data": ["type": "basic", "src": rows], "placeholder": "No items", "focus": !rows.isEmpty]])
    }

    static func handle(_ args: [String]) async throws -> UI {
        let command = args.first ?? ""
        let a = Array(args.dropFirst())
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
            if term.isEmpty { return render(try await client.resume(), title: "Continue Watching") }
            return render(try await client.search(term, limit: 60), title: "Search results")
        case "resume": return render(try await client.resume(limit: 50), title: "Continue Watching")
        case "next": return render(try await client.nextUp(limit: 50), title: "Next Up")
        case "catalogs":
            let all = try await client.views()
            let term = (a.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let items = all.Items.filter { term.isEmpty || $0.Name.localizedStandardContains(term) }
            return render(JellyfinPage(Items: items, TotalRecordCount: items.count), title: "Catalogs")
        case "open", "details":
            guard a.count >= 2, let id = try? AIOStreamsLink.normalizedID(a[0]) else { return [:] }
            let kind = a[1]
            if command == "open" && kind == "Folder" {
                return render(try await client.catalog(viewID: id, limit: 60), title: "Catalog")
            }
            if command == "open" && kind == "Series" {
                return render(try await client.episodes(seriesID: id), title: "Episodes")
            }
            guard ["Movie", "Episode", "Series"].contains(kind) else {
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
