const {contextBridge,ipcRenderer}=require('electron')
contextBridge.exposeInMainWorld('ag',{send:m=>ipcRenderer.send('command',m),watch:f=>ipcRenderer.on('state',(_,m)=>f(m))})