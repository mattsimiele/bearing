import Foundation
import Security

struct Workload: Codable {
    let updated: Date
    let remaining: Int
    let minutes: Int
    let titles: [String]
}

// Only the widget snapshot uses this group. DeviceSession stays in the app's private group.
enum WidgetCache {
    static var query: [String:Any]? {
        guard let group = Bundle.main.object(forInfoDictionaryKey:"BearingWidgetGroup") as? String,
              !group.isEmpty else { return nil }
        return [kSecClass as String:kSecClassGenericPassword,
                kSecAttrService as String:"net.simiele.bearing.today",
                kSecAttrAccount as String:"today",
                kSecAttrAccessGroup as String:group]
    }

    static func read() -> Workload? {
        guard var request = query else { return nil }
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary,&result) == errSecSuccess,
              let bytes = result as? Data else { return nil }
        return try? JSONDecoder().decode(Workload.self,from:bytes)
    }

    static func write(_ snapshot: Workload?) -> Bool {
        guard var request = query else { return false }
        guard let snapshot else {
            let status = SecItemDelete(request as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        guard let bytes = try? JSONEncoder().encode(snapshot) else { return false }
        let fields = [kSecValueData as String:bytes]
        let status = SecItemUpdate(request as CFDictionary,fields as CFDictionary)
        if status != errSecItemNotFound { return status == errSecSuccess }
        request[kSecValueData as String] = bytes
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(request as CFDictionary,nil) == errSecSuccess
    }
}
