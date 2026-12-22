import SwiftUI
import CryptoKit

struct PC: Codable, Identifiable {
    let id, name, key: String
}

struct AccountRoute {
    let pc: PC
    let bearer: String
    let peer: String
    let key: SymmetricKey

    init(_ device:PC,_ token:String) throws {
        guard let data = Data(base64Encoded:device.key) else { throw URLError(.cannotDecodeContentData) }
        let host = try Curve25519.KeyAgreement.PublicKey(rawRepresentation:data)
        let phone = Curve25519.KeyAgreement.PrivateKey()
        let secret = try phone.sharedSecretFromKeyAgreement(with:host)
        key = secret.hkdfDerivedSymmetricKey(using:SHA256.self,salt:Data(device.id.utf8),
                                            sharedInfo:Data("AGRemote account v1".utf8),outputByteCount:32)
        peer = phone.publicKey.rawRepresentation.base64EncodedString()
        pc = device
        bearer = token
    }
}

enum MemberAPI {
    static func request(_ path:String, token:String = "", body:[String:String]? = nil) async throws -> Data {
        var r = URLRequest(url:URL(string:"https://congnghe360.com/api/"+path)!,timeoutInterval:15)
        if !token.isEmpty { r.setValue("Bearer "+token,forHTTPHeaderField:"Authorization") }
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json",forHTTPHeaderField:"Content-Type")
            r.httpBody = try JSONEncoder().encode(body)
        }
        let (data,response) = try await Relay.session.data(for:r)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 400,401: throw URLError(.userAuthenticationRequired)
        case 403: throw URLError(.noPermissionsToReadFile)
        default: throw URLError(.cannotConnectToHost)
        }
    }
    static func devices(_ token:String) async throws -> [PC] {
        let data = try await request("ag/devices",token:token)
        return try JSONDecoder().decode([PC].self,from:data)
    }
}

struct MemberLogin: View {
    @ObservedObject var link:Connection
    @State private var username = ""
    @State private var password = ""
    @State private var bearer = ""
    @State private var pcs:[PC] = []
    @State private var info = ""
    @State private var loading = false
    @Environment(\.scenePhase) private var phase
    private let mint = Color(red:0.29,green:0.91,blue:0.80)
    private let navy = Color(red:0.03,green:0.06,blue:0.12)

    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:10) {
                Image(systemName:"cloud.fill")
                    .font(.title3)
                    .foregroundColor(mint)
                    .frame(width:36,height:36)
                    .background(mint.opacity(0.14),in:RoundedRectangle(cornerRadius:10,style:.continuous))
                VStack(alignment:.leading,spacing:2) {
                    HStack(spacing:6) {
                        Text("Tài khoản Pro").font(.headline)
                        Text("CLOUD")
                            .font(.caption2.bold())
                            .foregroundColor(navy)
                            .padding(.horizontal,6)
                            .padding(.vertical,2)
                            .background(mint,in:Capsule())
                    }
                    Text("Kết nối từ xa qua congnghe360.com")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Text("Đăng nhập cùng tài khoản congnghe360.com trên PC và iPhone để kết nối không cần QR.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            if bearer.isEmpty {
                HStack(spacing:10) {
                    Image(systemName:"person.fill").foregroundColor(.secondary).frame(width:18)
                    TextField("Tên đăng nhập",text:$username).textContentType(.username)
                }
                .padding(.horizontal,12).padding(.vertical,10)
                .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:12,style:.continuous).stroke(.white.opacity(0.1)))

                HStack(spacing:10) {
                    Image(systemName:"lock.fill").foregroundColor(.secondary).frame(width:18)
                    SecureField("Mật khẩu",text:$password).textContentType(.password)
                }
                .padding(.horizontal,12).padding(.vertical,10)
                .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:12,style:.continuous).stroke(.white.opacity(0.1)))
            }
            Button {
                let id = link.sessionID
                loading = true
                info = ""
                Task { @MainActor in
                    defer { loading = false; password = "" }
                    do {
                        var userToken = bearer
                        if userToken.isEmpty {
                            let data = try await MemberAPI.request("auth/login",body:["username":username.trimmingCharacters(in:.whitespaces),"password":password])
                            guard let reply = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                                  let token = reply["token"] as? String, !token.isEmpty else { throw URLError(.badServerResponse) }
                            userToken = token
                        }
                        let list = try await MemberAPI.devices(userToken)
                        guard id == link.sessionID, phase == .active else { return }
                        bearer = userToken
                        pcs = list
                        info = list.isEmpty ? "Chưa thấy máy. Bật chia sẻ và đăng nhập trên PC rồi làm mới." : "Chọn máy tính đang chia sẻ"
                    } catch {
                        bearer = ""
                        pcs = []
                        switch (error as? URLError)?.code {
                        case .userAuthenticationRequired: info = "Sai tài khoản hoặc mật khẩu, hoặc phiên đã hết hạn."
                        case .noPermissionsToReadFile: info = "Cần gói Pro còn hạn và quyền kết nối khác mạng."
                        default: info = "Không thể tải danh sách máy từ congnghe360.com."
                        }
                    }
                }
            } label: {
                HStack(spacing:8) {
                    if loading { ProgressView().tint(navy) }
                    Text(bearer.isEmpty ? "Đăng nhập" : "Làm mới danh sách")
                        .font(.headline)
                        .frame(maxWidth:.infinity,minHeight:36)
                }
            }
            .buttonStyle(.borderedProminent)
            .foregroundColor(navy)
            .disabled(loading || link.busy || (bearer.isEmpty && (password.isEmpty || username.isEmpty)))

            if !info.isEmpty {
                Text(info).font(.footnote).foregroundColor(pcs.isEmpty ? .orange : mint)
            }
            ForEach(pcs) { pc in
                Button { Task { await link.connect("WEB|"+bearer+"|"+pc.id) } } label: {
                    HStack {
                        Image(systemName:"desktopcomputer").foregroundColor(mint)
                        Text(pc.name).font(.subheadline.bold())
                        Spacer()
                        Text(String(pc.id.prefix(6)))
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)
                        Image(systemName:"chevron.right").font(.caption).foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12,style:.continuous))
                }
                .foregroundColor(.primary)
                .disabled(link.busy)
            }
            if !bearer.isEmpty {
                Button("Đổi tài khoản") { bearer = ""; pcs = []; info = "" }
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .card()
        .onChange(of:phase) { value in
            if value == .background { password = ""; bearer = ""; pcs = []; info = "" }
        }
    }
}
