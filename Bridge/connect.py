import json, os, secrets, shutil, subprocess, sys, tempfile
from pathlib import Path
from datetime import datetime

def setup(path, key):
    data = json.loads(path.read_text(encoding="utf-8-sig"))
    servers = data.setdefault("mcpServers", {})
    entry = {"serverUrl":"http://127.0.0.1:8791/mcp","headers":{"Authorization":"Bearer "+key}}
    if servers.get("LyTranRemote") == entry:
        return
    servers["LyTranRemote"] = entry
    shutil.copy2(path,path.with_suffix(".backup-"+datetime.now().strftime("%Y%m%d-%H%M%S")))
    with tempfile.NamedTemporaryFile(mode="w",encoding="utf8",dir=path.parent,delete=False) as f:
        json.dump(data,f,indent=2,ensure_ascii=False)
    os.replace(f.name,path)

