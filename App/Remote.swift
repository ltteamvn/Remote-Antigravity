import SwiftUI
import LocalAuthentication

@main struct RemoteApp: App {
    var body: some Scene { WindowGroup { Home() } }
}

struct Home: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage("language") private var language = 0
    @AppStorage("protect") private var protect = false
    @State private var scanning = false
    @StateObject private var link = Connection()

    @State private var unlocked = false
    @State private var authError = false
    @State private var tab = 0
    @State private var full = false
    @State private var reset = 0
    @State private var draft = ""
    @State private var typing = ""
    @State private var sending = false

    private let mint = Color(red:0.29,green:0.91,blue:0.80)
    private let cyan = Color(red:0.20,green:0.74,blue:0.92)
    private let navy = Color(red:0.03,green:0.06,blue:0.12)
    private let slate = Color(red:0.07,green:0.13,blue:0.22)

    private func tr(_ vi:String,_ en:String,_ zh:String) -> String { [vi,en,zh][language] }
    private var name:String { tr("Điều khiển","Remote","远程控制") }
    private var settings:String { tr("Cài đặt","Settings","设置") }
    private var unlock:String { tr("Mở khóa","Unlock","解锁") }

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()
            if protect && !unlocked {
                lockScreen
            } else {
                TabView(selection:$tab) {
                    Group { if link.online { live } else { panel { remote } } }
                        .tag(0)
                        .tabItem { Label(name,systemImage:"display") }
                    panel { chat }
                        .tag(1)
                        .tabItem { Label("MCP",systemImage:"bubble.left.and.bubble.right.fill") }
                    panel { options }
                        .tag(2)
                        .tabItem { Label(settings,systemImage:"gearshape.fill") }
                }
            }
            if phase != .active { navy.ignoresSafeArea() }
        }
        .preferredColorScheme(.dark)
        .tint(mint)
        .onChange(of:phase) { state in
            if state == .background {
                unlocked = false
                disconnect()
            }
        }
        .task(id:"\(phase == .active)-\(!protect || unlocked)") {
            guard phase == .active && (!protect || unlocked) else { return }
            while !Task.isCancelled {
                if link.saved && !link.online && !scanning { await link.restore() }
                try? await Task.sleep(nanoseconds:8_000_000_000)
            }
        }
        .task(id:"\(tab)-\(link.online)-\(phase == .active)") {
            if phase == .active && tab != 2 && link.online { await link.poll(tab == 0) }
        }
    }

    var backgroundGradient: some View {
        LinearGradient(colors:[Color(red:0.06,green:0.14,blue:0.24),navy],startPoint:.topLeading,endPoint:.bottomTrailing)
    }

    var lockScreen: some View {
        VStack(spacing:24) {
            Spacer()
            ZStack {
                Circle()
                    .fill(mint.opacity(0.16))
                    .frame(width:116,height:116)
                    .blur(radius:14)
                logoView(size:84,radius:22)
            }
            VStack(spacing:6) {
                Text("AG Remote").font(.title.bold())
                Text("ANTIGRAVITY 2.0 & IDE")
                    .font(.caption.bold())
                    .tracking(1.8)
                    .foregroundColor(mint)
            }
            Button { authenticate(true) } label: {
                Label(unlock,systemImage:"faceid")
                    .font(.headline)
                    .frame(maxWidth:240,minHeight:46)
            }
            .buttonStyle(.borderedProminent)
            .foregroundColor(navy)
            authNotice
            Spacer()
        }
        .padding(24)
    }

    func disconnect() {
        link.stop()
        scanning = false
        draft = ""
        typing = ""
        full = false
    }

    func authenticate(_ enable:Bool) {
        Task { @MainActor in
            let context = LAContext()
            do {
                let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:unlock + " Antigravity")
                guard ok, phase != .background else { return }
                unlocked = true
                protect = enable
                authError = false
            } catch { authError = true }
        }
    }

    @ViewBuilder var authNotice: some View {
        if authError {
            Text(tr("Không thể xác thực. Hãy thử lại.","Authentication failed. Try again.","验证失败，请重试。"))
                .font(.footnote)
                .foregroundColor(.orange)
        }
    }

    func logoView(size:CGFloat = 48, radius:CGFloat = 13) -> some View {
        Image("logo")
            .resizable()
            .scaledToFill()
            .frame(width:size,height:size)
            .clipShape(RoundedRectangle(cornerRadius:radius,style:.continuous))
            .overlay(
                RoundedRectangle(cornerRadius:radius,style:.continuous)
                    .stroke(LinearGradient(colors:[mint.opacity(0.75),.white.opacity(0.2)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
            )
            .shadow(color:mint.opacity(0.18),radius:8,y:4)
    }

    var statusBadge: some View {
        HStack(spacing:6) {
            Circle()
                .fill(link.online && !link.failure ? mint : (link.saved ? Color.orange : Color.gray))
                .frame(width:8,height:8)
            Text(link.online && !link.failure
                 ? (link.cloud ? "Pro" : "LAN")
                 : (link.saved ? tr("Đang nối","Linking","重连中") : tr("Sẵn sàng","Ready","就绪")))
                .font(.caption.bold())
                .foregroundColor(link.online && !link.failure ? mint : .secondary)
        }
        .padding(.horizontal,10)
        .padding(.vertical,6)
        .background(.white.opacity(0.08),in:Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.12)))
    }

    func panel<Content:View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack(spacing:12) {
                    logoView(size:46,radius:13)
                    VStack(alignment:.leading,spacing:3) {
                        Text("AG Remote").font(.title3.bold())
                        Text("2.0 & IDE  ·  LÝ TRẦN")
                            .tracking(1.3)
                            .font(.caption2.bold())
                            .foregroundColor(mint)
                    }
                    Spacer()
                    statusBadge
                }
                .padding(.bottom,4)
                content()
            }
            .frame(maxWidth:780)
            .padding(18)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(backgroundGradient.ignoresSafeArea())
    }

    @ViewBuilder var remote: some View {
        if !link.online {
            if !link.saved { MemberLogin(link:link) }
            VStack(alignment:.leading,spacing:14) {
                HStack(spacing:10) {
                    Image(systemName:"qrcode.viewfinder")
                        .font(.title3)
                        .foregroundColor(mint)
                        .frame(width:36,height:36)
                        .background(mint.opacity(0.14),in:RoundedRectangle(cornerRadius:10,style:.continuous))
                    VStack(alignment:.leading,spacing:2) {
                        Text(tr("Kết nối LAN bằng QR","LAN QR Connection","局域网扫码连接")).font(.headline)
                        Text(tr("Hỗ trợ Antigravity 2.0 & Antigravity IDE","Supports Antigravity 2.0 & Antigravity IDE","支持 Antigravity 2.0 与 Antigravity IDE"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Text(tr("Cùng Wi-Fi? Mở AGRemote.exe trên PC, bấm Bật chia sẻ rồi Hiện mã và quét QR một lần.",
                        "Same Wi-Fi? Run AGRemote.exe on your PC, start sharing, show QR and scan once.",
                        "同一局域网下，在电脑运行 AGRemote.exe 开启共享并显示二维码后扫码即可。"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                if link.saved {
                    HStack(spacing:10) {
                        ProgressView().tint(mint)
                        Text(tr("Đã nhớ máy • Đang tự động kết nối lại…","Paired • Reconnecting automatically…","已记住设备 • 正在自动重连…"))
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(mint)
                        Spacer()
                    }
                    .padding(12)
                    .background(mint.opacity(0.1),in:RoundedRectangle(cornerRadius:12,style:.continuous))
                    Button(role:.destructive) { link.forget() } label: {
                        Label(tr("Quên máy này","Forget PC","忘记设备"),systemImage:"trash")
                            .frame(maxWidth:.infinity,minHeight:36)
                    }
                    .buttonStyle(.bordered)
                }
                if link.failure {
                    HStack(spacing:8) {
                        Image(systemName:"exclamationmark.triangle.fill").foregroundColor(.orange)
                        Text(tr("Kiểm tra Wi-Fi, quyền Mạng cục bộ và trạng thái chia sẻ trên PC.",
                                "Check Wi-Fi, Local Network permission and PC sharing status.",
                                "请检查无线网络、本地网络权限以及电脑端共享状态。"))
                            .font(.footnote)
                            .foregroundColor(.orange)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.12),in:RoundedRectangle(cornerRadius:10,style:.continuous))
                }
                Button { scanning = true } label: {
                    HStack(spacing:8) {
                        if link.busy { ProgressView().tint(navy) }
                        Label(tr("Quét mã QR","Scan QR code","扫描二维码"),systemImage:"qrcode.viewfinder")
                            .font(.headline)
                    }
                    .frame(maxWidth:.infinity,minHeight:42)
                }
                .buttonStyle(.borderedProminent)
                .foregroundColor(navy)
                .disabled(link.busy)
                .sheet(isPresented:$scanning) {
                    ZStack(alignment:.topTrailing) {
                        PairCamera { value in
                            scanning = false
                            Task { await link.connect(value) }
                        }
                        Button { scanning = false } label: {
                            Image(systemName:"xmark.circle.fill")
                                .font(.largeTitle)
                                .foregroundStyle(.white,.black.opacity(0.6))
                                .padding()
                        }
                    }
                }
            }
            .textFieldStyle(.roundedBorder)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .card()
        }
    }

    var live: some View {
        VStack(spacing:8) {
            HStack(spacing:8) {
                logoView(size:28,radius:8)
                HStack(spacing:5) {
                    Circle()
                        .fill(link.control ? mint : Color.orange)
                        .frame(width:7,height:7)
                    Text(link.control ? name : tr("Chỉ xem","View only","仅查看"))
                        .font(.caption.bold())
                }
                .padding(.horizontal,9)
                .padding(.vertical,5)
                .background(.white.opacity(0.08),in:Capsule())

                Text(link.cloud ? "Pro" : "LAN")
                    .font(.caption2.bold())
                    .foregroundColor(mint)
                    .padding(.horizontal,8)
                    .padding(.vertical,4)
                    .background(mint.opacity(0.14),in:Capsule())

                Spacer()

                Button { reset += 1 } label: {
                    Image(systemName:"arrow.up.left.and.arrow.down.right.and.arrow.up.right.and.arrow.down.left")
                        .font(.caption.bold())
                        .padding(7)
                        .background(.white.opacity(0.08),in:Circle())
                }
                .accessibilityLabel(tr("Vừa màn hình","Fit","适应"))

                Button { full = true } label: {
                    Image(systemName:"arrow.up.left.and.arrow.down.right")
                        .font(.caption.bold())
                        .padding(7)
                        .background(.white.opacity(0.08),in:Circle())
                }

                Button(role:.destructive) { link.forget(); disconnect() } label: {
                    Text(tr("Quên máy","Forget","忘记"))
                        .font(.caption.bold())
                        .padding(.horizontal,9)
                        .padding(.vertical,5)
                        .background(Color.red.opacity(0.16),in:Capsule())
                }
            }
            .padding(.horizontal,8)
            .padding(.top,4)

            if link.saveError {
                Text(tr("Không lưu được phiên vào Keychain","Could not save session to Keychain","无法保存会话到钥匙串"))
                    .font(.caption)
                    .foregroundColor(.orange)
            }

            HStack(spacing:6) {
                modeTab("auto", tr("Tự động","Auto","自动"))
                modeTab("antigravity", "AG 2.0")
                modeTab("ide", "AG IDE")
            }
            .padding(4)
            .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12,style:.continuous))
            .padding(.horizontal,4)

            screen
                .clipShape(RoundedRectangle(cornerRadius:14,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:14,style:.continuous).stroke(.white.opacity(0.1)))

            if link.control {
                HStack(spacing:6) {
                    keyButton("esc","escape","ESC")
                    keyButton("up","arrow.up","↑")
                    keyButton("down","arrow.down","↓")
                    keyButton("back","delete.left","⌫")
                    keyButton("enter","return","⏎")
                }
                .padding(.horizontal,4)
                composer($typing,false)
            } else {
                HStack {
                    Text(tr("Đang chờ cửa sổ Antigravity sẵn sàng…","Waiting for Antigravity window…","正在等待 Antigravity 窗口就绪…"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Attachments(link:link, language:language)
                }
                .padding(.horizontal,8)
            }
        }
        .padding(.horizontal,6)
        .padding(.bottom,6)
        .background(navy)
        .fullScreenCover(isPresented:$full) {
            ZStack(alignment:.topTrailing) {
                Color.black.ignoresSafeArea()
                screen
                HStack(spacing:12) {
                    Button { reset += 1 } label: { Image(systemName:"rectangle.arrowtriangle.2.inward") }
                    Button { full = false } label: { Image(systemName:"xmark.circle.fill") }
                }
                .font(.title3)
                .padding(.horizontal,14)
                .padding(.vertical,8)
                .background(.ultraThinMaterial,in:Capsule())
                .padding()
                if phase != .active { navy.ignoresSafeArea() }
            }
        }
    }

    func modeTab(_ mode:String,_ title:String) -> some View {
        let active = link.appMode == mode
        return Button { Task { await link.switchMode(mode) } } label: {
            Text(title)
                .font(.caption.bold())
                .frame(maxWidth:.infinity,minHeight:28)
                .background(active ? mint : Color.clear,in:RoundedRectangle(cornerRadius:9,style:.continuous))
                .foregroundColor(active ? navy : .secondary)
        }
    }

    func keyButton(_ key:String,_ icon:String,_ label:String) -> some View {
        Button { Task { _ = await link.send(key) } } label: {
            Image(systemName:icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth:.infinity,minHeight:34)
                .background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:10,style:.continuous))
                .overlay(RoundedRectangle(cornerRadius:10,style:.continuous).stroke(.white.opacity(0.1)))
        }
        .foregroundColor(.primary)
        .accessibilityLabel(label)
    }

    @ViewBuilder var screen: some View {
        if let frame = link.frame {
            ZoomScreen(image:frame, reset:reset) { x,y in
                if link.control { Task { _ = await link.send("tap",x:x,y:y) } }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
        } else {
            VStack(spacing:14) {
                logoView(size:56,radius:15).opacity(0.85)
                ProgressView().tint(mint)
                Text(tr("Đang tìm cửa sổ Antigravity 2.0 / IDE.\nKiểm tra ứng dụng trên PC và kết nối mạng.",
                        "Looking for Antigravity 2.0 / IDE window.\nCheck the PC app and network connection.",
                        "正在查找 Antigravity 2.0 / IDE 窗口。\n请检查电脑应用及网络连接。"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal,24)
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(slate.opacity(0.5))
        }
    }

    func composer(_ value:Binding<String>,_ chat:Bool) -> some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(alignment:.bottom,spacing:8) {
                TextField(chat ? tr("Nhắn cho Agent qua MCP…","Message Agent via MCP…","通过 MCP 发送消息…") : tr("Gõ vào ô đang chọn trên PC…","Type into focused field on PC…","输入到电脑当前焦点…"),text:value,axis:.vertical)
                    .lineLimit(1...5)
                    .padding(.horizontal,12)
                    .padding(.vertical,9)
                    .background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:14,style:.continuous))
                    .overlay(RoundedRectangle(cornerRadius:14,style:.continuous).stroke(.white.opacity(0.12)))
                Button {
                    let original = value.wrappedValue
                    sending = true
                    Task {
                        if await link.send(chat ? "message":"text",text:original), original == value.wrappedValue {
                            value.wrappedValue = ""
                        }
                        sending = false
                    }
                } label: {
                    Image(systemName:"arrow.up.circle.fill")
                        .font(.system(size:34))
                        .foregroundStyle(sending || value.wrappedValue.isEmpty ? Color.gray : mint)
                }
                .disabled(sending || value.wrappedValue.isEmpty || value.wrappedValue.unicodeScalars.count > 2000)
            }
            HStack {
                Attachments(link:link, language:language)
                Spacer()
                Text("\(value.wrappedValue.unicodeScalars.count)/2000")
                    .font(.caption2)
                    .foregroundColor(value.wrappedValue.unicodeScalars.count > 2000 ? .orange : .secondary)
            }
            if link.denied {
                Text(tr("Gửi thất bại","Send failed","发送失败"))
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
        .padding(.horizontal,4)
    }

    @ViewBuilder var chat: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Label("MCP Bridge",systemImage:"bubble.left.and.bubble.right.fill")
                    .font(.headline)
                    .foregroundColor(mint)
                Spacer()
                if link.online {
                    Text("\(link.messages.count)/60")
                        .font(.caption2.bold())
                        .foregroundColor(.secondary)
                        .padding(.horizontal,8)
                        .padding(.vertical,4)
                        .background(.white.opacity(0.08),in:Capsule())
                }
            }
            if link.online {
                Text(tr("Agent trên Antigravity 2.0 / IDE dùng read_messages và send_message để trao đổi trực tiếp.",
                        "Agents in Antigravity 2.0 / IDE use read_messages and send_message to communicate.",
                        "Antigravity 2.0 / IDE 中的智能体使用 read_messages 与 send_message 进行双向通信。"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
                composer($draft,true)
                if link.failure {
                    Text(tr("Mất kết nối MCP","MCP connection lost","MCP 连接中断"))
                        .font(.footnote)
                        .foregroundColor(.orange)
                }
                if link.messages.isEmpty {
                    VStack(spacing:10) {
                        Image(systemName:"tray")
                            .font(.title)
                            .foregroundColor(.secondary)
                        Text(tr("Chưa có tin nhắn nào","No messages yet","暂无消息"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth:.infinity)
                    .padding(.vertical,28)
                } else {
                    VStack(spacing:10) {
                        ForEach(link.messages.reversed()) { item in
                            let isPhone = item.sender == "iPhone"
                            HStack {
                                if isPhone { Spacer(minLength:36) }
                                VStack(alignment:.leading,spacing:5) {
                                    Text(item.sender)
                                        .font(.caption2.bold())
                                        .foregroundColor(isPhone ? mint : cyan)
                                    Text(verbatim:item.text)
                                        .font(.subheadline)
                                        .textSelection(.enabled)
                                }
                                .padding(12)
                                .background(isPhone ? mint.opacity(0.14) : .white.opacity(0.07),
                                            in:RoundedRectangle(cornerRadius:16,style:.continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius:16,style:.continuous)
                                        .stroke(isPhone ? mint.opacity(0.35) : .white.opacity(0.1))
                                )
                                if !isPhone { Spacer(minLength:36) }
                            }
                        }
                    }
                }
            } else {
                VStack(alignment:.leading,spacing:12) {
                    Text(tr("Kết nối với PC trước khi nhắn tin MCP.","Connect to your PC before using MCP chat.","使用 MCP 消息前请先连接电脑。"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Button { tab = 0 } label: {
                        Label(tr("Đến màn hình kết nối","Go to connection","前往连接"),systemImage:"arrow.right.circle.fill")
                            .frame(maxWidth:.infinity,minHeight:38)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundColor(navy)
                }
            }
        }
        .card()
    }

    var options: some View {
        VStack(spacing:16) {
            HStack(spacing:14) {
                logoView(size:56,radius:15)
                VStack(alignment:.leading,spacing:4) {
                    Text("AG Remote 3.2").font(.headline)
                    Text(tr("Hỗ trợ Antigravity 2.0 & Antigravity IDE","Supports Antigravity 2.0 & Antigravity IDE","支持 Antigravity 2.0 与 Antigravity IDE"))
                        .font(.caption)
                        .foregroundColor(mint)
                    Text(tr("Tác giả: Lý Trần","Developer: Lý Trần","作者: Lý Trần"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            .card()

            VStack(alignment:.leading,spacing:14) {
                Label(settings,systemImage:"slider.horizontal.3").font(.headline)
                HStack {
                    Text(tr("Ngôn ngữ","Language","语言"))
                    Spacer()
                    Picker(tr("Ngôn ngữ","Language","语言"),selection:$language) {
                        Text("🇻🇳 Tiếng Việt").tag(0)
                        Text("🇺🇸 English").tag(1)
                        Text("🇨🇳 简体中文").tag(2)
                    }
                    .pickerStyle(.menu)
                }
                Divider().overlay(.white.opacity(0.1))
                Toggle(tr("Face ID hoặc mật mã iPhone","Face ID or iPhone passcode","面容 ID 或 iPhone 密码"),
                       isOn:Binding(get:{protect},set:{ authenticate($0) }))
                authNotice
                Text(tr("Tự kết nối lại khi mở app. Chọn Quên máy để xóa ghép đôi.","Reconnects when reopened. Forget removes pairing.","应用进入后台时将断开连接。"))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .card()

            VStack(alignment:.leading,spacing:10) {
                Label(tr("Giới thiệu & Hỗ trợ","About & Support","关于与支持"),systemImage:"info.circle").font(.headline)
                Text(tr("Xem và điều khiển Antigravity 2.0 / Antigravity IDE trên Windows, trao đổi công việc với agent qua MCP.",
                        "View and control Antigravity 2.0 / Antigravity IDE on Windows and exchange updates with your agent via MCP.",
                        "远程查看和控制 Windows 上的 Antigravity 2.0 / Antigravity IDE，通过 MCP 与智能体交流。"))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Link(destination:URL(string:"https://zalo.me/0398029854")!) {
                    Label("Zalo · 0398029854",systemImage:"message.fill")
                        .frame(maxWidth:.infinity,minHeight:36)
                }
                .buttonStyle(.bordered)
            }
            .card()
        }
    }
}

extension View {
    func card() -> some View {
        padding(18)
            .frame(maxWidth:.infinity,alignment:.leading)
            .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:20,style:.continuous))
            .overlay(
                RoundedRectangle(cornerRadius:20,style:.continuous)
                    .stroke(LinearGradient(colors:[.white.opacity(0.16),.white.opacity(0.05)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
            )
    }
}
