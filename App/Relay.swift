import Foundation
import CryptoKit

final class CloudDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session:URLSession, task:URLSessionTask, willPerformHTTPRedirection response:HTTPURLResponse,
                    newRequest request:URLRequest, completionHandler:@escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum Relay {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCache = nil
        return URLSession(configuration:config,delegate:CloudDelegate(),delegateQueue:nil)
    }()
    static func call(_ req:URLRequest, token:String, account:AccountRoute? = nil) async throws -> (Data,HTTPURLResponse) {
        let room = SHA256.hash(data:Data(("room:"+token).utf8)).map { String(format:"%02x",$0) }.joined()
        let key = account?.key ?? SymmetricKey(data:SHA256.hash(data:Data(("relay:"+token).utf8)))
        let id = UUID().uuidString
        let meta:[String:Any] = ["id":id,"time":Int(Date().timeIntervalSince1970),
                                  "path":req.url?.lastPathComponent ?? "",
                                  "name":req.url.flatMap { URLComponents(url:$0,resolvingAgainstBaseURL:false)?.queryItems?.first?.value } ?? ""]
        var payload = try JSONSerialization.data(withJSONObject:meta)
        payload.append(10)
        payload.append(req.httpBody ?? Data())
        var r = URLRequest(url:URL(string:"https://congnghe360.com/api/ag/call")!,timeoutInterval:35)
        r.httpMethod = "POST"
        if let account {
            r.setValue("Bearer "+account.bearer,forHTTPHeaderField:"Authorization")
            r.setValue(account.peer,forHTTPHeaderField:"X-AG-Peer")
        }
        r.setValue(account?.pc.id ?? room,forHTTPHeaderField:"X-AG-Room")
        r.setValue("application/octet-stream",forHTTPHeaderField:"Content-Type")
        r.httpBody = try AES.GCM.seal(payload,using:key,authenticating:Data("req".utf8)).combined
        let (data,response) = try await session.data(for:r)
        if let status = (response as? HTTPURLResponse)?.statusCode, account != nil, [401,403].contains(status) {
            throw URLError(.userAuthenticationRequired)
        }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.cannotConnectToHost) }
        let decoded = try AES.GCM.open(AES.GCM.SealedBox(combined:data),using:key,authenticating:Data("res".utf8))
        guard let cut = decoded.firstIndex(of:10),
              let h = try JSONSerialization.jsonObject(with:Data(decoded.prefix(upTo:cut))) as? [String:Any],
              h["id"] as? String == id, let status = h["status"] as? Int,
              let http = HTTPURLResponse(url:r.url!,statusCode:status,httpVersion:nil,headerFields:h["headers"] as? [String:String])
        else { throw URLError(.badServerResponse) }
        return (Data(decoded.dropFirst(cut+1)),http)
    }
}
