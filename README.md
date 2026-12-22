# Antigravity Remote · iOS 16+

Lý Trần · [Zalo](https://zalo.me/0398029854)

Ứng dụng SwiftUI dành cho iPhone, giao diện tiếng Việt mặc định, English và 简体中文. Mục Cài đặt cho phép bật xác thực của iOS. Khi vào nền, app ngắt phiên và xóa mã khỏi bộ nhớ ứng dụng. Địa chỉ máy tính được lưu cho lần sau.

## Build và cài đặt

1. Nếu mã nguồn chưa có trên GitHub, mở thư mục Git trên Windows và chạy Push-GitHub.cmd. Đăng nhập tài khoản có quyền ghi khi Git yêu cầu. Không dùng force push.
2. Vào [Actions](https://github.com/ltteamvn/Remote-Antigravity/actions), mở Remote IPA của commit vừa đẩy. Nếu cần, bật Actions và chọn Run workflow trên main. Sau khi build thành công tải artifact Remote-unsigned, giải nén lấy Remote-unsigned.ipa.
3. Bản này cần ký trước khi cài. Trên Windows, kết nối iPhone qua USB, xác nhận tin cậy, mở Sideloadly, chọn đúng thiết bị và IPA. Dùng tài khoản Apple của bạn trong Sideloadly để ký và cài. Bật Developer Mode và tin cậy nhà phát triển trong Cài đặt iPhone nếu iOS yêu cầu. Chữ ký có hạn và có thể cần ký lại. Không đưa thông tin Apple vào GitHub.
4. Nếu có Mac, cài XcodeGen, chạy `xcodegen generate`, mở Remote.xcodeproj bằng Xcode, chọn Team, đổi bundle ID nếu cần và chạy trực tiếp trên iPhone.

## Windows 10/11

Cần Python 3.11–3.13 và Tailscale trên cả hai thiết bị, cùng mạng riêng. Trong PowerShell tại thư mục dự án chạy lần đầu:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r Bridge/requirements.txt
.\.venv\Scripts\python.exe -m unittest discover -s Bridge -v
```

Chạy **Bridge.cmd** và chọn 1 để chỉ xem hoặc 2 để điều khiển. Giữ cửa sổ này mở. Mở PowerShell khác và chạy:

```powershell
tailscale serve http://127.0.0.1:8791
```

Làm theo hướng dẫn bật HTTPS nếu Tailscale yêu cầu. Chỉ dùng Serve trong mạng riêng, giới hạn truy cập cho thiết bị của bạn. Không dùng Funnel hay mở cổng Internet. Nhập URL https://…ts.net mà Serve hiển thị và iPhone token của Bridge vào app. Mã thay đổi mỗi lần chạy Bridge. Không dùng token trong JSON làm mã iPhone.

## Ghép MCP với Antigravity

Trong phần quản lý MCP của Antigravity, mở mcp_config.json. Sao chép JSON mà Bridge in ra. Nếu đã có mcpServers, chỉ ghép mục LyTranRemote vào bên trong và giữ các mục khác. Lưu, làm mới MCP rồi kiểm tra read_messages và send_message. Khóa MCP riêng lưu tại %LOCALAPPDATA%\LyTranRemote\agent.key. Dừng Bridge rồi xóa file này và cập nhật JSON nếu cần đổi khóa. Giữ kín cả hai mã.

Ví dụ yêu cầu agent trong Antigravity “Hãy gọi read_messages để đọc tin mới từ iPhone, tóm tắt tiến độ bằng send_message và hỏi lại trước khi thực hiện thao tác quan trọng.” MCP dùng chung hộp thư giữa các phiên đã cấu hình. Tin nhắn không tự khởi động agent. Bridge giữ 60 tin gần nhất trong RAM đến khi thoát, kể cả khi điện thoại ngắt kết nối. Không gửi bí mật qua hộp thư.

## Điều khiển

Đưa cửa sổ Antigravity.exe lên trước, giữ Windows mở khóa và không để máy ngủ. Dùng máy trong không gian riêng. Mở tab Điều khiển, chọn 2×–4× rồi kéo để xem chi tiết, chạm để nhấp. Chọn ô nhập trước, gửi văn bản một dòng tối đa 400 ký tự rồi bấm ↵ riêng. Hai mũi tên gửi Page Up/Down. Tab MCP hoạt động ngay cả khi cửa sổ bị thu nhỏ.

Đây là ảnh JPEG cập nhật định kỳ, không truyền âm thanh. PrintWindow có thể trả ảnh đen với tăng tốc GPU. Một số bản Electron có thể bỏ qua thông điệp chuột hoặc phím của Windows. Khi đổi cửa sổ, đưa Antigravity lên trước và đợi ảnh mới. Quyền điều khiển bao gồm giao diện terminal trong IDE, chỉ bật khi cần. Dùng Ctrl+C trong cả hai cửa sổ để dừng Bridge và Serve.

## Kiểm tra trước khi sử dụng

Kiểm tra trên iPhone SE và iPhone màn hình 6,5 inch ở cả hai hướng. Thử mã sai, 3 ngôn ngữ, hủy Face ID, mật mã, trở về từ nền, phóng to, nhập tiếng Việt trong tài liệu nháp, đổi ứng dụng Windows và xác nhận Bridge dừng gửi ảnh. Đối chiếu tin nhắn hai chiều bằng hai công cụ MCP.

[Google Antigravity MCP](https://antigravity.google/docs/mcp/) · [Tailscale Serve](https://tailscale.com/docs/reference/tailscale-cli/serve)
