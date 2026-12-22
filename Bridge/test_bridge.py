import unittest
from unittest.mock import patch
from fastapi.testclient import TestClient
import server as s

class Checks(unittest.TestCase):
    def setUp(self):
        self.c = TestClient(s.app)
        self.c.headers["Authorization"] = "Bearer "+s.phone
        s.allow = False
        s.last = None
        s.messages.clear()

    def rpc(self, method, **params):
        return self.c.post("/mcp",json={"jsonrpc":"2.0","method":method,"id":1,"params":params}).json()["result"]

    def test_pair(self):
        self.assertIn("tools",self.rpc("initialize")["capabilities"])
        self.assertEqual(len(self.rpc("tools/list")["tools"]),2)
        for token, role in [(s.phone,"iPhone"),(s.agent,"Antigravity")]:
            self.c.headers["Authorization"]="Bearer "+token
            self.rpc("tools/call",name="send_message",arguments={"text":role})
        self.assertEqual([x["sender"] for x in s.json.loads(self.rpc("tools/call",name="read_messages")["content"][0]["text"])],["iPhone","Antigravity"])

    def test_auth(self):
        for token in [s.agent,"bad",""]:
            self.assertEqual(self.c.get("/frame",headers={"Authorization":"Bearer "+token}).status_code,401)
        self.assertEqual(self.c.get("/frame",headers={"Origin":"https://example.com"}).status_code,403)

    @patch("desktop.control")
    @patch("desktop.capture",return_value=(b"jpeg",(1,500,400)))
    def test_control(self,capture,control):
        target=self.c.get("/frame").headers["x-target"]
        body={"action":"tap","target":target}
        self.assertEqual(self.c.post("/input",json=body).status_code,403)
        s.allow=True
        self.assertEqual(self.c.post("/input",json=dict(body,x=2)).status_code,422)
        self.assertEqual(self.c.post("/input",json=dict(body,target="other")).status_code,403)
        self.assertEqual(self.c.post("/input",json=body).status_code,200)
        s.last=(s.last[0],s.time.monotonic()-10)
        self.assertEqual(self.c.post("/input",json=body).status_code,403)
        control.assert_called_once()


    def test_inbox(self):
        from contextlib import contextmanager
        @contextmanager
        def scratch():
            folder = s.Path.cwd()/s.secrets.token_hex(10)
            folder.mkdir()
            try:
                yield folder
            finally:
                for f in folder.iterdir(): f.unlink()
                folder.rmdir()
        with scratch() as d, patch.object(s,"inbox",s.Path(d)), patch.object(s,"remaining",8):
            url = "/upload?name=../../test.exe"
            self.assertEqual(self.c.post(url,content=b"123").status_code,403)
            with patch.object(s,"receive",True):
                self.assertEqual(self.c.post(url,content=b"123",headers={"Authorization":"bad"}).status_code,401)
                for _ in range(2):
                    r = self.c.post(url,content=b"123")
                    self.assertEqual(r.status_code,200)
                    self.assertTrue(r.json()["name"].endswith(".download"))
                self.assertEqual(len(list(s.inbox.iterdir())),2)
                self.assertEqual(self.c.post(url,content=b"123").status_code,413)
                self.assertEqual(len(s.messages),2)

    @patch("desktop.foreground",return_value=False)
    @patch("desktop.capture",return_value=(b"jpeg",(1,500,400)))
    def test_background(self,*args):
        s.allow=True
        frame=self.c.get("/frame")
        self.assertEqual(frame.headers["x-control"],"0")
        self.assertEqual(frame.content,b"jpeg")

    def test_multiline(self):
        self.rpc("tools/call",name="send_message",arguments={"text":"one\ntwo"})
        self.assertEqual(s.messages[-1]["text"],"one\ntwo")

    def test_selected_window_survives_switch(self):
        import desktop
        target=(123,1024,768)
        with patch.object(desktop,"selected",None), patch.object(desktop,"active",side_effect=[target,RuntimeError()]), patch.object(desktop.gui,"IsWindow",return_value=True), patch.object(desktop,"window",return_value=target) as lookup:
            self.assertEqual(desktop.source_window(),target)
            self.assertEqual(desktop.source_window(),target)
            lookup.assert_called_once_with(123)

    def test_reject_input_after_switch(self):
        import desktop
        with patch.object(desktop,"active",side_effect=RuntimeError()), patch.object(desktop.gui,"PostMessage") as send:
            with self.assertRaises(RuntimeError):
                desktop.control((123,1024,768),"text",0,0,"one\ntwo")
            send.assert_not_called()

    def test_covered_window_routes_tap_to_child(self):
        import desktop as d
        target=(101,501,301)
        with patch.object(d,"background",True), patch.object(d,"selected",101), patch.object(d,"foreground",return_value=False), patch.object(d,"window",return_value=target), patch.object(d.gui,"ClientToScreen",return_value=(250,150)), patch.object(d.gui,"ScreenToClient",return_value=(250,150)), patch.object(d.gui,"ChildWindowFromPointEx",side_effect=[102,102]), patch.object(d.gui,"IsChild",return_value=True), patch.object(d.gui,"PostMessage") as send, patch.object(d.gui,"WindowFromPoint") as global_hit:
            d.control(target,"tap",0.5,0.5,"")
            global_hit.assert_not_called()
            self.assertEqual([c.args[0] for c in send.call_args_list],[102,102,102])

    def test_restore_without_focus(self):
        import desktop as d,win32con as wc
        with patch.object(d.gui,"IsIconic",side_effect=[True,False]), patch.object(d,"check_owner",return_value=123), patch.object(d.gui,"ShowWindow") as show, patch.object(d.gui,"SetWindowPos") as pos:
            d.restore_behind(22)
            show.assert_called_once_with(22,wc.SW_SHOWNOACTIVATE)
            self.assertEqual(pos.call_args.args[1],wc.HWND_BOTTOM)
            self.assertTrue(pos.call_args.args[-1]&wc.SWP_NOACTIVATE)

    def test_restore_rejects_other_app(self):
        import desktop as d
        with patch.object(d.gui,"IsIconic",return_value=True), patch.object(d,"check_owner",side_effect=RuntimeError), patch.object(d.gui,"ShowWindow") as show:
            with self.assertRaises(RuntimeError):
                d.restore_behind(22)
            show.assert_not_called()

    def test_target_mode_antigravity_and_ide(self):
        import desktop as d
        with patch.object(d.win32process,"GetWindowThreadProcessId",return_value=(1,100)):
            with patch.object(d.psutil,"Process") as proc:
                proc.return_value.name.return_value="Antigravity IDE.exe"
                d.set_target_mode("auto")
                self.assertEqual(d.check_owner(1),100)
                d.set_target_mode("ide")
                self.assertEqual(d.check_owner(1),100)
                d.set_target_mode("antigravity")
                with self.assertRaises(RuntimeError):
                    d.check_owner(1)
                proc.return_value.name.return_value="Antigravity.exe"
                self.assertEqual(d.check_owner(1),100)
                d.set_target_mode("auto")

    def test_open_workspace_dialog_preferred(self):
        import desktop as d
        dlg=(999,800,600)
        with patch.object(d,"selected",123), patch.object(d,"active",side_effect=RuntimeError()), patch.object(d.gui,"IsWindow",return_value=True), patch.object(d,"check_owner",return_value=100), patch.object(d.gui,"GetClassName",return_value="Chrome_WidgetWin_1"), patch.object(d,"_find_dialog",return_value=dlg):
            self.assertEqual(d.source_window(),dlg)
            self.assertEqual(d.selected,999)

    def test_switch_mode_endpoint(self):
        import desktop as d
        s.allow=True
        r=self.c.post("/input",json={"action":"mode","target":"","text":"ide"})
        self.assertEqual(r.status_code,200)
        self.assertEqual(d.target_mode,"ide")
        r=self.c.post("/input",json={"action":"mode","target":"","text":"auto"})
        self.assertEqual(r.status_code,200)
        self.assertEqual(d.target_mode,"auto")
