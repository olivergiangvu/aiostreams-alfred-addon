import Foundation
import Security

struct PreviewAccount: Codable {
    let server: String
    let deviceID: String
    let login: JellyfinLogin
    // Optional for migration of existing Keychain entries.
    var configuredUsername: String? = nil

    func client(navigationCache: JellyfinNavigationCache? = nil) throws -> JellyfinClient {
        var client = try JellyfinClient(server: server, deviceID: deviceID)
        try client.restoreSession(login)
        client.navigationCache = navigationCache
        return client
    }
}

enum PreviewKeychain {
    private static let key: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "local.alfred.aiostreams-addon.preview",
        kSecAttrAccount as String: "jellyfin-session"
    ]
    struct Failure: Error { let status: OSStatus }

    static func load() throws -> PreviewAccount? {
        var query = key
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw Failure(status: status) }
        return try JSONDecoder().decode(PreviewAccount.self, from: data)
    }

    static func active(configuration: PreviewConnectionConfiguration = .init()) throws -> PreviewAccount? {
        guard let account = try load(), configuration.matches(server: account.server,
            username: account.configuredUsername ?? account.login.User.Name) else { return nil }
        return account
    }

    static func save(_ value: PreviewAccount) throws {
        let data = try JSONEncoder().encode(value)
        let attrs = [kSecValueData as String: data]
        let status = SecItemUpdate(key as CFDictionary, attrs as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw Failure(status: status) }
        var query = key
        query[kSecValueData as String] = data
        let added = SecItemAdd(query as CFDictionary, nil)
        guard added == errSecSuccess else { throw Failure(status: added) }
    }

    static func clear() throws {
        let status = SecItemDelete(key as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
}
