import asyncio, base64, io, json, os, socket, sys, threading
from pathlib import Path
import cloud, desktop, direct, server, uvicorn

def emit(**data):
    print(json.dumps(data,ensure_ascii=True),flush=True)

def addresses():
    return [a.address for entries in direct.psutil.net_if_addrs().values() for a in entries
            if a.family==socket.AF_INET and any(direct.ipaddress.ip_address(a.address) in
            direct.ipaddress.ip_network(net) for net in ("192.168.0.0/16","10.0.0.0/8","172.16.0.0/12"))]

def prepare(ip):
    if ip not in addresses():
        raise ValueError("Chọn địa chỉ LAN hợp lệ")
    sockets=[]
    try:
        for host,port in [(ip,8792),("127.0.0.1",8791)]:
            sock=socket.socket()
            sockets.append(sock)
            sock.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
            sock.bind((host,port))
        tls,pin=direct.tls(ip)
        local=uvicorn.Config(server.app,host="127.0.0.1",port=8791,access_log=False,log_config=None,
                             loop="asyncio",http="h11",ws="none",proxy_headers=False)
        local.load()
        direct.mcp_setup()
        out=io.BytesIO()
        direct.qr(f"AG3|{ip}|{pin}|{server.phone}").save(out,"PNG")
        return [uvicorn.Server(tls),uvicorn.Server(local)],sockets,base64.b64encode(out.getvalue()).decode()
    except Exception:
        for s in sockets:
            s.close()
        raise

async def relay(user,password):
    try:
        await cloud.run(user,password,emit)
    except cloud.httpx.HTTPStatusError as e:
        emit(cloud={400:"Sai tài khoản hoặc mật khẩu",403:"Cần Pro hoặc quyền quản trị",404:"VPS chưa cài trung chuyển"}.get(e.response.status_code,"VPS từ chối kết nối"))
    except Exception:
        emit(cloud="Chưa kết nối được VPS")

async def main():
    tasks=[]
    remote=None
    last_mode="auto"
    emit(ips=addresses())
    while True:
        line=await asyncio.to_thread(sys.stdin.buffer.readline)
        if not line:
            break
        try:
            msg=json.loads(line)
            del line
            cmd=msg["cmd"]
            if cmd=="start" and not tasks:
                desktop.set_target_mode(msg.get("mode","auto"))
                services,socks,image=prepare(msg["ip"])
                desktop.background=True
                server.allow=True
                tasks=[asyncio.create_task(s.serve(sockets=[sock])) for s,sock in zip(services,socks)]
                for _ in range(60):
                    if all(s.started for s in services):
                        break
                    await asyncio.sleep(.05)
                else:
                    raise RuntimeError
                emit(qr=image)
            elif cmd=="target_app":
                desktop.set_target_mode(msg.get("mode","auto"))
            elif cmd=="folder":
                server.inbox.mkdir(parents=True,exist_ok=True)
                os.startfile(server.inbox)
            elif cmd=="permissions":
                server.receive=msg.get("files") is True
            elif cmd=="target" and tasks:
                if desktop.target_mode!=last_mode:
                    last_mode=desktop.target_mode
                    emit(mode=last_mode)
                try:
                    h,w,height=desktop.source_window()
                    emit(target=h if not desktop.foreground((h,w,height)) else 0)
                except Exception:
                    emit(target=0)
            elif cmd=="preview":
                try:
                    desktop.accept_preview(msg["id"],base64.b64decode(msg["data"]))
                except Exception:
                    pass
            elif cmd=="cloud" and tasks:
                if remote:
                    remote.cancel()
                if msg.get("username"):
                    emit(cloud="Đang xác thực…")
                    remote=asyncio.create_task(relay(msg.pop("username"),msg.pop("password")))
                else:
                    emit(cloud="Đã tắt")
            elif cmd=="rotate":
                (Path(os.environ["LOCALAPPDATA"])/"LyTranRemote"/"pair-v3.bin").unlink(missing_ok=True)
                server.phone=server.secrets.token_urlsafe(24)
                emit(restart=True)
                break
        except Exception as e:
            emit(error="Không khởi động được. Kiểm tra cổng 8791/8792 và cấu hình MCP. "+type(e).__name__)
    if remote:
        remote.cancel()
    if tasks:
        for service in services:
            service.should_exit=True
        await asyncio.gather(*tasks,return_exceptions=True)

if __name__=="__main__":
    asyncio.run(main())
