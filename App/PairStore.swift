import Foundation
import Security

enum PairStore {
    static var query: [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:"vn.ltteam.remoteantigravity.pair",
         kSecAttrAccount as String:"desktop"]
    }
    static func read() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary,&item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func save(_ code:String) -> Bool {
        let attrs: [String:Any] = [kSecValueData as String:Data(code.utf8),
                                  kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary,attrs as CFDictionary)
        if status == errSecItemNotFound {
            return SecItemAdd(query.merging(attrs) { _,v in v } as CFDictionary,nil) == errSecSuccess
        }
        return status == errSecSuccess
    }
    static func forget() { SecItemDelete(query as CFDictionary) }
}
