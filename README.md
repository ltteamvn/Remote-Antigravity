# AG Remote 3.1

Hướng dẫn sử dụng trong KET-NOI-ANTIGRAVITY.md. Gói dành cho thành viên trong Gui-cho-nguoi-khac. Tích hợp website và ghi chú đồng bộ trong VPS/README.md.

- App chứa SwiftUI cho iOS 16+. Dùng XcodeGen với project.yml. Build Release có thể tạo IPA chưa ký. Workflow trên GitHub hiện giải nén Remote-Antigravity-source.zip tạm gồm App, logo.png và project.yml. Workflow trong cây mã nguồn này dùng trực tiếp các file.
- Desktop chứa Electron, Node.js và bộ cài NSIS. Bridge/engine.py chạy Python qua đường ống riêng của Electron. Giao diện không mở cổng điều khiển cho trình duyệt. HTTPS 8792 phục vụ iPhone và 127.0.0.1:8791 phục vụ MCP.
- Để build lại trên Windows, dùng Python 3.13 với môi trường .venv, cài Bridge/requirements.txt và PyInstaller. Dùng PowerShell 7 chạy Desktop/build.ps1 với Electron 45.7.0 x64, rcedit và NSIS đã có trong cache. Đầu ra là build/AGRemote.exe. Đổi thư mục phiên bản cài đặt trong Desktop/AGRemote.nsi khi nâng cấp.
- Chạy python -m unittest discover -s Bridge từ thư mục gốc. Không đưa cấu hình VPS, dữ liệu đăng nhập hay khóa vào gói phân phối.
