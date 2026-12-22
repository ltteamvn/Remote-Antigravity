import SwiftUI
import CryptoKit
import Security

struct Message: Codable, Identifiable {
    let id, sender, text: String
}

final class NoRedirect: NSObject, URLSessionTaskDelegate {
    let pin: String
    init(pin: String) { self.pin = pin; super.init() }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust,
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              let leaf = chain.first else { completionHandler(.cancelAuthenticationChallenge,nil); return }
        let actual = SHA256.hash(data:SecCertificateCopyData(leaf) as Data).map { String(format:"%02x",$0) }.joined()
        guard actual == pin else { completionHandler(.cancelAuthenticationChallenge,nil); return }
        completionHandler(.useCredential,URLCredential(trust:trust))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor final class Connection: ObservableObject {
    @Published var online = false
    @Published var busy = false
    @Published var frame: UIImage?
    @Published var control = false
    @Published var messages = [Message]()
    @Published var failure = false
    @Published var denied = false
    @Published var appMode = "auto"
    private var modeUpdatedAt = Date.distantPast
    private var target = ""
    private var session: URLSession?
    private var endpoint: URL?
    private var token = ""

    private(set) var sessionID = UUID()

    @Published var cloud = false
    @Published var saved = PairStore.read() != nil
    @Published var saveError = false
    private var account:AccountRoute?
    private var canRelay = false

    func restore() async {
        guard !busy, !online, let code = PairStore.read() else { return }
        await connect(code)
    }

    func forget() {
        stop()
        PairStore.forget()
        saved = PairStore.read() != nil
        saveError = saved
    }

    func stop() {
        cloud = false
        account = nil
        sessionID = UUID()
        session?.invalidateAndCancel()
        session = nil
        token = ""
        online = false
        busy = false
        frame = nil
        messages = []
        control = false
        denied = false
        failure = false
    }

    func connect(_ code:String) async {
        stop()
        let fields = code.components(separatedBy:"|")
        if fields.count == 3 && fields[0] == "WEB" {
            busy = true
            let previous = sessionID
            do {
                let list = try await MemberAPI.devices(fields[1])
                guard previous == sessionID else { return }
                guard let pc = list.first(where: { $0.id == fields[2] }) else { throw URLError(.cannotFindHost) }
                account = try AccountRoute(pc,fields[1])
                canRelay = false
                cloud = true
                endpoint = URL(string:"https://congnghe360.com/api/ag")
                await handshake(code,URLSession(configuration:.ephemeral))
            } catch {
                guard previous == sessionID else { return }
                if let e = error as? URLError, [.userAuthenticationRequired,.noPermissionsToReadFile].contains(e.code) { forget() }
                busy = false
                failure = true
            }
            return
        }
        guard fields.count == 4, ["AG2","AG3"].contains(fields[0]), fields[2].count == 64, fields[3].count == 32 else {
            failure = true
            return
        }
        let ip = fields[1].components(separatedBy:".").compactMap { UInt8($0) }
        guard ip.count == 4, ip.map({ String($0) }).joined(separator:".") == fields[1],
              ip[0] == 10 || (ip[0] == 192 && ip[1] == 168) || (ip[0] == 172 && (16...31).contains(ip[1])),
              let url = URL(string:"https://" + fields[1] + ":8792") else { failure = true; return }
        busy = true
        canRelay = fields[0] == "AG3"
        endpoint = url
        token = fields[3]
        let current = URLSession(configuration:.ephemeral, delegate:NoRedirect(pin:fields[2]), delegateQueue:nil)
        await handshake(code,current)
    }

    private func handshake(_ code:String,_ current:URLSession) async {
        session = current
        do {
            _ = try await rpc("initialize", ["protocolVersion":"2025-06-18","capabilities":[String:String](),
                                            "clientInfo":["name":"LyTran iOS","version":"1.0"]])
            _ = try await request("mcp", ["jsonrpc":"2.0","method":"notifications/initialized"])
            try await refresh()
            guard session === current else { return }
            saveError = !PairStore.save(code)
            saved = PairStore.read() != nil
            online = true
            busy = false
        } catch {
            if session === current { stop(); failure = true }
        }
    }

    private func request(_ path:String, _ body:[String:Any]? = nil) async throws -> (Data,HTTPURLResponse) {
        guard let current = session, let base = endpoint else { throw CancellationError() }
        var r = URLRequest(url:base.appendingPathComponent(path),timeoutInterval:canRelay ? 2.5 : 8)
        r.setValue("Bearer " + token, forHTTPHeaderField:"Authorization")
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField:"Content-Type")
            r.setValue("application/json, text/event-stream", forHTTPHeaderField:"Accept")
            r.setValue("2025-06-18", forHTTPHeaderField:"MCP-Protocol-Version")
            r.httpBody = try JSONSerialization.data(withJSONObject:body)
        }
        return try await transport(r,current)
    }

    private func transport(_ r:URLRequest,_ current:URLSession) async throws -> (Data,HTTPURLResponse) {
        if let route = account {
            do {
                let result = try await Relay.call(r,token:"",account:route)
                guard current === session else { throw CancellationError() }
                guard (200...299).contains(result.1.statusCode) else { throw URLError(.badServerResponse) }
                return result
            } catch {
                if current === session, let e = error as? URLError {
                    if e.code == .userAuthenticationRequired { forget() }
                    else if e.code != .badServerResponse && e.code != .cancelled { stop(); failure = true }
                }
                throw error
            }
        }
        let safe = r.url?.lastPathComponent == "frame" || (r.url?.lastPathComponent == "mcp" &&
            !(String(data:r.httpBody ?? Data(),encoding:.utf8)?.contains("send_message") ?? false))
        let result:(Data,HTTPURLResponse)
        do {
            if cloud {
                result = try await Relay.call(r,token:token)
            } else {
                let (data,res) = try await current.data(for:r)
                guard let http = res as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                result = (data,http)
            }
        } catch {
            guard current === session, !Task.isCancelled, canRelay, safe else { throw error }
            if cloud {
                cloud = false
                throw error
            }
            result = try await Relay.call(r,token:token)
            guard session === current else { throw CancellationError() }
            cloud = true
        }
        guard current === session else { throw CancellationError() }
        if result.1.statusCode == 401 { forget(); throw URLError(.userAuthenticationRequired) }
        guard (200...299).contains(result.1.statusCode) else { throw URLError(.badServerResponse) }
        return result
    }

    func upload(_ data:Data, name:String) async throws {
        guard let current = session, let base = endpoint,
              var parts = URLComponents(url:base.appendingPathComponent("upload"),resolvingAgainstBaseURL:false)
        else { throw CancellationError() }
        parts.queryItems = [URLQueryItem(name:"name",value:name)]
        guard let url = parts.url else { throw URLError(.badURL) }
        var r = URLRequest(url:url,timeoutInterval:90)
        r.httpMethod = "POST"
        r.setValue("Bearer " + token, forHTTPHeaderField:"Authorization")
        r.setValue("application/octet-stream",forHTTPHeaderField:"Content-Type")
        r.httpBody = data
        _ = try await transport(r,current)
    }

    private func rpc(_ method:String, _ params:[String:Any]) async throws -> [String:Any] {
        let (data,_) = try await request("mcp", ["jsonrpc":"2.0","id":UUID().uuidString,
                                                 "method":method,"params":params])
        guard let reply = try JSONSerialization.jsonObject(with:data) as? [String:Any],
              let result = reply["result"] as? [String:Any] else { throw URLError(.cannotParseResponse) }
        return result
    }

    private func refresh() async throws {
        let result = try await rpc("tools/call", ["name":"read_messages","arguments":[String:String]()])
        guard let content = result["content"] as? [[String:String]], let raw = content.first?["text"]
        else { throw URLError(.cannotParseResponse) }
        messages = try JSONDecoder().decode([Message].self, from:Data(raw.utf8))
    }

    func poll(_ screen:Bool) async {
        let current = session
        while online && !Task.isCancelled && current === session {
            do {
                if screen {
                    let (data,http) = try await request("frame")
                    frame = UIImage(data:data)
                    control = http.value(forHTTPHeaderField:"X-Control") == "1"
                    target = http.value(forHTTPHeaderField:"X-Target") ?? ""
                    if Date().timeIntervalSince(modeUpdatedAt) > 2.5,
                       let mode = http.value(forHTTPHeaderField:"X-Mode"), !mode.isEmpty { appMode = mode }
                } else {
                    try await refresh()
                    failure = false
                }
            } catch {
                if Task.isCancelled || session !== current { return }
                if screen { frame = nil; control = false }
                else { failure = true }
            }
            try? await Task.sleep(nanoseconds:screen ? 450_000_000 : 2_000_000_000)
        }
    }

    func switchMode(_ mode:String) async {
        modeUpdatedAt = Date()
        appMode = mode
        _ = await send("mode", text:mode)
    }

    func send(_ action:String, text:String = "", x:CGFloat = 0, y:CGFloat = 0) async -> Bool {
        do {
            if action == "message" {
                _ = try await rpc("tools/call", ["name":"send_message","arguments":["text":text]])
            } else {
                _ = try await request("input", ["action":action,"target":target,"text":text,"x":x,"y":y])
            }
            denied = false
            return true
        } catch { denied = true; return false }
    }
}

