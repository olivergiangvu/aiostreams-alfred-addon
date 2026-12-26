import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class FavoriteTestProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let id = "0123456789abcdef0123456789abcdef"
        let url = request.url!
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let values = Dictionary(uniqueKeysWithValues: query.map { ($0.name, $0.value ?? "") })
        precondition(request.value(forHTTPHeaderField: "X-Emby-Token") == "dummy")
        precondition(values["UserId"] == "test" && !url.absoluteString.contains("dummy"))
        let response: String
        switch (request.httpMethod ?? "", url.path) {
        case ("GET", "/jellyfin/mount/Shows/\(id)/Episodes"):
            precondition(values["Limit"] == "100" && values["StartIndex"] == "0")
            response = """
                {"Items":[{"Id":"\(id)","Name":"Episode A","Type":"Episode","IndexNumber":1,"CommunityRating":8.9},
                          {"Id":"abcdef0123456789abcdef0123456789","Name":"Episode B","Type":"Episode","IndexNumber":2}],"TotalRecordCount":2}
                """
        case ("GET", "/jellyfin/mount/Items/\(id)/Similar"):
            precondition(values["Limit"] == "50" && values["StartIndex"] == nil)
            let candidate = "abcdef0123456789abcdef0123456789"
            response = """
                {"Items":[{"Id":"\(id)","Name":"Self","Type":"Movie"},
                          {"Id":"\(candidate)","Name":"Similar","Type":"Series"},
                          {"Id":"\(candidate.uppercased())","Name":"Duplicate","Type":"Series"},
                          {"Id":"bad","Name":"Invalid","Type":"Movie"},
                          {"Id":"11111111111111111111111111111111","Name":"Person","Type":"Person"}],
                 "TotalRecordCount":5}
                """
        case ("GET", "/jellyfin/mount/Items/\(id)"):
            response = "{\"Id\":\"\(id)\",\"Name\":\"Example Person\",\"Type\":\"Person\",\"Overview\":\"Biography\",\"PremiereDate\":\"1980-01-02\"}"
        case ("GET", "/jellyfin/mount/Items") where values["PersonIds"] != nil:
            precondition(values["PersonIds"] == id && values["IncludeItemTypes"] == "Series")
            precondition(values["StartIndex"] == "12" && values["Limit"] == "12" && values["SortOrder"] == "Descending")
            precondition(values["SortBy"] == "PremiereDate,ProductionYear,SortName")
            response = "{\"Items\":[{\"Id\":\"abcdef0123456789abcdef0123456789\",\"Name\":\"Credit\",\"Type\":\"Series\"}],\"TotalRecordCount\":37}"
        case ("GET", "/jellyfin/mount/Items"):
            precondition(values["IsFavorite"] == "true" && values["IncludeItemTypes"] == "Movie,Series")
            if values["StartIndex"] == "0" {
                let limit = Int(values["Limit"] ?? "")!
                // 25 raw rows, one missing metadata entry in the first prefix.
                let items = (0..<min(limit, 25)).filter { $0 != 3 }.map {
                    "{\"Id\":\"\(String(format: "%032x", $0 + 1))\",\"Name\":\"Favorite \($0)\",\"Type\":\"Movie\"}"
                }
                response = "{\"Items\":[\(items.joined(separator: ","))],\"TotalRecordCount\":25}"
            } else {
                precondition(values["StartIndex"] == "12" && values["Limit"] == "12")
                response = "{\"Items\":[{\"Id\":\"\(id)\",\"Name\":\"Favorite\",\"Type\":\"Movie\",\"UserData\":{\"IsFavorite\":true}}],\"TotalRecordCount\":13}"
            }
        case ("GET", "/jellyfin/mount/UserItems/\(id)/UserData"):
            response = "{\"IsFavorite\":false}"
        case ("POST", "/jellyfin/mount/UserFavoriteItems/\(id)"):
            response = "{\"IsFavorite\":true}"
        case ("DELETE", "/jellyfin/mount/UserFavoriteItems/\(id)"):
            response = "{\"IsFavorite\":false}"
        default: preconditionFailure("Unexpected favorite API route")
        }
        let http = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                   headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(response.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@main struct FoundationTests {
    static func main() async throws {
        let id = "0123456789abcdef0123456789abcdef"
        let source = "abcdef0123456789abcdef0123456789"
        let client = try JellyfinClient(server: "https://example.invalid/jellyfin/mount", deviceID: "test")
        let url = try client.endpoint("Items", query: [.init(name: "SearchTerm", value: "A+B & C")])
        assert(url.path == "/jellyfin/mount/Items")
        assert(url.absoluteString.contains("A%2BB"))
        assert(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "A+B & C")
        let trimmed = try AIOStreamsLink.normalizedID(" \t" + id + "\n")
        assert(trimmed == id)
        do { _ = try AIOStreamsLink.normalizedID(id + "\u{1B}"); fatalError("Escape accepted") } catch AIOClientError.invalidID {}
        let itemLink = try AIOStreamsLink.item(id.uppercased())
        assert(itemLink.absoluteString == "aiostreams://item/\(id)")
        let link = try AIOStreamsLink.play(id, sourceID: source, startMS: 120_000)
        assert(link.absoluteString == "aiostreams://play/\(id)?version=\(source)&start=120000")
        do { _ = try AIOStreamsLink.item("tt1234"); fatalError("Invalid ID accepted") } catch AIOClientError.invalidID {}
        let json = """
        {"Items":[{"Id":"\(id)","Name":"Test","UserData":{"Played":true,"PlaybackPositionTicks":1200000000}},{"Id":"\(source)","Name":"Unknown"}],"TotalRecordCount":2}
        """
        let page = try JSONDecoder().decode(JellyfinPage.self, from: Data(json.utf8))
        assert(page.Items[0].UserData?.Played == true)
        assert(page.Items[0].UserData?.resumeMilliseconds == 120_000)
        assert(page.Items[1].UserData?.Played == nil)
        assert(page.Items[0].UserData?.IsFavorite == nil)
        let favoriteConfig = URLSessionConfiguration.ephemeral
        favoriteConfig.protocolClasses = [FavoriteTestProtocol.self]
        let favoriteSession = URLSession(configuration: favoriteConfig)
        defer { favoriteSession.invalidateAndCancel() }
        var favoriteClient = try JellyfinClient(server: "https://example.invalid/jellyfin/mount", deviceID: "test", session: favoriteSession)
        try favoriteClient.restoreSession(JellyfinLogin(User: JellyfinUser(Id: "test", Name: nil), AccessToken: "dummy"))
        let ratingCacheDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: ratingCacheDir) }
        favoriteClient.navigationCache = JellyfinNavigationCache(directory: ratingCacheDir, allowRead: true, canWrite: { true })
        let liveEpisodes = try await favoriteClient.allEpisodesWithOrigins(seriesID: id, seasonID: source)
        assert(liveEpisodes.origins == ["http-client"] && liveEpisodes.page.Items.count == 2)
        assert(liveEpisodes.page.Items[0].CommunityRating == 8.9 && liveEpisodes.page.Items[1].CommunityRating == nil)
        let cachedEpisodes = try await favoriteClient.allEpisodesWithOrigins(seriesID: id, seasonID: source)
        assert(cachedEpisodes.origins == ["navigation-cache"] && cachedEpisodes.page.Items[1].CommunityRating == nil)
        favoriteClient.navigationCache = nil
        // Stream copy must preserve the exact source URL (especially signed HLS),
        // reject item aliases and use the selected version for authenticated fallback.
        let direct = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("""
        {"Id":"\(id)","aiostreams":{"id":"\(source)"},"Path":"https://media.example.invalid/live/master.m3u8?sig=a%2Bb&x=1"}
        """.utf8))
        let copyBase = URL(string: "https://example.invalid/jellyfin/mount/Videos/abc/stream")!
        assert(JellyfinClient.safeCopyRedirect("https://media.example.invalid/master.m3u8?sig=a%2Bb", relativeTo: copyBase)?.absoluteString ==
               "https://media.example.invalid/master.m3u8?sig=a%2Bb")
        assert(JellyfinClient.safeCopyRedirect("/media/file.mkv", relativeTo: copyBase)?.absoluteString == "https://example.invalid/media/file.mkv")
        assert(JellyfinClient.safeCopyRedirect("file:///private/movie.mkv", relativeTo: copyBase) == nil)
        assert(JellyfinClient.safeCopyRedirect("https://user:password@example.invalid/file", relativeTo: copyBase) == nil)
        assert(JellyfinClient.safeCopyRedirect("https://example.invalid/\nfile", relativeTo: copyBase) == nil)
        let copiedDirect = try favoriteClient.copyStreamLink(itemID: id, source: direct)
        assert(copiedDirect.absoluteString == "https://media.example.invalid/live/master.m3u8?sig=a%2Bb&x=1")
        let fallback = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("""
        {"Id":"\(id)","aiostreams":{"id":"\(source)"},"Path":"file:///private/movie.mkv"}
        """.utf8))
        let copiedFallback = try favoriteClient.copyStreamLink(itemID: id, source: fallback)
        assert(copiedFallback.path == "/jellyfin/mount/Videos/\(id)/stream")
        let streamQuery = Dictionary(uniqueKeysWithValues: (URLComponents(url: copiedFallback, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        assert(streamQuery == ["static": "true", "MediaSourceId": source, "ApiKey": "dummy"])
        let alias = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("{\"Id\":\"\(id)\"}".utf8))
        do { _ = try favoriteClient.copyStreamLink(itemID: id, source: alias); fatalError("Alias accepted") } catch AIOClientError.invalidID {}
        let notice = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("{\"Id\":\"\(source)\",\"Type\":\"Placeholder\"}".utf8))
        do { _ = try favoriteClient.copyStreamLink(itemID: id, source: notice); fatalError("Notice accepted") } catch AIOClientError.invalidID {}
        let person = try await favoriteClient.person(itemID: id)
        assert(person.Type == "Person" && person.Overview == "Biography")
        let credits = try await favoriteClient.filmography(personID: id, types: "Series", start: 12)
        assert(credits.Items.count == 1 && credits.TotalRecordCount == 37)
        do { _ = try await favoriteClient.filmography(personID: "bad"); fatalError("Invalid person accepted") } catch AIOClientError.invalidID {}
        let similar = try await favoriteClient.similarTitles(itemID: id, limit: 100)
        assert(similar.Items.map(\.Id) == [source] && similar.TotalRecordCount == 1)
        do { _ = try await favoriteClient.similarTitles(itemID: "bad"); fatalError("Invalid similar ID accepted") } catch AIOClientError.invalidID {}
        let favoritePage = try await favoriteClient.favorites(start: 12)
        assert(favoritePage.TotalRecordCount == 13 && favoritePage.Items.first?.UserData?.IsFavorite == true)
        let firstFavorites = try await favoriteClient.favoritesDisplayPage()
        let secondFavorites = try await favoriteClient.favoritesDisplayPage(start: 12)
        assert(firstFavorites.Items.count == 12 && secondFavorites.Items.count == 12)
        assert(Set(firstFavorites.Items.map(\.Id)).isDisjoint(with: secondFavorites.Items.map(\.Id)))
        assert(secondFavorites.TotalRecordCount == 24)
        let emptyFavorites = try await favoriteClient.favoritesDisplayPage(start: 24)
        assert(emptyFavorites.Items.isEmpty && emptyFavorites.TotalRecordCount == 24)
        let favoriteBefore = try await favoriteClient.favoriteState(itemID: id)
        assert(!favoriteBefore)
        let added = try await favoriteClient.setFavorite(itemID: id, favorite: true)
        assert(added.IsFavorite == true)
        let removed = try await favoriteClient.setFavorite(itemID: id, favorite: false)
        assert(removed.IsFavorite == false)
        do { _ = try await favoriteClient.setFavorite(itemID: "bad", favorite: true); fatalError("Invalid favorite ID accepted") }
        catch AIOClientError.invalidID {}

        let sourcesJSON = """
        {"MediaSources":[{"Id":"\(id)","SupportsDirectPlay":true},{"Id":"\(source)","SupportsDirectStream":true},{"Id":"invalid"}]}
        """
        let info = try JSONDecoder().decode(JellyfinPlaybackInfo.self, from: Data(sourcesJSON.utf8))
        assert(info.availableSources.count == 3)
        assert(info.availableSources[0].explicitVersionID(itemID: id) == nil)
        assert(info.availableSources[1].explicitVersionID(itemID: id) == source)
        assert(info.availableSources[2].explicitVersionID(itemID: id) == nil)
        let failure = try JSONDecoder().decode(JellyfinPlaybackInfo.self, from: Data("""
        {"MediaSources":[{"Id":"\(id)"}],"ErrorCode":"NoCompatibleStream"}
        """.utf8))
        assert(failure.availableSources.isEmpty)
        let view = try JSONDecoder().decode(JellyfinItem.self, from: Data("""
        {"Id":"\(id)","Name":"Catalog","Type":"CollectionFolder","CollectionType":"movies","ImageTags":{"Primary":"tag123"},"ChildCount":42}
        """.utf8))
        assert(view.CollectionType == "movies")
        assert(view.ChildCount == 42)
        assert(view.ImageTags?["Primary"] == "tag123")
        let image = try client.primaryImageURL(itemID: id, maxWidth: 400, tag: "tag123")
        assert(image.path == "/jellyfin/mount/Items/\(id)/Images/Primary")
        assert(image.absoluteString.contains("maxWidth=400"))
        assert(image.absoluteString.contains("tag=tag123"))
        assert(!image.absoluteString.contains("api_key"))
        let rich = try JSONDecoder().decode(JellyfinMediaSource.self, from: Data("""
        {"Id":"\(source)","Name":"Example","MediaStreams":[{"Type":"Video","Height":1080,"Codec":"hevc"}]}
        """.utf8))
        assert(rich.Name == "Example")
        assert(rich.MediaStreams?.first?.Type == "Video")
        assert(rich.MediaStreams?.first?.Height == 1080)
        var authenticated = client
        try authenticated.restoreSession(JellyfinLogin(User: JellyfinUser(Id: "test", Name: nil), AccessToken: "dummy"))
        let imageRequest = try authenticated.primaryImageRequest(itemID: id, tag: nil)
        assert(imageRequest.value(forHTTPHeaderField: "X-Emby-Token") == "dummy")
        assert(!imageRequest.url!.absoluteString.contains("dummy"))
        let logo = try authenticated.artworkRequest(itemID: id, kind: "Logo", tag: "logo-tag", maxWidth: 480)
        assert(logo.url?.path == "/jellyfin/mount/Items/\(id)/Images/Logo")
        assert(logo.value(forHTTPHeaderField: "X-Emby-Token") == "dummy")
        assert(logo.url?.absoluteString.contains("dummy") == false)
        let backdrop = try client.artworkURL(itemID: id, kind: "Backdrop", maxWidth: 960, tag: "backdrop-tag")
        assert(backdrop.path == "/jellyfin/mount/Items/\(id)/Images/Backdrop/0")
        assert(backdrop.absoluteString.contains("maxWidth=960"))
        do {
            _ = try client.artworkURL(itemID: id, kind: "Other", maxWidth: 480, tag: nil)
            fatalError("Unexpected artwork kind accepted")
        } catch AIOClientError.invalidID {}
        let artworkItem = try JSONDecoder().decode(JellyfinItem.self, from: Data("""
        {"Id":"\(id)","Name":"Title","ImageTags":{"Logo":"logo"},"BackdropImageTags":["backdrop"],"ParentLogoItemId":"\(source)","ParentLogoImageTag":"parent-logo","ParentBackdropItemId":"\(source)","ParentBackdropImageTags":["parent-backdrop"]}
        """.utf8))
        assert(artworkItem.ImageTags?["Logo"] == "logo")
        assert(artworkItem.BackdropImageTags?.first == "backdrop")
        assert(artworkItem.ParentLogoItemId == source)
        assert(artworkItem.ParentBackdropImageTags?.first == "parent-backdrop")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = JellyfinNavigationCache(directory: directory, allowRead: true, canWrite: { true })
        let now = Date()
        cache.save(page, key: "item-" + id, now: now)
        assert(cache.load("item-" + id, now: now)?.Items.first?.UserData?.Played == true)
        assert(cache.load("item-" + id, now: now.addingTimeInterval(31)) == nil)
        assert(cache.load("item-" + id, now: now.addingTimeInterval(-1)) == nil)
        let bypass = JellyfinNavigationCache(directory: directory, allowRead: false, canWrite: { true })
        assert(bypass.load("item-" + id, now: now) == nil)
        let stale = JellyfinNavigationCache(directory: directory, allowRead: true, canWrite: { false })
        stale.save(page, key: "stale", now: now)
        assert(cache.load("stale", now: now) == nil)
        cache.save(page, key: "../escape", now: now)
        assert(cache.load("../escape", now: now) == nil)
        let other = JellyfinNavigationCache(directory: directory.appendingPathComponent("other"), allowRead: true, canWrite: { true })
        assert(other.load("item-" + id, now: now) == nil)
        let unsafe = try JSONDecoder().decode(JellyfinPage.self, from: Data("""
        {"Items":[{"Id":"\(id)","Name":"Unsafe","ExternalUrls":[{"Name":"link","Url":"https://example.invalid/?token=secret"}]}]}
        """.utf8))
        cache.save(unsafe, key: "unsafe", now: now)
        assert(cache.load("unsafe", now: now) == nil)
        assert(cache.load("item-" + id, now: now.addingTimeInterval(7), maxAge: JellyfinPrefetchPolicy.maxAge) != nil)
        assert(cache.load("item-" + id, now: now.addingTimeInterval(9), maxAge: JellyfinPrefetchPolicy.maxAge) == nil)
        assert(JellyfinPrefetchPolicy.stableCandidate(id: id, kind: "Series", sampledID: id, sampledKind: "Series") == id)
        assert(JellyfinPrefetchPolicy.stableCandidate(id: id, kind: "Series", sampledID: source, sampledKind: "Series") == nil)
        assert(JellyfinPrefetchPolicy.stableCandidate(id: id, kind: "Movie", sampledID: id, sampledKind: "Series") == nil)
        assert(JellyfinPrefetchPolicy.candidate(id: id, kind: "Episode") == nil)
        assert(JellyfinPrefetchPolicy.candidate(id: "bad", kind: "Movie") == nil)
        print("Foundation tests passed")
    }
}
