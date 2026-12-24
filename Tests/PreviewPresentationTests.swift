import Foundation

private actor CWRetryProbe {
    private var retried = false
    func markRetry() { retried = true }
    func didRetry() -> Bool { retried }
}

@main struct PreviewPresentationTests {
    static func main() async throws {
        func item(_ json: String) throws -> JellyfinItem {
            try JSONDecoder().decode(JellyfinItem.self, from: Data(json.utf8))
        }
        assert(PreviewPresentation.browseActivation(kind: "Movie", mode: "search") == "hero")
        assert(PreviewPresentation.browseActivation(kind: "Movie", mode: "catalog") == "hero")
        assert(PreviewPresentation.browseActivation(kind: "Movie", mode: "resume") == "smart-resume")
        assert(PreviewPresentation.browseActivation(kind: "Movie", mode: "next") == "smart-resume")
        assert(PreviewPresentation.browseActivation(kind: "Movie", mode: "") == "hero")
        assert(PreviewPresentation.browseActivation(kind: "Series", mode: "catalog") == "open")
        assert(PreviewPresentation.browseActivation(kind: "Episode", mode: "resume") == "smart-resume")
        assert(PreviewPresentation.browseActivation(kind: "Folder", mode: "catalog") == "open")
        let rememberedItem = "0123456789abcdef0123456789abcdef"
        let rememberedVersion = "abcdef0123456789abcdef0123456789"
        let otherVersion = "11111111111111111111111111111111"
        // Landscape preview: own thumbnail, inherited backdrop, series poster.
        let artSeries = "22222222222222222222222222222222"
        let artEpisode = "33333333333333333333333333333333"
        let missingEpisode = "44444444444444444444444444444444"
        let fullArt = try item("""
        {"Id":"\(artEpisode)","Name":"Episode","Type":"Episode","SeriesId":"\(artSeries)","ImageTags":{"Primary":"episode-tag"},"ParentBackdropItemId":"\(artSeries)","ParentBackdropImageTags":["background-tag"],"SeriesPrimaryImageTag":"poster-tag"}
        """)
        let noArt = try item("""
        {"Id":"\(missingEpisode)","Name":"Missing","Type":"Episode","SeriesId":"\(artSeries)"}
        """)
        let episodePlans = PreviewPresentation.episodeArtworkPlans([fullArt, noArt], seriesID: artSeries)
        let fullPlan = episodePlans[artEpisode] ?? []
        let missingPlan = episodePlans[missingEpisode] ?? []
        assert(fullPlan.map(\.kind) == ["Primary", "Backdrop", "Primary"])
        assert(fullPlan.map(\.id) == [artEpisode, artSeries, artSeries])
        assert(missingPlan.first?.id == missingEpisode && missingPlan.first?.tag == nil)
        assert(Array(missingPlan.dropFirst()) == Array(fullPlan.dropFirst()))
        assert(!PreviewPresentation.episodeArtworkNeedsHydration(itemID: missingEpisode, candidates: missingPlan, cached: Set(missingPlan.dropFirst())))
        assert(!PreviewPresentation.episodeArtworkNeedsHydration(itemID: missingEpisode, candidates: missingPlan, cached: Set(missingPlan)))
        assert(PreviewPresentation.episodeArtworkNeedsHydration(itemID: artEpisode, candidates: fullPlan, cached: Set(missingPlan)))
        assert(!PreviewPresentation.episodeArtworkNeedsHydration(itemID: artEpisode, candidates: fullPlan, cached: Set(fullPlan)))
        assert(PreviewPresentation.episodeArtworkNeedsHydration(itemID: missingEpisode, candidates: missingPlan, cached: []))
        let tagless = PreviewPresentation.episodeArtworkPlans([noArt], seriesID: artSeries)[missingEpisode] ?? []
        assert(tagless.map(\.kind) == ["Primary", "Backdrop", "Primary"])
        assert(tagless.map(\.id) == [missingEpisode, artSeries, artSeries] && tagless.allSatisfy { $0.tag == nil })
        let unrelated = PreviewPresentation.episodeArtworkPlans([fullArt, noArt], seriesID: otherVersion)
        assert(unrelated[missingEpisode]?.map(\.id) == [missingEpisode])
        assert(unrelated[artEpisode]?.map(\.id) == [artEpisode])
        let restoredPlan = try JSONDecoder().decode([PreviewPresentation.EpisodeArtworkCandidate].self, from: JSONEncoder().encode(fullPlan))
        assert(restoredPlan == fullPlan)
        let rememberedSource = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("{\"Id\":\"\(rememberedItem)\",\"aiostreams\":{\"id\":\"\(rememberedVersion)\"}}".utf8))
        let otherSource = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("{\"Id\":\"\(otherVersion)\"}".utf8))
        let providerNotice = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("{\"Id\":\"\(rememberedVersion)\",\"Type\":\"Placeholder\"}".utf8))
        assert(PreviewPresentation.rememberedPlayableVersion(rememberedVersion, itemID: rememberedItem, sources: [otherSource, rememberedSource]) == rememberedVersion)
        assert(PreviewPresentation.rememberedPlayableVersion(rememberedVersion, itemID: rememberedItem, sources: [otherSource]) == nil)
        assert(PreviewPresentation.rememberedPlayableVersion(nil, itemID: rememberedItem, sources: [rememberedSource]) == nil)
        assert(PreviewPresentation.rememberedPlayableVersion(rememberedVersion, itemID: rememberedItem, sources: [providerNotice]) == nil)
        // Loading and normal scene visibility must be exact inverses.
        let loadingScene = PreviewPresentation.sourceLoadingVisibility(active: true)
        let normalScene = PreviewPresentation.sourceLoadingVisibility(active: false)
        assert(loadingScene == ["normalBackdropLayer": ["hidden": true], "normalContentLayer": ["hidden": true],
                                "loadingBackdropLayer": ["hidden": false], "sourceLoading": ["hidden": false]])
        assert(normalScene == ["normalBackdropLayer": ["hidden": false], "normalContentLayer": ["hidden": false],
                               "loadingBackdropLayer": ["hidden": true], "sourceLoading": ["hidden": true]])
        let cwCommand = ["browse-open", rememberedItem, "Episode", "1000", "", "resume", "A · S01E02"]
        assert(PreviewPresentation.sourceLoadingTitle(cwCommand) == "A · S01E02")
        assert(PreviewPresentation.sourceLoadingItemID(cwCommand) == rememberedItem)
        assert(PreviewPresentation.sourceLoadingTitle(["browse-open", rememberedItem, "Movie", "0", "", "search", "A"]) == nil)
        // Episode row, mouse-confirmed activation, Play button and Cmd+P must
        // identify exactly the same episode and share the smart-resume policy.
        let episodeContext = "A · S01E02 · Episode 2"
        assert(PreviewPresentation.explicitPlaybackRoute(itemID: rememberedItem, kind: "Series", resume: "0", view: "grid", context: "Favorite") == ["smart-resume", rememberedItem, "Series", "0", "", "grid", "Favorite"])
        assert(PreviewPresentation.explicitPlaybackRoute(itemID: rememberedItem, kind: "Series", resume: "0", view: "grid", context: "Favorite", selectSource: true)?.first == "sources")
        assert(PreviewPresentation.explicitPlaybackRoute(itemID: rememberedItem, kind: "Unaired", resume: "0", view: "grid", context: "") == nil)
        assert(PreviewPresentation.sourceLoadingTitle(["smart-resume", rememberedItem, "Episode", "0", "", "season", episodeContext]) == episodeContext)
        assert(PreviewPresentation.browseActivation(kind: "Episode", mode: "watchlist") == "smart-resume")
        let episodeRoute = PreviewPresentation.episodePlaybackRoute(itemID: rememberedItem, kind: "Episode", resume: "12345", context: episodeContext)
        assert(episodeRoute == ["smart-resume", rememberedItem, "Episode", "12345", "", "episode", episodeContext])
        assert(PreviewPresentation.episodePlaybackRoute(itemID: rememberedItem, kind: "Episode", resume: "0", context: "")?.last == "")
        assert(PreviewPresentation.episodePlaybackRoute(itemID: rememberedItem, kind: "Unaired", resume: "0", context: episodeContext) == nil)
        assert(PreviewPresentation.episodePlaybackRoute(itemID: "bad", kind: "Episode", resume: "0", context: episodeContext) == nil)
        let epClick = ["hero-row", otherVersion, rememberedItem, "Episode", "12345", episodeContext]
        assert(PreviewPresentation.sourceLoadingTitle(epClick) == episodeContext)
        assert(PreviewPresentation.sourceLoadingItemID(epClick) == rememberedItem)
        assert(PreviewPresentation.sourceLoadingTitle(["hero-row", otherVersion, rememberedItem, "Unaired", "0", episodeContext]) == nil)
        var epKey = Array(repeating: "", count: 30)
        epKey[0] = "context-key"; epKey[1] = "play"; epKey[2] = "hero"
        epKey[13] = rememberedItem; epKey[14] = "Episode"; epKey[15] = "12345"; epKey[17] = episodeContext
        epKey[29] = "search"
        assert(PreviewPresentation.sourceLoadingTitle(epKey) == episodeContext)
        assert(PreviewPresentation.sourceLoadingItemID(epKey) == rememberedItem)
        epKey[29] = "resume"
        assert(PreviewPresentation.sourceLoadingTitle(epKey) == episodeContext)
        epKey[14] = "Unaired"
        assert(PreviewPresentation.sourceLoadingTitle(epKey) == nil)
        epKey[2] = "source"
        assert(PreviewPresentation.sourceLoadingTitle(epKey) == nil)
        let discovery = PreviewPresentation.FilmographyContext(personID: rememberedVersion, name: "演员 · Example",
            originTitle: rememberedItem, originItem: rememberedItem, parentMode: "search", parentKey: "all|A+B", parentOffset: 12, filter: "all", depth: 1)
        let discoveryKey = discovery.encoded()!
        assert(PreviewPresentation.FilmographyContext.decode(discoveryKey)?.parentKey == "all|A+B")
        // Profile-first traversal reuses the same context, even when returning
        // from a filtered credit page or a nested discovery.
        let profileContext = PreviewPresentation.FilmographyContext.decode(discoveryKey)!
        assert(profileContext.originTitle == rememberedItem && profileContext.personID == rememberedVersion)
        assert(profileContext.parentOffset == 12 && profileContext.parentMode == "search")
        assert(PreviewPresentation.FilmographyContext.decode(profileContext.encoded()!)?.originItem == rememberedItem)
        var filtered = discovery
        filtered.filter = "movies"
        assert(filtered.types == "Movie")
        filtered.filter = "series"
        assert(filtered.types == "Series")
        filtered.filter = "invalid"
        assert(PreviewPresentation.FilmographyContext.decode(filtered.encoded()!) == nil)
        assert(PreviewPresentation.FilmographyContext.decode("not base64") == nil)
        assert(PreviewPresentation.filmographyHasNext(offset: 0, total: 37, returned: 1))
        assert(PreviewPresentation.filmographyHasNext(offset: 12, total: 37, returned: 0))
        assert(!PreviewPresentation.filmographyHasNext(offset: 36, total: 37, returned: 1))
        assert(!PreviewPresentation.filmographyHasNext(offset: 0, total: nil, returned: 1))
        assert(PreviewPresentation.pageCommand(direction: "next", view: "grid", allowed: "1", mode: "filmography",
            key: discoveryKey, offset: "12", size: "12", series: "", season: "", episodeOffset: "0") == ["page", "next", "filmography|" + discoveryKey, "12", "12"])
        assert(PreviewPresentation.contentFocusTarget(view: "info", preferred: "castRows") == "castRows")
        let zones = PreviewPresentation.infoZones(view: "info", cast: "actor", crew: "writer", field: "info-0")
        assert(zones == ["search", "castRows", "crewRows", "infoRows", "infoReader"])
        for index in 0..<(zones.count - 1) {
            assert(PreviewPresentation.infoNextZone(zones, from: zones[index], backwards: false) == zones[index + 1])
            assert(PreviewPresentation.infoNextZone(zones, from: zones[index + 1], backwards: true) == zones[index])
        }
        assert(PreviewPresentation.infoNextZone(zones, from: "infoReader", backwards: false, wrap: true) == "search")
        // One forward Tab repeatedly reaches every visible zone and returns
        // to its origin; reverse Tab is optional, never necessary.
        for available in [zones, ["search", "castRows", "infoRows", "infoReader"],
                          ["search", "crewRows", "infoRows", "infoReader"],
                          ["search", "infoRows", "infoReader"], ["search"]] {
            for start in available {
                var current = start
                var visited = Set<String>()
                for _ in available {
                    visited.insert(current)
                    current = PreviewPresentation.infoTabCycle(available, from: current)
                }
                assert(current == start && visited == Set(available))
            }
        }
        assert(PreviewPresentation.infoZones(view: "info", cast: "", crew: "", field: "info-0") == ["search", "infoRows", "infoReader"])
        assert(PreviewPresentation.infoZones(view: "person-profile", cast: "actor", crew: "writer", field: "info-0") == ["search", "profilePortrait", "infoRows", "infoReader"])
        assert(PreviewPresentation.infoZones(view: "person-profile", cast: "", crew: "", field: "") == ["search", "profilePortrait"])
        assert(PreviewPresentation.infoTabCycle(["search", "profilePortrait", "infoRows", "infoReader"], from: "search") == "profilePortrait")
        assert(PreviewPresentation.contentFocusTarget(view: "person-profile") == "profilePortrait")
        // The window fallback must leave Search even when optional credit
        // and selection context is empty.
        func windowTab(_ view: String, _ current: String, cast: String = "", crew: String = "", field: String = "info-0", loading: Bool = false, help: Bool = false) -> String {
            PreviewPresentation.windowTabTarget(view: view, current: current, content: "search",
                loading: loading, help: help, cast: cast, crew: crew, field: field)
        }
        assert(windowTab("person-profile", "search") == "profilePortrait")
        assert(windowTab("person-profile", "profilePortrait") == "infoRows")
        assert(windowTab("person-profile", "infoRows") == "infoReader")
        assert(windowTab("person-profile", "infoReader") == "search")
        assert(windowTab("person-profile", "search", field: "") == "profilePortrait")
        assert(windowTab("info", "search", cast: "actor") == "castRows")
        assert(windowTab("info", "search", crew: "writer") == "crewRows")
        assert(windowTab("info", "search") == "infoRows")
        assert(windowTab("info", "search", loading: true) == "sourceCancel")
        assert(windowTab("info", "search", help: true) == "shortcutDone")
        let railToken = "D619D9B6-0930-4A98-9A28-3AE836D4AB65"
        let railID = "1234567890abcdef1234567890abcdef"
        let railOther = "abcdef1234567890abcdef1234567890"
        let railEvent = PreviewPresentation.seasonRailEvent("about:blank#\(railToken)%7Copen%7C\(railID)%7C1", token: railToken, ids: railID)
        assert(railEvent?.kind == "open" && railEvent?.id == railID)
        assert(PreviewPresentation.seasonRailEvent("about:blank#\(railToken)|context|\(railOther)|2", token: railToken, ids: railID) == nil)
        assert(PreviewPresentation.seasonRailEvent("about:blank#old|open|\(railID)|1", token: railToken, ids: railID) == nil)
        let railHTML = PreviewPresentation.seasonRailHTML([.init(id: railID, name: "<Season>", progress: "0/24", extra: "", badge: "24", image: "")], selected: railID, token: railToken)
        assert(railHTML.contains("&lt;Season&gt;") && !railHTML.contains("<Season>"))
        assert(railHTML.contains("overflow-x:auto") && railHTML.contains("default-src 'none'"))
        assert(railHTML.contains("background:#24242b") && railHTML.contains("top:-326px;left:-16px;width:calc(100% + 32px);height:600px"))
        assert(railHTML.contains("overflow:clip") && railHTML.contains("rail.scrollLeft"))
        assert(!railHTML.contains("scrollIntoView"))
        assert(!railHTML.contains("background-image:linear-gradient"))
        let jpeg = Data([0xff, 0xd8, 0xff, 0xd9])
        assert(PreviewPresentation.seasonRailBackdropData(nil) == nil)
        assert(PreviewPresentation.seasonRailBackdropData(Data([1, 2, 3, 4])) == nil)
        assert(PreviewPresentation.seasonRailBackdropData(Data(repeating: 0xff, count: 1_048_577)) == nil)
        let artHTML = PreviewPresentation.seasonRailHTML([], selected: railID, token: railToken, backdrop: jpeg)
        assert(artHTML.contains("background-image:linear-gradient(rgba(16,16,24,0.768627)"))
        assert(artHTML.contains("data:image/jpeg;base64," + jpeg.base64EncodedString()))
        assert(artHTML.contains("pointer-events:none") && artHTML.contains("overflow-x:auto"))
        assert(artHTML.contains("default-src 'none'"))
        assert(PreviewPresentation.seasonPageStart(total: 13, requested: 0) == 0)
        assert(PreviewPresentation.seasonPageStart(total: 13, requested: 6) == 6)
        assert(PreviewPresentation.seasonPageStart(total: 13, requested: 18) == 12)
        assert(PreviewPresentation.seasonPageStart(total: 13, requested: 0, preferredIndex: 8) == 6)
        assert(PreviewPresentation.seasonPageStart(total: 0, requested: 12) == 0)
        assert(PreviewPresentation.pageCommand(direction: "next", view: "season", allowed: "1", mode: "", key: "", offset: "0", size: "0", series: "s", season: "", episodeOffset: "6", origin: "e") == nil)
        assert(PreviewPresentation.pageCommand(direction: "previous", view: "season", allowed: "0", mode: "", key: "", offset: "0", size: "0", series: "s", season: "", episodeOffset: "0") == nil)
        assert(PreviewPresentation.infoZones(view: "info", cast: "", crew: "", field: "") == ["search"])
        let expandedBack = ["navigate-back"] + Array(repeating: "", count: 18) + ["1", rememberedItem]
        assert(PreviewPresentation.isSourceLoadingBack(expandedBack))
        let profile = try JSONDecoder().decode(JellyfinItem.self, from: Data("""
            {"Id":"\(rememberedVersion)","Name":"Actor","Type":"Person","Overview":"Original biography","PremiereDate":"1980-01-02T00:00:00Z","ProductionLocations":["City"],"ExternalUrls":[{"Name":"IMDb","Url":"https://www.imdb.com/name/nm123"},{"Name":"TMDB","Url":"https://example.invalid/private?token=x"}]}
            """.utf8))
        assert(PreviewPresentation.personFields(profile).map { $0.0 } == ["Biography", "Born", "Birthplace", "IMDb"])
        let prefsDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: prefsDir) }
        let prefsURL = prefsDir.appendingPathComponent("preferences.json")
        var prefs = PreviewPreferences.load(from: prefsURL)
        assert(prefs == PreviewPreferences())
        assert(!prefs.episodeIMDbEnabled)
        assert(prefs.toggle("episode-imdb") && prefs.episodeIMDbEnabled)
        try prefs.save(to: prefsURL)
        assert(PreviewPreferences.load(from: prefsURL).episodeIMDbEnabled)
        assert(prefs.toggle("episode-imdb") && !prefs.episodeIMDbEnabled)
        try prefs.save(to: prefsURL)
        assert(!PreviewPreferences.load(from: prefsURL).episodeIMDbEnabled)
        assert(prefs.toggle("episode-imdb") && prefs.episodeIMDbEnabled)
        assert(prefs.toggle("browse") && prefs.toggle("prefetch") && prefs.toggle("detail"))
        assert(!prefs.toggle("unknown"))
        try prefs.save(to: prefsURL)
        assert(PreviewPreferences.load(from: prefsURL) == prefs)
        assert(PreviewPreferences.load(from: prefsURL).episodeIMDbEnabled)
        try Data("invalid".utf8).write(to: prefsURL)
        assert(PreviewPreferences.load(from: prefsURL) == PreviewPreferences())
        let stream = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("""
        {"Name":"Test","aiostreams":{"resolution":"2160p","quality":"WEB-DL","visualTags":["DV"],"audioTags":["Atmos"]},"MediaStreams":[{"Type":"Audio","Codec":"eac3","Channels":6,"Language":"eng"},{"Type":"Subtitle","Language":"vie"}]}
        """.utf8))
        let fields = PreviewPresentation.sourceColumns(stream)
        assert(fields[0].contains("2160p") && fields[0].contains("DV"))
        assert(fields[1].contains("Atmos") && fields[1].contains("6 ch"))
        assert(fields[2] == "eng" && fields[3] == "1 track · vie")
        // Loading feedback must identify the same item as the action handler.
        let episodeTitle = "Workers · S01E02 · Episode 2"
        assert(PreviewPresentation.sourceLoadingTitle(["sources", "e1", "Episode", "0", "", "episode", episodeTitle]) == episodeTitle)
        assert(PreviewPresentation.sourceLoadingTitle(["sources", "m1", "Movie", "0", "", "movie", ""]) == "Selected movie")
        assert(PreviewPresentation.sourceLoadingTitle(["sources", "s1", "Series", "0", "", "grid", "Series"]) == nil)
        assert(PreviewPresentation.sourceLoadingTitle(["source-refresh", "source", "e1", "Episode", "0", "episode", episodeTitle]) == episodeTitle)
        assert(PreviewPresentation.sourceLoadingTitle(["source-refresh", "grid", "e1", "Episode", "0", "episode", episodeTitle]) == nil)
        let dispatch = ["dispatch", "sources", "grid", "l1", "Movie", "0", "", "e1", "Episode", "0", "", "Other title", episodeTitle]
        assert(PreviewPresentation.sourceLoadingTitle(dispatch) == episodeTitle)
        var keyboard = Array(repeating: "", count: 29)
        keyboard[0] = "context-key"; keyboard[1] = "sources"; keyboard[2] = "grid"
        keyboard[8] = "e1"; keyboard[9] = "Episode"; keyboard[12] = episodeTitle
        assert(PreviewPresentation.sourceLoadingTitle(keyboard) == episodeTitle)
        keyboard[2] = "hero"; keyboard[13] = "e1"; keyboard[14] = "Episode"; keyboard[17] = episodeTitle
        assert(PreviewPresentation.sourceLoadingTitle(keyboard) == episodeTitle)
        keyboard[2] = "season"; keyboard[18] = "e1"; keyboard[19] = "Episode"; keyboard[21] = episodeTitle
        assert(PreviewPresentation.sourceLoadingTitle(keyboard) == episodeTitle)
        keyboard[2] = "movie"; keyboard[18] = "m1"; keyboard[19] = "Movie"; keyboard[21] = "Movie title"
        assert(PreviewPresentation.sourceLoadingTitle(keyboard) == "Movie title")
        keyboard[2] = "source"
        assert(PreviewPresentation.sourceLoadingTitle(keyboard) == nil)
        assert(PreviewPresentation.sourceLoadingTitle(["context-key", "sources"]) == nil)
        var back = Array(repeating: "", count: 19)
        back[0] = "navigate-back"; back[18] = "1"
        assert(PreviewPresentation.isSourceLoadingBack(back))
        back[18] = "0"
        assert(!PreviewPresentation.isSourceLoadingBack(back))
        assert(!PreviewPresentation.isSourceLoadingBack(["navigate-back"]))
        // 3.22: preserve distinct tracks and only deduplicate known aliases.
        assert(PreviewPresentation.sourceLanguages(["Russian", "rus", "RU"]) == "Russian")
        assert(PreviewPresentation.sourceLanguages(["English", "eng", "Czech", "cze"]) == "English · Czech")
        assert(PreviewPresentation.sourceLanguages(["Multi", "French", "fra"]) == "Multi · French")
        assert(PreviewPresentation.sourceLanguages(["Cantonese", "yue", "Mandarin", "cmn", "Chinese"]) == "Cantonese · Mandarin · Chinese")
        assert(PreviewPresentation.sourceLanguages([nil, "", "https://example.com", "token=abc"]) == "")
        assert(PreviewPresentation.sourceLanguages(["eng"]) == "eng")
        assert(PreviewPresentation.sourceLanguages(["Unknown", "unknown"]) == "Unknown")
        assert(PreviewPresentation.contentFocusTarget(view: "grid") == "posters")
        assert(PreviewPresentation.contentFocusTarget(view: "catalogPicker", preferred: "catalogFilter") == "catalogFilter")
        assert(PreviewPresentation.contentFocusTarget(view: "source", preferred: "sourceNative") == "sourceNative")
        assert(PreviewPresentation.restoredFocus(view: "source", previous: "sourceRows", content: "sourceNative") == "sourceNative")
        assert(PreviewPresentation.restoredFocus(view: "source", previous: "sourceRefresh", content: "sourceRows") == "sourceRefresh")
        assert(PreviewPresentation.restoredFocus(view: "grid", previous: "heroRows", content: "posters") == "posters")
        assert(PreviewPresentation.restoredFocus(view: "grid", previous: "search", content: "posters") == "search")
        assert(PreviewPresentation.restoredFocus(view: "catalogPicker", previous: "catalogRows", content: "catalogFilter") == "catalogFilter")
        assert(PreviewPresentation.restoredFocus(view: "settings", previous: "clearArtwork", content: "settingBrowse") == "clearArtwork")
        assert(PreviewPresentation.sourceLoadingTitle(["source-refresh", "source", "e1", "Episode", "0", "episode", episodeTitle, "previous-version"]) == episodeTitle)
        assert(PreviewPresentation.restoredSelection(preferred: "previous-version", available: ["new-version"]) == nil)
        assert(PreviewPresentation.restoredSelection(preferred: "previous-version", available: ["new-version", "previous-version"]) == "previous-version")
        let bare = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("{\"Name\":\"Test\"}".utf8))
        assert(PreviewPresentation.sourceColumns(bare)[3] == "Not reported")
        assert(PreviewPresentation.sourceFilename(bare) == "Filename not reported")
        func sourceWithFilename(_ name: String) throws -> JellyfinMediaSource {
            let data = try JSONSerialization.data(withJSONObject: ["Name": "Formatter label", "aiostreams": ["filename": name]])
            return try JSONDecoder().decode(JellyfinMediaSource.self, from: data)
        }
        let original = try sourceWithFilename("Crash.S02E07.1080p.WEB-DL.DDP5.1-GROUP.mkv")
        assert(PreviewPresentation.sourceFilename(original) == "Crash.S02E07.1080p.WEB-DL.DDP5.1-GROUP.mkv")
        let spaced = try sourceWithFilename("Folder/[Group] Crash  S02E07.mkv")
        assert(PreviewPresentation.sourceFilename(spaced) == "[Group] Crash  S02E07.mkv")
        let windows = try sourceWithFilename("C:\\Media\\Original.mkv")
        assert(PreviewPresentation.sourceFilename(windows) == "Original.mkv")
        for invalid in ["https://example.com/file.mkv?token=abc", "file.mkv?api_key=abc", "file.mkv#secret", "token=secret", "", "folder/", "a\nb.mkv"] {
            let candidate = try sourceWithFilename(invalid)
            assert(PreviewPresentation.sourceFilename(candidate) == "Filename not reported")
        }
        assert(PreviewPresentation.latencyLabel(0.125) == "125 ms")
        assert(PreviewPresentation.latencyLabel(1.25) == "1.25 s")
        assert(PreviewPresentation.latencyLabel(-1) == "Timing unavailable")
        assert(PreviewPresentation.latencyLabel(.infinity) == "Timing unavailable")
        assert(PreviewPresentation.safeSourceFilename("Filename not reported") == nil)
        assert(PreviewPresentation.compactSourceField("Not reported") == "—")
        assert(PreviewPresentation.compactSourceField("AAC") == "AAC")
        // Diagnostics must not echo arbitrary input strings or filesystem names.
        let diagRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: diagRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: diagRoot) }
        try Data([1, 2, 3]).write(to: diagRoot.appendingPathComponent("private-filename"))
        let stats = PreviewDiagnostics.cacheStats([diagRoot])
        assert(stats.files == 1 && stats.bytes == 3 && !stats.limited)
        assert(PreviewDiagnostics.cacheStats([diagRoot], maxEntries: 0).limited)
        assert(PreviewDiagnostics.safeTiming("0.125") == "125 ms")
        assert(PreviewDiagnostics.safeTiming("https://secret.invalid?token=abc") == "Not measured")
        assert(PreviewDiagnostics.safeTiming("nan") == "Not measured")
        assert(PreviewDiagnostics.safeTiming("-1") == "Not measured")
        let report = PreviewDiagnostics.report(connection: .reachable, elapsed: 0.25, catalogs: 12,
            metadata: stats, artwork: nil, lastHandler: "https://secret.invalid?token=abc",
            lastSource: "6.6", prefs: PreviewPreferences())
        assert(report.contains("Connection: Connected") && report.contains("Catalog count: 12"))
        assert(report.contains("Last PlaybackInfo: 6.60 s"))
        assert(!report.contains("secret.invalid") && !report.contains("token=abc") && !report.contains("private-filename"))
        assert(PreviewPresentation.contentFocusTarget(view: "settings", preferred: "diagnosticCopy") == "diagnosticCopy")
        // Optional workflow configuration must preserve existing sessions.
        let emptyConfig = PreviewConnectionConfiguration(environment: [:])
        assert(emptyConfig.matches(server: "https://private.example/jellyfin", username: nil))
        let configured = PreviewConnectionConfiguration(environment: [
            "aio_server": " HTTPS://Example.COM:443/jellyfin/ ", "aio_username": " viewer "])
        assert(configured.matches(server: "https://example.com/jellyfin", username: "viewer"))
        assert(!configured.matches(server: "https://other.example/jellyfin", username: "viewer"))
        assert(!configured.matches(server: "https://example.com/other", username: "viewer"))
        assert(!configured.matches(server: "https://example.com/jellyfin", username: "other"))
        assert(!configured.matches(server: "https://example.com/jellyfin", username: nil))
        assert(PreviewConnectionConfiguration.normalizedServer("https://example.com/a%2Fb/") == "https://example.com/a%2Fb")
        for value in ["http://example.com", "https://user:pass@example.com", "https://example.com?token=abc",
                      "https://example.com/#secret", "https://", "not a URL"] {
            assert(PreviewConnectionConfiguration.normalizedServer(value) == nil)
        }
        assert(!PreviewConnectionConfiguration(environment: ["aio_server": "bad"]).matches(server: "bad", username: nil))
        let legacyPrefs = try JSONDecoder().decode(PreviewPreferences.self,
            from: Data("{\"browseBackdrop\":true,\"detailBackdrop\":false,\"prefetch\":true}".utf8))
        assert(legacyPrefs.combineSearch != true && !legacyPrefs.detailBackdrop)
        // Favorites are local normalized catalog IDs, not mutable display names.
        let favA = String(repeating: "a", count: 32)
        let favB = String(repeating: "b", count: 32)
        let favC = String(repeating: "c", count: 32)
        assert(PreviewPresentation.favoriteIDs([favA, favA.uppercased(), "bad", favB]) == [favA, favB])
        assert(PreviewPresentation.toggleFavorite(favA, in: [favB]) == [favB, favA])
        assert(PreviewPresentation.toggleFavorite(favA.uppercased(), in: [favA, favB]) == [favB])
        assert(PreviewPresentation.toggleFavorite("invalid", in: []) == nil)
        let catalogA = try item("{\"Id\":\"\(favA)\",\"Name\":\"Popular Movies\",\"Type\":\"CollectionFolder\",\"CollectionType\":\"movies\"}")
        let catalogB = try item("{\"Id\":\"\(favB)\",\"Name\":\"Trending Shows\",\"Type\":\"CollectionFolder\",\"CollectionType\":\"tvshows\"}")
        let catalogC = try item("{\"Id\":\"\(favC)\",\"Name\":\"Top Movies\",\"Type\":\"CollectionFolder\",\"CollectionType\":\"movies\"}")
        let catalogs = [catalogA, catalogB, catalogC]
        assert(PreviewPresentation.filteredCatalogs(catalogs, group: "favorites", term: "", favorites: [favB, favC]).map(\.Id) == [favB, favC])
        assert(PreviewPresentation.filteredCatalogs(catalogs, group: "favorites", term: "movies", favorites: [favB, favC]).map(\.Id) == [favC])
        assert(PreviewPresentation.filteredCatalogs(catalogs, group: "favorites", term: "").isEmpty)
        assert(PreviewPresentation.favoriteFirst(catalogs, favorites: [favB, favC]).map(\.Id) == [favB, favC, favA])
        assert(legacyPrefs.resolvedHomeView == "resume")
        assert(PreviewPresentation.submittedSearch("") == nil)
        assert(PreviewPresentation.submittedSearch(" \n ") == nil)
        assert(PreviewPresentation.submittedSearch("a") == nil)
        assert(PreviewPresentation.submittedSearch(" Toy Story ") == "Toy Story")
        assert(PreviewPresentation.searchActionCommand(["submit", " Toy Story "]) == ["search", "Toy Story"])
        assert(PreviewPresentation.searchActionCommand(["submit", ""]) == nil)
        assert(PreviewPresentation.searchActionCommand(["submit", "a"]) == nil)
        assert(PreviewPresentation.searchActionCommand(["return", "series|Toy Story", "12"]) == ["back", "search", "series|Toy Story", "12"])
        assert(PreviewPresentation.searchActionCommand(["return", "movies|A|B", "24"]) == ["back", "search", "movies|A|B", "24"])
        assert(PreviewPresentation.searchActionCommand(["return", "", "0"]) == nil)
        assert(PreviewPresentation.searchReturnCommand(key: "invalid|Toy Story", offset: "0") == nil)
        assert(PreviewPresentation.searchReturnCommand(key: "all|Toy Story", offset: "-12") == nil)
        assert(PreviewPresentation.searchReturnCommand(key: "all|Toy Story", offset: "1") == nil)
        assert(PreviewPresentation.searchReturnCommand(key: "all|Toy Story", offset: "120000") == nil)
        assert(PreviewPresentation.searchReturnCommand(key: "all| ", offset: "0") == nil)
        assert(PreviewPresentation.searchActionCommand(["return", "all|Toy Story"]) == nil)

        assert(PreviewPresentation.launchCommand(query: "", home: "watchlist") == ["watchlist"])
        var homePrefs = legacyPrefs
        assert(homePrefs.toggle("home") && homePrefs.resolvedHomeView == "catalogs")
        assert(homePrefs.toggle("home") && homePrefs.resolvedHomeView == "watchlist")
        assert(homePrefs.homeLabel == "Favorites")
        assert(homePrefs.toggle("home") && homePrefs.resolvedHomeView == "favorites")
        assert(homePrefs.homeLabel == "Pinned Catalogs")
        assert(homePrefs.toggle("home") && homePrefs.resolvedHomeView == "resume")
        assert(PreviewPresentation.launchCommand(query: " Toy Story ", home: "favorites") == ["search", "Toy Story"])
        assert(PreviewPresentation.launchCommand(query: "", home: "favorites") == ["catalogs", "", "favorites"])
        assert(PreviewPresentation.launchCommand(query: "", home: "watchlist") == ["watchlist"])
        assert(PreviewPresentation.launchCommand(query: " Toy Story ", home: "watchlist") == ["search", "Toy Story"])
        let oldPinnedHome = try JSONDecoder().decode(PreviewPreferences.self,
            from: Data("{\"browseBackdrop\":true,\"detailBackdrop\":true,\"prefetch\":true,\"homeView\":\"favorites\"}".utf8))
        assert(oldPinnedHome.homeLabel == "Pinned Catalogs")
        assert(PreviewPresentation.launchCommand(query: "", home: oldPinnedHome.homeView) == ["catalogs", "", "favorites"])
        assert(PreviewPresentation.launchCommand(query: "", home: "catalogs") == ["catalogs", ""])
        assert(PreviewPresentation.launchCommand(query: "", home: "invalid") == ["resume"])
        // Performance samples contain only coarse categories and numeric counts.
        func perfSample(_ kind: PreviewPerformance.Kind = .search, _ seconds: Double = 0.1,
                        source: Double? = nil, hit: Bool? = nil, ready: Int? = nil, total: Int? = nil) -> PreviewPerformance.Sample {
            .init(kind: kind, seconds: seconds, sourceSeconds: source, cacheHit: hit, readyPosters: ready, totalPosters: total)
        }
        assert(!PreviewPerformance.validTime(nil) && !PreviewPerformance.validTime(.nan))
        assert(!PreviewPerformance.validTime(.infinity) && !PreviewPerformance.validTime(-1))
        assert(!PreviewPerformance.validTime(3601) && PreviewPerformance.validTime(0))
        let manySamples = (0..<70).map { perfSample(.search, Double($0)) }
        assert(PreviewPerformance.bounded(manySamples).count == 64)
        assert(PreviewPerformance.bounded(manySamples).first?.seconds == 6)
        assert(PreviewPerformance.bounded([perfSample(.search, .nan)]).isEmpty)
        assert(PreviewPerformance.timing([]) == "Not measured")
        assert(PreviewPerformance.timing([0.1, 0.3]) == "2 samples · avg 200 ms · p95 300 ms")
        assert(PreviewPerformance.timing((1...20).map(Double.init)).contains("p95 19.00 s"))
        assert(PreviewPerformance.cacheSummary([perfSample(hit: true), perfSample(hit: false), perfSample()]) == "1/2 hits (50%)")
        assert(PreviewPerformance.cacheSummary([perfSample()]) == "Not measured")
        assert(PreviewPerformance.posterSummary([perfSample(ready: 3, total: 4), perfSample(ready: 1, total: 2),
                                                perfSample(ready: 10, total: 2)]) == "4/6 ready at initial render")
        let perfSamples = [perfSample(.search, 0.2, hit: true, ready: 3, total: 4),
                           perfSample(.sources, 6.6, source: 6.5), perfSample(.filter, 0.001)]
        let perfReport = PreviewPerformance.report(perfSamples)
        assert(perfReport.contains("Navigation handler: 2 samples"))
        assert(perfReport.contains("PlaybackInfo: 1 samples · avg 6.50 s"))
        assert(perfReport.contains("Local source filter: 1 samples · avg 1 ms"))
        assert(perfReport.contains("Search window cache: 1/1 hits (100%)"))
        assert(perfReport.contains("Catalog definitions cache: Not measured"))
        let decodedPerformance = try JSONDecoder().decode([PreviewPerformance.Sample].self, from: JSONEncoder().encode(perfSamples))
        assert(PreviewPerformance.report(decodedPerformance) == perfReport)
        var customization = legacyPrefs
        assert(customization.timingVisible && customization.pinFirst)
        assert(customization.toggle("timings") && !customization.timingVisible)
        assert(customization.toggle("pin-order") && !customization.pinFirst)
        let restoredCustomization = try JSONDecoder().decode(PreviewPreferences.self, from: JSONEncoder().encode(customization))
        assert(!restoredCustomization.timingVisible && !restoredCustomization.pinFirst)
        assert(customization.toggle("timings") && customization.timingVisible)
        assert(customization.toggle("pin-order") && customization.pinFirst)
        // Server favorites are media titles, never catalog pins or source IDs.
        assert(PreviewPresentation.watchlistTarget(view: "grid", poster: [favA, "Movie"], list: [], detail: []) == favA)
        assert(PreviewPresentation.watchlistTarget(view: "list", poster: [], list: [favB, "Series"], detail: []) == favB)
        assert(PreviewPresentation.watchlistTarget(view: "hero", poster: [], list: [], detail: [favC, "Series"]) == favC)
        assert(PreviewPresentation.watchlistTarget(view: "source", poster: [favA, "Movie"], list: [], detail: [favC, "Series"]) == nil)
        assert(PreviewPresentation.watchlistTarget(view: "grid", poster: [favA, "Episode"], list: [], detail: []) == nil)
        assert(PreviewPresentation.watchlistTarget(view: "grid", poster: [favA, "Folder"], list: [], detail: []) == nil)
        assert(PreviewPresentation.watchlistTarget(view: "grid", poster: ["bad", "Movie"], list: [], detail: []) == nil)
        let favoriteTitle = try item("{\"Id\":\"\(favA)\",\"Name\":\"Favorite\",\"Type\":\"Movie\",\"UserData\":{\"IsFavorite\":true,\"Played\":false}}")
        assert(PreviewPresentation.watchlistBadge(favoriteTitle) == " · ♥")
        assert(PreviewPresentation.watchlistBadge(catalogA).isEmpty)
        assert(PreviewPresentation.pageCommand(direction: "next", view: "grid", allowed: "1", mode: "watchlist", key: "", offset: "0", size: "12", series: "", season: "", episodeOffset: "0") == ["page", "next", "watchlist|", "0", "12"])
        var searchPrefs = legacyPrefs
        assert(searchPrefs.toggle("search") && searchPrefs.combineSearch == true)
        assert(searchPrefs.toggle("search") && searchPrefs.combineSearch == false)
        let testMovies = try (1...48).map { n in
            try item("{\"Id\":\"\(String(format: "%032x", n))\",\"Name\":\"Movie \(n)\",\"Type\":\"Movie\"}")
        }
        let testShows = try (49...96).map { n in
            try item("{\"Id\":\"\(String(format: "%032x", n))\",\"Name\":\"Show \(n)\",\"Type\":\"Series\"}")
        }
        let fixedSearch = PreviewPresentation.searchResults([
            JellyfinPage(Items: testMovies, TotalRecordCount: 999),
            JellyfinPage(Items: testShows, TotalRecordCount: 999)])
        assert(fixedSearch.Items.count == 96 && fixedSearch.TotalRecordCount == 96)
        assert(PreviewPresentation.searchSlice(fixedSearch, offset: 0).Items.map(\.Id) == testMovies.prefix(12).map(\.Id))
        assert(PreviewPresentation.searchSlice(fixedSearch, offset: 48).Items.map(\.Id) == testShows.prefix(12).map(\.Id))
        assert(PreviewPresentation.searchSlice(fixedSearch, offset: 84).Items.count == 12)
        assert(PreviewPresentation.searchSlice(fixedSearch, offset: 96).Items.isEmpty)
        let mixedSearch = PreviewPresentation.searchResults([JellyfinPage(Items: testMovies + testShows, TotalRecordCount: 96)])
        assert(mixedSearch.Items.count == 48)
        let deduplicatedSearch = PreviewPresentation.searchResults([
            JellyfinPage(Items: [testMovies[0], testMovies[0]], TotalRecordCount: 2),
            JellyfinPage(Items: [testShows[0]], TotalRecordCount: 1)])
        assert(deduplicatedSearch.Items.map(\.Id) == [testMovies[0].Id, testShows[0].Id])


        // Continue Watching has no gaps or duplicate boundary items; at most two pages ahead.
        for total in [0, 1, 11, 12, 13, 22, 24, 25, 36, 37, 96, 150] {
            for offset in [-12, 0, 12, 24, 36, 84, 144, 156] {
                let w = PreviewPresentation.continueWindow(total: total, offset: offset)
                assert(w.start >= 0 && w.start % 12 == 0 && w.start <= w.end)
                assert(w.end <= w.preloadEnd && w.preloadEnd <= total)
                assert(w.end - w.start <= 12 && w.preloadEnd - w.end <= 24)
                assert(total == 0 || w.start < total)
            }
            var visited: [Int] = []
            for offset in stride(from: 0, to: total, by: 12) {
                let w = PreviewPresentation.continueWindow(total: total, offset: offset)
                visited += Array(w.start..<w.end)
            }
            assert(visited == Array(0..<total))
        }
        let firstCW = PreviewPresentation.continueWindow(total: 150, offset: 0)
        assert(firstCW.start == 0 && firstCW.end == 12 && firstCW.preloadEnd == 36)
        let nextCW = PreviewPresentation.continueWindow(total: 150, offset: 12)
        assert(nextCW.start == 12 && nextCW.end == 24 && nextCW.preloadEnd == 48)
        let lastCW = PreviewPresentation.continueWindow(total: 150, offset: 144)
        assert(lastCW.start == 144 && lastCW.end == 150 && lastCW.preloadEnd == 150)

        assert(PreviewPresentation.continueNeedsRecovery(itemCount: 0, resumeUnavailable: true, nextUnavailable: true))
        assert(PreviewPresentation.continueNeedsRecovery(itemCount: 0, resumeUnavailable: true, nextUnavailable: false))
        assert(PreviewPresentation.continueNeedsRecovery(itemCount: 0, resumeUnavailable: false, nextUnavailable: true))
        assert(!PreviewPresentation.continueNeedsRecovery(itemCount: 0, resumeUnavailable: false, nextUnavailable: false))
        assert(!PreviewPresentation.continueNeedsRecovery(itemCount: 1, resumeUnavailable: true, nextUnavailable: true))
        // Mocked transport exercises the actual asynchronous full-fetch helper.
        let goodCW = { (limit: Int, _: TimeInterval) async -> PreviewPresentation.ContinueResponse in
            (JellyfinPage(Items: [], TotalRecordCount: limit), nil)
        }
        let recoverCW = { (limit: Int, timeout: TimeInterval) async -> PreviewPresentation.ContinueResponse in
            timeout == 30 ? (nil, "timeout") : (JellyfinPage(Items: [], TotalRecordCount: limit), nil)
        }
        let failCW = { (_: Int, _: TimeInterval) async -> PreviewPresentation.ContinueResponse in (nil, "timeout") }
        let healthy = await PreviewPresentation.continueFullFetch(fetchResume: goodCW, fetchNext: goodCW, current: { true })
        assert(healthy.resume.0?.TotalRecordCount == 48 && healthy.next.0?.TotalRecordCount == 48 && healthy.resumeAttempts == 1 && healthy.nextAttempts == 1)
        let limitedCW = await PreviewPresentation.continueFullFetch(fetchResume: goodCW, fetchNext: goodCW, current: { true }, limit: 24)
        assert(limitedCW.resume.0?.TotalRecordCount == 24 && limitedCW.next.0?.TotalRecordCount == 24)
        var limitPrefs = PreviewPreferences()
        assert(limitPrefs.resolvedContinueLimit == 48)
        assert(limitPrefs.toggle("cw-limit") && limitPrefs.resolvedContinueLimit == 12)
        assert(limitPrefs.toggle("cw-limit") && limitPrefs.resolvedContinueLimit == 24)
        assert(limitPrefs.toggle("cw-limit") && limitPrefs.resolvedContinueLimit == 36)
        assert(limitPrefs.toggle("cw-limit") && limitPrefs.resolvedContinueLimit == 48)
        assert(PreviewPreferences.validContinueLimit(150) == 48)
        assert(PreviewPreferences.validContinueLimit(50) == 48)
        assert(PreviewPreferences.validContinueLimit(nil) == 48)
        for cap in PreviewPreferences.continueLimits {
            let last = PreviewPresentation.continueWindow(total: cap, offset: cap)
            assert(last.start == cap - 12 && last.end == cap && last.end - last.start == 12)
        }
        let resumeRetry = await PreviewPresentation.continueFullFetch(fetchResume: recoverCW, fetchNext: goodCW, current: { true })
        assert(resumeRetry.resume.0?.TotalRecordCount == 48 && resumeRetry.next.0?.TotalRecordCount == 48 && resumeRetry.resumeAttempts == 2 && resumeRetry.nextAttempts == 1)
        let nextRetry = await PreviewPresentation.continueFullFetch(fetchResume: goodCW, fetchNext: recoverCW, current: { true })
        assert(nextRetry.resume.0?.TotalRecordCount == 48 && nextRetry.next.0?.TotalRecordCount == 48 && nextRetry.resumeAttempts == 1 && nextRetry.nextAttempts == 2)
        let bothRetry = await PreviewPresentation.continueFullFetch(fetchResume: recoverCW, fetchNext: recoverCW, current: { true })
        assert(bothRetry.resume.0?.TotalRecordCount == 48 && bothRetry.next.0?.TotalRecordCount == 48 && bothRetry.resumeAttempts == 2 && bothRetry.nextAttempts == 2)
        let partial = await PreviewPresentation.continueFullFetch(fetchResume: failCW, fetchNext: goodCW, current: { true })
        assert(partial.resume.0 == nil && partial.next.0?.TotalRecordCount == 48 && partial.resumeAttempts == 2 && partial.nextAttempts == 1)
        let failed = await PreviewPresentation.continueFullFetch(fetchResume: failCW, fetchNext: failCW, current: { true })
        assert(failed.resume.0 == nil && failed.next.0 == nil && failed.resumeAttempts == 2 && failed.nextAttempts == 2)
        let cancelled = await PreviewPresentation.continueFullFetch(fetchResume: failCW, fetchNext: failCW, current: { false })
        assert(cancelled.resume.0 == nil && cancelled.next.0 == nil && cancelled.resumeAttempts == 1 && cancelled.nextAttempts == 1)
        assert(healthy.resumeResult.attempts.map(\.timeout) == [30] && healthy.nextResult.attempts.map(\.timeout) == [30])
        assert(resumeRetry.resumeResult.attempts.map(\.outcome) == ["timeout", "ok"])
        assert(resumeRetry.resumeResult.attempts.map(\.timeout) == [30, 15])
        assert(nextRetry.nextResult.attempts.map(\.outcome) == ["timeout", "ok"])
        assert(PreviewPresentation.continueOutcome((nil, "Jellyfin HTTP 503.")) == "http-503")
        assert(PreviewPresentation.continueOutcome((nil, "private arbitrary error text")) == "failed")
        let authCW = { (_: Int, _: TimeInterval) async -> PreviewPresentation.ContinueResponse in (nil, "Jellyfin HTTP 401.") }
        let denied = await PreviewPresentation.continueFullFetch(fetchResume: authCW, fetchNext: goodCW, current: { true })
        assert(denied.resumeAttempts == 1 && denied.resumeResult.attempts.first?.outcome == "http-401")
        let warmCW = { (limit: Int, timeout: TimeInterval) async -> PreviewPresentation.ContinueResponse in
            timeout == 30 ? (nil, "timeout") : (JellyfinPage(Items: [], TotalRecordCount: limit), nil)
        }
        let warm = await PreviewPresentation.continueFullFetch(fetchResume: warmCW, fetchNext: goodCW, current: { true }, initialTimeout: 30, retryTimeout: 15)
        assert(warm.resumeResult.attempts.map(\.timeout) == [30, 15] && warm.nextAttempts == 1)
        // Next cannot succeed until Resume retry starts. Bounded polling avoids
        // a deadlock if the old wait-for-both implementation is reintroduced.
        let probe = CWRetryProbe()
        let independent = await PreviewPresentation.continueFullFetch(
            fetchResume: { limit, timeout in
                if timeout == 30 { return (nil, "timeout") }
                await probe.markRetry()
                return (JellyfinPage(Items: [], TotalRecordCount: limit), nil)
            },
            fetchNext: { limit, _ in
                for _ in 0..<100 {
                    if await probe.didRetry() { return (JellyfinPage(Items: [], TotalRecordCount: limit), nil) }
                    try? await Task.sleep(nanoseconds: 10_000_000)
                }
                return (nil, "blocked")
            }, current: { true })
        assert(independent.resumeAttempts == 2 && independent.nextAttempts == 1 && independent.next.0 != nil)
        let cwNow = Date(timeIntervalSince1970: 1000)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: 900, modifiedAge: 900) == .fresh)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: 901, modifiedAge: 1) == .stale)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: 1, modifiedAge: 901) == .stale)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: 86400, modifiedAge: 0) == .stale)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: 86401, modifiedAge: 0) == .miss)
        assert(PreviewPresentation.continueCacheState(complete: false, fetchedAge: 901, modifiedAge: 1) == .miss)
        assert(PreviewPresentation.continueCacheState(complete: false, fetchedAge: 899, modifiedAge: 899) == .fresh)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: -1, modifiedAge: 0) == .miss)
        assert(PreviewPresentation.continueCacheState(complete: true, fetchedAge: .infinity, modifiedAge: 0) == .miss)
        assert(PreviewPresentation.continueNeedsLiveJob(opening: true, explicit: false, hasCache: true, stale: false))
        assert(!PreviewPresentation.continueNeedsLiveJob(opening: false, explicit: false, hasCache: true, stale: false))
        assert(PreviewPresentation.continueNeedsLiveJob(opening: false, explicit: false, hasCache: false, stale: false))
        assert(PreviewPresentation.continueNeedsLiveJob(opening: false, explicit: false, hasCache: true, stale: true))
        assert(PreviewPresentation.continueNeedsLiveJob(opening: false, explicit: true, hasCache: true, stale: false))
        assert(PreviewPresentation.continueResumeMember([noArt, fullArt], seriesID: artSeries)?.Id == missingEpisode)
        assert(PreviewPresentation.continueResumeMember([fullArt, noArt], seriesID: artSeries)?.Id == artEpisode)
        assert(PreviewPresentation.continueResumeMember([fullArt], seriesID: otherVersion) == nil)
        assert(PreviewPresentation.continueResumeMember([], seriesID: artSeries) == nil)
        assert(PreviewPresentation.continueResumeArgument(120000, stale: true) == "-1")
        assert(PreviewPresentation.continueResumeArgument(120000, stale: false) == "120000")
        assert(PreviewPresentation.continueRequiresLiveResume("-1") && !PreviewPresentation.continueRequiresLiveResume("0"))
        assert(PreviewPresentation.moviePlaybackLabel(resume: -1, watched: false) == "Play (check watch state)")
        assert(PreviewPresentation.continueRequiresLiveResume("-2"))
        assert(PreviewPresentation.continuePlaybackArgument(next: true) == "-2")
        assert(PreviewPresentation.continuePlaybackArgument(next: false) == "-1")
        assert(PreviewPresentation.continueJobReusable(age: 15, completedAge: nil, successful: false, refresh: true))
        assert(!PreviewPresentation.continueJobReusable(age: 121, completedAge: nil, successful: false, refresh: true))
        assert(PreviewPresentation.continueJobReusable(age: 10, completedAge: 3, successful: true, refresh: true))
        assert(!PreviewPresentation.continueJobReusable(age: 30, completedAge: 6, successful: true, refresh: true))
        assert(!PreviewPresentation.continueJobReusable(age: 30, completedAge: 1, successful: false, refresh: true))
        assert(PreviewPresentation.continuePlaybackPositionAllowed(next: false, resume: 1000, played: true, episode: false, scopedMatch: true))
        assert(!PreviewPresentation.continuePlaybackPositionAllowed(next: false, resume: 0, played: true, episode: false, scopedMatch: true))
        assert(!PreviewPresentation.continuePlaybackPositionAllowed(next: false, resume: 1000, played: false, episode: true, scopedMatch: false))
        assert(PreviewPresentation.continuePlaybackPositionAllowed(next: true, resume: 0, played: false, episode: true, scopedMatch: true))
        assert(!PreviewPresentation.continuePlaybackPositionAllowed(next: true, resume: 0, played: true, episode: true, scopedMatch: true))
        assert(PreviewPresentation.continueShouldExpand(complete: false, refresh: false,
            lastAttempt: cwNow, opening: true, now: cwNow))
        assert(!PreviewPresentation.continueShouldExpand(complete: true, refresh: false,
            lastAttempt: cwNow, opening: true, now: cwNow))
        assert(!PreviewPresentation.continueShouldExpand(complete: true, refresh: false, lastAttempt: nil, now: cwNow))
        assert(PreviewPresentation.continueShouldExpand(complete: false, refresh: false, lastAttempt: nil, now: cwNow))
        assert(PreviewPresentation.continueShouldExpand(complete: true, refresh: true, lastAttempt: nil, now: cwNow))
        assert(!PreviewPresentation.continueShouldExpand(complete: false, refresh: false, lastAttempt: cwNow, now: cwNow))
        assert(PreviewPresentation.continueShouldExpand(complete: false, refresh: false, lastAttempt: cwNow.addingTimeInterval(-30), now: cwNow))
        assert(PreviewPresentation.continueShouldExpand(complete: true, refresh: true, lastAttempt: cwNow.addingTimeInterval(-31), now: cwNow))

        // Copy a whole original field even when its on-screen representation is split.
        let longSynopsis = String(repeating: "A title with spacing. ", count: 30) + "\n\n第二段"
        let copyFields = [("Synopsis", longSynopsis), ("Country", "South Korea")]
        let copyRows = PreviewPresentation.infoCopyRows(copyFields)
        let synopsisRows = copyRows.filter { $0["copyLabel"] == "Synopsis" }
        assert(synopsisRows.count == 1 && synopsisRows.first?["copyValue"] == longSynopsis)
        assert(synopsisRows.first?["infoLabel.text"] == "Synopsis")
        assert(copyRows.count == 2 && copyRows[0]["uid"] == "info-0" && copyRows[1]["uid"] == "info-1")
        assert(copyRows.last?["copyValue"] == "South Korea")
        assert(PreviewPresentation.infoCopyRows([("Empty", "")]).isEmpty)
        assert(PreviewPresentation.infoCopyText(title: "Example", fields: copyFields) ==
               "Example\n\nSynopsis: \(longSynopsis)\n\nCountry: South Korea")
        let artID = "000000000000000000000000000000ab"
        assert(PreviewPresentation.sourceLoadingItemID(["sources", artID, "Episode", "0", "", "grid", "Title"]) == artID)
        assert(PreviewPresentation.sourceLoadingItemID(["source-refresh", "source", artID, "Movie", "0", "grid", "Title"]) == artID)
        assert(PreviewPresentation.sourceLoadingItemID(["sources", "bad", "Episode", "0", "", "grid", "Title"]) == nil)
        assert(PreviewPresentation.sourceLoadingItemID(["sources", artID, "Series", "0", "", "grid", "Title"]) == artID)
        assert(PreviewPresentation.sourceLoadingItemID(["context-key", "sources"]) == nil)

        // Logo-first source flow must keep episode/year context while hiding
        // redundant title text, including titles containing the middle dot.
        assert(PreviewPresentation.sourceLogoSubtitle("The Gilded Age · S01E07 · Irresistible Change") == "S01E07 · Irresistible Change")
        assert(PreviewPresentation.sourceLogoSubtitle("A · B · S02E03") == "S02E03")
        assert(PreviewPresentation.sourceLogoSubtitle("Movie · 2026") == "2026")
        assert(PreviewPresentation.sourceLogoSubtitle("Selected movie").isEmpty)
        assert(PreviewPresentation.sourceLogoSubtitle("A · B").isEmpty)

        // Local filtering preserves the full source row and provider ordering.
        let sourceList: [[String: String]] = [
            ["uid": "a", "filename": "Battlestar.Galactica.1978.1080p.BluRay.x264.DTS-FGT.mkv", "sourceName.text": "Comet 1080p", "sourceAudio.tooltip": "DTS", "sourceCached": "0"],
            ["uid": "b", "filename": "Battlestar.Galactica.1979.2160p.HDR.mkv", "sourceName.text": "Torrentio", "sourceLanguages.tooltip": "English · Polish", "sourceCached": "1"],
            ["uid": "c", "filename": "Filename not reported", "sourceName.text": "IPTV VOD", "sourceAudio.tooltip": "Not reported", "sourceCached": "0"],
            ["uid": "d", "filename": "Another.1978.1080p.DTS.mkv", "sourceName.text": "Knaben", "sourceLanguages.tooltip": "Français", "sourceCached": "1"]
        ]
        func matched(_ query: String) -> [String] {
            PreviewPresentation.filteredSources(sourceList, query: query).compactMap { $0["uid"] }
        }
        assert(matched("") == ["a", "b", "c", "d"])
        assert(matched("1978 1080P dts") == ["a", "d"])
        assert(matched("DTS-FGT") == ["a"])
        assert(matched("4K HDR") == ["b"])
        assert(matched("English cached") == ["b"])
        assert(matched("cached") == ["b", "d"])
        assert(matched("francais") == ["d"])
        assert(matched("IPTV") == ["c"])
        assert(matched("not reported") == [])
        assert(matched("Comet HDR") == [])
        assert(PreviewPresentation.filteredSources(sourceList, query: "FGT").first == sourceList.first)
        assert(PreviewPresentation.contentFocusTarget(view: "source", preferred: "sourceFilter") == "sourceFilter")
        assert(PreviewPresentation.sourceLoadingTitle(["source-refresh", "source", "e1", "Episode", "0", "episode", episodeTitle, "previous-version", "1080p"]) == episodeTitle)


        assert(PreviewPresentation.pageCommand(direction: "next", view: "grid", allowed: "1", mode: "catalog", key: "a|B", offset: "12", size: "12", series: "", season: "", episodeOffset: "0") == ["page","next","catalog|a|B","12","12"])
        assert(PreviewPresentation.pageCommand(direction: "previous", view: "grid", allowed: "0", mode: "catalog", key: "a", offset: "0", size: "12", series: "", season: "", episodeOffset: "0") == nil)
        assert(PreviewPresentation.pageCommand(direction: "next", view: "hero", allowed: "1", mode: "", key: "", offset: "0", size: "0", series: "s", season: "ss", episodeOffset: "12") == nil)
        let watched = try item("""
        {"Id":"1","Name":"Example","Type":"Series","ProductionYear":2026,"Status":"Ended","UserData":{"Played":true}}
        """)
        assert(PreviewPresentation.posterSubtitle(watched) == "✓ Watched · 2026")
        let episode = try item("""
        {"Id":"2","Name":"Example","Type":"Episode","ProductionYear":2003,"ParentIndexNumber":1,"IndexNumber":1,"UserData":{"Played":false,"PlaybackPositionTicks":370000000}}
        """)
        assert(PreviewPresentation.posterSubtitle(episode) == "2003 · S01E01 · ▶ 37s")
        assert(PreviewPresentation.resumeMS(episode) == 37000)
        let complete = try item("""
        {"Id":"3","Name":"Example","Type":"Episode","ParentIndexNumber":1,"IndexNumber":12,"UserData":{"Played":true,"PlaybackPositionTicks":0}}
        """)
        assert(PreviewPresentation.posterSubtitle(complete) == "✓ Watched · S01E12")
        assert(PreviewPresentation.resumeMS(complete) == 0)
        assert(PreviewPresentation.episodeActionLabel(complete) == "Replay S01E12")
        let episodeRewatch = try item("""
        {"Id":"rewatch-ep","Name":"Rewatch","Type":"Episode","ParentIndexNumber":3,"IndexNumber":3,"RunTimeTicks":18000000000,"UserData":{"Played":true,"PlayedPercentage":100,"PlaybackPositionTicks":7200000000}}
        """)
        assert(PreviewPresentation.resumeMS(episodeRewatch) == 720000)
        assert(PreviewPresentation.artworkComplete(episodeRewatch))
        assert(PreviewPresentation.artworkProgress(episodeRewatch) == 40)
        assert(PreviewPresentation.episodeRowProgress(episodeRewatch) == 0.4)
        assert(PreviewPresentation.episodeActionLabel(episodeRewatch) == "Resume S03E03 · 12m")
        assert(PreviewPresentation.episodeState(episodeRewatch).contains("Watched"))
        assert(PreviewPresentation.episodeState(episodeRewatch).contains("12m"))
        assert(PreviewPresentation.compactPosterSubtitle(episodeRewatch, hasArtwork: true).contains("12m"))
        assert(PreviewPresentation.episodeFacts(episodeRewatch, hasArtwork: true).contains("12m"))
        assert(PreviewPresentation.episodeWatchSummary([episodeRewatch])?.percent == 100)
        let watchedMovieRewatch = try item("""
        {"Id":"movie-rewatch","Name":"Rewatch","Type":"Movie","ProductionYear":2020,"RunTimeTicks":60000000000,"UserData":{"Played":true,"PlaybackPositionTicks":120000000}}
        """)
        let watchedMovieFinished = try item("""
        {"Id":"movie-finished","Name":"Finished","Type":"Movie","RunTimeTicks":60000000000,"UserData":{"Played":true,"PlaybackPositionTicks":60000000000}}
        """)
        assert(PreviewPresentation.resumeMS(watchedMovieRewatch) == 12000)
        assert(PreviewPresentation.compactPosterSubtitle(watchedMovieRewatch, hasArtwork: true).contains("12s"))
        assert(PreviewPresentation.resumeMS(watchedMovieFinished) == 0)
        assert(PreviewPresentation.moviePlaybackLabel(resume: 0, watched: true) == "Replay")
        assert(PreviewPresentation.movieDetailPlaybackLabel(resume: 0, watched: false) == "Play")
        assert(PreviewPresentation.movieDetailPlaybackLabel(resume: 0, watched: true) == "Replay")
        assert(PreviewPresentation.movieDetailPlaybackLabel(resume: 2_880_000, watched: false) == "Resume · 48m")
        assert(PreviewPresentation.movieDetailPlaybackLabel(resume: 2_880_000, watched: true) == "Resume · 48m")
        assert(PreviewPresentation.artworkComplete(watchedMovieRewatch))
        assert(PreviewPresentation.artworkProgress(watchedMovieRewatch) == 1)
        assert(PreviewPresentation.artworkProgress(watchedMovieFinished) == nil)
        let unknown = try item("""
        {"Id":"4","Name":"Example","Type":"Movie","ProductionYear":1997}
        """)
        assert(PreviewPresentation.posterSubtitle(unknown) == "1997 · Movie · ?")
        let folder = try item("""
        {"Id":"5","Name":"Example","Type":"CollectionFolder","CollectionType":"tvshows","UserData":{"Played":true}}
        """)
        assert(!PreviewPresentation.isWatched(folder))
        assert(PreviewPresentation.posterSubtitle(folder) == "tvshows")
        assert(PreviewPresentation.durationLabel(1) == "<1s")
        assert(PreviewPresentation.durationLabel(3661000) == "1h01m")
        let season = try item("""
        {"Id":"6","Name":"Season 1","Type":"Season","ChildCount":12,"UserData":{"UnplayedItemCount":3}}
        """)
        assert(PreviewPresentation.seasonFacts(season) == "3 unwatched · 12 total")
        assert(PreviewPresentation.heroFacts(watched).contains("✓ Watched"))
        let continuing = try item("""
        {"Id":"show","Name":"Continuing","Type":"Series","Status":"Continuing","ChildCount":1,"ProductionYear":2026,"UserData":{"Played":true,"PlayedPercentage":100,"UnplayedItemCount":0}}
        """)
        assert(PreviewPresentation.seriesCaughtUp(continuing))
        assert(!PreviewPresentation.isWatched(continuing))
        assert(!PreviewPresentation.artworkComplete(continuing))
        assert(PreviewPresentation.progressPercent(continuing) == nil)
        assert(PreviewPresentation.artworkProgress(continuing) == nil)
        assert(PreviewPresentation.caughtUpArtworkProgress(continuing) == nil)
        assert(PreviewPresentation.artworkProgress(watched) == nil)
        assert(PreviewPresentation.caughtUpArtworkProgress(watched) == nil)
        assert(PreviewPresentation.caughtUpArtworkProgress(watched, hasUnaired: true) == nil)
        assert(PreviewPresentation.posterSubtitle(continuing) == "Caught up · 2026")
        assert(PreviewPresentation.heroFacts(continuing).contains("Caught up"))
        assert(!PreviewPresentation.heroFacts(continuing).contains("✓ Watched"))
        assert(PreviewPresentation.seriesWatchLabel(watched, hasUnaired: true) == "Caught up")
        assert(!PreviewPresentation.seriesCompleted(watched, hasUnaired: true))
        assert(PreviewPresentation.heroFacts(watched, hasUnaired: true).contains("Caught up"))
        let unknownStatus = try item("""
        {"Id":"show","Name":"Unknown status","Type":"Series","UserData":{"Played":true}}
        """)
        assert(PreviewPresentation.seriesWatchLabel(unknownStatus) == "Caught up")
        assert(!PreviewPresentation.artworkComplete(unknownStatus))
        assert(PreviewPresentation.artworkProgress(unknownStatus) == nil)
        let contradictory = try item("""
        {"Id":"show","Name":"Contradictory","Type":"Series","Status":"Ended","UserData":{"Played":true,"PlayedPercentage":100,"UnplayedItemCount":1}}
        """)
        assert(!PreviewPresentation.artworkComplete(contradictory))
        assert(PreviewPresentation.unwatchedBadge(contradictory) == "1")
        let futureOnly = try item("""
        {"Id":"show","Name":"Future","Type":"Series","Status":"Continuing","UserData":{"Played":false,"PlayedPercentage":0,"UnplayedItemCount":0}}
        """)
        assert(PreviewPresentation.seriesWatchLabel(futureOnly) == nil)
        assert(!PreviewPresentation.artworkComplete(futureOnly))
        assert(PreviewPresentation.artworkProgress(futureOnly) == nil)
        assert(PreviewPresentation.artworkProgress(contradictory) == nil)
        assert(PreviewPresentation.heroFacts(episode).contains("Resume 37s"))
        let rich = try item("""
        {"Id":"7","Name":"Example","Type":"Series","ProductionYear":2026,"Status":"Continuing","OfficialRating":"TV-MA","Genres":["Drama"],"People":[{"Name":"Actor","Role":"Lead","Type":"Actor"}],"Studios":[{"Name":"Studio"}],"aiostreams":{"ratings":[{"source":"imdb","value":7.8,"scale":10},{"source":"trakt","value":75,"scale":100}]}}
        """)
        assert(PreviewPresentation.scores(rich) == ["IMDb 7.8", "Trakt 75%"])
        assert(PreviewPresentation.heroFacts(rich).contains("2026–"))
        assert(PreviewPresentation.heroFacts(rich).contains("TV-MA"))
        assert(PreviewPresentation.detailRows(rich).contains { $0.0 == "Actor" && $0.1 == "Actor · Lead" })
        let badges = PreviewPresentation.ratingBadges(rich)
        assert(badges.map(\.icon) == ["imdb", "trakt"])
        assert(badges.map(\.value) == ["7.8", "75%"])
        // Six ratings must not collapse to +1; all nine usual providers fit.
        assert(PreviewPresentation.heroRatingCount(widths: Array(repeating: 62, count: 6), budget: 690, hintWidth: 80) == 6)
        assert(PreviewPresentation.heroRatingCount(widths: Array(repeating: 65, count: 9), budget: 690, hintWidth: 80) == 9)
        assert(PreviewPresentation.heroRatingCount(widths: [100, 100, 100], budget: 250, hintWidth: 80) == 1)
        assert(PreviewPresentation.heroRatingCount(widths: [], budget: 690, hintWidth: 80) == 0)
        assert(PreviewPresentation.heroRatingCount(widths: Array(repeating: 20, count: 13), budget: 690, hintWidth: 80) == PreviewPresentation.heroRatingSlots)
        assert(PreviewPresentation.extraInfo(rich).contains { $0.0 == "All ratings" && $0.1.contains("IMDb 7.8") && $0.1.contains("Trakt 75%") })
        assert(PreviewPresentation.compactPosterSubtitle(watched, hasArtwork: true) == "2026 · Series")
        assert(PreviewPresentation.compactPosterSubtitle(watched, hasArtwork: false).contains("Watched"))
        assert(PreviewPresentation.episodeFacts(complete, hasArtwork: true).isEmpty)
        let diagnostic = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("""
        {"Id":"a1110100000001a1a0ffffffff000000","Type":"Placeholder","Name":"[IPTV VOD] Scrape Summary","aiostreams":{"type":"statistic","description":"Status : SUCCESS · Streams : 0"}}
        """.utf8))
        assert(diagnostic.isNotice)
        assert(diagnostic.explicitVersionID(itemID: "a1110100000001a1a0ffffffff000001") == nil)
        assert(PreviewPresentation.noticeFacts(diagnostic) == "Success · 0 streams · Not playable")
        let alias = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("""
        {"Id":"a1110100000001a1a0ffffffff000000","Type":"Default","aiostreams":{"id":"a1110100000001a1a0ffffffff000001","name":"HD release","resolution":"1080p","encode":"HEVC","visualTags":["HDR"],"audioTags":["Atmos"]}}
        """.utf8))
        assert(alias.explicitVersionID(itemID: "a1110100000001a1a0ffffffff000000") == "a1110100000001a1a0ffffffff000001")
        assert(PreviewPresentation.sourceFacts(alias).contains("1080p · HEVC · HDR · Atmos"))
        let resumeEpisode = try item("""
        {"Id":"e1","Name":"Resume","Type":"Episode","SeriesId":"s1","UserData":{"LastPlayedDate":"2026-12-01T00:00:00Z","PlaybackPositionTicks":10000000}}
        """)
        let nextEpisode = try item("""
        {"Id":"e2","Name":"Next","Type":"Episode","SeriesId":"s1","aiostreams":{"showWatchedAt":"2026-12-12T00:00:00Z"}}
        """)
        let other = try item("""
        {"Id":"e3","Name":"Other","Type":"Episode","SeriesId":"s2","aiostreams":{"showWatchedAt":"2026-12-11T00:00:00Z"}}
        """)
        assert(PreviewPresentation.mergedContinue(resume: [resumeEpisode], next: [nextEpisode, other]).map(\.Id) == ["e2", "e3"])
        let recent = PreviewPresentation.boundedContinue(resume: [resumeEpisode], next: [nextEpisode, other])
        assert(recent.nextIDs == Set(["e2", "e3"]))
        // Resume disappearance is ambiguous; never resurrect an older Next Up
        // entry until a subsequent query has observed the transition.
        let beforeTransition = Date(timeIntervalSince1970: 100)
        let transition = Date(timeIntervalSince1970: 110)
        let afterTransition = Date(timeIntervalSince1970: 120)
        let pending = PreviewPresentation.continuePendingTransitions(previous: [resumeEpisode], current: [],
            pending: [:], observed: transition, nextStarted: beforeTransition)
        assert(pending["s1"] == transition)
        assert(PreviewPresentation.continueVisibleNext([nextEpisode, other], pending: pending,
            nextStarted: beforeTransition).map(\.Id) == ["e3"])
        assert(PreviewPresentation.continueVisibleNext([nextEpisode, other], pending: pending,
            nextStarted: afterTransition).map(\.Id) == ["e2", "e3"])
        assert(PreviewPresentation.continuePendingTransitions(previous: [resumeEpisode], current: [resumeEpisode],
            pending: pending, observed: afterTransition, nextStarted: beforeTransition).isEmpty)
        assert(PreviewPresentation.continuePendingTransitions(previous: [], current: [],
            pending: pending, observed: afterTransition, nextStarted: afterTransition).isEmpty)
        do {
            // Beta 13: the actual socket DTO and projection, independent of transport.
            let liveID = "a1110100000001a1a0ffffffff000001"
            let nextID = "a1110100000001a1a0ffffffff000002"
            let liveSeries = "a1110100000001a1a0ffffffff000003"
            let liveItem = try item("""
            {"Id":"\(liveID)","Name":"Playing","Type":"Episode","SeriesId":"\(liveSeries)","RunTimeTicks":600000000,"UserData":{"LastPlayedDate":"2026-12-01T00:00:00Z","Played":false,"PlaybackPositionTicks":10000000}}
            """)
            let liveNext = try item("""
            {"Id":"\(nextID)","Name":"Next","Type":"Episode","SeriesId":"\(liveSeries)","aiostreams":{"showWatchedAt":"2026-12-01T00:00:00Z"}}
            """)
            let frame = try JSONDecoder().decode(PreviewPresentation.ContinueEventFrame.self, from: Data("""
            {"MessageType":"UserDataChanged","Data":{"UserId":"test","UserDataList":[{"ItemId":"\(liveID)","Played":true,"PlaybackPositionTicks":300000000,"LastPlayedDate":"2026-12-19T06:15:29.774Z"}]}}
            """.utf8))
            let liveEvent = frame.Data!.UserDataList[0]
            let delta = PreviewPresentation.ContinueDelta(event: liveEvent, received: transition, item: liveItem)
            let projected = PreviewPresentation.continueEventProjection(resume: [liveItem], next: [liveNext], events: [liveID:delta], nextStarted: beforeTransition)
            assert(projected.resume.first?.UserData?.PlaybackPositionTicks == 300000000)
            assert(projected.resume.first?.UserData?.Played == true) // rewatch remains resumable
            assert(projected.resume.first?.UserData?.PlayedPercentage == 50)
            assert(projected.next.isEmpty)
            let staleEvent = PreviewPresentation.ContinueEvent(ItemId: liveID, Played: false, PlaybackPositionTicks: 1,
                PlayedPercentage: nil, LastPlayedDate: "2026-11-01T00:00:00Z", IsFavorite: nil)
            assert(PreviewPresentation.continueEventItem(liveItem, event: staleEvent) == nil)
            assert(PreviewPresentation.continueEventItem(liveNext, event: liveEvent) == nil)
            let doneEvent = PreviewPresentation.ContinueEvent(ItemId: liveID, Played: true, PlaybackPositionTicks: 0,
                PlayedPercentage: nil, LastPlayedDate: "2026-12-19T06:16:00Z", IsFavorite: nil)
            let doneDelta = PreviewPresentation.ContinueDelta(event: doneEvent, received: transition, item: liveItem, wasResume: true)
            let finished = PreviewPresentation.continueEventProjection(resume: [liveItem], next: [liveNext], events: [liveID:doneDelta], nextStarted: beforeTransition)
            assert(finished.resume.isEmpty && finished.next.isEmpty && finished.transition)
            let reconciled = PreviewPresentation.continueEventProjection(resume: [liveItem], next: [liveNext], events: [liveID:doneDelta], nextStarted: afterTransition)
            assert(reconciled.resume.isEmpty && reconciled.next.map(\.Id) == [nextID] && !reconciled.transition)
            let startEvent = PreviewPresentation.ContinueEvent(ItemId: nextID, Played: false, PlaybackPositionTicks: 830000,
                PlayedPercentage: nil, LastPlayedDate: "2026-12-19T06:16:37.672Z", IsFavorite: nil)
            let startDelta = PreviewPresentation.ContinueDelta(event: startEvent, received: afterTransition, item: liveNext)
            let autoplay = PreviewPresentation.continueEventProjection(resume: [liveItem], next: [liveNext], events: [liveID:doneDelta, nextID:startDelta], nextStarted: beforeTransition)
            assert(autoplay.resume.map(\.Id) == [nextID] && autoplay.next.isEmpty)
            let hydrated = PreviewPresentation.continueEventProjection(resume: [], next: [], events: [nextID:startDelta], nextStarted: nil)
            assert(hydrated.resume.first?.Id == nextID)
            let unknown = PreviewPresentation.ContinueDelta(event: startEvent, received: afterTransition, item: nil)
            assert(PreviewPresentation.continueEventProjection(resume: [], next: [], events: [nextID:unknown], nextStarted: nil).resume.isEmpty)
            // Beta 15: no time-only eviction at five minutes; bounded raw REST acknowledgement.
            let pending = [liveID: delta]
            let later = transition.addingTimeInterval(360)
            assert(PreviewPresentation.continueOrderedEvents(pending, now: later) == [liveID])
            assert(PreviewPresentation.continueOrderedEvents(pending, now: transition.addingTimeInterval(86401)).isEmpty)
            assert(PreviewPresentation.continueSameEvent(liveEvent, liveEvent))
            assert(!PreviewPresentation.continueSameEvent(liveEvent, doneEvent))
            let confirmed = projected.resume[0]
            // An unacknowledged 13.98-minute S02E03 can survive capped
            // refreshes. Clear only after the same item confirms completion.
            do {
                let progress = PreviewPresentation.ContinueEvent(ItemId: liveID, Played: false,
                    PlaybackPositionTicks: 8388000000, PlayedPercentage: nil,
                    LastPlayedDate: "2026-12-19T06:15:29Z", IsFavorite: nil)
                var orphan = PreviewPresentation.ContinueDelta(event: progress, received: transition, item: liveItem)
                let complete = try item("""
                {"Id":"\(liveID)","Name":"Episode","Type":"Episode","ParentIndexNumber":2,"IndexNumber":3,"SeriesId":"\(liveSeries)","UserData":{"Played":true,"PlaybackPositionTicks":0,"LastPlayedDate":"2026-12-19T06:45:00Z"}}
                """)
                func check(_ item: JellyfinItem, _ current: PreviewPresentation.ContinueDelta) -> Bool {
                    PreviewPresentation.continueVerifiedCompletion(liveID, pending: orphan, current: current, item: item)
                }
                func needs(_ date: Date, _ ids: Set<String>) -> Bool {
                    PreviewPresentation.continueNeedsVerification(liveID, delta: orphan, resumeIDs: ids, started: date)
                }
                assert(needs(later, []))
                assert(!needs(transition.addingTimeInterval(89), []))
                assert(!needs(later, [liveID]))
                assert(check(complete, orphan))
                assert(!check(confirmed, orphan)) // played with a real rewatch offset
                assert(!check(liveNext, orphan))
                let unknownTicks = try item("""
                {"Id":"\(liveID)","Name":"Episode","Type":"Episode","UserData":{"Played":true}}
                """)
                let prior = try item("""
                {"Id":"\(liveID)","Name":"Episode","Type":"Episode","UserData":{"Played":true,"PlaybackPositionTicks":0,"LastPlayedDate":"2026-12-01T00:00:00Z"}}
                """)
                assert(!check(unknownTicks, orphan))
                assert(!check(prior, orphan))
                let replacement = PreviewPresentation.ContinueDelta(event: progress, received: later, item: liveItem)
                assert(!check(complete, replacement))
                orphan.lastVerification = later
                assert(!needs(later, []))
                assert(needs(later.addingTimeInterval(121), []))
                orphan.acknowledged = later
                assert(!needs(later.addingTimeInterval(121), []))
            }
            let stale = PreviewPresentation.continueReconcileEvents(pending, resume: [confirmed],
                resumeStarted: beforeTransition, next: [], nextStarted: afterTransition, now: later)
            assert(stale[liveID]?.acknowledged == nil)
            let missing = PreviewPresentation.continueReconcileEvents(pending, resume: [],
                resumeStarted: afterTransition, next: [], nextStarted: afterTransition, now: later)
            assert(missing[liveID]?.acknowledged == nil)
            let conflict = PreviewPresentation.continueReconcileEvents(pending, resume: [confirmed],
                resumeStarted: afterTransition, next: [liveNext], nextStarted: afterTransition, now: later)
            assert(conflict[liveID]?.acknowledged == nil)
            let ack = PreviewPresentation.continueReconcileEvents(pending, resume: [confirmed],
                resumeStarted: afterTransition, next: [], nextStarted: afterTransition, now: later)
            assert(ack[liveID]?.acknowledged == later)
            assert(PreviewPresentation.continueOrderedEvents([liveID:ack[liveID]!, nextID:startDelta], now: later) == [nextID,liveID])
            let guardProjection = PreviewPresentation.continueEventProjection(resume: [liveItem], next: [],
                events: ack, nextStarted: later, resumeStarted: later.addingTimeInterval(1))
            assert(guardProjection.resume.first?.UserData?.PlaybackPositionTicks == 300000000)
            let omitted = PreviewPresentation.continueEventProjection(resume: [], next: [],
                events: ack, nextStarted: later, resumeStarted: later.addingTimeInterval(1))
            assert(omitted.resume.isEmpty)
            let newer = PreviewPresentation.continueEventItem(liveItem, event: doneEvent)!
            let superseded = PreviewPresentation.continueReconcileEvents(pending, resume: [newer],
                resumeStarted: afterTransition, next: [], nextStarted: afterTransition, now: later)
            assert(superseded.isEmpty)
            let completedPending = PreviewPresentation.continueReconcileEvents([liveID:doneDelta], resume: [],
                resumeStarted: afterTransition, next: [], nextStarted: afterTransition, now: later)
            assert(completedPending[liveID]?.acknowledged == nil)
            let hydratedPending = PreviewPresentation.continueReconcileEvents([nextID:unknown],
                resume: hydrated.resume, resumeStarted: later, next: [], nextStarted: later, now: later)
            assert(hydratedPending[nextID]?.item != nil)
            assert(hydratedPending[nextID]?.acknowledged == later)
            let seekBack = PreviewPresentation.ContinueEvent(ItemId: liveID, Played: true,
                PlaybackPositionTicks: 20000000, PlayedPercentage: nil,
                LastPlayedDate: "2026-12-19T06:16:10Z", IsFavorite: nil)
            let seekDelta = PreviewPresentation.ContinueDelta(event: seekBack, received: later, item: confirmed)
            let seekProjection = PreviewPresentation.continueEventProjection(resume: [confirmed], next: [],
                events: [liveID:seekDelta], nextStarted: later, resumeStarted: afterTransition)
            assert(seekProjection.resume.first?.UserData?.PlaybackPositionTicks == 20000000)
            let roundTrip = try JSONDecoder().decode(PreviewPresentation.ContinueDelta.self,
                from: JSONEncoder().encode(ack[liveID]!))
            assert(roundTrip.acknowledged == later)
            // Existing Beta 14 journal entries omit the new optional field.
            let legacy = try JSONDecoder().decode(PreviewPresentation.ContinueDelta.self,
                from: JSONEncoder().encode(delta))
            assert(legacy.acknowledged == nil)
        }
        let releaseOnly = try item("""
        {"Id":"e4","Name":"New release","Type":"Episode","SeriesId":"s3","PremiereDate":"2026-12-31T00:00:00Z","aiostreams":{"showWatchedAt":"2026-11-01T00:00:00Z"}}
        """)
        assert(PreviewPresentation.mergedContinue(resume: [resumeEpisode], next: [releaseOnly]).map(\.Id) == ["e1", "e4"])
        let capped = PreviewPresentation.boundedContinue(resume: try (0..<24).map { i in
            try item("{\"Id\":\"movie-\(i)\",\"Name\":\"Movie\",\"Type\":\"Movie\"}")
        }, next: [], limit: 12)
        assert(capped.items.count == 12)
        let lastBounded = PreviewPresentation.continueWindow(total: 48, offset: 48)
        assert(lastBounded.start == 36 && lastBounded.end == 48)
        let shortBounded = PreviewPresentation.continueWindow(total: 47, offset: 48)
        assert(shortBounded.start == 36 && shortBounded.end == 47)
        assert(PreviewPresentation.cast(rich).count == 1)
        assert(!PreviewPresentation.extraInfo(rich).contains { $0.0 == "Ratings" || $0.0 == "Genres" || $0.0 == "Actor" })
        let many = try item("""
        {"Id":"cast","Name":"Cast","People":[{"Name":"Director","Type":"Director"},{"Name":"A","Type":"Actor"},{"Name":"B","Type":"Actor"},{"Name":"C","Type":"Actor"},{"Name":"D","Type":"Actor"},{"Name":"E","Type":"Actor"},{"Name":"F","Type":"Actor"}]}
        """)
        assert(PreviewPresentation.cast(many).compactMap(\.Name) == ["A","B","C","D","E","F"])
        assert(PreviewPresentation.crew(many).compactMap(\.Name) == ["Director"])
        let undatedA = try item("""
        {"Id":"A-1","Name":"First","Type":"Movie"}
        """)
        let undatedDuplicate = try item("""
        {"Id":"a1","Name":"Duplicate","Type":"Movie"}
        """)
        let undatedB = try item("""
        {"Id":"b2","Name":"Second","Type":"Movie"}
        """)
        let stable = PreviewPresentation.mergedContinue(resume: [undatedA], next: [undatedDuplicate, undatedB])
        assert(stable.map(\.Id) == ["A-1", "b2"])
        assert(PreviewPresentation.mergedContinue(resume: [], next: []).isEmpty)
        let seriesKey = "0123456789abcdef0123456789abcdef"
        let episodeKey = "abcdef0123456789abcdef0123456789"
        let episodeDetail = try item("""
        {"Id":"\(episodeKey)","Name":"Episode 2","Type":"Episode","SeriesId":"\(seriesKey)","ParentIndexNumber":1,"IndexNumber":2,"UserData":{"PlaybackPositionTicks":4200000000}}
        """)
        assert(PreviewPresentation.detailID(episodeDetail) == seriesKey)
        assert(PreviewPresentation.resumeMS(episodeDetail) == 420000)
        let movieCatalog = try item("""
        {"Id":"\(seriesKey)","Name":"TMDB Trending","CollectionType":"movies"}
        """)
        let seriesCatalog = try item("""
        {"Id":"\(episodeKey)","Name":"TMDB Trending","CollectionType":"tvshows"}
        """)
        assert(PreviewPresentation.filteredCatalogs([movieCatalog, seriesCatalog], group: "series", term: "TMDB").map(\.Id) == [episodeKey])
        assert(PreviewPresentation.filteredCatalogs([movieCatalog, seriesCatalog], group: "all", term: "trending movies").map(\.Id) == [seriesKey])
        assert(PreviewPresentation.filteredCatalogs([movieCatalog, movieCatalog], group: "all", term: "").count == 1)
        let aggregate = try item("""
        {"Id":"show","Name":"Show","Type":"Series","ChildCount":2,"UserData":{"Played":false,"PlayedPercentage":75,"UnplayedItemCount":3}}
        """)
        assert(PreviewPresentation.progressPercent(aggregate) == 75)
        let missingAggregate = try item("""
        {"Id":"show","Name":"Show","Type":"Series","ChildCount":2,"UserData":{"UnplayedItemCount":3}}
        """)
        assert(PreviewPresentation.progressPercent(missingAggregate) == nil)
        let episodeProgress = try item("""
        {"Id":"ep","Name":"Episode","Type":"Episode","RunTimeTicks":600000000,"UserData":{"PlaybackPositionTicks":150000000}}
        """)
        assert(PreviewPresentation.progressPercent(episodeProgress) == 25)
        let movieProgress = try item("""
        {"Id":"movie","Name":"Movie","Type":"Movie","RunTimeTicks":100,"UserData":{"PlayedPercentage":40,"PlaybackPositionTicks":90}}
        """)
        assert(PreviewPresentation.progressPercent(movieProgress) == 40)
        let watchedProgress = try item("""
        {"Id":"movie","Name":"Movie","Type":"Movie","UserData":{"Played":true}}
        """)
        assert(PreviewPresentation.progressPercent(watchedProgress) == 100)
        let nextProgress = try item("""
        {"Id":"next","Name":"Next","Type":"Episode","RunTimeTicks":100,"UserData":{"PlayedPercentage":0,"PlaybackPositionTicks":0}}
        """)
        assert(PreviewPresentation.progressPercent(nextProgress) == nil)
        let overflowProgress = try item("""
        {"Id":"movie","Name":"Movie","Type":"Movie","UserData":{"PlayedPercentage":125}}
        """)
        assert(PreviewPresentation.progressPercent(overflowProgress) == 100)
        let noRuntime = try item("""
        {"Id":"movie","Name":"Movie","Type":"Movie","RunTimeTicks":0,"UserData":{"PlaybackPositionTicks":10}}
        """)
        assert(PreviewPresentation.progressPercent(noRuntime) == nil)
        assert(PreviewPresentation.artworkComplete(watchedProgress))
        assert(PreviewPresentation.artworkProgress(watchedProgress) == nil)
        let movieRewatch48 = try item("""
        {"Id":"movie-rewatch48","Name":"Rewatch","Type":"Movie","RunTimeTicks":60000000000,"UserData":{"Played":true,"PlayedPercentage":100,"PlaybackPositionTicks":28800000000}}
        """)
        assert(PreviewPresentation.artworkComplete(movieRewatch48))
        assert(PreviewPresentation.artworkProgress(movieRewatch48) == 48)
        assert(PreviewPresentation.movieDetailPlaybackLabel(resume: PreviewPresentation.resumeMS(movieRewatch48), watched: true) == "Resume · 48m")
        assert(PreviewPresentation.artworkComplete(overflowProgress))
        assert(PreviewPresentation.artworkProgress(overflowProgress) == nil)
        assert(PreviewPresentation.artworkProgress(aggregate) == 75)
        assert(PreviewPresentation.artworkProgress(nextProgress) == nil)
        let nearlyComplete = try item("""
        {"Id":"movie","Name":"Movie","Type":"Movie","UserData":{"Played":false,"PlayedPercentage":99.8}}
        """)
        assert(PreviewPresentation.progressPercent(nearlyComplete) == 99)
        assert(!PreviewPresentation.artworkComplete(nearlyComplete))
        assert(PreviewPresentation.artworkProgress(nearlyComplete) == 99)
        let endPosition = try item("""
        {"Id":"episode","Name":"Episode","Type":"Episode","RunTimeTicks":1000,"UserData":{"PlaybackPositionTicks":1000}}
        """)
        assert(PreviewPresentation.artworkComplete(endPosition))
        assert(PreviewPresentation.artworkProgress(endPosition) == nil)
        let nearEndPosition = try item("""
        {"Id":"episode","Name":"Episode","Type":"Episode","RunTimeTicks":1000,"UserData":{"PlaybackPositionTicks":999}}
        """)
        assert(PreviewPresentation.artworkProgress(nearEndPosition) == 99)
        let epMetadata = try item("""
        {"Id":"ep","Name":"Episode 2","Type":"Episode","ParentIndexNumber":1,"IndexNumber":2,"PremiereDate":"2020-12-01T00:00:00Z","Overview":"An episode synopsis.","RunTimeTicks":23400000000,"OfficialRating":"TV-MA","CommunityRating":8.5,"UserData":{"Played":false,"PlaybackPositionTicks":6000000000}}
        """)
        let fixedNow = Date(timeIntervalSince1970: 1797120000)
        assert(PreviewPresentation.episodeRelease(epMetadata, now: fixedNow) == "Aired 1 Dec 2020")
        assert(PreviewPresentation.episodeOverview(epMetadata) == "An episode synopsis.")
        let longEpisodeSynopsis = String(repeating: "A longer description of the episode. ", count: 100) + "Final sentence."
        let longEpisode = try item("""
        {"Id":"long","Name":"Long synopsis","Type":"Episode","Overview":"\(longEpisodeSynopsis)"}
        """)
        assert(PreviewPresentation.episodeOverview(longEpisode) == longEpisodeSynopsis)
        assert(PreviewPresentation.episodePreviewFacts(epMetadata).contains("TV-MA"))
        assert(!PreviewPresentation.episodePreviewFacts(epMetadata).contains("★"))
        assert(PreviewPresentation.episodeRating(epMetadata) == "★ 8.5")
        assert(PreviewPresentation.episodeRating(nextProgress).isEmpty)
        assert(PreviewPresentation.assumedIMDbEpisodeValue(epMetadata, enabled: false) == nil)
        assert(PreviewPresentation.assumedIMDbEpisodeValue(epMetadata, enabled: true) == "8.5")
        assert(PreviewPresentation.assumedIMDbEpisodeValue(nextProgress, enabled: true) == nil)
        for invalid in [0.0, -1.0, 10.1] {
            let unrated = try item("""
            {"Id":"ep","Name":"Episode","Type":"Episode","CommunityRating":\(invalid)}
            """)
            assert(PreviewPresentation.assumedIMDbEpisodeValue(unrated, enabled: true) == nil)
        }
        let nonEpisodeScore = try item("""
        {"Id":"movie","Name":"Movie","Type":"Movie","CommunityRating":8.5}
        """)
        assert(PreviewPresentation.assumedIMDbEpisodeValue(nonEpisodeScore, enabled: true) == nil)
        let explicitEpisodeScore = try item("""
        {"Id":"ep","Name":"Episode","Type":"Episode","CommunityRating":8.5,"aiostreams":{"ratings":[{"source":"trakt","value":85,"scale":100}]}}
        """)
        assert(PreviewPresentation.assumedIMDbEpisodeValue(explicitEpisodeScore, enabled: true) == nil)
        let ratingID = "0123456789abcdef0123456789abcdef"
        let ratingItem = try item("""
        {"Id":"\(ratingID)","Name":"Episode","Type":"Episode","CommunityRating":8.1}
        """)
        let ratingZero = try item("""
        {"Id":"\(ratingID)","Name":"Episode","Type":"Episode","CommunityRating":0}
        """)
        let ratingNew = try item("""
        {"Id":"\(ratingID)","Name":"Episode","Type":"Episode","CommunityRating":9.2}
        """)
        let ratingNil = try item("""
        {"Id":"\(ratingID)","Name":"Episode","Type":"Episode"}
        """)
        let ratingKey = PreviewEpisodeRatingCache.key(seriesID: ratingID, seasonID: ratingID, item: ratingItem)!
        var ratings = PreviewEpisodeRatingCache()
        let ratingDate = Date(timeIntervalSince1970: 100000)
        let later = ratingDate.addingTimeInterval(100)
        assert(ratings.resolve(ratingZero, key: ratingKey, enabled: true, unaired: false, fresh: true, now: ratingDate) == nil)
        assert(ratings.resolve(ratingItem, key: ratingKey, enabled: true, unaired: false, fresh: true, now: ratingDate)?.value == "8.1")
        assert(ratings.resolve(ratingZero, key: ratingKey, enabled: true, unaired: false, fresh: true, now: later)?.cached == true)
        assert(ratings.resolve(ratingNil, key: ratingKey, enabled: true, unaired: false, fresh: true, now: later)?.value == "8.1")
        assert(ratings.resolve(ratingZero, key: ratingKey, enabled: false, unaired: false, fresh: true, now: later) == nil)
        assert(ratings.resolve(ratingZero, key: "different-episode", enabled: true, unaired: false, fresh: true, now: later) == nil)
        assert(ratings.resolve(ratingItem, key: ratingKey, enabled: true, unaired: false, fresh: false, now: later)?.cached == false)
        assert(ratings.entries[ratingKey]?.observedAt == ratingDate)
        assert(ratings.resolve(ratingZero, key: ratingKey, enabled: true, unaired: false, fresh: true, now: ratingDate.addingTimeInterval(86401)) == nil)
        assert(ratings.resolve(ratingNew, key: ratingKey, enabled: true, unaired: false, fresh: true, now: later)?.value == "9.2")
        assert(ratings.resolve(ratingZero, key: ratingKey, enabled: true, unaired: false, fresh: true, now: later)?.value == "9.2")
        let ratingTestFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: ratingTestFile) }
        try ratings.save(to: ratingTestFile)
        assert(PreviewEpisodeRatingCache.load(from: ratingTestFile) == ratings)
        assert(ratings.resolve(explicitEpisodeScore, key: ratingKey, enabled: true, unaired: false, fresh: true, now: later) == nil)
        assert(ratings.entries[ratingKey] == nil)
        _ = ratings.resolve(ratingItem, key: ratingKey, enabled: true, unaired: false, fresh: true, now: later)
        assert(ratings.resolve(ratingZero, key: ratingKey, enabled: true, unaired: true, fresh: true, now: later) == nil)
        assert(ratings.entries[ratingKey] == nil)
        assert(PreviewEpisodeRatingCache.key(seriesID: "invalid", seasonID: ratingID, item: ratingItem) == nil)
        assert(PreviewPresentation.episodeActionLabel(epMetadata) == "Resume S01E02 · 10m")
        assert(PreviewPresentation.episodeState(epMetadata).hasPrefix("▶ Resume"))
        let futureEP = try item("""
        {"Id":"ep","Name":"Future","Type":"Episode","PremiereDate":"2030-01-02"}
        """)
        assert(PreviewPresentation.episodeRelease(futureEP, now: fixedNow) == "Airs 2 Jan 2030")
        assert(PreviewPresentation.episodeOverview(futureEP) == "No episode synopsis available.")
        assert(PreviewPresentation.episodeRelease(nextProgress, now: fixedNow) == "Release date unavailable")
        assert(PreviewPresentation.unwatchedBadge(aggregate) == "3")
        assert(PreviewPresentation.unwatchedBadge(watchedProgress) == nil)
        assert(PreviewPresentation.unwatchedBadge(nextProgress) == nil)
        let bigSeason = try item("""
        {"Id":"season","Name":"Specials","Type":"Season","ChildCount":258,"UserData":{"UnplayedItemCount":258,"Played":false}}
        """)
        assert(PreviewPresentation.unwatchedBadge(bigSeason) == "99+")
        let doneSeason = try item("""
        {"Id":"season","Name":"Season 1","Type":"Season","ChildCount":12,"UserData":{"UnplayedItemCount":0,"Played":true}}
        """)
        assert(PreviewPresentation.unwatchedBadge(doneSeason) == nil)
        assert(PreviewPresentation.episodeRowProgress(episodeProgress) == 0.25)
        assert(PreviewPresentation.episodeRowProgress(watchedProgress) == nil)
        assert(PreviewPresentation.episodeRowProgress(nextProgress) == nil)
        assert(!PreviewPresentation.acceptsClick(previous: "", target: "posters", uid: "a"))
        assert(PreviewPresentation.acceptsClick(previous: "posters|a", target: "posters", uid: "a"))
        assert(!PreviewPresentation.acceptsClick(previous: "posters|a", target: "posters", uid: "b"))
        assert(!PreviewPresentation.acceptsClick(previous: "posters|a", target: "seasonGrid", uid: "a"))
        assert(!PreviewPresentation.acceptsClick(previous: "posters|", target: "posters", uid: ""))
        // Initial focused single/multiple season and preferred episode share
        // the same policy: one click on the highlighted row activates.
        let initialSeason = PreviewPresentation.initialClickArm(target: "seasonGrid", uid: "s1")
        assert(PreviewPresentation.acceptsClick(previous: initialSeason, target: "seasonGrid", uid: "s1"))
        assert(!PreviewPresentation.acceptsClick(previous: initialSeason, target: "seasonGrid", uid: "s2"))
        assert(PreviewPresentation.acceptsClick(previous: "seasonGrid|s2", target: "seasonGrid", uid: "s2"))
        let initialEpisode = PreviewPresentation.initialClickArm(target: "heroRows", uid: "e6")
        assert(PreviewPresentation.acceptsClick(previous: initialEpisode, target: "heroRows", uid: "e6"))
        assert(!PreviewPresentation.acceptsClick(previous: initialEpisode, target: "heroRows", uid: "e1"))
        assert(!PreviewPresentation.acceptsClick(previous: initialSeason, target: "heroRows", uid: "s1"))
        assert(PreviewPresentation.initialClickArm(target: "heroRows", uid: "").isEmpty)
        assert(PreviewPresentation.initialClickArm(target: "seasonGrid", uid: "(null)").isEmpty)
        assert(PreviewPresentation.initialClickArm(target: "posters", uid: "a").isEmpty)
        let showID = "0123456789abcdef0123456789abcdef"
        let episodeID = "abcdef0123456789abcdef0123456789"
        let scoped = try item("""
        {"Id":"\(episodeID)","Name":"Next","Type":"Episode","SeriesId":"\(showID)","ParentIndexNumber":2,"IndexNumber":10,"UserData":{"Played":false,"PlaybackPositionTicks":420000000}}
        """)
        let wrongShow = try item("""
        {"Id":"\(episodeID)","Name":"Wrong","Type":"Episode","SeriesId":"\(episodeID)","ParentIndexNumber":2,"IndexNumber":10}
        """)
        let finished = try item("""
        {"Id":"\(episodeID)","Name":"Finished","Type":"Episode","SeriesId":"\(showID)","ParentIndexNumber":2,"IndexNumber":10,"UserData":{"Played":true}}
        """)
        let special = try item("""
        {"Id":"\(episodeID)","Name":"Special","Type":"Episode","SeriesId":"\(showID)","ParentIndexNumber":0,"IndexNumber":1}
        """)
        let target = PreviewPresentation.seriesPlaybackTarget(seriesID: showID, candidates: [wrongShow, finished, special, scoped])
        assert(target?.Id == episodeID && PreviewPresentation.resumeMS(target!) == 42000)
        let scopedRewatch = try item("""
        {"Id":"\(episodeID)","Name":"Rewatch","Type":"Episode","SeriesId":"\(showID)","ParentIndexNumber":2,"IndexNumber":10,"RunTimeTicks":18000000000,"UserData":{"Played":true,"PlaybackPositionTicks":420000000}}
        """)
        assert(PreviewPresentation.seriesPlaybackTarget(seriesID: showID, candidates: [finished, scopedRewatch])?.Id == episodeID)
        assert(PreviewPresentation.resumeMS(scopedRewatch) == 42000)
        // CW show artwork must not inherit the represented episode's tick.
        assert(PreviewPresentation.needsContinueSeriesCompletion(scopedRewatch))
        assert(!PreviewPresentation.continuePosterComplete(scopedRewatch, seriesComplete: nil))
        assert(!PreviewPresentation.continuePosterComplete(scopedRewatch, seriesComplete: false))
        assert(PreviewPresentation.continuePosterProgress(scopedRewatch, seriesComplete: false) == 2)
        assert(PreviewPresentation.continuePosterComplete(scopedRewatch, seriesComplete: true))
        assert(PreviewPresentation.continuePosterProgress(scopedRewatch, seriesComplete: true) == nil)
        assert(PreviewPresentation.continueEpisodeSubtitle(scopedRewatch, next: false).contains("42s"))
        assert(!PreviewPresentation.continuePosterComplete(scoped, seriesComplete: true))
        assert(PreviewPresentation.continueEpisodeSubtitle(finished, next: true).contains("Replay"))
        assert(PreviewPresentation.artworkComplete(scopedRewatch))
        assert(PreviewPresentation.episodeRowProgress(scopedRewatch) == 0.02)
        assert(PreviewPresentation.episodePlaybackRoute(itemID: episodeID, kind: "Episode", resume: String(PreviewPresentation.resumeMS(scopedRewatch)), context: "Rewatch") == ["smart-resume", episodeID, "Episode", "42000", "", "episode", "Rewatch"])
        let focusSeasons = try (1...13).map { number in
            try item("""
                {"Id":"\(String(format: "%032x", number))","Name":"Season \(number)","Type":"Season","IndexNumber":\(number)}
                """)
        }
        assert(PreviewPresentation.preferredSeasonIndex(focusSeasons, explicitID: "", episode: scoped, manualPage: false) == 1)
        assert(PreviewPresentation.preferredSeasonIndex(focusSeasons, explicitID: "", episode: scoped, manualPage: true) == nil)
        assert(PreviewPresentation.preferredSeasonIndex(focusSeasons, explicitID: focusSeasons[7].Id, episode: scoped, manualPage: false) == 7)
        let lateEpisode = try item("""
            {"Id":"\(episodeID)","Name":"Later","Type":"Episode","ParentIndexNumber":8,"IndexNumber":2}
            """)
        let lateIndex = PreviewPresentation.preferredSeasonIndex(focusSeasons, explicitID: "", episode: lateEpisode, manualPage: false)
        assert(lateIndex == 7 && PreviewPresentation.seasonPageStart(total: 13, requested: 0, preferredIndex: lateIndex) == 6)
        assert(PreviewPresentation.preferredSeasonIndex(focusSeasons, explicitID: "", episode: nil, manualPage: false) == nil)
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "search", direction: "down", playable: true) == "heroPlay")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "search", direction: "down", playable: false) == "heroFavorite")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroMore", direction: "right", playable: true) == "heroSimilar")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroSimilar", direction: "left", playable: true) == "heroMore")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroSimilar", direction: "down", playable: true) == "seasonGrid")
        assert(PreviewPresentation.similarPage(Array(repeating: lateEpisode, count: 51), offset: 48).Items.count == 2)
        assert(PreviewPresentation.similarPage([], offset: 0).TotalRecordCount == 0)
        assert(PreviewPresentation.similarRefreshOffset([], previousOffset: 48, selected: "") == 0)
        assert(PreviewPresentation.similarRefreshOffset(Array(repeating: lateEpisode, count: 14), previousOffset: 48, selected: "") == 12)
        assert(PreviewPresentation.similarRefreshOffset(Array(repeating: lateEpisode, count: 50), previousOffset: 25, selected: "") == 24)
        assert(PreviewPresentation.similarRefreshOffset([lateEpisode], previousOffset: 48, selected: episodeID) == 0)
        let similarFixtures = try (1...13).map { number in
            try item("""
                {"Id":"\(String(format: "%032x", number))","Name":"Recommendation \(number)","Type":"Movie"}
                """)
        }
        let selectedRecommendation = try item("""
            {"Id":"\(episodeID)","Name":"Selected recommendation","Type":"Movie"}
            """)
        assert(PreviewPresentation.similarRefreshOffset(similarFixtures + [selectedRecommendation], previousOffset: 0, selected: episodeID) == 12)
        let similarContext = PreviewPresentation.SimilarContext(snapshot: UUID().uuidString, originTitle: showID,
            originItem: episodeID, season: "", seasonOffset: 0, parentMode: "search", parentKey: "all|test", parentOffset: 12, depth: 1)
        assert(PreviewPresentation.SimilarContext.decode(similarContext.encoded() ?? "")?.parentOffset == 12)
        assert(PreviewPresentation.discoveryDepth(mode: "similar", key: similarContext.encoded() ?? "") == 1)
        assert(similarContext.heading == "More Like This")
        var namedContext = similarContext
        namedContext.originName = "  Example\nSeries "
        assert(PreviewPresentation.SimilarContext.decode(namedContext.encoded() ?? "")?.heading == "More Like This · Example Series")
        namedContext.originName = "https://invalid.example"
        assert(namedContext.heading == "More Like This")
        assert(PreviewPresentation.similarSearchDown(view: "grid", mode: "similar", loading: false, help: false) == "similarRefresh")
        assert(PreviewPresentation.searchFocusTarget(view: "grid", mode: "similar") == "similarSearch")
        assert(PreviewPresentation.progressivePosterArtwork(grid: true, currentRequest: true, mode: "similar"))
        assert(!PreviewPresentation.progressivePosterArtwork(grid: true, currentRequest: false, mode: "similar"))
        assert(!PreviewPresentation.progressivePosterArtwork(grid: false, currentRequest: true, mode: "similar"))
        assert(PreviewPresentation.progressivePosterArtwork(grid: true, currentRequest: true, mode: "search"))
        assert(PreviewPresentation.progressivePosterArtwork(grid: true, currentRequest: true, mode: "resume"))
        assert(!PreviewPresentation.progressivePosterArtwork(grid: true, currentRequest: false, mode: "search"))
        assert(!PreviewPresentation.progressivePosterArtwork(grid: false, currentRequest: true, mode: "search"))
        assert(PreviewPresentation.similarInitialSelection(preferred: "b", available: ["a", "b"]) == "b")
        assert(PreviewPresentation.similarInitialSelection(preferred: "missing", available: ["a", "b"]) == "a")
        assert(PreviewPresentation.similarInitialSelection(preferred: "", available: ["a"]) == "a")
        assert(PreviewPresentation.similarInitialSelection(preferred: "a", available: []) == nil)
        let topPosters = "p1|p2|p3|p4|p5|p6"
        let uids = (1...12).map { "p" + String($0) }
        assert(PreviewPresentation.collectionTopUIDs("posters", available: uids) == topPosters)
        assert(PreviewPresentation.collectionTopUIDs("catalogRows", available: uids) == "p1|p2")
        assert(PreviewPresentation.collectionTopUIDs("results", available: uids) == "p1")
        assert(PreviewPresentation.collectionTopUIDs("sourceRows", available: ["filtered"]) == "filtered")
        assert(PreviewPresentation.collectionTopUIDs("sourceRows", available: []) == "")
        assert(PreviewPresentation.collectionBottomUIDs("posters", available: uids) == "p7|p8|p9|p10|p11|p12")
        assert(PreviewPresentation.collectionBottomUIDs("posters", available: Array(uids.prefix(7))) == "p7")
        assert(PreviewPresentation.collectionBottomUIDs("catalogRows", available: ["a", "b", "c"]) == "c")
        assert(PreviewPresentation.collectionBottomUIDs("sourceRows", available: []) == "")
        assert(PreviewPresentation.collectionBottomTarget(view: "grid", collection: "posters", selected: "p7", bottomUIDs: "p7|p8", loading: false, help: false) == "back")
        assert(PreviewPresentation.collectionBottomTarget(view: "grid", collection: "posters", selected: "p1", bottomUIDs: "p7|p8", loading: false, help: false) == "posters")
        assert(PreviewPresentation.collectionBottomTarget(view: "source", collection: "sourceRows", selected: "s", bottomUIDs: "s", loading: false, help: true) == nil)
        let clearFlags = Array(repeating: "0", count: PreviewPresentation.secondaryDynamicControls.count * 2).joined(separator: "|")
        assert(PreviewPresentation.secondaryBlocked(clearFlags) == [])
        assert(PreviewPresentation.secondaryBlocked("0|1") == nil)
        func secondary(_ view: String, _ mode: String, _ origin: String, _ direction: String,
                       _ content: String = "posters", blocked: Set<String> = [], previous: Bool = false,
                       next: Bool = false, loading: Bool = false, help: Bool = false) -> String? {
            PreviewPresentation.secondaryTarget(view: view, mode: mode, origin: origin, direction: direction,
                content: content, blocked: blocked, previous: previous, next: next, loading: loading, help: help)
        }
        assert(secondary("grid", "similar", "similarSearch", "right") == "resume")
        assert(secondary("grid", "similar", "similarSearch", "up") == nil)
        for (view, mode) in [("grid", "resume"), ("grid", "search"), ("grid", "filmography"), ("list", "search"), ("catalogPicker", "catalogs"), ("source", ""), ("settings", ""), ("movie", ""), ("season", ""), ("hero", ""), ("info", ""), ("person-profile", "")] {
            assert(secondary(view, mode, "search", "right") == "resume")
            assert(secondary(view, mode, "search", "up") == nil)
            assert(secondary(view, mode, "resume", "left") == "search")
        }
        assert(secondary("grid", "similar", "resume", "left") == "similarSearch")
        assert(secondary("grid", "similar", "resume", "down") == "similarRefresh")
        assert(secondary("grid", "search", "resume", "up") == "resume")
        assert(PreviewPresentation.collectionBottomUIDs("seasonGrid", available: Array(uids.prefix(7))) == "p7")
        assert(PreviewPresentation.collectionBottomTarget(view: "season", collection: "seasonGrid", selected: "p7", bottomUIDs: "p7", loading: false, help: false) == "back")
        assert(PreviewPresentation.collectionBottomTarget(view: "hero", collection: "heroRows", selected: "p2", bottomUIDs: "p2", loading: false, help: false) == "heroSeasonBack")
        assert(PreviewPresentation.collectionBottomTarget(view: "hero", collection: "heroRows", selected: "p2", bottomUIDs: "p2", loading: false, help: false, seasonsEnabled: false, next: true) == "heroNext")
        assert(PreviewPresentation.collectionBottomTarget(view: "hero", collection: "heroRows", selected: "p2", bottomUIDs: "p2", loading: false, help: false, seasonsEnabled: false) == "back")
        assert(PreviewPresentation.secondaryTarget(view: "hero", mode: "", origin: "back", direction: "up", content: "heroRows", blocked: [], previous: false, next: true, footerReturn: "heroNext") == "heroNext")
        assert(PreviewPresentation.secondaryTarget(view: "hero", mode: "", origin: "back", direction: "up", content: "heroRows", blocked: [], previous: false, next: false, footerReturn: "heroNext") == "heroRows")
        assert(secondary("grid", "similar", "header", "enter") == "similarRefresh")
        assert(secondary("grid", "search", "pinnedCatalogs", "right", blocked: ["details", "desktop", "sources"]) == "moreActions")
        assert(secondary("grid", "search", "resume", "down") == "searchAll")
        assert(secondary("grid", "filmography", "searchShows", "right") == "personProfile")
        assert(secondary("grid", "search", "searchShows", "right") == "searchShows")
        assert(secondary("grid", "search", "searchAll", "down") == "posters")
        assert(secondary("catalogPicker", "catalogs", "cat-favorites", "right", "catalogRows", blocked: ["catalogFavorite"]) == "cat-favorites")
        assert(secondary("catalogPicker", "catalogs", "cat-all", "up", "catalogRows") == "catalogFilter")
        assert(secondary("catalogPicker", "catalogs", "catalogFilter", "right", "catalogRows") == "catalogFilter")
        assert(secondary("catalogPicker", "catalogs", "catalogFilter", "right", "catalogRows", blocked: ["catalogFavorite"]) == "catalogFilter")
        assert(secondary("catalogPicker", "catalogs", "catalogFavorite", "left", "catalogRows") == "catalogFilter")
        assert(secondary("catalogPicker", "catalogs", "catalogFavorite", "down", "catalogRows") == "catalogFilter")
        assert(secondary("catalogPicker", "catalogs", "cat-favorites", "up", "catalogRows") == "catalogFilter")
        assert(secondary("catalogPicker", "catalogs", "cat-all", "down", "catalogFilter") == "back")
        assert(secondary("source", "", "sourceFilter", "right", "sourceRows") == "sourceFilterClear")
        assert(secondary("source", "", "sourceFilter", "right", "sourceRows", blocked: ["sourceFilterClear"]) == "sourceNative")
        assert(secondary("source", "", "sourceFilterClear", "down", "sourceRefresh") == "back")
        assert(PreviewPresentation.collectionDownTarget(view: "grid", collection: "posters", hasRows: false, loading: false, help: false, mode: "similar") == "back")
        assert(PreviewPresentation.collectionDownTarget(view: "grid", collection: "posters", hasRows: true, loading: false, help: false, mode: "similar") == "posters")
        assert(PreviewPresentation.collectionDownTarget(view: "grid", collection: "posters", hasRows: true, loading: false, help: false, mode: "search") == nil)
        func restoredSecondary(_ view: String, _ mode: String, _ focus: String, _ content: String,
                               blocked: Set<String> = [], previous: Bool = false, next: Bool = false) -> String {
            PreviewPresentation.secondaryRestoration(view: view, mode: mode, previousFocus: focus, content: content,
                blocked: blocked, previous: previous, next: next)
        }
        assert(restoredSecondary("grid", "resume", "resume", "posters") == "resume")
        assert(restoredSecondary("grid", "filmography", "personProfile", "posters") == "personProfile")
        assert(restoredSecondary("grid", "resume", "personProfile", "posters") == "posters")
        assert(restoredSecondary("grid", "similar", "similarRefresh", "posters") == "similarRefresh")
        assert(restoredSecondary("grid", "resume", "similarRefresh", "posters") == "posters")
        assert(restoredSecondary("grid", "resume", "nextPage", "posters", next: true) == "nextPage")
        assert(restoredSecondary("grid", "resume", "nextPage", "posters") == "posters")
        assert(restoredSecondary("source", "", "sourceRows", "sourceRefresh") == "sourceRefresh")
        assert(restoredSecondary("catalogPicker", "catalogs", "catalogFavorite", "catalogFilter", blocked: ["catalogFavorite"]) == "catalogFilter")
        assert(restoredSecondary("settings", "", "diagnosticCopy", "settingBrowse", blocked: ["diagnosticCopy"]) == "settingBrowse")
        assert(restoredSecondary("grid", "resume", "shortcutHelp", "posters") == "shortcutHelp")
        assert(secondary("source", "", "sourceNative", "left", "sourceRows", blocked: ["sourceFilterClear"]) == "sourceFilter")
        assert(secondary("source", "", "sourceNative", "left", "sourceRows", blocked: ["sourceFilterClear", "sourceFilter"]) == "sourceNative")
        assert(secondary("grid", "resume", "back", "right", next: true) == "nextPage")
        assert(secondary("grid", "resume", "back", "right") == "shortcutHelp")
        assert(secondary("grid", "resume", "shortcutHelp", "up") == "posters")
        assert(secondary("settings", "", "settingDetail", "right", "settingBrowse") == "settingSearch")
        assert(secondary("settings", "", "settingPinOrder", "down", "settingBrowse") == "settingCWLimit")
        assert(secondary("settings", "", "settingCWLimit", "down", "settingBrowse") == "clearMetadata")
        assert(secondary("settings", "", "diagnosticRun", "right", "settingBrowse", blocked: ["diagnosticCopy"]) == "settingsDone")
        assert(secondary("settings", "", "diagnosticRun", "right", "settingBrowse") == "diagnosticCopy")
        assert(secondary("hero", "", "heroSeasonBack", "right", "heroRows", next: true) == "heroNext")
        assert(secondary("grid", "similar", "header", "enter", loading: true) == "sourceCancel")
        assert(secondary("grid", "similar", "footer", "enter", help: true) == "shortcutDone")
        for mode in ["resume", "search", "catalog", "watchlist", "filmography", "similar"] {
            let header = mode == "similar" ? "similarRefresh" : "search"
            for selected in ["p1", "p6", ""] {
                assert(PreviewPresentation.collectionUpTarget(view: "grid", mode: mode, collection: "posters", selected: selected, topUIDs: topPosters, loading: false, help: false) == header)
            }
            for selected in ["p7", "p12"] {
                assert(PreviewPresentation.collectionUpTarget(view: "grid", mode: mode, collection: "posters", selected: selected, topUIDs: topPosters, loading: false, help: false) == "posters")
            }
        }
        for (view, collection, header, first) in [("list", "results", "search", "p1"), ("catalogPicker", "catalogRows", "catalogFilter", "p1|p2"), ("source", "sourceRows", "sourceRefresh", "p1")] {
            assert(PreviewPresentation.collectionUpTarget(view: view, mode: "", collection: collection, selected: "p1", topUIDs: first, loading: false, help: false) == header)
            assert(PreviewPresentation.collectionUpTarget(view: view, mode: "", collection: collection, selected: "p3", topUIDs: first, loading: false, help: false) == collection)
            assert(PreviewPresentation.collectionUpTarget(view: view, mode: "", collection: collection, selected: "p1", topUIDs: first, loading: true, help: false) == nil)
            assert(PreviewPresentation.collectionUpTarget(view: view, mode: "", collection: collection, selected: "p1", topUIDs: first, loading: false, help: true) == nil)
        }
        assert(PreviewPresentation.collectionUpTarget(view: "season", mode: "similar", collection: "posters", selected: "p1", topUIDs: topPosters, loading: false, help: false) == nil)
        assert(PreviewPresentation.collectionUpTarget(view: "catalogPicker", mode: "", collection: "catalogRows", selected: "p2", topUIDs: "p1|p2", loading: false, help: false) == "catalogFilter")
        assert(PreviewPresentation.collectionDownTarget(view: "catalogPicker", collection: "catalogRows", hasRows: false, loading: false, help: false) == "back")
        assert(PreviewPresentation.collectionDownTarget(view: "catalogPicker", collection: "catalogRows", hasRows: true, loading: false, help: false) == "catalogRows")
        assert(PreviewPresentation.collectionDownTarget(view: "source", collection: "sourceRows", hasRows: false, loading: false, help: false) == "back")
        assert(PreviewPresentation.collectionDownTarget(view: "source", collection: "sourceRows", hasRows: true, loading: false, help: false) == "sourceRows")
        assert(PreviewPresentation.collectionDownTarget(view: "source", collection: "sourceRows", hasRows: true, loading: true, help: false) == nil)
        assert(PreviewPresentation.collectionHeaderFromSearch(view: "catalogPicker") == "catalogFilter")
        assert(PreviewPresentation.collectionHeaderFromSearch(view: "source") == "sourceRefresh")
        assert(PreviewPresentation.collectionHeaderFromSearch(view: "grid") == nil)
        assert(PreviewPresentation.searchFocusTarget(view: "grid", mode: "search") == "search")
        assert(PreviewPresentation.searchFocusTarget(view: "season", mode: "similar") == "search")
        assert(PreviewPresentation.searchFocusTarget(view: "grid", mode: "similar", loading: true) == "sourceCancel")
        assert(PreviewPresentation.searchFocusTarget(view: "grid", mode: "similar", help: true) == "shortcutDone")
        assert(PreviewPresentation.restoredFocus(view: "grid", previous: "similarSearch", content: "posters") == "similarSearch")
        assert(PreviewPresentation.similarSearchDown(view: "grid", mode: "search", loading: false, help: false) == nil)
        assert(PreviewPresentation.similarSearchDown(view: "grid", mode: "similar", loading: true, help: false) == nil)
        assert(PreviewPresentation.similarSearchDown(view: "grid", mode: "similar", loading: false, help: true) == nil)
        assert(PreviewPresentation.contentFocusTarget(view: "grid", preferred: "similarRefresh") == "similarRefresh")
        assert(PreviewPresentation.similarFocus(view: "grid", mode: "similar", direction: "down", hasRows: true, loading: false, help: false) == "posters")
        assert(PreviewPresentation.similarFocus(view: "grid", mode: "similar", direction: "down", hasRows: false, loading: false, help: false) == "similarRefresh")
        assert(PreviewPresentation.similarFocus(view: "grid", mode: "similar", direction: "up", hasRows: true, loading: false, help: false) == "search")
        assert(PreviewPresentation.similarFocus(view: "grid", mode: "search", direction: "down", hasRows: true, loading: false, help: false) == nil)
        let refreshArgs = ["grid", "similar", similarContext.encoded() ?? "", "12", episodeID, "0", "0"]
        assert(PreviewPresentation.similarRefreshCommand(refreshArgs) == ["similar-refresh"] + refreshArgs)
        let sourceFields = [episodeID, "Episode", "0", "hero", "Example", "v1", "1080p"]
        assert(PreviewPresentation.contextualRefreshCommand(refreshArgs + sourceFields) == ["similar-refresh"] + refreshArgs)
        let sourceArgs = ["source", "", "", "0", "", "0", "0"] + sourceFields
        assert(PreviewPresentation.contextualRefreshCommand(sourceArgs) == ["source-refresh", "source"] + sourceFields)
        assert(PreviewPresentation.contextualRefreshCommand(Array(sourceArgs.dropLast())) == nil)
        var unrelatedRefresh = sourceArgs
        unrelatedRefresh[0] = "movie"
        assert(PreviewPresentation.contextualRefreshCommand(unrelatedRefresh) == nil)
        let extraRefresh = ["", episodeID, episodeID, episodeID, "12", episodeID, episodeID,
                            "series", "anime", episodeID, "", "0", "", "infoRows", "info-0", "", ""]
        for mode in ["search", "catalog", "resume", "next", "watchlist"] {
            let args = ["grid", mode, "key", "12", episodeID, "0", "0"] + sourceFields + extraRefresh
            assert(PreviewPresentation.contextualRefreshCommand(args) == ["screen-refresh"] + args)
        }
        for view in ["list", "catalogPicker", "season", "movie", "hero", "info", "settings"] {
            let args = [view, "search", "all|Example", "12", episodeID, "0", "0"] + sourceFields + extraRefresh
            assert(PreviewPresentation.contextualRefreshCommand(args) == ["screen-refresh"] + args)
        }
        assert(PreviewPresentation.contextualRefreshCommand(sourceArgs + extraRefresh) == ["source-refresh", "source"] + sourceFields)
        assert(PreviewPresentation.contextualRefreshCommand(refreshArgs + sourceFields + extraRefresh) == ["similar-refresh"] + refreshArgs)
        var blockedScreen = ["grid", "catalog", "key", "0", episodeID, "1", "0"] + sourceFields + extraRefresh
        assert(PreviewPresentation.contextualRefreshCommand(blockedScreen) == nil)
        blockedScreen[5] = "0"; blockedScreen[6] = "1"
        assert(PreviewPresentation.contextualRefreshCommand(blockedScreen) == nil)
        assert(PreviewPresentation.posterJobPriority(visible: true, metadataOnly: false) == 0)
        assert(PreviewPresentation.posterJobPriority(visible: true, metadataOnly: true) == 1)
        assert(PreviewPresentation.posterJobPriority(visible: false, metadataOnly: false) == 2)
        assert(PreviewPresentation.menuProbeResult(cellID: "", selectedID: "11111111111111111111111111111111") == "NO CELL DATA")
        assert(PreviewPresentation.menuProbeResult(cellID: "11111111111111111111111111111111", selectedID: "") == "NO SELECTION")
        assert(PreviewPresentation.menuProbeResult(cellID: "11111111111111111111111111111111", selectedID: "11111111111111111111111111111111") == "MATCH")
        assert(PreviewPresentation.menuProbeResult(cellID: "22222222222222222222222222222222", selectedID: "11111111111111111111111111111111") == "DIFFERENT")
        var menuContext = Array(repeating: "", count: 43)
        menuContext[2] = "grid"
        menuContext[5] = "resume"
        menuContext[8] = "11111111111111111111111111111111"
        menuContext[9] = "Movie"
        menuContext[10] = "12000"
        menuContext[12] = "Movie"
        menuContext[35] = "0"; menuContext[36] = "0"
        let movieMenu = PreviewPresentation.contextMenuEntries(menuContext)
        assert(movieMenu.map(\.title) == ["Resume", "Select Source…", "View Details", "Open in Desktop", "Add to Favorites", "Mark Watched", "Remove from Continue Watching"])
        assert(movieMenu[0].route == ["smart-resume", "11111111111111111111111111111111", "Movie", "12000", "", "grid", "Movie"])
        menuContext[10] = "0"; menuContext[35] = "1"
        let completedMovieMenu = PreviewPresentation.contextMenuEntries(menuContext)
        assert(completedMovieMenu.map(\.title) == ["Replay", "Select Source…", "View Details", "Open in Desktop", "Add to Favorites", "Mark Unwatched", "Remove from Continue Watching"])
        assert(completedMovieMenu.first?.route[3] == "0" && completedMovieMenu.last?.route[1] == "dismiss")
        menuContext[10] = "12000"
        assert(PreviewPresentation.contextMenuEntries(menuContext).first?.title == "Resume")
        menuContext[5] = "search"; menuContext[10] = "0"
        assert(PreviewPresentation.contextMenuEntries(menuContext).first?.title == "Replay")
        assert(!PreviewPresentation.contextMenuEntries(menuContext).contains { $0.title == "Remove from Continue Watching" })
        menuContext[5] = "resume"; menuContext[35] = "0"
        assert(PreviewPresentation.contextMenuEntries(menuContext).first?.title == "Play")
        assert(PreviewPresentation.contextMenuEntries(menuContext).last?.route[1] == "dismiss")
        menuContext[3] = "1"
        assert(PreviewPresentation.contextMenuEntries(menuContext).isEmpty)
        menuContext[3] = "0"
        menuContext[2] = "hero"
        menuContext[18] = "22222222222222222222222222222222"
        menuContext[19] = "Unaired"
        menuContext[22] = "33333333333333333333333333333333"
        menuContext[23] = "Series"
        assert(PreviewPresentation.contextMenuEntries(menuContext).map(\.title) == [])
        menuContext[2] = "catalogPicker"
        menuContext[29] = "44444444444444444444444444444444"
        menuContext[30] = "Shows"
        menuContext[41] = "0"
        assert(PreviewPresentation.contextMenuEntries(menuContext).map(\.title) == ["Open Catalog", "Pin Catalog"])
        menuContext[41] = "1"
        assert(PreviewPresentation.contextMenuEntries(menuContext).map(\.title) == ["Open Catalog", "Unpin Catalog"])
        let aID = "11111111111111111111111111111111", bID = "22222222222222222222222222222222"
        var cellContext = Array(repeating: "", count: 43)
        cellContext[2] = "grid"; cellContext[5] = "resume"
        cellContext[8] = bID; cellContext[9] = "Movie"; cellContext[10] = "12000"
        cellContext[35] = "0"; cellContext[36] = "0"
        let cellMenu = PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID)
        assert(cellMenu.first?.route[1] == bID)
        assert(cellMenu.first(where: { $0.route.count > 1 && $0.route[1] == "favorite-add" })?.route[3] == bID)
        assert(cellMenu.first(where: { $0.route.count > 1 && $0.route[1] == "favorite-add" })?.route.last == aID)
        assert(cellMenu.last?.route[3] == bID && cellMenu.last?.route.last == aID)
        cellContext[9] = "Episode"
        let episodeMenu = PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID)
        let parentFavorite = episodeMenu.first { $0.route.count > 1 && $0.route[1] == "favorite-add" }
        assert(parentFavorite?.route[3] == bID && parentFavorite?.route.last == aID)
        cellContext[36] = ""
        let unknownFavorite = PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID)
        assert(unknownFavorite.contains { $0.title == "Favorites…" && $0.route[1] == "favorite-check" && $0.route[3] == bID && $0.route.last == aID })
        assert(!unknownFavorite.contains { ["Add to Favorites", "Remove from Favorites"].contains($0.title) })
        cellContext[36] = "0"
        assert(episodeMenu.map(\.title) == ["Resume", "Select Source…", "Open Series", "Open in Desktop", "Add to Favorites", "Mark Watched", "Remove from Continue Watching"])
        assert(PreviewPresentation.contextMenuEntries(cellContext).map(\.title) == episodeMenu.map(\.title))
        assert(!episodeMenu.contains { $0.route.contains("series-watch-check") })
        assert(PreviewPresentation.allowsSeriesWatchMutation(view: "season", kind: "Series"))
        assert(PreviewPresentation.allowsSeriesWatchMutation(view: "grid", kind: "Series"))
        assert(PreviewPresentation.allowsSeriesWatchMutation(view: "list", kind: "Series"))
        assert(!PreviewPresentation.allowsSeriesWatchMutation(view: "grid", kind: "Episode"))
        assert(!PreviewPresentation.allowsSeriesWatchMutation(view: "hero", kind: "Episode"))
        assert(!PreviewPresentation.allowsSeriesWatchMutation(view: "movie", kind: "Series"))
        assert(!episodeMenu.contains { $0.title == "Drop Series from Next Up" })
        assert(episodeMenu.filter { $0.title == "Remove from Continue Watching" }.count == 1)
        assert(episodeMenu.last?.route[1] == "dismiss")
        cellContext[10] = "0"
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID).filter { $0.title == "Remove from Continue Watching" }.count == 1)
        cellContext[10] = "12000"
        cellContext[9] = "Movie"
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: aID, selection: aID).isEmpty)
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: "", selection: aID).isEmpty)
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "results", uid: bID, selection: aID).isEmpty)
        cellContext[10] = "0"; cellContext[35] = "1"
        let replayCell = PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID)
        assert(replayCell.first?.title == "Replay" && replayCell.first?.route[1] == bID)
        assert(replayCell.last?.route[3] == bID && replayCell.last?.route.last == aID)
        cellContext[10] = "12000"; cellContext[35] = "0"
        cellContext[9] = "Series"
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID).map(\.title) == ["Play Next Episode", "Select Source…", "Open Series", "Open in Desktop", "Add to Favorites", "Mark Series Watched…", "Remove from Continue Watching"])
        cellContext[9] = "Episode"; cellContext[35] = "1"; cellContext[36] = "1"
        let reverseMenu = PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID)
        assert(reverseMenu.contains { $0.title == "Mark Unwatched" } && !reverseMenu.contains { $0.title == "Mark Watched" })
        assert(reverseMenu.first?.title == "Resume")
        cellContext[10] = "0"
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "posters", uid: bID, selection: aID).first?.title == "Replay")
        cellContext[10] = "12000"
        assert(reverseMenu.contains { $0.title == "Remove from Favorites" } && !reverseMenu.contains { $0.title == "Add to Favorites" })
        cellContext[2] = "hero"; cellContext[18] = bID; cellContext[19] = "Episode"; cellContext[22] = aID; cellContext[39] = "0"
        var seasonTargetMenu = cellContext + ["1"]
        seasonTargetMenu[2] = "season"; seasonTargetMenu[23] = "Series"; seasonTargetMenu[25] = bID; seasonTargetMenu[26] = "Episode"; seasonTargetMenu[27] = "0"
        seasonTargetMenu[42] = "0"
        assert(PreviewPresentation.contextMenuEntries(seasonTargetMenu).first?.title == "Replay")
        seasonTargetMenu[43] = "0"; seasonTargetMenu[42] = "1"
        assert(PreviewPresentation.contextMenuEntries(seasonTargetMenu).first?.title == "Play")
        seasonTargetMenu[27] = "12000"
        assert(PreviewPresentation.contextMenuEntries(seasonTargetMenu).first?.title == "Resume")
        let episodeRowMenu = PreviewPresentation.cellMenuEntries(cellContext, target: "heroRows", uid: bID, selection: aID)
        assert(episodeRowMenu.contains { $0.title == "Mark Watched Until Here" && $0.route[3] == bID })
        assert(!episodeRowMenu.contains { $0.title == "Mark Unwatched" })
        cellContext[2] = "season"; cellContext[22] = aID; cellContext[33] = bID
        assert(PreviewPresentation.cellMenuEntries(cellContext, target: "seasonGrid", uid: bID, selection: aID).first?.route == ["hero-season", aID, bID, ""])
        assert(PreviewPresentation.acceptsCellMenu(view: "grid", expectedView: "grid", loading: "0", help: "0", uid: bID, expectedUID: bID))
        assert(!PreviewPresentation.acceptsCellMenu(view: "grid", expectedView: "grid", loading: "0", help: "0", uid: aID, expectedUID: bID))
        assert(!PreviewPresentation.acceptsCellMenu(view: "grid", expectedView: "grid", loading: "1", help: "0", uid: bID, expectedUID: bID))
        assert(PreviewPresentation.posterBatchLimit(phase: 0) == 6)
        assert(PreviewPresentation.posterBatchLimit(phase: 1) == 4)
        assert(PreviewPresentation.posterBatchLimit(phase: 2) == 4)
        assert(PreviewPresentation.refreshIndicatorText(["screen-refresh", "grid"]) == "Refreshing…")
        assert(PreviewPresentation.refreshIndicatorText(["screen-refresh", "settings"]) == "Refreshing settings…")
        assert(PreviewPresentation.refreshIndicatorText(["similar-refresh"]) == "Refreshing recommendations…")
        assert(PreviewPresentation.refreshIndicatorText(["source-refresh"]) == "Refreshing sources…")
        assert(PreviewPresentation.refreshIndicatorText(["back"]) == nil)
        var overlayRefresh = sourceArgs
        overlayRefresh[6] = "1"
        assert(PreviewPresentation.contextualRefreshCommand(overlayRefresh) == nil)
        assert(PreviewPresentation.similarRefreshCommand(Array(refreshArgs.dropLast())) == nil)
        var blockedRefresh = refreshArgs
        blockedRefresh[5] = "1"
        assert(PreviewPresentation.similarRefreshCommand(blockedRefresh) == nil)
        blockedRefresh = refreshArgs
        blockedRefresh[2] = "invalid"
        assert(PreviewPresentation.similarRefreshCommand(blockedRefresh) == nil)
        assert(PreviewPresentation.similarPage(similarFixtures + [selectedRecommendation], offset: 12).Items.count == 2)
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "seasonGrid", direction: "up", playable: true) == "heroPlay")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "seasonGrid", direction: "up", playable: false) == "heroFavorite")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroPlay", direction: "down", playable: true) == "seasonGrid")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroMore", direction: "down", playable: false) == "seasonGrid")
        assert(PreviewPresentation.detailActionNeighbor(view: "hero", current: "episodePlay", direction: "down", playable: true) == "back")
        assert(PreviewPresentation.detailActionNeighbor(view: "movie", current: "heroMore", direction: "down", playable: true) == "back")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroMore", direction: "left", playable: true) == "heroWatched")
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroDesktop", direction: "left", playable: false) == nil)
        assert(PreviewPresentation.detailActionNeighbor(view: "season", current: "heroPlay", direction: "right", playable: true) == "heroFavorite")
        assert(PreviewPresentation.detailActionNeighbor(view: "movie", current: "heroFavorite", direction: "right", playable: true) == "heroWatched")
        assert(PreviewPresentation.detailActionNeighbor(view: "movie", current: "heroWatched", direction: "right", playable: true) == "heroMore")
        assert(PreviewPresentation.titleStateOperation(kind: "favorite", flag: "0") == "favorite-add")
        assert(PreviewPresentation.titleStateOperation(kind: "favorite", flag: "1") == "favorite-remove")
        assert(PreviewPresentation.titleStateOperation(kind: "watched", flag: "") == "watch-check")
        assert(PreviewPresentation.detailActionNeighbor(view: "hero", current: "episodePlay", direction: "right", playable: true) == "episodeOverview")
        assert(PreviewPresentation.detailActionNeighbor(view: "hero", current: "episodeOverview", direction: "down", playable: true) == nil)
        assert(PreviewPresentation.restoredFocus(view: "hero", previous: "episodeOverview", content: "heroRows") == "episodeOverview")
        assert(windowTab("hero", "episodePlay") == "episodeOverview")
        assert(windowTab("hero", "episodeOverview") == "search")
        assert(PreviewPresentation.detailActionNeighbor(view: "hero", current: "episodeDesktop", direction: "left", playable: true) == nil)
        assert(PreviewPresentation.seriesPlaybackTarget(seriesID: showID, candidates: [wrongShow, finished, special]) == nil)
        assert(PreviewPresentation.seriesPlaybackTarget(seriesID: showID, candidates: []) == nil)
        assert(PreviewPresentation.restoredSelection(preferred: "s2", available: ["s1", "s2"]) == "s2")
        assert(PreviewPresentation.restoredSelection(preferred: "missing", available: ["s1"]) == nil)
        let partialSeason = try item("""
        {"Id":"s","Name":"Season 2","Type":"Season","ChildCount":10,"UserData":{"Played":false,"UnplayedItemCount":1,"PlayedPercentage":85.71428571428571}}
        """)
        assert(PreviewPresentation.airedSeasonCount(partialSeason) == 7)
        assert(PreviewPresentation.seasonFacts(partialSeason) == "6/7 watched · 3 unaired")
        assert(PreviewPresentation.unwatchedBadge(partialSeason) == "1")
        let allFuture = try item("""
        {"Id":"s","Name":"Future","Type":"Season","ChildCount":3,"UserData":{"Played":false,"UnplayedItemCount":0,"PlayedPercentage":0}}
        """)
        assert(!PreviewPresentation.isWatched(allFuture))
        assert(PreviewPresentation.seasonFacts(allFuture) == "3 unaired")
        let caughtUp = try item("""
        {"Id":"s","Name":"Caught up","Type":"Season","ChildCount":10,"UserData":{"Played":true,"UnplayedItemCount":0,"PlayedPercentage":100}}
        """)
        assert(PreviewPresentation.seasonFacts(caughtUp) == "All aired watched")
        let futureEpisode = try item("""
        {"Id":"e","Name":"Future","Type":"Episode","PremiereDate":"2099-01-01T00:00:00Z"}
        """)
        assert(PreviewPresentation.isUnaired(futureEpisode))
        assert(PreviewPresentation.episodeState(futureEpisode) == "Unaired")
        let virtualEpisode = try item("""
        {"Id":"e","Name":"Future","Type":"Episode","LocationType":"Virtual"}
        """)
        assert(PreviewPresentation.isUnaired(virtualEpisode))
        assert(PreviewPresentation.seasonTotalProgress(partialSeason) == 60)
        assert(PreviewPresentation.artworkProgress(partialSeason) == 60)
        assert(PreviewPresentation.seasonTotalProgress(allFuture) == 0)
        assert(!PreviewPresentation.artworkComplete(allFuture))
        assert(PreviewPresentation.artworkProgress(allFuture) == nil)
        assert(PreviewPresentation.seasonTotalProgress(caughtUp) == nil)
        assert(!PreviewPresentation.artworkComplete(caughtUp))
        let completeSeason = try item("""
        {"Id":"s","Name":"Season","Type":"Season","IndexNumber":2,"ChildCount":2,"UserData":{"Played":true,"UnplayedItemCount":0,"PlayedPercentage":100}}
        """)
        let played1 = try item("""
        {"Id":"e1","Name":"A","Type":"Episode","ParentIndexNumber":2,"UserData":{"Played":true}}
        """)
        let played2 = try item("""
        {"Id":"e2","Name":"B","Type":"Episode","ParentIndexNumber":2,"UserData":{"Played":true}}
        """)
        let upcoming2 = try item("""
        {"Id":"e2","Name":"B","Type":"Episode","ParentIndexNumber":2,"PremiereDate":"2099-01-01T00:00:00Z","UserData":{"Played":false}}
        """)
        assert(PreviewPresentation.seasonTotalProgress(completeSeason, episodes: [played1, upcoming2]) == 50)
        assert(PreviewPresentation.seasonTotalProgress(completeSeason, episodes: [played1, played2]) == 100)
        let airedUnwatchedSeasonEpisode = try item("""
        {"Id":"e2","Name":"B","Type":"Episode","ParentIndexNumber":2,"UserData":{"Played":false}}
        """)
        let misleadingSeasonAggregate = try item("""
        {"Id":"s","Name":"Season","Type":"Season","IndexNumber":2,"ChildCount":2,"UserData":{"Played":false,"UnplayedItemCount":2,"PlayedPercentage":0}}
        """)
        let incompleteSeasonEpisodes = [played1, airedUnwatchedSeasonEpisode]
        assert(PreviewPresentation.seasonTotalProgress(completeSeason, episodes: incompleteSeasonEpisodes) == 50)
        assert(PreviewPresentation.seasonTotalProgress(misleadingSeasonAggregate, episodes: incompleteSeasonEpisodes) == 50)
        assert(PreviewPresentation.seasonFacts(completeSeason, episodes: incompleteSeasonEpisodes) == "1/2 watched")
        assert(PreviewPresentation.watchBadge(completeSeason, summary: PreviewPresentation.seasonWatchSummary(completeSeason, episodes: incompleteSeasonEpisodes)).text == "1")
        assert(!PreviewPresentation.isWatched(completeSeason))
        assert(PreviewPresentation.seasonFacts(completeSeason, episodes: [played1]) == "Watch state unverified")
        assert(PreviewPresentation.seasonTotalProgress(completeSeason, episodes: [played1]) == nil)
        assert(PreviewPresentation.seasonFacts(completeSeason, episodes: [played1, upcoming2]) == "1/1 watched · 1 unaired")
        assert(PreviewPresentation.caughtUpArtworkProgress(continuing, episodes: [played1, upcoming2], hasUnaired: true) == 50)
        assert(PreviewPresentation.caughtUpArtworkProgress(watched, episodes: [played1, upcoming2], hasUnaired: true) == 50)
        assert(PreviewPresentation.caughtUpArtworkProgress(continuing, episodes: [played1, played2]) == 100)
        assert(PreviewPresentation.caughtUpArtworkProgress(continuing, episodes: [played1, played1]) == nil)
        let elevenWatched = try (1...11).map { n in
            try item("{\"Id\":\"aired-\(n)\",\"Name\":\"Episode\",\"Type\":\"Episode\",\"ParentIndexNumber\":1,\"UserData\":{\"Played\":true}}")
        }
        assert(PreviewPresentation.caughtUpArtworkProgress(continuing, episodes: elevenWatched + [upcoming2], hasUnaired: true) == 92)
        let summary = PreviewPresentation.episodeWatchSummary(elevenWatched + [upcoming2])!
        assert(summary.total == 12 && summary.watched == 11 && summary.unaired == 1 && summary.percent == 92 && summary.waiting)
        assert(PreviewPresentation.watchBadge(continuing, summary: summary).clock)
        assert(PreviewPresentation.watchBadge(continuing, summary: summary).text == nil)
        assert(!PreviewPresentation.seriesArtworkComplete(watched, summary: summary))
        assert(!PreviewPresentation.watchBadge(continuing).clock)
        let allAired = PreviewPresentation.episodeWatchSummary([played1, played2])!
        assert(allAired.percent == 100 && !allAired.waiting)
        assert(!PreviewPresentation.watchBadge(continuing, summary: allAired).clock)
        assert(PreviewPresentation.seriesArtworkComplete(watched, summary: allAired))
        let allUnaired = PreviewPresentation.episodeWatchSummary([upcoming2])!
        assert(allUnaired.percent == 0 && allUnaired.waiting)
        assert(PreviewPresentation.watchBadge(completeSeason, summary: PreviewPresentation.seasonWatchSummary(completeSeason, episodes: [played1, upcoming2])).clock)
        assert(PreviewPresentation.watchBadge(aggregate).text == nil) // unverified aggregate may include specials
        assert(PreviewPresentation.episodeWatchSummary([played1, played1]) == nil)
        // Dexter regression: 17 watched / 20 regular episodes, 20 Specials.
        let regular = try (1...20).map { n in
            try item("{\"Id\":\"regular-\(n)\",\"Name\":\"Episode\",\"Type\":\"Episode\",\"ParentIndexNumber\":\(n <= 10 ? 1 : 2),\"PremiereDate\":\"\(n <= 17 ? "2020-01-01" : "2099-01-01")\",\"UserData\":{\"Played\":\(n <= 17)}}")
        }
        let specials = try (1...20).map { n in
            try item("{\"Id\":\"special-\(n)\",\"Name\":\"Special\",\"Type\":\"Episode\",\"ParentIndexNumber\":0,\"UserData\":{\"Played\":false}}")
        }
        let dexter = try item("""
        {"Id":"dexter","Name":"Dexter","Type":"Series","Status":"Continuing","UserData":{"Played":false,"UnplayedItemCount":20,"PlayedPercentage":45.94594594594594}}
        """)
        let regularSummary = PreviewPresentation.seriesWatchSummary(regular + specials)!
        assert(regularSummary.total == 20 && regularSummary.watched == 17 && regularSummary.unaired == 3 && regularSummary.percent == 85)
        assert(regularSummary.waiting && regularSummary.remaining == 0)
        assert(PreviewPresentation.watchBadge(dexter, summary: regularSummary).clock)
        assert(PreviewPresentation.watchBadge(dexter, summary: regularSummary).text == nil)
        assert(PreviewPresentation.verifiedSeriesWatchLabel(dexter, summary: regularSummary) == "Caught up")
        assert(PreviewPresentation.heroFacts(dexter, verifiedSummary: regularSummary, verifiedSeriesOnly: true).contains("Caught up"))
        assert(PreviewPresentation.episodeWatchSummary(specials)?.remaining == 20)
        assert(PreviewPresentation.seriesWatchSummary(specials) == nil)
        assert(PreviewPresentation.needsSeriesWatchSummary(dexter))
        let endedWithSpecials = try item("""
        {"Id":"ended","Name":"Ended","Type":"Series","Status":"Ended","UserData":{"Played":false,"UnplayedItemCount":20}}
        """)
        let completedRegular = PreviewPresentation.seriesWatchSummary([played1, played2] + specials)!
        assert(PreviewPresentation.seriesArtworkComplete(endedWithSpecials, summary: completedRegular))
        assert(PreviewPresentation.verifiedSeriesWatchLabel(endedWithSpecials, summary: completedRegular) == "✓ Watched")
        assert(!PreviewPresentation.seriesArtworkComplete(endedWithSpecials, summary: nil))
        let partialRegular = try item("""
        {"Id":"regular-unwatched","Name":"Episode","Type":"Episode","ParentIndexNumber":2,"UserData":{"Played":false}}
        """)
        let partialRegularSummary = PreviewPresentation.seriesWatchSummary([played1, partialRegular] + specials)!
        assert(partialRegularSummary.remaining == 1 && partialRegularSummary.percent == 50)
        assert(PreviewPresentation.watchBadge(dexter, summary: partialRegularSummary).text == "1")
        assert(!PreviewPresentation.watchBadge(dexter, summary: partialRegularSummary).clock)
        assert(PreviewPresentation.verifiedSeriesWatchLabel(dexter, summary: partialRegularSummary) == nil)
        let unknownSeason = try item("""
        {"Id":"unknown-season","Name":"Episode","Type":"Episode","UserData":{"Played":true}}
        """)
        assert(PreviewPresentation.seriesWatchSummary([played1, unknownSeason]) == nil)
        assert(PreviewPresentation.seriesWatchSummary([played1, played1]) == nil)
        print("Preview presentation tests passed")
    }
}
