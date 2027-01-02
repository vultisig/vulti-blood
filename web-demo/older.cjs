// A vault on one device with a code, as builds before December 30 made them, opened by this build on the same origin: by its picture, then by its code.
//   node older.cjs <folder of out.py of a build before> <folder of out.py of this one>
const http=require('http'),fs=require('fs'),path=require('path'),pw=require('playwright')
const [,,OLD,NEW]=process.argv,T={'.js':'text/javascript','.wasm':'application/wasm','.html':'text/html','.css':'text/css','.json':'application/json','.png':'image/png','.svg':'image/svg+xml','.webmanifest':'application/manifest+json'}
let here=OLD,bad=0;const check=(w,ok,m='')=>{if(!ok)bad++;console.log(ok?'ok  ':'FAIL',w,m)}
const s=http.createServer((q,r)=>{const f=path.join(here,q.url.split('?')[0]==='/'?'index.html':q.url.split('?')[0]);if(!fs.existsSync(f)){r.statusCode=404;return r.end()}r.setHeader('content-type',T[path.extname(f)]||'text/plain');r.setHeader('cache-control','no-store');r.end(fs.readFileSync(f))})
;(async()=>{await new Promise(y=>s.listen(0,'127.0.0.1',y));const b=await pw.chromium.launch(),c=await b.newContext({viewport:{width:1280,height:860},acceptDownloads:true,serviceWorkers:'block'});const url=`http://127.0.0.1:${s.address().port}/`
let p;const open=async()=>{p=await c.newPage();p.on('pageerror',e=>check('no error',false,e.message));await p.goto(url);await p.waitForFunction(()=>window.demo?.ready);await p.waitForTimeout(600)}
const text=()=>p.evaluate(()=>{const x=demo.all.laptop.tree();return x.screen+' | '+x.nodes.map(n=>n.text).filter(Boolean).join(' · ')})
const at=(re,ms=60000)=>p.waitForFunction(r=>new RegExp('^('+r+')$').test(demo.all.laptop.tree().screen),re,{timeout:ms}).catch(async()=>{throw Error('never '+re+': '+(await text()).slice(0,400))})
const act=async n=>{await p.waitForFunction(n=>demo.all.laptop.tree().nodes.some(m=>[7,8,9,12,65,66,69,72,73].includes(m.role)&&!(m.flags&8)&&m.text.startsWith(n)),n,{timeout:120000}).catch(async()=>{throw Error('no '+n+': '+(await text()).slice(0,500))});await p.evaluate(async n=>{const x=demo.all.laptop,l=x.tree().nodes.filter(m=>[7,8,9,12,65,66,69,72,73].includes(m.role)&&!(m.flags&8)),m=l.find(m=>m.text===n)||l.find(m=>m.text.startsWith(n));await x.act(m.id,[8,72].includes(m.role))},n);await p.waitForTimeout(350)}
const put=async(f,v)=>{await act(f);await p.evaluate(v=>demo.all.laptop.type(v),v);await p.waitForTimeout(200)}
const down=async n=>{const w=p.waitForEvent('download',{timeout:150000});await act(n);const g=await w;return{name:g.suggestedFilename(),mimeType:/png$/.test(g.suggestedFilename())?'image/png':'application/octet-stream',buffer:fs.readFileSync(await g.path())}}
const from=async(n,f)=>{await act(n);const w=p.waitForEvent('filechooser');await p.locator('#laptop .chooser button',{hasText:'A file of yours'}).click();await(await w).setFiles(f)}
const W='three demo words'
try{
await open();await act('Add vault');await act('This computer, a picture key');await act('Continue');await put('Vault name','Solo');await put('Vault name again','Solo');await act('Create vault');await at('emergencyformtrue')
await put('Passphrase',W);await put('Repeat passphrase',W);await act('Make code');const a=await down('Save to Files');await act('Next');await act('Coast picture 2');const k=await down('Save to Files');await act('Check both')
await from('Choose image',a);await put('Passphrase',W);await act('Check');await p.waitForTimeout(3000);await from('Choose image',k);await at('seconddevice');await act('Not now');await at('unlocked')
await act('Add');await act('Login');await put('Site','amber.example');await put('Username','ada');await put('Password','Made-up 1!');await act('Save');await p.waitForTimeout(2000);check('made by the old build, with a login',(await text()).includes('amber.example'),await p.textContent('#build'))
await act('Settings').catch(()=>{});await p.waitForTimeout(500)
await p.close();here=NEW
const inn=async(f,code)=>{await act('Unlock');await at('keyopen');if(code){await act(/Have a code/.test(await text())?'Have a code?':'Scan code');await at('scanning')}await from(code?'Choose image':'Choose your key',f);await at('emergencyopen');if(code)await put('Passphrase',W);await put('Vault name','Solo');await act('Open');await at('unlocked|keepbackup')}
await open();check('the new build',true,await p.textContent('#build'));await inn(k,false);await p.waitForTimeout(1500);check('opened with the picture, the login is there, no backup is forced',/^unlocked/.test(await text())&&(await text()).includes('amber.example'),(await text()).slice(0,160))
await p.waitForTimeout(1000);await p.close();await open();await inn(a,true);await p.waitForTimeout(1500);check('and with the code',/^unlocked/.test(await text())&&(await text()).includes('amber.example'),(await text()).slice(0,160))
}catch(e){check('the whole path',false,e.message.slice(0,900))}
await b.close();console.log(bad?'BAD':'all good');process.exit(bad)})()
