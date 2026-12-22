from pathlib import Path
import os, threading, ipaddress, datetime, tempfile, socket, ssl
import psutil, uvicorn, cv2
from PIL import Image, ImageOps
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
import server
from connect import setup


def tls(ip):
    import win32crypt, secrets
    location=Path(os.environ["LOCALAPPDATA"])/"LyTranRemote"
    location.mkdir(exist_ok=True)
    saved=location/"pair-v3.bin"
    try:
        raw=win32crypt.CryptUnprotectData(saved.read_bytes(),None,None,None,1)[1]
        old,token,pemdata=raw.split(b"\n",2)
        cert=x509.load_pem_x509_certificate(pemdata)
        if old.decode()!=ip or cert.not_valid_after_utc<=datetime.datetime.now(datetime.timezone.utc):
            raise ValueError
        server.phone=token.decode()
    except Exception:
        server.phone=secrets.token_urlsafe(24)
        key = ec.generate_private_key(ec.SECP256R1())
        name = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, ip)])
        now = datetime.datetime.now(datetime.timezone.utc)
        cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name)
                .public_key(key.public_key()).serial_number(x509.random_serial_number())
                .not_valid_before(now - datetime.timedelta(minutes=10))
                .not_valid_after(now + datetime.timedelta(days=365))
                .add_extension(x509.SubjectAlternativeName([x509.IPAddress(ipaddress.ip_address(ip))]), False)
                .add_extension(x509.ExtendedKeyUsage([x509.ExtendedKeyUsageOID.SERVER_AUTH]),False)
                .sign(key,hashes.SHA256()))
        pemdata=cert.public_bytes(serialization.Encoding.PEM)+key.private_bytes(
            serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption())
        blob=win32crypt.CryptProtectData(ip.encode()+b"\n"+server.phone.encode()+b"\n"+pemdata,None,None,None,None,1)
        saved.write_bytes(blob)
    config = uvicorn.Config(server.app,host=ip,port=8792,access_log=False,log_config=None,
                            loop="asyncio",http="h11",ws="none",proxy_headers=False)
    with tempfile.NamedTemporaryFile(suffix=".pem",delete_on_close=False) as handle:
        pem = Path(handle.name)
        handle.close()
        pem.write_bytes(pemdata)
        config.ssl_certfile = str(pem)
        config.load()
        config.ssl.minimum_version = ssl.TLSVersion.TLSv1_2
    return config, cert.fingerprint(hashes.SHA256()).hex()


def qr(value):
    matrix = cv2.QRCodeEncoder_create().encode(value)
    img = ImageOps.expand(Image.fromarray(matrix),4,255)
    return img.resize((img.width*5,img.height*5),Image.Resampling.NEAREST)


def mcp_setup():
    folder = Path(os.environ["LOCALAPPDATA"])/"LyTranRemote"
    folder.mkdir(exist_ok=True)
    key = folder/"agent.key"
    if not key.exists():
        key.write_text(server.agent)
    server.agent = key.read_text().strip()
    if len(server.agent)<32:
        raise ValueError("Invalid agent.key")
    gemini = Path.home()/".gemini"
    targets = [gemini/"config/mcp_config.json"]
    for sub in ("antigravity", "antigravity-ide"):
        subdir = gemini/sub
        if subdir.exists():
            targets.append(subdir/"mcp_config.json")
    ide_dir = Path(os.environ.get("LOCALAPPDATA", ""))/"Programs/Antigravity IDE"
    if ide_dir.exists() and (gemini/"antigravity-ide/mcp_config.json") not in targets:
        targets.append(gemini/"antigravity-ide/mcp_config.json")
    for path in targets:
        path.parent.mkdir(parents=True,exist_ok=True)
        if not path.exists():
            path.write_text('{"mcpServers":{}}')
        setup(path,server.agent)


