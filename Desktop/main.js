const {app,BrowserWindow,ipcMain,desktopCapturer}=require('electron')
const path=require('node:path'), {spawn}=require('node:child_process')
const {createInterface}=require('node:readline')
if(!app.requestSingleInstanceLock())app.quit()
let win,engine,timer,active=false,working=false,restart=false
function send(msg){
 if(engine?.stdin.writable && !engine.stdin.writableNeedDrain)engine.stdin.write(JSON.stringify(msg)+'\n')
}
function notify(state){if(win&&!win.isDestroyed())win.webContents.send('state',state)}
async function capture(id){
 if(!id||working||!active)return
 working=true
 try{
  const sources=await desktopCapturer.getSources({types:['window'],thumbnailSize:{width:1920,height:1080}})
  const item=sources.find(v=>v.id.split(':')[1]===String(id))
  if(item&&!item.thumbnail.isEmpty()&&active)send({cmd:'preview',id,data:item.thumbnail.toJPEG(91).toString('base64')})
 }catch{}finally{working=false}
}
function run(){
 active=false
 clearInterval(timer)
 engine=spawn(path.join(process.resourcesPath,'engine','AGEngine.exe'),[],{windowsHide:true,stdio:['pipe','pipe','ignore']})
 engine.on('error',()=>notify({error:'Không mở được AGEngine.exe'}))
 engine.stdin.on('error',()=>{})
 createInterface({input:engine.stdout}).on('line',line=>{
  let state
  try{state=JSON.parse(line)}catch{return}
  if('target' in state)return void capture(state.target)
  if(state.restart){restart=true;return}
  if(state.qr){active=true;timer=setInterval(()=>{if(!working)send({cmd:'target'})},650)}
  notify(state)
 })
 engine.on('exit',()=>{
  clearInterval(timer)
  active=false
  if(restart){restart=false;notify({reset:true});run()}
  else notify({error:'Máy chủ đã dừng. Mở lại AG Remote.'})
 })
}
app.on('second-instance',()=>{win?.restore();win?.focus()})
app.whenReady().then(()=>{
 win=new BrowserWindow({width:940,height:755,minWidth:810,minHeight:620,backgroundColor:'#091422',autoHideMenuBar:true,
  icon:path.join(__dirname,'logo.png'),webPreferences:{preload:path.join(__dirname,'preload.js'),sandbox:true,contextIsolation:true,nodeIntegration:false,devTools:false}})
 win.webContents.setWindowOpenHandler(()=>({action:'deny'}))
 win.webContents.on('will-navigate',e=>e.preventDefault())
 win.webContents.once('did-finish-load',run)
 ipcMain.on('command',(e,m)=>{
  if(e.sender!==win.webContents||!['start','permissions','rotate','folder','cloud','stop','target_app'].includes(m?.cmd))return
  if(m.cmd==='stop'){restart=true;engine.kill();return}
  send(m)
 })
 win.loadFile('index.html')
})
app.on('window-all-closed',()=>{restart=false;engine?.kill();app.quit()})
