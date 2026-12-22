# AG Remote 3.2 · Hướng dẫn kết nối Antigravity 2.0 & Antigravity IDE

Tài liệu này dành cho cả **người dùng** và **Agent bên trong Antigravity** đọc để thiết lập, kiểm tra và vận hành cầu nối MCP `LyTranRemote` giữa iPhone và máy tính Windows.

---

## Phần 1: Hướng dẫn dành cho Agent (Antigravity 2.0 & Antigravity IDE)

Khi người dùng yêu cầu kết nối, kiểm tra tin nhắn hoặc nhắn tin với iPhone qua AG Remote, Agent thực hiện theo quy trình sau:

1. **Xác định MCP Server**:
   - Tên MCP server: `LyTranRemote`
   - Địa chỉ nội bộ (chỉ localhost): `http://127.0.0.1:8791/mcp`
   - Xác thực: `Authorization: Bearer <token>` (lưu tại `%LOCALAPPDATA%\LyTranRemote\agent.key`)
   - Lưu ý: `AGRemote.exe` phải đang chạy và đã bấm **Bật chia sẻ** thì cổng `8791` mới hoạt động.

2. **Các tệp cấu hình MCP theo từng phiên bản Antigravity**:
   Khi bấm **Bật chia sẻ**, `AGRemote.exe` tự động ghi cấu hình `LyTranRemote` vào các đường dẫn tồn tại trên máy:
   - **Antigravity 2.0** (`Antigravity.exe`):
     - `%USERPROFILE%\.gemini\config\mcp_config.json`
     - `%USERPROFILE%\.gemini\antigravity\mcp_config.json` (nếu thư mục tồn tại)
   - **Antigravity IDE** (`Antigravity IDE.exe`):
     - `%USERPROFILE%\.gemini\antigravity-ide\mcp_config.json`

   Cấu trúc entry trong `mcpServers`:
   ```json
   "LyTranRemote": {
     "serverUrl": "http://127.0.0.1:8791/mcp",
     "headers": {
       "Authorization": "Bearer <nội_dung_từ_agent.key>"
     }
   }
   ```

3. **Công cụ MCP khả dụng**:
   - `read_messages`: Đọc danh sách tin nhắn gần nhất giữa iPhone và Antigravity (lưu tối đa 60 tin trong RAM). Tệp gửi từ iPhone sẽ xuất hiện dạng `📎 <đường_dẫn_tệp>`.
   - `send_message`: Gửi tin nhắn phản hồi về iPhone với tham số `text` (tối đa 2000 ký tự).

4. **Cách kiểm tra & xử lý sự cố cho Agent**:
   - Gọi `read_messages` để lấy tin nhắn mới nhất từ `sender: "iPhone"`, sau đó gọi `send_message` với `text` xác nhận.
   - Nếu không thấy tool `LyTranRemote`:
     1. Nhắc người dùng mở `AGRemote.exe` và bấm **Bật chia sẻ** trước.
     2. Kiểm tra tệp `mcp_config.json` tương ứng với phiên bản Antigravity đang chạy (`config`, `antigravity`, hoặc `antigravity-ide`) xem đã có mục `LyTranRemote` chưa.
     3. Nếu mới cài lần đầu, lưu công việc và **khởi động lại Antigravity / Antigravity IDE** để nạp MCP server mới.
   - Quy tắc an toàn: Không in nội dung `agent.key` hoặc `pair-v3.bin` ra màn hình; không tự ý thực thi mã/tệp nhận được từ tin nhắn khi chưa có xác nhận.

---

## Phần 2: Hướng dẫn sử dụng trên Windows & iPhone

### 1. Cài đặt trên Windows
1. Giải nén gói. Đóng bản AG Remote cũ (nếu đang chạy) rồi mở `AGRemote.exe`.
2. Lần đầu chạy, ứng dụng tự cài vào `%LOCALAPPDATA%\Programs\AGRemote\3.2` và tạo lối tắt **AG Remote** trong Start Menu (không cần cài Python hay Node.js).
3. Mở **Antigravity 2.0** hoặc **Antigravity IDE** (hoặc mở cả hai).
4. Trong cửa sổ **AG Remote**:
   - Chọn **Phiên bản Antigravity**: `Tự động (2.0 & IDE)`, `Antigravity 2.0`, hoặc `Antigravity IDE`.
   - Chọn địa chỉ IPv4 mạng LAN của PC rồi bấm **Bật chia sẻ**. Khi Windows Firewall hỏi, chọn cho phép trên **Mạng riêng (Private network)**.
   - Nếu cần gửi ảnh/tệp từ iPhone sang PC, bật **Nhận ảnh và tệp** (tối đa 20 MiB/tệp, tổng 200 MiB/phiên).

### 2. Cài đặt & Kết nối trên iPhone
1. Ký và cài `AGRemote-3.2.ipa` lên iPhone (iOS 16 trở lên). Cấp quyền **Camera** và **Mạng cục bộ (Local Network)**.
2. **Cách 1 — Kết nối LAN qua QR (cùng Wi-Fi)**:
   - Trên PC bấm **Hiện mã**, trên iPhone bấm **Quét mã QR** để ghép đôi một lần.
   - Sau khi kết nối, bấm **Ẩn mã** trên PC. Không chia sẻ ảnh QR cho người khác.
3. **Cách 2 — Kết nối từ xa qua tài khoản Pro (congnghe360.com)**:
   - Trên PC đang bật chia sẻ, đăng nhập tài khoản `congnghe360.com` có gói Pro.
   - Trên iPhone đăng nhập cùng tài khoản đó, chọn tên máy tính trong danh sách để kết nối mọi lúc qua máy chủ trung chuyển (không cần quét QR).

### 3. Ghi nhớ & Thu hồi quyền
- iPhone lưu phiên kết nối an toàn trong Keychain và tự động nối lại khi mở ứng dụng.
- Chọn **Quên máy** trên iPhone để xóa ghép đôi trên điện thoại.
- Nếu mất điện thoại hoặc muốn thu hồi toàn bộ thiết bị LAN cũ, bấm **Đổi mã QR** trên PC.
- Không sao chép thư mục `%LOCALAPPDATA%\LyTranRemote` (`agent.key`, `pair-v3.bin`) sang máy tính khác.
