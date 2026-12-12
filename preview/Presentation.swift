import Foundation

/// Captions deliberately live outside the supplied artwork. AIOMetadata may
/// already have drawn ratings and other badges into the poster image.
enum PreviewPresentation {
    static func isWatched(_ item: JellyfinItem) -> Bool {
        ["Movie", "Series", "Episode"].contains(item.Type ?? "") && item.UserData?.Played == true
    }

    static func resumeMS(_ item: JellyfinItem) -> Int64 {
        guard ["Movie", "Episode"].contains(item.Type ?? ""), !isWatched(item) else { return 0 }
        return item.UserData?.resumeMilliseconds ?? 0
    }

    static func durationLabel(_ ms: Int64) -> String {
        let seconds = max(0, ms / 1000)
        if seconds == 0 { return "<1s" }
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m" }
        return "\(seconds / 3600)h\(String(format: "%02d", Int(seconds / 60 % 60)))m"
    }

    static func episodeCode(_ item: JellyfinItem) -> String? {
        guard item.Type == "Episode", let season = item.ParentIndexNumber,
              let episode = item.IndexNumber else { return nil }
        return String(format: "S%02dE%02d", season, episode)
    }

    static func scores(_ item: JellyfinItem) -> [String] {
        let names = ["imdb": "IMDb", "trakt": "Trakt", "tmdb": "TMDB",
                     "tomatoes": "RT", "tomatoesAudience": "RT Audience",
                     "metacritic": "Metacritic", "letterboxd": "Letterboxd",
                     "mal": "MAL", "rogerebert": "Roger Ebert"]
        let rich = (item.aiostreams?.ratings ?? []).compactMap { score -> String? in
            guard let source = score.source, let value = score.value, let scale = score.scale,
                  value.isFinite, scale.isFinite, scale > 0, value >= 0, value <= scale else { return nil }
            let fraction = value / scale
            let label = names[source] ?? source
            switch source {
            case "imdb", "mal": return "\(label) \(String(format: "%.1f", fraction * 10))"
            case "letterboxd": return "\(label) \(String(format: "%.1f", fraction * 5))/5"
            case "trakt", "tmdb", "tomatoes", "tomatoesAudience", "metacritic":
                return "\(label) \(Int((fraction * 100).rounded()))%"
            default: return "\(label) \(String(format: "%.1f", value))/\(String(format: "%g", scale))"
            }
        }
        if !rich.isEmpty { return rich }
        var fallback: [String] = []
        if let value = item.CommunityRating, value.isFinite, value > 0 { fallback.append(String(format: "★ %.1f", value)) }
        if let value = item.CriticRating, value.isFinite, value >= 0, value <= 100 { fallback.append("Critic \(Int(value.rounded()))%") }
        return fallback
    }

    static func yearLabel(_ item: JellyfinItem) -> String? {
        guard let start = item.ProductionYear else { return nil }
        guard item.Type == "Series" else { return String(start) }
        if item.Status == "Continuing" { return "\(start)–" }
        if let end = item.EndDate.flatMap({ Int($0.prefix(4)) }), end > start { return "\(start)–\(end)" }
        return String(start)
    }

    static func detailRows(_ item: JellyfinItem) -> [(String, String)] {
        var rows: [(String, String)] = []
        func add(_ label: String, _ value: String?) {
            if let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { rows.append((label, value)) }
        }
        add("Ratings", scores(item).joined(separator: " · "))
        add("Genres", item.Genres?.joined(separator: ", "))
        add("Tagline", item.Taglines?.joined(separator: " · "))
        add("Synopsis", item.Overview)
        add("Studios", item.Studios?.compactMap(\.Name).joined(separator: ", "))
        add(item.Type == "Series" ? "First aired" : "Released", item.PremiereDate.map { String($0.prefix(10)) })
        if item.Type == "Series" && item.Status == "Continuing" {
            add("Airs", [item.AirDays?.joined(separator: ", "), item.AirTime].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
        }
        add("Country", item.ProductionLocations?.joined(separator: ", "))
        for person in item.People ?? [] {
            add(person.Type ?? "Cast & Crew", [person.Name, person.Role].compactMap { $0 }.joined(separator: " · "))
        }
        for link in item.ExternalUrls ?? [] { add(link.Name ?? "External link", link.Url) }
        return rows
    }

    static func heroFacts(_ item: JellyfinItem) -> String {
        var facts = [yearLabel(item), item.OfficialRating, item.Type, episodeCode(item)].compactMap { $0 }
        if let ticks = item.RunTimeTicks, ticks > 0, item.Type != "Series" {
            facts.append(durationLabel(ticks / 10_000))
        }
        if item.Type == "Series", let status = item.Status { facts.append(status) }
        if isWatched(item) { facts.append("✓ Watched") }
        else if resumeMS(item) > 0 { facts.append("Resume " + durationLabel(resumeMS(item))) }
        else if item.UserData?.Played == nil { facts.append("Watch state unknown") }
        return facts.joined(separator: " · ")
    }

    static func seasonFacts(_ item: JellyfinItem) -> String {
        if let count = item.ChildCount, count > 0,
           let remaining = item.UserData?.UnplayedItemCount, (0...count).contains(remaining) {
            return "\(count - remaining)/\(count) watched"
        }
        if item.UserData?.Played == true { return "✓ Watched" }
        if let count = item.ChildCount { return "\(count) episodes" }
        return "Open season"
    }

    static func posterSubtitle(_ item: JellyfinItem) -> String {
        let type = item.Type ?? ""
        let year = item.ProductionYear.map(String.init)
        let ep = episodeCode(item)
        let resume = resumeMS(item)
        var parts: [String?] = []
        if isWatched(item) {
            parts = ["✓ Watched", ep ?? year]
        } else if resume > 0 {
            // Position is not a completion flag. Keep short resumes visible.
            parts = [year, ep, "▶ " + durationLabel(resume)]
        } else if type == "Episode" {
            parts = [year, ep]
        } else if ["Movie", "Series"].contains(type) {
            parts = [year, type, item.UserData?.Played == nil ? "?" : nil]
        } else {
            parts = [item.CollectionType ?? item.Type]
        }
        return parts.compactMap { $0 }.joined(separator: " · ")
    }
}
