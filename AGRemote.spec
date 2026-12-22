import os, sys
from pathlib import Path
for lib in ("tcl","tk"):
    folder = Path(sys.base_prefix)/"tcl"/(lib+"8.6")
    if folder.exists():
        os.environ[lib.upper()+"_LIBRARY"] = str(folder)
# -*- mode: python ; coding: utf-8 -*-


a = Analysis(
    ['Bridge/engine.py'],
    pathex=[],
    binaries=[],
    datas=[('AGRemote.ico', '.')],
    hiddenimports=['uvicorn.loops.asyncio', 'uvicorn.protocols.http.h11_impl', 'uvicorn.lifespan.on'],
    hookspath=[],
    hooksconfig={},
    runtime_hooks=[],
    excludes=['torch', 'scipy', 'pandas', 'matplotlib', 'tensorflow', 'PyQt5', 'PySide6', 'IPython', 'pytest', 'websockets', 'watchfiles','tkinter','PIL.ImageTk'],
    noarchive=False,
    optimize=0,
)
pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name='AGEngine',
    icon='AGRemote.ico', version='version.txt',
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=True,
    upx_exclude=[],
    runtime_tmpdir=None,
    console=True,
    disable_windowed_traceback=False,
    argv_emulation=False,
    target_arch=None,
    codesign_identity=None,
    entitlements_file=None,
)

appdir = COLLECT(exe,a.binaries,a.datas,name='engine')
