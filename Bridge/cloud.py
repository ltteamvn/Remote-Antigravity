import asyncio, hashlib, json, os, time
import httpx
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
import server, base64, socket, re
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey,X25519PublicKey
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives import hashes
from cryptography.exceptions import InvalidTag

SITE="https://congnghe360.com"


class Channel:
    def __init__(self,token):
        self.token=token
        self.room=hashlib.sha256(("room:"+token).encode()).hexdigest()
        self.box=AESGCM(hashlib.sha256(("relay:"+token).encode()).digest())
        self.seen={}
        self.private=X25519PrivateKey.generate()
        self.public=base64.b64encode(self.private.public_key().public_bytes_raw()).decode()

    def account_box(self,peer):
        shared=self.private.exchange(X25519PublicKey.from_public_bytes(base64.b64decode(peer,validate=True)))
        return AESGCM(HKDF(algorithm=hashes.SHA256(),length=32,salt=self.room.encode(),info=b"AGRemote account v1").derive(shared))

    async def handle(self,packet,peer=""):
        box=self.account_box(peer) if peer else self.box
        header,body=box.decrypt(packet[:12],packet[12:],b"req").split(b"\n",1)
        meta=json.loads(header)
        now=time.time()
        path=meta["path"]
        ident=meta["id"]
        self.seen={k:v for k,v in self.seen.items() if v>now}
        if path not in {"frame","input","upload","mcp"} or abs(now-meta["time"])>60 or ident in self.seen or self.token!=server.phone:
            raise ValueError
        self.seen[ident]=now+125
        headers={"Authorization":"Bearer "+self.token,
                 "Content-Type":"application/octet-stream" if path=="upload" else "application/json"}
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=server.app),base_url="https://local") as local:
            r=await local.request("GET" if path=="frame" else "POST","/"+path,content=body,
                                  params={"name":meta.get("name","")} if path=="upload" else {},headers=headers)
        info={"id":ident,"status":r.status_code,"headers":{k:v for k,v in r.headers.items() if k in ("x-control","x-target")}}
        nonce=os.urandom(12)
        return nonce+box.encrypt(nonce,json.dumps(info).encode()+b"\n"+r.content,b"res")


async def run(username,password,notify):
    channel=Channel(server.phone)
    async with httpx.AsyncClient(base_url=SITE,timeout=32,trust_env=False) as c:
        auth=await c.post("/api/auth/login",json={"username":username,"password":password})
        del password
        auth.raise_for_status()
        c.headers.update({"X-AG-Room":channel.room,"Authorization":"Bearer "+auth.json()["token"]})
        c.headers.update({"X-AG-Public":channel.public,"X-AG-Name":re.sub("[^a-zA-Z0-9_.-]","-",socket.gethostname())[:63]})
        check=await c.post("/api/ag/poll",headers={"X-AG-Register":"1"})
        check.raise_for_status()
        if check.status_code!=204:
            raise ValueError
        notify(cloud="Đã kết nối • Pro • " + username)
        while channel.token==server.phone:
            r=await c.post("/api/ag/poll")
            r.raise_for_status()
            if r.status_code==204:
                continue
            try:
                data=await channel.handle(r.content,r.headers.get("x-ag-peer",""))
            except (ValueError,KeyError,InvalidTag,TypeError):
                continue
            reply=await c.post("/api/ag/reply",content=data,headers={"X-AG-Id":r.headers["x-ag-id"]})
            if reply.status_code!=404:
                reply.raise_for_status()
