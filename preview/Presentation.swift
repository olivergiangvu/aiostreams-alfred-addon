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

    static func heroFacts(_ item: JellyfinItem) -> String {
        var facts = [item.ProductionYear.map(String.init), item.Type, episodeCode(item)].compactMap { $0 }
        if let ticks = item.RunTimeTicks, ticks > 0, item.Type != "Series" {
            facts.append(durationLabel(ticks / 10_000))
        }
        if let rating = item.CommunityRating, rating.isFinite, rating > 0 {
            facts.append(String(format: "★ %.1f", rating))
        }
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
