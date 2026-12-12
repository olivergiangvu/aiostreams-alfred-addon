import Foundation

@main struct FoundationTests {
    static func main() throws {
        let id = "0123456789abcdef0123456789abcdef"
        let source = "abcdef0123456789abcdef0123456789"
        let client = try JellyfinClient(server: "https://example.invalid/jellyfin/mount", deviceID: "test")
        let url = try client.endpoint("Items", query: [.init(name: "SearchTerm", value: "A+B & C")])
        assert(url.path == "/jellyfin/mount/Items")
        assert(url.absoluteString.contains("A%2BB"))
        assert(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "A+B & C")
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
        print("Foundation tests passed")
    }
}
