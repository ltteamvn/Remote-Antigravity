import asyncio, json, os, time, unittest
from fastapi import FastAPI,HTTPException
import httpx
from VPS.ag_relay import install, eligible
import cloud,server

class Tests(unittest.IsolatedAsyncioTestCase):
    def test_plans(self):
        for u in [None,dict(plan_id="plus"),dict(plan_id="trial"),dict(plan_id="pro",plan_expires_at=1),dict(plan_id="pro",is_active=False)]:
            self.assertFalse(eligible(u))
        self.assertTrue(eligible(dict(plan_id="pro",plan_expires_at=time.time()+60)))
        self.assertTrue(eligible(dict(role="admin")))

    async def test_roundtrip(self):
        app=FastAPI()
        def account(req):
            return {"id":1,"plan_id":req.headers.get("plan")}
        def admin(req):
            if req.headers.get("admin")!="yes":
                raise HTTPException(403)
        install(app,account,admin)
        channel=cloud.Channel(server.phone)
        async with httpx.AsyncClient(base_url="https://test",transport=httpx.ASGITransport(app=app)) as c:
            c.headers["X-AG-Room"]=channel.room
            self.assertEqual((await c.post("/api/ag/poll")).status_code,403)
            self.assertEqual((await c.get("/api/admin/ag")).status_code,403)
            host={"plan":"pro","Authorization":"Bearer test"}
            self.assertEqual((await c.post("/api/ag/poll",headers={**host,"X-AG-Register":"1"})).status_code,204)
            nonce=os.urandom(12)
            inp=json.dumps(dict(id="abc",time=int(time.time()),path="mcp")).encode()+b'\n{"jsonrpc":"2.0","method":"ping","id":1}'
            data=nonce+channel.box.encrypt(nonce,inp,b"req")
            call=asyncio.create_task(c.post("/api/ag/call",content=data))
            r=await c.post("/api/ag/poll",headers=host)
            out=await channel.handle(r.content)
            with self.assertRaises(ValueError):
                await channel.handle(data)
            res=await c.post("/api/ag/reply",headers={**host,"X-AG-Id":r.headers["x-ag-id"]},content=out)
            self.assertEqual(res.status_code,204)
            answer=(await call).content
            plain=channel.box.decrypt(answer[:12],answer[12:],b"res")
            self.assertEqual(json.loads(plain.split(b"\n")[1])["result"],{})
            hdr={"admin":"yes","origin":"https://congnghe360.com","x-ag-admin":"1"}
            self.assertEqual((await c.post("/api/admin/ag",headers=hdr,json={"user":1,"block":True})).status_code,200)
            self.assertEqual((await c.post("/api/ag/poll",headers=host)).status_code,403)
            self.assertEqual((await c.post("/api/ag/call",content=data)).status_code,404)

    async def test_same_account_without_qr(self):
        import base64
        from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey,X25519PublicKey
        from cryptography.hazmat.primitives.kdf.hkdf import HKDF
        from cryptography.hazmat.primitives import hashes
        from cryptography.hazmat.primitives.ciphers.aead import AESGCM
        app=FastAPI()
        def member(req):
            return {"id":int(req.headers["user"]),"plan_id":req.headers.get("plan","pro")}
        install(app,member,member)
        channel=cloud.Channel(server.phone)
        async with httpx.AsyncClient(base_url="https://test",transport=httpx.ASGITransport(app=app)) as c:
            c.headers.update({"Authorization":"Bearer test","user":"1","X-AG-Room":channel.room})
            host={"X-AG-Public":channel.public,"X-AG-Name":"MyPC"}
            self.assertEqual((await c.post("/api/ag/poll",headers={**host,"X-AG-Register":"1"})).status_code,204)
            self.assertEqual((await c.get("/api/ag/devices",headers={"user":"2"})).json(),[])
            self.assertEqual((await c.get("/api/ag/devices",headers={"plan":"plus"})).status_code,403)
            device=(await c.get("/api/ag/devices")).json()[0]
            self.assertEqual(device["name"],"MyPC")
            private=X25519PrivateKey.generate()
            peer=base64.b64encode(private.public_key().public_bytes_raw()).decode()
            shared=private.exchange(X25519PublicKey.from_public_bytes(base64.b64decode(device["key"])))
            box=AESGCM(HKDF(algorithm=hashes.SHA256(),length=32,salt=device["id"].encode(),info=b"AGRemote account v1").derive(shared))
            raw=json.dumps({"id":"abc","path":"mcp","time":time.time()}).encode()+b'\n{"jsonrpc":"2.0","method":"ping","id":1}'
            nonce=os.urandom(12)
            payload=nonce+box.encrypt(nonce,raw,b"req")
            h={"X-AG-Peer":peer}
            for other in [{"user":"2"},{"plan":"trial"}]:
                self.assertEqual((await c.post("/api/ag/call",headers={**h,**other},content=payload)).status_code,403)
            call=asyncio.create_task(c.post("/api/ag/call",headers=h,content=payload))
            poll=await c.post("/api/ag/poll",headers=host)
            res=await channel.handle(poll.content,poll.headers["x-ag-peer"])
            await c.post("/api/ag/reply",headers={"X-AG-Id":poll.headers["x-ag-id"]},content=res)
            reply=(await call).content
            self.assertEqual(json.loads(box.decrypt(reply[:12],reply[12:],b"res").split(b"\n")[1])["result"],{})
