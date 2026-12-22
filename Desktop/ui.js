const el=id=>document.getElementById(id), send=window.ag.send
let active=false
function show(on){
 el('qr').hidden=!on
 el('placeholder').hidden=on
 el('hide').textContent=on?'Ẩn mã':'Hiện mã'
}
function permissions(){send({cmd:'permissions',files:el('files').checked})}
el('files').onchange=permissions
el('appMode').onchange=()=>send({cmd:'target_app',mode:el('appMode').value})
el('start').onclick=()=>{
 el('start').disabled=true
 send(active?{cmd:'stop'}:{cmd:'start',ip:el('ip').value,mode:el('appMode').value})
}
el('hide').onclick=()=>show(el('qr').hidden)
el('folder').onclick=()=>send({cmd:'folder'})
el('rotate').onclick=()=>{if(confirm('Ngắt mọi thiết bị đã ghép đôi và bỏ mã cũ?'))send({cmd:'rotate'})}
document.querySelector('form').onsubmit=e=>{
 e.preventDefault()
 send({cmd:'cloud',username:el('user').value.trim(),password:el('pass').value})
 el('pass').value=''
 el('off').disabled=false
}
el('off').onclick=()=>send({cmd:'cloud'})
window.ag.watch(s=>{
 if(s.reset){
  active=false
  show(false)
  el('qr').removeAttribute('src')
  el('ip').disabled=false
  el('start').textContent='Bật chia sẻ'
  for(const id of ['hide','rotate','login','off'])el(id).disabled=true
  el('cloud').textContent='Chưa bật trung chuyển'
  el('note').textContent='Bật chia sẻ để kết nối với iPhone.'
 }
 if(s.ips){
  el('ip').replaceChildren(...s.ips.map(ip=>new Option(ip,ip)))
  el('state').textContent=s.ips.length?'Sẵn sàng':'Không tìm thấy mạng LAN'
  el('start').disabled=!s.ips.length
  permissions()
 }
 if(s.qr){
  active=true
  el('ip').disabled=true
  el('qr').src='data:image/png;base64,'+s.qr
  show(false)
  el('placeholder').textContent='QR'
  el('cloud').textContent='Sẵn sàng đăng nhập'
  el('state').textContent='●  Đang chia sẻ  ·  '+el('ip').value
  el('start').textContent='Dừng chia sẻ'
  for(const id of ['hide','rotate','login','start'])el(id).disabled=false
  el('note').textContent='Giữ mã riêng tư. Dừng chia sẻ vẫn giữ ghép đôi. Đổi mã để thu hồi quyền của mọi thiết bị cũ.'
 }
 if(s.error){el('state').textContent=s.error;el('start').disabled=false}
 if(s.cloud)el('cloud').textContent=s.cloud
 if(s.mode)el('appMode').value=s.mode
})
