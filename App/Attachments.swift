import SwiftUI
import PhotosUI
import ImageIO
import UniformTypeIdentifiers

struct Attachments: View {
    @ObservedObject var link: Connection
    let language:Int
    @State private var photo: PhotosPickerItem?
    @State private var picking = false
    @State private var busy = false
    @State private var status = ""
    private func tr(_ vi:String,_ en:String,_ zh:String) -> String { [vi,en,zh][language] }

    var body: some View {
        HStack(spacing:8) {
            PhotosPicker(selection:$photo,matching:.images) {
                Label(tr("Ảnh","Photo","图片"),systemImage:"photo")
                    .padding(.horizontal,10)
                    .padding(.vertical,6)
                    .background(.white.opacity(0.08),in:Capsule())
            }
            Button { picking = true } label: {
                Label(tr("Tệp","File","文件"),systemImage:"paperclip")
                    .padding(.horizontal,10)
                    .padding(.vertical,6)
                    .background(.white.opacity(0.08),in:Capsule())
            }
            if busy { ProgressView().scaleEffect(0.8) }
            if !status.isEmpty {
                Text(status).font(.caption2).foregroundColor(.secondary)
            }
        }
        .disabled(busy)
        .font(.caption.bold())
        .onChange(of:photo) { item in
            guard let item else { return }
            transfer {
                guard let data = try await item.loadTransferable(type:Data.self) else { throw URLError(.cannotDecodeContentData) }
                let ext = (CGImageSourceCreateWithData(data as CFData,nil).flatMap { CGImageSourceGetType($0) })
                    .flatMap { UTType($0 as String)?.preferredFilenameExtension } ?? "img"
                return (data,"Photo." + ext)
            }
        }
        .fileImporter(isPresented:$picking,allowedContentTypes:[.data]) { result in
            guard case let .success(url) = result else { return }
            transfer {
                try await Task.detached {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let file = try FileHandle(forReadingFrom:url)
                    defer { try? file.close() }
                    return (try file.read(upToCount:20971521) ?? Data(),url.lastPathComponent)
                }.value
            }
        }
    }

    private func transfer(_ load:@escaping () async throws -> (Data,String)) {
        busy = true
        status = ""
        let id = link.sessionID
        Task { @MainActor in
            defer { busy = false; photo = nil }
            do {
                let (data,name) = try await load()
                guard id == link.sessionID else { return }
                guard (1...20971520).contains(data.count) else {
                    status = tr("Tệp trống hoặc quá 20 MB","Empty or over 20 MB","空文件或超过20 MB")
                    return
                }
                try await link.upload(data,name:name)
                status = tr("Đã gửi • xem MCP","Sent • see MCP","已发送 • 查看 MCP")
            } catch {
                status = tr("Kiểm tra mạng và quyền nhận tệp trên PC","Check network and PC file permission","检查网络和电脑接收权限")
            }
        }
    }
}
