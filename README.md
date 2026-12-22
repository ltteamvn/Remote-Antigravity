# AG Remote 2.0 • Lý Trần

[Liên hệ Zalo](https://zalo.me/0398029854) · iOS 16+ và Windows 10/11

1. Dùng bản IPA 2.0 đã ký trên iPhone. Cho phép Camera và Mạng cục bộ. Máy tính và iPhone cần cùng mạng LAN tin cậy, tránh Wi-Fi khách.
2. Mở AGRemote.exe trên Windows, chọn IPv4 của máy cùng mạng với iPhone rồi bấm Bắt đầu ghép đôi. Nếu Windows hỏi, chỉ cho phép trên mạng riêng. Không mở cổng trên router. Cho phép chuột và bàn phím nếu cần điều khiển.
3. Mở app, chọn Quét mã QR. Mã chứa khóa phiên và dấu vân tay chứng chỉ HTTPS. Không gửi ảnh mã này cho người khác. Tất cả thiết bị có mã và truy cập được máy trong mạng đều có thể kết nối trong phiên.
4. Lần đầu mở lại Antigravity để nạp LyTranRemote. Chương trình sao lưu và bổ sung mục này trong ~/.gemini/config/mcp_config.json. Đưa Antigravity lên trước, không thu nhỏ. Đóng AGRemote để dừng chia sẻ và vô hiệu hóa mã. Sau khi ứng dụng iPhone chạy nền cần quét lại.
5. Tab MCP trao đổi 60 tin gần nhất trong RAM. Yêu cầu agent gọi read_messages và send_message khi cần. Không tự khởi chạy agent. Khi cho phép điều khiển, người có mã có thể tương tác cả với terminal trong IDE. Không sử dụng mạng công cộng.

Màn hình cập nhật theo ảnh JPEG. Một số cấu hình GPU có thể cho ảnh đen hoặc cửa sổ Electron có thể bỏ qua phím. Phiên bản LAN chưa hỗ trợ 4G/5G bên ngoài mạng. Không cần Tailscale.

## Build từ mã nguồn

Giải nén Remote-Antigravity-source.zip. Trên Windows dùng Python 3.13 có Tk, cài pip install -r Bridge/requirements.txt pyinstaller rồi chạy python -m PyInstaller --onefile --windowed --name AGRemote Bridge/direct.py hoặc python Bridge/direct.py. Trên macOS chạy xcodegen generate rồi mở Remote.xcodeproj. GitHub Actions build IPA chưa ký, cần ký trước khi cài.
